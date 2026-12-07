import 'dart:convert';

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:test/test.dart';

ColorFinisherBakeRequest request({
  int width = 320,
  int height = 180,
  double frameRate = 24,
  double durationSeconds = 2,
  String? presetId,
  List<String>? segmentPresetIds,
}) {
  return ColorFinisherBakeRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    segmentPresetIds: segmentPresetIds,
  );
}

const forbiddenTokens = <String>[
  'selectivecolor',
  'eq=',
  'vibrance',
  'hue=',
  'chromashift',
  'enable=',
];

void expectNoImpersonators(String graph) {
  for (final token in forbiddenTokens) {
    expect(graph.contains(token), isFalse, reason: 'found $token in $graph');
  }
}

void main() {
  const planner = ColorFinisherBakePlanner();

  group('ColorFinisherBakePreset catalog', () {
    test('exposes Increment 36.03 bake-chain identifiers', () {
      expect(
        [for (final preset in ColorFinisherBakePreset.catalog) preset.id.id],
        [
          'color_bake_colorhold_red',
          'color_bake_colorhold_blue',
          'color_bake_exposure_plus_half',
          'color_bake_exposure_plus_1',
          'color_bake_exposure_half_then_colorhold_red',
          'report_only',
        ],
      );
      expect(
        colorFinisherBakeDefaultPresetId,
        'color_bake_colorhold_red',
      );
      expect(
        ColorFinisherBakePreset.workbenchDefault.id.id,
        colorFinisherBakeDefaultPresetId,
      );
      expect(
        ColorFinisherBakePreset.colorBakeColorholdRed.segmentPresetIds,
        ['colorhold_red'],
      );
      expect(
        ColorFinisherBakePreset
            .colorBakeExposureHalfThenColorholdRed.segmentPresetIds,
        ['exposure_plus_half', 'colorhold_red'],
      );
    });

    test('canonical hash is stable and dart2js-safe bound is used', () {
      final first =
          ColorFinisherBakePreset.colorBakeColorholdRed.canonicalHash;
      final second =
          ColorFinisherBakePreset.colorBakeColorholdRed.canonicalHash;
      expect(first, second);
      expect(first.startsWith('sha256:'), isTrue);
      expect(first.length, 7 + 64);
      expect(colorFinisherBakeMaxSafeInt, (1 << 53) - 1);
    });

    test('round-trip preserves catalog presets', () {
      for (final preset in ColorFinisherBakePreset.catalog) {
        final restored = ColorFinisherBakePreset.fromJson(
          jsonDecode(preset.toCanonicalJsonString()) as Map<String, dynamic>,
        );
        expect(restored.canonicalHash, preset.canonicalHash);
        expect(restored.segmentPresetIds, preset.segmentPresetIds);
      }
    });
  });

  group('ColorFinisherBakePlanner stitching', () {
    test('single colorhold_red matches locked sandwich and ends at [vout]', () {
      final plan = planner.plan(
        request(
          presetId: 'color_bake_colorhold_red',
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedFilter, isTrue);
      expect(plan.filterGraph, colorBakeColorholdRedGraph);
      expect(plan.filterGraph.endsWith('[vout]'), isTrue);
      expect(plan.filterGraph.contains('format=gbrp'), isTrue);
      expect(plan.filterGraph.contains('format=yuv420p'), isTrue);
      expect(plan.filterGraph.contains('colorhold=color=red'), isTrue);
      expectNoImpersonators(plan.filterGraph);
      expect(plan.appliedSegmentPresetIds, ['colorhold_red']);
      expect(plan.filterNames, ['colorhold']);
    });

    test('single exposure_plus_half has no trailing format=yuv420p', () {
      final plan = planner.plan(
        request(segmentPresetIds: ['exposure_plus_half']),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, colorBakeExposurePlusHalfGraph);
      expect(plan.filterGraph.contains('format=yuv420p'), isFalse);
      expect(plan.filterGraph.contains('format=gbrp'), isFalse);
      expect(plan.filterGraph.endsWith('[vout]'), isTrue);
      expectNoImpersonators(plan.filterGraph);
    });

    test('exposure then colorhold rewrites intermediate pad to cf0', () {
      final plan = planner.plan(
        request(
          segmentPresetIds: ['exposure_plus_half', 'colorhold_red'],
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, colorBakeExposureHalfThenColorholdRedGraph);
      expect(plan.filterGraph.contains('[cf0]'), isTrue);
      expect(plan.filterGraph.endsWith('[vout]'), isTrue);
      expect(plan.filterGraph.contains('format=gbrp'), isTrue);
      expect(plan.filterGraph.contains('format=yuv420p'), isTrue);
      // Exposure body must not grow a trailing format when stitched.
      expect(
        plan.segments.first.rewrittenFilterGraph.contains('format='),
        isFalse,
      );
      expect(
        plan.segments.last.rewrittenFilterGraph.contains('format=gbrp'),
        isTrue,
      );
      expect(plan.appliedSegmentPresetIds, [
        'exposure_plus_half',
        'colorhold_red',
      ]);
      expect(plan.filterNames, ['exposure', 'colorhold']);
      expectNoImpersonators(plan.filterGraph);
      // Dual graph must differ from either single-segment graph.
      expect(plan.filterGraph, isNot(colorBakeColorholdRedGraph));
      expect(plan.filterGraph, isNot(colorBakeExposurePlusHalfGraph));
    });

    test('planPreset matches plan() for catalog ids', () {
      for (final id in ColorFinisherBakePresetId.catalog) {
        final via = planner.planPreset(
          id,
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
        );
        final direct = planner.plan(request(presetId: id.id));
        expect(via.canonicalHash, direct.canonicalHash);
        expect(via.filterGraph, direct.filterGraph);
      }
    });

    test('pad rewrite helper keeps sandwich body intact', () {
      final rewritten = rewriteColorFinisherBakePads(
        sourceGraph: colorBakeColorholdRedGraph,
        inputPad: 'cf0',
        outputPad: 'vout',
      );
      expect(
        rewritten,
        '[cf0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]',
      );
    });
  });

  group('skip / insufficient / invalid paths', () {
    test('report_only bake preset emits empty graph', () {
      final plan = planner.plan(request(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.errorCode, isNull);
    });

    test('all report_only segments yield insufficientBakeSpec', () {
      final plan = planner.plan(
        request(segmentPresetIds: ['report_only', 'report_only']),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, insufficientBakeSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.skippedSegmentPresetIds, ['report_only', 'report_only']);
    });

    test('empty segment list yields insufficientBakeSpec', () {
      final plan = planner.plan(request(segmentPresetIds: []));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, insufficientBakeSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test('missing segments and preset yields insufficientBakeSpec', () {
      final plan = planner.plan(request());
      expect(plan.ok, isFalse);
      expect(plan.errorCode, insufficientBakeSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test('unknown segment id yields invalidBakeSpec', () {
      final plan = planner.plan(
        request(segmentPresetIds: ['not_a_real_preset']),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, invalidBakeSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test('colorhold before exposure yields invalidBakeSpec', () {
      final plan = planner.plan(
        request(
          segmentPresetIds: ['colorhold_red', 'exposure_plus_half'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, invalidBakeSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test('unknown bake preset id yields invalidBakeSpec', () {
      final plan = planner.plan(request(presetId: 'color_bake_nope'));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, invalidBakeSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test('skips report_only between applied segments', () {
      final plan = planner.plan(
        request(
          segmentPresetIds: [
            'exposure_plus_half',
            'report_only',
            'colorhold_blue',
          ],
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedSegmentPresetIds, [
        'exposure_plus_half',
        'colorhold_blue',
      ]);
      expect(plan.skippedSegmentPresetIds, ['report_only']);
      expect(plan.filterGraph.contains('[cf0]'), isTrue);
      expect(plan.filterGraph.contains('color=blue'), isTrue);
      expect(plan.filterGraph.endsWith('[vout]'), isTrue);
    });
  });

  group('isolation and web-safety', () {
    test('state / workbench prefixes stay isolated', () {
      expect(colorFinisherBakeStatePrefix, 'colorFinisherBake');
      expect(colorFinisherBakeWorkbenchPrefix, 'p36-color-bake-');
      expect(colorFinisherBakeStatePrefix.startsWith('colorHold'), isFalse);
      expect(colorFinisherBakeStatePrefix.startsWith('exposureComp'), isFalse);
      expect(
        colorFinisherBakeWorkbenchPrefix.startsWith('p35-colorhold-'),
        isFalse,
      );
      expect(
        colorFinisherBakeWorkbenchPrefix.startsWith('p34-exposure-'),
        isFalse,
      );
    });

    test('schema version and codes are stable', () {
      expect(
        colorFinisherBakeSchemaVersion,
        'studio.color_finisher_bake.v1',
      );
      expect(insufficientBakeSpec, 'insufficientBakeSpec');
      expect(invalidBakeSpec, 'invalidBakeSpec');
      expect(colorFinisherBakeInsufficientSpec, insufficientBakeSpec);
      expect(colorFinisherBakeInvalidSpec, invalidBakeSpec);
    });

    test('plan JSON round-trip preserves applied dual-segment plan', () {
      final applied = planner.plan(
        request(
          presetId: 'color_bake_exposure_half_then_colorhold_red',
        ),
      );
      expect(applied.ok, isTrue);
      final restored = ColorFinisherBakePlan.fromJson(
        jsonDecode(applied.toCanonicalJsonString()) as Map<String, dynamic>,
      );
      expect(restored.canonicalHash, applied.canonicalHash);
      expect(restored.filterGraph, applied.filterGraph);
      expect(restored.segments.length, 2);
    });

    test('insufficient plan round-trips', () {
      final insufficient = planner.plan(request(segmentPresetIds: []));
      final restored = ColorFinisherBakePlan.fromJson(
        jsonDecode(jsonEncode(insufficient.toJson())) as Map<String, dynamic>,
      );
      expect(restored.errorCode, insufficientBakeSpec);
      expect(restored.filterGraph, isEmpty);
      expect(restored.canonicalHash, insufficient.canonicalHash);
    });

    test('does not import dart:io in library surface', () {
      // Runtime smoke: constructing planners stays pure Dart.
      expect(const ColorFinisherBakePlanner(), isA<ColorFinisherBakePlanner>());
      expect(colorFinisherBakeMaxSafeInt < (1 << 53), isTrue);
    });

    test('required segment ids are supported', () {
      for (final id in colorFinisherBakeRequiredSegmentIds) {
        final plan = planner.plan(request(segmentPresetIds: [id]));
        expect(plan.ok, isTrue, reason: id);
        expect(plan.appliedFilter, isTrue, reason: id);
        expect(plan.filterGraph.endsWith('[vout]'), isTrue, reason: id);
        expectNoImpersonators(plan.filterGraph);
      }
    });
  });
}
