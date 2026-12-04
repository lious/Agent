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

/// Locked long-name key order for the Increment 33.03 `chromashift`
/// graph.
const lockedChromashiftKeys = <String>['cbh', 'cbv', 'crh', 'crv', 'edge'];

String innerChromashiftGraph(String graph) {
  expect(graph.startsWith('[0:v]chromashift='), isTrue, reason: graph);
  expect(graph.endsWith('[vout]'), isTrue, reason: graph);
  expect(graph.contains('format=yuv420p'), isFalse, reason: graph);
  return graph.substring('[0:v]'.length, graph.length - '[vout]'.length);
}

List<String> filterKeyOrder(String graph) {
  final inner = innerChromashiftGraph(graph);
  expect(inner.startsWith('chromashift='), isTrue);
  return [
    for (final part in inner.substring('chromashift='.length).split(':'))
      part.split('=').first,
  ];
}

ChromashiftRequest request({
  int width = 320,
  int height = 180,
  double frameRate = 24,
  double durationSeconds = 2,
  String? presetId = 'chroma_shift_mild',
  int? cbh,
  int? cbv,
  int? crh,
  int? crv,
  String? edge,
}) {
  return ChromashiftRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    cbh: cbh,
    cbv: cbv,
    crh: crh,
    crv: crv,
    edge: edge,
  );
}

const forbiddenFilters = <String>[
  'rgbashift',
  'lenscorrection',
  'eq=',
  'hue=',
  'chromanr',
  'hqdn3d',
  'enable=',
  'format=yuv420p',
];

void expectNoForbiddenFilters(String graph) {
  for (final token in forbiddenFilters) {
    expect(graph.contains(token), isFalse, reason: 'found $token in $graph');
  }
  if (graph.isNotEmpty) {
    expect(graph.contains('chromashift='), isTrue, reason: graph);
    expect(graph == 'chromashift', isFalse);
    expect(RegExp(r'(^|[\],])chromashift($|[\[]|,)').hasMatch(graph), isFalse);
  }
}

void main() {
  const planner = ChromashiftPlanner();

  group('ChromashiftPreset catalog', () {
    test('exposes the three Increment 33.03 identifiers in catalog order', () {
      expect(
        [for (final preset in ChromashiftPreset.catalog) preset.id.id],
        ['chroma_shift_mild', 'chroma_shift_strong', 'report_only'],
      );
      expect(ChromashiftPreset.catalog, hasLength(3));
      expect(
        [for (final id in ChromashiftPresetId.catalog) id.id],
        [for (final preset in ChromashiftPreset.catalog) preset.id.id],
      );
    });

    test('carries bilingual names and exact chromashift contracts', () {
      final mild = ChromashiftPreset.chromaShiftMild;
      final strong = ChromashiftPreset.chromaShiftStrong;
      final report = ChromashiftPreset.reportOnlyPreset;

      expect(mild.nameZh, '轻度色度位移');
      expect(mild.nameEn, 'Mild Chroma Shift');
      expect(mild.cbh, 2);
      expect(mild.cbv, 0);
      expect(mild.crh, -2);
      expect(mild.crv, 0);
      expect(mild.edge, ChromashiftEdge.smear);
      expect(mild.reportOnly, isFalse);

      expect(strong.nameZh, '强度色度位移');
      expect(strong.nameEn, 'Strong Chroma Shift');
      expect(strong.cbh, 8);
      expect(strong.cbv, 0);
      expect(strong.crh, -8);
      expect(strong.crv, 0);
      expect(strong.edge, ChromashiftEdge.smear);
      expect(strong.reportOnly, isFalse);

      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');
      expect(report.reportOnly, isTrue);
      expect(report.cbh, 0);
      expect(report.cbv, 0);
      expect(report.crh, 0);
      expect(report.crv, 0);
      expect(report.edge, ChromashiftEdge.smear);

      expect(mild.cbh.abs() * 4, strong.cbh.abs());
      expect(mild.crh.abs() * 4, strong.crh.abs());
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in ChromashiftPreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, ChromashiftPreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          ChromashiftPreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          ChromashiftPreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          ChromashiftPreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown catalog id throws a stable error code', () {
      expect(
        () => ChromashiftPreset.fromId('not_a_preset'),
        throwsCode(chromashiftUnknownPreset),
      );
      expect(
        () => ChromashiftPreset.fromId('chromanr_mild'),
        throwsCode(chromashiftUnknownPreset),
      );
    });

    test('fromJson rejects a shift that is not the catalog contract', () {
      final json = Map<String, dynamic>.from(
        ChromashiftPreset.chromaShiftMild.toJson(),
      );
      json['cbh'] = 3;
      expect(
        () => ChromashiftPreset.fromJson(json),
        throwsCode(chromashiftInvalid),
      );
    });
  });

  group('ChromashiftRequest', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(chromashiftInvalid));
      expect(() => request(height: 0), throwsCode(chromashiftInvalid));
      expect(
        () => request(width: chromashiftMaxDimension + 1),
        throwsCode(chromashiftInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(chromashiftInvalid));
      expect(() => request(frameRate: 241), throwsCode(chromashiftInvalid));
      expect(
        () => request(durationSeconds: 1 / 24, frameRate: 24),
        throwsCode(chromashiftInvalid),
      );
      expect(
        () => request(durationSeconds: double.nan),
        throwsCode(chromashiftInvalid),
      );
    });

    test('JSON round-trip preserves optional overrides and key order', () {
      final original = request(
        presetId: 'chroma_shift_mild',
        cbh: 4,
        crh: -4,
        edge: 'wrap',
      );
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, ChromashiftRequest.jsonKeys);
      final restored = ChromashiftRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('ChromashiftPlanner graphs', () {
    test('catalog presets emit the locked full-key chromashift graphs', () {
      final mild = planner.plan(request(presetId: 'chroma_shift_mild'));
      final strong = planner.plan(request(presetId: 'chroma_shift_strong'));

      expect(mild.filterGraph, chromashiftMildGraph);
      expect(strong.filterGraph, chromashiftStrongGraph);
      expect(
        mild.filterGraph,
        '[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]',
      );
      expect(
        strong.filterGraph,
        '[0:v]chromashift=cbh=8:cbv=0:crh=-8:crv=0:edge=smear[vout]',
      );
      expect(mild.cbh, 2);
      expect(mild.crh, -2);
      expect(strong.cbh, 8);
      expect(strong.crh, -8);
      for (final plan in [mild, strong]) {
        expect(plan.ok, isTrue);
        expect(plan.appliedFilter, isTrue);
        expect(plan.reportOnly, isFalse);
        expect(plan.pixelsUnchanged, isFalse);
        expect(plan.filterNames, ['chromashift']);
        expect(plan.cbv, 0);
        expect(plan.crv, 0);
        expect(plan.edge, 'smear');
        expect(filterKeyOrder(plan.filterGraph), lockedChromashiftKeys);
        expect(plan.filterGraph.contains('enable='), isFalse);
        expect(plan.filterGraph.contains('format=yuv420p'), isFalse);
        expectNoForbiddenFilters(plan.filterGraph);
        expect(plan.diagnostics.map((item) => item.code), [chromashiftApplied]);
      }
    });

    test('report_only emits no filter and echoes shifts, edge and size', () {
      final plan = planner.plan(request(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.filterGraph.contains('chromashift'), isFalse);
      expect(plan.cbh, 0);
      expect(plan.cbv, 0);
      expect(plan.crh, 0);
      expect(plan.crv, 0);
      expect(plan.edge, 'smear');
      expect(plan.width, 320);
      expect(plan.height, 180);
      expect(plan.diagnostics.map((item) => item.code), [
        chromashiftReportOnly,
      ]);
      expect(plan.diagnostics.first.messageEn, contains('cbh=0'));
      expect(plan.diagnostics.first.messageEn, contains('cbv=0'));
      expect(plan.diagnostics.first.messageEn, contains('crh=0'));
      expect(plan.diagnostics.first.messageEn, contains('crv=0'));
      expect(plan.diagnostics.first.messageEn, contains('edge=smear'));
      expect(plan.diagnostics.first.messageEn, contains('320x180'));
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in ChromashiftPreset.catalog) {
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

    test('graphs never impersonate rgbashift, lenscorrection, eq, hue, chromanr or hqdn3d', () {
      for (final preset in ChromashiftPreset.catalog) {
        final plan = planner.plan(request(presetId: preset.id.id));
        expectNoForbiddenFilters(plan.filterGraph);
        if (plan.appliedFilter) {
          expect(plan.filterGraph.startsWith('[0:v]chromashift='), isTrue);
          expect(filterKeyOrder(plan.filterGraph), lockedChromashiftKeys);
        }
      }
    });

    test('does not invent auto chromatic-aberration detection or reuse chromaNr keys', () {
      final plan = planner.plan(request());
      final json = plan.toJson();
      expect(json.containsKey('detectedAberration'), isFalse);
      expect(json.containsKey('autoChromashift'), isFalse);
      expect(json.containsKey('detectionIntensity'), isFalse);
      expect(
        plan.toCanonicalJsonString().contains('detectedAberration'),
        isFalse,
      );
      expect(
        plan.diagnostics.any(
          (item) =>
              item.code == chromashiftApplied &&
              item.messageEn.contains(
                'no automatic chromatic-aberration detection was run',
              ),
        ),
        isTrue,
      );
      expect(chromaShiftStatePrefix, 'chromaShift');
      expect(chromashiftWorkbenchPrefix, 'p33-chromashift-');
      expect(chromaShiftStatePrefix.startsWith('chromaNr'), isFalse);
      expect(chromaShiftStatePrefix.startsWith('denoise'), isFalse);
      expect(chromashiftWorkbenchPrefix.startsWith('chromaNr'), isFalse);
      expect(chromashiftWorkbenchPrefix.startsWith('p32-chromanr'), isFalse);
      expect(chromashiftWorkbenchPrefix.startsWith('denoise'), isFalse);
      expect(chromashiftInvalid, isNot(chromanrInvalid));
      expect(chromashiftUnknownPreset, isNot(chromanrUnknownPreset));
      expect(chromashiftApplied, isNot(chromanrApplied));
      expect(chromashiftReportOnly, isNot(chromanrReportOnly));
      expect(invalidChromashiftSpec, 'invalidChromashiftSpec');
      expect(insufficientChromashiftSpec, 'insufficientChromashiftSpec');
      expect(chromashiftInvalidSpec, invalidChromashiftSpec);
      expect(chromashiftInsufficientSpec, insufficientChromashiftSpec);
      expect(chromashiftInvalid, isNot(denoiseInvalid));
      expect(chromashiftUnknownPreset, isNot(denoiseUnknownPreset));
      expect(
        plan.diagnostics.every(
          (item) =>
              !item.code.startsWith('CHROMANR') &&
              !item.code.startsWith('DENOISE') &&
              !item.code.startsWith('chromaNr'),
        ),
        isTrue,
      );
      expect(plan.errorCode, isNull);
    });

    test('planner is a pure function and does not launch FFmpeg', () {
      final first = planner.plan(request(presetId: 'chroma_shift_mild'));
      final second = planner.plan(request(presetId: 'chroma_shift_mild'));
      expect(first.canonicalHash, second.canonicalHash);
      expect(first.filterGraph, second.filterGraph);
      expect(first.filterGraph, isA<String>());
      expect(first.filterNames, ['chromashift']);
      // The planner only returns a graph string; it has no I/O surface
      // and this test file does not import dart:io.
      expect(first.toJson().containsKey('ffmpegPath'), isFalse);
      expect(first.toJson().containsKey('processId'), isFalse);
    });

    test(
      'unknown preset returns invalidChromashiftSpec and an empty graph',
      () {
        final plan = planner.plan(request(presetId: 'not_a_preset'));
        expect(plan.ok, isFalse);
        expect(plan.errorCode, invalidChromashiftSpec);
        expect(plan.filterGraph, isEmpty);
        expect(plan.filterNames, isEmpty);
        expect(plan.appliedFilter, isFalse);
        expect(plan.pixelsUnchanged, isTrue);
        expect(plan.diagnostics.map((item) => item.code), [
          invalidChromashiftSpec,
        ]);
        expectNoForbiddenFilters(plan.filterGraph);
      },
    );

    test(
      'out-of-range shift returns invalidChromashiftSpec and an empty graph',
      () {
        final low = planner.plan(request(presetId: null, cbh: -256));
        final high = planner.plan(request(presetId: null, crh: 256));
        final overPreset = planner.plan(
          request(presetId: 'chroma_shift_mild', cbv: 256),
        );
        for (final plan in [low, high, overPreset]) {
          expect(plan.ok, isFalse);
          expect(plan.errorCode, invalidChromashiftSpec);
          expect(plan.filterGraph, isEmpty);
          expect(plan.appliedFilter, isFalse);
          expect(plan.pixelsUnchanged, isTrue);
          expect(plan.filterGraph.contains('chromashift'), isFalse);
        }
        expect(low.cbh, -256);
        expect(high.crh, 256);
      },
    );

    test('illegal edge returns invalidChromashiftSpec and an empty graph', () {
      final plan = planner.plan(
        request(presetId: 'chroma_shift_mild', edge: 'clamp'),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, invalidChromashiftSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.edge, 'clamp');
    });

    test('missing shifts and preset returns insufficientChromashiftSpec', () {
      final plan = planner.plan(request(presetId: null));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, insufficientChromashiftSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
    });

    test('an all-zero vector returns insufficientChromashiftSpec, not an applied identity', () {
      final explicit = planner.plan(
        request(presetId: null, cbh: 0, cbv: 0, crh: 0, crv: 0, edge: 'smear'),
      );
      final override = planner.plan(
        request(presetId: 'chroma_shift_mild', cbh: 0, cbv: 0, crh: 0, crv: 0),
      );
      for (final plan in [explicit, override]) {
        expect(plan.ok, isFalse);
        expect(plan.errorCode, insufficientChromashiftSpec);
        expect(plan.filterGraph, isEmpty);
        expect(plan.appliedFilter, isFalse);
        expect(plan.reportOnly, isFalse);
        expect(plan.pixelsUnchanged, isTrue);
        expect(plan.cbh, 0);
        expect(plan.cbv, 0);
        expect(plan.crh, 0);
        expect(plan.crv, 0);
        expect(plan.filterGraph.contains('chromashift'), isFalse);
      }
    });

    test('a caller-declared non-zero shift without a preset emits every locked key', () {
      final plan = planner.plan(request(presetId: null, cbh: 2, crh: -2));
      expect(plan.ok, isTrue);
      expect(plan.preset, isNull);
      expect(plan.filterGraph, chromashiftMildGraph);
      expect(plan.edge, 'smear');
      expect(filterKeyOrder(plan.filterGraph), lockedChromashiftKeys);
    });

    test('in-range overrides are applied verbatim in locked order', () {
      final plan = planner.plan(
        request(
          presetId: 'chroma_shift_mild',
          cbh: 4,
          cbv: 1,
          crh: -3,
          crv: -1,
          edge: 'wrap',
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.cbh, 4);
      expect(plan.cbv, 1);
      expect(plan.crh, -3);
      expect(plan.crv, -1);
      expect(plan.edge, 'wrap');
      expect(filterKeyOrder(plan.filterGraph), lockedChromashiftKeys);
      expect(
        plan.filterGraph,
        '[0:v]chromashift=cbh=4:cbv=1:crh=-3:crv=-1:edge=wrap[vout]',
      );
      expect(plan.filterGraph, isNot(contains('edge=smear')));
    });

    test('shift boundaries -255 and 255 are applied verbatim', () {
      final low = planner.plan(request(presetId: null, cbh: -255));
      final high = planner.plan(request(presetId: null, crv: 255));
      expect(low.filterGraph, contains('cbh=-255:'));
      expect(high.filterGraph, contains('crv=255:'));
      expect(low.ok, isTrue);
      expect(high.ok, isTrue);
      expect(filterKeyOrder(low.filterGraph), lockedChromashiftKeys);
      expect(filterKeyOrder(high.filterGraph), lockedChromashiftKeys);
    });
  });

  group('plan JSON, hash and bounds', () {
    test('plan JSON round-trip is deterministic and hashed stably', () {
      final plan = planner.plan(request(presetId: 'chroma_shift_mild'));
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, ChromashiftPlan.jsonKeys);
      final restored = ChromashiftPlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, plan);
      expect(restored.canonicalHash, plan.canonicalHash);
      expect(plan.canonicalHash, startsWith('sha256:'));
      expect(plan.canonicalHash.length, 7 + 64);
      expect(
        planner.plan(request(presetId: 'chroma_shift_mild')).canonicalHash,
        plan.canonicalHash,
      );
    });

    test(
      'invalid and insufficient plans round-trip with stable error codes',
      () {
        final invalid = planner.plan(request(presetId: 'unknown_chromashift'));
        expect(invalid.errorCode, invalidChromashiftSpec);
        final invalidEncoded = jsonEncode(invalid.toJson());
        final invalidRestored = ChromashiftPlan.fromJson(
          Map<String, dynamic>.from(jsonDecode(invalidEncoded) as Map),
        );
        expect(invalidRestored.errorCode, invalidChromashiftSpec);
        expect(invalidRestored.filterGraph, isEmpty);
        expect(invalidRestored.canonicalHash, invalid.canonicalHash);

        final insufficient = planner.plan(
          request(presetId: null, cbh: 0, cbv: 0, crh: 0, crv: 0),
        );
        expect(insufficient.errorCode, insufficientChromashiftSpec);
        final insufficientRestored = ChromashiftPlan.fromJson(
          Map<String, dynamic>.from(
            jsonDecode(jsonEncode(insufficient.toJson())) as Map,
          ),
        );
        expect(insufficientRestored.errorCode, insufficientChromashiftSpec);
        expect(insufficientRestored.filterGraph, isEmpty);
        expect(insufficientRestored.canonicalHash, insufficient.canonicalHash);
      },
    );

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.chromashift.v0';
      expect(
        () => ChromashiftPlan.fromJson(json),
        throwsCode(chromashiftInvalid),
      );
    });

    test('parameter bounds stay inside the dart2js-safe FFmpeg ranges', () {
      expect(chromashiftMaxSafeInt, (1 << 53) - 1);
      expect(chromashiftMaxDimension, 65535);
      expect(chromashiftMinShift, -255);
      expect(chromashiftMaxShift, 255);
      expect(chromashiftSchemaVersion, 'studio.chromashift.v1');
      expect(invalidChromashiftSpec, 'invalidChromashiftSpec');
      expect(chromashiftInvalidSpec, invalidChromashiftSpec);
      expect(insufficientChromashiftSpec, 'insufficientChromashiftSpec');
      expect(
        chromashiftMildGraph,
        '[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]',
      );
      expect(
        chromashiftStrongGraph,
        '[0:v]chromashift=cbh=8:cbv=0:crh=-8:crv=0:edge=smear[vout]',
      );
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'chroma_shift_mild'),
          preset: ChromashiftPreset.chromaShiftStrong,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
