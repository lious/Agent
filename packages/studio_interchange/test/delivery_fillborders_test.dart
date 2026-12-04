import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryFillbordersPlanner();

  DeliveryFillbordersRequest baseRequest({
    String presetId = 'fill_smear',
    int? left = 8,
    int? right = 8,
    int? top = 8,
    int? bottom = 8,
    String? modeId,
    int width = 320,
    int height = 180,
    double fps = 24,
    int durationMs = 2000,
  }) {
    return DeliveryFillbordersRequest(
      width: width,
      height: height,
      fps: fps,
      durationMs: durationMs,
      presetId: presetId,
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      modeId: modeId,
    );
  }

  const bannedTokens = <String>[
    'enable=',
    'crop=',
    'letterbox_crop',
    'delogo',
    'pad=',
    'boxblur',
    'geq',
    'drawbox',
    'cover_rect',
    'privacyblur',
    'mode=wrap',
    'mode=fade',
    'mode=reflect',
    'mode=margins',
  ];

  void expectNoBannedTokens(String graph) {
    final lower = graph.toLowerCase();
    for (final token in bannedTokens) {
      expect(lower, isNot(contains(token)));
    }
  }

  group('DeliveryFillbordersPreset catalog', () {
    test('exposes four distinguishable grades with documented defaults', () {
      expect(DeliveryFillbordersPreset.catalog.map((p) => p.id).toList(), [
        'fill_smear',
        'fill_mirror',
        'fill_fixed_black',
        'report_only',
      ]);
      expect(DeliveryFillbordersPreset.fillSmear.emitsFillbordersGraph, isTrue);
      expect(
        DeliveryFillbordersPreset.reportOnly.emitsFillbordersGraph,
        isFalse,
      );
      expect(
        DeliveryFillbordersPreset.fillSmear.suppliesFillbordersDefaults,
        isTrue,
      );
      expect(
        DeliveryFillbordersPreset.reportOnly.suppliesFillbordersDefaults,
        isFalse,
      );

      final smear = DeliveryFillbordersConfig.fromPreset(
        DeliveryFillbordersPreset.fillSmear,
      );
      final mirror = DeliveryFillbordersConfig.fromPreset(
        DeliveryFillbordersPreset.fillMirror,
      );
      final fixed = DeliveryFillbordersConfig.fromPreset(
        DeliveryFillbordersPreset.fillFixedBlack,
      );
      final report = DeliveryFillbordersConfig.fromPreset(
        DeliveryFillbordersPreset.reportOnly,
      );

      // Fixture matches Phase 32 plan §2 / 32.02 E2E board.
      expect(smear.defaultLeft, 8);
      expect(smear.defaultRight, 8);
      expect(smear.defaultTop, 8);
      expect(smear.defaultBottom, 8);
      expect(smear.mode, DeliveryFillbordersMode.smear);
      expect(smear.color, isNull);
      expect(mirror.defaultLeft, 8);
      expect(mirror.mode, DeliveryFillbordersMode.mirror);
      expect(mirror.color, isNull);
      expect(fixed.defaultLeft, 8);
      expect(fixed.mode, DeliveryFillbordersMode.fixed);
      expect(fixed.color, 'black');
      expect(report.defaultLeft, isNull);
      expect(report.defaultRight, isNull);
      expect(report.defaultTop, isNull);
      expect(report.defaultBottom, isNull);
      expect(report.mode, isNull);
      expect(report.color, isNull);

      expect(
        smear.toCanonicalJsonString(),
        isNot(equals(mirror.toCanonicalJsonString())),
      );
      expect(
        mirror.toCanonicalJsonString(),
        isNot(equals(fixed.toCanonicalJsonString())),
      );
      expect(
        fixed.toCanonicalJsonString(),
        isNot(equals(report.toCanonicalJsonString())),
      );
    });
  });

  group('DeliveryFillbordersPlanner empty / unusable spec', () {
    test('report_only without widths returns '
        'insufficientFillbordersSpec and no graph', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          left: null,
          right: null,
          top: null,
          bottom: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNull);
      expect(plan.insufficientFillbordersIssue, isNotNull);
      expect(
        plan.insufficientFillbordersIssue!.code,
        DeliveryFillbordersIssueCode.insufficientFillbordersSpec,
      );
      expect(
        plan.insufficientFillbordersIssue!.message,
        contains('analyze frames'),
      );
      expect(plan.filterGraph, isNot(contains('fillborders')));
      expect(plan.filterGraph, isNot(contains('[vout]')));
      expectNoBannedTokens(plan.filterGraph);
    });

    test('report_only with a partial border is still insufficient', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          left: 8,
          right: 8,
          top: 8,
          bottom: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientFillbordersIssue!.code,
        DeliveryFillbordersIssueCode.insufficientFillbordersSpec,
      );
    });

    test('apply preset with a partial border is insufficient', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'fill_smear',
          left: 8,
          right: null,
          top: 8,
          bottom: 8,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientFillbordersIssue!.code,
        DeliveryFillbordersIssueCode.insufficientFillbordersSpec,
      );
    });

    test('all-zero widths are insufficient and never emit a bare filter', () {
      final plan = planner.plan(
        baseRequest(left: 0, right: 0, top: 0, bottom: 0),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientFillbordersIssue!.code,
        DeliveryFillbordersIssueCode.insufficientFillbordersSpec,
      );
      expect(plan.filterGraph, isNot(contains('fillborders')));
      expect(plan.insufficientFillbordersIssue!.message, contains('zero'));
    });

    test('report_only must not invent fixture widths', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          left: null,
          right: null,
          top: null,
          bottom: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.applied, isNull);
      expect(plan.filterGraph, isEmpty);
      expect(
        plan.issues.map((i) => i.code),
        isNot(
          contains(DeliveryFillbordersIssueCode.fillbordersFromPresetDefaults),
        ),
      );
    });
  });

  group('DeliveryFillbordersPlanner invalid spec', () {
    test('negative sides are invalidFillbordersSpec', () {
      for (final request in [
        baseRequest(left: -1, right: 8, top: 8, bottom: 8),
        baseRequest(left: 8, right: -1, top: 8, bottom: 8),
        baseRequest(left: 8, right: 8, top: -8, bottom: 8),
        baseRequest(left: 8, right: 8, top: 8, bottom: -1),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidFillbordersIssue!.code,
          DeliveryFillbordersIssueCode.invalidFillbordersSpec,
        );
        expect(plan.filterGraph, isNot(contains('fillborders')));
        expect(plan.insufficientFillbordersIssue, isNull);
      }
    });

    test('left+right >= width is invalidFillbordersSpec', () {
      final equal = planner.plan(
        baseRequest(left: 160, right: 160, top: 8, bottom: 8),
      );
      expect(equal.ok, isFalse);
      expect(equal.filterGraph, isEmpty);
      expect(
        equal.invalidFillbordersIssue!.code,
        DeliveryFillbordersIssueCode.invalidFillbordersSpec,
      );
      expect(equal.invalidFillbordersIssue!.message, contains('width'));

      final overflow = planner.plan(
        baseRequest(left: 161, right: 161, top: 8, bottom: 8),
      );
      expect(overflow.ok, isFalse);
      expect(overflow.filterGraph, isEmpty);
      expect(
        overflow.invalidFillbordersIssue!.code,
        DeliveryFillbordersIssueCode.invalidFillbordersSpec,
      );
    });

    test('top+bottom >= height is invalidFillbordersSpec', () {
      final equal = planner.plan(
        baseRequest(left: 8, right: 8, top: 90, bottom: 90),
      );
      expect(equal.ok, isFalse);
      expect(equal.filterGraph, isEmpty);
      expect(
        equal.invalidFillbordersIssue!.code,
        DeliveryFillbordersIssueCode.invalidFillbordersSpec,
      );
      expect(equal.invalidFillbordersIssue!.message, contains('height'));
    });

    test('fixture defaults on a frame too small are invalid, not clamped', () {
      final plan = planner.plan(
        baseRequest(
          width: 16,
          height: 16,
          left: null,
          right: null,
          top: null,
          bottom: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(
        plan.invalidFillbordersIssue!.code,
        DeliveryFillbordersIssueCode.invalidFillbordersSpec,
      );
    });
  });

  group('DeliveryFillbordersPlanner filter graphs', () {
    test('fill_smear emits the locked long-name graph', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      final applied = plan.applied!;
      expect(
        applied.sides,
        DeliveryFillbordersSides(left: 8, right: 8, top: 8, bottom: 8),
      );
      expect(applied.left, 8);
      expect(applied.right, 8);
      expect(applied.top, 8);
      expect(applied.bottom, 8);
      expect(applied.mode, DeliveryFillbordersMode.smear);
      expect(applied.color, isNull);
      expect(applied.fromPresetDefaults, isFalse);
      expect(applied.sourceWidth, 320);
      expect(applied.sourceHeight, 180);
      expect(applied.outputWidth, 320);
      expect(applied.outputHeight, 180);
      expect(
        applied.fillbordersFilter,
        'fillborders=left=8:right=8:top=8:bottom=8:mode=smear',
      );
      expect(
        plan.filterGraph,
        '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=smear,'
        'format=yuv420p[vout]',
      );
      expect(plan.filterNames, ['fillborders', 'format']);
      expectNoBannedTokens(plan.filterGraph);
    });

    test('fill_mirror emits the locked mirror graph', () {
      final plan = planner.plan(baseRequest(presetId: 'fill_mirror'));
      expect(plan.ok, isTrue);
      expect(plan.applied!.mode, DeliveryFillbordersMode.mirror);
      expect(plan.applied!.color, isNull);
      expect(
        plan.filterGraph,
        '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=mirror,'
        'format=yuv420p[vout]',
      );
      expectNoBannedTokens(plan.filterGraph);
    });

    test('fill_fixed_black writes mode=fixed and explicit color=black', () {
      final plan = planner.plan(baseRequest(presetId: 'fill_fixed_black'));
      expect(plan.ok, isTrue);
      expect(plan.applied!.mode, DeliveryFillbordersMode.fixed);
      expect(plan.applied!.color, 'black');
      expect(
        plan.applied!.fillbordersFilter,
        'fillborders=left=8:right=8:top=8:bottom=8:mode=fixed:color=black',
      );
      expect(
        plan.filterGraph,
        '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=fixed:'
        'color=black,format=yuv420p[vout]',
      );
      expect(plan.filterGraph, contains('color=black'));
      expectNoBannedTokens(plan.filterGraph);
    });

    test('omitted sides use the documented fixture default 8,8,8,8', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'fill_smear',
          left: null,
          right: null,
          top: null,
          bottom: null,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.applied!.fromPresetDefaults, isTrue);
      expect(
        plan.applied!.sides,
        DeliveryFillbordersSides(left: 8, right: 8, top: 8, bottom: 8),
      );
      expect(
        plan.filterGraph,
        '[0:v]fillborders=left=8:right=8:top=8:bottom=8:mode=smear,'
        'format=yuv420p[vout]',
      );
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryFillbordersIssueCode.fillbordersFromPresetDefaults),
      );
    });

    test('a single zero side is legal when the others leave an interior', () {
      final plan = planner.plan(
        baseRequest(left: 8, right: 0, top: 0, bottom: 0),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]fillborders=left=8:right=0:top=0:bottom=0:mode=smear,'
        'format=yuv420p[vout]',
      );
    });

    test('report_only with a legal border echoes size and keeps '
        'an empty graph', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNotNull);
      expect(
        plan.applied!.sides,
        DeliveryFillbordersSides(left: 8, right: 8, top: 8, bottom: 8),
      );
      expect(plan.applied!.outputWidth, 320);
      expect(plan.applied!.outputHeight, 180);
      expect(plan.applied!.fromPresetDefaults, isFalse);
      expect(plan.applied!.mode, isNull);
      expect(plan.applied!.fillbordersFilter, isEmpty);
      expect(plan.filterGraph, isNot(contains('fillborders')));
      expectNoBannedTokens(plan.filterGraph);
    });

    test('report_only with an explicit mode still does not emit a graph', () {
      final plan = planner.plan(
        baseRequest(presetId: 'report_only', modeId: 'smear'),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied!.mode, DeliveryFillbordersMode.smear);
      expect(
        plan.applied!.fillbordersFilter,
        'fillborders=left=8:right=8:top=8:bottom=8:mode=smear',
      );
    });
  });

  group('DeliveryFillbordersPlan determinism and validation', () {
    test('equal requests produce identical plans and canonical JSON', () {
      final a = planner.plan(baseRequest());
      final b = planner.plan(baseRequest());
      expect(a, equals(b));
      expect(a.toCanonicalJsonString(), equals(b.toCanonicalJsonString()));
      expect(a.filterGraph, equals(b.filterGraph));
    });

    test('canonical JSON folds -0.0 and sorts keys', () {
      final request = DeliveryFillbordersRequest(
        width: 320,
        height: 180,
        fps: -0.0 + 24,
        durationMs: 2000,
        presetId: 'fill_smear',
        left: 8,
        right: 8,
        top: 8,
        bottom: 8,
      );
      final json = request.toCanonicalJsonString();
      expect(json, isNot(contains('-0')));
      expect(json.indexOf('"bottom"'), lessThan(json.indexOf('"durationMs"')));
      expect(json.indexOf('"durationMs"'), lessThan(json.indexOf('"fps"')));
      expect(json.indexOf('"fps"'), lessThan(json.indexOf('"height"')));
      expect(
        json.indexOf('"left"'),
        lessThan(json.indexOf('"outputPixelFormat"')),
      );
      expect(json.indexOf('"presetId"'), lessThan(json.indexOf('"right"')));
      expect(json.indexOf('"top"'), lessThan(json.indexOf('"width"')));
    });

    test('request rejects unknown presets, modes, and unsafe ints', () {
      expect(
        () => DeliveryFillbordersRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: 2000,
          presetId: 'not_a_preset',
          left: 8,
          right: 8,
          top: 8,
          bottom: 8,
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryFillbordersRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: 2000,
          presetId: 'fill_smear',
          modeId: 'wrap',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryFillbordersRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: ((1 << 53) - 1) + 1,
          presetId: 'fill_smear',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryFillbordersRequest(
          width: 320,
          height: 180,
          fps: double.nan,
          durationMs: 2000,
          presetId: 'fill_smear',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryFillbordersRequest(
          width: 320,
          height: 180,
          fps: double.infinity,
          durationMs: 2000,
          presetId: 'fill_smear',
        ),
        throwsArgumentError,
      );
    });

    test('plan() does not invent detection or weak substitutes', () {
      final plan = planner.plan(baseRequest());
      final graph = plan.filterGraph.toLowerCase();
      final json = plan.toCanonicalJsonString().toLowerCase();
      expectNoBannedTokens(plan.filterGraph);
      expect(
        graph,
        contains('fillborders=left=8:right=8:top=8:bottom=8:mode=smear'),
      );
      expect(json, isNot(contains('cover_rect')));
      expect(json, isNot(contains('privacyblur')));
      expect(json, isNot(contains('letterboxcrop')));
      expect(json, isNot(contains('deliverydelogo')));
      expect(json, isNot(contains('enable=')));
      expect(
        planner.plan(baseRequest()).toCanonicalJsonString(),
        plan.toCanonicalJsonString(),
      );
    });

    test('plan JSON round-trips', () {
      final plan = planner.plan(baseRequest(presetId: 'fill_fixed_black'));
      final restored = DeliveryFillbordersPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, plan.filterGraph);
      expect(restored.applied, plan.applied);
    });

    test('report_only plan JSON also round-trips', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      final restored = DeliveryFillbordersPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, isEmpty);
      expect(restored.applied!.outputWidth, 320);
      expect(restored.applied!.outputHeight, 180);
      expect(restored.applied!.sides.left, 8);
    });

    test('docs: rejected plans never pose as filled masters', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          left: null,
          right: null,
          top: null,
          bottom: null,
        ),
      );
      expect(
        plan.insufficientFillbordersIssue!.message,
        contains('analyze frames'),
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.ok, isFalse);
    });

    test('planPreset convenience matches plan() for catalogued grades', () {
      final viaPlan = planner.plan(baseRequest(presetId: 'fill_mirror'));
      final viaPreset = planner.planPreset(
        DeliveryFillbordersPreset.fillMirror,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        left: 8,
        right: 8,
        top: 8,
        bottom: 8,
      );
      expect(viaPreset, equals(viaPlan));
    });
  });
}
