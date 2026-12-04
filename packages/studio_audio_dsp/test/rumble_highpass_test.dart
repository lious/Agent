/// Phase 29.04 standalone rumble highpass planner tests.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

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

bool hasWarning(RumbleHighpassPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

RumbleHighpassInput bed({
  double durationSec = 3.0,
  int sampleRateHz = 48000,
  int channelCount = 2,
  int inputIndex = 0,
  double? cutoffHz,
  int? poles,
  double? mix,
}) {
  return RumbleHighpassInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    cutoffHz: cutoffHz,
    poles: poles,
    mix: mix,
  );
}

String highpassStage(RumbleHighpassPlan plan) {
  final graph = plan.filterGraph;
  final start = graph.indexOf('highpass=');
  expect(start, greaterThan(-1), reason: graph);
  final end = graph.indexOf('[${plan.outputLabel}]', start);
  expect(end, greaterThan(start), reason: graph);
  return graph.substring(start, end);
}

void expectNoForbidden(String graph) {
  expect(graph.contains('afftdn'), isFalse, reason: graph);
  expect(graph.contains('adeclick'), isFalse, reason: graph);
  expect(graph.contains('adeclip'), isFalse, reason: graph);
  expect(graph.contains('acrossfade'), isFalse, reason: graph);
  expect(graph.contains('afade'), isFalse, reason: graph);
  expect(graph.contains('loudnorm'), isFalse, reason: graph);
  expect(graph.contains('adelay'), isFalse, reason: graph);
  expect(graph.contains('lowpass'), isFalse, reason: graph);
  expect(graph.contains('aloop'), isFalse, reason: graph);
  expect(graph.contains('anoisesrc'), isFalse, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
  expect(graph.contains('width_type'), isFalse, reason: graph);
  expect(graph.contains('outdoor_wind_rumble'), isFalse, reason: graph);
  expect(graph.contains('f=3000'), isFalse, reason: graph);
  expect(graph.contains('frequency=3000'), isFalse, reason: graph);
  expect(graph.contains('DialogueCleanup'), isFalse, reason: graph);
}

void expectNoForgedDetection(RumbleHighpassPlan plan) {
  expectNoForbidden(plan.filterGraph);
  final encoded = plan.toCanonicalJson();
  expect(encoded.contains('detectedRumble'), isFalse, reason: encoded);
  expect(encoded.contains('detected_rumble'), isFalse, reason: encoded);
  expect(encoded.contains('forged'), isFalse, reason: encoded);
  expect(encoded.contains('outdoor_wind_rumble'), isFalse, reason: encoded);
  expect(plan.filterGraph.contains('enable='), isFalse);
  expect(plan.filterGraph.contains('highpass='), plan.appliesHighpass);
}

void main() {
  const planner = RumbleHighpassPlanner();

  group('RumbleHighpassPreset catalog', () {
    test('exposes four stable snake_case presets with documented defaults', () {
      expect(RumbleHighpassPresetId.catalog, hasLength(4));
      expect(RumbleHighpassPresetId.catalog.map((id) => id.id).toList(), [
        'rumble_cut_40',
        'rumble_cut_80',
        'rumble_cut_120',
        'report_only',
      ]);
      expect(RumbleHighpassPreset.catalog, hasLength(4));

      final cut40 = RumbleHighpassPreset.rumbleCut40;
      expect(cut40.nameZh, '隆隆切除 40 赫兹');
      expect(cut40.nameEn, 'Rumble cut 40 Hz');
      expect(cut40.cutoffHz, 40.0);
      expect(cut40.poles, 2);
      expect(cut40.mix, 1.0);
      expect(cut40.reportsOnly, isFalse);

      final cut80 = RumbleHighpassPreset.rumbleCut80;
      expect(cut80.nameEn, 'Rumble cut 80 Hz');
      expect(cut80.cutoffHz, 80.0);
      expect(cut80.poles, 2);
      expect(cut80.mix, 1.0);
      expect(cut80.reportsOnly, isFalse);

      final cut120 = RumbleHighpassPreset.rumbleCut120;
      expect(cut120.nameEn, 'Rumble cut 120 Hz');
      expect(cut120.cutoffHz, 120.0);
      expect(cut120.poles, 2);
      expect(cut120.mix, 1.0);
      expect(cut120.reportsOnly, isFalse);

      final report = RumbleHighpassPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.cutoffHz, 80.0);
      expect(report.poles, 2);
      expect(report.mix, 1.0);
      expect(report.reportsOnly, isTrue);

      for (final preset in RumbleHighpassPreset.catalog) {
        expect(RumbleHighpassPreset.byId(preset.id), preset);
        expect(RumbleHighpassPreset.fromId(preset.id.id), preset);
        expect(preset.id.id, isNot('outdoor_wind_rumble'));
        expect(preset.cutoffHz, isNot(3000.0));
      }
    });

    test(
      'fromId rejects unknown identifiers including outdoor_wind_rumble',
      () {
        expect(
          () => RumbleHighpassPresetId.fromId('outdoor_wind_rumble'),
          throwsArgumentError,
        );
        expect(
          () => RumbleHighpassPreset.fromId('outdoor_wind_rumble'),
          throwsArgumentError,
        );
        expect(
          () => RumbleHighpassPreset.fromId('not-a-preset'),
          throwsArgumentError,
        );
        expect(
          () => RumbleHighpassPreset(
            id: RumbleHighpassPresetId.rumbleCut40,
            cutoffHz: 3000,
            poles: 2,
            mix: 1.0,
          ),
          throwsArgumentError,
        );
        expect(
          () => RumbleHighpassPreset(
            id: RumbleHighpassPresetId.rumbleCut40,
            cutoffHz: 40,
            poles: 3,
            mix: 1.0,
          ),
          throwsArgumentError,
        );
        expect(
          () => RumbleHighpassPreset.fromJson({
            'id': 'rumble_cut_40',
            'nameZh': 'wrong',
            'nameEn': 'Rumble cut 40 Hz',
            'cutoffHz': 40.0,
            'poles': 2,
            'mix': 1.0,
            'reportsOnly': false,
          }),
          throwsArgumentError,
        );
      },
    );
  });

  group('presets compile locked highpass graphs', () {
    test('rumble_cut_40 emits the locked 40 Hz graph with pad rhp_out', () {
      final plan = planner.plan(
        input: bed(),
        presetId: RumbleHighpassPresetId.rumbleCut40,
      );
      expect(plan.filterGraph, '[0:a]highpass=f=40.0:poles=2:mix=1.0[rhp_out]');
      expect(plan.outputLabel, 'rhp_out');
      expect(plan.appliesHighpass, isTrue);
      expect(plan.appliedCutoffHz, 40.0);
      expect(plan.appliedPoles, 2);
      expect(plan.appliedMix, 1.0);
      expect(plan.expectedOutputDurationSec, 3.0);
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expectFilterArgs(
        highpassStage(plan),
        'highpass',
        RumbleHighpassFilterSpec.highpassKeyOrder,
      );
      expectNoForgedDetection(plan);
    });

    test('rumble_cut_80 and rumble_cut_120 use the locked syntax', () {
      final cut80 = planner.plan(
        input: bed(),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(
        cut80.filterGraph,
        '[0:a]highpass=f=80.0:poles=2:mix=1.0[rhp_out]',
      );
      expect(cut80.appliedCutoffHz, 80.0);
      expect(cut80.expectedOutputDurationSec, cut80.input.durationSec);

      final cut120 = planner.plan(
        input: bed(),
        presetId: RumbleHighpassPresetId.rumbleCut120,
      );
      expect(
        cut120.filterGraph,
        '[0:a]highpass=f=120.0:poles=2:mix=1.0[rhp_out]',
      );
      expect(cut120.appliedCutoffHz, 120.0);
      expect(cut120.expectedOutputDurationSec, cut120.input.durationSec);

      for (final plan in [cut80, cut120]) {
        expect(plan.outputLabel, 'rhp_out');
        expectFilterArgs(highpassStage(plan), 'highpass', const [
          'f',
          'poles',
          'mix',
        ]);
        expectNoForgedDetection(plan);
      }
    });

    test('optional poles=1 compiles a single-pole graph', () {
      final plan = planner.plan(
        input: bed(cutoffHz: 80, poles: 1),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(plan.filterGraph, '[0:a]highpass=f=80.0:poles=1:mix=1.0[rhp_out]');
      expect(plan.appliedPoles, 1);
      expect(plan.requestedPoles, 1);
      expectFilterArgs(highpassStage(plan), 'highpass', const [
        'f',
        'poles',
        'mix',
      ]);
      expectNoForgedDetection(plan);
    });
  });

  group('report_only, clamp, invalid input, and JSON', () {
    test('report_only emits an empty graph and report_only_no_filter', () {
      final plan = planner.plan(
        input: bed(),
        presetId: RumbleHighpassPresetId.reportOnly,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliesHighpass, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.appliedCutoffHz, 0.0);
      expect(plan.requestedCutoffHz, 80.0);
      expect(plan.preset.cutoffHz, 80.0);
      expect(plan.preset.poles, 2);
      expect(plan.preset.mix, 1.0);
      expect(
        hasWarning(plan, RumbleHighpassWarning.reportOnlyNoFilterCode),
        isTrue,
      );
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expect(plan.filterGraph.contains('highpass'), isFalse);
      expectNoForgedDetection(plan);
    });

    test('finite cutoffs below 20 or above 200 clamp with cutoff_clamped', () {
      final below = planner.plan(
        input: bed(cutoffHz: 8),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(
        below.filterGraph,
        '[0:a]highpass=f=20.0:poles=2:mix=1.0[rhp_out]',
      );
      expect(below.requestedCutoffHz, 8.0);
      expect(below.appliedCutoffHz, 20.0);
      expect(below.hasError, isFalse);
      expect(
        hasWarning(below, RumbleHighpassWarning.cutoffClampedCode),
        isTrue,
      );
      expect(below.expectedOutputDurationSec, below.input.durationSec);
      expectNoForgedDetection(below);

      final above = planner.plan(
        input: bed(cutoffHz: 3000),
        presetId: RumbleHighpassPresetId.rumbleCut40,
      );
      expect(
        above.filterGraph,
        '[0:a]highpass=f=200.0:poles=2:mix=1.0[rhp_out]',
      );
      expect(above.requestedCutoffHz, 3000.0);
      expect(above.appliedCutoffHz, 200.0);
      expect(
        hasWarning(above, RumbleHighpassWarning.cutoffClampedCode),
        isTrue,
      );
      expect(above.filterGraph.contains('f=3000'), isFalse);
      expectNoForgedDetection(above);
    });

    test(
      'zero or non-finite cutoff returns empty graph plus invalid_cutoff',
      () {
        for (final cutoff in <double>[0, -5, double.nan, double.infinity]) {
          final plan = planner.plan(
            input: bed(cutoffHz: cutoff),
            presetId: RumbleHighpassPresetId.rumbleCut80,
          );
          expect(plan.filterGraph, isEmpty, reason: 'cutoff=$cutoff');
          expect(plan.hasError, isTrue);
          expect(plan.errorCode, RumbleHighpassError.invalidCutoffCode);
          expect(plan.appliesHighpass, isFalse);
          expect(plan.appliedCutoffHz, 0.0);
          expect(plan.filterGraph.contains('highpass'), isFalse);
          expect(plan.filterGraph.contains('f=0'), isFalse);
        }
      },
    );

    test('invalid poles or non-finite mix return an empty graph', () {
      final badPoles = planner.plan(
        input: bed(poles: 3),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(badPoles.filterGraph, isEmpty);
      expect(badPoles.errorCode, RumbleHighpassError.invalidPolesCode);
      expect(badPoles.appliesHighpass, isFalse);

      final zeroPoles = planner.plan(
        input: bed(poles: 0),
        presetId: RumbleHighpassPresetId.rumbleCut40,
      );
      expect(zeroPoles.filterGraph, isEmpty);
      expect(zeroPoles.errorCode, RumbleHighpassError.invalidPolesCode);

      final badMix = planner.plan(
        input: bed(mix: double.nan),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(badMix.filterGraph, isEmpty);
      expect(badMix.errorCode, RumbleHighpassError.invalidMixCode);
    });

    test('finite out-of-range mix clamps with mix_clamped and still emits', () {
      final plan = planner.plan(
        input: bed(mix: 1.5),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(plan.filterGraph, '[0:a]highpass=f=80.0:poles=2:mix=1.0[rhp_out]');
      expect(plan.requestedMix, 1.5);
      expect(plan.appliedMix, 1.0);
      expect(hasWarning(plan, RumbleHighpassWarning.mixClampedCode), isTrue);
      expect(plan.hasError, isFalse);
      expectNoForgedDetection(plan);
    });

    test('invalid session geometry returns empty graph plus a clear error', () {
      final badRate = planner.plan(
        input: bed(sampleRateHz: 1000),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(badRate.filterGraph, isEmpty);
      expect(badRate.errorCode, RumbleHighpassError.invalidSampleRateCode);

      final badChannels = planner.plan(
        input: bed(channelCount: 0),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(badChannels.filterGraph, isEmpty);
      expect(
        badChannels.errorCode,
        RumbleHighpassError.invalidChannelCountCode,
      );

      final badDuration = planner.plan(
        input: bed(durationSec: 0),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(badDuration.filterGraph, isEmpty);
      expect(badDuration.errorCode, RumbleHighpassError.invalidDurationCode);

      final badIndex = planner.plan(
        input: bed(inputIndex: -1),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expect(badIndex.filterGraph, isEmpty);
      expect(badIndex.errorCode, RumbleHighpassError.invalidInputIndexCode);
    });

    test('duration is unchanged on apply, report_only, and clamp paths', () {
      for (final id in RumbleHighpassPresetId.catalog) {
        final plan = planner.plan(input: bed(durationSec: 3.0), presetId: id);
        expect(plan.expectedOutputDurationSec, 3.0, reason: id.id);
        expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      }
      final clamped = planner.plan(input: bed(cutoffHz: 12, durationSec: 2.5));
      expect(clamped.expectedOutputDurationSec, 2.5);
    });

    test('never emits forbidden filters, 3000 Hz default, or occupied id', () {
      final plans = <RumbleHighpassPlan>[
        planner.plan(
          input: bed(),
          presetId: RumbleHighpassPresetId.rumbleCut40,
        ),
        planner.plan(
          input: bed(),
          presetId: RumbleHighpassPresetId.rumbleCut80,
        ),
        planner.plan(
          input: bed(),
          presetId: RumbleHighpassPresetId.rumbleCut120,
        ),
        planner.plan(input: bed(), presetId: RumbleHighpassPresetId.reportOnly),
        planner.plan(input: bed(cutoffHz: 3000)),
        planner.plan(input: bed(cutoffHz: 0)),
        planner.plan(input: bed(poles: 1)),
      ];
      for (final plan in plans) {
        expectNoForbidden(plan.filterGraph);
        expect(plan.preset.id.id, isNot('outdoor_wind_rumble'));
        if (plan.appliesHighpass) {
          expect(plan.filterGraph.contains('f=3000'), isFalse);
          expect(plan.appliedCutoffHz, isNot(3000.0));
          expect(plan.appliedCutoffHz, inInclusiveRange(20.0, 200.0));
        }
      }
    });

    test('plans, presets, inputs, warnings and errors round-trip', () {
      final apply = planner.plan(
        input: bed(durationSec: 3.0, cutoffHz: 12, mix: 1.25),
        presetId: RumbleHighpassPresetId.rumbleCut80,
      );
      expectCanonicalRoundTrip(
        apply,
        (value) => value.toCanonicalJson(),
        RumbleHighpassPlan.fromJson,
        RumbleHighpassPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.preset,
        (value) => value.toCanonicalJson(),
        RumbleHighpassPreset.fromJson,
        RumbleHighpassPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.input,
        (value) => value.toCanonicalJson(),
        RumbleHighpassInput.fromJson,
        RumbleHighpassInput.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.warnings.first,
        (value) => value.toCanonicalJson(),
        RumbleHighpassWarning.fromJson,
        RumbleHighpassWarning.jsonKeys,
      );

      final report = planner.plan(
        input: bed(),
        presetId: RumbleHighpassPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        RumbleHighpassPlan.fromJson,
        RumbleHighpassPlan.jsonKeys,
      );

      final invalid = planner.plan(
        input: bed(cutoffHz: 0),
        presetId: RumbleHighpassPresetId.rumbleCut40,
      );
      expectCanonicalRoundTrip(
        invalid,
        (value) => value.toCanonicalJson(),
        RumbleHighpassPlan.fromJson,
        RumbleHighpassPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        invalid.error!,
        (value) => value.toCanonicalJson(),
        RumbleHighpassError.fromJson,
        RumbleHighpassError.jsonKeys,
      );
    });
  });
}
