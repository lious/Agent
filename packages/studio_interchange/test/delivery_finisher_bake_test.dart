import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryFinisherBakePlanner();

  DeliveryFinisherBakeRequest baseRequest({
    String presetId = 'delivery_bake_crop_then_black_1s',
    List<String>? segmentIds,
    int width = 320,
    int height = 180,
    double fps = 24,
    int durationMs = 2000,
  }) {
    return DeliveryFinisherBakeRequest(
      width: width,
      height: height,
      fps: fps,
      durationMs: durationMs,
      presetId: presetId,
      segmentIds: segmentIds,
    );
  }

  const bannedTokens = <String>[
    'stop_mode=clone',
    'freeze_hold',
    'letterbox',
    'social_fit',
    'enable=',
    'start_mode',
    'start_duration',
    'loop=',
    'fade=',
  ];

  void expectNoBannedTokens(String graph) {
    final lower = graph.toLowerCase();
    for (final token in bannedTokens) {
      expect(lower, isNot(contains(token)));
    }
    if (graph.isNotEmpty) {
      expect(graph, contains('[vout]'));
      expect(graph, isNot(contains('clone')));
    }
  }

  const lockedCropThenBlack1s =
      '[0:v]crop=160:90:80:45,format=yuv420p[v1];'
      '[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]';

  group('DeliveryFinisherBakePreset catalog', () {
    test('exposes three distinguishable grades with locked defaults', () {
      expect(DeliveryFinisherBakePreset.catalog.map((p) => p.id).toList(), [
        'delivery_bake_crop_then_black_1s',
        'delivery_bake_crop_then_black_2s',
        'report_only',
      ]);
      expect(DeliveryFinisherBakePreset.cropThenBlack1s.emitsBakeGraph, isTrue);
      expect(DeliveryFinisherBakePreset.cropThenBlack2s.emitsBakeGraph, isTrue);
      expect(DeliveryFinisherBakePreset.reportOnly.emitsBakeGraph, isFalse);
      expect(
        DeliveryFinisherBakePreset.cropThenBlack1s.defaultSegmentIds,
        ['crop_160x90', 'pad_black_1s'],
      );
      expect(
        DeliveryFinisherBakePreset.cropThenBlack2s.defaultSegmentIds,
        ['crop_160x90', 'pad_black_2s'],
      );
      expect(DeliveryFinisherBakePreset.reportOnly.defaultSegmentIds, isEmpty);
      expect(
        DeliveryFinisherBakePreset.workbenchDefault.id,
        'delivery_bake_crop_then_black_1s',
      );
    });

    test('fromId round-trips catalog ids', () {
      for (final preset in DeliveryFinisherBakePreset.catalog) {
        expect(DeliveryFinisherBakePreset.fromId(preset.id), preset);
        expect(preset.toJson(), preset.id);
      }
      expect(
        () => DeliveryFinisherBakePreset.fromId('nope'),
        throwsArgumentError,
      );
    });
  });

  group('DeliveryFinisherBakePlanner empty / unusable spec', () {
    test('report_only without segments returns insufficientBakeSpec', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNull);
      expect(plan.insufficientBakeIssue, isNotNull);
      expect(
        plan.insufficientBakeIssue!.code,
        DeliveryFinisherBakeIssueCode.insufficientBakeSpec,
      );
      expect(plan.filterGraph, isNot(contains('[vout]')));
    });

    test('explicit empty segmentIds returns insufficientBakeSpec', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'delivery_bake_crop_then_black_1s',
          segmentIds: const <String>[],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.insufficientBakeIssue, isNotNull);
    });

    test('all-skip report_only segments returns insufficientBakeSpec', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'delivery_bake_crop_then_black_1s',
          segmentIds: const <String>['report_only', 'report_only'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.insufficientBakeIssue, isNotNull);
      expect(plan.filterGraph, isNot(contains('crop=')));
      expect(plan.filterGraph, isNot(contains('tpad=')));
    });

    test('unknown segment id returns invalidBakeSpec', () {
      final plan = planner.plan(
        baseRequest(
          segmentIds: const <String>['not_a_real_segment'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.invalidBakeIssue, isNotNull);
      expect(
        plan.invalidBakeIssue!.code,
        DeliveryFinisherBakeIssueCode.invalidBakeSpec,
      );
      expect(plan.invalidBakeIssue!.message, contains('Unknown'));
    });

    test('black pad before crop returns invalidBakeSpec and empty graph', () {
      final plan = planner.plan(
        baseRequest(
          segmentIds: const <String>['pad_black_1s', 'crop_160x90'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.invalidBakeIssue, isNotNull);
      expect(plan.invalidBakeIssue!.message, contains('Black pad must follow'));
      expect(plan.filterGraph, isNot(contains('tpad=')));
      expect(plan.filterGraph, isNot(contains('crop=')));
    });

    test('black pad before scale returns invalidBakeSpec', () {
      final plan = planner.plan(
        baseRequest(
          segmentIds: const <String>['pad_black_1s', 'scale_640x360'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.invalidBakeIssue, isNotNull);
    });
  });

  group('DeliveryFinisherBakePlanner locked apply graphs', () {
    test('delivery_bake_crop_then_black_1s emits the locked chain', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, lockedCropThenBlack1s);
      expect(plan.applied, isNotNull);
      expect(plan.applied!.outputWidth, 160);
      expect(plan.applied!.outputHeight, 90);
      expect(plan.applied!.outputDurationMs, 3000);
      expect(plan.applied!.fromPresetDefaults, isTrue);
      expect(plan.applied!.segments.map((s) => s.segmentId).toList(), [
        'crop_160x90',
        'pad_black_1s',
      ]);
      expect(
        plan.issues.any(
          (i) => i.code == DeliveryFinisherBakeIssueCode.bakeFromPresetDefaults,
        ),
        isTrue,
      );
      expectNoBannedTokens(plan.filterGraph);
      expect(plan.filterGraph, isNot(contains('flags='))); // crop+pad only
    });

    test('delivery_bake_crop_then_black_2s emits crop then 2s pad', () {
      final plan = planner.plan(
        baseRequest(presetId: 'delivery_bake_crop_then_black_2s'),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]crop=160:90:80:45,format=yuv420p[v1];'
        '[v1]tpad=stop_mode=add:stop_duration=2:color=black,format=yuv420p[vout]',
      );
      expect(plan.applied!.outputDurationMs, 4000);
      expectNoBannedTokens(plan.filterGraph);
    });

    test('explicit crop_160x90 alone uses child locked crop graph', () {
      final plan = planner.plan(
        baseRequest(segmentIds: const <String>['crop_160x90']),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]crop=160:90:80:45,format=yuv420p[vout]',
      );
      expect(plan.applied!.outputWidth, 160);
      expect(plan.applied!.outputHeight, 90);
      expect(plan.applied!.outputDurationMs, 2000);
      expect(plan.applied!.fromPresetDefaults, isFalse);
      expectNoBannedTokens(plan.filterGraph);
    });

    test('explicit pad_black_1s alone uses child locked tpad graph', () {
      final plan = planner.plan(
        baseRequest(segmentIds: const <String>['pad_black_1s']),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]',
      );
      expect(plan.applied!.outputWidth, 320);
      expect(plan.applied!.outputHeight, 180);
      expect(plan.applied!.outputDurationMs, 3000);
      expect(plan.filterGraph, isNot(contains('clone')));
      expectNoBannedTokens(plan.filterGraph);
    });

    test('skips report_only between crop and pad', () {
      final plan = planner.plan(
        baseRequest(
          segmentIds: const <String>[
            'crop_160x90',
            'report_only',
            'pad_black_1s',
          ],
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, lockedCropThenBlack1s);
      expect(plan.applied!.segments.length, 2);
    });

    test('composes scale then pad and preserves flags= and setsar=1', () {
      final plan = planner.plan(
        baseRequest(
          segmentIds: const <String>['scale_640x360', 'pad_black_1s'],
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, contains('scale=640:360:flags=lanczos'));
      expect(plan.filterGraph, contains('setsar=1'));
      expect(plan.filterGraph, contains('tpad=stop_mode=add:stop_duration=1'));
      expect(plan.filterGraph, contains('[v1]'));
      expect(plan.filterGraph, endsWith('[vout]'));
      expect(plan.applied!.outputWidth, 640);
      expect(plan.applied!.outputHeight, 360);
      expect(plan.applied!.outputDurationMs, 3000);
      expectNoBannedTokens(plan.filterGraph);
    });

    test('child cores come from landed planners, not hand-written tokens', () {
      const crop = DeliveryCropPlanner();
      const pad = DeliveryBlackPadPlanner();
      final cropPlan = crop.plan(
        DeliveryCropRequest(
          width: 320,
          height: 180,
          fps: 24,
          durationMs: 2000,
          presetId: 'crop_160x90',
        ),
      );
      final padPlan = pad.plan(
        DeliveryBlackPadRequest(
          width: 160,
          height: 90,
          fps: 24,
          durationMs: 2000,
          presetId: 'pad_black_1s',
        ),
      );
      final bake = planner.plan(baseRequest());
      expect(bake.ok, isTrue);
      expect(
        bake.applied!.segments[0].childFilterGraph,
        cropPlan.filterGraph,
      );
      expect(
        bake.applied!.segments[1].childFilterGraph,
        padPlan.filterGraph,
      );
      expect(
        bake.applied!.segments[0].coreFilter,
        deliveryFinisherBakeExtractCoreFilter(cropPlan.filterGraph),
      );
      expect(
        bake.applied!.segments[1].coreFilter,
        deliveryFinisherBakeExtractCoreFilter(padPlan.filterGraph),
      );
    });
  });

  group('DeliveryFinisherBakePlan JSON round-trip', () {
    test('canonical JSON round-trips an OK bake plan', () {
      final plan = planner.plan(baseRequest());
      final encoded = plan.toCanonicalJsonString();
      final decoded = DeliveryFinisherBakePlan.fromJson(
        jsonDecode(encoded) as Map<String, Object?>,
      );
      expect(decoded.toCanonicalJsonString(), encoded);
      expect(decoded.filterGraph, lockedCropThenBlack1s);
      expect(decoded.ok, isTrue);
      expect(decoded.schemaVersion, deliveryFinisherBakeSchemaVersion);
      expect(decoded.applied!.outputWidth, 160);
      expect(decoded.applied!.outputHeight, 90);
    });

    test('canonical JSON sorts keys and folds -0.0', () {
      final request = DeliveryFinisherBakeRequest(
        width: 320,
        height: 180,
        fps: -0.0 + 24.0,
        durationMs: 2000,
        presetId: 'delivery_bake_crop_then_black_1s',
      );
      final json = request.toJson();
      expect(json['fps'], 24.0);
      final encoded = request.toCanonicalJsonString();
      expect(encoded, contains('"fps":24.0'));
      expect(encoded.indexOf('"durationMs"'), lessThan(encoded.indexOf('"fps"')));
    });
  });

  group('DeliveryFinisherBakePlanner determinism', () {
    test('repeated equal inputs are byte-identical', () {
      final a = planner.plan(baseRequest());
      final b = planner.plan(baseRequest());
      expect(a.filterGraph, b.filterGraph);
      expect(a.toCanonicalJsonString(), b.toCanonicalJsonString());
      expect(a, b);
    });

    test('planPreset matches plan for workbench default', () {
      final viaPlan = planner.plan(baseRequest());
      final viaPreset = planner.planPreset(
        DeliveryFinisherBakePreset.cropThenBlack1s,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
      );
      expect(viaPreset.filterGraph, viaPlan.filterGraph);
      expect(viaPreset.ok, isTrue);
    });
  });

  group('helpers', () {
    test('stitchCores builds v1 intermediate then vout', () {
      expect(
        deliveryFinisherBakeStitchCores(const [
          'crop=160:90:80:45,format=yuv420p',
          'tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p',
        ]),
        lockedCropThenBlack1s,
      );
    });

    test('hasInvalidGeometryPadOrder detects pad-before-crop', () {
      expect(
        deliveryFinisherBakeHasInvalidGeometryPadOrder(const [
          'pad_black_1s',
          'crop_160x90',
        ]),
        isTrue,
      );
      expect(
        deliveryFinisherBakeHasInvalidGeometryPadOrder(const [
          'crop_160x90',
          'pad_black_1s',
        ]),
        isFalse,
      );
      expect(
        deliveryFinisherBakeHasInvalidGeometryPadOrder(const [
          'pad_black_1s',
          'report_only',
          'crop_160x90',
        ]),
        isTrue,
      );
    });
  });
}
