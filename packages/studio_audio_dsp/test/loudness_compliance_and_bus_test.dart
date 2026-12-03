import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

final isFiniteNumber = predicate<double>(
  (value) => value.isFinite,
  'a finite number',
);

AudioBuffer tone({
  required int sampleRate,
  required int frames,
  required int channels,
  required double amplitude,
  double frequency = 1000,
}) {
  final planes = <List<double>>[];
  for (var c = 0; c < channels; c++) {
    planes.add(
      List<double>.generate(frames, (i) {
        return amplitude * math.sin(2 * math.pi * frequency * i / sampleRate);
      }),
    );
  }
  return AudioBuffer(sampleRate: sampleRate, planes: planes);
}

AudioBuffer constant({
  required int sampleRate,
  required int frames,
  required int channels,
  required double value,
}) {
  return AudioBuffer(
    sampleRate: sampleRate,
    planes: [
      for (var c = 0; c < channels; c++) List<double>.filled(frames, value),
    ],
  );
}

void main() {
  const sr = 48000;
  const auditor = LoudnessComplianceAuditor();

  group('LoudnessStandardPreset', () {
    test('catalog covers the five industry targets', () {
      expect(LoudnessStandardPreset.catalog, hasLength(5));
      expect(LoudnessStandardPreset.ebuR128.targetLufs, -23.0);
      expect(LoudnessStandardPreset.ebuR128.truePeakCeilingDbtp, -1.0);
      expect(LoudnessStandardPreset.ebuR128.lufsToleranceLu, 1.0);
      expect(LoudnessStandardPreset.ebuR128.maxLoudnessRangeLu, 20.0);
      expect(LoudnessStandardPreset.atscA85.targetLufs, -24.0);
      expect(LoudnessStandardPreset.atscA85.truePeakCeilingDbtp, -2.0);
      expect(LoudnessStandardPreset.atscA85.lufsToleranceLu, 2.0);
      expect(LoudnessStandardPreset.youtube.targetLufs, -14.0);
      expect(LoudnessStandardPreset.youtube.truePeakCeilingDbtp, -1.0);
      expect(LoudnessStandardPreset.applePodcasts.targetLufs, -16.0);
      expect(LoudnessStandardPreset.applePodcasts.truePeakCeilingDbtp, -1.0);
      expect(
        LoudnessStandardPreset.shortVideoVertical.id,
        'short-video-vertical',
      );
      expect(LoudnessStandardPreset.shortVideoVertical.targetLufs, -14.0);
      expect(
        LoudnessStandardPreset.shortVideoVertical.truePeakCeilingDbtp,
        -1.0,
      );
      expect(
        LoudnessStandardPreset.shortVideoVertical.maxLoudnessRangeLu,
        11.0,
      );
    });

    test('byId returns catalog constants and rejects unknown ids', () {
      for (final preset in LoudnessStandardPreset.catalog) {
        expect(
          identical(LoudnessStandardPreset.byId(preset.id), preset),
          isTrue,
        );
        expect(preset.nameZh, isNotEmpty);
        expect(preset.nameEn, isNotEmpty);
        expect(preset.loudnormTargetLra, lessThanOrEqualTo(11.0));
      }
      expect(
        () => LoudnessStandardPreset.byId('not-a-preset'),
        throwsArgumentError,
      );
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      for (final preset in LoudnessStandardPreset.catalog) {
        final encoded = preset.toCanonicalJson();
        expect(encoded, contains('"id":"${preset.id}"'));
        expect(encoded.indexOf('"id"'), lessThan(encoded.indexOf('"nameZh"')));
        expect(
          encoded.indexOf('"targetLufs"'),
          lessThan(encoded.indexOf('"truePeakCeilingDbtp"')),
        );
        final restored = LoudnessStandardPreset.fromJson(
          jsonDecode(encoded) as Map<String, Object?>,
        );
        expect(restored, preset);
        expect(restored.toCanonicalJson(), encoded);
      }
    });

    test(
      'fromJson rejects empty id, non-finite values and negative ranges',
      () {
        final base = Map<String, Object?>.from(
          LoudnessStandardPreset.ebuR128.toJson(),
        );
        expect(
          () => LoudnessStandardPreset.fromJson({...base, 'id': ''}),
          throwsA(isA<StudioException>()),
        );
        expect(
          () => LoudnessStandardPreset.fromJson({
            ...base,
            'targetLufs': double.nan,
          }),
          throwsA(isA<StudioException>()),
        );
        expect(
          () => LoudnessStandardPreset.fromJson({
            ...base,
            'lufsToleranceLu': -0.1,
          }),
          throwsA(isA<StudioException>()),
        );
      },
    );
  });

  group('MultiChannelBusMixer', () {
    test('sums dialog, music and SFX onto a stereo master with faders', () {
      final mixer = MultiChannelBusMixer(
        config: MultiChannelBusMixerConfig(
          sampleRate: sr,
          outputChannels: 2,
          ducking: const SidechainDuckSpec(enabled: false),
          tracks: const [
            BusTrackSpec(id: 'vo', bus: MixBusId.dialog, faderDb: 0),
            BusTrackSpec(id: 'bed', bus: MixBusId.music, faderDb: -6),
            BusTrackSpec(id: 'hit', bus: MixBusId.sfx, faderDb: 6),
          ],
        ),
      );
      final frames = 512;
      final vo = constant(
        sampleRate: sr,
        frames: frames,
        channels: 2,
        value: 0.2,
      );
      final bed = constant(
        sampleRate: sr,
        frames: frames,
        channels: 2,
        value: 0.2,
      );
      final hit = constant(
        sampleRate: sr,
        frames: frames,
        channels: 2,
        value: 0.1,
      );
      final result = mixer.mix({'vo': vo, 'bed': bed, 'hit': hit});
      final expected = 0.2 + 0.2 * dbToLinear(-6) + 0.1 * dbToLinear(6);
      expect(result.master.channels, 2);
      expect(result.master.frames, frames);
      expect(result.master.planes[0][0], closeTo(expected, 1e-9));
      expect(result.master.planes[1][0], closeTo(expected, 1e-9));
      expect(result.plan.audibleTrackIds, ['vo', 'bed', 'hit']);
      expect(result.plan.audibleBusIds, ['dialog', 'music', 'sfx', 'master']);
    });

    test('upmixes mono tracks and preserves N-channel layouts', () {
      final mixer = MultiChannelBusMixer(
        config: MultiChannelBusMixerConfig(
          sampleRate: sr,
          ducking: const SidechainDuckSpec(enabled: false),
          tracks: const [
            BusTrackSpec(id: 'mono', bus: MixBusId.dialog),
            BusTrackSpec(id: 'wide', bus: MixBusId.music),
          ],
        ),
      );
      final mono = constant(
        sampleRate: sr,
        frames: 64,
        channels: 1,
        value: 0.25,
      );
      final wide = AudioBuffer(
        sampleRate: sr,
        planes: [
          for (var c = 0; c < 6; c++)
            List<double>.filled(64, c == 4 ? 0.5 : 0.0),
        ],
      );
      final result = mixer.mix({'mono': mono, 'wide': wide});
      expect(result.master.channels, 6);
      for (var c = 0; c < 6; c++) {
        final expected = 0.25 + (c == 4 ? 0.5 : 0.0);
        expect(result.master.planes[c][0], closeTo(expected, 1e-12));
      }
    });

    test('track mute always wins, including over solo', () {
      final mixer = MultiChannelBusMixer(
        config: MultiChannelBusMixerConfig(
          sampleRate: sr,
          ducking: const SidechainDuckSpec(enabled: false),
          tracks: const [
            BusTrackSpec(
              id: 'muted-solo',
              bus: MixBusId.dialog,
              muted: true,
              solo: true,
            ),
            BusTrackSpec(id: 'other', bus: MixBusId.music),
          ],
        ),
      );
      final burst = constant(
        sampleRate: sr,
        frames: 32,
        channels: 2,
        value: 0.4,
      );
      final result = mixer.mix({'muted-solo': burst, 'other': burst});
      expect(result.plan.audibleTrackIds, isEmpty);
      expect(result.master.planes[0], everyElement(closeTo(0.0, 1e-12)));
    });

    test('track solo isolates the soloed track', () {
      final mixer = MultiChannelBusMixer(
        config: MultiChannelBusMixerConfig(
          sampleRate: sr,
          ducking: const SidechainDuckSpec(enabled: false),
          tracks: const [
            BusTrackSpec(id: 'vo', bus: MixBusId.dialog, solo: true),
            BusTrackSpec(id: 'bed', bus: MixBusId.music),
          ],
        ),
      );
      final vo = constant(sampleRate: sr, frames: 32, channels: 2, value: 0.3);
      final bed = constant(sampleRate: sr, frames: 32, channels: 2, value: 0.9);
      final result = mixer.mix({'vo': vo, 'bed': bed});
      expect(result.plan.audibleTrackIds, ['vo']);
      expect(result.master.planes[0][0], closeTo(0.3, 1e-12));
      expect(result.buses[MixBusId.music]!.planes[0][0], closeTo(0.0, 1e-12));
    });

    test('bus mute silences a bus even when its tracks are audible', () {
      final mixer = MultiChannelBusMixer(
        config: MultiChannelBusMixerConfig(
          sampleRate: sr,
          ducking: const SidechainDuckSpec(enabled: false),
          tracks: const [
            BusTrackSpec(id: 'vo', bus: MixBusId.dialog),
            BusTrackSpec(id: 'bed', bus: MixBusId.music),
          ],
          buses: const [BusChannelSpec(id: MixBusId.music, muted: true)],
        ),
      );
      final burst = constant(
        sampleRate: sr,
        frames: 16,
        channels: 2,
        value: 0.2,
      );
      final result = mixer.mix({'vo': burst, 'bed': burst});
      expect(result.plan.audibleTrackIds, ['vo', 'bed']);
      expect(result.plan.audibleBusIds, containsAll(['dialog', 'master']));
      expect(result.plan.audibleBusIds, isNot(contains('music')));
      // Music bus still holds the pre-master sum, but it does not reach master.
      expect(result.buses[MixBusId.music]!.planes[0][0], closeTo(0.2, 1e-12));
      expect(result.master.planes[0][0], closeTo(0.2, 1e-12));
    });

    test(
      'bus solo isolates contribution buses and direct-to-master tracks',
      () {
        final mixer = MultiChannelBusMixer(
          config: MultiChannelBusMixerConfig(
            sampleRate: sr,
            ducking: const SidechainDuckSpec(enabled: false),
            tracks: const [
              BusTrackSpec(id: 'vo', bus: MixBusId.dialog),
              BusTrackSpec(id: 'bed', bus: MixBusId.music),
              BusTrackSpec(id: 'direct', bus: MixBusId.master),
            ],
            buses: const [BusChannelSpec(id: MixBusId.dialog, solo: true)],
          ),
        );
        final burst = constant(
          sampleRate: sr,
          frames: 16,
          channels: 2,
          value: 0.15,
        );
        final result = mixer.mix({'vo': burst, 'bed': burst, 'direct': burst});
        expect(result.plan.audibleBusIds, ['dialog', 'master']);
        expect(result.master.planes[0][0], closeTo(0.15, 1e-12));
      },
    );

    test('dialog sidechain ducks music and SFX, leaving dialog untouched', () {
      final mixer = MultiChannelBusMixer(
        config: MultiChannelBusMixerConfig(
          sampleRate: sr,
          tracks: const [
            BusTrackSpec(id: 'vo', bus: MixBusId.dialog),
            BusTrackSpec(id: 'bed', bus: MixBusId.music),
            BusTrackSpec(id: 'hit', bus: MixBusId.sfx),
          ],
          ducking: const SidechainDuckSpec(
            enabled: true,
            keyBus: MixBusId.dialog,
            targetBuses: [MixBusId.music, MixBusId.sfx],
            thresholdDb: -30,
            reductionDb: 12,
            attackMs: 5,
            releaseMs: 40,
            holdMs: 10,
          ),
        ),
      );
      final frames = (sr * 0.4).round();
      final voice = List<double>.generate(frames, (i) {
        return i < (sr * 0.2).round() ? 0.7 : 0.0;
      });
      final side = AudioBuffer.stereo(
        voice,
        List<double>.from(voice),
        sampleRate: sr,
      );
      final bed = constant(
        sampleRate: sr,
        frames: frames,
        channels: 2,
        value: 0.5,
      );
      final result = mixer.mix({'vo': side, 'bed': bed, 'hit': bed});
      expect(result.plan.ducking.enabled, isTrue);
      expect(result.plan.ducking.maxReductionDb, greaterThan(8));
      expect(result.plan.ducking.maxReductionDb, lessThanOrEqualTo(12.1));
      final mid = (sr * 0.15).round();
      final late = (sr * 0.38).round();
      // Dialog is not ducked.
      expect(result.buses[MixBusId.dialog]!.planes[0][mid], closeTo(0.7, 1e-9));
      // Music / SFX are reduced while the key is open, then recover.
      expect(
        result.buses[MixBusId.music]!.planes[0][mid],
        lessThan(0.5 * dbToLinear(-8)),
      );
      expect(
        result.buses[MixBusId.sfx]!.planes[0][mid],
        closeTo(result.buses[MixBusId.music]!.planes[0][mid], 1e-12),
      );
      expect(result.buses[MixBusId.music]!.planes[0][late], greaterThan(0.45));
      expect(result.plan.ducking.gainLinear, everyElement(isFiniteNumber));
    });

    test('True-Peak limiter plan flags an over-ceiling master', () {
      final hot =
          MultiChannelBusMixer(
            config: MultiChannelBusMixerConfig(
              sampleRate: sr,
              ducking: const SidechainDuckSpec(enabled: false),
              tracks: const [BusTrackSpec(id: 'vo', bus: MixBusId.dialog)],
            ),
          ).mix({
            'vo': tone(
              sampleRate: sr,
              frames: sr,
              channels: 2,
              amplitude: 0.95,
            ),
          }, preset: LoudnessStandardPreset.ebuR128);
      expect(hot.plan.limiterPlan.masterTruePeakDbtp, isFiniteNumber);
      expect(hot.plan.limiterPlan.ceilingDbtp, -1.0);
      expect(hot.plan.limiterPlan.limiterRequired, isTrue);
      expect(hot.plan.limiterPlan.headroomDb, lessThan(0));

      final quiet =
          MultiChannelBusMixer(
            config: MultiChannelBusMixerConfig(
              sampleRate: sr,
              ducking: const SidechainDuckSpec(enabled: false),
              tracks: const [
                BusTrackSpec(id: 'vo', bus: MixBusId.dialog, faderDb: -24),
              ],
            ),
          ).mix({
            'vo': tone(
              sampleRate: sr,
              frames: 2048,
              channels: 2,
              amplitude: 0.05,
            ),
          }, preset: LoudnessStandardPreset.ebuR128);
      expect(quiet.plan.limiterPlan.limiterRequired, isFalse);
      expect(quiet.plan.limiterPlan.headroomDb, greaterThan(0));
    });

    test('config and mix-plan canonical JSON round-trip', () {
      final config = MultiChannelBusMixerConfig(
        sampleRate: sr,
        outputChannels: 2,
        tracks: const [
          BusTrackSpec(id: 'vo', bus: MixBusId.dialog, faderDb: -1.5),
          BusTrackSpec(id: 'bed', bus: MixBusId.music, muted: false),
        ],
        buses: const [BusChannelSpec(id: MixBusId.music, faderDb: -3)],
        ducking: const SidechainDuckSpec(reductionDb: 8, attackMs: 15),
      );
      final encoded = config.toCanonicalJson();
      expect(
        encoded.indexOf('"sampleRate"'),
        lessThan(encoded.indexOf('"tracks"')),
      );
      final restored = MultiChannelBusMixerConfig.fromJson(
        jsonDecode(encoded) as Map<String, Object?>,
      );
      expect(restored.toCanonicalJson(), encoded);

      final result = MultiChannelBusMixer(config: config).mix({
        'vo': constant(sampleRate: sr, frames: 8, channels: 2, value: 0.1),
        'bed': constant(sampleRate: sr, frames: 8, channels: 2, value: 0.1),
      });
      final planJson = result.plan.toCanonicalJson();
      final plan = BusMixPlan.fromJson(
        jsonDecode(planJson) as Map<String, Object?>,
      );
      expect(plan.toCanonicalJson(), planJson);
      expect(
        plan.limiterPlan.toCanonicalJson(),
        result.plan.limiterPlan.toCanonicalJson(),
      );
    });

    test('rejects invalid sample rates and duplicate track ids', () {
      expect(
        () => MultiChannelBusMixerConfig(sampleRate: 0, tracks: const []),
        throwsA(isA<StudioException>()),
      );
      expect(
        () => MultiChannelBusMixerConfig(
          sampleRate: sr,
          tracks: const [
            BusTrackSpec(id: 'vo'),
            BusTrackSpec(id: 'vo'),
          ],
        ),
        throwsA(isA<StudioException>()),
      );
    });
  });

  group('LoudnessComplianceAuditor', () {
    test('marks an in-tolerance EBU R128 reading as compliant', () {
      final report = auditor.audit(
        integratedLufs: -22.6,
        loudnessRangeLu: 7.0,
        truePeakDbtp: -1.2,
        preset: LoudnessStandardPreset.ebuR128,
      );
      expect(report.compliant, isTrue);
      expect(report.status, 'compliant');
      expect(report.violations, isEmpty);
      expect(report.remediationZh, contains('已符合'));
      expect(report.remediationEn, contains('already complies'));
      expect(report.correction.gainAdjustmentDb, closeTo(-0.4, 1e-12));
      expect(report.correction.limiterRequired, isFalse);
    });

    test('flags loudness too high / too low with exact gain correction', () {
      final high = auditor.audit(
        integratedLufs: -10.0,
        loudnessRangeLu: 5.0,
        truePeakDbtp: -8.0,
        preset: LoudnessStandardPreset.ebuR128,
      );
      expect(high.compliant, isFalse);
      expect(high.status, 'noncompliant');
      expect(high.violations.map((v) => v.code), [
        LoudnessViolationCode.integratedTooHigh,
      ]);
      expect(high.correction.gainAdjustmentDb, closeTo(-13.0, 1e-12));
      expect(high.correction.predictedTruePeakDbtp, closeTo(-21.0, 1e-12));
      expect(high.remediationZh, contains('偏高'));
      expect(high.remediationEn, contains('too high'));
      expect(high.remediationZh, contains('衰减 13.00 dB'));
      expect(high.remediationEn, contains('attenuate by 13.00 dB'));

      final low = auditor.audit(
        integratedLufs: -30.0,
        loudnessRangeLu: 4.0,
        truePeakDbtp: -18.0,
        preset: LoudnessStandardPreset.youtube,
      );
      expect(low.violations.map((v) => v.code), [
        LoudnessViolationCode.integratedTooLow,
      ]);
      expect(low.correction.gainAdjustmentDb, closeTo(16.0, 1e-12));
      expect(low.remediationZh, contains('偏低'));
      expect(low.remediationEn, contains('too low'));
      expect(low.remediationZh, contains('提升 16.00 dB'));
    });

    test('flags True-Peak overage and wide LRA, including after gain', () {
      final report = auditor.audit(
        integratedLufs: -14.0,
        loudnessRangeLu: 25.0,
        truePeakDbtp: 0.3,
        preset: LoudnessStandardPreset.shortVideoVertical,
      );
      expect(
        report.violations.map((v) => v.code),
        containsAll([
          LoudnessViolationCode.truePeakExceeded,
          LoudnessViolationCode.lraTooWide,
        ]),
      );
      expect(report.correction.limiterRequired, isTrue);
      expect(report.correction.limiterCeilingDbtp, -1.0);
      expect(report.remediationZh, contains('限幅器'));
      expect(report.remediationEn, contains('True-Peak'));
      expect(report.remediationZh, contains('响度范围'));
      expect(report.remediationEn, contains('Loudness range'));
    });

    test('emits deterministic two-pass linear loudnorm parameters', () {
      final report = auditor.audit(
        integratedLufs: -18.37,
        loudnessRangeLu: 6.4,
        truePeakDbtp: -1.55,
        measuredThreshLufs: -28.91,
        targetOffset: 0.12,
        preset: LoudnessStandardPreset.applePodcasts,
      );
      expect(report.correction.gainAdjustmentDb, closeTo(2.37, 1e-12));
      final fields = report.correction.loudnorm.orderedFields;
      expect(fields.keys.toList(), LoudnormParameters.keyOrder);
      expect(fields['I'], '-16.0');
      expect(fields['TP'], '-1.0');
      expect(fields['LRA'], '11.0');
      expect(fields['measured_I'], '-18.37');
      expect(fields['measured_LRA'], '6.40');
      expect(fields['measured_TP'], '-1.55');
      expect(fields['measured_thresh'], '-28.91');
      expect(fields['offset'], '0.12');
      expect(fields['linear'], 'true');
      expect(fields['print_format'], 'json');
      expect(
        report.correction.loudnorm.filterString,
        startsWith('loudnorm=I=-16.0:TP=-1.0:LRA=11.0:'),
      );
      expect(
        report.remediationEn,
        contains(report.correction.loudnorm.filterString),
      );
    });

    test('ATSC A/85 uses a -24 LUFS / -2.0 dBTP window of ±2 LU', () {
      final inside = auditor.audit(
        integratedLufs: -22.1,
        loudnessRangeLu: 10.0,
        truePeakDbtp: -2.1,
        preset: LoudnessStandardPreset.atscA85,
      );
      expect(inside.compliant, isTrue);
      final outside = auditor.audit(
        integratedLufs: -21.5,
        loudnessRangeLu: 10.0,
        truePeakDbtp: -1.5,
        preset: LoudnessStandardPreset.atscA85,
      );
      expect(outside.compliant, isFalse);
      expect(
        outside.violations.map((v) => v.code),
        containsAll([
          LoudnessViolationCode.integratedTooHigh,
          LoudnessViolationCode.truePeakExceeded,
        ]),
      );
    });

    test(
      'canonical JSON round-trip preserves status, plan and bilingual text',
      () {
        final report = auditor.audit(
          integratedLufs: -9.5,
          loudnessRangeLu: 8.25,
          truePeakDbtp: -0.4,
          preset: LoudnessStandardPreset.ebuR128,
          measuredThreshLufs: -19.5,
          targetOffset: 0.0,
        );
        final encoded = report.toCanonicalJson();
        expect(
          encoded.indexOf('"kind"'),
          lessThan(encoded.indexOf('"preset"')),
        );
        expect(
          encoded.indexOf('"remediationZh"'),
          lessThan(encoded.indexOf('"remediationEn"')),
        );
        final restored = LoudnessComplianceReport.fromJson(
          jsonDecode(encoded) as Map<String, Object?>,
        );
        expect(restored.toCanonicalJson(), encoded);
        expect(restored.compliant, isFalse);
        expect(restored.remediationZh, report.remediationZh);
        expect(restored.remediationEn, report.remediationEn);
        expect(
          restored.correction.loudnorm.filterString,
          report.correction.loudnorm.filterString,
        );
      },
    );

    test('rejects non-finite measurements and a negative LRA', () {
      expect(
        () => auditor.audit(
          integratedLufs: double.nan,
          loudnessRangeLu: 4,
          truePeakDbtp: -2,
          preset: LoudnessStandardPreset.ebuR128,
        ),
        throwsA(isA<StudioException>()),
      );
      expect(
        () => auditor.audit(
          integratedLufs: -23,
          loudnessRangeLu: 4,
          truePeakDbtp: double.infinity,
          preset: LoudnessStandardPreset.ebuR128,
        ),
        throwsA(isA<StudioException>()),
      );
      expect(
        () => auditor.audit(
          integratedLufs: -23,
          loudnessRangeLu: -0.01,
          truePeakDbtp: -2,
          preset: LoudnessStandardPreset.ebuR128,
        ),
        throwsA(isA<StudioException>()),
      );
    });
  });
}
