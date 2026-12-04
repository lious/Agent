import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryFlipPlanner();

  DeliveryFlipRequest baseRequest({
    String presetId = 'mirror_horizontal',
    String? flipId,
    int width = 640,
    int height = 360,
  }) {
    return DeliveryFlipRequest(
      width: width,
      height: height,
      fps: 30,
      durationMs: 8000,
      presetId: presetId,
      flipId: flipId,
    );
  }

  group('DeliveryFlipPreset catalog', () {
    test('exposes four distinguishable grades with stable ids', () {
      expect(DeliveryFlipPreset.catalog.map((p) => p.id).toList(), [
        'mirror_horizontal',
        'mirror_vertical',
        'mirror_both',
        'report_only',
      ]);
      expect(DeliveryFlipPreset.mirrorHorizontal.emitsFlipGraph, isTrue);
      expect(DeliveryFlipPreset.reportOnly.emitsFlipGraph, isFalse);
      expect(DeliveryFlipPreset.mirrorHorizontal.suppliesFlipDefaults, isTrue);
      expect(DeliveryFlipPreset.reportOnly.suppliesFlipDefaults, isFalse);
      expect(
        DeliveryFlipPreset.mirrorHorizontal.defaultKind,
        DeliveryFlipKind.horizontal,
      );
      expect(
        DeliveryFlipPreset.mirrorVertical.defaultKind,
        DeliveryFlipKind.vertical,
      );
      expect(DeliveryFlipPreset.mirrorBoth.defaultKind, DeliveryFlipKind.both);
      expect(DeliveryFlipPreset.reportOnly.defaultKind, isNull);

      final horizontal = DeliveryFlipConfig.fromPreset(
        DeliveryFlipPreset.mirrorHorizontal,
      );
      final vertical = DeliveryFlipConfig.fromPreset(
        DeliveryFlipPreset.mirrorVertical,
      );
      final both = DeliveryFlipConfig.fromPreset(DeliveryFlipPreset.mirrorBoth);
      expect(horizontal.defaultKind, DeliveryFlipKind.horizontal);
      expect(vertical.defaultKind, DeliveryFlipKind.vertical);
      expect(both.defaultKind, DeliveryFlipKind.both);
      expect(
        horizontal.toCanonicalJsonString(),
        isNot(equals(vertical.toCanonicalJsonString())),
      );
      expect(
        vertical.toCanonicalJsonString(),
        isNot(equals(both.toCanonicalJsonString())),
      );
    });
  });

  group('DeliveryFlipPlanner empty / unusable spec', () {
    test('report_only without a flip returns insufficientFlipSpec '
        'and no graph', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.appliedFlip, isNull);
      expect(plan.insufficientFlipIssue, isNotNull);
      expect(
        plan.insufficientFlipIssue!.code,
        DeliveryFlipIssueCode.insufficientFlipSpec,
      );
      expect(plan.insufficientFlipIssue!.message, contains('EXIF'));
      expect(plan.insufficientFlipIssue!.message, contains('selfie-mirror'));
      expect(plan.filterGraph, isNot(contains('hflip')));
      expect(plan.filterGraph, isNot(contains('vflip')));
      expect(plan.filterGraph, isNot(contains('[vout]')));
    });
  });

  group('DeliveryFlipPlanner filter graphs and unchanged size', () {
    test('mirror_horizontal emits hflip and does not swap size', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      final applied = plan.appliedFlip!;
      expect(applied.kind, DeliveryFlipKind.horizontal);
      expect(applied.hflip, isTrue);
      expect(applied.vflip, isFalse);
      expect(applied.sourceWidth, 640);
      expect(applied.sourceHeight, 360);
      expect(applied.outputWidth, 640);
      expect(applied.outputHeight, 360);
      expect(applied.swapsDimensions, isFalse);
      expect(applied.fromPresetDefaults, isTrue);
      expect(applied.flipFilter, 'hflip');
      expect(plan.filterGraph, '[0:v]hflip,format=yuv420p[vout]');
      expect(plan.filterGraph, isNot(contains('enable=')));
      expect(plan.filterGraph, isNot(contains('passthrough')));
      expect(plan.filterNames, ['hflip', 'format']);
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryFlipIssueCode.flipFromPresetDefaults),
      );
    });

    test('mirror_vertical emits vflip and does not swap size', () {
      final plan = planner.plan(baseRequest(presetId: 'mirror_vertical'));
      expect(plan.ok, isTrue);
      final applied = plan.appliedFlip!;
      expect(applied.kind, DeliveryFlipKind.vertical);
      expect(applied.hflip, isFalse);
      expect(applied.vflip, isTrue);
      expect(applied.outputWidth, 640);
      expect(applied.outputHeight, 360);
      expect(applied.swapsDimensions, isFalse);
      expect(applied.flipFilter, 'vflip');
      expect(plan.filterGraph, '[0:v]vflip,format=yuv420p[vout]');
      expect(plan.filterGraph, isNot(contains('hflip')));
      expect(plan.filterNames, ['vflip', 'format']);
    });

    test('mirror_both locks hflip,vflip order and does not swap size', () {
      final plan = planner.plan(baseRequest(presetId: 'mirror_both'));
      expect(plan.ok, isTrue);
      final applied = plan.appliedFlip!;
      expect(applied.kind, DeliveryFlipKind.both);
      expect(applied.hflip, isTrue);
      expect(applied.vflip, isTrue);
      expect(applied.outputWidth, 640);
      expect(applied.outputHeight, 360);
      expect(applied.swapsDimensions, isFalse);
      expect(applied.flipFilter, 'hflip,vflip');
      expect(plan.filterGraph, '[0:v]hflip,vflip,format=yuv420p[vout]');
      expect(plan.filterNames, ['hflip', 'vflip', 'format']);
      // Locked order: hflip before vflip. The reverse chain is not used.
      expect(plan.filterGraph, isNot(contains('vflip,hflip')));
      expect(applied.flipFilter, isNot(equals('vflip,hflip')));
    });

    test('explicit flipId can override a catalogued preset default', () {
      final plan = planner.plan(
        baseRequest(presetId: 'mirror_horizontal', flipId: 'vertical'),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedFlip!.kind, DeliveryFlipKind.vertical);
      expect(plan.appliedFlip!.fromPresetDefaults, isFalse);
      expect(plan.filterGraph, '[0:v]vflip,format=yuv420p[vout]');
    });

    test(
      'report_only with a legal spec echoes size and keeps an empty graph',
      () {
        final plan = planner.plan(
          baseRequest(presetId: 'report_only', flipId: 'horizontal'),
        );
        expect(plan.ok, isTrue);
        expect(plan.filterGraph, isEmpty);
        expect(plan.filterNames, isEmpty);
        expect(plan.appliedFlip, isNotNull);
        expect(plan.appliedFlip!.kind, DeliveryFlipKind.horizontal);
        expect(plan.appliedFlip!.outputWidth, 640);
        expect(plan.appliedFlip!.outputHeight, 360);
        expect(plan.appliedFlip!.swapsDimensions, isFalse);
        expect(plan.appliedFlip!.flipFilter, 'hflip');
        expect(plan.appliedFlip!.fromPresetDefaults, isFalse);
      },
    );

    test(
      'report_only can echo the both-axes chain summary without a graph',
      () {
        final plan = planner.plan(
          baseRequest(presetId: 'report_only', flipId: 'both'),
        );
        expect(plan.ok, isTrue);
        expect(plan.filterGraph, isEmpty);
        expect(plan.appliedFlip!.outputWidth, 640);
        expect(plan.appliedFlip!.outputHeight, 360);
        expect(plan.appliedFlip!.flipFilter, 'hflip,vflip');
        expect(plan.appliedFlip!.hflip, isTrue);
        expect(plan.appliedFlip!.vflip, isTrue);
      },
    );

    test('portrait sources also keep width and height unswapped', () {
      final plan = planner.plan(baseRequest(width: 360, height: 640));
      expect(plan.ok, isTrue);
      expect(plan.appliedFlip!.outputWidth, 360);
      expect(plan.appliedFlip!.outputHeight, 640);
      expect(plan.appliedFlip!.swapsDimensions, isFalse);
    });
  });

  group('DeliveryFlipPlan determinism and validation', () {
    test('equal requests produce identical plans and canonical JSON', () {
      final a = planner.plan(baseRequest());
      final b = planner.plan(baseRequest());
      expect(a, equals(b));
      expect(a.toCanonicalJsonString(), equals(b.toCanonicalJsonString()));
      expect(a.filterGraph, equals(b.filterGraph));
    });

    test('canonical JSON folds -0.0 and sorts keys', () {
      final request = DeliveryFlipRequest(
        width: 640,
        height: 360,
        fps: -0.0 + 30,
        durationMs: 8000,
        presetId: 'mirror_horizontal',
      );
      final json = request.toCanonicalJsonString();
      expect(json, isNot(contains('-0')));
      expect(json.indexOf('"durationMs"'), lessThan(json.indexOf('"fps"')));
      expect(json.indexOf('"height"'), lessThan(json.indexOf('"width"')));
    });

    test('request rejects unknown presets, kinds, and unsafe ints', () {
      expect(
        () => DeliveryFlipRequest(
          width: 640,
          height: 360,
          fps: 30,
          durationMs: 8000,
          presetId: 'not_a_preset',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryFlipRequest(
          width: 640,
          height: 360,
          fps: 30,
          durationMs: 8000,
          presetId: 'mirror_horizontal',
          flipId: 'exif_auto',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryFlipRequest(
          width: 640,
          height: 360,
          fps: 30,
          durationMs: ((1 << 53) - 1) + 1,
          presetId: 'mirror_horizontal',
        ),
        throwsArgumentError,
      );
    });

    test('plan() does not invent EXIF, auto-detect, or weak substitutes', () {
      final plan = planner.plan(baseRequest(presetId: 'mirror_both'));
      final graph = plan.filterGraph.toLowerCase();
      final json = plan.toCanonicalJsonString().toLowerCase();
      expect(graph, isNot(contains('transpose')));
      expect(graph, isNot(contains('rotate=')));
      expect(graph, isNot(contains('crop=')));
      expect(graph, isNot(contains('cropdetect')));
      expect(graph, isNot(contains('scale=')));
      expect(graph, isNot(contains('pad=')));
      expect(graph, isNot(contains('exif')));
      expect(graph, isNot(contains('enable=')));
      expect(graph, isNot(contains('passthrough')));
      expect(graph, contains('hflip,vflip,format=yuv420p'));
      expect(json, isNot(contains('cropdetect')));
      expect(json, isNot(contains('social_fit')));
      expect(json, isNot(contains('letterbox_crop')));
      expect(json, isNot(contains('delivery_bumpers')));
      expect(json, isNot(contains('delivery_orientation')));
      expect(
        planner
            .plan(baseRequest(presetId: 'mirror_both'))
            .toCanonicalJsonString(),
        plan.toCanonicalJsonString(),
      );
    });

    test('plan JSON round-trips', () {
      final plan = planner.plan(baseRequest(presetId: 'mirror_vertical'));
      final restored = DeliveryFlipPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, plan.filterGraph);
      expect(restored.appliedFlip, plan.appliedFlip);
    });

    test('both-axes plan JSON also round-trips', () {
      final plan = planner.plan(baseRequest(presetId: 'mirror_both'));
      final restored = DeliveryFlipPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, plan.filterGraph);
      expect(restored.appliedFlip!.flipFilter, 'hflip,vflip');
    });

    test('docs: rejected plans never pose as flipped masters', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.insufficientFlipIssue!.message, contains('selfie-mirror'));
      expect(plan.insufficientFlipIssue!.message, contains('EXIF'));
      expect(plan.filterGraph, isEmpty);
      expect(plan.ok, isFalse);
    });

    test('planPreset convenience matches plan() for catalogued grades', () {
      final viaPlan = planner.plan(baseRequest(presetId: 'mirror_both'));
      final viaPreset = planner.planPreset(
        DeliveryFlipPreset.mirrorBoth,
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
      );
      expect(viaPreset, equals(viaPlan));
    });
  });
}
