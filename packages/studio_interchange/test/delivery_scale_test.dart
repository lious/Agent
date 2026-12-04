import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryScalePlanner();

  DeliveryScaleRequest baseRequest({
    String presetId = 'scale_640x360',
    num? targetWidth = 640,
    num? targetHeight = 360,
    String? flags,
    int width = 320,
    int height = 180,
    double fps = 24,
    int durationMs = 2000,
  }) {
    return DeliveryScaleRequest(
      width: width,
      height: height,
      fps: fps,
      durationMs: durationMs,
      presetId: presetId,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      flags: flags,
    );
  }

  const bannedTokens = <String>[
    'force_original_aspect_ratio',
    'enable=',
    'fps=',
    'setpts',
    'zoompan',
    'crop=',
    'pad=',
    'letterbox_crop',
    'fillborders',
    'delogo',
    'boxblur',
    'privacyblur',
  ];

  void expectNoBannedTokens(String graph) {
    final lower = graph.toLowerCase();
    for (final token in bannedTokens) {
      expect(lower, isNot(contains(token)));
    }
    if (graph.isNotEmpty) {
      expect(graph, contains('flags='));
      expect(graph, contains('setsar=1'));
      expect(graph, isNot(contains('scale=320:180')));
      expect(RegExp(r'(^|[,\[\]])scale(,|\[|$)').hasMatch(graph), isFalse);
      expect(RegExp(r'scale=\d+:\d+(,|\[|$)').hasMatch(graph), isFalse);
    }
  }

  group('DeliveryScalePreset catalog', () {
    test('exposes three distinguishable grades with locked defaults', () {
      expect(DeliveryScalePreset.catalog.map((p) => p.id).toList(), [
        'scale_640x360',
        'scale_1920x1080',
        'report_only',
      ]);
      expect(DeliveryScalePreset.scale640x360.emitsScaleGraph, isTrue);
      expect(DeliveryScalePreset.scale1920x1080.emitsScaleGraph, isTrue);
      expect(DeliveryScalePreset.reportOnly.emitsScaleGraph, isFalse);
      expect(DeliveryScalePreset.scale640x360.suppliesScaleDefaults, isTrue);
      expect(DeliveryScalePreset.reportOnly.suppliesScaleDefaults, isFalse);
      expect(
        DeliveryScalePreset.workbenchDefault,
        DeliveryScalePreset.scale1920x1080,
      );
      expect(DeliveryScalePreset.workbenchDefault.id, 'scale_1920x1080');

      final sd = DeliveryScaleConfig.fromPreset(
        DeliveryScalePreset.scale640x360,
      );
      final hd = DeliveryScaleConfig.fromPreset(
        DeliveryScalePreset.scale1920x1080,
      );
      final report = DeliveryScaleConfig.fromPreset(
        DeliveryScalePreset.reportOnly,
      );

      expect(sd.defaultWidth, 640);
      expect(sd.defaultHeight, 360);
      expect(sd.flags, DeliveryScaleFlags.lanczos);
      expect(hd.defaultWidth, 1920);
      expect(hd.defaultHeight, 1080);
      expect(hd.flags, DeliveryScaleFlags.lanczos);
      expect(report.defaultWidth, isNull);
      expect(report.defaultHeight, isNull);
      expect(report.flags, isNull);

      expect(
        sd.toCanonicalJsonString(),
        isNot(equals(hd.toCanonicalJsonString())),
      );
      expect(
        hd.toCanonicalJsonString(),
        isNot(equals(report.toCanonicalJsonString())),
      );
    });
  });

  group('DeliveryScalePlanner empty / unusable spec', () {
    test('report_only without a target returns '
        'insufficientScaleSpec and no graph', () {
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
      expect(plan.insufficientScaleIssue, isNotNull);
      expect(
        plan.insufficientScaleIssue!.code,
        DeliveryScaleIssueCode.insufficientScaleSpec,
      );
      expect(plan.insufficientScaleIssue!.message, contains('invent a target'));
      expect(plan.filterGraph, isNot(contains('scale')));
      expect(plan.filterGraph, isNot(contains('[vout]')));
      expectNoBannedTokens(plan.filterGraph);
    });

    test('report_only with a partial target is still insufficient', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          targetWidth: 640,
          targetHeight: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientScaleIssue!.code,
        DeliveryScaleIssueCode.insufficientScaleSpec,
      );
    });

    test('apply preset with a partial target is insufficient', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'scale_640x360',
          targetWidth: 640,
          targetHeight: null,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientScaleIssue!.code,
        DeliveryScaleIssueCode.insufficientScaleSpec,
      );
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
        isNot(contains(DeliveryScaleIssueCode.scaleFromPresetDefaults)),
      );
    });
  });

  group('DeliveryScalePlanner invalid spec', () {
    test('odd targets are invalidScaleSpec and are not clamped', () {
      for (final request in [
        baseRequest(targetWidth: 641, targetHeight: 360),
        baseRequest(targetWidth: 640, targetHeight: 361),
        baseRequest(targetWidth: 1921, targetHeight: 1080),
        baseRequest(
          presetId: 'scale_1920x1080',
          targetWidth: 1920,
          targetHeight: 1081,
        ),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidScaleIssue!.code,
          DeliveryScaleIssueCode.invalidScaleSpec,
        );
        expect(plan.invalidScaleIssue!.message, contains('even'));
        expect(plan.filterGraph, isNot(contains('scale=1921')));
        expect(plan.filterGraph, isNot(contains('scale=641')));
      }
    });

    test('non-positive targets are invalidScaleSpec and are not clamped', () {
      for (final request in [
        baseRequest(targetWidth: 0, targetHeight: 360),
        baseRequest(targetWidth: 640, targetHeight: 0),
        baseRequest(targetWidth: -2, targetHeight: 360),
        baseRequest(targetWidth: 640, targetHeight: -2),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidScaleIssue!.code,
          DeliveryScaleIssueCode.invalidScaleSpec,
        );
        expect(plan.filterGraph, isNot(contains('scale=')));
      }
    });

    test('non-integer targets are invalidScaleSpec and are not rounded', () {
      for (final request in [
        baseRequest(targetWidth: 640.5, targetHeight: 360),
        baseRequest(targetWidth: 640, targetHeight: 360.5),
      ]) {
        final plan = planner.plan(request);
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.applied, isNull);
        expect(
          plan.invalidScaleIssue!.code,
          DeliveryScaleIssueCode.invalidScaleSpec,
        );
        expect(plan.invalidScaleIssue!.message, contains('integer'));
        expect(plan.filterGraph, isNot(contains('scale=640:')));
      }
    });

    test('targets above the dimension cap are invalid, not clamped', () {
      final plan = planner.plan(
        baseRequest(targetWidth: 65536, targetHeight: 360),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.invalidScaleIssue, isNotNull);
      expect(plan.filterGraph, isNot(contains('65536')));
    });
  });

  group('DeliveryScalePlanner filter graphs', () {
    test('scale_640x360 emits the locked lanczos graph', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]scale=640:360:flags=lanczos,setsar=1,format=yuv420p[vout]',
      );
      expect(plan.filterNames, ['scale', 'setsar', 'format']);
      expect(plan.applied, isNotNull);
      expect(plan.applied!.fromPresetDefaults, isFalse);
      expect(plan.applied!.targetWidth, 640);
      expect(plan.applied!.targetHeight, 360);
      expect(plan.applied!.outputWidth, 640);
      expect(plan.applied!.outputHeight, 360);
      expect(plan.applied!.sourceWidth, 320);
      expect(plan.applied!.sourceHeight, 180);
      expect(plan.applied!.flags, DeliveryScaleFlags.lanczos);
      expect(plan.applied!.scaleFilter, 'scale=640:360:flags=lanczos');
      expect(plan.filterGraph, contains('flags='));
      expectNoBannedTokens(plan.filterGraph);
    });

    test('scale_1920x1080 emits the locked lanczos graph', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'scale_1920x1080',
          targetWidth: 1920,
          targetHeight: 1080,
        ),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]scale=1920:1080:flags=lanczos,setsar=1,format=yuv420p[vout]',
      );
      expect(plan.applied!.targetWidth, 1920);
      expect(plan.applied!.targetHeight, 1080);
      expect(plan.applied!.flags, DeliveryScaleFlags.lanczos);
      expectNoBannedTokens(plan.filterGraph);
    });

    test('omitted targets use the locked preset size and flags', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'scale_640x360',
          targetWidth: null,
          targetHeight: null,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.applied!.fromPresetDefaults, isTrue);
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryScaleIssueCode.scaleFromPresetDefaults),
      );
      expect(
        plan.filterGraph,
        '[0:v]scale=640:360:flags=lanczos,setsar=1,format=yuv420p[vout]',
      );
      final hd = planner.plan(
        baseRequest(
          presetId: 'scale_1920x1080',
          targetWidth: null,
          targetHeight: null,
        ),
      );
      expect(
        hd.filterGraph,
        '[0:v]scale=1920:1080:flags=lanczos,setsar=1,format=yuv420p[vout]',
      );
    });

    test('allowed flags are always written and stay distinguishable', () {
      const expected = <String, String>{
        'lanczos':
            '[0:v]scale=640:360:flags=lanczos,setsar=1,format=yuv420p[vout]',
        'bilinear':
            '[0:v]scale=640:360:flags=bilinear,setsar=1,format=yuv420p[vout]',
        'bicubic':
            '[0:v]scale=640:360:flags=bicubic,setsar=1,format=yuv420p[vout]',
      };
      final graphs = <String>{};
      for (final entry in expected.entries) {
        final plan = planner.plan(baseRequest(flags: entry.key));
        expect(plan.ok, isTrue);
        expect(plan.filterGraph, entry.value);
        expect(plan.filterGraph, contains('flags=${entry.key}'));
        expect(plan.applied!.flags!.id, entry.key);
        expectNoBannedTokens(plan.filterGraph);
        graphs.add(plan.filterGraph);
      }
      expect(graphs, hasLength(3));
    });

    test('rejected flags are not accepted as a successful apply', () {
      for (final flags in [
        'neighbor',
        'spline',
        'area',
        '',
        'lanczos+accurate',
      ]) {
        expect(() => baseRequest(flags: flags), throwsArgumentError);
      }
    });

    test('report_only with a legal target echoes size and keeps '
        'an empty graph', () {
      final plan = planner.plan(
        baseRequest(presetId: 'report_only', flags: 'lanczos'),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNotNull);
      expect(plan.applied!.fromPresetDefaults, isFalse);
      expect(plan.applied!.targetWidth, 640);
      expect(plan.applied!.targetHeight, 360);
      expect(plan.applied!.sourceWidth, 320);
      expect(plan.applied!.sourceHeight, 180);
      expect(plan.applied!.outputWidth, 320);
      expect(plan.applied!.outputHeight, 180);
      expect(plan.applied!.flags, DeliveryScaleFlags.lanczos);
      expect(plan.applied!.scaleFilter, isEmpty);
      expect(plan.filterGraph, isNot(contains('scale')));
    });

    test('report_only without flags still does not invent a graph', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied!.flags, isNull);
      expect(plan.applied!.scaleFilter, isEmpty);
      expect(plan.applied!.targetWidth, 640);
      expect(plan.applied!.targetHeight, 360);
    });

    test('identity-scale and bare scale are never a successful apply', () {
      final apply = planner.plan(
        baseRequest(
          presetId: 'scale_640x360',
          targetWidth: null,
          targetHeight: null,
        ),
      );
      expect(apply.ok, isTrue);
      expect(apply.filterGraph, isNot(contains('scale=320:180')));
      expect(apply.filterGraph, isNot(equals('[0:v]scale[vout]')));
      expect(
        apply.filterGraph,
        isNot(equals('[0:v]scale,format=yuv420p[vout]')),
      );
      expect(apply.filterGraph, contains('flags=lanczos'));
      expect(apply.applied!.outputWidth, isNot(equals(320)));
      expect(apply.applied!.outputHeight, isNot(equals(180)));

      final report = planner.plan(baseRequest(presetId: 'report_only'));
      expect(report.ok, isTrue);
      expect(report.filterGraph, isEmpty);
      expect(report.filterGraph, isNot(contains('scale=320:180')));
      expect(report.filterGraph, isNot(contains('scale')));
    });
  });

  group('DeliveryScalePlan determinism and validation', () {
    test('equal requests produce identical plans and canonical JSON', () {
      final a = planner.plan(baseRequest());
      final b = planner.plan(baseRequest());
      expect(a, equals(b));
      expect(a.toCanonicalJsonString(), equals(b.toCanonicalJsonString()));
      expect(a.filterGraph, equals(b.filterGraph));
    });

    test('canonical JSON folds -0.0 and sorts keys', () {
      final request = DeliveryScaleRequest(
        width: 320,
        height: 180,
        fps: -0.0 + 24,
        durationMs: 2000,
        presetId: 'scale_640x360',
        targetWidth: 640,
        targetHeight: 360,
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
    });

    test('request rejects unknown presets, flags, and unsafe ints', () {
      expect(
        () => DeliveryScaleRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: 2000,
          presetId: 'not_a_preset',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryScaleRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: 2000,
          presetId: 'scale_640x360',
          flags: 'neighbor',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryScaleRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: ((1 << 53) - 1) + 1,
          presetId: 'scale_640x360',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryScaleRequest(
          width: 320,
          height: 180,
          fps: double.nan,
          durationMs: 2000,
          presetId: 'scale_640x360',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryScaleRequest(
          width: 320,
          height: 180,
          fps: double.infinity,
          durationMs: 2000,
          presetId: 'scale_640x360',
        ),
        throwsArgumentError,
      );
    });

    test('plan() does not invent a platform target or weak substitutes', () {
      final plan = planner.plan(baseRequest());
      final graph = plan.filterGraph.toLowerCase();
      final json = plan.toCanonicalJsonString().toLowerCase();
      expectNoBannedTokens(plan.filterGraph);
      expect(graph, contains('scale=640:360:flags=lanczos'));
      expect(graph, contains('setsar=1'));
      expect(json, isNot(contains('force_original_aspect_ratio')));
      expect(json, isNot(contains('letterboxcrop')));
      expect(json, isNot(contains('deliveryfillborders')));
      expect(json, isNot(contains('deliverydelogo')));
      expect(json, isNot(contains('privacyblur')));
      expect(json, isNot(contains('enable=')));
      expect(
        planner.plan(baseRequest()).toCanonicalJsonString(),
        plan.toCanonicalJsonString(),
      );
    });

    test('plan JSON round-trips', () {
      final plan = planner.plan(
        baseRequest(presetId: 'scale_1920x1080', flags: 'bilinear'),
      );
      final restored = DeliveryScalePlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, plan.filterGraph);
      expect(restored.applied, plan.applied);
      expect(restored.applied!.flags, DeliveryScaleFlags.bilinear);
    });

    test('report_only plan JSON also round-trips', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      final restored = DeliveryScalePlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, isEmpty);
      expect(restored.applied!.outputWidth, 320);
      expect(restored.applied!.outputHeight, 180);
      expect(restored.applied!.targetWidth, 640);
      expect(restored.applied!.targetHeight, 360);
    });

    test('docs: rejected plans never pose as scaled masters', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          targetWidth: null,
          targetHeight: null,
        ),
      );
      expect(plan.insufficientScaleIssue!.message, contains('invent a target'));
      expect(plan.filterGraph, isEmpty);
      expect(plan.ok, isFalse);
    });

    test('planPreset convenience matches plan() for catalogued grades', () {
      final viaPlan = planner.plan(
        baseRequest(
          presetId: 'scale_1920x1080',
          targetWidth: 1920,
          targetHeight: 1080,
        ),
      );
      final viaPreset = planner.planPreset(
        DeliveryScalePreset.scale1920x1080,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        targetWidth: 1920,
        targetHeight: 1080,
      );
      expect(viaPreset, equals(viaPlan));
    });

    test('public types stay isolated from fillborders, delogo, '
        'letterbox, and privacy symbols', () {
      expect(DeliveryScalePlanner, isNot(equals(DeliveryFillbordersPlanner)));
      expect(DeliveryScalePlan, isNot(equals(DeliveryFillbordersPlan)));
      expect(DeliveryScaleRequest, isNot(equals(DeliveryFillbordersRequest)));
      expect(DeliveryScalePreset, isNot(equals(DeliveryFillbordersPreset)));
      expect(DeliveryScaleIssueCode, isNot(equals(DeliveryDelogoIssueCode)));
      expect(DeliveryScaleIssueCode, isNot(equals(LetterboxCropIssueCode)));
      expect(DeliveryScaleIssueCode, isNot(equals(PrivacyBlurIssueCode)));
      expect(
        DeliveryScaleIssueCode.insufficientScaleSpec.id,
        isNot(
          equals(DeliveryFillbordersIssueCode.insufficientFillbordersSpec.id),
        ),
      );
      final plan = planner.plan(baseRequest());
      final json = plan.toCanonicalJsonString();
      expect(json, isNot(contains('fillborders')));
      expect(json, isNot(contains('delogo')));
      expect(json, isNot(contains('letterbox')));
      expect(json, isNot(contains('privacy')));
      expect(json, isNot(contains('crop=')));
      expect(json, isNot(contains('pad=')));
      expect(plan.schemaVersion, 'studio.deliveryScale.v1');
    });
  });
}
