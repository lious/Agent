import 'dart:convert';

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

String rewindCanonical<T>(
  String encoded,
  T Function(Map<String, dynamic>) parse,
  String Function(T) dump,
) {
  final decoded = jsonDecode(encoded);
  expect(decoded, isA<Map>());
  final restored = parse(Map<String, dynamic>.from(decoded as Map));
  return dump(restored);
}

void expectJsonKeyOrder(String encoded, List<String> expected) {
  final keys = (jsonDecode(encoded) as Map).keys.toList();
  expect(keys, expected);
  final sorted = [...expected]..sort();
  expect(keys, sorted);
}

DeflickerRequest request({
  int width = 160,
  int height = 90,
  double frameRate = 24,
  double durationSeconds = 2,
  String presetId = 'interview_lights',
  List<double>? frameLuma,
}) {
  return DeflickerRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    frameLuma: frameLuma,
  );
}

/// 48-frame alternating 0.25 / 0.75 luma series (strong flicker).
List<double> alternatingLuma({
  int frames = 48,
  double lo = 0.25,
  double hi = 0.75,
}) {
  return [for (var i = 0; i < frames; i++) i.isEven ? lo : hi];
}

/// Near-constant luma with sub-threshold jitter (weak flicker).
List<double> weakLuma({int frames = 48, double center = 0.5}) {
  return [
    for (var i = 0; i < frames; i++) center + (i.isEven ? 0.0005 : -0.0005),
  ];
}

void main() {
  const planner = DeflickerPlanner();

  group('DeflickerPreset catalog', () {
    test('exposes the four Increment 25.03 identifiers in catalog order', () {
      expect(
        [for (final preset in DeflickerPreset.catalog) preset.id.id],
        [
          'interview_lights',
          'timelapse_smooth',
          'archival_gentle',
          'report_only',
        ],
      );
      expect(DeflickerPreset.catalog, hasLength(4));
      expect(
        [for (final id in DeflickerPresetId.catalog) id.id],
        [for (final preset in DeflickerPreset.catalog) preset.id.id],
      );
    });

    test('carries bilingual names and distinct window / mode contracts', () {
      final interview = DeflickerPreset.interviewLights;
      final timelapse = DeflickerPreset.timelapseSmooth;
      final archival = DeflickerPreset.archivalGentle;
      final report = DeflickerPreset.reportOnlyPreset;

      expect(interview.nameZh, '访谈灯光');
      expect(interview.nameEn, 'Interview Lights');
      expect(timelapse.nameZh, '延时平滑');
      expect(timelapse.nameEn, 'Timelapse Smooth');
      expect(archival.nameZh, '档案保守');
      expect(archival.nameEn, 'Archival Gentle');
      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');

      expect(interview.size, deflickerInterviewWindowSize);
      expect(interview.size, 5);
      expect(interview.mode, DeflickerMode.am);
      expect(interview.reportOnly, isFalse);

      expect(timelapse.size, deflickerTimelapseWindowSize);
      expect(timelapse.size, 25);
      expect(timelapse.mode, DeflickerMode.am);
      expect(timelapse.reportOnly, isFalse);
      expect(timelapse.size, greaterThan(interview.size));

      expect(archival.size, deflickerArchivalWindowSize);
      expect(archival.size, 3);
      expect(archival.mode, DeflickerMode.am);
      expect(archival.reportOnly, isFalse);
      expect(archival.size, lessThan(interview.size));

      expect(report.size, deflickerDefaultWindowSize);
      expect(report.mode, DeflickerMode.am);
      expect(report.reportOnly, isTrue);

      for (final preset in DeflickerPreset.catalog) {
        expect(
          preset.size,
          inInclusiveRange(deflickerMinWindowSize, deflickerMaxWindowSize),
        );
      }
    });

    test('FFmpeg mode catalog matches verified 7.1.5 help tokens', () {
      expect(
        [for (final mode in DeflickerMode.catalog) mode.id],
        ['am', 'gm', 'hm', 'qm', 'cm', 'pm', 'median'],
      );
      expect(DeflickerMode.fromId('median'), DeflickerMode.median);
      expect(() => DeflickerMode.fromId('mean'), throwsCode(deflickerInvalid));
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in DeflickerPreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, DeflickerPreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          DeflickerPreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          DeflickerPreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          DeflickerPreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown preset id throws a stable error code', () {
      expect(
        () => DeflickerPreset.fromId('not_a_preset'),
        throwsCode(deflickerUnknownPreset),
      );
      expect(
        () => request(presetId: 'not_a_preset'),
        throwsCode(deflickerUnknownPreset),
      );
    });

    test(
      'fromJson rejects a size or mode that is not the catalog contract',
      () {
        final json = Map<String, dynamic>.from(
          DeflickerPreset.interviewLights.toJson(),
        );
        json['size'] = 99;
        expect(
          () => DeflickerPreset.fromJson(json),
          throwsCode(deflickerInvalid),
        );
        json['size'] = 5;
        json['mode'] = 'median';
        expect(
          () => DeflickerPreset.fromJson(json),
          throwsCode(deflickerInvalid),
        );
      },
    );
  });

  group('DeflickerRequest validation', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(deflickerInvalid));
      expect(() => request(height: 0), throwsCode(deflickerInvalid));
      expect(
        () => request(width: deflickerMaxDimension + 1),
        throwsCode(deflickerInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(deflickerInvalid));
      expect(() => request(frameRate: 241), throwsCode(deflickerInvalid));
      expect(() => request(durationSeconds: 0), throwsCode(deflickerInvalid));
      expect(
        () => request(durationSeconds: deflickerMaxDurationSeconds + 1),
        throwsCode(deflickerInvalid),
      );
      // 1/240 s at 1 fps rounds to 0 frames.
      expect(
        () =>
            request(frameRate: 1, durationSeconds: deflickerMinDurationSeconds),
        throwsCode(deflickerInvalid),
      );
    });

    test(
      'rejects luma series that are too short, too long, or out of range',
      () {
        expect(
          () => request(frameLuma: const [0.5]),
          throwsCode(deflickerInvalid),
        );
        expect(
          () => request(frameLuma: const [0.1, 1.2]),
          throwsCode(deflickerInvalid),
        );
        expect(
          () => request(frameLuma: const [0.1, double.nan]),
          throwsCode(deflickerInvalid),
        );
      },
    );

    test('JSON round-trip preserves optional luma series and key order', () {
      final original = request(frameLuma: alternatingLuma());
      expect(original.frameCount, 48);
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, DeflickerRequest.jsonKeys);
      final restored = DeflickerRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
      expect(restored.frameLuma, alternatingLuma());
    });
  });

  group('luma metrics', () {
    test(
      'measures mean, range and mean-absolute delta on alternating luma',
      () {
        final metrics = DeflickerLumaMetrics.fromFrameLuma(alternatingLuma());
        expect(metrics.sampleCount, 48);
        expect(metrics.meanLuma, closeTo(0.5, 1e-12));
        expect(metrics.lumaRange, closeTo(0.5, 1e-12));
        expect(metrics.meanAbsDelta, closeTo(0.5, 1e-12));
        expect(metrics.flickerScore, metrics.meanAbsDelta);
        expect(metrics.isWeak, isFalse);
        expect(metrics.lumaVariance, greaterThan(0));
        expect(metrics.deltaVariance, closeTo(0.0, 1e-12));
      },
    );

    test('flags a near-constant series as weak flicker', () {
      final metrics = DeflickerLumaMetrics.fromFrameLuma(weakLuma());
      expect(metrics.meanAbsDelta, lessThan(deflickerWeakFlickerThreshold));
      expect(metrics.isWeak, isTrue);
    });
  });

  group('planner filter graphs', () {
    test('interview_lights emits deflicker size=5 mode=am', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.presetId, 'interview_lights');
      expect(plan.size, 5);
      expect(plan.mode, DeflickerMode.am);
      expect(plan.appliedFilter, isTrue);
      expect(plan.reportOnly, isFalse);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterNames, ['deflicker']);
      expect(plan.filterGraph, 'deflicker=size=5:mode=am');
      expect(plan.frameCount, 48);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(deflickerNoLumaSeries),
      );
    });

    test('timelapse_smooth emits a longer arithmetic-mean window', () {
      final plan = planner.plan(request(presetId: 'timelapse_smooth'));
      expect(plan.size, 25);
      expect(plan.mode, DeflickerMode.am);
      expect(plan.filterGraph, 'deflicker=size=25:mode=am');
      expect(plan.appliedFilter, isTrue);
    });

    test('archival_gentle emits a conservative short arithmetic window', () {
      final plan = planner.plan(request(presetId: 'archival_gentle'));
      expect(plan.size, 3);
      expect(plan.mode, DeflickerMode.am);
      expect(plan.filterGraph, 'deflicker=size=3:mode=am');
      expect(plan.appliedFilter, isTrue);
    });

    test('report_only emits no filter and does not change pixels', () {
      final plan = planner.plan(
        request(presetId: 'report_only', frameLuma: alternatingLuma()),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.metrics, isNotNull);
      expect(plan.flickerScore, closeTo(0.5, 1e-12));
      expect(
        plan.diagnostics.map((item) => item.code),
        containsAll([deflickerReportOnly]),
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        isNot(contains(deflickerFlickerDetected)),
      );
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in DeflickerPreset.catalog) {
        final direct = planner.plan(request(presetId: preset.id.id));
        final via = planner.planPreset(
          preset.id,
          width: 160,
          height: 90,
          frameRate: 24,
          durationSeconds: 2,
        );
        expect(via.toCanonicalJsonString(), direct.toCanonicalJsonString());
        expect(via.canonicalHash, direct.canonicalHash);
      }
    });

    test('repair graphs never impersonate legalize, LUT or denoise', () {
      for (final preset in DeflickerPreset.catalog) {
        final plan = planner.plan(request(presetId: preset.id.id));
        final graph = plan.filterGraph;
        expect(graph.contains('limiter'), isFalse);
        expect(graph.contains('lut'), isFalse);
        expect(graph.contains('lut3d'), isFalse);
        expect(graph.contains('hqdn3d'), isFalse);
        expect(graph.contains('nlmeans'), isFalse);
        expect(graph.contains('tonemap'), isFalse);
        expect(graph.contains('curves'), isFalse);
        expect(graph.contains('colorlevels'), isFalse);
        if (plan.appliedFilter) {
          expect(graph.startsWith('deflicker='), isTrue);
          expect(graph.contains('size='), isTrue);
          expect(graph.contains('mode='), isTrue);
        }
      }
    });
  });

  group('planner decisions from luma evidence', () {
    test('strong flicker on a repair preset emits deflicker and a warning', () {
      final plan = planner.plan(request(frameLuma: alternatingLuma()));
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterGraph, 'deflicker=size=5:mode=am');
      expect(plan.metrics!.isWeak, isFalse);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(deflickerFlickerDetected),
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        isNot(contains(deflickerFlickerWeak)),
      );
    });

    test(
      'weak flicker withholds the repair filter and leaves pixels unchanged',
      () {
        final plan = planner.plan(request(frameLuma: weakLuma()));
        expect(plan.appliedFilter, isFalse);
        expect(plan.pixelsUnchanged, isTrue);
        expect(plan.filterGraph, isEmpty);
        expect(plan.filterNames, isEmpty);
        expect(plan.reportOnly, isFalse);
        expect(
          plan.diagnostics.map((item) => item.code),
          contains(deflickerFlickerWeak),
        );
      },
    );

    test('luma count mismatch is a warning and still uses the samples', () {
      final plan = planner.plan(
        request(frameLuma: alternatingLuma(frames: 12)),
      );
      expect(plan.frameCount, 48);
      expect(plan.metrics!.sampleCount, 12);
      expect(plan.appliedFilter, isTrue);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(deflickerLumaCountMismatch),
      );
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'interview_lights'),
          preset: DeflickerPreset.archivalGentle,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('plan JSON and hash', () {
    test('JSON round-trip is lexicographic and hash-stable', () {
      final plan = planner.plan(
        request(presetId: 'timelapse_smooth', frameLuma: alternatingLuma()),
      );
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, DeflickerPlan.jsonKeys);
      expectJsonKeyOrder(
        jsonEncode(plan.metrics!.toJson()),
        DeflickerLumaMetrics.jsonKeys,
      );
      expectJsonKeyOrder(
        jsonEncode(plan.diagnostics.first.toJson()),
        DeflickerDiagnostic.jsonKeys,
      );
      final rewind = rewindCanonical(
        encoded,
        DeflickerPlan.fromJson,
        (value) => jsonEncode(value.toJson()),
      );
      expect(rewind, encoded);
      final restored = DeflickerPlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, plan);
      expect(restored.canonicalHash, plan.canonicalHash);
      expect(plan.canonicalHash, startsWith('sha256:'));
      expect(plan.canonicalHash.length, 7 + 64);
      expect(
        planner
            .plan(
              request(
                presetId: 'timelapse_smooth',
                frameLuma: alternatingLuma(),
              ),
            )
            .canonicalHash,
        plan.canonicalHash,
      );
    });

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.deflicker.v0';
      expect(() => DeflickerPlan.fromJson(json), throwsCode(deflickerInvalid));
    });

    test('window size bounds stay inside the verified FFmpeg range', () {
      expect(deflickerMinWindowSize, 2);
      expect(deflickerMaxWindowSize, 129);
      expect(deflickerDefaultWindowSize, 5);
      expect(deflickerMaxSafeInt, (1 << 53) - 1);
      expect(deflickerInterviewWindowSize, inInclusiveRange(2, 129));
      expect(deflickerTimelapseWindowSize, inInclusiveRange(2, 129));
      expect(deflickerArchivalWindowSize, inInclusiveRange(2, 129));
    });
  });
}
