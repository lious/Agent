/// Block-oriented true-peak lookahead limiter with explicit flush.
///
/// Unlike [TruePeakLimiterNode.process], which sees the whole buffer at
/// once, [TruePeakLimiterStream] consumes the input in chunks of
/// [blockFrames] and keeps the lookahead state (instant true-peak
/// window, sliding-window maximum, release envelope) across chunk
/// boundaries. An output sample n is only emitted once input sample
/// n + lookahead has arrived, or once [flush] declares the end of the
/// stream and the lookahead window is closed at the last real sample,
/// exactly as the whole-buffer node clamps it.
///
/// The node applies a constant make-down after its sample loop when the
/// 4× true-peak of the whole output still exceeds the user ceiling.
/// That constant depends on the whole programme, so it cannot be known
/// while streaming. After [flush] the stream measures the 4× true-peak
/// of the collected streamed output and applies the same constant once,
/// as a post-pass. It does not re-run the limiter over the programme.
/// This does not claim V-024 or I-060 and never enables the limiter on
/// the default export path.
library;

import 'dart:math' as math;

import 'buffer.dart';
import 'limiter.dart';
import 'true_peak.dart';

final class LimiterFlushReport {
  const LimiterFlushReport({
    required this.inputFrames,
    required this.outputFrames,
    required this.lengthErrorSamples,
    required this.phaseErrorSamples,
    required this.outputTruePeakDbTp,
    required this.ceilingDbTp,
    required this.hasNaN,
    required this.maxGainReductionDb,
    required this.blockFrames,
    required this.blockSizes,
    required this.emittedDuringBlocks,
    required this.emittedOnFlush,
    required this.streamMakeDownDb,
    required this.maxAbsDiffVsWholeBuffer,
  });

  final int inputFrames;
  final int outputFrames;
  final int lengthErrorSamples;
  final int phaseErrorSamples;

  /// 4× true-peak of the streamed output (pre-make-down).
  final double outputTruePeakDbTp;
  final double ceilingDbTp;
  final bool hasNaN;
  final double maxGainReductionDb;

  /// Requested block size.
  final int blockFrames;

  /// Frames actually consumed by each [TruePeakLimiterStream.processBlock].
  final List<int> blockSizes;

  /// Output frames emitted while consuming blocks.
  final int emittedDuringBlocks;

  /// Output frames emitted by the final [TruePeakLimiterStream.flush].
  final int emittedOnFlush;

  /// Constant make-down (dB) the whole-buffer node would apply to the
  /// streamed output. 0 when none is needed.
  final double streamMakeDownDb;

  /// Max |streamed − whole-buffer node output| over all samples.
  final double maxAbsDiffVsWholeBuffer;

  int get blockCount => blockSizes.length;

  bool get bitIdenticalToWholeBuffer => maxAbsDiffVsWholeBuffer == 0.0;

  bool get meetsV024Length => lengthErrorSamples <= 1;
  bool get meetsV024Phase => phaseErrorSamples.abs() <= 1;
  bool get meetsV024Ceiling =>
      outputTruePeakDbTp.isFinite &&
      outputTruePeakDbTp <= ceilingDbTp + 0.1;
  bool get meetsV024NaN => !hasNaN;

  Map<String, Object?> toJson() => {
        'inputFrames': inputFrames,
        'outputFrames': outputFrames,
        'lengthErrorSamples': lengthErrorSamples,
        'phaseErrorSamples': phaseErrorSamples,
        'outputTruePeakDbTp':
            outputTruePeakDbTp.isFinite ? outputTruePeakDbTp : null,
        'ceilingDbTp': ceilingDbTp,
        'hasNaN': hasNaN,
        'maxGainReductionDb': maxGainReductionDb,
        'blockFrames': blockFrames,
        'blockSizes': blockSizes,
        'blockCount': blockCount,
        'emittedDuringBlocks': emittedDuringBlocks,
        'emittedOnFlush': emittedOnFlush,
        'streamMakeDownDb': streamMakeDownDb,
        'maxAbsDiffVsWholeBuffer': maxAbsDiffVsWholeBuffer,
        'bitIdenticalToWholeBuffer': bitIdenticalToWholeBuffer,
        'meetsV024Length': meetsV024Length,
        'meetsV024Phase': meetsV024Phase,
        'meetsV024Ceiling': meetsV024Ceiling,
        'meetsV024NaN': meetsV024NaN,
      };
}

/// Streams PCM through the same limiter algorithm as
/// [TruePeakLimiterNode] in [blockFrames]-sized blocks, carrying
/// lookahead state across blocks, then flushes the held lookahead.
final class TruePeakLimiterStream {
  TruePeakLimiterStream({
    TruePeakLimiterNode? node,
    this.blockFrames = 1024,
    this.ceilingDbTp = -1.0,
  }) : node = node ?? TruePeakLimiterNode() {
    if (blockFrames <= 0) {
      throw ArgumentError.value(blockFrames, 'blockFrames', 'must be > 0');
    }
  }

  final TruePeakLimiterNode node;
  final int blockFrames;
  final double ceilingDbTp;

  // Causal true-peak FIR history per channel, oldest first:
  // _firHistory[c][k] is input sample n - (taps - 1) + k for the sample
  // n being measured. Length taps - 1, carried across block boundaries.
  final List<List<double>> _firHistory = [];
  // Sliding-window-maximum deque of (index, instant peak), decreasing.
  final List<int> _dequeIndex = [];
  final List<double> _dequePeak = [];
  // Input samples not yet emitted (index _pendingStart + i).
  final List<List<double>> _pending = [];
  int _pendingStart = 0;

  final List<List<double>> _out = [];
  final List<double> _gr = [];
  final List<int> _blockSizes = [];

  int _channels = 0;
  int _sampleRate = 0;
  int _received = 0;
  double _envelope = 1.0;
  double _maxGr = 0.0;
  double _releaseCoeff = 0.0;
  double _ceilingLin = 1.0;
  bool _flushed = false;
  int _emittedDuringBlocks = 0;
  int _emittedOnFlush = 0;

  /// Clear all carried state so the stream can process a new programme.
  void reset() {
    _firHistory.clear();
    _dequeIndex.clear();
    _dequePeak.clear();
    _pending.clear();
    _out.clear();
    _gr.clear();
    _blockSizes.clear();
    _pendingStart = 0;
    _channels = 0;
    _sampleRate = 0;
    _received = 0;
    _envelope = 1.0;
    _maxGr = 0.0;
    _flushed = false;
    _emittedDuringBlocks = 0;
    _emittedOnFlush = 0;
  }

  int get lookaheadSamples => node.lookaheadSamples;
  int get receivedFrames => _received;
  int get emittedFrames => _out.isEmpty ? 0 : _out.first.length;
  bool get isFlushed => _flushed;
  List<int> get blockSizes => List<int>.unmodifiable(_blockSizes);

  void _ensureLayout(AudioBuffer block) {
    if (_channels == 0) {
      _channels = block.channels;
      _sampleRate = block.sampleRate;
      final historyLength = TruePeakEstimator.tapsPerPhase - 1;
      for (var c = 0; c < _channels; c++) {
        _firHistory.add(List<double>.filled(historyLength, 0.0));
        _pending.add(<double>[]);
        _out.add(<double>[]);
      }
      _releaseCoeff = math.exp(
        -1.0 / math.max(1, node.releaseSeconds * _sampleRate),
      );
      _ceilingLin =
          math.pow(10, (ceilingDbTp - node.safetyMarginDb) / 20).toDouble();
      return;
    }
    if (block.channels != _channels || block.sampleRate != _sampleRate) {
      throw ArgumentError('block layout differs from the stream layout');
    }
  }

  /// Consume one block. Returns how many output frames became ready
  /// during this call (may be 0 while the lookahead fills).
  int processBlock(AudioBuffer block) {
    if (_flushed) {
      throw StateError('stream already flushed');
    }
    _ensureLayout(block);
    _blockSizes.add(block.frames);
    final before = emittedFrames;
    for (var i = 0; i < block.frames; i++) {
      final n = _received;
      final instant = _instantPeakAndAdvance(
        n,
        [for (var c = 0; c < _channels; c++) block.planes[c][i]],
      );
      _pushInstant(n, instant);
      for (var c = 0; c < _channels; c++) {
        _pending[c].add(block.planes[c][i]);
      }
      _received += 1;
      // Output n - delay is final once input n has arrived.
      final ready = n - lookaheadSamples;
      if (ready >= 0) {
        _emit(ready, _windowMaxFrom(ready));
      }
    }
    final produced = emittedFrames - before;
    _emittedDuringBlocks += produced;
    return produced;
  }

  /// Declare end of stream: close the lookahead window at the last
  /// received sample and emit every held output frame.
  int flush() {
    if (_flushed) return 0;
    _flushed = true;
    final before = emittedFrames;
    for (var n = emittedFrames; n < _received; n++) {
      _emit(n, _windowMaxFrom(n));
    }
    final produced = emittedFrames - before;
    _emittedOnFlush += produced;
    return produced;
  }

  /// Convenience: split [input] into [blockFrames] blocks, call
  /// [processBlock] per block, then [flush]. Length and phase are
  /// measured on the streamed result.
  /// The ceiling is the one the stream was created with.
  (AudioBuffer, LimiterFlushReport) processWithFlush(AudioBuffer input) {
    reset();
    final frames = input.frames;
    var offset = 0;
    while (offset < frames) {
      final end = math.min(offset + blockFrames, frames);
      processBlock(
        AudioBuffer(
          sampleRate: input.sampleRate,
          planes: [
            for (final plane in input.planes) plane.sublist(offset, end),
          ],
        ),
      );
      offset = end;
    }
    flush();

    final output = AudioBuffer(
      sampleRate: input.sampleRate,
      planes: [
        for (var c = 0; c < input.channels; c++)
          c < _out.length ? _out[c] : <double>[],
      ],
    );

    final estimator = node.truePeak;
    final tp = estimator.peakLinearBuffer(output.planes);
    var tpDb = TruePeakEstimator.toDbTp(tp);
    var hasNaN = false;
    for (final plane in output.planes) {
      for (final sample in plane) {
        if (!sample.isFinite) hasNaN = true;
      }
    }
    // Same constant post-pass as [TruePeakLimiterNode.process], applied
    // once after flush to the collected streamed output.
    final makeDown =
        (tpDb.isFinite && tpDb > ceilingDbTp) ? tpDb - ceilingDbTp : 0.0;
    if (makeDown > 0) {
      final extraLin = math.pow(10, -makeDown / 20).toDouble();
      for (final plane in output.planes) {
        for (var i = 0; i < plane.length; i++) {
          plane[i] *= extraLin;
        }
      }
      for (var i = 0; i < _gr.length; i++) {
        _gr[i] += makeDown;
      }
      _maxGr += makeDown;
      tpDb = TruePeakEstimator.toDbTp(
        estimator.peakLinearBuffer(output.planes),
      );
    }

    // Reference only: the whole-buffer node output is used to measure
    // the difference, never to produce the returned output.
    final (whole, _) = node.process(input, ceilingDbTp: ceilingDbTp);
    var maxDiff = 0.0;
    if (whole.frames != output.frames || whole.channels != output.channels) {
      maxDiff = double.infinity;
    } else {
      for (var c = 0; c < output.channels; c++) {
        for (var i = 0; i < output.frames; i++) {
          final d = (output.planes[c][i] - whole.planes[c][i]).abs();
          if (d > maxDiff || d.isNaN) maxDiff = d;
        }
      }
    }

    return (
      output,
      LimiterFlushReport(
        inputFrames: frames,
        outputFrames: output.frames,
        lengthErrorSamples: (output.frames - frames).abs(),
        phaseErrorSamples: _phaseErrorSamples(input, output),
        outputTruePeakDbTp: tpDb,
        ceilingDbTp: ceilingDbTp,
        hasNaN: hasNaN,
        maxGainReductionDb: _maxGr,
        blockFrames: blockFrames,
        blockSizes: List<int>.unmodifiable(_blockSizes),
        emittedDuringBlocks: _emittedDuringBlocks,
        emittedOnFlush: _emittedOnFlush,
        streamMakeDownDb: makeDown,
        maxAbsDiffVsWholeBuffer: maxDiff,
      ),
    );
  }

  /// Instant true-peak at absolute input index [n], whose samples are
  /// [current]: the sample peak and the 4× polyphase interpolation over
  /// the current sample and the [TruePeakEstimator.tapsPerPhase] − 1
  /// previous samples (zeros before the start). Same computation as
  /// [TruePeakLimiterNode]; the previous samples come from the
  /// cross-block FIR history. Updates that history afterwards.
  double _instantPeakAndAdvance(int n, List<double> current) {
    final taps = TruePeakEstimator.tapsPerPhase;
    final historyLength = taps - 1;
    var peak = 0.0;
    for (var c = 0; c < _channels; c++) {
      final history = _firHistory[c];
      final x = current[c].abs();
      if (x > peak) peak = x;
      for (final phase in node.truePeak.phases) {
        var acc = 0.0;
        for (var tap = 0; tap < taps; tap++) {
          final index = n - tap;
          final double v;
          if (tap == 0) {
            v = current[c];
          } else if (index < 0) {
            v = 0.0;
          } else {
            // history[k] holds sample n - historyLength + k.
            v = history[historyLength - tap];
          }
          acc += phase[tap] * v;
        }
        final abs = acc.abs();
        if (abs > peak) peak = abs;
      }
    }
    for (var c = 0; c < _channels; c++) {
      final history = _firHistory[c];
      for (var k = 0; k < historyLength - 1; k++) {
        history[k] = history[k + 1];
      }
      if (historyLength > 0) history[historyLength - 1] = current[c];
    }
    return peak;
  }

  void _pushInstant(int index, double peak) {
    while (_dequeIndex.isNotEmpty && _dequePeak.last <= peak) {
      _dequeIndex.removeLast();
      _dequePeak.removeLast();
    }
    _dequeIndex.add(index);
    _dequePeak.add(peak);
  }

  double _windowMaxFrom(int left) {
    while (_dequeIndex.isNotEmpty && _dequeIndex.first < left) {
      _dequeIndex.removeAt(0);
      _dequePeak.removeAt(0);
    }
    return _dequeIndex.isEmpty ? 0.0 : _dequePeak.first;
  }

  void _emit(int n, double peakAhead) {
    final required = math.min(
      1.0,
      _ceilingLin / math.max(peakAhead, 1e-12),
    );
    if (required < _envelope) {
      _envelope = required;
    } else {
      _envelope = required + (_envelope - required) * _releaseCoeff;
    }
    final reduction =
        _envelope < 1.0 ? -20 * math.log(_envelope) / math.ln10 : 0.0;
    _gr.add(reduction);
    if (reduction > _maxGr) _maxGr = reduction;
    final slot = n - _pendingStart;
    for (var c = 0; c < _channels; c++) {
      final y = _pending[c][slot] * _envelope;
      _out[c].add(y.isFinite ? y : 0.0);
    }
    // Drop consumed pending input so memory stays bounded by the
    // lookahead rather than the programme length.
    final drop = emittedFrames - _pendingStart;
    if (drop > 4096) {
      for (var c = 0; c < _channels; c++) {
        _pending[c].removeRange(0, drop);
      }
      _pendingStart = emittedFrames;
    }
  }

  /// Cross-correlation lag (samples) that best aligns [output] to
  /// [input] on channel 0, searched in ±512.
  static int _phaseErrorSamples(AudioBuffer input, AudioBuffer output) {
    final a = input.planes.first;
    final b = output.planes.first;
    final n = math.min(a.length, b.length);
    if (n == 0) return 0;
    final maxLag = math.min(512, n ~/ 4);
    var bestLag = 0;
    var bestScore = -double.infinity;
    for (var lag = -maxLag; lag <= maxLag; lag++) {
      var score = 0.0;
      var count = 0;
      for (var i = 0; i < n; i++) {
        final j = i + lag;
        if (j < 0 || j >= n) continue;
        score += a[i] * b[j];
        count += 1;
      }
      if (count == 0) continue;
      score /= count;
      if (score > bestScore) {
        bestScore = score;
        bestLag = lag;
      }
    }
    return bestLag;
  }
}
