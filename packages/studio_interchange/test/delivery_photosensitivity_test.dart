import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryPhotosensitivityPlanner();

  DeliveryPhotosensitivityRequest baseRequest({
    String presetId = 'photosens_standard',
    int? frames,
    double? threshold,
    int? skip,
    int width = 320,
    int height = 180,
    double fps = 24,
    int durationMs = 2000,
  }) {
    return DeliveryPhotosensitivityRequest(
      width: width,
      height: height,
      fps: fps,
      durationMs: durationMs,
      presetId: presetId,
      frames: frames,
      threshold: threshold,
      skip: skip,
    );
  }

  group('DeliveryPhotosensitivityPreset catalog', () {
    test('exposes four distinguishable grades with documented defaults', () {
      expect(DeliveryPhotosensitivityPreset.catalog.map((p) => p.id).toList(), [
        'photosens_standard',
        'photosens_strict',
        'photosens_mild',
        'report_only',
      ]);
      expect(
        DeliveryPhotosensitivityPreset
            .photosensStandard
            .emitsPhotosensitivityGraph,
        isTrue,
      );
      expect(
        DeliveryPhotosensitivityPreset.reportOnly.emitsPhotosensitivityGraph,
        isFalse,
      );
      expect(
        DeliveryPhotosensitivityPreset
            .photosensStandard
            .suppliesPhotosensitivityDefaults,
        isTrue,
      );
      expect(
        DeliveryPhotosensitivityPreset
            .reportOnly
            .suppliesPhotosensitivityDefaults,
        isFalse,
      );

      final standard = DeliveryPhotosensitivityConfig.fromPreset(
        DeliveryPhotosensitivityPreset.photosensStandard,
      );
      final strict = DeliveryPhotosensitivityConfig.fromPreset(
        DeliveryPhotosensitivityPreset.photosensStrict,
      );
      final mild = DeliveryPhotosensitivityConfig.fromPreset(
        DeliveryPhotosensitivityPreset.photosensMild,
      );
      final report = DeliveryPhotosensitivityConfig.fromPreset(
        DeliveryPhotosensitivityPreset.reportOnly,
      );

      // Standard matches FFmpeg 7.1.5 / plan §2 defaults.
      expect(standard.defaultFrames, 30);
      expect(standard.defaultThreshold, 1.0);
      expect(standard.defaultSkip, 1);
      // Strict: documented lower threshold 0.5 (≥ 0.1).
      expect(strict.defaultFrames, 30);
      expect(strict.defaultThreshold, 0.5);
      expect(strict.defaultSkip, 1);
      expect(strict.defaultThreshold!, lessThan(standard.defaultThreshold!));
      expect(strict.defaultThreshold!, greaterThanOrEqualTo(0.1));
      // Mild: plan omitted the exact number; higher threshold 2.0 is milder.
      expect(mild.defaultFrames, 30);
      expect(mild.defaultThreshold, 2.0);
      expect(mild.defaultSkip, 1);
      expect(mild.defaultThreshold!, greaterThan(standard.defaultThreshold!));
      expect(report.defaultFrames, isNull);
      expect(report.defaultThreshold, isNull);
      expect(report.defaultSkip, isNull);

      expect(
        standard.toCanonicalJsonString(),
        isNot(equals(strict.toCanonicalJsonString())),
      );
      expect(
        strict.toCanonicalJsonString(),
        isNot(equals(mild.toCanonicalJsonString())),
      );
    });
  });

  group('DeliveryPhotosensitivityPlanner empty / unusable spec', () {
    test('report_only without parameters returns '
        'insufficientPhotosensitivitySpec and no graph', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNull);
      expect(plan.insufficientPhotosensitivityIssue, isNotNull);
      expect(
        plan.insufficientPhotosensitivityIssue!.code,
        DeliveryPhotosensitivityIssueCode.insufficientPhotosensitivitySpec,
      );
      expect(
        plan.insufficientPhotosensitivityIssue!.message,
        contains('analyze frames'),
      );
      expect(
        plan.insufficientPhotosensitivityIssue!.message,
        contains('judged safe'),
      );
      expect(plan.filterGraph, isNot(contains('photosensitivity')));
      expect(plan.filterGraph, isNot(contains('bypass')));
      expect(plan.filterGraph, isNot(contains('[vout]')));
    });

    test('report_only with a partial spec is still insufficient', () {
      final plan = planner.plan(
        baseRequest(presetId: 'report_only', frames: 30, threshold: 1.0),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.applied, isNull);
      expect(
        plan.insufficientPhotosensitivityIssue!.code,
        DeliveryPhotosensitivityIssueCode.insufficientPhotosensitivitySpec,
      );
    });
  });

  group('DeliveryPhotosensitivityPlanner filter graphs', () {
    test('photosens_standard emits the locked long-name graph', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      final applied = plan.applied!;
      expect(applied.frames, 30);
      expect(applied.threshold, 1.0);
      expect(applied.skip, 1);
      expect(applied.sourceWidth, 320);
      expect(applied.sourceHeight, 180);
      expect(applied.outputWidth, 320);
      expect(applied.outputHeight, 180);
      expect(applied.fromPresetDefaults, isTrue);
      expect(applied.clamped, isFalse);
      expect(
        applied.photosensitivityFilter,
        'photosensitivity=frames=30:threshold=1.0:skip=1',
      );
      expect(
        plan.filterGraph,
        '[0:v]photosensitivity=frames=30:threshold=1.0:skip=1,'
        'format=yuv420p[vout]',
      );
      expect(plan.filterGraph, isNot(contains('enable=')));
      expect(plan.filterGraph, isNot(contains('bypass')));
      expect(plan.filterNames, ['photosensitivity', 'format']);
      expect(
        plan.issues.map((i) => i.code),
        contains(
          DeliveryPhotosensitivityIssueCode.photosensitivityFromPresetDefaults,
        ),
      );
    });

    test('photosens_strict emits a lower documented threshold', () {
      final plan = planner.plan(baseRequest(presetId: 'photosens_strict'));
      expect(plan.ok, isTrue);
      expect(plan.applied!.frames, 30);
      expect(plan.applied!.threshold, 0.5);
      expect(plan.applied!.skip, 1);
      expect(
        plan.filterGraph,
        '[0:v]photosensitivity=frames=30:threshold=0.5:skip=1,'
        'format=yuv420p[vout]',
      );
    });

    test('photosens_mild emits a higher documented threshold', () {
      final plan = planner.plan(baseRequest(presetId: 'photosens_mild'));
      expect(plan.ok, isTrue);
      expect(plan.applied!.frames, 30);
      expect(plan.applied!.threshold, 2.0);
      expect(plan.applied!.skip, 1);
      expect(
        plan.filterGraph,
        '[0:v]photosensitivity=frames=30:threshold=2.0:skip=1,'
        'format=yuv420p[vout]',
      );
      final standard = planner.plan(baseRequest());
      final strict = planner.plan(baseRequest(presetId: 'photosens_strict'));
      expect(plan.applied!.threshold, greaterThan(standard.applied!.threshold));
      expect(
        standard.applied!.threshold,
        greaterThan(strict.applied!.threshold),
      );
    });

    test('explicit parameters can override a catalogued preset default', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'photosens_standard',
          frames: 24,
          threshold: 0.8,
          skip: 2,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.applied!.frames, 24);
      expect(plan.applied!.threshold, 0.8);
      expect(plan.applied!.skip, 2);
      expect(plan.applied!.fromPresetDefaults, isFalse);
      expect(
        plan.filterGraph,
        '[0:v]photosensitivity=frames=24:threshold=0.8:skip=2,'
        'format=yuv420p[vout]',
      );
    });

    test(
      'report_only with a legal spec echoes size and keeps an empty graph',
      () {
        final plan = planner.plan(
          baseRequest(
            presetId: 'report_only',
            frames: 30,
            threshold: 1.0,
            skip: 1,
          ),
        );
        expect(plan.ok, isTrue);
        expect(plan.filterGraph, isEmpty);
        expect(plan.filterNames, isEmpty);
        expect(plan.applied, isNotNull);
        expect(plan.applied!.frames, 30);
        expect(plan.applied!.threshold, 1.0);
        expect(plan.applied!.skip, 1);
        expect(plan.applied!.outputWidth, 320);
        expect(plan.applied!.outputHeight, 180);
        expect(plan.applied!.fromPresetDefaults, isFalse);
        expect(plan.filterGraph, isNot(contains('bypass')));
        expect(plan.filterGraph, isNot(contains('photosensitivity')));
      },
    );

    test('parameters outside the verified range are clamped', () {
      final plan = planner.plan(
        baseRequest(frames: 1, threshold: 0.05, skip: 0),
      );
      expect(plan.ok, isTrue);
      expect(plan.applied!.frames, 2);
      expect(plan.applied!.threshold, 0.1);
      expect(plan.applied!.skip, 1);
      expect(plan.applied!.clamped, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]photosensitivity=frames=2:threshold=0.1:skip=1,'
        'format=yuv420p[vout]',
      );
      expect(
        plan.issues.map((i) => i.code),
        contains(
          DeliveryPhotosensitivityIssueCode.photosensitivityParametersClamped,
        ),
      );

      final high = planner.plan(
        baseRequest(frames: 300, threshold: 1.0e20, skip: 2000),
      );
      expect(high.applied!.frames, 240);
      expect(
        high.applied!.threshold,
        deliveryPhotosensitivityMaxThreshold.toDouble(),
      );
      expect(high.applied!.skip, 1024);
      expect(high.applied!.clamped, isTrue);
      expect(high.filterGraph, isNot(contains('bypass')));
      expect(high.filterGraph, contains('photosensitivity=frames=240'));
    });
  });

  group('DeliveryPhotosensitivityPlan determinism and validation', () {
    test('equal requests produce identical plans and canonical JSON', () {
      final a = planner.plan(baseRequest());
      final b = planner.plan(baseRequest());
      expect(a, equals(b));
      expect(a.toCanonicalJsonString(), equals(b.toCanonicalJsonString()));
      expect(a.filterGraph, equals(b.filterGraph));
    });

    test('canonical JSON folds -0.0 and sorts keys', () {
      final request = DeliveryPhotosensitivityRequest(
        width: 320,
        height: 180,
        fps: -0.0 + 24,
        durationMs: 2000,
        presetId: 'photosens_standard',
        threshold: -0.0 + 1.0,
      );
      final json = request.toCanonicalJsonString();
      expect(json, isNot(contains('-0')));
      expect(json.indexOf('"durationMs"'), lessThan(json.indexOf('"fps"')));
      expect(json.indexOf('"height"'), lessThan(json.indexOf('"width"')));
      expect(json.indexOf('"presetId"'), lessThan(json.indexOf('"threshold"')));
    });

    test('request rejects unknown presets and unsafe ints', () {
      expect(
        () => DeliveryPhotosensitivityRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: 2000,
          presetId: 'not_a_preset',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryPhotosensitivityRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: ((1 << 53) - 1) + 1,
          presetId: 'photosens_standard',
        ),
        throwsArgumentError,
      );
      expect(
        () => DeliveryPhotosensitivityRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: 2000,
          presetId: 'photosens_standard',
          threshold: double.nan,
        ),
        throwsArgumentError,
      );
    });

    test('plan() does not invent detection or weak substitutes', () {
      final plan = planner.plan(baseRequest(presetId: 'photosens_standard'));
      final graph = plan.filterGraph.toLowerCase();
      final json = plan.toCanonicalJsonString().toLowerCase();
      expect(graph, isNot(contains('deflicker')));
      expect(graph, isNot(contains('tblend')));
      expect(graph, isNot(contains('tmix')));
      expect(graph, isNot(contains('hqdn3d')));
      expect(graph, isNot(contains('bypass')));
      expect(graph, isNot(contains('enable=')));
      expect(graph, isNot(contains('eq=')));
      expect(
        graph,
        contains('photosensitivity=frames=30:threshold=1.0:skip=1'),
      );
      expect(json, isNot(contains('judged safe')));
      expect(json, isNot(contains('deflicker')));
      expect(
        planner
            .plan(baseRequest(presetId: 'photosens_standard'))
            .toCanonicalJsonString(),
        plan.toCanonicalJsonString(),
      );
    });

    test('plan JSON round-trips', () {
      final plan = planner.plan(baseRequest(presetId: 'photosens_strict'));
      final restored = DeliveryPhotosensitivityPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, plan.filterGraph);
      expect(restored.applied, plan.applied);
    });

    test('report_only plan JSON also round-trips', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          frames: 30,
          threshold: 1.0,
          skip: 1,
        ),
      );
      final restored = DeliveryPhotosensitivityPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, isEmpty);
      expect(restored.applied!.outputWidth, 320);
      expect(restored.applied!.outputHeight, 180);
    });

    test('docs: rejected plans never pose as suppressed masters', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(
        plan.insufficientPhotosensitivityIssue!.message,
        contains('analyze frames'),
      );
      expect(
        plan.insufficientPhotosensitivityIssue!.message,
        contains('judged safe'),
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.ok, isFalse);
    });

    test('planPreset convenience matches plan() for catalogued grades', () {
      final viaPlan = planner.plan(baseRequest(presetId: 'photosens_mild'));
      final viaPreset = planner.planPreset(
        DeliveryPhotosensitivityPreset.photosensMild,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
      );
      expect(viaPreset, equals(viaPlan));
    });
  });
}
