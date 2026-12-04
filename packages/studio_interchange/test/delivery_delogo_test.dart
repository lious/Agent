import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryDelogoPlanner();

  DeliveryDelogoRequest baseRequest({
    String presetId = 'delogo_exact',
    int? x = 20,
    int? y = 20,
    int? w = 40,
    int? h = 24,
    int width = 320,
    int height = 180,
    double fps = 24,
    int durationMs = 2000,
  }) {
    return DeliveryDelogoRequest(
      width: width,
      height: height,
      fps: fps,
      durationMs: durationMs,
      presetId: presetId,
      x: x,
      y: y,
      w: w,
      h: h,
    );
  }

  const bannedTokens = <String>[
    'show=1',
    'enable=',
    'cover_rect',
    'boxblur',
    'geq',
    'drawbox',
    'fillborders',
    'privacyblur',
  ];

  void expectNoBannedTokens(String graph) {
    final lower = graph.toLowerCase();
    for (final token in bannedTokens) {
      expect(lower, isNot(contains(token)));
    }
  }

  group('DeliveryDelogoPreset catalog', () {
    test('exposes four distinguishable grades with documented defaults', () {
      expect(DeliveryDelogoPreset.catalog.map((p) => p.id).toList(), [
        'delogo_exact',
        'delogo_padded_2',
        'delogo_padded_4',
        'report_only',
      ]);
      expect(DeliveryDelogoPreset.delogoExact.emitsDelogoGraph, isTrue);
      expect(DeliveryDelogoPreset.reportOnly.emitsDelogoGraph, isFalse);
      expect(DeliveryDelogoPreset.delogoExact.suppliesDelogoDefaults, isTrue);
      expect(DeliveryDelogoPreset.reportOnly.suppliesDelogoDefaults, isFalse);

      final exact = DeliveryDelogoConfig.fromPreset(
        DeliveryDelogoPreset.delogoExact,
      );
      final padded2 = DeliveryDelogoConfig.fromPreset(
        DeliveryDelogoPreset.delogoPadded2,
      );
      final padded4 = DeliveryDelogoConfig.fromPreset(
        DeliveryDelogoPreset.delogoPadded4,
      );
      final report = DeliveryDelogoConfig.fromPreset(
        DeliveryDelogoPreset.reportOnly,
      );

      // Fixture matches Phase 31 plan §2 / 31.02 E2E board.
      expect(exact.defaultX, 20);
      expect(exact.defaultY, 20);
      expect(exact.defaultW, 40);
      expect(exact.defaultH, 24);
      expect(exact.padPx, 0);
      expect(padded2.defaultX, 20);
      expect(padded2.padPx, 2);
      expect(padded4.defaultX, 20);
      expect(padded4.padPx, 4);
      expect(padded4.padPx, greaterThan(padded2.padPx));
      expect(padded2.padPx, greaterThan(exact.padPx));
      expect(report.defaultX, isNull);
      expect(report.defaultY, isNull);
      expect(report.defaultW, isNull);
      expect(report.defaultH, isNull);
      expect(report.padPx, 0);

      expect(
        exact.toCanonicalJsonString(),
        isNot(equals(padded2.toCanonicalJsonString())),
      );
      expect(
        padded2.toCanonicalJsonString(),
        isNot(equals(padded4.toCanonicalJsonString())),
      );
    });
  });

  group('DeliveryDelogoPlanner empty / unusable spec', () {
    test('report_only without a rectangle returns '
        'insufficientDelogoSpec and no graph', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          x: null,
          y: null,
          w: null,
          h: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNull);
      expect(plan.insufficientDelogoIssue, isNotNull);
      expect(
        plan.insufficientDelogoIssue!.code,
        DeliveryDelogoIssueCode.insufficientDelogoSpec,
      );
      expect(plan.insufficientDelogoIssue!.message, contains('analyze frames'));
      expect(plan.filterGraph, isNot(contains('delogo')));
      expect(plan.filterGraph, isNot(contains('[vout]')));
      expectNoBannedTokens(plan.filterGraph);
    });

    test('report_only with a partial rectangle is still insufficient', () {
      final plan = planner.plan(
        baseRequest(presetId: 'report_only', x: 20, y: 20, w: 40, h: null),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientDelogoIssue!.code,
        DeliveryDelogoIssueCode.insufficientDelogoSpec,
      );
    });

    test('apply preset with a partial rectangle is insufficient', () {
      final plan = planner.plan(
        baseRequest(presetId: 'delogo_exact', x: 20, y: null, w: 40, h: 24),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientDelogoIssue!.code,
        DeliveryDelogoIssueCode.insufficientDelogoSpec,
      );
    });

    test('negative and zero rectangles are rejected before emit', () {
      for (final request in [
        baseRequest(x: -1, y: 20, w: 40, h: 24),
        baseRequest(x: 20, y: -1, w: 40, h: 24),
        baseRequest(x: 20, y: 20, w: 0, h: 24),
        baseRequest(x: 20, y: 20, w: 40, h: 0),
        baseRequest(x: 20, y: 20, w: -8, h: 24),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.insufficientDelogoIssue!.code,
          DeliveryDelogoIssueCode.insufficientDelogoSpec,
        );
        expect(plan.filterGraph, isNot(contains('x=-1')));
        expect(plan.filterGraph, isNot(contains('delogo')));
      }
    });

    test('a rectangle that leaves the frame is insufficient', () {
      final plan = planner.plan(baseRequest(x: 300, y: 20, w: 40, h: 24));
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(
        plan.insufficientDelogoIssue!.code,
        DeliveryDelogoIssueCode.insufficientDelogoSpec,
      );
      expect(plan.insufficientDelogoIssue!.message, contains('outside'));
    });
  });

  group('DeliveryDelogoPlanner filter graphs', () {
    test('delogo_exact emits the locked long-name graph as-is', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      final applied = plan.applied!;
      expect(
        applied.sourceRect,
        DeliveryDelogoRect(x: 20, y: 20, w: 40, h: 24),
      );
      expect(applied.appliedRect, applied.sourceRect);
      expect(applied.x, 20);
      expect(applied.y, 20);
      expect(applied.w, 40);
      expect(applied.h, 24);
      expect(applied.padPx, 0);
      expect(applied.padded, isFalse);
      expect(applied.clamped, isFalse);
      expect(applied.fromPresetDefaults, isFalse);
      expect(applied.sourceWidth, 320);
      expect(applied.sourceHeight, 180);
      expect(applied.outputWidth, 320);
      expect(applied.outputHeight, 180);
      expect(applied.delogoFilter, 'delogo=x=20:y=20:w=40:h=24');
      expect(
        plan.filterGraph,
        '[0:v]delogo=x=20:y=20:w=40:h=24,format=yuv420p[vout]',
      );
      expect(plan.filterNames, ['delogo', 'format']);
      expectNoBannedTokens(plan.filterGraph);
    });

    test('delogo_padded_2 expands 2 px on all sides then clamps', () {
      final plan = planner.plan(baseRequest(presetId: 'delogo_padded_2'));
      expect(plan.ok, isTrue);
      expect(
        plan.applied!.sourceRect,
        DeliveryDelogoRect(x: 20, y: 20, w: 40, h: 24),
      );
      expect(
        plan.applied!.appliedRect,
        DeliveryDelogoRect(x: 18, y: 18, w: 44, h: 28),
      );
      expect(plan.applied!.padPx, 2);
      expect(plan.applied!.padded, isTrue);
      expect(plan.applied!.clamped, isFalse);
      expect(
        plan.filterGraph,
        '[0:v]delogo=x=18:y=18:w=44:h=28,format=yuv420p[vout]',
      );
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryDelogoIssueCode.delogoRectanglePadded),
      );
      expectNoBannedTokens(plan.filterGraph);
    });

    test('delogo_padded_4 expands 4 px on all sides then clamps', () {
      final plan = planner.plan(baseRequest(presetId: 'delogo_padded_4'));
      expect(plan.ok, isTrue);
      expect(
        plan.applied!.appliedRect,
        DeliveryDelogoRect(x: 16, y: 16, w: 48, h: 32),
      );
      expect(plan.applied!.padPx, 4);
      expect(plan.applied!.padded, isTrue);
      expect(plan.applied!.clamped, isFalse);
      expect(
        plan.filterGraph,
        '[0:v]delogo=x=16:y=16:w=48:h=32,format=yuv420p[vout]',
      );
      expect(plan.applied!.w, greaterThan(40));
      final padded2 = planner.plan(baseRequest(presetId: 'delogo_padded_2'));
      expect(plan.applied!.w, greaterThan(padded2.applied!.w));
      expect(plan.applied!.h, greaterThan(padded2.applied!.h));
    });

    test('padding that would leave the frame is clamped, not rejected', () {
      final plan = planner.plan(
        baseRequest(presetId: 'delogo_padded_2', x: 0, y: 0, w: 40, h: 24),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.applied!.sourceRect,
        DeliveryDelogoRect(x: 0, y: 0, w: 40, h: 24),
      );
      // left/top cannot expand; right/bottom grow by 2 px.
      expect(
        plan.applied!.appliedRect,
        DeliveryDelogoRect(x: 0, y: 0, w: 42, h: 26),
      );
      expect(plan.applied!.padded, isTrue);
      expect(plan.applied!.clamped, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]delogo=x=0:y=0:w=42:h=26,format=yuv420p[vout]',
      );
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryDelogoIssueCode.delogoRectangleClamped),
      );

      final corner = planner.plan(
        baseRequest(presetId: 'delogo_padded_4', x: 300, y: 160, w: 20, h: 20),
      );
      expect(corner.ok, isTrue);
      expect(
        corner.applied!.appliedRect,
        DeliveryDelogoRect(x: 296, y: 156, w: 24, h: 24),
      );
      expect(corner.applied!.clamped, isTrue);
      expect(
        corner.filterGraph,
        '[0:v]delogo=x=296:y=156:w=24:h=24,format=yuv420p[vout]',
      );
    });

    test('omitted rectangle uses the documented fixture default', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'delogo_exact',
          x: null,
          y: null,
          w: null,
          h: null,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.applied!.fromPresetDefaults, isTrue);
      expect(
        plan.applied!.appliedRect,
        DeliveryDelogoRect(x: 20, y: 20, w: 40, h: 24),
      );
      expect(
        plan.filterGraph,
        '[0:v]delogo=x=20:y=20:w=40:h=24,format=yuv420p[vout]',
      );
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryDelogoIssueCode.delogoFromPresetDefaults),
      );
    });

    test('report_only with a legal rectangle echoes size and keeps '
        'an empty graph', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNotNull);
      expect(
        plan.applied!.appliedRect,
        DeliveryDelogoRect(x: 20, y: 20, w: 40, h: 24),
      );
      expect(plan.applied!.outputWidth, 320);
      expect(plan.applied!.outputHeight, 180);
      expect(plan.applied!.fromPresetDefaults, isFalse);
      expect(plan.filterGraph, isNot(contains('delogo')));
      expectNoBannedTokens(plan.filterGraph);
    });
  });

  group('DeliveryDelogoPlan determinism and validation', () {
    test('equal requests produce identical plans and canonical JSON', () {
      final a = planner.plan(baseRequest());
      final b = planner.plan(baseRequest());
      expect(a, equals(b));
      expect(a.toCanonicalJsonString(), equals(b.toCanonicalJsonString()));
      expect(a.filterGraph, equals(b.filterGraph));
    });

    test('canonical JSON folds -0.0 and sorts keys', () {
      final request = DeliveryDelogoRequest(
        width: 320,
        height: 180,
        fps: -0.0 + 24,
        durationMs: 2000,
        presetId: 'delogo_exact',
        x: 20,
        y: 20,
        w: 40,
        h: 24,
      );
      final json = request.toCanonicalJsonString();
      expect(json, isNot(contains('-0')));
      expect(json.indexOf('"durationMs"'), lessThan(json.indexOf('"fps"')));
      expect(json.indexOf('"h"'), lessThan(json.indexOf('"height"')));
      expect(json.indexOf('"presetId"'), lessThan(json.indexOf('"w"')));
      expect(json.indexOf('"width"'), lessThan(json.indexOf('"x"')));
    });

    test('request rejects unknown presets and unsafe ints', () {
      expect(
        () => DeliveryDelogoRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: 2000,
          presetId: 'not_a_preset',
          x: 20,
          y: 20,
          w: 40,
          h: 24,
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryDelogoRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: ((1 << 53) - 1) + 1,
          presetId: 'delogo_exact',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryDelogoRequest(
          width: 320,
          height: 180,
          fps: double.nan,
          durationMs: 2000,
          presetId: 'delogo_exact',
        ),
        throwsArgumentError,
      );
    });

    test('plan() does not invent detection or weak substitutes', () {
      final plan = planner.plan(baseRequest());
      final graph = plan.filterGraph.toLowerCase();
      final json = plan.toCanonicalJsonString().toLowerCase();
      expectNoBannedTokens(plan.filterGraph);
      expect(graph, contains('delogo=x=20:y=20:w=40:h=24'));
      expect(json, isNot(contains('cover_rect')));
      expect(json, isNot(contains('privacyblur')));
      expect(json, isNot(contains('show=1')));
      expect(
        planner.plan(baseRequest()).toCanonicalJsonString(),
        plan.toCanonicalJsonString(),
      );
    });

    test('plan JSON round-trips', () {
      final plan = planner.plan(baseRequest(presetId: 'delogo_padded_4'));
      final restored = DeliveryDelogoPlan.fromJson(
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
      final restored = DeliveryDelogoPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, isEmpty);
      expect(restored.applied!.outputWidth, 320);
      expect(restored.applied!.outputHeight, 180);
      expect(restored.applied!.appliedRect.x, 20);
    });

    test('docs: rejected plans never pose as delogoed masters', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          x: null,
          y: null,
          w: null,
          h: null,
        ),
      );
      expect(plan.insufficientDelogoIssue!.message, contains('analyze frames'));
      expect(plan.filterGraph, isEmpty);
      expect(plan.ok, isFalse);
    });

    test('planPreset convenience matches plan() for catalogued grades', () {
      final viaPlan = planner.plan(baseRequest(presetId: 'delogo_padded_2'));
      final viaPreset = planner.planPreset(
        DeliveryDelogoPreset.delogoPadded2,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        x: 20,
        y: 20,
        w: 40,
        h: 24,
      );
      expect(viaPreset, equals(viaPlan));
    });
  });
}
