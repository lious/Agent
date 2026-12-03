/// Multi-track mixer graph with per-strip DSP, equal-power pan,
/// mute/solo routing, and sub-bus summing into a stereo master.
/// Web-safe: no dart:io.
///
/// DSP chain per track, in order:
///   Gate → EQ → Compressor → fader + VolumePanAutomation → equal-power
///   pan → mute/solo → destination bus → (sub-bus fader) → master.
///
/// Mute/solo (common NLE / DAW semantics, tested):
///   * If any track is soloed, a track is audible only when it is
///     soloed *and* not muted.
///   * If no track is soloed, a track is audible when it is not muted.
///   * Mute always silences a track, even when that track is soloed.
///
/// Pan law: equal-power (constant-power) stereo balance.
///   gL = √2 · cos((pan + 1) · π / 4)
///   gR = √2 · sin((pan + 1) · π / 4)
/// so the centre is unity on both sides, hard left/right puts the
/// remaining side at +3 dB and the other at 0. Pan is clamped to
/// `[-1, +1]`. Mono inputs are upmixed to both sides before the pan
/// law; stereo inputs apply the law as a balance of L and R.
library;

import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import 'automation.dart';
import 'buffer.dart';
import 'codes.dart';
import 'compressor.dart';
import 'dsp_math.dart';
import 'eq.dart';
import 'noise_gate.dart';

/// Left / right linear gains for an equal-power pan in `[-1, +1]`.
(double, double) equalPowerPanGains(double pan) {
  final p = clampDouble(pan, -1, 1);
  final angle = (p + 1) * math.pi / 4;
  final scale = math.sqrt(2);
  return (scale * math.cos(angle), scale * math.sin(angle));
}

final class MixerBus {
  static const masterId = 'master';

  MixerBus({
    required this.id,
    this.faderDb = 0,
    this.routeTo = MixerBus.masterId,
  }) {
    if (id.isEmpty) {
      throw const StudioException(dspUnsupportedLayout, 'bus.id');
    }
  }

  final String id;
  double faderDb;

  /// Sub-buses route to [masterId]. The master ignores this field.
  final String routeTo;
}

final class MixerTrack {
  MixerTrack({
    required this.id,
    this.faderDb = 0,
    this.pan = 0,
    this.muted = false,
    this.solo = false,
    this.busId = MixerBus.masterId,
    this.gate,
    this.eq,
    this.compressor,
    this.automation,
  }) {
    if (id.isEmpty) {
      throw const StudioException(dspUnsupportedLayout, 'track.id');
    }
    pan = clampDouble(pan, -1, 1);
  }

  final String id;
  double faderDb;
  double pan;
  bool muted;
  bool solo;
  String busId;
  NoiseGate? gate;
  ThreeBandParametricEq? eq;
  DynamicsCompressor? compressor;
  VolumePanAutomation? automation;

  final List<ThreeBandParametricEq> _eqBank = [];

  void reset() {
    gate?.reset();
    eq?.reset();
    compressor?.reset();
    _eqBank.clear();
    if (eq != null) _eqBank.add(eq!);
  }

  void _ensureEqChannels(int channels) {
    final prototype = eq;
    if (prototype == null) return;
    if (_eqBank.isEmpty) _eqBank.add(prototype);
    while (_eqBank.length < channels) {
      _eqBank.add(prototype.fresh());
    }
  }
}

final class MixResult {
  const MixResult({
    required this.master,
    required this.buses,
    required this.audibleTrackIds,
  });

  final AudioBuffer master;
  final Map<String, AudioBuffer> buses;
  final Set<String> audibleTrackIds;
}

final class AudioMixerGraph {
  AudioMixerGraph({
    required this.sampleRate,
    List<MixerTrack>? tracks,
    List<MixerBus>? buses,
  }) : tracks = List<MixerTrack>.from(tracks ?? const []),
       buses = _withMaster(buses) {
    if (sampleRate <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'mixer.sampleRate');
    }
  }

  final int sampleRate;
  final List<MixerTrack> tracks;
  final List<MixerBus> buses;

  static List<MixerBus> _withMaster(List<MixerBus>? buses) {
    final list = List<MixerBus>.from(buses ?? const []);
    if (!list.any((bus) => bus.id == MixerBus.masterId)) {
      list.add(MixerBus(id: MixerBus.masterId, routeTo: MixerBus.masterId));
    }
    return list;
  }

  MixerBus busById(String id) {
    return buses.firstWhere(
      (bus) => bus.id == id,
      orElse: () => throw StudioException(dspUnsupportedLayout, 'bus.$id'),
    );
  }

  void reset() {
    for (final track in tracks) {
      track.reset();
    }
  }

  /// Whether [track] is audible under current mute/solo state.
  bool isAudible(MixerTrack track) {
    final anySolo = tracks.any((candidate) => candidate.solo);
    if (track.muted) return false;
    if (anySolo) return track.solo;
    return true;
  }

  /// Mix [inputs] keyed by track id. Missing inputs are treated as
  /// silence. Length is [frames] if given, otherwise the longest input.
  /// [startTimeSeconds] is the automation origin of sample 0.
  MixResult mix(
    Map<String, AudioBuffer> inputs, {
    int? frames,
    double startTimeSeconds = 0,
  }) {
    for (final buffer in inputs.values) {
      if (buffer.sampleRate != sampleRate) {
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

    final busPlanes = <String, List<List<double>>>{
      for (final bus in buses)
        bus.id: [
          List<double>.filled(length, 0),
          List<double>.filled(length, 0),
        ],
    };
    if (!busPlanes.containsKey(MixerBus.masterId)) {
      busPlanes[MixerBus.masterId] = [
        List<double>.filled(length, 0),
        List<double>.filled(length, 0),
      ];
    }

    final audible = <String>{};
    for (final track in tracks) {
      final heard = isAudible(track);
      if (heard) audible.add(track.id);
      final raw = inputs[track.id];
      _mixTrack(
        track: track,
        input: raw,
        length: length,
        startTimeSeconds: startTimeSeconds,
        heard: heard,
        busPlanes: busPlanes,
      );
    }

    // Sub-bus faders into master (never route the master into itself).
    final masterPlanes = busPlanes[MixerBus.masterId]!;
    for (final bus in buses) {
      if (bus.id == MixerBus.masterId) continue;
      final planes = busPlanes[bus.id];
      if (planes == null) continue;
      final destId = bus.routeTo.isEmpty ? MixerBus.masterId : bus.routeTo;
      final dest = busPlanes[destId] ?? masterPlanes;
      if (identical(dest, planes)) continue;
      final gain = dbToLinear(bus.faderDb);
      for (var c = 0; c < 2; c++) {
        for (var i = 0; i < length; i++) {
          dest[c][i] = finiteOrZero(dest[c][i] + planes[c][i] * gain);
        }
      }
    }

    final masterGain = dbToLinear(busById(MixerBus.masterId).faderDb);
    if (masterGain != 1.0) {
      for (var c = 0; c < 2; c++) {
        for (var i = 0; i < length; i++) {
          masterPlanes[c][i] = finiteOrZero(masterPlanes[c][i] * masterGain);
        }
      }
    }

    final busBuffers = <String, AudioBuffer>{
      for (final entry in busPlanes.entries)
        entry.key: AudioBuffer(sampleRate: sampleRate, planes: entry.value),
    };
    return MixResult(
      master: busBuffers[MixerBus.masterId]!,
      buses: busBuffers,
      audibleTrackIds: audible,
    );
  }

  void _mixTrack({
    required MixerTrack track,
    required AudioBuffer? input,
    required int length,
    required double startTimeSeconds,
    required bool heard,
    required Map<String, List<List<double>>> busPlanes,
  }) {
    final destId = busPlanes.containsKey(track.busId)
        ? track.busId
        : MixerBus.masterId;
    final dest = busPlanes[destId]!;
    final hasInput = input != null && input.frames > 0;
    final channels = hasInput ? input.channels : 0;
    if (track.eq != null && channels > 0) {
      track._ensureEqChannels(channels);
    }

    for (var i = 0; i < length; i++) {
      // Pull the raw frame (silence past the end or when missing).
      var left = 0.0;
      var right = 0.0;
      if (hasInput && i < input.frames) {
        if (input.channels == 1) {
          left = input.planes[0][i];
          right = left;
        } else {
          left = input.planes[0][i];
          right = input.planes[1][i];
        }
      }

      // Gate (linked).
      final gate = track.gate;
      if (gate != null && !gate.bypassed) {
        final peak = math.max(left.abs(), right.abs());
        final g = gate.advancePeak(peak);
        left *= g;
        right *= g;
      }

      // EQ (per-channel). For mono inputs both sides share one filter
      // after the upmix so we process left and copy; for stereo, two.
      final eq = track.eq;
      if (eq != null && !eq.bypassed && hasInput) {
        if (input.channels == 1) {
          left = track._eqBank[0].process(left);
          right = left;
        } else {
          left = track._eqBank[0].process(left);
          right = track._eqBank[1].process(right);
        }
      }

      // Compressor (linked).
      final comp = track.compressor;
      if (comp != null && !comp.bypassed) {
        final peak = math.max(left.abs(), right.abs());
        final g = comp.advancePeak(peak);
        left *= g;
        right *= g;
      }

      if (!heard) continue;

      final auto = track.automation?.atSample(
        i,
        sampleRate,
        originSeconds: startTimeSeconds,
      );
      final gainDb = track.faderDb + (auto?.gainDb ?? 0);
      final pan = clampDouble(track.pan + (auto?.pan ?? 0), -1, 1);
      final gain = dbToLinear(gainDb);
      final (gL, gR) = equalPowerPanGains(pan);
      dest[0][i] = finiteOrZero(dest[0][i] + left * gain * gL);
      dest[1][i] = finiteOrZero(dest[1][i] + right * gain * gR);
    }
  }
}
