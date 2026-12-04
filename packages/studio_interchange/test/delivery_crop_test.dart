import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryCropPlanner();

  DeliveryCropRequest baseRequest({
    String presetId = 'crop_160x90',
    num? targetWidth = 160,
    num? targetHeight = 90,
    num? x,
    num? y,
    int width = 320,
    int height = 180,
    double fps = 24,
    int durationMs = 2000,
  }) {
    return DeliveryCropRequest(
      width: width,
      height: height,
      fps: fps,
      durationMs: durationMs,
      presetId: presetId,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      x: x,
      y: y,
    );
  }

  const bannedTokens = <String>[
    'keep_aspect',
    'enable=',
    'fps=',
    'setpts',
    'zoompan',
    'scale=',
    'pad=',
    'setsar',
    'letterbox_crop',
    'social_fit',
    'fillborders',
    'delogo',
    'boxblur',
    'privacyblur',
    '(in_w-out_w)/2',
    '(in_h-out_h)/2',
  ];

  void expectNoBannedTokens(String graph) {
    final lower = graph.toLowerCase();
    for (final token in bannedTokens) {
      expect(lower, isNot(contains(token)));
    }
    if (graph.isNotEmpty) {
      expect(graph, contains('crop='));
      expect(graph, isNot(contains('iw')));
      expect(graph, isNot(contains('ih')));
      expect(graph, isNot(contains('in_w')));
      expect(graph, isNot(contains('in_h')));
      expect(graph, isNot(contains('crop=320:180')));
      expect(RegExp(r'(^|[,\[\]])crop(,|\[|$)').hasMatch(graph), isFalse);
      expect(RegExp(r'crop=\d+:\d+(,|\[|$)').hasMatch(graph), isFalse);
      expect(RegExp(r'crop=\d+:\d+:-?\d+:-?\d+').hasMatch(graph), isTrue);
    }
  }

  group('DeliveryCropPreset catalog', () {
    test('exposes three distinguishable grades with locked defaults', () {
      expect(DeliveryCropPreset.catalog.map((p) => p.id).toList(), [
        'crop_160x90',
        'crop_160x90_topleft',
        'report_only',
      ]);
      expect(DeliveryCropPreset.crop160x90.emitsCropGraph, isTrue);
      expect(DeliveryCropPreset.crop160x90Topleft.emitsCropGraph, isTrue);
      expect(DeliveryCropPreset.reportOnly.emitsCropGraph, isFalse);
      expect(DeliveryCropPreset.crop160x90.suppliesCropDefaults, isTrue);
      expect(DeliveryCropPreset.crop160x90Topleft.suppliesCropDefaults, isTrue);
      expect(DeliveryCropPreset.reportOnly.suppliesCropDefaults, isFalse);
      expect(DeliveryCropPreset.crop160x90.suppliesOriginDefaults, isFalse);
      expect(
        DeliveryCropPreset.crop160x90Topleft.suppliesOriginDefaults,
        isTrue,
      );
      expect(DeliveryCropPreset.reportOnly.suppliesOriginDefaults, isFalse);
      expect(
        DeliveryCropPreset.workbenchDefault,
        DeliveryCropPreset.crop160x90,
      );
      expect(DeliveryCropPreset.workbenchDefault.id, 'crop_160x90');

      final center = DeliveryCropConfig.fromPreset(
        DeliveryCropPreset.crop160x90,
      );
      final topleft = DeliveryCropConfig.fromPreset(
        DeliveryCropPreset.crop160x90Topleft,
      );
      final report = DeliveryCropConfig.fromPreset(
        DeliveryCropPreset.reportOnly,
      );

      expect(center.defaultWidth, 160);
      expect(center.defaultHeight, 90);
      expect(center.defaultX, isNull);
      expect(center.defaultY, isNull);
      expect(topleft.defaultWidth, 160);
      expect(topleft.defaultHeight, 90);
      expect(topleft.defaultX, 0);
      expect(topleft.defaultY, 0);
      expect(report.defaultWidth, isNull);
      expect(report.defaultHeight, isNull);
      expect(report.defaultX, isNull);
      expect(report.defaultY, isNull);

      expect(
        center.toCanonicalJsonString(),
        isNot(equals(topleft.toCanonicalJsonString())),
      );
      expect(
        topleft.toCanonicalJsonString(),
        isNot(equals(report.toCanonicalJsonString())),
      );
    });
  });

  group('DeliveryCropPlanner empty / unusable spec', () {
    test('report_only without a target returns '
        'insufficientCropSpec and no graph', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          targetWidth: null,
          targetHeight: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNull);
      expect(plan.insufficientCropIssue, isNotNull);
      expect(
        plan.insufficientCropIssue!.code,
        DeliveryCropIssueCode.insufficientCropSpec,
      );
      expect(plan.insufficientCropIssue!.message, contains('invent a target'));
      expect(plan.filterGraph, isNot(contains('crop')));
      expect(plan.filterGraph, isNot(contains('[vout]')));
      expectNoBannedTokens(plan.filterGraph);
    });

    test('report_only with a partial target is still insufficient', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          targetWidth: 160,
          targetHeight: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientCropIssue!.code,
        DeliveryCropIssueCode.insufficientCropSpec,
      );
    });

    test('apply preset with a partial target is insufficient', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'crop_160x90',
          targetWidth: 160,
          targetHeight: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientCropIssue!.code,
        DeliveryCropIssueCode.insufficientCropSpec,
      );
    });

    test('partial origin is insufficient and is not completed', () {
      final plan = planner.plan(baseRequest(x: 80, y: null));
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientCropIssue!.code,
        DeliveryCropIssueCode.insufficientCropSpec,
      );
      expect(plan.filterGraph, isNot(contains('crop=160:90:80:45')));
    });

    test('report_only must not invent a target size', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          targetWidth: null,
          targetHeight: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.applied, isNull);
      expect(plan.filterGraph, isEmpty);
      expect(
        plan.issues.map((i) => i.code),
        isNot(contains(DeliveryCropIssueCode.cropFromPresetDefaults)),
      );
    });
  });

  group('DeliveryCropPlanner invalid spec', () {
    test('odd targets are invalidCropSpec and are not clamped', () {
      for (final request in [
        baseRequest(targetWidth: 161, targetHeight: 90),
        baseRequest(targetWidth: 160, targetHeight: 91),
        baseRequest(targetWidth: 161, targetHeight: 91),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidCropIssue!.code,
          DeliveryCropIssueCode.invalidCropSpec,
        );
        expect(plan.invalidCropIssue!.message, contains('even'));
        expect(plan.filterGraph, isNot(contains('crop=161')));
        expect(plan.filterGraph, isNot(contains('crop=160:91')));
        expect(plan.filterGraph, isNot(contains('crop=160:90:80:45')));
      }
    });

    test('non-positive targets are invalidCropSpec and are not clamped', () {
      for (final request in [
        baseRequest(targetWidth: 0, targetHeight: 90),
        baseRequest(targetWidth: 160, targetHeight: 0),
        baseRequest(targetWidth: -2, targetHeight: 90),
        baseRequest(targetWidth: 160, targetHeight: -2),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidCropIssue!.code,
          DeliveryCropIssueCode.invalidCropSpec,
        );
        expect(plan.filterGraph, isNot(contains('crop=')));
      }
    });

    test('non-integer targets are invalidCropSpec and are not rounded', () {
      for (final request in [
        baseRequest(targetWidth: 160.5, targetHeight: 90),
        baseRequest(targetWidth: 160, targetHeight: 90.5),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidCropIssue!.code,
          DeliveryCropIssueCode.invalidCropSpec,
        );
        expect(plan.invalidCropIssue!.message, contains('integer'));
        expect(plan.filterGraph, isNot(contains('crop=160:')));
      }
    });

    test('targets above the dimension cap are invalid, not clamped', () {
      final plan = planner.plan(
        baseRequest(targetWidth: 65536, targetHeight: 90),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.invalidCropIssue, isNotNull);
      expect(plan.filterGraph, isNot(contains('65536')));
    });

    test('windows larger than the source are invalid, not clamped', () {
      for (final request in [
        baseRequest(targetWidth: 640, targetHeight: 360),
        baseRequest(targetWidth: 322, targetHeight: 90),
        baseRequest(targetWidth: 160, targetHeight: 182),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidCropIssue!.code,
          DeliveryCropIssueCode.invalidCropSpec,
        );
        expect(plan.filterGraph, isNot(contains('crop=640')));
        expect(plan.filterGraph, isNot(contains('crop=322')));
      }
    });

    test('out-of-bounds origins are invalidCropSpec and are not clamped', () {
      for (final request in [
        baseRequest(x: 161, y: 0),
        baseRequest(x: 80, y: 91),
        baseRequest(x: -1, y: 0),
        baseRequest(x: 0, y: -1),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidCropIssue!.code,
          DeliveryCropIssueCode.invalidCropSpec,
        );
        expect(plan.filterGraph, isNot(contains('crop=')));
      }
    });

    test('non-integer origins are invalidCropSpec and are not rounded', () {
      for (final request in [
        baseRequest(x: 80.5, y: 45),
        baseRequest(x: 80, y: 45.5),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidCropIssue!.code,
          DeliveryCropIssueCode.invalidCropSpec,
        );
        expect(plan.invalidCropIssue!.message, contains('integer'));
      }
    });
  });

  group('DeliveryCropPlanner filter graphs', () {
    test('crop_160x90 emits the locked centered graph with 80:45', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, '[0:v]crop=160:90:80:45,format=yuv420p[vout]');
      expect(plan.filterNames, ['crop', 'format']);
      expect(plan.applied, isNotNull);
      expect(plan.applied!.fromPresetDefaults, isFalse);
      expect(plan.applied!.targetWidth, 160);
      expect(plan.applied!.targetHeight, 90);
      expect(plan.applied!.x, 80);
      expect(plan.applied!.y, 45);
      expect(plan.applied!.outputWidth, 160);
      expect(plan.applied!.outputHeight, 90);
      expect(plan.applied!.sourceWidth, 320);
      expect(plan.applied!.sourceHeight, 180);
      expect(plan.applied!.cropFilter, 'crop=160:90:80:45');
      expect(
        plan.filterGraph,
        isNot(equals('[0:v]crop=160:90,format=yuv420p[vout]')),
      );
      expectNoBannedTokens(plan.filterGraph);
    });

    test('centered origin is computed as integer literals', () {
      expect(deliveryCropCenteredOrigin(source: 320, crop: 160), 80);
      expect(deliveryCropCenteredOrigin(source: 180, crop: 90), 45);
      final plan = planner.plan(
        baseRequest(targetWidth: 160, targetHeight: 90),
      );
      expect(plan.applied!.x, 80);
      expect(plan.applied!.y, 45);
      expect(plan.filterGraph, contains('crop=160:90:80:45'));
    });

    test('crop_160x90_topleft emits the locked 0:0 graph', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'crop_160x90_topleft',
          targetWidth: 160,
          targetHeight: 90,
          x: 0,
          y: 0,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, '[0:v]crop=160:90:0:0,format=yuv420p[vout]');
      expect(plan.applied!.x, 0);
      expect(plan.applied!.y, 0);
      expect(plan.applied!.cropFilter, 'crop=160:90:0:0');
      expect(
        plan.filterGraph,
        isNot(equals('[0:v]crop=160:90:80:45,format=yuv420p[vout]')),
      );
      expectNoBannedTokens(plan.filterGraph);
    });

    test('omitted targets use the locked preset size and origin', () {
      final center = planner.plan(
        baseRequest(
          presetId: 'crop_160x90',
          targetWidth: null,
          targetHeight: null,
        ),
      );
      expect(center.ok, isTrue);
      expect(center.applied!.fromPresetDefaults, isTrue);
      expect(
        center.issues.map((i) => i.code),
        contains(DeliveryCropIssueCode.cropFromPresetDefaults),
      );
      expect(center.filterGraph, '[0:v]crop=160:90:80:45,format=yuv420p[vout]');
      expect(center.applied!.x, 80);
      expect(center.applied!.y, 45);

      final topleft = planner.plan(
        baseRequest(
          presetId: 'crop_160x90_topleft',
          targetWidth: null,
          targetHeight: null,
        ),
      );
      expect(topleft.filterGraph, '[0:v]crop=160:90:0:0,format=yuv420p[vout]');
      expect(topleft.applied!.x, 0);
      expect(topleft.applied!.y, 0);
      expect(topleft.applied!.fromPresetDefaults, isTrue);
      expect(center.filterGraph, isNot(equals(topleft.filterGraph)));
    });

    test('explicit origin 0:0 is legal and stays distinct from center', () {
      final plan = planner.plan(baseRequest(x: 0, y: 0));
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, '[0:v]crop=160:90:0:0,format=yuv420p[vout]');
      expect(plan.applied!.x, 0);
      expect(plan.applied!.y, 0);
    });

    test('odd origins are legal when the window stays in bounds', () {
      final plan = planner.plan(baseRequest(x: 81, y: 45));
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, '[0:v]crop=160:90:81:45,format=yuv420p[vout]');
      expect(plan.applied!.x, 81);
      expect(plan.applied!.y, 45);
    });

    test('report_only with a legal target echoes size and origin '
        'and keeps an empty graph', () {
      final plan = planner.plan(
        baseRequest(presetId: 'report_only', x: 80, y: 45),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNotNull);
      expect(plan.applied!.fromPresetDefaults, isFalse);
      expect(plan.applied!.targetWidth, 160);
      expect(plan.applied!.targetHeight, 90);
      expect(plan.applied!.x, 80);
      expect(plan.applied!.y, 45);
      expect(plan.applied!.sourceWidth, 320);
      expect(plan.applied!.sourceHeight, 180);
      expect(plan.applied!.outputWidth, 320);
      expect(plan.applied!.outputHeight, 180);
      expect(plan.applied!.cropFilter, isEmpty);
      expect(plan.filterGraph, isNot(contains('crop')));
    });

    test('report_only without origin still echoes the centered integers', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied!.cropFilter, isEmpty);
      expect(plan.applied!.targetWidth, 160);
      expect(plan.applied!.targetHeight, 90);
      expect(plan.applied!.x, 80);
      expect(plan.applied!.y, 45);
      expect(plan.applied!.outputWidth, 320);
      expect(plan.applied!.outputHeight, 180);
    });

    test(
      'identity crop=320:180 and bare crop are never a successful apply',
      () {
        final apply = planner.plan(
          baseRequest(
            presetId: 'crop_160x90',
            targetWidth: null,
            targetHeight: null,
          ),
        );
        expect(apply.ok, isTrue);
        expect(apply.filterGraph, isNot(contains('crop=320:180')));
        expect(apply.filterGraph, isNot(equals('[0:v]crop[vout]')));
        expect(
          apply.filterGraph,
          isNot(equals('[0:v]crop,format=yuv420p[vout]')),
        );
        expect(
          apply.filterGraph,
          isNot(equals('[0:v]crop=160:90,format=yuv420p[vout]')),
        );
        expect(apply.filterGraph, contains('crop=160:90:80:45'));
        expect(apply.applied!.outputWidth, isNot(equals(320)));
        expect(apply.applied!.outputHeight, isNot(equals(180)));

        final report = planner.plan(baseRequest(presetId: 'report_only'));
        expect(report.ok, isTrue);
        expect(report.filterGraph, isEmpty);
        expect(report.filterGraph, isNot(contains('crop=320:180')));
        expect(report.filterGraph, isNot(contains('crop')));
      },
    );
  });

  group('DeliveryCropPlan determinism and validation', () {
    test('equal requests produce identical plans and canonical JSON', () {
      final a = planner.plan(baseRequest());
      final b = planner.plan(baseRequest());
      expect(a, equals(b));
      expect(a.toCanonicalJsonString(), equals(b.toCanonicalJsonString()));
      expect(a.filterGraph, equals(b.filterGraph));
    });

    test('canonical JSON folds -0.0 and sorts keys', () {
      final request = DeliveryCropRequest(
        width: 320,
        height: 180,
        fps: -0.0 + 24,
        durationMs: 2000,
        presetId: 'crop_160x90',
        targetWidth: 160,
        targetHeight: 90,
        x: -0.0,
        y: 45,
      );
      final json = request.toCanonicalJsonString();
      expect(json, isNot(contains('-0')));
      expect(json.indexOf('"durationMs"'), lessThan(json.indexOf('"fps"')));
      expect(json.indexOf('"fps"'), lessThan(json.indexOf('"height"')));
      expect(
        json.indexOf('"outputPixelFormat"'),
        lessThan(json.indexOf('"presetId"')),
      );
      expect(
        json.indexOf('"presetId"'),
        lessThan(json.indexOf('"targetHeight"')),
      );
      expect(
        json.indexOf('"targetHeight"'),
        lessThan(json.indexOf('"targetWidth"')),
      );
      expect(json.indexOf('"targetWidth"'), lessThan(json.indexOf('"width"')));
      expect(json.indexOf('"width"'), lessThan(json.indexOf('"x"')));
      expect(json.indexOf('"x"'), lessThan(json.indexOf('"y"')));
    });

    test('request rejects unknown presets and unsafe ints', () {
      expect(
        () => DeliveryCropRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: 2000,
          presetId: 'not_a_preset',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryCropRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: ((1 << 53) - 1) + 1,
          presetId: 'crop_160x90',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryCropRequest(
          width: 320,
          height: 180,
          fps: double.nan,
          durationMs: 2000,
          presetId: 'crop_160x90',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryCropRequest(
          width: 320,
          height: 180,
          fps: double.infinity,
          durationMs: 2000,
          presetId: 'crop_160x90',
        ),
        throwsArgumentError,
      );
    });

    test('plan() does not invent a platform target or weak substitutes', () {
      final plan = planner.plan(baseRequest());
      final graph = plan.filterGraph.toLowerCase();
      final json = plan.toCanonicalJsonString().toLowerCase();
      expectNoBannedTokens(plan.filterGraph);
      expect(graph, contains('crop=160:90:80:45'));
      expect(json, isNot(contains('keep_aspect')));
      expect(json, isNot(contains('letterboxcrop')));
      expect(json, isNot(contains('deliveryscale')));
      expect(json, isNot(contains('deliveryfillborders')));
      expect(json, isNot(contains('social_fit')));
      expect(json, isNot(contains('socialfit')));
      expect(json, isNot(contains('enable=')));
      expect(json, isNot(contains('(in_w-out_w)/2')));
      expect(
        planner.plan(baseRequest()).toCanonicalJsonString(),
        plan.toCanonicalJsonString(),
      );
    });

    test('plan JSON round-trips', () {
      final plan = planner.plan(
        baseRequest(presetId: 'crop_160x90_topleft', x: 0, y: 0),
      );
      final restored = DeliveryCropPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, plan.filterGraph);
      expect(restored.applied, plan.applied);
      expect(restored.applied!.x, 0);
      expect(restored.applied!.y, 0);
    });

    test('report_only plan JSON also round-trips', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      final restored = DeliveryCropPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, isEmpty);
      expect(restored.applied!.outputWidth, 320);
      expect(restored.applied!.outputHeight, 180);
      expect(restored.applied!.targetWidth, 160);
      expect(restored.applied!.targetHeight, 90);
      expect(restored.applied!.x, 80);
      expect(restored.applied!.y, 45);
    });

    test('docs: rejected plans never pose as cropped masters', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          targetWidth: null,
          targetHeight: null,
        ),
      );
      expect(plan.insufficientCropIssue!.message, contains('invent a target'));
      expect(plan.filterGraph, isEmpty);
      expect(plan.ok, isFalse);
    });

    test('planPreset convenience matches plan() for catalogued grades', () {
      final viaPlan = planner.plan(
        baseRequest(
          presetId: 'crop_160x90_topleft',
          targetWidth: 160,
          targetHeight: 90,
          x: 0,
          y: 0,
        ),
      );
      final viaPreset = planner.planPreset(
        DeliveryCropPreset.crop160x90Topleft,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        targetWidth: 160,
        targetHeight: 90,
        x: 0,
        y: 0,
      );
      expect(viaPreset, equals(viaPlan));
    });

    test('public types stay isolated from scale, fillborders, '
        'letterbox, and related symbols', () {
      expect(DeliveryCropPlanner, isNot(equals(DeliveryScalePlanner)));
      expect(DeliveryCropPlan, isNot(equals(DeliveryScalePlan)));
      expect(DeliveryCropRequest, isNot(equals(DeliveryScaleRequest)));
      expect(DeliveryCropPreset, isNot(equals(DeliveryScalePreset)));
      expect(DeliveryCropIssueCode, isNot(equals(DeliveryScaleIssueCode)));
      expect(
        DeliveryCropIssueCode,
        isNot(equals(DeliveryFillbordersIssueCode)),
      );
      expect(DeliveryCropIssueCode, isNot(equals(LetterboxCropIssueCode)));
      expect(DeliveryCropIssueCode, isNot(equals(PrivacyBlurIssueCode)));
      expect(
        DeliveryCropIssueCode.insufficientCropSpec.id,
        isNot(equals(DeliveryScaleIssueCode.insufficientScaleSpec.id)),
      );
      final plan = planner.plan(baseRequest());
      final json = plan.toCanonicalJsonString();
      expect(json, isNot(contains('deliveryScale')));
      expect(json, isNot(contains('fillborders')));
      expect(json, isNot(contains('delogo')));
      expect(json, isNot(contains('letterbox')));
      expect(json, isNot(contains('privacy')));
      expect(json, isNot(contains('social_fit')));
      expect(json, isNot(contains('scale=')));
      expect(json, isNot(contains('pad=')));
      expect(plan.schemaVersion, 'studio.deliveryCrop.v1');
    });
  });
}
