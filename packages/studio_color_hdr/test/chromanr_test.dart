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

/// Locked long-name key order for the Increment 32.03 `chromanr` graph.
const lockedChromanrKeys = <String>[
  'thres',
  'sizew',
  'sizeh',
  'stepw',
  'steph',
  'threy',
  'threu',
  'threv',
  'distance',
];

List<String> filterKeyOrder(String graph) {
  expect(graph.startsWith('chromanr='), isTrue);
  return [
    for (final part in graph.substring('chromanr='.length).split(':'))
      part.split('=').first,
  ];
}

ChromanrRequest request({
  int width = 320,
  int height = 180,
  double frameRate = 24,
  double durationSeconds = 2,
  String? presetId = 'chromanr_medium',
  double? thres,
  int? sizew,
  int? sizeh,
  int? stepw,
  int? steph,
  double? threy,
  double? threu,
  double? threv,
  String? distance,
}) {
  return ChromanrRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    thres: thres,
    sizew: sizew,
    sizeh: sizeh,
    stepw: stepw,
    steph: steph,
    threy: threy,
    threu: threu,
    threv: threv,
    distance: distance,
  );
}

const forbiddenFilters = <String>[
  'hqdn3d',
  'nlmeans',
  'atadenoise',
  'fftdnoiz',
  'dctdnoiz',
  'vaguedenoiser',
  'removegrain',
  'median',
  'cas',
  'fspp',
  'gradfun',
  'deband',
  'deblock',
  'unsharp',
  'eq=',
  'enable=',
];

void expectNoForbiddenFilters(String graph) {
  for (final token in forbiddenFilters) {
    expect(graph.contains(token), isFalse, reason: 'found $token in $graph');
  }
}

void main() {
  const planner = ChromanrPlanner();

  group('ChromanrPreset catalog', () {
    test('exposes the four Increment 32.03 identifiers in catalog order', () {
      expect(
        [for (final preset in ChromanrPreset.catalog) preset.id.id],
        ['chromanr_mild', 'chromanr_medium', 'chromanr_strong', 'report_only'],
      );
      expect(ChromanrPreset.catalog, hasLength(4));
      expect(
        [for (final id in ChromanrPresetId.catalog) id.id],
        [for (final preset in ChromanrPreset.catalog) preset.id.id],
      );
    });

    test('carries bilingual names and exact chromanr contracts', () {
      final mild = ChromanrPreset.chromanrMild;
      final medium = ChromanrPreset.chromanrMedium;
      final strong = ChromanrPreset.chromanrStrong;
      final report = ChromanrPreset.reportOnlyPreset;

      expect(mild.nameZh, '轻度色度降噪');
      expect(mild.nameEn, 'Mild Chroma NR');
      expect(mild.thres, 20);
      expect(mild.sizew, 5);
      expect(mild.sizeh, 5);
      expect(mild.stepw, 1);
      expect(mild.steph, 1);
      expect(mild.threy, 200);
      expect(mild.threu, 200);
      expect(mild.threv, 200);
      expect(mild.distance, ChromanrDistance.manhattan);
      expect(mild.reportOnly, isFalse);

      expect(medium.nameZh, '中度色度降噪');
      expect(medium.nameEn, 'Medium Chroma NR');
      expect(medium.thres, 30);
      expect(medium.reportOnly, isFalse);

      expect(strong.nameZh, '强度色度降噪');
      expect(strong.nameEn, 'Strong Chroma NR');
      expect(strong.thres, 50);
      expect(strong.reportOnly, isFalse);

      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');
      expect(report.reportOnly, isTrue);
      expect(report.thres, chromanrDefaultThreshold);
      expect(report.sizew, chromanrDefaultPatchSize);
      expect(report.sizeh, chromanrDefaultPatchSize);

      expect(mild.thres < medium.thres, isTrue);
      expect(medium.thres < strong.thres, isTrue);
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in ChromanrPreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, ChromanrPreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          ChromanrPreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          ChromanrPreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          ChromanrPreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown catalog id throws a stable error code', () {
      expect(
        () => ChromanrPreset.fromId('not_a_preset'),
        throwsCode(chromanrUnknownPreset),
      );
      expect(
        () => ChromanrPreset.fromId('denoise_interview'),
        throwsCode(chromanrUnknownPreset),
      );
    });

    test('fromJson rejects a threshold that is not the catalog contract', () {
      final json = Map<String, dynamic>.from(
        ChromanrPreset.chromanrMedium.toJson(),
      );
      json['thres'] = 31;
      expect(() => ChromanrPreset.fromJson(json), throwsCode(chromanrInvalid));
    });
  });

  group('ChromanrRequest', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(chromanrInvalid));
      expect(() => request(height: 0), throwsCode(chromanrInvalid));
      expect(
        () => request(width: chromanrMaxDimension + 1),
        throwsCode(chromanrInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(chromanrInvalid));
      expect(() => request(frameRate: 241), throwsCode(chromanrInvalid));
      expect(
        () => request(durationSeconds: 1 / 24, frameRate: 24),
        throwsCode(chromanrInvalid),
      );
      expect(
        () => request(durationSeconds: double.nan),
        throwsCode(chromanrInvalid),
      );
    });

    test('rejects non-finite threshold overrides', () {
      expect(() => request(thres: double.nan), throwsCode(chromanrInvalid));
      expect(
        () => request(thres: double.infinity),
        throwsCode(chromanrInvalid),
      );
    });

    test('JSON round-trip preserves optional overrides and key order', () {
      final original = request(
        presetId: 'chromanr_medium',
        thres: 40,
        sizew: 7,
        distance: 'euclidean',
      );
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, ChromanrRequest.jsonKeys);
      final restored = ChromanrRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('ChromanrPlanner graphs', () {
    test('catalog presets emit the locked full-key chromanr graphs', () {
      final mild = planner.plan(request(presetId: 'chromanr_mild'));
      final medium = planner.plan(request(presetId: 'chromanr_medium'));
      final strong = planner.plan(request(presetId: 'chromanr_strong'));

      expect(mild.filterGraph, chromanrMildGraph);
      expect(medium.filterGraph, chromanrMediumGraph);
      expect(strong.filterGraph, chromanrStrongGraph);
      expect(mild.filterGraph, contains('thres=20'));
      expect(medium.filterGraph, contains('thres=30'));
      expect(strong.filterGraph, contains('thres=50'));
      expect(mild.thres, 20);
      expect(medium.thres, 30);
      expect(strong.thres, 50);
      for (final plan in [mild, medium, strong]) {
        expect(plan.ok, isTrue);
        expect(plan.appliedFilter, isTrue);
        expect(plan.filterNames, ['chromanr']);
        expect(filterKeyOrder(plan.filterGraph), lockedChromanrKeys);
        expect(plan.filterGraph.contains('enable='), isFalse);
        expectNoForbiddenFilters(plan.filterGraph);
        expect(plan.diagnostics.map((item) => item.code), [chromanrApplied]);
      }
    });

    test('report_only emits no filter and echoes threshold and size', () {
      final plan = planner.plan(
        request(presetId: 'report_only', thres: 30, sizew: 5, sizeh: 5),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.filterGraph.contains('chromanr'), isFalse);
      expect(plan.thres, 30);
      expect(plan.sizew, 5);
      expect(plan.sizeh, 5);
      expect(plan.width, 320);
      expect(plan.height, 180);
      expect(plan.diagnostics.map((item) => item.code), [chromanrReportOnly]);
      expect(plan.diagnostics.first.messageEn, contains('thres=30.0'));
      expect(plan.diagnostics.first.messageEn, contains('sizew=5'));
      expect(plan.diagnostics.first.messageEn, contains('sizeh=5'));
      expect(plan.diagnostics.first.messageEn, contains('320x180'));
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in ChromanrPreset.catalog) {
        final direct = planner.plan(request(presetId: preset.id.id));
        final via = planner.planPreset(
          preset.id,
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
        );
        expect(via.canonicalHash, direct.canonicalHash);
        expect(via.filterGraph, direct.filterGraph);
      }
    });

    test(
      'graphs never impersonate denoise, deband, deblock, sharpen or eq',
      () {
        for (final preset in ChromanrPreset.catalog) {
          final plan = planner.plan(request(presetId: preset.id.id));
          expectNoForbiddenFilters(plan.filterGraph);
          if (plan.appliedFilter) {
            expect(plan.filterGraph.startsWith('chromanr='), isTrue);
            expect(filterKeyOrder(plan.filterGraph), lockedChromanrKeys);
          }
        }
      },
    );

    test(
      'does not invent a noise-detection intensity or reuse denoise keys',
      () {
        final plan = planner.plan(request());
        final json = plan.toJson();
        expect(json.containsKey('detectedNoise'), isFalse);
        expect(json.containsKey('detectionIntensity'), isFalse);
        expect(json.containsKey('noiseScore'), isFalse);
        expect(json.containsKey('autoChromanr'), isFalse);
        expect(plan.toCanonicalJsonString().contains('detectedNoise'), isFalse);
        expect(
          plan.diagnostics.any(
            (item) =>
                item.code == chromanrApplied &&
                item.messageEn.contains('no chroma-noise detection was run'),
          ),
          isTrue,
        );
        expect(chromaNrStatePrefix, 'chromaNr');
        expect(chromanrWorkbenchPrefix, 'p32-chromanr-');
        expect(chromaNrStatePrefix.startsWith('denoise'), isFalse);
        expect(chromanrWorkbenchPrefix.startsWith('denoise'), isFalse);
        expect(chromanrInvalid, isNot(denoiseInvalid));
        expect(chromanrUnknownPreset, isNot(denoiseUnknownPreset));
        expect(chromanrApplied, isNot(denoiseNoiseDetected));
        expect(chromanrReportOnly, isNot(denoiseReportOnly));
        expect(invalidChromanrSpec, 'invalidChromanrSpec');
        expect(
          plan.diagnostics.every((item) => !item.code.startsWith('DENOISE')),
          isTrue,
        );
        expect(plan.errorCode, isNull);
      },
    );

    test('planner is a pure function and does not launch FFmpeg', () {
      final first = planner.plan(request(presetId: 'chromanr_medium'));
      final second = planner.plan(request(presetId: 'chromanr_medium'));
      expect(first.canonicalHash, second.canonicalHash);
      expect(first.filterGraph, second.filterGraph);
      expect(first.filterGraph, isA<String>());
      expect(first.filterNames, ['chromanr']);
      // The planner only returns a graph string; it has no I/O surface
      // and this test file does not import dart:io.
      expect(first.toJson().containsKey('ffmpegPath'), isFalse);
      expect(first.toJson().containsKey('processId'), isFalse);
    });

    test('unknown preset returns invalidChromanrSpec and an empty graph', () {
      final plan = planner.plan(request(presetId: 'not_a_preset'));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, invalidChromanrSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.diagnostics.map((item) => item.code), [invalidChromanrSpec]);
      expectNoForbiddenFilters(plan.filterGraph);
    });

    test(
      'illegal threshold returns invalidChromanrSpec and an empty graph',
      () {
        final low = planner.plan(request(thres: 0.5));
        final high = planner.plan(request(thres: 201));
        final zero = planner.plan(request(presetId: null, thres: 0));
        for (final plan in [low, high, zero]) {
          expect(plan.ok, isFalse);
          expect(plan.errorCode, invalidChromanrSpec);
          expect(plan.filterGraph, isEmpty);
          expect(plan.appliedFilter, isFalse);
          expect(plan.pixelsUnchanged, isTrue);
          expect(plan.filterGraph.contains('chromanr'), isFalse);
        }
      },
    );

    test('missing thres and preset returns invalidChromanrSpec', () {
      final plan = planner.plan(request(presetId: null));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, invalidChromanrSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test(
      'a caller thres without a preset emits the locked supporting keys',
      () {
        final plan = planner.plan(request(presetId: null, thres: 30));
        expect(plan.ok, isTrue);
        expect(plan.preset, isNull);
        expect(plan.filterGraph, chromanrMediumGraph);
        expect(filterKeyOrder(plan.filterGraph), lockedChromanrKeys);
      },
    );

    test('in-range thres overrides are applied verbatim in locked order', () {
      final plan = planner.plan(
        request(presetId: 'chromanr_medium', thres: 40),
      );
      expect(plan.ok, isTrue);
      expect(plan.thres, 40);
      expect(plan.filterGraph, contains('thres=40'));
      expect(plan.filterGraph, isNot(contains('thres=30')));
      expect(filterKeyOrder(plan.filterGraph), lockedChromanrKeys);
      expect(
        plan.filterGraph,
        'chromanr=thres=40:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan',
      );
    });

    test('threshold boundaries 1 and 200 are applied verbatim', () {
      final low = planner.plan(request(presetId: null, thres: 1));
      final high = planner.plan(request(presetId: null, thres: 200));
      expect(low.filterGraph, contains('thres=1:'));
      expect(high.filterGraph, contains('thres=200:'));
      expect(low.ok, isTrue);
      expect(high.ok, isTrue);
    });
  });

  group('plan JSON, hash and bounds', () {
    test('plan JSON round-trip is deterministic and hashed stably', () {
      final plan = planner.plan(request(presetId: 'chromanr_medium'));
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, ChromanrPlan.jsonKeys);
      expectJsonKeyOrder(
        jsonEncode(plan.diagnostics.first.toJson()),
        ChromanrDiagnostic.jsonKeys,
      );
      final rewind = rewindCanonical(
        encoded,
        ChromanrPlan.fromJson,
        (value) => jsonEncode(value.toJson()),
      );
      expect(rewind, encoded);
      final restored = ChromanrPlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, plan);
      expect(restored.canonicalHash, plan.canonicalHash);
      expect(plan.canonicalHash, startsWith('sha256:'));
      expect(plan.canonicalHash.length, 7 + 64);
      expect(
        planner.plan(request(presetId: 'chromanr_medium')).canonicalHash,
        plan.canonicalHash,
      );
    });

    test('invalid-spec plans round-trip with the stable error code', () {
      final plan = planner.plan(request(presetId: 'unknown_chromanr'));
      expect(plan.errorCode, invalidChromanrSpec);
      final encoded = jsonEncode(plan.toJson());
      final restored = ChromanrPlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored.errorCode, invalidChromanrSpec);
      expect(restored.filterGraph, isEmpty);
      expect(restored.canonicalHash, plan.canonicalHash);
    });

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.chromanr.v0';
      expect(() => ChromanrPlan.fromJson(json), throwsCode(chromanrInvalid));
    });

    test('parameter bounds stay inside the dart2js-safe FFmpeg ranges', () {
      expect(chromanrMaxSafeInt, (1 << 53) - 1);
      expect(chromanrMaxDimension, 65535);
      expect(chromanrMinThreshold, 1);
      expect(chromanrMaxThreshold, 200);
      expect(chromanrSchemaVersion, 'studio.chromanr.v1');
      expect(invalidChromanrSpec, 'invalidChromanrSpec');
      expect(chromanrInvalidSpec, invalidChromanrSpec);
      expect(chromanrMildGraph, startsWith('chromanr=thres=20:'));
      expect(chromanrMediumGraph, startsWith('chromanr=thres=30:'));
      expect(chromanrStrongGraph, startsWith('chromanr=thres=50:'));
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'chromanr_medium'),
          preset: ChromanrPreset.chromanrMild,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
