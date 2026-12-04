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

bool hasWarning(AvDelayPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

AvDelayInput bed({
  double durationSec = 1.0,
  int sampleRateHz = 48000,
  int channelCount = 2,
  int inputIndex = 0,
  double? delayMs,
  List<double>? channelDelaysMs,
}) {
  return AvDelayInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    delayMs: delayMs,
    channelDelaysMs: channelDelaysMs,
  );
}

String adelayStage(AvDelayPlan plan) {
  final graph = plan.filterGraph;
  final start = graph.indexOf('adelay=');
  expect(start, greaterThan(-1), reason: graph);
  final end = graph.indexOf('[${plan.outputLabel}]', start);
  expect(end, greaterThan(start), reason: graph);
  return graph.substring(start, end);
}

void expectNoForbidden(String graph) {
  expect(graph.contains('acrossfade'), isFalse, reason: graph);
  expect(graph.contains('afade'), isFalse, reason: graph);
  expect(graph.contains('adeclick'), isFalse, reason: graph);
  expect(graph.contains('adeclip'), isFalse, reason: graph);
  expect(graph.contains('loudnorm'), isFalse, reason: graph);
  expect(graph.contains('highpass'), isFalse, reason: graph);
  expect(graph.contains('limiter'), isFalse, reason: graph);
  expect(graph.contains('aloop'), isFalse, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
  expect(graph.contains('atrim'), isFalse, reason: graph);
}

void expectNoForgedDetection(AvDelayPlan plan) {
  expectNoForbidden(plan.filterGraph);
  final encoded = plan.toCanonicalJson();
  expect(encoded.contains('detectedOffset'), isFalse, reason: encoded);
  expect(encoded.contains('detected_offset'), isFalse, reason: encoded);
  expect(encoded.contains('forged'), isFalse, reason: encoded);
  expect(plan.filterGraph.contains('enable='), isFalse);
}

void main() {
  const planner = AvDelayPlanner();

  group('AvDelayPreset catalog', () {
    test('exposes four stable snake_case presets with documented defaults', () {
      expect(AvDelayPresetId.catalog, hasLength(4));
      expect(AvDelayPresetId.catalog.map((id) => id.id).toList(), [
        'audio_lag_40ms',
        'audio_lag_80ms',
        'stereo_uniform_20ms',
        'report_only',
      ]);
      expect(AvDelayPreset.catalog, hasLength(4));

      final lag40 = AvDelayPreset.audioLag40ms;
      expect(lag40.nameZh, '口播延迟 40 毫秒');
      expect(lag40.nameEn, 'Talk-track 40 ms lag');
      expect(lag40.delayMs, 40.0);
      expect(lag40.shiftToleranceSec, 0.001);
      expect(lag40.reportsOnly, isFalse);

      final lag80 = AvDelayPreset.audioLag80ms;
      expect(lag80.nameEn, 'Talk-track 80 ms lag');
      expect(lag80.delayMs, 80.0);
      expect(lag80.shiftToleranceSec, 0.001);
      expect(lag80.reportsOnly, isFalse);

      final stereo20 = AvDelayPreset.stereoUniform20ms;
      expect(stereo20.nameEn, 'Stereo uniform 20 ms');
      expect(stereo20.delayMs, 20.0);
      expect(stereo20.shiftToleranceSec, 0.001);
      expect(stereo20.reportsOnly, isFalse);

      final report = AvDelayPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.delayMs, 0.0);
      expect(report.shiftToleranceSec, 0.001);
      expect(report.reportsOnly, isTrue);

      for (final preset in AvDelayPreset.catalog) {
        expect(AvDelayPreset.byId(preset.id), preset);
        expect(AvDelayPreset.fromId(preset.id.id), preset);
      }
    });

    test('fromId rejects unknown identifiers and out-of-range presets', () {
      expect(
        () => AvDelayPresetId.fromId('audio-lag-40'),
        throwsArgumentError,
      );
      expect(() => AvDelayPreset.fromId('not-a-preset'), throwsArgumentError);
      expect(
        () => AvDelayPreset(
          id: AvDelayPresetId.audioLag40ms,
          delayMs: -1,
          shiftToleranceSec: 0.001,
        ),
        throwsArgumentError,
      );
      expect(
        () => AvDelayPreset.fromJson({
          'id': 'audio_lag_40ms',
          'nameZh': 'wrong',
          'nameEn': 'Talk-track 40 ms lag',
          'delayMs': 40.0,
          'shiftToleranceSec': 0.001,
          'reportsOnly': false,
        }),
        throwsArgumentError,
      );
    });
  });

  group('input guardrails', () {
    test('rejects non-finite duration, bad rates, and overlong lists', () {
      expect(() => AvDelayInput(durationSec: 0), throwsArgumentError);
      expect(() => AvDelayInput(durationSec: -1), throwsArgumentError);
      expect(
        () => AvDelayInput(durationSec: double.nan),
        throwsArgumentError,
      );
      expect(
        () => AvDelayInput(durationSec: 1, sampleRateHz: 1000),
        throwsArgumentError,
      );
      expect(
        () => AvDelayInput(durationSec: 1, channelCount: 0),
        throwsArgumentError,
      );
      expect(
        () => AvDelayInput(durationSec: 1, inputIndex: -1),
        throwsArgumentError,
      );
      expect(
        () => AvDelayInput(durationSec: 1, delayMs: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => AvDelayInput(
          durationSec: 1,
          channelCount: 2,
          channelDelaysMs: const <double>[10, 20, 30],
        ),
        throwsArgumentError,
      );
      expect(
        () => AvDelayInput(
          durationSec: 1,
          channelDelaysMs: const <double>[],
        ),
        throwsArgumentError,
      );
    });
  });

  group('presets compile locked adelay graphs', () {
    test('audio_lag_40ms emits delays=40.0ms:all=1 with pad avd_out', () {
      final plan = planner.plan(
        input: bed(),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expect(plan.appliesDelay, isTrue);
      expect(plan.isReportOnly, isFalse);
      expect(plan.hasError, isFalse);
      expect(plan.errorCode, isNull);
      expect(plan.appliedDelaysMs, [40.0]);
      expect(plan.appliedMaxDelayMs, 40.0);
      expect(plan.usesAll, isTrue);
      expect(plan.expectedOutputDurationSec, 1.04);
      expect(plan.usesFilterComplex, isTrue);
      expect(plan.usesAdelay, isTrue);
      expect(plan.outputLabel, 'avd_out');
      expect(
        plan.filterGraph,
        '[0:a]adelay=delays=40.0ms:all=1[avd_out]',
      );
      expectFilterArgs(
        adelayStage(plan),
        'adelay',
        AvDelayFilterSpec.adelayKeyOrder,
      );
      expectNoForgedDetection(plan);
      expect(plan.warnings, isEmpty);
      expect(plan.filterGraph.contains('adelay=0'), isFalse);
    });

    test('audio_lag_80ms and stereo_uniform_20ms use the locked syntax', () {
      final lag80 = planner.plan(
        input: bed(),
        presetId: AvDelayPresetId.audioLag80ms,
      );
      expect(lag80.appliesDelay, isTrue);
      expect(lag80.appliedDelaysMs, [80.0]);
      expect(lag80.usesAll, isTrue);
      expect(lag80.expectedOutputDurationSec, 1.08);
      expect(
        lag80.filterGraph,
        '[0:a]adelay=delays=80.0ms:all=1[avd_out]',
      );
      expectNoForgedDetection(lag80);

      final stereo20 = planner.plan(
        input: bed(channelCount: 2),
        presetId: AvDelayPresetId.stereoUniform20ms,
      );
      expect(stereo20.appliesDelay, isTrue);
      expect(stereo20.appliedDelaysMs, [20.0]);
      expect(stereo20.usesAll, isTrue);
      expect(stereo20.expectedOutputDurationSec, 1.02);
      expect(
        stereo20.filterGraph,
        '[0:a]adelay=delays=20.0ms:all=1[avd_out]',
      );
      expectFilterArgs(
        adelayStage(stereo20),
        'adelay',
        AvDelayFilterSpec.adelayKeyOrder,
      );
      expectNoForgedDetection(stereo20);
    });

    test('per-channel lists use pipe separators and all=1 when short', () {
      final perChannel = planner.plan(
        input: bed(channelDelaysMs: const <double>[40, 80]),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expect(perChannel.appliesDelay, isTrue);
      expect(perChannel.appliedDelaysMs, [40.0, 80.0]);
      expect(perChannel.appliedMaxDelayMs, 80.0);
      expect(perChannel.usesAll, isFalse);
      expect(perChannel.expectedOutputDurationSec, 1.08);
      expect(
        perChannel.filterGraph,
        '[0:a]adelay=delays=40.0ms|80.0ms[avd_out]',
      );
      expect(perChannel.filterGraph.contains('all='), isFalse);
      expectFilterArgs(adelayStage(perChannel), 'adelay', const <String>[
        'delays',
      ]);
      expectNoForgedDetection(perChannel);

      final shortList = planner.plan(
        input: bed(channelCount: 6, channelDelaysMs: const <double>[40]),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expect(shortList.usesAll, isTrue);
      expect(
        shortList.filterGraph,
        '[0:a]adelay=delays=40.0ms:all=1[avd_out]',
      );
      expectFilterArgs(
        adelayStage(shortList),
        'adelay',
        AvDelayFilterSpec.adelayKeyOrder,
      );

      final override = planner.plan(
        input: bed(inputIndex: 2, delayMs: 25),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expect(
        override.filterGraph,
        '[2:a]adelay=delays=25.0ms:all=1[avd_out]',
      );
      expect(override.appliedDelaysMs, [25.0]);
      expectNoForgedDetection(override);
    });
  });

  group('report_only, all-zero, clamp, negative, and JSON', () {
    test('report_only and all-zero emit an empty graph, never adelay=0', () {
      final report = planner.plan(
        input: bed(),
        presetId: AvDelayPresetId.reportOnly,
      );
      expect(report.appliesDelay, isFalse);
      expect(report.isReportOnly, isTrue);
      expect(report.hasError, isFalse);
      expect(report.filterGraph, isEmpty);
      expect(report.usesFilterComplex, isFalse);
      expect(report.usesAdelay, isFalse);
      expect(report.filterGraph.contains('adelay'), isFalse);
      expect(hasWarning(report, AvDelayWarning.reportOnlyNoDelayCode), isTrue);
      expect(report.expectedOutputDurationSec, 1.0);
      expect(report.appliedDelaysMs, [0.0]);
      expectNoForgedDetection(report);

      final allZero = planner.plan(
        input: bed(delayMs: 0),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expect(allZero.appliesDelay, isFalse);
      expect(allZero.isReportOnly, isFalse);
      expect(allZero.hasError, isFalse);
      expect(allZero.filterGraph, isEmpty);
      expect(allZero.filterGraph.contains('adelay'), isFalse);
      expect(hasWarning(allZero, AvDelayWarning.allZeroNoDelayCode), isTrue);
      expect(allZero.expectedOutputDurationSec, 1.0);
      expectNoForgedDetection(allZero);

      final allZeroList = planner.plan(
        input: bed(channelDelaysMs: const <double>[0, 0]),
        presetId: AvDelayPresetId.audioLag80ms,
      );
      expect(allZeroList.filterGraph, isEmpty);
      expect(allZeroList.filterGraph.contains('adelay=0'), isFalse);
      expect(
        hasWarning(allZeroList, AvDelayWarning.allZeroNoDelayCode),
        isTrue,
      );
    });

    test('out-of-range delays clamp with a warning; graphs stay valid', () {
      final plan = planner.plan(
        input: bed(delayMs: 15000),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expect(plan.hasError, isFalse);
      expect(plan.appliesDelay, isTrue);
      expect(plan.requestedDelaysMs, [15000.0]);
      expect(plan.appliedDelaysMs, [10000.0]);
      expect(hasWarning(plan, AvDelayWarning.delayClampedCode), isTrue);
      expect(
        plan.filterGraph,
        '[0:a]adelay=delays=10000.0ms:all=1[avd_out]',
      );
      expect(plan.expectedOutputDurationSec, 11.0);
      expectNoForgedDetection(plan);

      final mixed = planner.plan(
        input: bed(channelDelaysMs: const <double>[40, 25000]),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expect(mixed.appliedDelaysMs, [40.0, 10000.0]);
      expect(hasWarning(mixed, AvDelayWarning.delayClampedCode), isTrue);
      expect(
        mixed.filterGraph,
        '[0:a]adelay=delays=40.0ms|10000.0ms[avd_out]',
      );
      expectNoForgedDetection(mixed);
    });

    test('negative delays refuse with an empty graph and no substitute', () {
      final plan = planner.plan(
        input: bed(delayMs: -40),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expect(plan.appliesDelay, isFalse);
      expect(plan.hasError, isTrue);
      expect(plan.errorCode, AvDelayError.negativeDelayUnsupportedCode);
      expect(plan.filterGraph, isEmpty);
      expect(plan.usesAdelay, isFalse);
      expect(plan.filterGraph.contains('atrim'), isFalse);
      expect(plan.filterGraph.contains('adelay'), isFalse);
      expect(plan.requestedDelaysMs, [-40.0]);
      expect(plan.appliedDelaysMs, isEmpty);
      expect(plan.isReportOnly, isFalse);
      expectNoForgedDetection(plan);

      final mixed = planner.plan(
        input: bed(channelDelaysMs: const <double>[40, -10]),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expect(mixed.hasError, isTrue);
      expect(mixed.errorCode, AvDelayError.negativeDelayUnsupportedCode);
      expect(mixed.filterGraph, isEmpty);
      expect(mixed.filterGraph.contains('atrim'), isFalse);
      expectNoForgedDetection(mixed);
    });

    test('plans, presets, inputs, warnings and errors round-trip', () {
      expectCanonicalRoundTrip(
        AvDelayPreset.audioLag40ms,
        (value) => value.toCanonicalJson(),
        AvDelayPreset.fromJson,
        AvDelayPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        AvDelayPreset.stereoUniform20ms,
        (value) => value.toCanonicalJson(),
        AvDelayPreset.fromJson,
        AvDelayPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        AvDelayPreset.reportOnly,
        (value) => value.toCanonicalJson(),
        AvDelayPreset.fromJson,
        AvDelayPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        AvDelayWarning.reportOnlyNoDelay(),
        (value) => value.toCanonicalJson(),
        AvDelayWarning.fromJson,
        AvDelayWarning.jsonKeys,
      );
      expectCanonicalRoundTrip(
        AvDelayWarning.allZeroNoDelay(),
        (value) => value.toCanonicalJson(),
        AvDelayWarning.fromJson,
        AvDelayWarning.jsonKeys,
      );
      final input = bed(delayMs: 40, channelCount: 2);
      expectCanonicalRoundTrip(
        input,
        (value) => value.toCanonicalJson(),
        AvDelayInput.fromJson,
        AvDelayInput.jsonKeys,
      );
      final perChannelInput = bed(channelDelaysMs: const <double>[40, 80]);
      expectCanonicalRoundTrip(
        perChannelInput,
        (value) => value.toCanonicalJson(),
        AvDelayInput.fromJson,
        AvDelayInput.jsonKeys,
      );
      final plan = planner.plan(
        input: bed(),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expectCanonicalRoundTrip(
        plan,
        (value) => value.toCanonicalJson(),
        AvDelayPlan.fromJson,
        AvDelayPlan.jsonKeys,
      );
      final report = planner.plan(
        input: bed(),
        presetId: AvDelayPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        AvDelayPlan.fromJson,
        AvDelayPlan.jsonKeys,
      );
      final clamped = planner.plan(
        input: bed(delayMs: 15000),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expectCanonicalRoundTrip(
        clamped,
        (value) => value.toCanonicalJson(),
        AvDelayPlan.fromJson,
        AvDelayPlan.jsonKeys,
      );
      final negative = planner.plan(
        input: bed(delayMs: -40),
        presetId: AvDelayPresetId.audioLag40ms,
      );
      expectCanonicalRoundTrip(
        negative,
        (value) => value.toCanonicalJson(),
        AvDelayPlan.fromJson,
        AvDelayPlan.jsonKeys,
      );
    });
  });
}
