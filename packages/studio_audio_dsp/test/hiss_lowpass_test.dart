/// Phase 30.04 standalone hiss lowpass planner tests.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'package:studio_audio_dsp/src/hiss_lowpass/hiss_lowpass_units.dart';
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

void expectFilterArgs(String stage, String name, List<String> keys) {
  expect(stage.startsWith('$name='), isTrue, reason: stage);
  final args = stage.substring('$name='.length).split(':');
  expect(args, hasLength(keys.length), reason: stage);
  for (var i = 0; i < keys.length; i++) {
    expect(
      args[i].startsWith('${keys[i]}='),
      isTrue,
      reason: 'expected key ${keys[i]} at position $i in $stage',
    );
  }
}

bool hasWarning(HissLowpassPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

HissLowpassInput bed({
  double durationSec = 3.0,
  int sampleRateHz = 48000,
  int channelCount = 2,
  int inputIndex = 0,
  double? cutoffHz,
  int? poles,
  double? mix,
}) {
  return HissLowpassInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    cutoffHz: cutoffHz,
    poles: poles,
    mix: mix,
  );
}

String lowpassStage(HissLowpassPlan plan) {
  final graph = plan.filterGraph;
  final start = graph.indexOf('lowpass=');
  expect(start, greaterThan(-1), reason: graph);
  final end = graph.indexOf('[${plan.outputLabel}]', start);
  expect(end, greaterThan(start), reason: graph);
  return graph.substring(start, end);
}

void expectNoForbidden(String graph) {
  expect(graph.contains('highpass'), isFalse, reason: graph);
  expect(graph.contains('afftdn'), isFalse, reason: graph);
  expect(graph.contains('deesser'), isFalse, reason: graph);
  expect(graph.contains('adeclick'), isFalse, reason: graph);
  expect(graph.contains('adeclip'), isFalse, reason: graph);
  expect(graph.contains('acrossfade'), isFalse, reason: graph);
  expect(graph.contains('afade'), isFalse, reason: graph);
  expect(graph.contains('loudnorm'), isFalse, reason: graph);
  expect(graph.contains('adelay'), isFalse, reason: graph);
  expect(graph.contains('aloop'), isFalse, reason: graph);
  expect(graph.contains('anoisesrc'), isFalse, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
  expect(graph.contains('width_type'), isFalse, reason: graph);
  expect(graph.contains('outdoor_wind_rumble'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_40'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_80'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_120'), isFalse, reason: graph);
  expect(emitsFfmpegDefaultCutoff(graph), isFalse, reason: graph);
  expect(graph.contains('DialogueCleanup'), isFalse, reason: graph);
  expect(graph.contains('RumbleHighpass'), isFalse, reason: graph);
}

void expectNoForgedDetection(HissLowpassPlan plan) {
  expectNoForbidden(plan.filterGraph);
  final encoded = plan.toCanonicalJson();
  expect(encoded.contains('detectedHiss'), isFalse, reason: encoded);
  expect(encoded.contains('detected_hiss'), isFalse, reason: encoded);
  expect(encoded.contains('forged'), isFalse, reason: encoded);
  expect(encoded.contains('outdoor_wind_rumble'), isFalse, reason: encoded);
  expect(encoded.contains('rumble_cut_40'), isFalse, reason: encoded);
  expect(encoded.contains('rumble_cut_80'), isFalse, reason: encoded);
  expect(encoded.contains('rumble_cut_120'), isFalse, reason: encoded);
  expect(plan.filterGraph.contains('enable='), isFalse);
  expect(plan.filterGraph.contains('lowpass='), plan.appliesLowpass);
}

void main() {
  const planner = HissLowpassPlanner();

  group('HissLowpassPreset catalog', () {
    test('exposes four stable snake_case presets with documented defaults', () {
      expect(HissLowpassPresetId.catalog, hasLength(4));
      expect(HissLowpassPresetId.catalog.map((id) => id.id).toList(), [
        'hiss_cut_8k',
        'hiss_cut_10k',
        'hiss_cut_12k',
        'report_only',
      ]);
      expect(HissLowpassPreset.catalog, hasLength(4));

      final cut8k = HissLowpassPreset.hissCut8k;
      expect(cut8k.nameZh, '嘶声切除 8 千赫');
      expect(cut8k.nameEn, 'Hiss cut 8 kHz');
      expect(cut8k.cutoffHz, 8000.0);
      expect(cut8k.poles, 2);
      expect(cut8k.mix, 1.0);
      expect(cut8k.reportsOnly, isFalse);

      final cut10k = HissLowpassPreset.hissCut10k;
      expect(cut10k.nameEn, 'Hiss cut 10 kHz');
      expect(cut10k.cutoffHz, 10000.0);
      expect(cut10k.poles, 2);
      expect(cut10k.mix, 1.0);
      expect(cut10k.reportsOnly, isFalse);

      final cut12k = HissLowpassPreset.hissCut12k;
      expect(cut12k.nameEn, 'Hiss cut 12 kHz');
      expect(cut12k.cutoffHz, 12000.0);
      expect(cut12k.poles, 2);
      expect(cut12k.mix, 1.0);
      expect(cut12k.reportsOnly, isFalse);

      final report = HissLowpassPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.cutoffHz, 10000.0);
      expect(report.poles, 2);
      expect(report.mix, 1.0);
      expect(report.reportsOnly, isTrue);

      for (final preset in HissLowpassPreset.catalog) {
        expect(HissLowpassPreset.byId(preset.id), preset);
        expect(HissLowpassPreset.fromId(preset.id.id), preset);
        expect(preset.id.id, isNot('outdoor_wind_rumble'));
        expect(preset.id.id, isNot('rumble_cut_40'));
        expect(preset.id.id, isNot('rumble_cut_80'));
        expect(preset.id.id, isNot('rumble_cut_120'));
        expect(preset.cutoffHz, isNot(500.0));
      }
    });

    test(
      'fromId rejects unknown identifiers including occupied rumble and cleanup ids',
      () {
        expect(
          () => HissLowpassPresetId.fromId('outdoor_wind_rumble'),
          throwsArgumentError,
        );
        expect(
          () => HissLowpassPreset.fromId('outdoor_wind_rumble'),
          throwsArgumentError,
        );
        for (final id in const [
          'rumble_cut_40',
          'rumble_cut_80',
          'rumble_cut_120',
        ]) {
          expect(() => HissLowpassPresetId.fromId(id), throwsArgumentError);
          expect(() => HissLowpassPreset.fromId(id), throwsArgumentError);
        }
        expect(
          () => HissLowpassPreset.fromId('not-a-preset'),
          throwsArgumentError,
        );
        expect(
          () => HissLowpassPreset(
            id: HissLowpassPresetId.hissCut8k,
            cutoffHz: 500,
            poles: 2,
            mix: 1.0,
          ),
          throwsArgumentError,
        );
        expect(
          () => HissLowpassPreset(
            id: HissLowpassPresetId.hissCut8k,
            cutoffHz: 8000,
            poles: 3,
            mix: 1.0,
          ),
          throwsArgumentError,
        );
        expect(
          () => HissLowpassPreset.fromJson({
            'id': 'hiss_cut_8k',
            'nameZh': 'wrong',
            'nameEn': 'Hiss cut 8 kHz',
            'cutoffHz': 8000.0,
            'poles': 2,
            'mix': 1.0,
            'reportsOnly': false,
          }),
          throwsArgumentError,
        );
      },
    );
  });

  group('presets compile locked lowpass graphs', () {
    test('hiss_cut_8k emits the locked 8000 Hz graph with pad hlp_out', () {
      final plan = planner.plan(
        input: bed(),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expect(
        plan.filterGraph,
        '[0:a]lowpass=f=8000.0:poles=2:mix=1.0[hlp_out]',
      );
      expect(plan.outputLabel, 'hlp_out');
      expect(plan.appliesLowpass, isTrue);
      expect(plan.appliedCutoffHz, 8000.0);
      expect(plan.appliedPoles, 2);
      expect(plan.appliedMix, 1.0);
      expect(plan.expectedOutputDurationSec, 3.0);
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expectFilterArgs(
        lowpassStage(plan),
        'lowpass',
        HissLowpassFilterSpec.lowpassKeyOrder,
      );
      expectNoForgedDetection(plan);
    });

    test('hiss_cut_10k and hiss_cut_12k use the locked syntax', () {
      final cut10k = planner.plan(
        input: bed(),
        presetId: HissLowpassPresetId.hissCut10k,
      );
      expect(
        cut10k.filterGraph,
        '[0:a]lowpass=f=10000.0:poles=2:mix=1.0[hlp_out]',
      );
      expect(cut10k.appliedCutoffHz, 10000.0);
      expect(cut10k.expectedOutputDurationSec, cut10k.input.durationSec);

      final cut12k = planner.plan(
        input: bed(),
        presetId: HissLowpassPresetId.hissCut12k,
      );
      expect(
        cut12k.filterGraph,
        '[0:a]lowpass=f=12000.0:poles=2:mix=1.0[hlp_out]',
      );
      expect(cut12k.appliedCutoffHz, 12000.0);
      expect(cut12k.expectedOutputDurationSec, cut12k.input.durationSec);

      for (final plan in [cut10k, cut12k]) {
        expect(plan.outputLabel, 'hlp_out');
        expectFilterArgs(lowpassStage(plan), 'lowpass', const [
          'f',
          'poles',
          'mix',
        ]);
        expectNoForgedDetection(plan);
      }
    });

    test('optional poles=1 compiles a single-pole graph', () {
      final plan = planner.plan(
        input: bed(cutoffHz: 8000, poles: 1),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expect(
        plan.filterGraph,
        '[0:a]lowpass=f=8000.0:poles=1:mix=1.0[hlp_out]',
      );
      expect(plan.appliedPoles, 1);
      expect(plan.requestedPoles, 1);
      expectFilterArgs(lowpassStage(plan), 'lowpass', const [
        'f',
        'poles',
        'mix',
      ]);
      expectNoForgedDetection(plan);
    });
  });

  group('report_only, clamp, Nyquist, invalid input, and JSON', () {
    test('report_only emits an empty graph and report_only_no_filter', () {
      final plan = planner.plan(
        input: bed(),
        presetId: HissLowpassPresetId.reportOnly,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliesLowpass, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.appliedCutoffHz, 0.0);
      expect(plan.requestedCutoffHz, 10000.0);
      expect(plan.preset.cutoffHz, 10000.0);
      expect(plan.preset.poles, 2);
      expect(plan.preset.mix, 1.0);
      expect(
        hasWarning(plan, HissLowpassWarning.reportOnlyNoFilterCode),
        isTrue,
      );
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expect(plan.filterGraph.contains('lowpass'), isFalse);
      expectNoForgedDetection(plan);
    });

    test(
      'finite cutoffs below 6000 (including 500 Hz) or above 20000 clamp',
      () {
        final below = planner.plan(
          input: bed(cutoffHz: 500),
          presetId: HissLowpassPresetId.hissCut8k,
        );
        expect(
          below.filterGraph,
          '[0:a]lowpass=f=6000.0:poles=2:mix=1.0[hlp_out]',
        );
        expect(below.requestedCutoffHz, 500.0);
        expect(below.appliedCutoffHz, 6000.0);
        expect(below.hasError, isFalse);
        expect(
          hasWarning(below, HissLowpassWarning.cutoffClampedCode),
          isTrue,
        );
        expect(emitsFfmpegDefaultCutoff(below.filterGraph), isFalse);
        expect(below.expectedOutputDurationSec, below.input.durationSec);
        expectNoForgedDetection(below);

        final alsoBelow = planner.plan(
          input: bed(cutoffHz: 1000),
          presetId: HissLowpassPresetId.hissCut10k,
        );
        expect(alsoBelow.appliedCutoffHz, 6000.0);
        expect(
          hasWarning(alsoBelow, HissLowpassWarning.cutoffClampedCode),
          isTrue,
        );

        final above = planner.plan(
          input: bed(cutoffHz: 24000),
          presetId: HissLowpassPresetId.hissCut8k,
        );
        expect(
          above.filterGraph,
          '[0:a]lowpass=f=20000.0:poles=2:mix=1.0[hlp_out]',
        );
        expect(above.requestedCutoffHz, 24000.0);
        expect(above.appliedCutoffHz, 20000.0);
        expect(
          hasWarning(above, HissLowpassWarning.cutoffClampedCode),
          isTrue,
        );
        expectNoForgedDetection(above);
      },
    );

    test(
      '44100 Hz session clamps 20000 Hz to the Nyquist-safe cap of 19845',
      () {
        expect(nyquistSafeCapHz(44100), 19845.0);
        expect(appliedCutoffMaxHz(44100), 19845.0);
        expect(appliedCutoffMaxHz(48000), 20000.0);
        expect(appliedCutoffMaxHz(16000), 7200.0);

        final plan = planner.plan(
          input: bed(sampleRateHz: 44100, cutoffHz: 20000),
          presetId: HissLowpassPresetId.hissCut12k,
        );
        expect(
          plan.filterGraph,
          '[0:a]lowpass=f=19845.0:poles=2:mix=1.0[hlp_out]',
        );
        expect(plan.requestedCutoffHz, 20000.0);
        expect(plan.appliedCutoffHz, 19845.0);
        expect(plan.hasError, isFalse);
        expect(hasWarning(plan, HissLowpassWarning.cutoffClampedCode), isTrue);
        expectNoForgedDetection(plan);

        final presetClamp = planner.plan(
          input: bed(sampleRateHz: 16000),
          presetId: HissLowpassPresetId.hissCut12k,
        );
        expect(presetClamp.requestedCutoffHz, 12000.0);
        expect(presetClamp.appliedCutoffHz, 7200.0);
        expect(
          presetClamp.filterGraph,
          '[0:a]lowpass=f=7200.0:poles=2:mix=1.0[hlp_out]',
        );
        expect(
          hasWarning(presetClamp, HissLowpassWarning.cutoffClampedCode),
          isTrue,
        );
      },
    );

    test(
      '8000 Hz session returns empty graph plus nyquist_below_hiss_range',
      () {
        expect(nyquistSafeCapHz(8000), 3600.0);
        expect(nyquistBelowHissRange(8000), isTrue);

        final plan = planner.plan(
          input: bed(sampleRateHz: 8000),
          presetId: HissLowpassPresetId.hissCut8k,
        );
        expect(plan.filterGraph, isEmpty);
        expect(plan.hasError, isTrue);
        expect(plan.errorCode, HissLowpassError.nyquistBelowHissRangeCode);
        expect(plan.appliesLowpass, isFalse);
        expect(plan.appliedCutoffHz, 0.0);
        expect(plan.filterGraph.contains('lowpass'), isFalse);
        expect(emitsFfmpegDefaultCutoff(plan.filterGraph), isFalse);
      },
    );

    test(
      'zero or non-finite cutoff returns empty graph plus invalid_cutoff',
      () {
        for (final cutoff in <double>[0, -5, double.nan, double.infinity]) {
          final plan = planner.plan(
            input: bed(cutoffHz: cutoff),
            presetId: HissLowpassPresetId.hissCut8k,
          );
          expect(plan.filterGraph, isEmpty, reason: 'cutoff=$cutoff');
          expect(plan.hasError, isTrue);
          expect(plan.errorCode, HissLowpassError.invalidCutoffCode);
          expect(plan.appliesLowpass, isFalse);
          expect(plan.appliedCutoffHz, 0.0);
          expect(plan.filterGraph.contains('lowpass'), isFalse);
          expect(plan.filterGraph.contains('f=0'), isFalse);
        }
      },
    );

    test('invalid poles or non-finite mix return an empty graph', () {
      final badPoles = planner.plan(
        input: bed(poles: 3),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expect(badPoles.filterGraph, isEmpty);
      expect(badPoles.errorCode, HissLowpassError.invalidPolesCode);
      expect(badPoles.appliesLowpass, isFalse);

      final zeroPoles = planner.plan(
        input: bed(poles: 0),
        presetId: HissLowpassPresetId.hissCut10k,
      );
      expect(zeroPoles.filterGraph, isEmpty);
      expect(zeroPoles.errorCode, HissLowpassError.invalidPolesCode);

      final badMix = planner.plan(
        input: bed(mix: double.nan),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expect(badMix.filterGraph, isEmpty);
      expect(badMix.errorCode, HissLowpassError.invalidMixCode);
    });

    test('finite out-of-range mix clamps with mix_clamped and still emits', () {
      final plan = planner.plan(
        input: bed(mix: 1.5),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expect(
        plan.filterGraph,
        '[0:a]lowpass=f=8000.0:poles=2:mix=1.0[hlp_out]',
      );
      expect(plan.requestedMix, 1.5);
      expect(plan.appliedMix, 1.0);
      expect(hasWarning(plan, HissLowpassWarning.mixClampedCode), isTrue);
      expect(plan.hasError, isFalse);
      expectNoForgedDetection(plan);
    });

    test('invalid session geometry returns empty graph plus a clear error', () {
      final badRate = planner.plan(
        input: bed(sampleRateHz: 1000),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expect(badRate.filterGraph, isEmpty);
      expect(badRate.errorCode, HissLowpassError.invalidSampleRateCode);

      final badChannels = planner.plan(
        input: bed(channelCount: 0),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expect(badChannels.filterGraph, isEmpty);
      expect(
        badChannels.errorCode,
        HissLowpassError.invalidChannelCountCode,
      );

      final badDuration = planner.plan(
        input: bed(durationSec: 0),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expect(badDuration.filterGraph, isEmpty);
      expect(badDuration.errorCode, HissLowpassError.invalidDurationCode);

      final badIndex = planner.plan(
        input: bed(inputIndex: -1),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expect(badIndex.filterGraph, isEmpty);
      expect(badIndex.errorCode, HissLowpassError.invalidInputIndexCode);
    });

    test('duration is unchanged on apply, report_only, and clamp paths', () {
      for (final id in HissLowpassPresetId.catalog) {
        final plan = planner.plan(input: bed(durationSec: 3.0), presetId: id);
        expect(plan.expectedOutputDurationSec, 3.0, reason: id.id);
        expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      }
      final clamped = planner.plan(input: bed(cutoffHz: 500, durationSec: 2.5));
      expect(clamped.expectedOutputDurationSec, 2.5);
    });

    test(
      'never emits forbidden filters, 500 Hz default, or occupied ids',
      () {
        final plans = <HissLowpassPlan>[
          planner.plan(
            input: bed(),
            presetId: HissLowpassPresetId.hissCut8k,
          ),
          planner.plan(
            input: bed(),
            presetId: HissLowpassPresetId.hissCut10k,
          ),
          planner.plan(
            input: bed(),
            presetId: HissLowpassPresetId.hissCut12k,
          ),
          planner.plan(input: bed(), presetId: HissLowpassPresetId.reportOnly),
          planner.plan(input: bed(cutoffHz: 500)),
          planner.plan(input: bed(cutoffHz: 0)),
          planner.plan(input: bed(poles: 1)),
          planner.plan(input: bed(sampleRateHz: 44100, cutoffHz: 20000)),
          planner.plan(
            input: bed(sampleRateHz: 8000),
            presetId: HissLowpassPresetId.hissCut8k,
          ),
        ];
        for (final plan in plans) {
          expectNoForbidden(plan.filterGraph);
          expect(plan.preset.id.id, isNot('outdoor_wind_rumble'));
          expect(plan.preset.id.id, isNot('rumble_cut_40'));
          expect(plan.preset.id.id, isNot('rumble_cut_80'));
          expect(plan.preset.id.id, isNot('rumble_cut_120'));
          if (plan.appliesLowpass) {
            expect(emitsFfmpegDefaultCutoff(plan.filterGraph), isFalse);
            expect(plan.appliedCutoffHz, isNot(500.0));
            expect(plan.appliedCutoffHz, greaterThanOrEqualTo(6000.0));
            expect(
              plan.appliedCutoffHz,
              lessThanOrEqualTo(
                appliedCutoffMaxHz(plan.input.sampleRateHz),
              ),
            );
          }
        }
      },
    );

    test('plans, presets, inputs, warnings and errors round-trip', () {
      final apply = planner.plan(
        input: bed(durationSec: 3.0, cutoffHz: 500, mix: 1.25),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expectCanonicalRoundTrip(
        apply,
        (value) => value.toCanonicalJson(),
        HissLowpassPlan.fromJson,
        HissLowpassPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.preset,
        (value) => value.toCanonicalJson(),
        HissLowpassPreset.fromJson,
        HissLowpassPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.input,
        (value) => value.toCanonicalJson(),
        HissLowpassInput.fromJson,
        HissLowpassInput.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.warnings.first,
        (value) => value.toCanonicalJson(),
        HissLowpassWarning.fromJson,
        HissLowpassWarning.jsonKeys,
      );

      final report = planner.plan(
        input: bed(),
        presetId: HissLowpassPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        HissLowpassPlan.fromJson,
        HissLowpassPlan.jsonKeys,
      );

      final invalid = planner.plan(
        input: bed(cutoffHz: 0),
        presetId: HissLowpassPresetId.hissCut8k,
      );
      expectCanonicalRoundTrip(
        invalid,
        (value) => value.toCanonicalJson(),
        HissLowpassPlan.fromJson,
        HissLowpassPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        invalid.error!,
        (value) => value.toCanonicalJson(),
        HissLowpassError.fromJson,
        HissLowpassError.jsonKeys,
      );

      final nyquist = planner.plan(
        input: bed(sampleRateHz: 8000),
        presetId: HissLowpassPresetId.hissCut12k,
      );
      expectCanonicalRoundTrip(
        nyquist,
        (value) => value.toCanonicalJson(),
        HissLowpassPlan.fromJson,
        HissLowpassPlan.jsonKeys,
      );
      expect(nyquist.errorCode, HissLowpassError.nyquistBelowHissRangeCode);
    });
  });
}
