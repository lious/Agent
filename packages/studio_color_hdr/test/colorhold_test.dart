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

/// Locked long-name key order for the Increment 35.03 `colorhold`
/// sandwich.
const lockedColorholdKeys = <String>['color', 'similarity', 'blend'];

String innerColorholdGraph(String graph) {
  expect(graph.startsWith('[0:v]format=gbrp,colorhold='), isTrue, reason: graph);
  expect(graph.endsWith(',format=yuv420p[vout]'), isTrue, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
  final start = '[0:v]format=gbrp,'.length;
  final end = graph.length - ',format=yuv420p[vout]'.length;
  return graph.substring(start, end);
}

List<String> filterKeyOrder(String graph) {
  final inner = innerColorholdGraph(graph);
  expect(inner.startsWith('colorhold='), isTrue);
  return [
    for (final part in inner.substring('colorhold='.length).split(':'))
      part.split('=').first,
  ];
}

ColorholdRequest request({
  int width = 320,
  int height = 180,
  double frameRate = 24,
  double durationSeconds = 2,
  String? presetId = 'colorhold_red',
  String? color,
  double? similarity,
  double? blend,
}) {
  return ColorholdRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    color: color,
    similarity: similarity,
    blend: blend,
  );
}

const forbiddenFilters = <String>[
  'selectivecolor',
  'eq=',
  'vibrance',
  'hue=',
  'colorbalance',
  'chromashift',
  'enable=',
];

void expectNoForbiddenFilters(String graph) {
  for (final token in forbiddenFilters) {
    expect(graph.contains(token), isFalse, reason: 'found $token in $graph');
  }
  if (graph.isNotEmpty) {
    expect(graph.contains('colorhold=color='), isTrue, reason: graph);
    expect(graph.contains('format=gbrp'), isTrue, reason: graph);
    expect(graph.contains('format=yuv420p'), isTrue, reason: graph);
    expect(graph == 'colorhold', isFalse);
    expect(RegExp(r'(^|[\],])colorhold($|[\[]|,)').hasMatch(graph), isFalse);
  }
}

void main() {
  const planner = ColorholdPlanner();

  group('ColorholdPreset catalog', () {
    test('exposes the three Increment 35.03 identifiers in catalog order', () {
      expect(
        [for (final preset in ColorholdPreset.catalog) preset.id.id],
        [
          'colorhold_red',
          'colorhold_blue',
          'report_only',
        ],
      );
      expect(ColorholdPreset.catalog, hasLength(3));
      expect(
        [for (final id in ColorholdPresetId.catalog) id.id],
        [for (final preset in ColorholdPreset.catalog) preset.id.id],
      );
      expect(colorholdDefaultPresetId, 'colorhold_red');
      expect(ColorholdPreset.workbenchDefault, ColorholdPreset.colorholdRed);
      expect(ColorholdPreset.workbenchDefault.id.id, colorholdDefaultPresetId);
    });

    test('carries bilingual names and exact colorhold contracts', () {
      final red = ColorholdPreset.colorholdRed;
      final blue = ColorholdPreset.colorholdBlue;
      final report = ColorholdPreset.reportOnlyPreset;

      expect(red.nameZh, '红色选色保留');
      expect(red.nameEn, 'Red Color Hold');
      expect(red.color, 'red');
      expect(red.similarity, 0.3);
      expect(red.blend, 0.0);
      expect(red.reportOnly, isFalse);

      expect(blue.nameZh, '蓝色选色保留');
      expect(blue.nameEn, 'Blue Color Hold');
      expect(blue.color, 'blue');
      expect(blue.similarity, 0.3);
      expect(blue.blend, 0.0);
      expect(blue.reportOnly, isFalse);

      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');
      expect(report.reportOnly, isTrue);
      expect(report.color, 'black');
      expect(report.similarity, 0.01);
      expect(report.blend, 0.0);
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in ColorholdPreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, ColorholdPreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          ColorholdPreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          ColorholdPreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          ColorholdPreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown catalog id throws a stable error code', () {
      expect(
        () => ColorholdPreset.fromId('not_a_preset'),
        throwsCode(colorholdUnknownPreset),
      );
      expect(
        () => ColorholdPreset.fromId('exposure_plus_half'),
        throwsCode(colorholdUnknownPreset),
      );
    });

    test('fromJson rejects a value that is not the catalog contract', () {
      final json = Map<String, dynamic>.from(
        ColorholdPreset.colorholdRed.toJson(),
      );
      json['similarity'] = 0.4;
      expect(() => ColorholdPreset.fromJson(json), throwsCode(colorholdInvalid));
    });
  });

  group('ColorholdRequest', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(colorholdInvalid));
      expect(() => request(height: 0), throwsCode(colorholdInvalid));
      expect(
        () => request(width: colorholdMaxDimension + 1),
        throwsCode(colorholdInvalid),
      );
      expect(
        () => request(height: colorholdMaxDimension + 1),
        throwsCode(colorholdInvalid),
      );
    });

    test('rejects illegal frame rate or duration', () {
      expect(() => request(frameRate: 0), throwsCode(colorholdInvalid));
      expect(() => request(frameRate: 241), throwsCode(colorholdInvalid));
      expect(
        () => request(durationSeconds: 0),
        throwsCode(colorholdInvalid),
      );
      expect(
        () => request(durationSeconds: colorholdMaxDurationSeconds + 1),
        throwsCode(colorholdInvalid),
      );
    });

    test('JSON round-trip preserves optional overrides and key order', () {
      final original = request(
        presetId: null,
        color: 'red',
        similarity: 0.3,
        blend: 0.0,
      );
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, ColorholdRequest.jsonKeys);
      final restored = ColorholdRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('ColorholdPlanner graphs', () {
    test('catalog presets emit the locked full-key colorhold sandwiches', () {
      final red = planner.plan(request(presetId: 'colorhold_red'));
      final blue = planner.plan(request(presetId: 'colorhold_blue'));

      expect(red.filterGraph, colorholdRedGraph);
      expect(blue.filterGraph, colorholdBlueGraph);
      expect(
        red.filterGraph,
        '[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]',
      );
      expect(
        blue.filterGraph,
        '[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]',
      );
      expect(red.color, 'red');
      expect(blue.color, 'blue');
      for (final plan in [red, blue]) {
        expect(plan.ok, isTrue);
        expect(plan.appliedFilter, isTrue);
        expect(plan.reportOnly, isFalse);
        expect(plan.pixelsUnchanged, isFalse);
        expect(plan.filterNames, ['colorhold']);
        expect(plan.similarity, 0.3);
        expect(plan.blend, 0.0);
        expect(filterKeyOrder(plan.filterGraph), lockedColorholdKeys);
        expect(plan.filterGraph.contains('enable='), isFalse);
        expect(plan.filterGraph.contains('format=gbrp'), isTrue);
        expect(plan.filterGraph.contains('format=yuv420p'), isTrue);
        expectNoForbiddenFilters(plan.filterGraph);
        expect(plan.diagnostics.map((item) => item.code), [colorholdApplied]);
      }
    });

    test('report_only emits no filter and echoes color, similarity, blend and size', () {
      final plan = planner.plan(request(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.filterGraph.contains('colorhold'), isFalse);
      expect(plan.color, 'black');
      expect(plan.similarity, 0.01);
      expect(plan.blend, 0.0);
      expect(plan.width, 320);
      expect(plan.height, 180);
      expect(plan.diagnostics.map((item) => item.code), [colorholdReportOnly]);
      expect(plan.diagnostics.first.messageEn, contains('color=black'));
      expect(plan.diagnostics.first.messageEn, contains('similarity=0.01'));
      expect(plan.diagnostics.first.messageEn, contains('blend=0.0'));
      expect(plan.diagnostics.first.messageEn, contains('320x180'));
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in ColorholdPreset.catalog) {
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

    test('graphs never impersonate selectivecolor, eq, hue, vibrance, colorbalance or chromashift', () {
      for (final preset in ColorholdPreset.catalog) {
        final plan = planner.plan(request(presetId: preset.id.id));
        expectNoForbiddenFilters(plan.filterGraph);
        if (plan.appliedFilter) {
          expect(plan.filterGraph.startsWith('[0:v]format=gbrp,colorhold='), isTrue);
          expect(filterKeyOrder(plan.filterGraph), lockedColorholdKeys);
        }
      }
    });

    test('does not invent auto key-color detection or reuse sibling keys', () {
      final plan = planner.plan(request());
      final json = plan.toJson();
      expect(json.containsKey('detectedColor'), isFalse);
      expect(json.containsKey('autoColorhold'), isFalse);
      expect(json.containsKey('meteredColor'), isFalse);
      expect(plan.toCanonicalJsonString().contains('autoColorhold'), isFalse);
      expect(
        plan.diagnostics.any(
          (item) =>
              item.code == colorholdApplied &&
              item.messageEn.contains('no automatic key-color detection was run'),
        ),
        isTrue,
      );
      expect(colorHoldStatePrefix, 'colorHold');
      expect(colorholdWorkbenchPrefix, 'p35-colorhold-');
      expect(colorHoldStatePrefix.startsWith('exposureComp'), isFalse);
      expect(colorHoldStatePrefix.startsWith('chromaShift'), isFalse);
      expect(colorHoldStatePrefix.startsWith('chromaNr'), isFalse);
      expect(colorHoldStatePrefix.startsWith('denoise'), isFalse);
      expect(colorholdWorkbenchPrefix.startsWith('exposureComp'), isFalse);
      expect(colorholdWorkbenchPrefix.startsWith('p34-exposure'), isFalse);
      expect(colorholdWorkbenchPrefix.startsWith('chromaShift'), isFalse);
      expect(colorholdWorkbenchPrefix.startsWith('p33-chromashift'), isFalse);
      expect(colorholdWorkbenchPrefix.startsWith('chromaNr'), isFalse);
      expect(colorholdWorkbenchPrefix.startsWith('p32-chromanr'), isFalse);
      expect(colorholdWorkbenchPrefix.startsWith('denoise'), isFalse);
      expect(colorholdInvalid, isNot(exposureInvalid));
      expect(colorholdUnknownPreset, isNot(exposureUnknownPreset));
      expect(colorholdApplied, isNot(exposureApplied));
      expect(colorholdReportOnly, isNot(exposureReportOnly));
      expect(invalidColorholdSpec, 'invalidColorholdSpec');
      expect(insufficientColorholdSpec, 'insufficientColorholdSpec');
      expect(colorholdInvalidSpec, invalidColorholdSpec);
      expect(colorholdInsufficientSpec, insufficientColorholdSpec);
      expect(colorholdInvalid, isNot(chromashiftInvalid));
      expect(colorholdInvalid, isNot(chromanrInvalid));
      expect(colorholdInvalid, isNot(denoiseInvalid));
      expect(
        plan.diagnostics.every(
          (item) =>
              !item.code.startsWith('EXPOSURE') &&
              !item.code.startsWith('CHROMASHIFT') &&
              !item.code.startsWith('CHROMANR') &&
              !item.code.startsWith('DENOISE') &&
              !item.code.startsWith('exposureComp') &&
              !item.code.startsWith('chromaShift') &&
              !item.code.startsWith('chromaNr'),
        ),
        isTrue,
      );
      expect(plan.errorCode, isNull);
    });

    test('planner is a pure function and does not launch FFmpeg', () {
      final first = planner.plan(request(presetId: 'colorhold_red'));
      final second = planner.plan(request(presetId: 'colorhold_red'));
      expect(first.canonicalHash, second.canonicalHash);
      expect(first.filterGraph, second.filterGraph);
      expect(first.filterGraph, isA<String>());
      expect(first.filterNames, ['colorhold']);
      expect(first.toJson().containsKey('ffmpegPath'), isFalse);
      expect(first.toJson().containsKey('processId'), isFalse);
    });

    test(
      'unknown preset returns invalidColorholdSpec and an empty graph',
      () {
        final plan = planner.plan(request(presetId: 'not_a_preset'));
        expect(plan.ok, isFalse);
        expect(plan.errorCode, invalidColorholdSpec);
        expect(plan.filterGraph, isEmpty);
        expect(plan.filterNames, isEmpty);
        expect(plan.appliedFilter, isFalse);
        expect(plan.pixelsUnchanged, isTrue);
        expect(plan.diagnostics.map((item) => item.code), [
          invalidColorholdSpec,
        ]);
        expectNoForbiddenFilters(plan.filterGraph);
      },
    );

    test(
      'out-of-range or non-finite values return invalidColorholdSpec and an empty graph',
      () {
        final simZero = planner.plan(
          request(presetId: null, color: 'red', similarity: 0),
        );
        final simHigh = planner.plan(
          request(presetId: null, color: 'red', similarity: 1.1),
        );
        final blendHigh = planner.plan(
          request(presetId: 'colorhold_red', blend: 1.1),
        );
        final blendLow = planner.plan(
          request(presetId: null, color: 'red', blend: -0.1),
        );
        final nanSim = planner.plan(
          request(presetId: null, color: 'red', similarity: double.nan),
        );
        final infBlend = planner.plan(
          request(
            presetId: null,
            color: 'red',
            similarity: 0.3,
            blend: double.infinity,
          ),
        );
        final badColor = planner.plan(
          request(presetId: null, color: 'red:evil'),
        );
        for (final plan in [
          simZero,
          simHigh,
          blendHigh,
          blendLow,
          nanSim,
          infBlend,
          badColor,
        ]) {
          expect(plan.ok, isFalse);
          expect(plan.errorCode, invalidColorholdSpec);
          expect(plan.filterGraph, isEmpty);
          expect(plan.appliedFilter, isFalse);
          expect(plan.pixelsUnchanged, isTrue);
          expect(plan.filterGraph.contains('colorhold'), isFalse);
        }
        expect(simZero.similarity, 0);
        expect(simHigh.similarity, 1.1);
        expect(blendHigh.blend, 1.1);
        expect(blendLow.blend, -0.1);
        expect(badColor.color, 'red:evil');
      },
    );

    test('missing key color returns insufficientColorholdSpec', () {
      final plan = planner.plan(request(presetId: null));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, insufficientColorholdSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.reportOnly, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
    });

    test(
      'caller color without preset emits a full sandwich with defaults',
      () {
        final plan = planner.plan(
          request(presetId: null, color: 'red'),
        );
        expect(plan.ok, isTrue);
        expect(plan.appliedFilter, isTrue);
        expect(plan.reportOnly, isFalse);
        expect(plan.color, 'red');
        expect(plan.similarity, 0.01);
        expect(plan.blend, 0.0);
        expect(
          plan.filterGraph,
          '[0:v]format=gbrp,colorhold=color=red:similarity=0.01:blend=0.0,format=yuv420p[vout]',
        );
        expect(filterKeyOrder(plan.filterGraph), lockedColorholdKeys);
      },
    );

    test(
      'legal black/1/1 still emits a sandwich and is not report_only or identity',
      () {
        final plan = planner.plan(
          request(
            presetId: null,
            color: 'black',
            similarity: 1,
            blend: 1,
          ),
        );
        expect(plan.ok, isTrue);
        expect(plan.appliedFilter, isTrue);
        expect(plan.reportOnly, isFalse);
        expect(plan.pixelsUnchanged, isFalse);
        expect(plan.errorCode, isNull);
        expect(
          plan.filterGraph,
          '[0:v]format=gbrp,colorhold=color=black:similarity=1.0:blend=1.0,format=yuv420p[vout]',
        );
        expect(plan.filterGraph.contains('colorhold=color=black'), isTrue);
      },
    );

    test('color=0xFF0000 emits the hex token and keeps locked key order', () {
      final plan = planner.plan(
        request(
          presetId: null,
          color: '0xFF0000',
          similarity: 0.3,
          blend: 0.0,
        ),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]format=gbrp,colorhold=color=0xFF0000:similarity=0.3:blend=0.0,format=yuv420p[vout]',
      );
      expect(filterKeyOrder(plan.filterGraph), lockedColorholdKeys);
    });

    test('formatColorholdNumber keeps a decimal place for locked graphs', () {
      expect(formatColorholdNumber(0.0), '0.0');
      expect(formatColorholdNumber(0.3), '0.3');
      expect(formatColorholdNumber(0.01), '0.01');
      expect(formatColorholdNumber(1.0), '1.0');
    });
  });

  group('ColorholdPlan JSON', () {
    test('round-trip preserves applied and insufficient plans', () {
      final applied = planner.plan(request(presetId: 'colorhold_red'));
      final encoded = jsonEncode(applied.toJson());
      expectJsonKeyOrder(encoded, ColorholdPlan.jsonKeys);
      final restored = ColorholdPlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored.canonicalHash, applied.canonicalHash);
      expect(restored.filterGraph, applied.filterGraph);
      expect(restored.schemaVersionViaJson(), colorholdSchemaVersion);

      final insufficient = planner.plan(request(presetId: null));
      final insufficientRestored = ColorholdPlan.fromJson(
        Map<String, dynamic>.from(
          jsonDecode(jsonEncode(insufficient.toJson())) as Map,
        ),
      );
      expect(insufficientRestored.errorCode, insufficientColorholdSpec);
      expect(insufficientRestored.filterGraph, isEmpty);
      expect(insufficientRestored.canonicalHash, insufficient.canonicalHash);
    });

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.colorhold.v0';
      expect(() => ColorholdPlan.fromJson(json), throwsCode(colorholdInvalid));
    });

    test('parameter bounds stay inside the dart2js-safe FFmpeg ranges', () {
      expect(colorholdMaxSafeInt, (1 << 53) - 1);
      expect(colorholdMaxDimension, 65535);
      expect(colorholdMinSimilarityExclusive, 0);
      expect(colorholdMaxSimilarity, 1);
      expect(colorholdMinBlend, 0);
      expect(colorholdMaxBlend, 1);
      expect(colorholdSchemaVersion, 'studio.colorhold.v1');
      expect(invalidColorholdSpec, 'invalidColorholdSpec');
      expect(colorholdInvalidSpec, invalidColorholdSpec);
      expect(insufficientColorholdSpec, 'insufficientColorholdSpec');
      expect(
        colorholdRedGraph,
        '[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]',
      );
      expect(
        colorholdBlueGraph,
        '[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]',
      );
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'colorhold_red'),
          preset: ColorholdPreset.colorholdBlue,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}

extension on ColorholdPlan {
  String schemaVersionViaJson() => toJson()['schemaVersion'] as String;
}
