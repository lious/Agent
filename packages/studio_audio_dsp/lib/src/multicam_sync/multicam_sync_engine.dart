/// Multicam timecode + audio-envelope alignment engine.
/// Web-safe: no dart:io.
library;

import 'camera_sync_alignment.dart';
import 'common_overlap_window.dart';
import 'multicam_camera_track.dart';
import 'multicam_sync_config.dart';
import 'multicam_sync_drift_warning.dart';
import 'multicam_sync_method.dart';
import 'multicam_sync_plan.dart';
import 'multicam_sync_strategy.dart';
import 'multicam_sync_units.dart';
import 'normalized_cross_correlation.dart';

/// Deterministic 2–8 camera alignment planner.
///
/// See `multicam_sync_units.dart` for the offset sign convention.
/// This class never touches the filesystem; callers (and the E2E
/// runner) feed PCM or precomputed RMS envelopes in memory.
final class MulticamSyncEngine {
  const MulticamSyncEngine({
    this.correlator = const NormalizedCrossCorrelation(),
  });

  final NormalizedCrossCorrelation correlator;

  /// Align [cameras] onto a shared timeline using [config].
  ///
  /// Throws [ArgumentError] when the camera count is outside 2–8,
  /// a `cameraId` is repeated, or [MulticamSyncConfig.referenceCameraId]
  /// does not match a provided track.
  MulticamSyncPlan sync({
    required MulticamSyncConfig config,
    required List<MulticamCameraTrack> cameras,
  }) {
    _validateCameras(config, cameras);
    final referenceId = config.referenceCameraId ?? cameras.first.cameraId;
    final reference = _byId(cameras, referenceId);

    final raw = <String, _RawAlignment>{
      referenceId: const _RawAlignment(
        relativeOffsetMs: 0.0,
        confidence: 1.0,
        methodUsed: MulticamSyncMethod.reference,
        warnings: [],
      ),
    };
    for (final camera in cameras) {
      if (camera.cameraId == referenceId) continue;
      raw[camera.cameraId] = _alignSecondary(
        config: config,
        reference: reference,
        camera: camera,
      );
    }

    var earliest = 0.0;
    for (final alignment in raw.values) {
      if (alignment.relativeOffsetMs < earliest) {
        earliest = alignment.relativeOffsetMs;
      }
    }

    final alignments = <CameraSyncAlignment>[
      for (final camera in cameras)
        _toAlignment(
          config: config,
          camera: camera,
          raw: raw[camera.cameraId]!,
          earliestOffsetMs: earliest,
        ),
    ];
    final overlap = CommonOverlapWindow.fromRanges(
      ranges: [
        for (final alignment in alignments)
          (alignment.timelineStartMs, alignment.timelineEndMs),
      ],
    );
    final driftWarnings = [
      for (final alignment in alignments) ...alignment.warnings,
    ];
    return MulticamSyncPlan(
      config: config,
      referenceCameraId: referenceId,
      alignments: alignments,
      driftWarnings: driftWarnings,
      commonOverlap: overlap,
    );
  }

  _RawAlignment _alignSecondary({
    required MulticamSyncConfig config,
    required MulticamCameraTrack reference,
    required MulticamCameraTrack camera,
  }) {
    final strategy = config.strategy;
    final timecodeOffset = _timecodeOffsetMs(config, reference, camera);
    final audio = _audioEstimate(config, reference, camera);

    switch (strategy) {
      case MulticamSyncStrategy.timecodeFirst:
        if (timecodeOffset != null) {
          return _RawAlignment(
            relativeOffsetMs: timecodeOffset,
            confidence: 1.0,
            methodUsed: MulticamSyncMethod.timecode,
            warnings: const [],
          );
        }
        if (audio != null) {
          return _fromAudio(
            config: config,
            cameraId: camera.cameraId,
            estimate: audio,
            method: MulticamSyncMethod.audioWaveformXcorr,
            timecodeOffsetMs: null,
          );
        }
        throw ArgumentError.value(
          camera.cameraId,
          'cameras',
          'has neither a start timecode nor audio for timecode_first',
        );
      case MulticamSyncStrategy.audioWaveformXcorr:
        if (audio == null) {
          throw ArgumentError.value(
            camera.cameraId,
            'cameras',
            'has no PCM or RMS envelope for audio_waveform_xcorr',
          );
        }
        return _fromAudio(
          config: config,
          cameraId: camera.cameraId,
          estimate: audio,
          method: MulticamSyncMethod.audioWaveformXcorr,
          timecodeOffsetMs: null,
        );
      case MulticamSyncStrategy.hybridVerify:
        if (audio != null && audio.hasSufficientEnergy) {
          final method = timecodeOffset != null
              ? MulticamSyncMethod.hybridVerify
              : MulticamSyncMethod.audioWaveformXcorr;
          return _fromAudio(
            config: config,
            cameraId: camera.cameraId,
            estimate: audio,
            method: method,
            timecodeOffsetMs: timecodeOffset,
          );
        }
        if (timecodeOffset != null) {
          final warnings = <MulticamSyncDriftWarning>[
            if (audio != null && !audio.hasSufficientEnergy)
              MulticamSyncDriftWarning(
                cameraId: camera.cameraId,
                kind: MulticamSyncDriftKind.insufficientAudioEnergy,
                message:
                    'audio envelope lacked energy; falling back to SMPTE '
                    'timecode for ${camera.cameraId}',
                measuredDeltaMs: 0.0,
                thresholdMs: config.minConfidence,
              ),
          ];
          return _RawAlignment(
            relativeOffsetMs: timecodeOffset,
            confidence: 1.0,
            methodUsed: MulticamSyncMethod.timecode,
            warnings: warnings,
          );
        }
        if (audio != null) {
          return _fromAudio(
            config: config,
            cameraId: camera.cameraId,
            estimate: audio,
            method: MulticamSyncMethod.audioWaveformXcorr,
            timecodeOffsetMs: null,
          );
        }
        throw ArgumentError.value(
          camera.cameraId,
          'cameras',
          'has neither a start timecode nor audio for hybrid_verify',
        );
    }
  }

  _RawAlignment _fromAudio({
    required MulticamSyncConfig config,
    required String cameraId,
    required XcorrDelayEstimate estimate,
    required MulticamSyncMethod method,
    required double? timecodeOffsetMs,
  }) {
    final warnings = <MulticamSyncDriftWarning>[];
    if (!estimate.hasSufficientEnergy) {
      warnings.add(
        MulticamSyncDriftWarning(
          cameraId: cameraId,
          kind: MulticamSyncDriftKind.insufficientAudioEnergy,
          message:
              'audio envelope lacked energy; offset defaults to 0 ms '
              'for $cameraId',
          measuredDeltaMs: 0.0,
          thresholdMs: config.minConfidence,
        ),
      );
    } else if (estimate.confidence < config.minConfidence) {
      warnings.add(
        MulticamSyncDriftWarning(
          cameraId: cameraId,
          kind: MulticamSyncDriftKind.lowConfidence,
          message:
              'audio NCC confidence ${formatCanonicalDouble(estimate.confidence)} '
              'is below ${formatCanonicalDouble(config.minConfidence)} '
              'for $cameraId',
          measuredDeltaMs: estimate.confidence,
          thresholdMs: config.minConfidence,
          primaryValueMs: estimate.confidence,
        ),
      );
    }
    if (timecodeOffsetMs != null && estimate.hasSufficientEnergy) {
      final delta = (estimate.offsetMs - timecodeOffsetMs).abs();
      if (delta > config.driftWarningThresholdMs) {
        warnings.add(
          MulticamSyncDriftWarning(
            cameraId: cameraId,
            kind: MulticamSyncDriftKind.timecodeAudioMismatch,
            message:
                'SMPTE offset ${formatCanonicalDouble(timecodeOffsetMs)} ms '
                'and audio NCC ${formatCanonicalDouble(estimate.offsetMs)} ms '
                'differ by ${formatCanonicalDouble(delta)} ms on $cameraId',
            measuredDeltaMs: delta,
            thresholdMs: config.driftWarningThresholdMs,
            primaryValueMs: timecodeOffsetMs,
            secondaryValueMs: estimate.offsetMs,
          ),
        );
      }
    }
    if (method == MulticamSyncMethod.hybridVerify ||
        config.strategy == MulticamSyncStrategy.hybridVerify) {
      final halfDelta = estimate.halfDeltaMs;
      if (halfDelta != null && halfDelta > config.driftWarningThresholdMs) {
        warnings.add(
          MulticamSyncDriftWarning(
            cameraId: cameraId,
            kind: MulticamSyncDriftKind.clockDrift,
            message:
                'first/second-half audio offsets differ by '
                '${formatCanonicalDouble(halfDelta)} ms on $cameraId',
            measuredDeltaMs: halfDelta,
            thresholdMs: config.driftWarningThresholdMs,
            primaryValueMs: estimate.firstHalfOffsetMs,
            secondaryValueMs: estimate.secondHalfOffsetMs,
          ),
        );
      }
    }
    return _RawAlignment(
      relativeOffsetMs: estimate.offsetMs,
      confidence: estimate.confidence,
      methodUsed: method,
      warnings: warnings,
    );
  }

  double? _timecodeOffsetMs(
    MulticamSyncConfig config,
    MulticamCameraTrack reference,
    MulticamCameraTrack camera,
  ) {
    final refTc = reference.startTimecode;
    final otherTc = camera.startTimecode;
    if (refTc == null || otherTc == null) return null;
    refTc.validateAgainstFrameRate(config.frameRate);
    otherTc.validateAgainstFrameRate(config.frameRate);
    return otherTc.offsetMsFrom(refTc, config.frameRate);
  }

  XcorrDelayEstimate? _audioEstimate(
    MulticamSyncConfig config,
    MulticamCameraTrack reference,
    MulticamCameraTrack camera,
  ) {
    final refEnvelope = _envelopeOf(config, reference);
    final otherEnvelope = _envelopeOf(config, camera);
    if (refEnvelope == null || otherEnvelope == null) return null;
    return correlator.estimateDelay(
      referenceEnvelope: refEnvelope,
      otherEnvelope: otherEnvelope,
      hopMs: config.envelopeHopMs,
      maxSearchOffsetMs: config.maxSearchOffsetMs,
      computeHalves: true,
    );
  }

  List<double>? _envelopeOf(
    MulticamSyncConfig config,
    MulticamCameraTrack camera,
  ) {
    if (camera.hasPcm) {
      return correlator.extractRmsEnvelope(
        samples: camera.samples!,
        sampleRateHz: camera.sampleRateHz!,
        channelCount: camera.resolvedChannelCount,
        hopMs: config.envelopeHopMs,
      );
    }
    if (camera.hasEnvelope) {
      final hop = camera.envelopeHopMs;
      if (hop == null) {
        throw ArgumentError.value(
          camera.cameraId,
          'cameras',
          'rmsEnvelope requires envelopeHopMs',
        );
      }
      if ((hop - config.envelopeHopMs).abs() > 1e-9) {
        throw ArgumentError.value(
          hop,
          'envelopeHopMs',
          'must match config.envelopeHopMs '
              '(${formatCanonicalDouble(config.envelopeHopMs)}) '
              'for ${camera.cameraId}',
        );
      }
      return camera.rmsEnvelope;
    }
    return null;
  }

  CameraSyncAlignment _toAlignment({
    required MulticamSyncConfig config,
    required MulticamCameraTrack camera,
    required _RawAlignment raw,
    required double earliestOffsetMs,
  }) {
    final relative = raw.relativeOffsetMs;
    return CameraSyncAlignment(
      cameraId: camera.cameraId,
      isReference: raw.methodUsed == MulticamSyncMethod.reference,
      relativeOffsetMs: relative,
      offsetFrames: relative * config.frameRate / 1000.0,
      timelineStartMs: relative - earliestOffsetMs,
      durationMs: camera.durationMs,
      confidence: raw.confidence,
      methodUsed: raw.methodUsed,
      meetsConfidenceThreshold: raw.confidence >= config.minConfidence,
      warnings: raw.warnings,
    );
  }
}

void _validateCameras(
  MulticamSyncConfig config,
  List<MulticamCameraTrack> cameras,
) {
  if (cameras.length < multicamCameraCountMin ||
      cameras.length > multicamCameraCountMax) {
    throw ArgumentError.value(
      cameras.length,
      'cameras.length',
      'must be in $multicamCameraCountMin..$multicamCameraCountMax',
    );
  }
  final ids = <String>{};
  for (final camera in cameras) {
    if (!ids.add(camera.cameraId)) {
      throw ArgumentError.value(
        camera.cameraId,
        'cameras',
        'duplicate cameraId',
      );
    }
  }
  final referenceId = config.referenceCameraId;
  if (referenceId != null && !ids.contains(referenceId)) {
    throw ArgumentError.value(
      referenceId,
      'referenceCameraId',
      'does not match any camera',
    );
  }
}

MulticamCameraTrack _byId(List<MulticamCameraTrack> cameras, String id) {
  for (final camera in cameras) {
    if (camera.cameraId == id) return camera;
  }
  throw ArgumentError.value(id, 'referenceCameraId', 'does not match any camera');
}

final class _RawAlignment {
  const _RawAlignment({
    required this.relativeOffsetMs,
    required this.confidence,
    required this.methodUsed,
    required this.warnings,
  });

  final double relativeOffsetMs;
  final double confidence;
  final MulticamSyncMethod methodUsed;
  final List<MulticamSyncDriftWarning> warnings;
}
