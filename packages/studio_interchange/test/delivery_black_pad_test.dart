import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryBlackPadPlanner();

  DeliveryBlackPadRequest baseRequest({
    String presetId = 'pad_black_1s',
    num? stopDuration,
    String? color,
    String stopMode = deliveryBlackPadStopModeAdd,
    int width = 320,
    int height = 180,
    double fps = 24,
    int durationMs = 2000,
  }) {
    return DeliveryBlackPadRequest(
      width: width,
      height: height,
      fps: fps,
      durationMs: durationMs,
      presetId: presetId,
      stopDuration: stopDuration,
      color: color,
      stopMode: stopMode,
    );
  }

  const bannedTokens = <String>[
    'enable=',
    'start_mode',
    'start_duration',
    'stop_mode=clone',
    'freeze_hold',
    'loop=',
    'fade=',
    'fps=',
    'setpts',
    'crop=',
    'scale=',
    '[0:v]pad=',
    ',pad=',
    'fillborders',
  ];

  void expectNoBannedTokens(String graph) {
    final lower = graph.toLowerCase();
    for (final token in bannedTokens) {
      expect(lower, isNot(contains(token)));
    }
    if (graph.isNotEmpty) {
      expect(graph, contains('tpad=stop_mode=add:'));
      expect(graph, contains('stop_duration='));
      expect(graph, contains('color='));
      expect(graph, contains('format=yuv420p'));
      expect(graph, contains('[vout]'));
      expect(RegExp(r'(^|[,\[\]])tpad(,|\[|$)').hasMatch(graph), isFalse);
      expect(graph, isNot(contains('clone')));
    }
  }

  group('DeliveryBlackPadPreset catalog', () {
    test('exposes three distinguishable grades with locked defaults', () {
      expect(DeliveryBlackPadPreset.catalog.map((p) => p.id).toList(), [
        'pad_black_1s',
        'pad_black_2s',
        'report_only',
      ]);
      expect(DeliveryBlackPadPreset.padBlack1s.emitsBlackPadGraph, isTrue);
      expect(DeliveryBlackPadPreset.padBlack2s.emitsBlackPadGraph, isTrue);
      expect(DeliveryBlackPadPreset.reportOnly.emitsBlackPadGraph, isFalse);
      expect(DeliveryBlackPadPreset.padBlack1s.suppliesBlackPadDefaults, isTrue);
      expect(DeliveryBlackPadPreset.padBlack2s.suppliesBlackPadDefaults, isTrue);
      expect(
        DeliveryBlackPadPreset.reportOnly.suppliesBlackPadDefaults,
        isFalse,
      );
      expect(
        DeliveryBlackPadPreset.workbenchDefault,
        DeliveryBlackPadPreset.padBlack1s,
      );
      expect(DeliveryBlackPadPreset.workbenchDefault.id, 'pad_black_1s');

      final one = DeliveryBlackPadConfig.fromPreset(
        DeliveryBlackPadPreset.padBlack1s,
      );
      final two = DeliveryBlackPadConfig.fromPreset(
        DeliveryBlackPadPreset.padBlack2s,
      );
      final report = DeliveryBlackPadConfig.fromPreset(
        DeliveryBlackPadPreset.reportOnly,
      );

      expect(one.defaultStopDuration, 1.0);
      expect(one.defaultColor, 'black');
      expect(two.defaultStopDuration, 2.0);
      expect(two.defaultColor, 'black');
      expect(report.defaultStopDuration, isNull);
      expect(report.defaultColor, isNull);

      expect(
        one.toCanonicalJsonString(),
        isNot(equals(two.toCanonicalJsonString())),
      );
      expect(
        two.toCanonicalJsonString(),
        isNot(equals(report.toCanonicalJsonString())),
      );
    });
  });

  group('DeliveryBlackPadPlanner empty / unusable spec', () {
    test('report_only without a duration returns '
        'insufficientBlackPadSpec and no graph', () {
      final plan = planner.plan(
        baseRequest(presetId: 'report_only', stopDuration: null),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNull);
      expect(plan.insufficientBlackPadIssue, isNotNull);
      expect(
        plan.insufficientBlackPadIssue!.code,
        DeliveryBlackPadIssueCode.insufficientBlackPadSpec,
      );
      expect(plan.filterGraph, isNot(contains('tpad')));
      expect(plan.filterGraph, isNot(contains('[vout]')));
    });

    test('explicit stop_duration=0 returns insufficientBlackPadSpec', () {
      final plan = planner.plan(
        baseRequest(presetId: 'pad_black_1s', stopDuration: 0),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.insufficientBlackPadIssue, isNotNull);
      expect(
        plan.insufficientBlackPadIssue!.message,
        contains('stop_duration=0'),
      );
      expect(plan.filterGraph, isNot(contains('tpad')));
    });

    test('negative stop_duration returns invalidBlackPadSpec', () {
      final plan = planner.plan(
        baseRequest(presetId: 'pad_black_1s', stopDuration: -1),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.invalidBlackPadIssue, isNotNull);
      expect(
        plan.invalidBlackPadIssue!.code,
        DeliveryBlackPadIssueCode.invalidBlackPadSpec,
      );
      expect(plan.invalidBlackPadIssue!.message, contains('negative'));
    });

    test('non-finite stop_duration returns invalidBlackPadSpec', () {
      final plan = planner.plan(
        baseRequest(presetId: 'pad_black_1s', stopDuration: double.nan),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.invalidBlackPadIssue, isNotNull);
      expect(plan.invalidBlackPadIssue!.message, contains('finite'));
    });

    test('stop_mode=clone returns invalidBlackPadSpec and no graph', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'pad_black_1s',
          stopDuration: 1,
          stopMode: deliveryBlackPadStopModeClone,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.invalidBlackPadIssue, isNotNull);
      expect(plan.filterGraph, isNot(contains('clone')));
      expect(plan.filterGraph, isNot(contains('tpad')));
    });
  });

  group('DeliveryBlackPadPlanner locked apply graphs', () {
    test('pad_black_1s emits the locked 1s add graph', () {
      final plan = planner.plan(baseRequest(presetId: 'pad_black_1s'));
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]tpad=stop_mode=add:stop_duration=1:color=black,'
        'format=yuv420p[vout]',
      );
      expect(plan.filterNames, ['tpad', 'format']);
      expect(plan.applied, isNotNull);
      expect(plan.applied!.stopDuration, 1.0);
      expect(plan.applied!.color, 'black');
      expect(plan.applied!.stopMode, 'add');
      expect(plan.applied!.fromPresetDefaults, isTrue);
      expect(plan.applied!.outputDurationMs, 3000);
      expect(plan.applied!.tpadFilter,
          'tpad=stop_mode=add:stop_duration=1:color=black');
      expect(
        plan.issues.any(
          (i) =>
              i.code == DeliveryBlackPadIssueCode.blackPadFromPresetDefaults,
        ),
        isTrue,
      );
      expectNoBannedTokens(plan.filterGraph);
    });

    test('pad_black_2s emits the locked 2s add graph', () {
      final plan = planner.plan(baseRequest(presetId: 'pad_black_2s'));
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]tpad=stop_mode=add:stop_duration=2:color=black,'
        'format=yuv420p[vout]',
      );
      expect(plan.applied!.stopDuration, 2.0);
      expect(plan.applied!.outputDurationMs, 4000);
      expect(plan.applied!.fromPresetDefaults, isTrue);
      expectNoBannedTokens(plan.filterGraph);
    });

    test('explicit stop_duration overrides preset without info issue', () {
      final plan = planner.plan(
        baseRequest(presetId: 'pad_black_1s', stopDuration: 2),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]tpad=stop_mode=add:stop_duration=2:color=black,'
        'format=yuv420p[vout]',
      );
      expect(plan.applied!.fromPresetDefaults, isFalse);
      expect(
        plan.issues.any(
          (i) =>
              i.code == DeliveryBlackPadIssueCode.blackPadFromPresetDefaults,
        ),
        isFalse,
      );
    });

    test('helper locked graphs match planner output', () {
      expect(
        deliveryBlackPadLockedGraph(stopDuration: 1, color: 'black'),
        '[0:v]tpad=stop_mode=add:stop_duration=1:color=black,'
        'format=yuv420p[vout]',
      );
      expect(
        deliveryBlackPadLockedGraph(stopDuration: 2, color: 'black'),
        '[0:v]tpad=stop_mode=add:stop_duration=2:color=black,'
        'format=yuv420p[vout]',
      );
    });
  });

  group('DeliveryBlackPadPlanner report_only', () {
    test('report_only with declared pad echoes and keeps empty graph', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          stopDuration: 1,
          color: 'black',
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.applied, isNotNull);
      expect(plan.applied!.stopDuration, 1.0);
      expect(plan.applied!.color, 'black');
      expect(plan.applied!.tpadFilter, isEmpty);
      expect(plan.applied!.outputDurationMs, 2000);
      expect(plan.applied!.fromPresetDefaults, isFalse);
    });
  });

  group('DeliveryBlackPadPlanner determinism and JSON', () {
    test('repeated plans are byte-identical', () {
      final a = planner.plan(baseRequest(presetId: 'pad_black_1s'));
      final b = planner.plan(baseRequest(presetId: 'pad_black_1s'));
      expect(a.toCanonicalJsonString(), b.toCanonicalJsonString());
      expect(a, equals(b));
    });

    test('plan survives canonical JSON round-trip', () {
      final plan = planner.plan(baseRequest(presetId: 'pad_black_2s'));
      final encoded = plan.toCanonicalJsonString();
      final decoded = DeliveryBlackPadPlan.fromJson(
        jsonDecode(encoded) as Map<String, Object?>,
      );
      expect(decoded.toCanonicalJsonString(), encoded);
      expect(decoded, equals(plan));
    });

    test('request JSON omits null stopDuration and folds -0.0', () {
      final request = baseRequest(presetId: 'pad_black_1s', stopDuration: -0.0);
      // -0.0 folds to 0.0 and is still an explicit zero.
      expect(request.stopDuration, 0.0);
      expect(request.stopDuration!.isNegative, isFalse);
      final plan = planner.plan(request);
      expect(plan.ok, isFalse);
      expect(plan.insufficientBlackPadIssue, isNotNull);
    });

    test('schema version is studio.deliveryBlackPad.v1', () {
      final plan = planner.plan(baseRequest());
      expect(plan.schemaVersion, deliveryBlackPadSchemaVersion);
      expect(plan.schemaVersion, 'studio.deliveryBlackPad.v1');
    });

    test('planPreset convenience matches plan()', () {
      final viaPlan = planner.plan(baseRequest(presetId: 'pad_black_1s'));
      final viaConvenience = planner.planPreset(
        DeliveryBlackPadPreset.padBlack1s,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
      );
      expect(
        viaConvenience.toCanonicalJsonString(),
        viaPlan.toCanonicalJsonString(),
      );
    });
  });

  group('DeliveryBlackPadPlanner key order and isolation', () {
    test('tpad key order is stop_mode, stop_duration, color', () {
      final token = deliveryBlackPadFilterToken(
        stopDuration: 1.5,
        color: 'black',
      );
      expect(
        token,
        'tpad=stop_mode=add:stop_duration=1.5:color=black',
      );
      final modeIdx = token.indexOf('stop_mode=');
      final durIdx = token.indexOf('stop_duration=');
      final colorIdx = token.indexOf('color=');
      expect(modeIdx, lessThan(durIdx));
      expect(durIdx, lessThan(colorIdx));
    });

    test('state-key style identifiers stay isolated from siblings', () {
      // Public type / schema names must not collide with freeze hold
      // or delivery crop / scale wire keys.
      expect(deliveryBlackPadSchemaVersion, isNot(contains('freezeHold')));
      expect(deliveryBlackPadSchemaVersion, isNot(contains('deliveryCrop')));
      expect(deliveryBlackPadSchemaVersion, isNot(contains('deliveryScale')));
      expect(
        DeliveryBlackPadIssueCode.values.map((c) => c.id).toList(),
        containsAll([
          'insufficientBlackPadSpec',
          'invalidBlackPadSpec',
          'blackPadFromPresetDefaults',
        ]),
      );
    });

    test('oversized stop_duration is invalid, not clamped', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'pad_black_1s',
          stopDuration: deliveryBlackPadMaxDurationSeconds + 1,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.invalidBlackPadIssue, isNotNull);
      expect(plan.filterGraph, isEmpty);
    });
  });
}
