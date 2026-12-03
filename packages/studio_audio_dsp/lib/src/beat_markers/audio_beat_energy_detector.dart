/// Deterministic short-time-energy / spectral-flux beat detector.
/// Web-safe: no dart:io.
///
/// The detector downmixes interleaved PCM, computes a Hann-windowed
/// short-time energy envelope and a low-weighted radix-2 spectral
/// flux, peak-picks an onset function, estimates BPM from
/// inter-onset intervals plus onset autocorrelation (octave-folded
/// into the configured range), and annotates downbeats from the
/// configured time signature. Silence and pulse-free inputs return
/// an empty marker list with [BeatMarkerTrack.estimatedBpm] equal to
/// `0` — never NaN, and never by throwing.
library;

import 'dart:math' as math;

import '../dsp_math.dart';
import '../fft.dart';
import 'audio_beat_energy_config.dart';
import 'beat_marker_item.dart';
import 'beat_marker_track.dart';
import 'beat_markers_units.dart';
import 'beat_time_signature.dart';

final class AudioBeatEnergyDetector {
  AudioBeatEnergyDetector({AudioBeatEnergyConfig? config})
    : config = config ?? AudioBeatEnergyConfig();

  final AudioBeatEnergyConfig config;

  /// Detect beat markers from interleaved (or mono) PCM in `-1..1`.
  ///
  /// [sampleRateHz] must be a positive integer no greater than
  /// [beatMarkerSampleRateHzMax]. [channels] must be a positive
  /// integer and [samples.length] must be a multiple of it.
  /// Non-finite samples or an illegal layout throw [ArgumentError];
  /// a silent or featureless buffer does not.
  BeatMarkerTrack detect({
    required List<double> samples,
    required int sampleRateHz,
    int channels = 1,
  }) {
    requirePositiveInt(sampleRateHz, 'sampleRateHz');
    if (sampleRateHz > beatMarkerSampleRateHzMax) {
      throw ArgumentError.value(
        sampleRateHz,
        'sampleRateHz',
        'must be <= $beatMarkerSampleRateHzMax',
      );
    }
    requirePositiveInt(channels, 'channels');
    if (samples.length % channels != 0) {
      throw ArgumentError.value(
        samples.length,
        'samples.length',
        'must be a multiple of channels ($channels)',
      );
    }
    for (var i = 0; i < samples.length; i++) {
      if (!samples[i].isFinite) {
        throw ArgumentError.value(samples[i], 'samples[$i]', 'must be finite');
      }
    }

    final frames = samples.length ~/ channels;
    final durationMs = frames == 0
        ? 0.0
        : (frames / sampleRateHz) * 1000.0;
    BeatMarkerTrack empty() => BeatMarkerTrack(
      markers: const <BeatMarkerItem>[],
      durationMs: durationMs,
      estimatedBpm: 0.0,
      timeSignature: config.timeSignature,
      sampleRateHz: sampleRateHz,
    );

    if (frames < config.windowSize) return empty();

    final mono = _downmix(samples, channels, frames);
    if (_isSilentOrDc(mono)) return empty();

    final analysis = _analyzeOnsets(mono, sampleRateHz);
    if (analysis.onset.isEmpty) return empty();

    final rawPeaks = _pickPeaks(analysis, sampleRateHz);
    if (rawPeaks.isEmpty) return empty();

    final bpm = _estimateBpm(
      rawPeaks,
      analysis,
      sampleRateHz,
    );
    final peaks = _trackToGrid(
      rawPeaks: rawPeaks,
      analysis: analysis,
      bpm: bpm,
      durationMs: durationMs,
    );
    final markers = _buildMarkers(
      rawPeaks: peaks,
      bpm: bpm,
      timeSignature: config.timeSignature,
      durationMs: durationMs,
    );
    return BeatMarkerTrack(
      markers: markers,
      durationMs: durationMs,
      estimatedBpm: bpm,
      timeSignature: config.timeSignature,
      sampleRateHz: sampleRateHz,
    );
  }

  static List<double> _downmix(List<double> samples, int channels, int frames) {
    if (channels == 1) return List<double>.from(samples);
    final mono = List<double>.filled(frames, 0.0);
    final scale = 1.0 / channels;
    for (var i = 0; i < frames; i++) {
      var sum = 0.0;
      final base = i * channels;
      for (var c = 0; c < channels; c++) {
        sum += samples[base + c];
      }
      mono[i] = sum * scale;
    }
    return mono;
  }

  static bool _isSilentOrDc(List<double> mono) {
    var sum = 0.0;
    var sumSq = 0.0;
    for (final sample in mono) {
      sum += sample;
      sumSq += sample * sample;
    }
    final n = mono.length.toDouble();
    final mean = sum / n;
    final rms = math.sqrt(sumSq / n);
    final variance = math.max(0.0, sumSq / n - mean * mean);
    return rms < 1e-6 || variance < 1e-10;
  }

  _OnsetAnalysis _analyzeOnsets(List<double> mono, int sampleRateHz) {
    final windowSize = config.windowSize;
    final hopSize = config.hopSize;
    final fftSize = Radix2Fft.nextPowerOfTwo(windowSize);
    final hann = List<double>.generate(windowSize, (i) {
      if (windowSize == 1) return 1.0;
      return 0.5 * (1.0 - math.cos(2 * math.pi * i / (windowSize - 1)));
    });

    // Prepend a full window of silence so a pulse at t = 0 still
    // produces a rising onset against a real precursor frame.
    final pad = windowSize;
    final paddedLength = pad + mono.length + windowSize;
    final padded = List<double>.filled(paddedLength, 0.0);
    for (var i = 0; i < mono.length; i++) {
      padded[pad + i] = mono[i];
    }

    final nyquist = sampleRateHz / 2.0;
    final bins = fftSize ~/ 2 + 1;
    // Weight spectral flux toward kick / low-mid onsets (20..400 Hz)
    // while still counting the rest of the spectrum.
    final binWeight = List<double>.filled(bins, 0.35);
    for (var k = 0; k < bins; k++) {
      final hz = k * nyquist / (bins - 1);
      if (hz >= 20 && hz <= 400) {
        binWeight[k] = 1.6;
      } else if (hz > 400 && hz <= 2000) {
        binWeight[k] = 0.7;
      }
    }

    final prevMag = List<double>.filled(bins, 0.0);
    var havePrev = false;
    final timesMs = <double>[];
    final ste = <double>[];
    final onset = <double>[];
    final re = List<double>.filled(fftSize, 0.0);
    final im = List<double>.filled(fftSize, 0.0);

    var prevSte = 0.0;
    for (var start = 0; start + windowSize <= paddedLength; start += hopSize) {
      var energy = 0.0;
      for (var i = 0; i < windowSize; i++) {
        final sample = padded[start + i] * hann[i];
        energy += sample * sample;
        if (i < fftSize) {
          re[i] = sample;
        }
      }
      for (var i = windowSize; i < fftSize; i++) {
        re[i] = 0.0;
      }
      im.fillRange(0, fftSize, 0.0);
      Radix2Fft.forward(re, im);

      var flux = 0.0;
      if (havePrev) {
        for (var k = 0; k < bins; k++) {
          final mag = math.sqrt(re[k] * re[k] + im[k] * im[k]);
          final delta = mag - prevMag[k];
          if (delta > 0) flux += delta * binWeight[k];
          prevMag[k] = mag;
        }
      } else {
        for (var k = 0; k < bins; k++) {
          prevMag[k] = math.sqrt(re[k] * re[k] + im[k] * im[k]);
        }
        havePrev = true;
      }

      final steFlux = math.max(0.0, energy - prevSte);
      prevSte = energy;
      final centreSample = start + windowSize / 2.0 - pad;
      final timeMs = centreSample * 1000.0 / sampleRateHz;
      timesMs.add(timeMs);
      ste.add(finiteOrZero(energy));
      onset.add(finiteOrZero(steFlux + flux));
    }

    return _OnsetAnalysis(timesMs: timesMs, ste: ste, onset: onset);
  }

  List<_RawPeak> _pickPeaks(_OnsetAnalysis analysis, int sampleRateHz) {
    final onset = analysis.onset;
    final timesMs = analysis.timesMs;
    final ste = analysis.ste;
    if (onset.length < 3) return const <_RawPeak>[];

    var maxOnset = 0.0;
    for (final value in onset) {
      if (value > maxOnset) maxOnset = value;
    }
    if (maxOnset <= 0.0) return const <_RawPeak>[];

    final hopMs = config.hopSize * 1000.0 / sampleRateHz;
    final radius = math.max(2, (120.0 / hopMs).round());
    // Map sensitivity 0..1 onto a strict..generous relative threshold.
    final relFloor = 0.10 + 0.28 * (1.0 - config.sensitivity);
    final medianMul = 0.85 + 0.90 * (1.0 - config.sensitivity);
    final absFloor = maxOnset * relFloor;

    final candidates = <_RawPeak>[];
    for (var i = 1; i < onset.length - 1; i++) {
      final value = onset[i];
      if (value < onset[i - 1] || value < onset[i + 1]) continue;
      if (timesMs[i] < -hopMs || timesMs[i] > analysis.timesMs.last + hopMs) {
        continue;
      }
      final lo = math.max(0, i - radius);
      final hi = math.min(onset.length, i + radius + 1);
      final window = onset.sublist(lo, hi)..sort();
      final median = window[window.length ~/ 2];
      final threshold = math.max(absFloor, medianMul * median);
      if (value < threshold) continue;

      final denom = onset[i - 1] - 2 * value + onset[i + 1];
      var hopShift = 0.0;
      if (denom.abs() > 1e-18) {
        hopShift = clampDouble(
          0.5 * (onset[i - 1] - onset[i + 1]) / denom,
          -1.0,
          1.0,
        );
      }
      final timeMs = timesMs[i] + hopShift * hopMs;
      if (timeMs < -1.0) continue;

      // Lock the reported time onto the nearby short-time-energy peak
      // so decaying kicks snap to their attack rather than the flux
      // rise a few hops earlier.
      final refined = _refineTimeMs(analysis, i, timeMs, hopMs);
      if (refined < -0.5) continue;
      candidates.add(
        _RawPeak(
          timeMs: refined,
          onset: value,
          energy: ste[i],
        ),
      );
    }
    if (candidates.isEmpty) return const <_RawPeak>[];

    candidates.sort((a, b) => b.onset.compareTo(a.onset));
    final kept = <_RawPeak>[];
    final minInterval = config.minBeatIntervalMs;
    for (final candidate in candidates) {
      final conflict = kept.any(
        (other) => (candidate.timeMs - other.timeMs).abs() < minInterval,
      );
      if (!conflict) kept.add(candidate);
    }
    kept.sort((a, b) => a.timeMs.compareTo(b.timeMs));

    var maxEnergy = 0.0;
    var maxOnsetKept = 0.0;
    for (final peak in kept) {
      if (peak.energy > maxEnergy) maxEnergy = peak.energy;
      if (peak.onset > maxOnsetKept) maxOnsetKept = peak.onset;
    }
    if (maxEnergy <= 0.0) maxEnergy = 1.0;
    if (maxOnsetKept <= 0.0) maxOnsetKept = 1.0;

    return [
      for (final peak in kept)
        _RawPeak(
          timeMs: peak.timeMs < 0.0 ? 0.0 : peak.timeMs,
          onset: peak.onset,
          energy: peak.energy,
          normEnergy: clampDouble(peak.energy / maxEnergy, 0.0, 1.0),
          confidence: clampDouble(peak.onset / maxOnsetKept, 0.0, 1.0),
        ),
    ];
  }

  double _refineTimeMs(
    _OnsetAnalysis analysis,
    int index,
    double timeMs,
    double hopMs,
  ) {
    // Search ±3 hops of short-time energy around the onset peak.
    final lo = math.max(0, index - 3);
    final hi = math.min(analysis.ste.length - 1, index + 3);
    var best = index;
    var bestSte = -1.0;
    for (var i = lo; i <= hi; i++) {
      if (analysis.ste[i] > bestSte) {
        bestSte = analysis.ste[i];
        best = i;
      }
    }
    if (best <= 0 || best >= analysis.ste.length - 1) {
      return analysis.timesMs[best];
    }
    final y0 = analysis.ste[best - 1];
    final y1 = analysis.ste[best];
    final y2 = analysis.ste[best + 1];
    final denom = y0 - 2 * y1 + y2;
    var shift = 0.0;
    if (denom.abs() > 1e-18) {
      shift = clampDouble(0.5 * (y0 - y2) / denom, -1.0, 1.0);
    }
    final refined = analysis.timesMs[best] + shift * hopMs;
    // Prefer the interpolated onset time if STE is flat (no clear peak).
    if (bestSte <= 0.0) return timeMs;
    return refined;
  }

  double _estimateBpm(
    List<_RawPeak> peaks,
    _OnsetAnalysis analysis,
    int sampleRateHz,
  ) {
    final minBpm = config.minBpm;
    final maxBpm = config.maxBpm;
    final candidates = <double>{};

    if (peaks.length >= 2) {
      final intervals = <double>[];
      for (var i = 1; i < peaks.length; i++) {
        final interval = peaks[i].timeMs - peaks[i - 1].timeMs;
        if (interval > 0) intervals.add(interval);
      }
      if (intervals.isNotEmpty) {
        final median = _median(intervals);
        _addFoldedBpmCandidates(
          candidates,
          60000.0 / median,
          minBpm,
          maxBpm,
        );
        // Multi-order IOIs catch skipped beats.
        for (final interval in intervals) {
          _addFoldedBpmCandidates(
            candidates,
            60000.0 / interval,
            minBpm,
            maxBpm,
          );
        }
        for (var order = 2; order <= 4; order++) {
          for (var i = 0; i + order < peaks.length; i++) {
            final interval = peaks[i + order].timeMs - peaks[i].timeMs;
            if (interval > 0) {
              _addFoldedBpmCandidates(
                candidates,
                60000.0 * order / interval,
                minBpm,
                maxBpm,
              );
            }
          }
        }
      }
    }

    final acBpm = _autocorrelationBpm(analysis, sampleRateHz);
    if (acBpm > 0) {
      _addFoldedBpmCandidates(candidates, acBpm, minBpm, maxBpm);
    }

    if (candidates.isEmpty) return 0.0;

    var bestBpm = 0.0;
    var bestScore = -1.0;
    for (final bpm in candidates) {
      final score = _scoreBpm(bpm, peaks);
      if (score > bestScore + 1e-12 ||
          (score - bestScore).abs() <= 1e-12 &&
              (bestBpm == 0.0 ||
                  (bpm - (minBpm + maxBpm) / 2).abs() <
                      (bestBpm - (minBpm + maxBpm) / 2).abs())) {
        bestScore = score;
        bestBpm = bpm;
      }
    }
    if (bestBpm <= 0.0 || bestScore <= 0.0) return 0.0;
    return bestBpm;
  }

  static void _addFoldedBpmCandidates(
    Set<double> candidates,
    double bpm,
    double minBpm,
    double maxBpm,
  ) {
    if (!bpm.isFinite || bpm <= 0) return;
    // Also consider the raw value and its immediate octaves / thirds
    // before folding, then keep whatever lands in range.
    const scales = <double>[1 / 3, 0.5, 1.0, 2.0, 3.0];
    for (final scale in scales) {
      final folded = _foldBpm(bpm * scale, minBpm, maxBpm);
      if (folded > 0) {
        // Quantize to 0.01 BPM so the candidate set stays small and
        // deterministic.
        candidates.add((folded * 100.0).roundToDouble() / 100.0);
      }
    }
  }

  static double _foldBpm(double bpm, double minBpm, double maxBpm) {
    if (!bpm.isFinite || bpm <= 0) return 0.0;
    var value = bpm;
    while (value < minBpm && value * 2.0 <= maxBpm * 1.0000001) {
      value *= 2.0;
    }
    while (value > maxBpm && value / 2.0 >= minBpm * 0.9999999) {
      value /= 2.0;
    }
    if (value < minBpm || value > maxBpm) return 0.0;
    return value;
  }

  double _autocorrelationBpm(_OnsetAnalysis analysis, int sampleRateHz) {
    final onset = analysis.onset;
    if (onset.length < 8) return 0.0;
    final hopSize = config.hopSize;
    final minLag = math.max(
      1,
      (60.0 / config.maxBpm * sampleRateHz / hopSize).floor(),
    );
    final maxLag = math.min(
      onset.length ~/ 2,
      (60.0 / config.minBpm * sampleRateHz / hopSize).ceil(),
    );
    if (maxLag < minLag) return 0.0;

    var bestLag = minLag;
    var bestScore = -1.0;
    final scores = List<double>.filled(maxLag + 1, 0.0);
    for (var lag = minLag; lag <= maxLag; lag++) {
      var score = 0.0;
      final terms = onset.length - lag;
      for (var i = 0; i < terms; i++) {
        score += onset[i] * onset[i + lag];
      }
      score /= terms;
      scores[lag] = score;
      if (score > bestScore) {
        bestScore = score;
        bestLag = lag;
      }
    }
    if (bestScore <= 0.0) return 0.0;

    var lag = bestLag.toDouble();
    if (bestLag > minLag && bestLag < maxLag) {
      final y0 = scores[bestLag - 1];
      final y1 = scores[bestLag];
      final y2 = scores[bestLag + 1];
      final denom = y0 - 2 * y1 + y2;
      if (denom.abs() > 1e-18) {
        lag += clampDouble(0.5 * (y0 - y2) / denom, -1.0, 1.0);
      }
    }
    final periodSec = lag * hopSize / sampleRateHz;
    if (periodSec <= 0) return 0.0;
    return 60.0 / periodSec;
  }

  static double _phaseOffsetMs(double bpm, List<_RawPeak> peaks) {
    final periodMs = 60000.0 / bpm;
    var sinSum = 0.0;
    var cosSum = 0.0;
    for (final peak in peaks) {
      final phase = (peak.timeMs / periodMs) * 2 * math.pi;
      final weight = math.max(peak.onset, 1e-12);
      sinSum += weight * math.sin(phase);
      cosSum += weight * math.cos(phase);
    }
    final meanPhase = math.atan2(sinSum, cosSum);
    var offset = meanPhase / (2 * math.pi) * periodMs;
    if (offset < 0) offset += periodMs;
    return offset;
  }

  static double _scoreBpm(double bpm, List<_RawPeak> peaks) {
    if (peaks.isEmpty || bpm <= 0) return 0.0;
    final periodMs = 60000.0 / bpm;
    final offset = _phaseOffsetMs(bpm, peaks);

    var score = 0.0;
    const halfWidth = 0.25;
    for (final peak in peaks) {
      final raw = (peak.timeMs - offset) / periodMs;
      final nearest = (raw).roundToDouble();
      final err = (raw - nearest).abs(); // 0..0.5 of a beat
      final closeness = math.max(0.0, 1.0 - err / halfWidth);
      score += closeness * (0.4 + 0.6 * peak.confidence);
    }
    return score;
  }

  static double _median(List<double> values) {
    final copy = List<double>.from(values)..sort();
    final mid = copy.length ~/ 2;
    if (copy.length.isOdd) return copy[mid];
    return 0.5 * (copy[mid - 1] + copy[mid]);
  }


  /// Re-scan the onset envelope on the estimated tempo grid so a
  /// slightly weak first or last pulse (common with a long analysis
  /// window) can still be recovered when the onset is clearly present.
  /// Grid points without onset support are left empty — silence is
  /// never filled with invented beats.
  List<_RawPeak> _trackToGrid({
    required List<_RawPeak> rawPeaks,
    required _OnsetAnalysis analysis,
    required double bpm,
    required double durationMs,
  }) {
    if (bpm <= 0 || rawPeaks.length < 2) return rawPeaks;
    final periodMs = 60000.0 / bpm;
    final offset = _phaseOffsetMs(bpm, rawPeaks);
    final windowMs = math.min(
      math.max(config.minBeatIntervalMs * 0.5, 20.0),
      periodMs * 0.4,
    );

    final onsets = [for (final peak in rawPeaks) peak.onset]..sort();
    final medianOnset = onsets[onsets.length ~/ 2];
    final support = medianOnset * (0.18 + 0.15 * (1.0 - config.sensitivity));

    final expected = <double>[];
    var k = ((-0.25 * periodMs - offset) / periodMs).floor() - 1;
    while (true) {
      final time = offset + k * periodMs;
      k++;
      if (time < -windowMs) continue;
      if (time > durationMs + windowMs) break;
      final clipped = time < 0.0
          ? 0.0
          : (time > durationMs ? durationMs : time);
      if (expected.isEmpty ||
          (clipped - expected.last).abs() > beatMarkerMsQuantum) {
        expected.add(clipped);
      }
    }
    if (expected.isEmpty) return rawPeaks;

    final used = <int>{};
    final tracked = <_RawPeak>[];
    for (final time in expected) {
      var bestIndex = -1;
      var bestDistance = windowMs + 1;
      for (var i = 0; i < rawPeaks.length; i++) {
        if (used.contains(i)) continue;
        final distance = (rawPeaks[i].timeMs - time).abs();
        if (distance <= windowMs && distance < bestDistance) {
          bestDistance = distance;
          bestIndex = i;
        }
      }
      if (bestIndex >= 0) {
        used.add(bestIndex);
        tracked.add(rawPeaks[bestIndex]);
        continue;
      }
      final recovered = _recoverPeak(analysis, time, windowMs, durationMs);
      if (recovered != null && recovered.onset >= support) {
        tracked.add(recovered);
      }
    }
    if (tracked.length < rawPeaks.length) return rawPeaks;
    tracked.sort((a, b) => a.timeMs.compareTo(b.timeMs));

    var maxEnergy = 0.0;
    var maxOnset = 0.0;
    for (final peak in tracked) {
      if (peak.energy > maxEnergy) maxEnergy = peak.energy;
      if (peak.onset > maxOnset) maxOnset = peak.onset;
    }
    if (maxEnergy <= 0.0) maxEnergy = 1.0;
    if (maxOnset <= 0.0) maxOnset = 1.0;
    return [
      for (final peak in tracked)
        _RawPeak(
          timeMs: peak.timeMs,
          onset: peak.onset,
          energy: peak.energy,
          normEnergy: clampDouble(peak.energy / maxEnergy, 0.0, 1.0),
          confidence: clampDouble(peak.onset / maxOnset, 0.0, 1.0),
        ),
    ];
  }

  _RawPeak? _recoverPeak(
    _OnsetAnalysis analysis,
    double expectedMs,
    double windowMs,
    double durationMs,
  ) {
    var best = -1;
    var bestOnset = -1.0;
    for (var i = 0; i < analysis.timesMs.length; i++) {
      if ((analysis.timesMs[i] - expectedMs).abs() > windowMs) continue;
      if (analysis.onset[i] > bestOnset) {
        bestOnset = analysis.onset[i];
        best = i;
      }
    }
    if (best < 0 || bestOnset <= 0.0) return null;
    final lo = math.max(0, best - 3);
    final hi = math.min(analysis.ste.length - 1, best + 3);
    var steIndex = best;
    var bestSte = -1.0;
    for (var i = lo; i <= hi; i++) {
      if (analysis.ste[i] > bestSte) {
        bestSte = analysis.ste[i];
        steIndex = i;
      }
    }
    var timeMs = analysis.timesMs[steIndex];
    if (steIndex > 0 && steIndex < analysis.ste.length - 1) {
      final y0 = analysis.ste[steIndex - 1];
      final y1 = analysis.ste[steIndex];
      final y2 = analysis.ste[steIndex + 1];
      final denom = y0 - 2 * y1 + y2;
      if (denom.abs() > 1e-18) {
        final hopMs = analysis.timesMs[steIndex] - analysis.timesMs[steIndex - 1];
        timeMs += clampDouble(0.5 * (y0 - y2) / denom, -1.0, 1.0) * hopMs;
      }
    }
    if (timeMs < 0.0) timeMs = 0.0;
    if (timeMs > durationMs) timeMs = durationMs;
    return _RawPeak(
      timeMs: timeMs,
      onset: bestOnset,
      energy: math.max(bestSte, 0.0),
    );
  }

  List<BeatMarkerItem> _buildMarkers({
    required List<_RawPeak> rawPeaks,
    required double bpm,
    required BeatTimeSignature timeSignature,
    required double durationMs,
  }) {
    final clipped = <_RawPeak>[];
    for (final peak in rawPeaks) {
      if (peak.timeMs < 0.0) continue;
      if (peak.timeMs > durationMs + 0.5) continue;
      final time = peak.timeMs > durationMs ? durationMs : peak.timeMs;
      clipped.add(
        _RawPeak(
          timeMs: time,
          onset: peak.onset,
          energy: peak.energy,
          normEnergy: peak.normEnergy,
          confidence: peak.confidence,
        ),
      );
    }
    if (clipped.isEmpty) return const <BeatMarkerItem>[];

    final beatsPerBar = timeSignature.beatsPerBar;
    var downbeatPhase = 0;
    if (bpm > 0 && clipped.length >= 2) {
      downbeatPhase = _selectDownbeatPhase(clipped, bpm, beatsPerBar);
    }

    final items = <BeatMarkerItem>[];
    if (bpm > 0 && clipped.length >= 2) {
      final periodMs = 60000.0 / bpm;
      final first = clipped.first.timeMs;
      // Phase `p` means the first downbeat sits near first + p * period.
      final firstDownbeatMs = first + downbeatPhase * periodMs;
      for (var i = 0; i < clipped.length; i++) {
        final peak = clipped[i];
        final relBeats = (peak.timeMs - firstDownbeatMs) / periodMs;
        final rounded = relBeats.round();
        var beatIndex = rounded % beatsPerBar;
        if (beatIndex < 0) beatIndex += beatsPerBar;
        final barIndex = rounded >= 0
            ? rounded ~/ beatsPerBar
            : -(((-rounded) + beatsPerBar - 1) ~/ beatsPerBar);
        items.add(
          BeatMarkerItem(
            timeMs: peak.timeMs,
            energy: peak.normEnergy,
            confidence: peak.confidence,
            isDownbeat: beatIndex == 0,
            beatIndex: beatIndex,
            barIndex: barIndex,
          ),
        );
      }
    } else {
      for (var i = 0; i < clipped.length; i++) {
        final peak = clipped[i];
        items.add(
          BeatMarkerItem(
            timeMs: peak.timeMs,
            energy: peak.normEnergy,
            confidence: peak.confidence,
            isDownbeat: false,
            beatIndex: i,
            barIndex: 0,
          ),
        );
      }
    }
    return items;
  }

  static int _selectDownbeatPhase(
    List<_RawPeak> peaks,
    double bpm,
    int beatsPerBar,
  ) {
    // Score each of the 0..beatsPerBar-1 phase offsets of a grid
    // anchored at the first peak. The phase with the greatest energy
    // (sum of peaks that land near a downbeat) wins; ties take 0.
    final periodMs = 60000.0 / bpm;
    final barMs = periodMs * beatsPerBar;
    final anchor = peaks.first.timeMs;
    var bestPhase = 0;
    var bestScore = -1.0;
    for (var phase = 0; phase < beatsPerBar; phase++) {
      final origin = anchor + phase * periodMs;
      var score = 0.0;
      for (final peak in peaks) {
        final rel = peak.timeMs - origin;
        final nearest = (rel / barMs).roundToDouble() * barMs;
        final err = (rel - nearest).abs();
        if (err <= periodMs * 0.25) {
          final closeness = 1.0 - err / (periodMs * 0.25);
          score += peak.normEnergy * closeness;
        }
      }
      if (score > bestScore + 1e-12) {
        bestScore = score;
        bestPhase = phase;
      }
    }
    return bestPhase;
  }
}

final class _OnsetAnalysis {
  const _OnsetAnalysis({
    required this.timesMs,
    required this.ste,
    required this.onset,
  });

  final List<double> timesMs;
  final List<double> ste;
  final List<double> onset;
}

final class _RawPeak {
  const _RawPeak({
    required this.timeMs,
    required this.onset,
    required this.energy,
    this.normEnergy = 0.0,
    this.confidence = 0.0,
  });

  final double timeMs;
  final double onset;
  final double energy;
  final double normEnergy;
  final double confidence;
}
