import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryOrientationPlanner();

  DeliveryOrientationRequest baseRequest({
    String presetId = 'rotate_clock_90',
    String? orientationId,
    DeliveryOrientationPassthrough? passthrough,
    int width = 640,
    int height = 360,
  }) {
    return DeliveryOrientationRequest(
      width: width,
      height: height,
      fps: 30,
      durationMs: 8000,
      presetId: presetId,
      orientationId: orientationId,
      passthrough: passthrough,
    );
  }

  group('DeliveryOrientationPreset catalog', () {
    test('exposes four distinguishable grades with stable ids', () {
      expect(DeliveryOrientationPreset.catalog.map((p) => p.id).toList(), [
        'rotate_clock_90',
        'rotate_cclock_90',
        'rotate_180_via_clock_flip_pair',
        'report_only',
      ]);
      expect(
        DeliveryOrientationPreset.rotateClock90.emitsTransposeGraph,
        isTrue,
      );
      expect(DeliveryOrientationPreset.reportOnly.emitsTransposeGraph, isFalse);
      expect(
        DeliveryOrientationPreset.rotateClock90.suppliesOrientationDefaults,
        isTrue,
      );
      expect(
        DeliveryOrientationPreset.reportOnly.suppliesOrientationDefaults,
        isFalse,
      );
      expect(
        DeliveryOrientationPreset.rotateClock90.defaultKind,
        DeliveryOrientationKind.clock,
      );
      expect(
        DeliveryOrientationPreset.rotateCclock90.defaultKind,
        DeliveryOrientationKind.cclock,
      );
      expect(
        DeliveryOrientationPreset.rotate180ViaClockFlipPair.defaultKind,
        DeliveryOrientationKind.rotate180ViaClockFlipPair,
      );
      expect(DeliveryOrientationPreset.reportOnly.defaultKind, isNull);

      final clock = DeliveryOrientationConfig.fromPreset(
        DeliveryOrientationPreset.rotateClock90,
      );
      final cclock = DeliveryOrientationConfig.fromPreset(
        DeliveryOrientationPreset.rotateCclock90,
      );
      final rotate180 = DeliveryOrientationConfig.fromPreset(
        DeliveryOrientationPreset.rotate180ViaClockFlipPair,
      );
      expect(clock.defaultKind, DeliveryOrientationKind.clock);
      expect(cclock.defaultKind, DeliveryOrientationKind.cclock);
      expect(
        rotate180.defaultKind,
        DeliveryOrientationKind.rotate180ViaClockFlipPair,
      );
      expect(
        clock.toCanonicalJsonString(),
        isNot(equals(cclock.toCanonicalJsonString())),
      );
      expect(
        cclock.toCanonicalJsonString(),
        isNot(equals(rotate180.toCanonicalJsonString())),
      );
    });
  });

  group('DeliveryOrientationPlanner empty / unusable spec', () {
    test('report_only without an orientation returns '
        'insufficientOrientationSpec and no graph', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.appliedOrientation, isNull);
      expect(plan.insufficientOrientationIssue, isNotNull);
      expect(
        plan.insufficientOrientationIssue!.code,
        DeliveryOrientationIssueCode.insufficientOrientationSpec,
      );
      expect(plan.insufficientOrientationIssue!.message, contains('EXIF'));
      expect(plan.filterGraph, isNot(contains('transpose')));
      expect(plan.filterGraph, isNot(contains('[vout]')));
    });
  });

  group('DeliveryOrientationPlanner transpose graphs and size swap', () {
    test('rotate_clock_90 emits dir=clock and swaps width/height', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      final applied = plan.appliedOrientation!;
      expect(applied.kind, DeliveryOrientationKind.clock);
      expect(applied.dirs, [DeliveryOrientationDir.clock]);
      expect(applied.sourceWidth, 640);
      expect(applied.sourceHeight, 360);
      expect(applied.outputWidth, 360);
      expect(applied.outputHeight, 640);
      expect(applied.swapsDimensions, isTrue);
      expect(applied.fromPresetDefaults, isTrue);
      expect(applied.transposeFilter, 'transpose=dir=clock');
      expect(plan.filterGraph, startsWith('[0:v]transpose=dir=clock'));
      expect(plan.filterGraph, endsWith('format=yuv420p[vout]'));
      expect(plan.filterGraph, isNot(contains('passthrough')));
      expect(plan.filterNames, ['transpose', 'format']);
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryOrientationIssueCode.orientationFromPresetDefaults),
      );
    });

    test('rotate_cclock_90 emits dir=cclock and swaps width/height', () {
      final plan = planner.plan(baseRequest(presetId: 'rotate_cclock_90'));
      expect(plan.ok, isTrue);
      final applied = plan.appliedOrientation!;
      expect(applied.kind, DeliveryOrientationKind.cclock);
      expect(applied.dirs, [DeliveryOrientationDir.cclock]);
      expect(applied.outputWidth, 360);
      expect(applied.outputHeight, 640);
      expect(applied.swapsDimensions, isTrue);
      expect(applied.transposeFilter, 'transpose=dir=cclock');
      expect(plan.filterGraph, contains('transpose=dir=cclock'));
      expect(plan.filterGraph, isNot(contains('transpose=dir=clock,')));
    });

    test('clock_flip and cclock_flip also swap width and height', () {
      final clockFlip = planner.plan(
        baseRequest(presetId: 'rotate_clock_90', orientationId: 'clock_flip'),
      );
      expect(clockFlip.ok, isTrue);
      expect(clockFlip.appliedOrientation!.outputWidth, 360);
      expect(clockFlip.appliedOrientation!.outputHeight, 640);
      expect(clockFlip.appliedOrientation!.swapsDimensions, isTrue);
      expect(clockFlip.appliedOrientation!.dirs, [
        DeliveryOrientationDir.clockFlip,
      ]);
      expect(clockFlip.filterGraph, contains('transpose=dir=clock_flip'));

      final cclockFlip = planner.plan(
        baseRequest(presetId: 'rotate_cclock_90', orientationId: 'cclock_flip'),
      );
      expect(cclockFlip.ok, isTrue);
      expect(cclockFlip.appliedOrientation!.outputWidth, 360);
      expect(cclockFlip.appliedOrientation!.outputHeight, 640);
      expect(cclockFlip.filterGraph, contains('transpose=dir=cclock_flip'));
    });

    test('rotate_180_via_clock_flip_pair chains two clock transposes '
        'and restores source size', () {
      final plan = planner.plan(
        baseRequest(presetId: 'rotate_180_via_clock_flip_pair'),
      );
      expect(plan.ok, isTrue);
      final applied = plan.appliedOrientation!;
      expect(applied.kind, DeliveryOrientationKind.rotate180ViaClockFlipPair);
      expect(applied.dirs, [
        DeliveryOrientationDir.clock,
        DeliveryOrientationDir.clock,
      ]);
      expect(applied.outputWidth, 640);
      expect(applied.outputHeight, 360);
      expect(applied.swapsDimensions, isFalse);
      expect(
        applied.transposeFilter,
        'transpose=dir=clock,transpose=dir=clock',
      );
      expect(
        plan.filterGraph,
        '[0:v]transpose=dir=clock,transpose=dir=clock,'
        'format=yuv420p[vout]',
      );
      expect(plan.filterNames, ['transpose', 'transpose', 'format']);
      // A clock_flip pair would be a no-op; this chain must not use it.
      expect(plan.filterGraph, isNot(contains('clock_flip')));
      expect(plan.filterGraph, isNot(contains('rotate=')));
    });

    test(
      'report_only with a legal spec echoes size and keeps an empty graph',
      () {
        final plan = planner.plan(
          baseRequest(presetId: 'report_only', orientationId: 'clock'),
        );
        expect(plan.ok, isTrue);
        expect(plan.filterGraph, isEmpty);
        expect(plan.filterNames, isEmpty);
        expect(plan.appliedOrientation, isNotNull);
        expect(plan.appliedOrientation!.kind, DeliveryOrientationKind.clock);
        expect(plan.appliedOrientation!.outputWidth, 360);
        expect(plan.appliedOrientation!.outputHeight, 640);
        expect(plan.appliedOrientation!.transposeFilter, 'transpose=dir=clock');
        expect(plan.appliedOrientation!.fromPresetDefaults, isFalse);
      },
    );

    test('report_only can echo the 180° chain summary without a graph', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          orientationId: 'rotate_180_via_clock_flip_pair',
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedOrientation!.outputWidth, 640);
      expect(plan.appliedOrientation!.outputHeight, 360);
      expect(
        plan.appliedOrientation!.transposeFilter,
        'transpose=dir=clock,transpose=dir=clock',
      );
    });
  });

  group('DeliveryOrientationPlanner passthrough', () {
    test('passthrough is emitted only when the caller requests it', () {
      final implicit = planner.plan(baseRequest());
      expect(implicit.filterGraph, isNot(contains('passthrough')));
      expect(implicit.appliedOrientation!.passthrough, isNull);

      final explicit = planner.plan(
        baseRequest(passthrough: DeliveryOrientationPassthrough.portrait),
      );
      expect(explicit.ok, isTrue);
      expect(
        explicit.filterGraph,
        contains('transpose=dir=clock:passthrough=portrait'),
      );
      expect(explicit.filterGraph, isNot(contains('passthrough=none')));
      expect(
        explicit.appliedOrientation!.passthrough,
        DeliveryOrientationPassthrough.portrait,
      );
      // 640x360 is landscape, so portrait passthrough still applies
      // and still swaps.
      expect(explicit.appliedOrientation!.passthroughWouldSkip, isFalse);
      expect(explicit.appliedOrientation!.outputWidth, 360);
      expect(explicit.appliedOrientation!.outputHeight, 640);
    });

    test('landscape passthrough on a landscape source would skip and '
        'keeps source size', () {
      final plan = planner.plan(
        baseRequest(passthrough: DeliveryOrientationPassthrough.landscape),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        contains('transpose=dir=clock:passthrough=landscape'),
      );
      expect(plan.appliedOrientation!.passthroughWouldSkip, isTrue);
      expect(plan.appliedOrientation!.swapsDimensions, isFalse);
      expect(plan.appliedOrientation!.outputWidth, 640);
      expect(plan.appliedOrientation!.outputHeight, 360);
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryOrientationIssueCode.passthroughWouldSkip),
      );
    });

    test('passthrough is ignored on the documented 180° chain', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'rotate_180_via_clock_flip_pair',
          passthrough: DeliveryOrientationPassthrough.landscape,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isNot(contains('passthrough')));
      expect(
        plan.filterGraph,
        contains('transpose=dir=clock,transpose=dir=clock'),
      );
      expect(plan.appliedOrientation!.passthrough, isNull);
      expect(plan.appliedOrientation!.passthroughWouldSkip, isFalse);
      expect(plan.appliedOrientation!.outputWidth, 640);
      expect(plan.appliedOrientation!.outputHeight, 360);
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryOrientationIssueCode.passthroughIgnoredFor180),
      );
    });
  });

  group('DeliveryOrientationPlan determinism and validation', () {
    test('equal requests produce identical plans and canonical JSON', () {
      final a = planner.plan(baseRequest());
      final b = planner.plan(baseRequest());
      expect(a, equals(b));
      expect(a.toCanonicalJsonString(), equals(b.toCanonicalJsonString()));
      expect(a.filterGraph, equals(b.filterGraph));
    });

    test('canonical JSON folds -0.0 and sorts keys', () {
      final request = DeliveryOrientationRequest(
        width: 640,
        height: 360,
        fps: -0.0 + 30,
        durationMs: 8000,
        presetId: 'rotate_clock_90',
      );
      final json = request.toCanonicalJsonString();
      expect(json, isNot(contains('-0')));
      expect(json.indexOf('"durationMs"'), lessThan(json.indexOf('"fps"')));
      expect(json.indexOf('"height"'), lessThan(json.indexOf('"width"')));
    });

    test('request rejects unknown presets, kinds, and unsafe ints', () {
      expect(
        () => DeliveryOrientationRequest(
          width: 640,
          height: 360,
          fps: 30,
          durationMs: 8000,
          presetId: 'not_a_preset',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryOrientationRequest(
          width: 640,
          height: 360,
          fps: 30,
          durationMs: 8000,
          presetId: 'rotate_clock_90',
          orientationId: 'exif_auto',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryOrientationRequest(
          width: 640,
          height: 360,
          fps: 30,
          durationMs: ((1 << 53) - 1) + 1,
          presetId: 'rotate_clock_90',
        ),
        throwsArgumentError,
      );
    });

    test('plan() does not invent EXIF, auto-detect, or weak substitutes', () {
      final plan = planner.plan(baseRequest());
      final graph = plan.filterGraph.toLowerCase();
      final json = plan.toCanonicalJsonString().toLowerCase();
      expect(graph, isNot(contains('rotate=')));
      expect(graph, isNot(contains('crop=')));
      expect(graph, isNot(contains('cropdetect')));
      expect(graph, isNot(contains('scale=')));
      expect(graph, isNot(contains('pad=')));
      expect(graph, isNot(contains('exif')));
      expect(graph, contains('transpose=dir=clock'));
      expect(json, isNot(contains('cropdetect')));
      expect(json, isNot(contains('social_fit')));
      expect(json, isNot(contains('letterbox_crop')));
      expect(json, isNot(contains('delivery_bumpers')));
      expect(
        planner.plan(baseRequest()).toCanonicalJsonString(),
        plan.toCanonicalJsonString(),
      );
    });

    test('plan JSON round-trips', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'rotate_cclock_90',
          passthrough: DeliveryOrientationPassthrough.portrait,
        ),
      );
      final restored = DeliveryOrientationPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, plan.filterGraph);
      expect(restored.appliedOrientation, plan.appliedOrientation);
    });

    test('180° plan JSON also round-trips', () {
      final plan = planner.plan(
        baseRequest(presetId: 'rotate_180_via_clock_flip_pair'),
      );
      final restored = DeliveryOrientationPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, plan.filterGraph);
    });

    test('docs: rejected plans never pose as corrected masters', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(
        plan.insufficientOrientationIssue!.message,
        contains('landscape / portrait'),
      );
      expect(plan.insufficientOrientationIssue!.message, contains('EXIF'));
      expect(plan.filterGraph, isEmpty);
      expect(plan.ok, isFalse);
    });
  });
}
