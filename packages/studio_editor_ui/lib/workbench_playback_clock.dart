/// Pure-Dart Web-safe playback clock and sequence frame-rate grid math
/// for Product Workbench live playback (PEC Slice L1 / G54).
///
/// Redlines:
/// - Zero `dart:io`, `dart:ffi`, `dart:isolate`, `Timer.`, `DateTime.now`,
///   `package:studio_sdk/studio_sdk.dart`, `package:flutter/material.dart`,
///   or hardcoded `Color(0x...)`.
/// - Audio clock uses ONLY native-confirmed `presentedSample`
///   (`clockSource == "pulse-service-noninterpolated"`), never Dart
///   interpolation.
/// - Fallback clock uses an injectable monotonic source and exposes the honest
///   label `无节目声音时钟`.
library;

import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/time.dart';

/// Explicit pure-Dart enum distinguishing the active playback clock source.
enum PlaybackClockSource {
  /// Driven by native-confirmed Pulse `presentedSample` (non-interpolated).
  audioPresentedSample,

  /// Driven by injectable monotonic fallback clock (no program audio / Web /
  /// Pulse unavailable).
  monotonicFallback,
}

/// Honest HUD/status label shown whenever playback runs on the monotonic
/// fallback clock without program audio.
const String kNoProgramAudioClockLabel = '无节目声音时钟';

/// Convert playhead microseconds to a delivery frame index using rational
/// [Rounding.floor], matching PEC G26-G52 `deliveryFrameIndexFromPlayheadUs`.
int sequenceFrameIndexForTimeUs({
  required int timeUs,
  required int fpsNum,
  required int fpsDen,
}) {
  if (timeUs <= 0) return 0;
  final fps = FrameRate(fpsNum, fpsDen);
  final time = Q(BigInt.from(timeUs), BigInt.from(1000000));
  final idx = fps.frameIndex(time, Rounding.floor).toInt();
  return idx < 0 ? 0 : idx;
}

/// Exact integer microsecond timestamp for delivery frame [frameIndex] on the
/// `fpsNum / fpsDen` sequence grid.
///
/// Uses ceiling rounding `ceil(k * 1_000_000 * fpsDen / fpsNum)` so that for
/// every `k >= 0` and every valid rational frame rate (including `24`, `25`,
/// `30`, `60`, `30000/1001`, `24000/1001`),
/// `sequenceFrameIndexForTimeUs(timeUs: sequenceFrameTimeUs(frameIndex: k)) == k`.
int sequenceFrameTimeUs({
  required int frameIndex,
  required int fpsNum,
  required int fpsDen,
}) {
  if (frameIndex <= 0) return 0;
  final num = BigInt.from(frameIndex) *
      BigInt.from(1000000) *
      BigInt.from(fpsDen);
  final den = BigInt.from(fpsNum);
  final ceilUs = (num + den - BigInt.one) ~/ den;
  return ceilUs.toInt();
}

/// Total delivery frame count for [durationUs] at `fpsNum / fpsDen`.
int sequenceFrameCountForDurationUs({
  required int durationUs,
  required int fpsNum,
  required int fpsDen,
}) {
  if (durationUs <= 0) return 0;
  final fps = FrameRate(fpsNum, fpsDen);
  final dur = Q(BigInt.from(durationUs), BigInt.from(1000000));
  final count = fps.frameIndex(dur, Rounding.ceil).toInt();
  return count < 0 ? 0 : count;
}

/// Delivery frame index for [playheadUs] within [durationUs] (clamped to the
/// last delivery frame at or past sequence end; null when [durationUs] <= 0).
int? deliveryFrameIndexForPlaybackUs({
  required int playheadUs,
  required int durationUs,
  required int fpsNum,
  required int fpsDen,
}) {
  final frameCount = sequenceFrameCountForDurationUs(
    durationUs: durationUs,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
  );
  if (frameCount <= 0) return null;
  if (playheadUs >= durationUs) return frameCount - 1;
  final idx = sequenceFrameIndexForTimeUs(
    timeUs: playheadUs,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
  );
  if (idx >= frameCount) return frameCount - 1;
  return idx < 0 ? 0 : idx;
}

/// Step forward by exactly 1 frame on the `fpsNum / fpsDen` sequence grid,
/// clamped to `[0, durationUs]`.
int stepForwardFrameUs({
  required int currentPlayheadUs,
  required int fpsNum,
  required int fpsDen,
  required int durationUs,
}) {
  if (durationUs <= 0) return 0;
  final clamped = currentPlayheadUs.clamp(0, durationUs);
  final currentFrame = sequenceFrameIndexForTimeUs(
    timeUs: clamped,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
  );
  final nextUs = sequenceFrameTimeUs(
    frameIndex: currentFrame + 1,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
  );
  return nextUs.clamp(0, durationUs);
}

/// Step backward by exactly 1 frame on the `fpsNum / fpsDen` sequence grid,
/// clamped to `[0, durationUs]`.
int stepBackwardFrameUs({
  required int currentPlayheadUs,
  required int fpsNum,
  required int fpsDen,
  required int durationUs,
}) {
  if (durationUs <= 0 || currentPlayheadUs <= 0) return 0;
  final clamped = currentPlayheadUs.clamp(0, durationUs);
  final currentFrame = sequenceFrameIndexForTimeUs(
    timeUs: clamped,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
  );
  if (currentFrame <= 0) return 0;
  final prevUs = sequenceFrameTimeUs(
    frameIndex: currentFrame - 1,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
  );
  return prevUs.clamp(0, durationUs);
}

/// Immutable result of one [WorkbenchPlaybackClock.sample] evaluation.
final class PlaybackClockTick {
  const PlaybackClockTick({
    required this.playheadUs,
    required this.deliveryFrameIndex,
    required this.source,
    required this.statusLabel,
    required this.reachedEnd,
  });

  final int playheadUs;
  final int? deliveryFrameIndex;
  final PlaybackClockSource source;
  final String? statusLabel;
  final bool reachedEnd;
}

/// Pure-Dart playback clock driving `playheadUs` and delivery frame selection.
///
/// Uses native-confirmed Pulse `presentedSample` when available and falls back
/// to an injectable monotonic clock (`Stopwatch` by default) with explicit
/// [kNoProgramAudioClockLabel] labeling when program audio is unavailable.
final class WorkbenchPlaybackClock {
  WorkbenchPlaybackClock({int Function()? monotonicNowUs})
      : _monotonicNowUs = monotonicNowUs ?? _defaultMonotonicClock();

  static int Function() _defaultMonotonicClock() {
    final sw = Stopwatch()..start();
    return () => sw.elapsedMicroseconds;
  }

  final int Function() _monotonicNowUs;

  bool _active = false;
  PlaybackClockSource _source = PlaybackClockSource.monotonicFallback;
  int _durationUs = 0;
  int _fpsNum = 30;
  int _fpsDen = 1;
  int _lastPlayheadUs = 0;

  int _audioAnchorSample = 0;
  int _audioAnchorPlayheadUs = 0;
  int _monotonicAnchorUs = 0;
  int _monotonicAnchorPlayheadUs = 0;

  bool get isActive => _active;
  PlaybackClockSource get source => _source;

  /// Honest status label: `无节目声音时钟` when in [PlaybackClockSource.monotonicFallback],
  /// null when driven by confirmed audio `presentedSample`.
  String? get statusLabel =>
      _source == PlaybackClockSource.monotonicFallback
          ? kNoProgramAudioClockLabel
          : null;

  /// Start or restart playback clock tracking from [startPlayheadUs].
  bool _audioAnchored = false;

  void start({
    required int startPlayheadUs,
    required int durationUs,
    required int fpsNum,
    required int fpsDen,
    PlaybackAudioStatus? initialAudioStatus,
    bool allowMonotonicFallback = true,
  }) {
    _durationUs = durationUs < 0 ? 0 : durationUs;
    _fpsNum = fpsNum > 0 ? fpsNum : 30;
    _fpsDen = fpsDen > 0 ? fpsDen : 1;
    _lastPlayheadUs = startPlayheadUs.clamp(0, _durationUs);
    _active = true;

    if (initialAudioStatus != null &&
        initialAudioStatus.hasConfirmedAudioClock) {
      _source = PlaybackClockSource.audioPresentedSample;
      _audioAnchorSample = initialAudioStatus.presentedSample;
      _audioAnchorPlayheadUs = _lastPlayheadUs;
      _audioAnchored = true;
    } else if (!allowMonotonicFallback) {
      // Program audio is expected to drive the clock: wait for confirmed
      // native presentedSample rather than racing ahead on monotonic fallback.
      _source = PlaybackClockSource.audioPresentedSample;
      _audioAnchored = false;
    } else {
      _source = PlaybackClockSource.monotonicFallback;
      _monotonicAnchorUs = _monotonicNowUs();
      _monotonicAnchorPlayheadUs = _lastPlayheadUs;
      _audioAnchored = false;
    }
  }

  /// Advance playback clock using the latest read-only [audioStatus] (if any).
  /// [playbackRate] is the J-K-L picture rate (L3/G56 rule 6): the picture
  /// advances at rate x clock time; negative rates move the picture back.
  /// Audio speed is not changed here.
  PlaybackClockTick sample({
    PlaybackAudioStatus? audioStatus,
    bool allowMonotonicFallback = true,
    int playbackRate = 1,
  }) {
    final rate = playbackRate == 0 ? 1 : playbackRate;
    if (!_active) {
      return PlaybackClockTick(
        playheadUs: _lastPlayheadUs,
        deliveryFrameIndex: deliveryFrameIndexForPlaybackUs(
          playheadUs: _lastPlayheadUs,
          durationUs: _durationUs,
          fpsNum: _fpsNum,
          fpsDen: _fpsDen,
        ),
        source: _source,
        statusLabel: statusLabel,
        reachedEnd: _durationUs > 0 && _lastPlayheadUs >= _durationUs,
      );
    }

    int candidateUs;
    if (audioStatus != null && audioStatus.hasConfirmedAudioClock) {
      if (_source != PlaybackClockSource.audioPresentedSample ||
          !_audioAnchored) {
        _source = PlaybackClockSource.audioPresentedSample;
        _audioAnchorSample = audioStatus.presentedSample;
        _audioAnchorPlayheadUs = _lastPlayheadUs;
        _audioAnchored = true;
      }
      final deltaSamples = audioStatus.presentedSample - _audioAnchorSample;
      final nonNegSamples = deltaSamples < 0 ? 0 : deltaSamples;
      final deltaUs = (nonNegSamples * 1000000) ~/ audioStatus.sampleRate;
      candidateUs = _audioAnchorPlayheadUs + deltaUs * rate;
    } else if (!allowMonotonicFallback) {
      // Program audio is active/expected: hold position until native confirms
      // presentedSample (never interpolate or race ahead in Dart).
      _source = PlaybackClockSource.audioPresentedSample;
      candidateUs = _lastPlayheadUs;
    } else {
      if (_source != PlaybackClockSource.monotonicFallback) {
        _source = PlaybackClockSource.monotonicFallback;
        _monotonicAnchorUs = _monotonicNowUs();
        _monotonicAnchorPlayheadUs = _lastPlayheadUs;
        _audioAnchored = false;
      }
      final elapsedUs = _monotonicNowUs() - _monotonicAnchorUs;
      final nonNegElapsed = elapsedUs < 0 ? 0 : elapsedUs;
      candidateUs = _monotonicAnchorPlayheadUs + nonNegElapsed * rate;
    }

    // Strictly monotonic advancement during forward playback; reverse
    // shuttle (negative rate) is strictly non-increasing.
    int nextUs;
    if (rate < 0) {
      nextUs = candidateUs > _lastPlayheadUs ? _lastPlayheadUs : candidateUs;
    } else {
      nextUs = candidateUs < _lastPlayheadUs ? _lastPlayheadUs : candidateUs;
    }
    final reachedEnd = (_durationUs > 0 && nextUs >= _durationUs) ||
        (rate < 0 && nextUs <= 0);
    final clampedUs = reachedEnd
        ? (rate < 0 ? 0 : _durationUs)
        : nextUs.clamp(0, _durationUs);
    _lastPlayheadUs = clampedUs;
    if (reachedEnd) {
      _active = false;
    }

    return PlaybackClockTick(
      playheadUs: clampedUs,
      deliveryFrameIndex: deliveryFrameIndexForPlaybackUs(
        playheadUs: clampedUs,
        durationUs: _durationUs,
        fpsNum: _fpsNum,
        fpsDen: _fpsDen,
      ),
      source: _source,
      statusLabel: statusLabel,
      reachedEnd: reachedEnd,
    );
  }

  /// Stop active playback tracking without resetting the last known source.
  void stop() {
    _active = false;
  }

  /// Reset clock state to stopped fallback.
  void reset() {
    _active = false;
    _source = PlaybackClockSource.monotonicFallback;
    _lastPlayheadUs = 0;
    _audioAnchorSample = 0;
    _audioAnchorPlayheadUs = 0;
    _monotonicAnchorUs = 0;
    _monotonicAnchorPlayheadUs = 0;
  }
}

/// Pure-Dart single-flight "drop-old-keep-latest" coalescer for high-frequency
/// playhead scrubbing and live parameter drags (PEC Slice L2 / G55).
///
/// Guarantees:
/// - At most ONE async task runs at any instant ([maxConcurrent] <= 1).
/// - Requests arriving while a task is in flight never launch a concurrent run;
///   they bump [generation], increment [coalescedCount], and mark [hasPending].
/// - As soon as the in-flight task finishes (or throws), if [hasPending] is
///   true and [canContinue] still holds, exactly ONE follow-up run starts to
///   settle on the latest target.
/// - Callers check [isCurrent] after every `await` so superseded runs never
///   overwrite state with stale frames.
final class SingleFlightLatestCoalescer {
  int _generation = 0;
  bool _inFlight = false;
  bool _pending = false;
  int _startedCount = 0;
  int _coalescedCount = 0;
  int _currentConcurrent = 0;
  int _maxConcurrent = 0;

  Future<void> Function(int generation)? _latestTask;
  bool Function()? _latestCanContinue;
  void Function(Object error, StackTrace stackTrace)? _latestOnError;

  bool get isInFlight => _inFlight;
  bool get hasPending => _pending;
  int get generation => _generation;
  int get startedCount => _startedCount;
  int get coalescedCount => _coalescedCount;
  int get maxConcurrent => _maxConcurrent;

  bool isCurrent(int generation) => generation == _generation;

  void request(
    Future<void> Function(int generation) task, {
    bool Function()? canContinue,
    void Function(Object error, StackTrace stackTrace)? onError,
  }) {
    _generation++;
    _latestTask = task;
    _latestCanContinue = canContinue;
    _latestOnError = onError;
    if (_inFlight) {
      _pending = true;
      _coalescedCount++;
      return;
    }
    _drain();
  }

  Future<void> _drain() async {
    if (_inFlight) return;
    _inFlight = true;
    try {
      while (true) {
        final canContinue = _latestCanContinue;
        if (canContinue != null && !canContinue()) {
          _pending = false;
          break;
        }
        final task = _latestTask;
        if (task == null) {
          _pending = false;
          break;
        }
        _pending = false;
        final gen = _generation;
        _startedCount++;
        _currentConcurrent++;
        if (_currentConcurrent > _maxConcurrent) {
          _maxConcurrent = _currentConcurrent;
        }
        try {
          await task(gen);
        } catch (error, stackTrace) {
          final handler = _latestOnError;
          if (handler != null) {
            handler(error, stackTrace);
          }
        } finally {
          _currentConcurrent--;
        }
        if (!_pending) break;
      }
    } finally {
      _inFlight = false;
    }
  }
}
