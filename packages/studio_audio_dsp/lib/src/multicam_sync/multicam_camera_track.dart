/// One camera's audio / timecode input to the sync engine.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'multicam_sync_units.dart';
import 'smpte_timecode.dart';

/// A single camera (or audio-recorder) track.
///
/// Supply either interleaved PCM ([samples] + [sampleRateHz] +
/// [channelCount]) or a pre-extracted RMS envelope
/// ([rmsEnvelope] + [envelopeHopMs]). PCM is preferred when both
/// are present. [startTimecode] is optional and used by the
/// `timecode_first` / `hybrid_verify` strategies.
///
/// [durationMs] is the length of this camera's media. When PCM is
/// provided it must match the sample count (within one sample).
final class MulticamCameraTrack {
  MulticamCameraTrack({
    required this.cameraId,
    required double durationMs,
    this.sampleRateHz,
    this.channelCount,
    List<double>? samples,
    List<double>? rmsEnvelope,
    double? envelopeHopMs,
    this.startTimecode,
  }) : durationMs = canonicalizeSyncDouble(durationMs, 'durationMs'),
       samples = samples == null ? null : List<double>.unmodifiable(samples),
       rmsEnvelope = rmsEnvelope == null
           ? null
           : List<double>.unmodifiable(rmsEnvelope),
       envelopeHopMs = envelopeHopMs == null
           ? null
           : canonicalizeSyncDouble(envelopeHopMs, 'envelopeHopMs') {
    _validate();
  }

  static const jsonKeys = <String>[
    'cameraId',
    'durationMs',
    'sampleRateHz',
    'channelCount',
    'samples',
    'rmsEnvelope',
    'envelopeHopMs',
    'startTimecode',
  ];

  final String cameraId;
  final double durationMs;
  final int? sampleRateHz;
  final int? channelCount;
  final List<double>? samples;
  final List<double>? rmsEnvelope;
  final double? envelopeHopMs;
  final SmpteTimecode? startTimecode;

  bool get hasPcm => samples != null && samples!.isNotEmpty;

  bool get hasEnvelope => rmsEnvelope != null && rmsEnvelope!.isNotEmpty;

  bool get hasAudio => hasPcm || hasEnvelope;

  bool get hasTimecode => startTimecode != null;

  int get resolvedChannelCount => channelCount ?? 1;

  void _validate() {
    requireNonEmpty(cameraId, 'cameraId');
    requireFinite(durationMs, 'durationMs');
    if (durationMs <= 0 || durationMs > multicamDurationMsMax) {
      throw ArgumentError.value(
        durationMs,
        'durationMs',
        'must be in 0 (exclusive)..$multicamDurationMsMax',
      );
    }
    final pcm = samples;
    final rate = sampleRateHz;
    final channels = channelCount;
    if (pcm != null) {
      if (rate == null) {
        throw ArgumentError(
          'sampleRateHz is required when samples are provided',
        );
      }
      if (rate < multicamSampleRateHzMin || rate > multicamSampleRateHzMax) {
        throw ArgumentError.value(
          rate,
          'sampleRateHz',
          'must be in $multicamSampleRateHzMin..$multicamSampleRateHzMax',
        );
      }
      final ch = channels ?? 1;
      if (ch < 1) {
        throw ArgumentError.value(ch, 'channelCount', 'must be >= 1');
      }
      if (pcm.isEmpty) {
        throw ArgumentError.value(pcm, 'samples', 'must not be empty');
      }
      if (pcm.length % ch != 0) {
        throw ArgumentError.value(
          pcm.length,
          'samples.length',
          'must be divisible by channelCount ($ch)',
        );
      }
      for (var i = 0; i < pcm.length; i++) {
        if (!pcm[i].isFinite) {
          throw ArgumentError.value(pcm[i], 'samples[$i]', 'must be finite');
        }
      }
      final derivedMs = (pcm.length / ch) * 1000.0 / rate;
      if ((derivedMs - durationMs).abs() > 1000.0 / rate + 0.5) {
        throw ArgumentError.value(
          durationMs,
          'durationMs',
          'must match the PCM length (${formatCanonicalDouble(derivedMs)} ms)',
        );
      }
    } else if (rate != null) {
      if (rate < multicamSampleRateHzMin || rate > multicamSampleRateHzMax) {
        throw ArgumentError.value(
          rate,
          'sampleRateHz',
          'must be in $multicamSampleRateHzMin..$multicamSampleRateHzMax',
        );
      }
    }
    if (channels != null && channels < 1) {
      throw ArgumentError.value(channels, 'channelCount', 'must be >= 1');
    }
    final envelope = rmsEnvelope;
    final hop = envelopeHopMs;
    if (envelope != null) {
      if (envelope.isEmpty) {
        throw ArgumentError.value(envelope, 'rmsEnvelope', 'must not be empty');
      }
      for (var i = 0; i < envelope.length; i++) {
        if (!envelope[i].isFinite) {
          throw ArgumentError.value(
            envelope[i],
            'rmsEnvelope[$i]',
            'must be finite',
          );
        }
      }
      if (hop == null) {
        throw ArgumentError(
          'envelopeHopMs is required when rmsEnvelope is provided',
        );
      }
      requireInRange(
        hop,
        'envelopeHopMs',
        multicamEnvelopeHopMsMin,
        multicamEnvelopeHopMsMax,
      );
    } else if (hop != null) {
      requireInRange(
        hop,
        'envelopeHopMs',
        multicamEnvelopeHopMsMin,
        multicamEnvelopeHopMsMax,
      );
    }
  }

  Map<String, Object?> toJson() => {
    'cameraId': cameraId,
    'durationMs': durationMs,
    'sampleRateHz': sampleRateHz,
    'channelCount': channelCount,
    'samples': samples,
    'rmsEnvelope': rmsEnvelope,
    'envelopeHopMs': envelopeHopMs,
    'startTimecode': startTimecode?.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalSyncJson(toJson());

  static MulticamCameraTrack fromJson(Map<String, Object?> json) {
    final samplesRaw = json['samples'];
    final envelopeRaw = json['rmsEnvelope'];
    return MulticamCameraTrack(
      cameraId: requireJsonStringArg(json, 'cameraId'),
      durationMs: requireJsonFiniteArg(json, 'durationMs'),
      sampleRateHz: requireJsonNullableIntArg(json, 'sampleRateHz'),
      channelCount: requireJsonNullableIntArg(json, 'channelCount'),
      samples: samplesRaw == null ? null : requireJsonFiniteListArg(json, 'samples'),
      rmsEnvelope: envelopeRaw == null
          ? null
          : requireJsonFiniteListArg(json, 'rmsEnvelope'),
      envelopeHopMs: requireJsonNullableFiniteArg(json, 'envelopeHopMs'),
      startTimecode: _timecodeFromJson(json),
    );
  }

  static SmpteTimecode? _timecodeFromJson(Map<String, Object?> json) {
    final raw = requireJsonNullableMapArg(json, 'startTimecode');
    if (raw == null) return null;
    return SmpteTimecode.fromJson(raw);
  }

  static MulticamCameraTrack fromCanonicalJson(String encoded) {
    return MulticamCameraTrack.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'camera'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MulticamCameraTrack &&
        other.cameraId == cameraId &&
        other.durationMs == durationMs &&
        other.sampleRateHz == sampleRateHz &&
        other.channelCount == channelCount &&
        listEquals(other.samples ?? const <double>[], samples ?? const <double>[]) &&
        (other.samples == null) == (samples == null) &&
        listEquals(
          other.rmsEnvelope ?? const <double>[],
          rmsEnvelope ?? const <double>[],
        ) &&
        (other.rmsEnvelope == null) == (rmsEnvelope == null) &&
        other.envelopeHopMs == envelopeHopMs &&
        other.startTimecode == startTimecode;
  }

  @override
  int get hashCode => Object.hash(
    cameraId,
    durationMs,
    sampleRateHz,
    channelCount,
    samples == null ? 0 : Object.hashAll(samples!),
    rmsEnvelope == null ? 0 : Object.hashAll(rmsEnvelope!),
    envelopeHopMs,
    startTimecode,
  );
}
