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

bool hasWarning(BookendAfadePlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

BookendAfadeInput bed({
  double durationSec = 3.0,
  int sampleRateHz = 48000,
  int channelCount = 1,
  int inputIndex = 0,
  double? fadeInSec,
  double? fadeOutSec,
  BookendAfadeCurve? curve,
}) {
  return BookendAfadeInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    fadeInSec: fadeInSec,
    fadeOutSec: fadeOutSec,
    curve: curve,
  );
}

List<String> afadeStages(BookendAfadePlan plan) {
  final graph = plan.filterGraph;
  final stages = <String>[];
  var searchFrom = 0;
  while (true) {
    final start = graph.indexOf('afade=', searchFrom);
    if (start < 0) break;
    var end = graph.indexOf(',afade=', start + 1);
    if (end < 0) {
      end = graph.indexOf('[${plan.outputLabel}]', start);
    }
    expect(end, greaterThan(start), reason: graph);
    stages.add(graph.substring(start, end));
    searchFrom = end;
  }
  return stages;
}

void expectNoForbidden(String graph) {
  expect(graph.contains('acrossfade'), isFalse, reason: graph);
  expect(graph.contains('adeclick'), isFalse, reason: graph);
  expect(graph.contains('adeclip'), isFalse, reason: graph);
  expect(graph.contains('loudnorm'), isFalse, reason: graph);
  expect(graph.contains('limiter'), isFalse, reason: graph);
  expect(graph.contains('adelay'), isFalse, reason: graph);
  expect(graph.contains('aloop'), isFalse, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
}

void main() {
  const planner = BookendAfadePlanner();

  group('BookendAfadePreset catalog', () {
    test('exposes four stable snake_case presets with documented defaults', () {
      expect(BookendAfadePresetId.catalog, hasLength(4));
      expect(BookendAfadePresetId.catalog.map((id) => id.id).toList(), [
        'soft_hsin_inout',
        'linear_tri_inout',
        'music_exp_out',
        'report_only',
      ]);
      expect(BookendAfadePreset.catalog, hasLength(4));

      final soft = BookendAfadePreset.softHsinInout;
      expect(soft.nameZh, '柔和半正弦书签');
      expect(soft.nameEn, 'Soft Hsin In/Out');
      expect(soft.fadeInSec, 0.5);
      expect(soft.fadeOutSec, 0.5);
      expect(soft.curve, BookendAfadeCurve.hsin);
      expect(soft.curve.ffmpegName, 'hsin');
      expect(soft.durationToleranceSec, 0.005);
      expect(soft.reportsOnly, isFalse);

      final linear = BookendAfadePreset.linearTriInout;
      expect(linear.nameEn, 'Linear Tri In/Out');
      expect(linear.fadeInSec, soft.fadeInSec);
      expect(linear.fadeOutSec, soft.fadeOutSec);
      expect(linear.curve, BookendAfadeCurve.tri);
      expect(linear.curve.ffmpegName, 'tri');
      expect(linear.reportsOnly, isFalse);

      final music = BookendAfadePreset.musicExpOut;
      expect(music.nameEn, 'Music Exp Out');
      expect(music.fadeInSec, 0.0);
      expect(music.fadeOutSec, 1.5);
      expect(music.curve, BookendAfadeCurve.exp);
      expect(music.curve.ffmpegName, 'exp');
      expect(music.reportsOnly, isFalse);

      final report = BookendAfadePreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.fadeInSec, 0.5);
      expect(report.fadeOutSec, 0.5);
      expect(report.curve, BookendAfadeCurve.hsin);
      expect(report.durationToleranceSec, 0.005);
      expect(report.reportsOnly, isTrue);

      for (final preset in BookendAfadePreset.catalog) {
        expect(BookendAfadePreset.byId(preset.id), preset);
        expect(BookendAfadePreset.fromId(preset.id.id), preset);
      }

      expect(BookendAfadeCurve.catalog.map((c) => c.id).toList(), [
        'tri',
        'hsin',
        'exp',
        'qsin',
        'log',
      ]);
    });

    test('fromId rejects unknown identifiers', () {
      expect(
        () => BookendAfadePresetId.fromId('soft-hsin'),
        throwsArgumentError,
      );
      expect(() => BookendAfadePreset.fromId('not-a-preset'), throwsArgumentError);
      expect(() => BookendAfadeCurve.fromId('sine'), throwsArgumentError);
    });

    test('rejects out-of-range and mismatched preset fields', () {
      expect(
        () => BookendAfadePreset(
          id: BookendAfadePresetId.softHsinInout,
          fadeInSec: -0.1,
          fadeOutSec: 0.5,
          curve: BookendAfadeCurve.hsin,
          durationToleranceSec: 0.005,
        ),
        throwsArgumentError,
      );
      expect(
        () => BookendAfadePreset.fromJson({
          'id': 'soft_hsin_inout',
          'nameZh': 'wrong',
          'nameEn': 'Soft Hsin In/Out',
          'fadeInSec': 0.5,
          'fadeOutSec': 0.5,
          'curve': 'hsin',
          'durationToleranceSec': 0.005,
          'reportsOnly': false,
        }),
        throwsArgumentError,
      );
    });
  });

  group('input guardrails', () {
    test('rejects non-finite duration, bad rates, and invalid fades', () {
      expect(() => BookendAfadeInput(durationSec: 0), throwsArgumentError);
      expect(() => BookendAfadeInput(durationSec: -1), throwsArgumentError);
      expect(
        () => BookendAfadeInput(durationSec: double.nan),
        throwsArgumentError,
      );
      expect(
        () => BookendAfadeInput(durationSec: 1, sampleRateHz: 1000),
        throwsArgumentError,
      );
      expect(
        () => BookendAfadeInput(durationSec: 1, channelCount: 0),
        throwsArgumentError,
      );
      expect(
        () => BookendAfadeInput(durationSec: 1, inputIndex: -1),
        throwsArgumentError,
      );
      expect(
        () => BookendAfadeInput(durationSec: 1, fadeInSec: -0.1),
        throwsArgumentError,
      );
    });
  });

  group('bookend presets compile afade plans', () {
    test('soft_hsin_inout chains in+out with fixed key order', () {
      final plan = planner.plan(
        input: bed(),
        presetId: BookendAfadePresetId.softHsinInout,
      );
      expect(plan.appliesFade, isTrue);
      expect(plan.isReportOnly, isFalse);
      expect(plan.hasError, isFalse);
      expect(plan.errorCode, isNull);
      expect(plan.expectedOutputDurationSec, 3.0);
      expect(plan.appliedFadeInSec, 0.5);
      expect(plan.appliedFadeOutSec, 0.5);
      expect(plan.fadeOutStartSec, 2.5);
      expect(plan.curve, BookendAfadeCurve.hsin);
      expect(plan.usesFilterComplex, isTrue);
      expect(plan.usesAfade, isTrue);
      expect(plan.outputLabel, 'ba_out');
      expect(
        plan.filterGraph,
        '[0:a]afade=type=in:start_time=0.0:duration=0.5:curve=hsin,'
        'afade=type=out:start_time=2.5:duration=0.5:curve=hsin[ba_out]',
      );
      final stages = afadeStages(plan);
      expect(stages, hasLength(2));
      for (final stage in stages) {
        expectFilterArgs(stage, 'afade', BookendAfadeFilterSpec.afadeKeyOrder);
      }
      expectNoForbidden(plan.filterGraph);
      expect(plan.warnings, isEmpty);
    });

    test('linear_tri_inout matches soft durations and uses curve=tri', () {
      final plan = planner.plan(
        input: bed(),
        presetId: BookendAfadePresetId.linearTriInout,
      );
      expect(plan.appliesFade, isTrue);
      expect(plan.curve, BookendAfadeCurve.tri);
      expect(plan.appliedFadeInSec, 0.5);
      expect(plan.appliedFadeOutSec, 0.5);
      expect(
        plan.filterGraph,
        '[0:a]afade=type=in:start_time=0.0:duration=0.5:curve=tri,'
        'afade=type=out:start_time=2.5:duration=0.5:curve=tri[ba_out]',
      );
      expectNoForbidden(plan.filterGraph);
    });

    test('music_exp_out emits out-only with curve=exp', () {
      final plan = planner.plan(
        input: bed(),
        presetId: BookendAfadePresetId.musicExpOut,
      );
      expect(plan.appliesFade, isTrue);
      expect(plan.appliedFadeInSec, 0.0);
      expect(plan.appliedFadeOutSec, 1.5);
      expect(plan.fadeOutStartSec, 1.5);
      expect(plan.curve, BookendAfadeCurve.exp);
      expect(
        plan.filterGraph,
        '[0:a]afade=type=out:start_time=1.5:duration=1.5:curve=exp[ba_out]',
      );
      final stages = afadeStages(plan);
      expect(stages, hasLength(1));
      expectFilterArgs(
        stages.single,
        'afade',
        BookendAfadeFilterSpec.afadeKeyOrder,
      );
      expect(plan.filterGraph.contains('type=in'), isFalse);
      expectNoForbidden(plan.filterGraph);
    });

    test('input overrides and alternate input index are honored', () {
      final plan = planner.plan(
        input: bed(
          durationSec: 4.0,
          inputIndex: 2,
          fadeInSec: 0.25,
          fadeOutSec: 0.75,
          curve: BookendAfadeCurve.qsin,
        ),
        presetId: BookendAfadePresetId.softHsinInout,
      );
      expect(plan.appliedFadeInSec, 0.25);
      expect(plan.appliedFadeOutSec, 0.75);
      expect(plan.fadeOutStartSec, 3.25);
      expect(plan.curve, BookendAfadeCurve.qsin);
      expect(
        plan.filterGraph,
        '[2:a]afade=type=in:start_time=0.0:duration=0.25:curve=qsin,'
        'afade=type=out:start_time=3.25:duration=0.75:curve=qsin[ba_out]',
      );
      expectNoForbidden(plan.filterGraph);
    });
  });

  group('report_only, exceeds-duration, and JSON round-trips', () {
    test('report_only emits empty graph and does not change PCM intent', () {
      final plan = planner.plan(
        input: bed(),
        presetId: BookendAfadePresetId.reportOnly,
      );
      expect(plan.appliesFade, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.usesFilterComplex, isFalse);
      expect(plan.usesAfade, isFalse);
      expect(plan.filterGraph.contains('afade'), isFalse);
      expect(hasWarning(plan, BookendAfadeWarning.reportOnlyNoFadeCode), isTrue);
      expect(plan.expectedOutputDurationSec, 3.0);
      expectNoForbidden(plan.filterGraph);
    });

    test('fade exceeding program duration yields empty graph + error code', () {
      final plan = planner.plan(
        input: bed(durationSec: 0.8),
        presetId: BookendAfadePresetId.softHsinInout,
      );
      expect(plan.appliesFade, isFalse);
      expect(plan.hasError, isTrue);
      expect(
        plan.errorCode,
        BookendAfadeError.fadeExceedsProgramDurationCode,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.usesAfade, isFalse);
      expect(plan.appliedFadeInSec, 0.5);
      expect(plan.appliedFadeOutSec, 0.5);
      expect(plan.isReportOnly, isFalse);
      expectNoForbidden(plan.filterGraph);

      final musicTooShort = planner.plan(
        input: bed(durationSec: 1.0),
        presetId: BookendAfadePresetId.musicExpOut,
      );
      expect(musicTooShort.hasError, isTrue);
      expect(
        musicTooShort.errorCode,
        BookendAfadeError.fadeExceedsProgramDurationCode,
      );
      expect(musicTooShort.filterGraph, isEmpty);
    });

    test('exact edge sum equal to program duration still compiles', () {
      final plan = planner.plan(
        input: bed(durationSec: 1.0),
        presetId: BookendAfadePresetId.softHsinInout,
      );
      expect(plan.hasError, isFalse);
      expect(plan.appliesFade, isTrue);
      expect(
        plan.filterGraph,
        '[0:a]afade=type=in:start_time=0.0:duration=0.5:curve=hsin,'
        'afade=type=out:start_time=0.5:duration=0.5:curve=hsin[ba_out]',
      );
    });

    test('plans, presets, inputs, warnings and errors round-trip', () {
      expectCanonicalRoundTrip(
        BookendAfadePreset.softHsinInout,
        (value) => value.toCanonicalJson(),
        BookendAfadePreset.fromJson,
        BookendAfadePreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        BookendAfadePreset.musicExpOut,
        (value) => value.toCanonicalJson(),
        BookendAfadePreset.fromJson,
        BookendAfadePreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        BookendAfadePreset.reportOnly,
        (value) => value.toCanonicalJson(),
        BookendAfadePreset.fromJson,
        BookendAfadePreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        BookendAfadeWarning.reportOnlyNoFade(),
        (value) => value.toCanonicalJson(),
        BookendAfadeWarning.fromJson,
        BookendAfadeWarning.jsonKeys,
      );
      final input = bed(fadeInSec: 0.25, fadeOutSec: 0.75);
      expectCanonicalRoundTrip(
        input,
        (value) => value.toCanonicalJson(),
        BookendAfadeInput.fromJson,
        BookendAfadeInput.jsonKeys,
      );
      final plan = planner.plan(
        input: bed(),
        presetId: BookendAfadePresetId.softHsinInout,
      );
      expectCanonicalRoundTrip(
        plan,
        (value) => value.toCanonicalJson(),
        BookendAfadePlan.fromJson,
        BookendAfadePlan.jsonKeys,
      );
      final report = planner.plan(
        input: bed(),
        presetId: BookendAfadePresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        BookendAfadePlan.fromJson,
        BookendAfadePlan.jsonKeys,
      );
      final exceeds = planner.plan(
        input: bed(durationSec: 0.5),
        presetId: BookendAfadePresetId.softHsinInout,
      );
      expectCanonicalRoundTrip(
        exceeds,
        (value) => value.toCanonicalJson(),
        BookendAfadePlan.fromJson,
        BookendAfadePlan.jsonKeys,
      );
    });
  });
}
