import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  var previous = -1;
  for (final key in keys) {
    final token = '"$key"';
    final index = encoded.indexOf(token);
    expect(index, greaterThan(-1), reason: 'missing key $key in $encoded');
    expect(index, greaterThan(previous), reason: 'key order broke at $key');
    previous = index;
  }
}

Map<String, Object?> decodeMap(String encoded) {
  return jsonDecode(encoded) as Map<String, Object?>;
}

void expectCanonicalRoundTrip<T>(
  T value,
  String Function(T value) encode,
  T Function(Map<String, Object?> json) decode,
  List<String> keys,
) {
  final first = encode(value);
  expectKeyOrder(first, keys);
  final restored = decode(decodeMap(first));
  expect(restored, value);
  expect(encode(restored), first);
}

DialogueDiagnosticProfile cleanProfile({
  double integratedLufs = -18,
  double truePeakDbTp = -6,
  double noiseFloorDb = -55,
  double lowFreqRumbleDb = -40,
  double sibilanceExcessDb = 1,
  double? reverbRt60Sec,
}) {
  return DialogueDiagnosticProfile(
    integratedLufs: integratedLufs,
    truePeakDbTp: truePeakDbTp,
    noiseFloorDb: noiseFloorDb,
    lowFreqRumbleDb: lowFreqRumbleDb,
    sibilanceExcessDb: sibilanceExcessDb,
    reverbRt60Sec: reverbRt60Sec,
  );
}

/// Diagnostic matching the Increment 20.01 E2E test wav: strong 40 Hz
/// rumble, 7 kHz sibilance excess, -40 dB noise floor, hot true peak.
DialogueDiagnosticProfile e2eProfile() {
  return DialogueDiagnosticProfile(
    integratedLufs: -12,
    truePeakDbTp: -0.5,
    noiseFloorDb: -40,
    lowFreqRumbleDb: -4,
    sibilanceExcessDb: 6,
  );
}

void main() {
  const planner = DialogueCleanupPlanner();

  group('DialogueCleanupPreset catalog', () {
    test('exposes four stable snake_case presets with bilingual names', () {
      expect(DialogueCleanupPresetId.catalog, hasLength(4));
      expect(DialogueCleanupPresetId.catalog.map((id) => id.id).toList(), [
        'podcast_close_mic',
        'interview_room_reverb',
        'outdoor_wind_rumble',
        'broadcast_voiceover',
      ]);
      expect(DialogueCleanupPreset.catalog, hasLength(4));
      expect(DialogueCleanupPreset.podcastCloseMic.nameZh, '播客近讲麦');
      expect(DialogueCleanupPreset.podcastCloseMic.nameEn, 'Podcast Close Mic');
      expect(
        DialogueCleanupPreset.interviewRoomReverb.nameEn,
        'Interview Room Reverb',
      );
      expect(
        DialogueCleanupPreset.outdoorWindRumble.nameEn,
        'Outdoor Wind Rumble',
      );
      expect(
        DialogueCleanupPreset.broadcastVoiceover.nameEn,
        'Broadcast Voiceover',
      );
      expect(
        DialogueCleanupPreset.fromId('broadcast_voiceover').master.targetLufs,
        -14,
      );
      expect(DialogueCleanupPreset.podcastCloseMic.master.targetLufs, -16);
      for (final preset in DialogueCleanupPreset.catalog) {
        expect(preset.master.truePeakCeilingDbTp, -1.0);
        expect(DialogueCleanupPreset.byId(preset.id), preset);
        expect(DialogueCleanupPreset.fromId(preset.id.id), preset);
      }
    });

    test('outdoor wind rumble uses a 110–130 Hz cascaded high-pass', () {
      final dePlosive = DialogueCleanupPreset.outdoorWindRumble.dePlosive;
      expect(dePlosive.cutoffHz, inInclusiveRange(110, 130));
      expect(dePlosive.poles, 2);
      expect(dePlosive.cascadeCount, 2);
      expect(dePlosive.order, 4);
    });

    test('interview preset enables mild afftdn; podcast does not', () {
      expect(
        DialogueCleanupPreset.interviewRoomReverb.noiseGate.afftdnReductionDb,
        greaterThan(0),
      );
      expect(
        DialogueCleanupPreset.outdoorWindRumble.noiseGate.afftdnReductionDb,
        greaterThan(0),
      );
      expect(
        DialogueCleanupPreset.podcastCloseMic.noiseGate.afftdnReductionDb,
        0,
      );
      expect(
        DialogueCleanupPreset.broadcastVoiceover.noiseGate.afftdnReductionDb,
        0,
      );
    });

    test('fromId rejects unknown identifiers', () {
      expect(
        () => DialogueCleanupPresetId.fromId('not-a-preset'),
        throwsArgumentError,
      );
    });
  });

  group('parameter guardrails', () {
    test('rejects out-of-range and non-finite de-plosive values', () {
      expect(() => DialogueDePlosiveSpec(cutoffHz: 39.9), throwsArgumentError);
      expect(() => DialogueDePlosiveSpec(cutoffHz: 200.1), throwsArgumentError);
      expect(
        () => DialogueDePlosiveSpec(cutoffHz: 80, poles: 0),
        throwsArgumentError,
      );
      expect(
        () => DialogueDePlosiveSpec(cutoffHz: 80, cascadeCount: 3),
        throwsArgumentError,
      );
      expect(
        () => DialogueDePlosiveSpec(cutoffHz: double.nan),
        throwsArgumentError,
      );
    });

    test('rejects out-of-range de-esser, gate, EQ and limiter values', () {
      expect(
        () => DialogueDeEsserSpec(
          centerFrequencyHz: 3000,
          intensity: 0.5,
          maxReductionDb: 6,
        ),
        throwsArgumentError,
      );
      expect(
        () => DialogueDeEsserSpec(
          centerFrequencyHz: 7000,
          intensity: 1.1,
          maxReductionDb: 6,
        ),
        throwsArgumentError,
      );
      expect(
        () => DialogueNoiseGateSpec(
          thresholdDb: 0.1,
          rangeDb: -24,
          attackMs: 5,
          releaseMs: 80,
        ),
        throwsArgumentError,
      );
      expect(
        () => DialogueNoiseGateSpec(
          thresholdDb: -32,
          rangeDb: 1,
          attackMs: 5,
          releaseMs: 80,
        ),
        throwsArgumentError,
      );
      expect(
        () => DialogueClarityEqSpec(
          warmthFrequencyHz: 200,
          warmthGainDb: 12.1,
          presenceFrequencyHz: 3500,
          presenceGainDb: 2,
        ),
        throwsArgumentError,
      );
      expect(
        () => DialogueMasterLimiterSpec(
          targetLufs: -7,
          truePeakCeilingDbTp: -1,
          compressorThresholdDb: -18,
          compressorRatio: 3,
          compressorAttackMs: 10,
          compressorReleaseMs: 80,
        ),
        throwsArgumentError,
      );
      expect(
        () => DialogueDiagnosticProfile(
          integratedLufs: double.infinity,
          truePeakDbTp: -6,
          noiseFloorDb: -50,
          lowFreqRumbleDb: -40,
          sibilanceExcessDb: 0,
        ),
        throwsArgumentError,
      );
    });
  });

  group('FFmpeg 7.1.5 unit compilation', () {
    test('high-pass cascade compiles to one fragment per stage', () {
      final single = DialogueDePlosiveSpec(cutoffHz: 80, poles: 2);
      expect(single.toFilterFragment(), 'highpass=f=80.0:poles=2');
      final cascaded = DialogueDePlosiveSpec(
        cutoffHz: 120,
        poles: 2,
        cascadeCount: 2,
      );
      expect(
        cascaded.toFilterFragment(),
        'highpass=f=120.0:poles=2,highpass=f=120.0:poles=2',
      );
    });

    test('gate and compressor compile dB values to linear amplitudes', () {
      final gate = DialogueNoiseGateSpec(
        thresholdDb: -32,
        rangeDb: -24,
        attackMs: 5,
        releaseMs: 80,
        ratio: 10,
      );
      expect(gate.thresholdLinear, closeTo(math.pow(10, -32 / 20), 1e-12));
      expect(gate.rangeLinear, closeTo(math.pow(10, -24 / 20), 1e-12));
      final fragment = gate.toFilterFragment();
      expect(fragment, startsWith('agate='));
      expect(fragment, contains('threshold=0.02511886'));
      expect(fragment, contains('range=0.06309573'));
      expect(fragment, isNot(contains('threshold=-32')));
      expect(fragment, isNot(contains('range=-24')));

      final master = DialogueMasterLimiterSpec(
        targetLufs: -16,
        truePeakCeilingDbTp: -1,
        compressorThresholdDb: -18,
        compressorRatio: 3,
        compressorAttackMs: 10,
        compressorReleaseMs: 80,
        compressorMakeupDb: 3,
        compressorKneeDb: 6,
      );
      expect(
        master.compressorThresholdLinear,
        closeTo(math.pow(10, -18 / 20), 1e-12),
      );
      expect(
        master.compressorMakeupLinear,
        closeTo(math.pow(10, 3 / 20), 1e-12),
      );
      expect(master.limiterLimitLinear, closeTo(math.pow(10, -1 / 20), 1e-12));
      final compressor = master.toCompressorFragment();
      expect(compressor, contains('threshold=0.12589254'));
      expect(compressor, contains('makeup=1.41253754'));
      expect(compressor, isNot(contains('threshold=-18')));
      expect(
        master.toLimiterFragment(),
        'alimiter=limit=0.89125094:attack=5.0:release=50.0:level=false:latency=true',
      );
    });

    test('de-esser compiles a peaking equalizer cut at the Hertz centre', () {
      final spec = DialogueDeEsserSpec(
        centerFrequencyHz: 7000,
        intensity: 0.45,
        maxReductionDb: 8,
        q: 2.5,
      );
      final fragment = spec.toFilterFragment()!;
      expect(fragment, contains('equalizer=f=7000.0:t=q:w=2.5:g=-8.0'));
      expect(fragment, contains('deesser=i=0.45:m='));
      expect(spec.maxDeessLinear, closeTo(8 / 18, 1e-12));
    });

    test('afftdn is prepended only when reduction is positive', () {
      final silent = DialogueNoiseGateSpec(
        thresholdDb: -32,
        rangeDb: -24,
        attackMs: 5,
        releaseMs: 80,
      );
      expect(silent.toFilterFragment(), startsWith('agate='));
      expect(silent.toFilterFragment(), isNot(contains('afftdn')));
      final denoise = DialogueNoiseGateSpec(
        thresholdDb: -30,
        rangeDb: -36,
        attackMs: 8,
        releaseMs: 120,
        afftdnReductionDb: 10,
        afftdnNoiseFloorDb: -50,
      );
      expect(
        denoise.toFilterFragment(),
        startsWith('afftdn=nr=10.0:nf=-50.0,agate='),
      );
    });
  });

  group('canonical JSON round-trip', () {
    test('every catalog preset round-trips with a fixed key order', () {
      for (final preset in DialogueCleanupPreset.catalog) {
        expectCanonicalRoundTrip(
          preset,
          (value) => value.toCanonicalJson(),
          DialogueCleanupPreset.fromJson,
          DialogueCleanupPreset.jsonKeys,
        );
      }
    });

    test('diagnostic, warning, estimate and full plan are byte-stable', () {
      expectCanonicalRoundTrip(
        e2eProfile(),
        (value) => value.toCanonicalJson(),
        DialogueDiagnosticProfile.fromJson,
        DialogueDiagnosticProfile.jsonKeys,
      );
      expectCanonicalRoundTrip(
        DialogueCleanupWarning.strongPlosives(),
        (value) => value.toCanonicalJson(),
        DialogueCleanupWarning.fromJson,
        DialogueCleanupWarning.jsonKeys,
      );
      final plan = planner.plan(
        profile: e2eProfile(),
        presetId: DialogueCleanupPresetId.podcastCloseMic,
      );
      expectCanonicalRoundTrip(
        plan.estimate,
        (value) => value.toCanonicalJson(),
        DialogueImprovementEstimate.fromJson,
        DialogueImprovementEstimate.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan,
        (value) => value.toCanonicalJson(),
        DialogueCleanupPlan.fromJson,
        DialogueCleanupPlan.jsonKeys,
      );
      expect(plan.toCanonicalJson(), plan.toCanonicalJson());
    });

    test('optional reverb and afftdn floor stay null across a round-trip', () {
      final profile = cleanProfile();
      expect(profile.reverbRt60Sec, isNull);
      final encoded = profile.toCanonicalJson();
      expect(encoded, contains('"reverbRt60Sec":null'));
      expect(
        DialogueDiagnosticProfile.fromJson(decodeMap(encoded)).reverbRt60Sec,
        isNull,
      );
    });
  });

  group('DialogueCleanupPlanner adaptation', () {
    test('high rumble raises the high-pass cutoff and cascades two stages', () {
      final clean = planner.plan(
        profile: cleanProfile(),
        preset: DialogueCleanupPreset.podcastCloseMic,
      );
      expect(clean.dePlosive.cutoffHz, 80);
      expect(clean.dePlosive.cascadeCount, 1);
      expect(
        clean.warnings.map((warning) => warning.code),
        isNot(contains(DialogueCleanupWarning.strongPlosivesCode)),
      );

      final dirty = planner.plan(
        profile: e2eProfile(),
        preset: DialogueCleanupPreset.podcastCloseMic,
      );
      expect(dirty.dePlosive.cutoffHz, 100);
      expect(dirty.dePlosive.poles, 2);
      expect(dirty.dePlosive.cascadeCount, 2);
      expect(
        dirty.filterGraph,
        contains('highpass=f=100.0:poles=2,highpass=f=100.0:poles=2'),
      );
      expect(
        dirty.estimate.estimatedRumbleReductionDb,
        greaterThanOrEqualTo(15),
      );
      expect(
        dirty.warnings.map((warning) => warning.code),
        contains(DialogueCleanupWarning.strongPlosivesCode),
      );
    });

    test(
      'high sibilance increases the peaking cut without leaving 5–9 kHz',
      () {
        final clean = planner.plan(
          profile: cleanProfile(),
          preset: DialogueCleanupPreset.podcastCloseMic,
        );
        expect(clean.deEsser.maxReductionDb, 6);
        final dirty = planner.plan(
          profile: e2eProfile(),
          preset: DialogueCleanupPreset.podcastCloseMic,
        );
        expect(dirty.deEsser.maxReductionDb, 9);
        expect(dirty.deEsser.centerFrequencyHz, 7000);
        expect(
          dirty.filterGraph,
          contains('equalizer=f=7000.0:t=q:w=2.5:g=-9.0'),
        );
        expect(dirty.estimate.estimatedSibilanceReductionDb, 9);
        expect(
          dirty.warnings.map((warning) => warning.code),
          contains(DialogueCleanupWarning.strongSibilanceCode),
        );
      },
    );

    test('gate threshold rises with the noise floor but never cuts speech', () {
      final quiet = planner.plan(
        profile: cleanProfile(noiseFloorDb: -55, integratedLufs: -16),
        preset: DialogueCleanupPreset.podcastCloseMic,
      );
      expect(quiet.noiseGate.thresholdDb, -32);

      final noisier = planner.plan(
        profile: cleanProfile(noiseFloorDb: -22, integratedLufs: -12),
        preset: DialogueCleanupPreset.podcastCloseMic,
      );
      // Suggested is -14, but speech guard caps at -12 - 8 = -20.
      expect(noisier.noiseGate.thresholdDb, -20);
      expect(
        noisier.noiseGate.thresholdDb,
        lessThanOrEqualTo(-12 - DialogueCleanupPlanner.speechGuardDb),
      );

      final lowSnr = planner.plan(
        profile: cleanProfile(
          integratedLufs: -18,
          noiseFloorDb: -20,
          truePeakDbTp: 0.2,
          reverbRt60Sec: 0.9,
        ),
      );
      expect(lowSnr.warnings.map((warning) => warning.code).toList(), [
        DialogueCleanupWarning.severeClippingCode,
        DialogueCleanupWarning.veryLowSnrCode,
        DialogueCleanupWarning.strongRoomReverbCode,
      ]);
    });

    test('compiled graph is deterministic and uses linear limiter units', () {
      final a = planner.plan(
        profile: e2eProfile(),
        presetId: DialogueCleanupPresetId.podcastCloseMic,
      );
      final b = planner.plan(
        profile: e2eProfile(),
        presetId: DialogueCleanupPresetId.podcastCloseMic,
      );
      expect(a.filterGraph, b.filterGraph);
      expect(a.filterGraph, contains('highpass='));
      expect(a.filterGraph, contains('agate='));
      expect(a.filterGraph, contains('equalizer='));
      expect(a.filterGraph, contains('acompressor='));
      expect(a.filterGraph, contains('alimiter=limit=0.89125094'));
      expect(a.filterGraph, contains('level=false'));
      expect(a.filterGraph, contains('latency=true'));
      expect(a.filterGraph, isNot(contains('afftdn=')));
      // Stage order: HPF, gate, clarity EQ, de-ess, compressor, limiter.
      final highpass = a.filterGraph.indexOf('highpass=');
      final gate = a.filterGraph.indexOf('agate=');
      final eq = a.filterGraph.indexOf('equalizer=');
      final comp = a.filterGraph.indexOf('acompressor=');
      final limiter = a.filterGraph.indexOf('alimiter=');
      expect(highpass, lessThan(gate));
      expect(gate, lessThan(eq));
      expect(eq, lessThan(comp));
      expect(comp, lessThan(limiter));
    });

    test('interview and outdoor graphs include afftdn; makeup can rise to target LUFS', () {
      final interview = planner.plan(
        profile: cleanProfile(integratedLufs: -22, reverbRt60Sec: 0.4),
        presetId: DialogueCleanupPresetId.interviewRoomReverb,
      );
      expect(interview.filterGraph, contains('afftdn=nr=10.0:nf=-50.0'));
      expect(interview.master.compressorMakeupDb, 6);
      expect(interview.estimate.estimatedOutputLufs, -16);
      expect(
        interview.estimate.estimatedOutputTruePeakDbTp,
        lessThanOrEqualTo(-1.0),
      );

      final outdoor = planner.plan(
        profile: e2eProfile(),
        presetId: DialogueCleanupPresetId.outdoorWindRumble,
      );
      expect(outdoor.dePlosive.cutoffHz, 140);
      expect(outdoor.dePlosive.cascadeCount, 2);
      expect(outdoor.filterGraph, contains('afftdn='));
    });

    test(
      'custom preset overrides are honoured and stay web-safe to compile',
      () {
        final custom = DialogueCleanupPreset.broadcastVoiceover.copyWith(
          dePlosive: DialogueDePlosiveSpec(
            cutoffHz: 90,
            poles: 2,
            cascadeCount: 1,
          ),
          deEsser: DialogueCleanupPreset.broadcastVoiceover.deEsser.copyWith(
            useFfmpegDeesser: false,
            maxReductionDb: 5,
          ),
        );
        final plan = planner.plan(
          profile: cleanProfile(sibilanceExcessDb: 0, lowFreqRumbleDb: -50),
          preset: custom,
        );
        expect(plan.presetId, DialogueCleanupPresetId.broadcastVoiceover);
        expect(plan.dePlosive.cutoffHz, 90);
        expect(plan.deEsser.maxReductionDb, 5);
        expect(plan.filterGraph, contains('equalizer=f=7500.0'));
        expect(plan.filterGraph, isNot(contains('deesser=')));
        expect(plan.master.targetLufs, -14);
      },
    );
  });

  group('web safety and symbol isolation', () {
    test('dialogue_cleanup library sources do not import dart:io or use 64-bit literals', () {
      final root = Directory(
        'packages/studio_audio_dsp/lib/src/dialogue_cleanup',
      );
      final fallback = Directory('lib/src/dialogue_cleanup');
      final dir = root.existsSync() ? root : fallback;
      expect(dir.existsSync(), isTrue, reason: 'missing ${dir.path}');
      final dartFiles = dir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList();
      expect(dartFiles, isNotEmpty);
      final forbidden = RegExp(
        r"""import\s+['\"]dart:io['\"]|0x7fffffffffffffff|1\s*<<\s*6[2-9]|922337203685477""",
      );
      for (final file in dartFiles) {
        final source = file.readAsStringSync();
        expect(
          forbidden.hasMatch(source),
          isFalse,
          reason: '${file.path} contains a web-unsafe construct',
        );
      }
    });

    test('existing FX-chain and stem symbols remain distinct', () {
      final fxLimiter = AudioFxLimiterSpec(limitDb: -1.0);
      final fxDeEsser = DeEsserSpec(centerFrequencyHz: 7000, intensity: 0.5);
      final dialogueDeEsser = DialogueDeEsserSpec(
        centerFrequencyHz: 7000,
        intensity: 0.5,
        maxReductionDb: 6,
      );
      final stem = StemMixTemplate.youtubeCreatorMix;
      expect(fxLimiter.limitDb, -1.0);
      expect(fxDeEsser.centerFrequencyHz, 7000);
      expect(dialogueDeEsser.maxReductionDb, 6);
      expect(stem.masterTruePeakCeilingDbTp, isNot(isNaN));
      expect(
        fxDeEsser.toFilterFragment(),
        isNot(dialogueDeEsser.toFilterFragment()),
      );
    });
  });
}
