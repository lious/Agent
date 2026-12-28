/// Shared pure-Dart program audio mixer specification, stateful per-track
/// block strip processor, and post-bus-mix two-pass LUFS normalizer.
///
/// Web-safe: no `dart:io`. Shared by desktop monitor playback, desktop
/// video+audio / audio-only offline export, and mixer panel offline evaluation.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'buffer.dart';
import 'compressor.dart';
import 'ducking.dart';
import 'eq.dart';
import 'limiter.dart';
import 'loudness_meter.dart';
import 'noise_gate.dart';

double _requireFiniteInRange(
  Object? raw, {
  required double defaultValue,
  required double min,
  required double max,
  required String field,
}) {
  if (raw == null) {
    if (!defaultValue.isFinite || defaultValue < min || defaultValue > max) {
      throw StudioException('AUDIO_PARAMETER_RANGE', field);
    }
    return defaultValue;
  }
  if (raw is! num) {
    throw StudioException('AUDIO_PARAMETER_RANGE', field);
  }
  final v = raw.toDouble();
  if (!v.isFinite || v < min || v > max) {
    throw StudioException('AUDIO_PARAMETER_RANGE', field);
  }
  return v;
}

bool _requireBool(Object? raw, {required bool defaultValue, required String field}) {
  if (raw == null) return defaultValue;
  if (raw is! bool) {
    throw StudioException('AUDIO_PARAMETER_RANGE', field);
  }
  return raw;
}

String _fmtNum(double v) {
  final normalized = v == 0 ? 0.0 : v;
  return normalized.toStringAsFixed(6);
}

/// Mixer cosine pan law used for track-level pan across monitor, desktop
/// export, and mixer panel `evaluateTimelineMix()`.
/// Bus-level pan continues to use `stereoBalance` in `mix48k`.
({double left, double right}) programTrackCosinePanGains(double pan) {
  if (!pan.isFinite || pan < -1.0 || pan > 1.0) {
    throw const StudioException('AUDIO_PARAMETER_RANGE', 'pan');
  }
  final left = pan <= 0 ? 1.0 : math.cos(pan * math.pi / 2);
  final right = pan >= 0 ? 1.0 : math.cos(-pan * math.pi / 2);
  return (left: left, right: right);
}

/// Single audio track mixer channel-strip specification.
final class ProgramAudioTrackStripSpec {
  ProgramAudioTrackStripSpec({
    this.faderDb = 0.0,
    this.pan = 0.0,
    this.eqEnabled = false,
    this.eqLowFreq = 100.0,
    this.eqLowGain = 0.0,
    this.eqLowQ = 0.707,
    this.eqMidFreq = 1000.0,
    this.eqMidGain = 0.0,
    this.eqMidQ = 1.0,
    this.eqHighFreq = 8000.0,
    this.eqHighGain = 0.0,
    this.eqHighQ = 0.707,
    this.compressorEnabled = false,
    this.compThreshold = -20.0,
    this.compRatio = 4.0,
    this.compAttack = 10.0,
    this.compRelease = 100.0,
    this.gateEnabled = false,
    this.gateThreshold = -50.0,
  }) {
    _validate();
  }

  final double faderDb;
  final double pan;
  final bool eqEnabled;
  final double eqLowFreq;
  final double eqLowGain;
  final double eqLowQ;
  final double eqMidFreq;
  final double eqMidGain;
  final double eqMidQ;
  final double eqHighFreq;
  final double eqHighGain;
  final double eqHighQ;
  final bool compressorEnabled;
  final double compThreshold;
  final double compRatio;
  final double compAttack;
  final double compRelease;
  final bool gateEnabled;
  final double gateThreshold;

  void _validate() {
    _requireFiniteInRange(faderDb, defaultValue: 0.0, min: -96.0, max: 12.0, field: 'faderDb');
    _requireFiniteInRange(pan, defaultValue: 0.0, min: -1.0, max: 1.0, field: 'pan');
    _requireFiniteInRange(eqLowFreq, defaultValue: 100.0, min: 20.0, max: 500.0, field: 'eqLowFreq');
    _requireFiniteInRange(eqLowGain, defaultValue: 0.0, min: -24.0, max: 24.0, field: 'eqLowGain');
    _requireFiniteInRange(eqLowQ, defaultValue: 0.707, min: 0.1, max: 10.0, field: 'eqLowQ');
    _requireFiniteInRange(eqMidFreq, defaultValue: 1000.0, min: 200.0, max: 5000.0, field: 'eqMidFreq');
    _requireFiniteInRange(eqMidGain, defaultValue: 0.0, min: -24.0, max: 24.0, field: 'eqMidGain');
    _requireFiniteInRange(eqMidQ, defaultValue: 1.0, min: 0.1, max: 10.0, field: 'eqMidQ');
    _requireFiniteInRange(eqHighFreq, defaultValue: 8000.0, min: 2000.0, max: 16000.0, field: 'eqHighFreq');
    _requireFiniteInRange(eqHighGain, defaultValue: 0.0, min: -24.0, max: 24.0, field: 'eqHighGain');
    _requireFiniteInRange(eqHighQ, defaultValue: 0.707, min: 0.1, max: 10.0, field: 'eqHighQ');
    _requireFiniteInRange(compThreshold, defaultValue: -20.0, min: -60.0, max: 0.0, field: 'compThreshold');
    _requireFiniteInRange(compRatio, defaultValue: 4.0, min: 1.0, max: 20.0, field: 'compRatio');
    _requireFiniteInRange(compAttack, defaultValue: 10.0, min: 0.1, max: 200.0, field: 'compAttack');
    _requireFiniteInRange(compRelease, defaultValue: 100.0, min: 1.0, max: 1000.0, field: 'compRelease');
    _requireFiniteInRange(gateThreshold, defaultValue: -50.0, min: -80.0, max: 0.0, field: 'gateThreshold');
  }

  /// True when fader is 0 dB, pan is center, and EQ/compressor/gate are all off.
  bool get isIdentity =>
      faderDb == 0.0 &&
      pan == 0.0 &&
      !eqEnabled &&
      !compressorEnabled &&
      !gateEnabled;

  factory ProgramAudioTrackStripSpec.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const StudioException('AUDIO_PARAMETER_RANGE', 'trackStrip');
    }
    return ProgramAudioTrackStripSpec(
      faderDb: _requireFiniteInRange(
        raw['faderDb'],
        defaultValue: 0.0,
        min: -96.0,
        max: 12.0,
        field: 'faderDb',
      ),
      pan: _requireFiniteInRange(
        raw['pan'],
        defaultValue: 0.0,
        min: -1.0,
        max: 1.0,
        field: 'pan',
      ),
      eqEnabled: _requireBool(raw['eqEnabled'], defaultValue: false, field: 'eqEnabled'),
      eqLowFreq: _requireFiniteInRange(raw['eqLowFreq'], defaultValue: 100.0, min: 20.0, max: 500.0, field: 'eqLowFreq'),
      eqLowGain: _requireFiniteInRange(raw['eqLowGain'], defaultValue: 0.0, min: -24.0, max: 24.0, field: 'eqLowGain'),
      eqLowQ: _requireFiniteInRange(raw['eqLowQ'], defaultValue: 0.707, min: 0.1, max: 10.0, field: 'eqLowQ'),
      eqMidFreq: _requireFiniteInRange(raw['eqMidFreq'], defaultValue: 1000.0, min: 200.0, max: 5000.0, field: 'eqMidFreq'),
      eqMidGain: _requireFiniteInRange(raw['eqMidGain'], defaultValue: 0.0, min: -24.0, max: 24.0, field: 'eqMidGain'),
      eqMidQ: _requireFiniteInRange(raw['eqMidQ'], defaultValue: 1.0, min: 0.1, max: 10.0, field: 'eqMidQ'),
      eqHighFreq: _requireFiniteInRange(raw['eqHighFreq'], defaultValue: 8000.0, min: 2000.0, max: 16000.0, field: 'eqHighFreq'),
      eqHighGain: _requireFiniteInRange(raw['eqHighGain'], defaultValue: 0.0, min: -24.0, max: 24.0, field: 'eqHighGain'),
      eqHighQ: _requireFiniteInRange(raw['eqHighQ'], defaultValue: 0.707, min: 0.1, max: 10.0, field: 'eqHighQ'),
      compressorEnabled: _requireBool(raw['compressorEnabled'], defaultValue: false, field: 'compressorEnabled'),
      compThreshold: _requireFiniteInRange(raw['compThreshold'], defaultValue: -20.0, min: -60.0, max: 0.0, field: 'compThreshold'),
      compRatio: _requireFiniteInRange(raw['compRatio'], defaultValue: 4.0, min: 1.0, max: 20.0, field: 'compRatio'),
      compAttack: _requireFiniteInRange(raw['compAttack'], defaultValue: 10.0, min: 0.1, max: 200.0, field: 'compAttack'),
      compRelease: _requireFiniteInRange(raw['compRelease'], defaultValue: 100.0, min: 1.0, max: 1000.0, field: 'compRelease'),
      gateEnabled: _requireBool(raw['gateEnabled'], defaultValue: false, field: 'gateEnabled'),
      gateThreshold: _requireFiniteInRange(raw['gateThreshold'], defaultValue: -50.0, min: -80.0, max: 0.0, field: 'gateThreshold'),
    );
  }

  /// Parse from workbench `data['mixer'][trackId]` map, falling back to
  /// [fallbackTrackGainDb] when `gain` is not explicitly saved.
  factory ProgramAudioTrackStripSpec.fromWorkbenchMixerMap(
    Object? raw, {
    double fallbackTrackGainDb = 0.0,
  }) {
    if (raw != null && raw is! Map) {
      throw const StudioException('AUDIO_PARAMETER_RANGE', 'mixerTrack');
    }
    final m = raw is Map ? raw : const <Object?, Object?>{};
    return ProgramAudioTrackStripSpec(
      faderDb: _requireFiniteInRange(
        m['gain'],
        defaultValue: fallbackTrackGainDb,
        min: -96.0,
        max: 12.0,
        field: 'faderDb',
      ),
      pan: _requireFiniteInRange(
        m['pan'],
        defaultValue: 0.0,
        min: -1.0,
        max: 1.0,
        field: 'pan',
      ),
      eqEnabled: _requireBool(m['eq'], defaultValue: false, field: 'eqEnabled'),
      eqLowFreq: _requireFiniteInRange(m['eqLowFreq'], defaultValue: 100.0, min: 20.0, max: 500.0, field: 'eqLowFreq'),
      eqLowGain: _requireFiniteInRange(m['eqLowGain'], defaultValue: 0.0, min: -24.0, max: 24.0, field: 'eqLowGain'),
      eqLowQ: _requireFiniteInRange(m['eqLowQ'], defaultValue: 0.707, min: 0.1, max: 10.0, field: 'eqLowQ'),
      eqMidFreq: _requireFiniteInRange(m['eqMidFreq'], defaultValue: 1000.0, min: 200.0, max: 5000.0, field: 'eqMidFreq'),
      eqMidGain: _requireFiniteInRange(m['eqMidGain'], defaultValue: 0.0, min: -24.0, max: 24.0, field: 'eqMidGain'),
      eqMidQ: _requireFiniteInRange(m['eqMidQ'], defaultValue: 1.0, min: 0.1, max: 10.0, field: 'eqMidQ'),
      eqHighFreq: _requireFiniteInRange(m['eqHighFreq'], defaultValue: 8000.0, min: 2000.0, max: 16000.0, field: 'eqHighFreq'),
      eqHighGain: _requireFiniteInRange(m['eqHighGain'], defaultValue: 0.0, min: -24.0, max: 24.0, field: 'eqHighGain'),
      eqHighQ: _requireFiniteInRange(m['eqHighQ'], defaultValue: 0.707, min: 0.1, max: 10.0, field: 'eqHighQ'),
      compressorEnabled: _requireBool(m['compressor'], defaultValue: false, field: 'compressorEnabled'),
      compThreshold: _requireFiniteInRange(m['compThreshold'], defaultValue: -20.0, min: -60.0, max: 0.0, field: 'compThreshold'),
      compRatio: _requireFiniteInRange(m['compRatio'], defaultValue: 4.0, min: 1.0, max: 20.0, field: 'compRatio'),
      compAttack: _requireFiniteInRange(m['compAttack'], defaultValue: 10.0, min: 0.1, max: 200.0, field: 'compAttack'),
      compRelease: _requireFiniteInRange(m['compRelease'], defaultValue: 100.0, min: 1.0, max: 1000.0, field: 'compRelease'),
      gateEnabled: _requireBool(m['gate'], defaultValue: false, field: 'gateEnabled'),
      gateThreshold: _requireFiniteInRange(m['gateThreshold'], defaultValue: -50.0, min: -80.0, max: 0.0, field: 'gateThreshold'),
    );
  }

  Map<String, dynamic> toJson() => {
    'faderDb': faderDb,
    'pan': pan,
    'eqEnabled': eqEnabled,
    'eqLowFreq': eqLowFreq,
    'eqLowGain': eqLowGain,
    'eqLowQ': eqLowQ,
    'eqMidFreq': eqMidFreq,
    'eqMidGain': eqMidGain,
    'eqMidQ': eqMidQ,
    'eqHighFreq': eqHighFreq,
    'eqHighGain': eqHighGain,
    'eqHighQ': eqHighQ,
    'compressorEnabled': compressorEnabled,
    'compThreshold': compThreshold,
    'compRatio': compRatio,
    'compAttack': compAttack,
    'compRelease': compRelease,
    'gateEnabled': gateEnabled,
    'gateThreshold': gateThreshold,
  };

  String canonicalFingerprint() => [
    'f=${_fmtNum(faderDb)}',
    'p=${_fmtNum(pan)}',
    'eq=$eqEnabled:${_fmtNum(eqLowFreq)},${_fmtNum(eqLowGain)},${_fmtNum(eqLowQ)};'
        '${_fmtNum(eqMidFreq)},${_fmtNum(eqMidGain)},${_fmtNum(eqMidQ)};'
        '${_fmtNum(eqHighFreq)},${_fmtNum(eqHighGain)},${_fmtNum(eqHighQ)}',
    'c=$compressorEnabled:${_fmtNum(compThreshold)},${_fmtNum(compRatio)},'
        '${_fmtNum(compAttack)},${_fmtNum(compRelease)}',
    'g=$gateEnabled:${_fmtNum(gateThreshold)}',
  ].join(',');
}

/// Two-pass LUFS post-bus-mix specification.
final class ProgramAudioTwoPassLufsSpec {
  ProgramAudioTwoPassLufsSpec({
    this.enabled = false,
    this.targetLufs = -14.0,
    this.ceilingDbTp = -1.0,
  }) {
    _requireFiniteInRange(targetLufs, defaultValue: -14.0, min: -36.0, max: -5.0, field: 'targetLufs');
    _requireFiniteInRange(ceilingDbTp, defaultValue: -1.0, min: -6.0, max: 0.0, field: 'ceilingDbTp');
  }

  final bool enabled;
  final double targetLufs;
  final double ceilingDbTp;

  factory ProgramAudioTwoPassLufsSpec.fromJson(Object? raw) {
    if (raw == null) return ProgramAudioTwoPassLufsSpec();
    if (raw is! Map) {
      throw const StudioException('AUDIO_PARAMETER_RANGE', 'twoPassLufs');
    }
    return ProgramAudioTwoPassLufsSpec(
      enabled: _requireBool(raw['enabled'], defaultValue: false, field: 'twoPassLufs.enabled'),
      targetLufs: _requireFiniteInRange(
        raw['targetLufs'],
        defaultValue: -14.0,
        min: -36.0,
        max: -5.0,
        field: 'twoPassLufs.targetLufs',
      ),
      ceilingDbTp: _requireFiniteInRange(
        raw['ceilingDbTp'],
        defaultValue: -1.0,
        min: -6.0,
        max: 0.0,
        field: 'twoPassLufs.ceilingDbTp',
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'targetLufs': targetLufs,
    'ceilingDbTp': ceilingDbTp,
  };

  String canonicalFingerprint() =>
      'lufs=$enabled:${_fmtNum(targetLufs)}:${_fmtNum(ceilingDbTp)}';
}

/// Complete program-audio mixer configuration shared across monitor, export,
/// and mixer panel offline evaluation.
final class ProgramAudioMixerSpec {
  ProgramAudioMixerSpec({
    Map<String, ProgramAudioTrackStripSpec> tracksById = const {},
    this.duckingEnabled = false,
    ProgramAudioTwoPassLufsSpec? twoPassLufs,
  })  : tracksById = Map<String, ProgramAudioTrackStripSpec>.unmodifiable(tracksById),
        twoPassLufs = twoPassLufs ?? ProgramAudioTwoPassLufsSpec();

  final Map<String, ProgramAudioTrackStripSpec> tracksById;
  final bool duckingEnabled;
  final ProgramAudioTwoPassLufsSpec twoPassLufs;

  /// True if any track strip is non-identity or auto-ducking is enabled.
  bool get hasTrackDspOrDucking =>
      duckingEnabled || tracksById.values.any((t) => !t.isIdentity);

  factory ProgramAudioMixerSpec.fromJson(Object? raw) {
    if (raw == null) return ProgramAudioMixerSpec();
    if (raw is! Map) {
      throw const StudioException('AUDIO_PARAMETER_RANGE', 'mixerConfig');
    }
    final tracks = <String, ProgramAudioTrackStripSpec>{};
    final rawTracks = raw['tracksById'];
    if (rawTracks != null) {
      if (rawTracks is! Map) {
        throw const StudioException('AUDIO_PARAMETER_RANGE', 'tracksById');
      }
      for (final entry in rawTracks.entries) {
        final key = entry.key;
        if (key is! String || key.isEmpty) {
          throw const StudioException('AUDIO_PARAMETER_RANGE', 'tracksById.key');
        }
        tracks[key] = ProgramAudioTrackStripSpec.fromJson(entry.value);
      }
    }
    return ProgramAudioMixerSpec(
      tracksById: tracks,
      duckingEnabled: _requireBool(
        raw['duckingEnabled'],
        defaultValue: false,
        field: 'duckingEnabled',
      ),
      twoPassLufs: ProgramAudioTwoPassLufsSpec.fromJson(raw['twoPassLufs']),
    );
  }

  /// Build from workbench `professionalData` and session/pinned track `gainDb`.
  factory ProgramAudioMixerSpec.fromWorkbenchData({
    required Map<String, dynamic> professionalData,
    required Map<String, double> trackGainDbByTrackId,
  }) {
    final rawMixer = professionalData['mixer'];
    if (rawMixer != null && rawMixer is! Map) {
      throw const StudioException('AUDIO_PARAMETER_RANGE', 'mixer');
    }
    final mixerMap = rawMixer is Map ? rawMixer : const <Object?, Object?>{};
    final trackIds = <String>{
      ...trackGainDbByTrackId.keys,
      for (final k in mixerMap.keys)
        if (k is String) k,
    };
    final tracks = <String, ProgramAudioTrackStripSpec>{};
    for (final id in trackIds) {
      tracks[id] = ProgramAudioTrackStripSpec.fromWorkbenchMixerMap(
        mixerMap[id],
        fallbackTrackGainDb: trackGainDbByTrackId[id] ?? 0.0,
      );
    }
    final ducking = _requireBool(
      professionalData['ducking'],
      defaultValue: false,
      field: 'ducking',
    );
    final twoPass = ProgramAudioTwoPassLufsSpec.fromJson(
      professionalData['mixerTwoPass'],
    );
    return ProgramAudioMixerSpec(
      tracksById: tracks,
      duckingEnabled: ducking,
      twoPassLufs: twoPass,
    );
  }

  Map<String, dynamic> toJson() {
    final keys = tracksById.keys.toList()..sort();
    return {
      'tracksById': {
        for (final k in keys) k: tracksById[k]!.toJson(),
      },
      'duckingEnabled': duckingEnabled,
      'twoPassLufs': twoPassLufs.toJson(),
    };
  }

  String canonicalFingerprint() {
    final keys = tracksById.keys.toList()..sort();
    return [
      'duck=$duckingEnabled',
      twoPassLufs.canonicalFingerprint(),
      for (final k in keys) 'tr:$k={${tracksById[k]!.canonicalFingerprint()}}',
    ].join('|');
  }
}

/// Persistent stateful per-track DSP strip for block-streamed audio processing.
///
/// Reuses one EQ, Compressor, and Gate instance across consecutive blocks so
/// filter states and envelopes remain continuous across block boundaries.
final class StatefulProgramTrackStripProcessor {
  StatefulProgramTrackStripProcessor({
    required this.spec,
    this.sampleRate = 48000,
  })  : _faderLinear = math.pow(10.0, spec.faderDb / 20.0).toDouble(),
        _panGains = programTrackCosinePanGains(spec.pan),
        _eq = spec.eqEnabled
            ? ThreeBandParametricEq(
                sampleRate: sampleRate,
                low: EqBandSettings(
                  type: EqBandType.lowShelf,
                  frequencyHz: spec.eqLowFreq,
                  gainDb: spec.eqLowGain,
                  q: spec.eqLowQ,
                ),
                mid: EqBandSettings(
                  type: EqBandType.midPeak,
                  frequencyHz: spec.eqMidFreq,
                  gainDb: spec.eqMidGain,
                  q: spec.eqMidQ,
                ),
                high: EqBandSettings(
                  type: EqBandType.highShelf,
                  frequencyHz: spec.eqHighFreq,
                  gainDb: spec.eqHighGain,
                  q: spec.eqHighQ,
                ),
              )
            : null,
        _compressor = spec.compressorEnabled
            ? DynamicsCompressor(
                sampleRate: sampleRate,
                thresholdDb: spec.compThreshold,
                ratio: spec.compRatio,
                attackMs: spec.compAttack,
                releaseMs: spec.compRelease,
              )
            : null,
        _gate = spec.gateEnabled
            ? NoiseGate(
                sampleRate: sampleRate,
                thresholdDb: spec.gateThreshold,
              )
            : null;

  final ProgramAudioTrackStripSpec spec;
  final int sampleRate;
  final double _faderLinear;
  final ({double left, double right}) _panGains;
  final ThreeBandParametricEq? _eq;
  final DynamicsCompressor? _compressor;
  final NoiseGate? _gate;

  bool get hasDynamicProcessors =>
      _eq != null || _compressor != null || _gate != null;

  /// Process one interleaved stereo block in-order:
  /// fader + cosine pan -> EQ -> Compressor -> Gate.
  Float32List processInterleavedStereoBlock(Float32List interleavedStereo) {
    if (interleavedStereo.length % 2 != 0) {
      throw ArgumentError('interleaved stereo length must be even');
    }
    final frames = interleavedStereo.length ~/ 2;
    final leftGain = _faderLinear * _panGains.left;
    final rightGain = _faderLinear * _panGains.right;

    if (!hasDynamicProcessors) {
      final out = Float32List(interleavedStereo.length);
      for (var i = 0; i < frames; i++) {
        out[i * 2] = (interleavedStereo[i * 2] * leftGain);
        out[i * 2 + 1] = (interleavedStereo[i * 2 + 1] * rightGain);
      }
      return out;
    }

    final left = List<double>.filled(frames, 0.0);
    final right = List<double>.filled(frames, 0.0);
    for (var i = 0; i < frames; i++) {
      left[i] = interleavedStereo[i * 2] * leftGain;
      right[i] = interleavedStereo[i * 2 + 1] * rightGain;
    }
    var buf = AudioBuffer.stereo(left, right, sampleRate: sampleRate);
    if (_eq != null) buf = _eq.processBuffer(buf);
    if (_compressor != null) buf = _compressor.processBuffer(buf);
    if (_gate != null) buf = _gate.processBuffer(buf);

    final out = Float32List(frames * 2);
    for (var i = 0; i < frames; i++) {
      out[i * 2] = buf.planes[0][i];
      out[i * 2 + 1] = buf.planes[1][i];
    }
    return out;
  }
}

/// Apply one persistent [AutoDuckingProcessor] step to interleaved stereo
/// program and sidechain blocks, returning the ducked program block.
Float32List processInterleavedStereoDuckingBlock({
  required AutoDuckingProcessor ducker,
  required Float32List programInterleavedStereo,
  required Float32List sidechainInterleavedStereo,
}) {
  if (programInterleavedStereo.length != sidechainInterleavedStereo.length ||
      programInterleavedStereo.length % 2 != 0) {
    throw ArgumentError('interleaved stereo blocks must have equal even length');
  }
  final frames = programInterleavedStereo.length ~/ 2;
  final out = Float32List(programInterleavedStereo.length);
  for (var i = 0; i < frames; i++) {
    final sL = sidechainInterleavedStereo[i * 2].abs();
    final sR = sidechainInterleavedStereo[i * 2 + 1].abs();
    final sidePeak = sL > sR ? sL : sR;
    final gain = ducker.advanceSidechain(sidePeak);
    final pL = programInterleavedStereo[i * 2] * gain;
    final pR = programInterleavedStereo[i * 2 + 1] * gain;
    out[i * 2] = pL.isFinite ? pL : 0.0;
    out[i * 2 + 1] = pR.isFinite ? pR : 0.0;
  }
  return out;
}

/// Result of post-bus-mix two-pass LUFS normalization + true-peak limiting.
final class ProgramTwoPassLufsAfterBusMixResult {
  const ProgramTwoPassLufsAfterBusMixResult({
    required this.interleavedStereo,
    required this.peak,
    required this.appliedTwoPassLufs,
    required this.appliedLimiter,
    required this.isSilence,
    this.measuredLufs,
    this.appliedLufsGainDb,
    this.outputLufs,
    this.truePeakDbTp,
  });

  final Float32List interleavedStereo;
  final double peak;
  final bool appliedTwoPassLufs;
  final bool appliedLimiter;
  final bool isSilence;
  final double? measuredLufs;
  final double? appliedLufsGainDb;
  final double? outputLufs;
  final double? truePeakDbTp;

  /// Always false: does not claim V-024 or I-060 qualification.
  bool get defaultExportUsesLimiter => false;
  bool get v024Claimed => false;
  bool get i060Claimed => false;
}

double _peakOfInterleavedStereo(Float32List interleaved) {
  var peak = 0.0;
  for (final s in interleaved) {
    final a = s.abs();
    if (a > peak) peak = a;
  }
  return peak;
}

/// Shared two-pass LUFS normalization after bus mix48k.
///
/// Gain is clamped to `[-48, 48]` dB to prevent extreme near-silence blow-up.
/// Includes one [TruePeakLimiterNode] pass (callers must NOT run a second
/// post-mix limiter pass when two-pass LUFS is enabled).
ProgramTwoPassLufsAfterBusMixResult applyProgramTwoPassLufsAfterBusMix({
  required Float32List interleavedStereo,
  required ProgramAudioTwoPassLufsSpec spec,
  int sampleRate = 48000,
}) {
  if (interleavedStereo.length % 2 != 0) {
    throw ArgumentError('interleaved stereo length must be even');
  }
  if (!spec.enabled) {
    return ProgramTwoPassLufsAfterBusMixResult(
      interleavedStereo: interleavedStereo,
      peak: _peakOfInterleavedStereo(interleavedStereo),
      appliedTwoPassLufs: false,
      appliedLimiter: false,
      isSilence: false,
    );
  }
  final frames = interleavedStereo.length ~/ 2;
  final left = List<double>.filled(frames, 0.0);
  final right = List<double>.filled(frames, 0.0);
  for (var i = 0; i < frames; i++) {
    left[i] = interleavedStereo[i * 2];
    right[i] = interleavedStereo[i * 2 + 1];
  }
  final meter = LoudnessMeter();
  final inputBuf = AudioBuffer.stereo(left, right, sampleRate: sampleRate);
  final pass1 = meter.analyze(inputBuf);
  final measured = pass1.integratedLufs;
  if (measured == null || !measured.isFinite) {
    return ProgramTwoPassLufsAfterBusMixResult(
      interleavedStereo: interleavedStereo,
      peak: _peakOfInterleavedStereo(interleavedStereo),
      appliedTwoPassLufs: false,
      appliedLimiter: false,
      isSilence: true,
      measuredLufs: null,
      appliedLufsGainDb: 0.0,
      outputLufs: null,
      truePeakDbTp: pass1.truePeakDbTp,
    );
  }

  final gainDb = (spec.targetLufs - measured).clamp(-48.0, 48.0).toDouble();
  final linearGain = math.pow(10.0, gainDb / 20.0).toDouble();
  final gainedLeft = List<double>.filled(frames, 0.0);
  final gainedRight = List<double>.filled(frames, 0.0);
  for (var i = 0; i < frames; i++) {
    gainedLeft[i] = left[i] * linearGain;
    gainedRight[i] = right[i] * linearGain;
  }
  final gainedBuf = AudioBuffer.stereo(
    gainedLeft,
    gainedRight,
    sampleRate: sampleRate,
  );
  final limiter = TruePeakLimiterNode(ceilingDbTp: spec.ceilingDbTp);
  final (limitedBuf, _) = limiter.process(
    gainedBuf,
    ceilingDbTp: spec.ceilingDbTp,
  );

  // Align frame count with input frames (same contract as applyProgramLimiterAfterBusMix).
  final outFrames = limitedBuf.frames;
  final copyFrames = math.min(frames, outFrames);
  final matched = Float32List(frames * 2);
  final matchedLeft = List<double>.filled(frames, 0.0);
  final matchedRight = List<double>.filled(frames, 0.0);
  for (var i = 0; i < copyFrames; i++) {
    final l = limitedBuf.planes[0][i];
    final r = limitedBuf.planes[1][i];
    matched[i * 2] = l;
    matched[i * 2 + 1] = r;
    matchedLeft[i] = l;
    matchedRight[i] = r;
  }
  final pass2 = meter.analyze(
    AudioBuffer.stereo(matchedLeft, matchedRight, sampleRate: sampleRate),
  );
  return ProgramTwoPassLufsAfterBusMixResult(
    interleavedStereo: matched,
    peak: _peakOfInterleavedStereo(matched),
    appliedTwoPassLufs: true,
    appliedLimiter: true,
    isSilence: false,
    measuredLufs: measured,
    appliedLufsGainDb: gainDb,
    outputLufs: pass2.integratedLufs,
    truePeakDbTp: pass2.truePeakDbTp,
  );
}
