/// Four-bus (Dialog / Music / SFX / Master) mixer with mute/solo,
/// sidechain ducking, and a True-Peak limiter plan. Web-safe: no dart:io.
///
/// Routing:
///   * A track may be mounted on Dialog, Music, SFX, or directly on
///     Master.
///   * Mono inputs are upmixed to every output channel. Wider inputs
///     expand the mix; missing channels on narrower inputs are silent.
///
/// Mute / solo (tested, two-stage):
///   Track stage — if any track is soloed, a track is audible only when
///   it is soloed *and* not muted. If no track is soloed, a track is
///   audible when it is not muted. Mute always silences a track.
///   Bus stage — Dialog / Music / SFX follow the same rule among
///   themselves before they sum into Master. If any of those buses is
///   soloed, direct-to-Master tracks are also silenced so the solo
///   isolates the chosen buses. Master mute silences the final output;
///   Master solo is a no-op.
///
/// Sidechain ducking uses the existing [AutoDuckingProcessor] envelope:
/// the key bus (Dialog by default) lowers the target buses (Music / SFX
/// by default) after their tracks have been summed and before those
/// buses are faded into Master.
///
/// The limiter plan is advisory: this mixer does not insert a limiter
/// on the output and does not enable one on a default export path.
library;

import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import '../buffer.dart';
import '../codes.dart';
import '../dsp_math.dart';
import '../ducking.dart';
import '../true_peak.dart';
import 'canonical_json.dart';
import 'standard_preset.dart';

/// The four fixed buses of [MultiChannelBusMixer].
enum MixBusId {
  dialog,
  music,
  sfx,
  master;

  String get id => name;

  bool get isMaster => this == MixBusId.master;

  bool get isContribution => !isMaster;

  static const contributionIds = <MixBusId>[
    MixBusId.dialog,
    MixBusId.music,
    MixBusId.sfx,
  ];

  static const all = <MixBusId>[
    MixBusId.dialog,
    MixBusId.music,
    MixBusId.sfx,
    MixBusId.master,
  ];

  static MixBusId fromId(String id) {
    return MixBusId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError('unknown mix bus: $id'),
    );
  }
}

final class BusTrackSpec {
  const BusTrackSpec({
    required this.id,
    this.bus = MixBusId.dialog,
    this.faderDb = 0.0,
    this.muted = false,
    this.solo = false,
  });

  final String id;
  final MixBusId bus;
  final double faderDb;
  final bool muted;
  final bool solo;

  Map<String, Object?> toJson() => {
    'id': id,
    'bus': bus.id,
    'faderDb': faderDb,
    'muted': muted,
    'solo': solo,
  };

  static BusTrackSpec fromJson(Map<String, Object?> json) {
    final id = requireJsonString(json, 'id');
    if (id.isEmpty) {
      throw const StudioException(dspUnsupportedLayout, 'track.id');
    }
    return BusTrackSpec(
      id: id,
      bus: MixBusId.fromId(requireJsonString(json, 'bus')),
      faderDb: requireJsonFinite(json, 'faderDb'),
      muted: requireJsonBool(json, 'muted'),
      solo: requireJsonBool(json, 'solo'),
    );
  }
}

final class BusChannelSpec {
  const BusChannelSpec({
    required this.id,
    this.faderDb = 0.0,
    this.muted = false,
    this.solo = false,
  });

  final MixBusId id;
  final double faderDb;
  final bool muted;
  final bool solo;

  Map<String, Object?> toJson() => {
    'id': id.id,
    'faderDb': faderDb,
    'muted': muted,
    'solo': solo,
  };

  static BusChannelSpec fromJson(Map<String, Object?> json) {
    return BusChannelSpec(
      id: MixBusId.fromId(requireJsonString(json, 'id')),
      faderDb: requireJsonFinite(json, 'faderDb'),
      muted: requireJsonBool(json, 'muted'),
      solo: requireJsonBool(json, 'solo'),
    );
  }
}

final class SidechainDuckSpec {
  const SidechainDuckSpec({
    this.enabled = true,
    this.keyBus = MixBusId.dialog,
    this.targetBuses = const [MixBusId.music, MixBusId.sfx],
    this.thresholdDb = -32.0,
    this.reductionDb = 9.0,
    this.attackMs = 20.0,
    this.releaseMs = 250.0,
    this.holdMs = 50.0,
  });

  static const defaults = SidechainDuckSpec();

  final bool enabled;
  final MixBusId keyBus;
  final List<MixBusId> targetBuses;
  final double thresholdDb;
  final double reductionDb;
  final double attackMs;
  final double releaseMs;
  final double holdMs;

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'keyBus': keyBus.id,
    'targetBuses': [for (final bus in targetBuses) bus.id],
    'thresholdDb': thresholdDb,
    'reductionDb': reductionDb,
    'attackMs': attackMs,
    'releaseMs': releaseMs,
    'holdMs': holdMs,
  };

  static SidechainDuckSpec fromJson(Map<String, Object?> json) {
    return SidechainDuckSpec(
      enabled: requireJsonBool(json, 'enabled'),
      keyBus: MixBusId.fromId(requireJsonString(json, 'keyBus')),
      targetBuses: [
        for (final item in requireJsonList(json, 'targetBuses'))
          MixBusId.fromId(item is String ? item : item.toString()),
      ],
      thresholdDb: requireJsonFinite(json, 'thresholdDb'),
      reductionDb: requireJsonFinite(json, 'reductionDb'),
      attackMs: requireJsonFinite(json, 'attackMs'),
      releaseMs: requireJsonFinite(json, 'releaseMs'),
      holdMs: requireJsonFinite(json, 'holdMs'),
    );
  }
}

final class MultiChannelBusMixerConfig {
  MultiChannelBusMixerConfig({
    required this.sampleRate,
    required List<BusTrackSpec> tracks,
    List<BusChannelSpec>? buses,
    this.ducking = SidechainDuckSpec.defaults,
    this.outputChannels,
  }) : tracks = List<BusTrackSpec>.unmodifiable(tracks),
       buses = List<BusChannelSpec>.unmodifiable(_withAllBuses(buses)) {
    _validate();
  }

  final int sampleRate;
  final List<BusTrackSpec> tracks;
  final List<BusChannelSpec> buses;
  final SidechainDuckSpec ducking;

  /// When null, the mix width is the widest input (at least 1).
  final int? outputChannels;

  static const jsonKeys = <String>[
    'sampleRate',
    'outputChannels',
    'tracks',
    'buses',
    'ducking',
  ];

  static List<BusChannelSpec> _withAllBuses(List<BusChannelSpec>? buses) {
    final byId = <MixBusId, BusChannelSpec>{
      for (final bus in buses ?? const <BusChannelSpec>[]) bus.id: bus,
    };
    return [for (final id in MixBusId.all) byId[id] ?? BusChannelSpec(id: id)];
  }

  void _validate() {
    if (sampleRate <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'mixer.sampleRate');
    }
    if (outputChannels != null && outputChannels! <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'mixer.outputChannels');
    }
    final seen = <String>{};
    for (final track in tracks) {
      if (track.id.isEmpty || !seen.add(track.id)) {
        throw const StudioException(dspUnsupportedLayout, 'track.id');
      }
      if (!track.faderDb.isFinite) {
        throw const StudioException(dspNonFiniteInput, 'track.faderDb');
      }
    }
    for (final bus in buses) {
      if (!bus.faderDb.isFinite) {
        throw const StudioException(dspNonFiniteInput, 'bus.faderDb');
      }
    }
    final duck = ducking;
    final params = [
      duck.thresholdDb,
      duck.reductionDb,
      duck.attackMs,
      duck.releaseMs,
      duck.holdMs,
    ];
    if (!params.every((value) => value.isFinite)) {
      throw const StudioException(dspNonFiniteInput, 'ducker');
    }
    if (duck.reductionDb < 0 ||
        duck.attackMs < 0 ||
        duck.releaseMs < 0 ||
        duck.holdMs < 0) {
      throw const StudioException(dspUnsupportedLayout, 'ducker.envelope');
    }
    if (duck.keyBus.isMaster) {
      throw const StudioException(dspUnsupportedLayout, 'ducker.keyBus');
    }
    for (final target in duck.targetBuses) {
      if (target.isMaster || target == duck.keyBus) {
        throw const StudioException(dspUnsupportedLayout, 'ducker.targetBuses');
      }
    }
  }

  BusChannelSpec busById(MixBusId id) {
    return buses.firstWhere((bus) => bus.id == id);
  }

  Map<String, Object?> toJson() => {
    'sampleRate': sampleRate,
    'outputChannels': outputChannels,
    'tracks': [for (final track in tracks) track.toJson()],
    'buses': [for (final bus in buses) bus.toJson()],
    'ducking': ducking.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  static MultiChannelBusMixerConfig fromJson(Map<String, Object?> json) {
    final output = json['outputChannels'];
    return MultiChannelBusMixerConfig(
      sampleRate: requireJsonInt(json, 'sampleRate'),
      outputChannels: output == null
          ? null
          : requireJsonInt(json, 'outputChannels'),
      tracks: [
        for (final item in requireJsonList(json, 'tracks'))
          BusTrackSpec.fromJson(
            item is Map<String, Object?>
                ? item
                : {
                    for (final entry in (item as Map).entries)
                      entry.key.toString(): entry.value,
                  },
          ),
      ],
      buses: [
        for (final item in requireJsonList(json, 'buses'))
          BusChannelSpec.fromJson(
            item is Map<String, Object?>
                ? item
                : {
                    for (final entry in (item as Map).entries)
                      entry.key.toString(): entry.value,
                  },
          ),
      ],
      ducking: SidechainDuckSpec.fromJson(requireJsonMap(json, 'ducking')),
    );
  }
}

final class BusDuckingStats {
  const BusDuckingStats({
    required this.enabled,
    required this.keyBus,
    required this.targetBuses,
    required this.gainLinear,
    required this.maxReductionDb,
    required this.meanGainLinear,
  });

  final bool enabled;
  final MixBusId keyBus;
  final List<MixBusId> targetBuses;
  final List<double> gainLinear;
  final double maxReductionDb;
  final double meanGainLinear;

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    'keyBus': keyBus.id,
    'targetBuses': [for (final bus in targetBuses) bus.id],
    'maxReductionDb': maxReductionDb,
    'meanGainLinear': meanGainLinear,
    'frames': gainLinear.length,
  };

  static BusDuckingStats fromJson(Map<String, Object?> json) {
    final frames = requireJsonInt(json, 'frames');
    return BusDuckingStats(
      enabled: requireJsonBool(json, 'enabled'),
      keyBus: MixBusId.fromId(requireJsonString(json, 'keyBus')),
      targetBuses: [
        for (final item in requireJsonList(json, 'targetBuses'))
          MixBusId.fromId(item is String ? item : item.toString()),
      ],
      gainLinear: List<double>.filled(frames, 1),
      maxReductionDb: requireJsonFinite(json, 'maxReductionDb'),
      meanGainLinear: requireJsonFinite(json, 'meanGainLinear'),
    );
  }
}

/// Advisory True-Peak limiter plan for the mixed Master bus.
final class TruePeakLimiterPlan {
  const TruePeakLimiterPlan({
    required this.presetId,
    required this.masterTruePeakDbtp,
    required this.ceilingDbtp,
    required this.limiterRequired,
    required this.headroomDb,
  });

  static const truePeakEpsilonDb = 1e-6;

  final String presetId;
  final double masterTruePeakDbtp;
  final double ceilingDbtp;
  final bool limiterRequired;

  /// [ceilingDbtp] minus [masterTruePeakDbtp]. Negative means the
  /// master already exceeds the ceiling and a limiter is required.
  final double headroomDb;

  Map<String, Object?> toJson() => {
    'presetId': presetId,
    'masterTruePeakDbtp': masterTruePeakDbtp,
    'ceilingDbtp': ceilingDbtp,
    'limiterRequired': limiterRequired,
    'headroomDb': headroomDb,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  static TruePeakLimiterPlan fromJson(Map<String, Object?> json) {
    return TruePeakLimiterPlan(
      presetId: requireJsonString(json, 'presetId'),
      masterTruePeakDbtp: requireJsonFinite(json, 'masterTruePeakDbtp'),
      ceilingDbtp: requireJsonFinite(json, 'ceilingDbtp'),
      limiterRequired: requireJsonBool(json, 'limiterRequired'),
      headroomDb: requireJsonFinite(json, 'headroomDb'),
    );
  }
}

/// Canonical snapshot of a completed mix (config + routing + plans).
final class BusMixPlan {
  const BusMixPlan({
    required this.config,
    required this.audibleTrackIds,
    required this.audibleBusIds,
    required this.channels,
    required this.frames,
    required this.ducking,
    required this.limiterPlan,
  });

  final MultiChannelBusMixerConfig config;
  final List<String> audibleTrackIds;
  final List<String> audibleBusIds;
  final int channels;
  final int frames;
  final BusDuckingStats ducking;
  final TruePeakLimiterPlan limiterPlan;

  Map<String, Object?> toJson() => {
    'config': config.toJson(),
    'audibleTrackIds': audibleTrackIds,
    'audibleBusIds': audibleBusIds,
    'channels': channels,
    'frames': frames,
    'ducking': ducking.toJson(),
    'limiterPlan': limiterPlan.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  static BusMixPlan fromJson(Map<String, Object?> json) {
    return BusMixPlan(
      config: MultiChannelBusMixerConfig.fromJson(
        requireJsonMap(json, 'config'),
      ),
      audibleTrackIds: [
        for (final item in requireJsonList(json, 'audibleTrackIds'))
          item is String ? item : item.toString(),
      ],
      audibleBusIds: [
        for (final item in requireJsonList(json, 'audibleBusIds'))
          item is String ? item : item.toString(),
      ],
      channels: requireJsonInt(json, 'channels'),
      frames: requireJsonInt(json, 'frames'),
      ducking: BusDuckingStats.fromJson(requireJsonMap(json, 'ducking')),
      limiterPlan: TruePeakLimiterPlan.fromJson(
        requireJsonMap(json, 'limiterPlan'),
      ),
    );
  }
}

final class BusMixResult {
  const BusMixResult({
    required this.master,
    required this.buses,
    required this.plan,
  });

  final AudioBuffer master;
  final Map<MixBusId, AudioBuffer> buses;
  final BusMixPlan plan;
}

final class MultiChannelBusMixer {
  MultiChannelBusMixer({required this.config, TruePeakEstimator? truePeak})
    : truePeak = truePeak ?? TruePeakEstimator();

  final MultiChannelBusMixerConfig config;
  final TruePeakEstimator truePeak;

  bool isTrackAudible(BusTrackSpec track) {
    if (track.muted) return false;
    final anySolo = config.tracks.any((candidate) => candidate.solo);
    if (anySolo) return track.solo;
    return true;
  }

  bool isBusAudible(BusChannelSpec bus) {
    if (bus.id.isMaster) return !bus.muted;
    if (bus.muted) return false;
    final anySolo = config.buses.any(
      (candidate) => candidate.id.isContribution && candidate.solo,
    );
    if (anySolo) return bus.solo;
    return true;
  }

  /// Mix [inputs] keyed by track id. Missing inputs are silence.
  /// Length is [frames] if given, otherwise the longest input (0 if
  /// none). [preset] selects the True-Peak ceiling; it defaults to
  /// EBU R128.
  BusMixResult mix(
    Map<String, AudioBuffer> inputs, {
    int? frames,
    LoudnessStandardPreset preset = LoudnessStandardPreset.ebuR128,
  }) {
    for (final buffer in inputs.values) {
      if (buffer.sampleRate != config.sampleRate) {
        throw const StudioException(dspUnsupportedLayout, 'mixer.sampleRate');
      }
    }
    final length =
        frames ??
        inputs.values.fold<int>(
          0,
          (longest, buffer) => math.max(longest, buffer.frames),
        );
    if (length < 0) {
      throw const StudioException(dspUnsupportedLayout, 'mixer.frames');
    }
    final widest = inputs.values.fold<int>(
      1,
      (widest, buffer) => math.max(widest, buffer.channels),
    );
    final channels = config.outputChannels ?? widest;
    if (channels <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'mixer.outputChannels');
    }

    final busPlanes = <MixBusId, List<List<double>>>{
      for (final id in MixBusId.all)
        id: [for (var c = 0; c < channels; c++) List<double>.filled(length, 0)],
    };

    final audibleTracks = <String>[];
    for (final track in config.tracks) {
      final heard = isTrackAudible(track);
      if (heard) audibleTracks.add(track.id);
      if (!heard || length == 0) continue;
      final input = inputs[track.id];
      final gain = dbToLinear(track.faderDb);
      final dest = busPlanes[track.bus]!;
      for (var i = 0; i < length; i++) {
        for (var c = 0; c < channels; c++) {
          dest[c][i] = finiteOrZero(dest[c][i] + _sampleAt(input, c, i) * gain);
        }
      }
    }

    final ducking = _applyDucking(busPlanes, length, channels);

    final audibleBuses = <String>[];
    final anyContributionSolo = config.buses.any(
      (bus) => bus.id.isContribution && bus.solo,
    );
    final masterMuted = config.busById(MixBusId.master).muted;
    final masterGain = masterMuted
        ? 0.0
        : dbToLinear(config.busById(MixBusId.master).faderDb);
    final masterPlanes = busPlanes[MixBusId.master]!;

    // Isolate direct-to-master tracks when a contribution bus is soloed.
    if (anyContributionSolo) {
      for (var c = 0; c < channels; c++) {
        for (var i = 0; i < length; i++) {
          masterPlanes[c][i] = 0;
        }
      }
    }

    for (final busId in MixBusId.contributionIds) {
      final spec = config.busById(busId);
      final heard = isBusAudible(spec);
      if (heard) audibleBuses.add(busId.id);
      if (!heard) continue;
      final gain = dbToLinear(spec.faderDb);
      final src = busPlanes[busId]!;
      for (var c = 0; c < channels; c++) {
        for (var i = 0; i < length; i++) {
          masterPlanes[c][i] = finiteOrZero(
            masterPlanes[c][i] + src[c][i] * gain,
          );
        }
      }
    }
    if (!masterMuted) audibleBuses.add(MixBusId.master.id);

    if (masterGain != 1.0) {
      for (var c = 0; c < channels; c++) {
        for (var i = 0; i < length; i++) {
          masterPlanes[c][i] = finiteOrZero(masterPlanes[c][i] * masterGain);
        }
      }
    }

    final busBuffers = <MixBusId, AudioBuffer>{
      for (final entry in busPlanes.entries)
        entry.key: AudioBuffer(
          sampleRate: config.sampleRate,
          planes: entry.value,
        ),
    };
    final master = busBuffers[MixBusId.master]!;
    final limiterPlan = _limiterPlan(master, preset);

    return BusMixResult(
      master: master,
      buses: busBuffers,
      plan: BusMixPlan(
        config: config,
        audibleTrackIds: List<String>.unmodifiable(audibleTracks),
        audibleBusIds: List<String>.unmodifiable(audibleBuses),
        channels: channels,
        frames: length,
        ducking: ducking,
        limiterPlan: limiterPlan,
      ),
    );
  }

  BusDuckingStats _applyDucking(
    Map<MixBusId, List<List<double>>> busPlanes,
    int length,
    int channels,
  ) {
    final spec = config.ducking;
    if (!spec.enabled || length == 0) {
      return BusDuckingStats(
        enabled: spec.enabled,
        keyBus: spec.keyBus,
        targetBuses: List<MixBusId>.from(spec.targetBuses),
        gainLinear: List<double>.filled(length, 1),
        maxReductionDb: 0,
        meanGainLinear: 1,
      );
    }
    final ducker = AutoDuckingProcessor(
      sampleRate: config.sampleRate,
      thresholdDb: spec.thresholdDb,
      reductionDb: spec.reductionDb,
      attackMs: spec.attackMs,
      releaseMs: spec.releaseMs,
      holdMs: spec.holdMs,
    );
    final key = busPlanes[spec.keyBus]!;
    final gains = List<double>.filled(length, 1);
    var maxReduction = 0.0;
    var gainSum = 0.0;
    for (var i = 0; i < length; i++) {
      var peak = 0.0;
      for (var c = 0; c < channels; c++) {
        final abs = key[c][i].abs();
        if (abs > peak) peak = abs;
      }
      final gain = ducker.advanceSidechain(peak);
      gains[i] = gain;
      gainSum += gain;
      final reduction = gain < 1 ? -linearToDb(gain) : 0.0;
      if (reduction > maxReduction) maxReduction = reduction;
    }
    for (final target in spec.targetBuses) {
      final planes = busPlanes[target];
      if (planes == null) continue;
      for (var c = 0; c < channels; c++) {
        for (var i = 0; i < length; i++) {
          planes[c][i] = finiteOrZero(planes[c][i] * gains[i]);
        }
      }
    }
    return BusDuckingStats(
      enabled: true,
      keyBus: spec.keyBus,
      targetBuses: List<MixBusId>.from(spec.targetBuses),
      gainLinear: gains,
      maxReductionDb: maxReduction,
      meanGainLinear: length == 0 ? 1.0 : gainSum / length,
    );
  }

  TruePeakLimiterPlan _limiterPlan(
    AudioBuffer master,
    LoudnessStandardPreset preset,
  ) {
    final linear = truePeak.peakLinearBuffer(master.planes);
    final measured = TruePeakEstimator.toDbTp(linear);
    final peak = measured.isFinite ? measured : -120.0;
    final headroom = preset.truePeakCeilingDbtp - peak;
    final required =
        peak >
        preset.truePeakCeilingDbtp + TruePeakLimiterPlan.truePeakEpsilonDb;
    return TruePeakLimiterPlan(
      presetId: preset.id,
      masterTruePeakDbtp: peak,
      ceilingDbtp: preset.truePeakCeilingDbtp,
      limiterRequired: required,
      headroomDb: headroom,
    );
  }

  /// Read sample [channel] at [frame], upmixing mono to every channel.
  static double _sampleAt(AudioBuffer? input, int channel, int frame) {
    if (input == null || frame < 0 || frame >= input.frames) return 0.0;
    if (input.channels == 1) return input.planes[0][frame];
    if (channel < input.channels) return input.planes[channel][frame];
    return 0.0;
  }
}
