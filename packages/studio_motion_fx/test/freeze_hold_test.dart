import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = FreezeHoldPlanner();

  FreezeHoldRequest request({
    FreezeHoldPreset preset = FreezeHoldPreset.tailHold1s,
    int width = 320,
    int height = 240,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? headHoldSeconds,
    double? tailHoldSeconds,
    double? inPointSeconds,
    FreezeHoldOutputIntent intent = FreezeHoldOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return FreezeHoldRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      headHoldSeconds: headHoldSeconds,
      tailHoldSeconds: tailHoldSeconds,
      inPointSeconds: inPointSeconds,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  bool usesOnlyVerifiedFilters(String graph) {
    if (graph.isEmpty) {
      return true;
    }
    const verified = {
      'tpad',
      'format',
      'select',
      'eq',
      'n',
      'start_mode',
      'start_duration',
      'stop_mode',
      'stop_duration',
    };
    final filterNames = RegExp(
      r'(?:^|[,;[\]])([A-Za-z][A-Za-z0-9_]*)(?==|,|\[|$)',
    ).allMatches(graph).map((match) => match.group(1)!);
    for (final name in filterNames) {
      if (!verified.contains(name)) {
        return false;
      }
    }
    return !graph.contains('xfade') &&
        !graph.contains('setpts') &&
        !graph.contains('atempo') &&
        !graph.contains('loop') &&
        !RegExp(r'(^|[,\[\]])fade=').hasMatch(graph);
  }

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(FreezeHoldPreset.builtInPresets, hasLength(4));
      expect(FreezeHoldPreset.builtInPresets.map((preset) => preset.id), [
        'tail_hold_1s',
        'head_hold_0_5s',
        'tail_hold_2s',
        'report_only',
      ]);
      expect(
        FreezeHoldPreset.byId('tail_hold_1s'),
        FreezeHoldPreset.tailHold1s,
      );
      expect(
        FreezeHoldPreset.byId(' head_hold_0_5s '),
        FreezeHoldPreset.headHold0_5s,
      );
      expect(FreezeHoldPreset.byId('tail_hold_2s'), FreezeHoldPreset.tailHold2s);
      expect(
        FreezeHoldPreset.byId('report_only'),
        FreezeHoldPreset.reportOnlyPreset,
      );
      expect(freezeHoldReportOnlyId, 'report_only');
    });

    test('tail_hold_1s is a 1.0 s last-frame clone', () {
      const preset = FreezeHoldPreset.tailHold1s;
      expect(preset.headHoldSeconds, 0.0);
      expect(preset.tailHoldSeconds, 1.0);
      expect(preset.reportOnly, isFalse);
      expect(preset.position, FreezeHoldPosition.tail);
    });

    test('head_hold_0_5s is a 0.5 s first-frame clone', () {
      const preset = FreezeHoldPreset.headHold0_5s;
      expect(preset.headHoldSeconds, 0.5);
      expect(preset.tailHoldSeconds, 0.0);
      expect(preset.position, FreezeHoldPosition.head);
    });

    test('tail_hold_2s is a 2.0 s last-frame clone', () {
      const preset = FreezeHoldPreset.tailHold2s;
      expect(preset.headHoldSeconds, 0.0);
      expect(preset.tailHoldSeconds, 2.0);
      expect(preset.position, FreezeHoldPosition.tail);
    });

    test('report_only has zero durations and empty expression path', () {
      const preset = FreezeHoldPreset.reportOnlyPreset;
      expect(preset.reportOnly, isTrue);
      expect(preset.headHoldSeconds, 0.0);
      expect(preset.tailHoldSeconds, 0.0);
      expect(preset.position, FreezeHoldPosition.none);
    });

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => FreezeHoldPreset.byId('not_a_preset'),
        throwsA(
          isA<FreezeHoldException>().having(
            (error) => error.code,
            'code',
            FreezeHoldErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('planner filter graphs', () {
    test('tail_hold_1s export graph is verified tpad clone', () {
      final plan = planner.plan(request());
      expect(plan.coreFilter, 'tpad=stop_mode=clone:stop_duration=1');
      expect(
        plan.exportFilterGraph,
        'tpad=stop_mode=clone:stop_duration=1,format=yuv420p',
      );
      expect(plan.filterGraph, plan.exportFilterGraph);
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.appliedHeadHoldSeconds, 0.0);
      expect(plan.appliedTailHoldSeconds, 1.0);
      expect(plan.appliedTailHoldFrames, 30);
      expect(plan.sourceDurationSeconds, 2.0);
      expect(plan.outputDurationSeconds, 3.0);
      expect(plan.position, FreezeHoldPosition.tail);
      expect(plan.padMode, FreezeHoldPadMode.clone);
      expect(plan.filterNames, ['tpad', 'format']);
      expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
      expect(plan.width, 320);
      expect(plan.height, 240);
    });

    test('head_hold_0_5s and tail_hold_2s emit matching tpad ends', () {
      final head = planner.plan(
        request(preset: FreezeHoldPreset.headHold0_5s),
      );
      expect(head.coreFilter, 'tpad=start_mode=clone:start_duration=0.5');
      expect(head.appliedHeadHoldSeconds, 0.5);
      expect(head.appliedHeadHoldFrames, 15);
      expect(head.appliedTailHoldSeconds, 0.0);
      expect(head.outputDurationSeconds, 2.5);
      expect(head.filterNames, ['tpad', 'format']);

      final tail = planner.plan(request(preset: FreezeHoldPreset.tailHold2s));
      expect(tail.coreFilter, 'tpad=stop_mode=clone:stop_duration=2');
      expect(tail.appliedTailHoldSeconds, 2.0);
      expect(tail.appliedTailHoldFrames, 60);
      expect(tail.outputDurationSeconds, 4.0);
    });

    test('custom head plus tail emits a single tpad filter', () {
      final plan = planner.plan(
        request(
          preset: FreezeHoldPreset(
            id: 'custom_both',
            nameEn: 'Custom Both',
            nameZh: '自定义两端',
            headHoldSeconds: 0.5,
            tailHoldSeconds: 1.0,
          ),
        ),
      );
      expect(
        plan.coreFilter,
        'tpad=start_mode=clone:start_duration=0.5:'
        'stop_mode=clone:stop_duration=1',
      );
      expect(plan.position, FreezeHoldPosition.headAndTail);
      expect(plan.outputDurationSeconds, 3.5);
      expect(plan.filterNames, ['tpad', 'format']);
      expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
    });

    test('report_only emits empty graphs and keeps pixels unchanged', () {
      final plan = planner.plan(
        request(preset: FreezeHoldPreset.reportOnlyPreset),
      );
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph, isEmpty);
      expect(plan.exportFilterGraph, isEmpty);
      expect(plan.previewFilterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.reportOnly, isTrue);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.filterNames, isEmpty);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.holdSummary, contains('head=0.0s'));
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(FreezeHoldWarningCode.reportOnlyEmpty),
      );
    });

    test('report_only echoes clamped hold overrides without a graph', () {
      final plan = planner.plan(
        request(
          preset: FreezeHoldPreset.reportOnlyPreset,
          tailHoldSeconds: 1.0,
        ),
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.ok, isTrue);
      expect(plan.appliedTailHoldSeconds, 1.0);
      expect(plan.appliedTailHoldFrames, 30);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.holdSummary, contains('tail=1.0s'));
    });

    test('insufficient freeze room returns empty graph and error code', () {
      final plan = planner.plan(
        request(durationSeconds: 0.01, frameRate: 30.0),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, FreezeHoldErrorCode.insufficientFreezeRoom);
      expect(plan.filterGraph, isEmpty);
      expect(plan.coreFilter, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.outputDurationSeconds, 0.01);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(FreezeHoldWarningCode.insufficientFreezeRoom),
      );
    });

    test('mid-timeline in-point returns invalidFreezeSpec empty graph', () {
      final plan = planner.plan(request(inPointSeconds: 1.0));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, FreezeHoldErrorCode.invalidFreezeSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(FreezeHoldWarningCode.invalidFreezeSpec),
      );
    });

    test('in-point at the tail of a tail preset is accepted', () {
      final plan = planner.plan(request(inPointSeconds: 2.0));
      expect(plan.ok, isTrue);
      expect(plan.coreFilter, 'tpad=stop_mode=clone:stop_duration=1');
      expect(plan.position, FreezeHoldPosition.tail);
    });

    test('combined holds that exceed the output cap are clamped', () {
      final plan = planner.plan(
        request(
          durationSeconds: 86399.0,
          tailHoldSeconds: 2.0,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedTailHoldSeconds, 1.0);
      expect(plan.outputDurationSeconds, 86400.0);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(FreezeHoldWarningCode.holdDurationClamped),
      );
    });

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: FreezeHoldOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 3,
        ),
      );
      expect(plan.filterGraph, contains('format=rgb24'));
      expect(plan.filterGraph, contains('select=eq(n\\,3)'));
      expect(plan.outputPixelFormat, 'rgb24');
      expect(usesOnlyVerifiedFilters(plan.filterGraph), isTrue);
    });

    test('planPreset convenience matches plan()', () {
      final viaHelper = planner.planPreset(
        'tail_hold_1s',
        width: 320,
        height: 240,
        durationSeconds: 2.0,
      );
      final viaPlan = planner.plan(request());
      expect(viaHelper.coreFilter, viaPlan.coreFilter);
      expect(viaHelper.toCanonicalJson(), viaPlan.toCanonicalJson());
    });

    test('repeated plans are byte-identical', () {
      final first = planner.plan(request());
      final second = planner.plan(request());
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expect(first, second);
    });

    test('honesty states no forged detection, setpts, fade or loop', () {
      final plan = planner.plan(request());
      expect(plan.honesty, contains('does not invent freeze detection'));
      expect(plan.honesty, contains('setpts'));
      expect(plan.honesty, contains('atempo'));
      expect(plan.honesty, contains('xfade'));
      expect(plan.honesty, contains('loop'));
      expect(plan.toMarkdown(), contains('Freeze-hold plan'));
    });

    test('never emits setpts, atempo, fade, xfade or loop tokens', () {
      for (final preset in FreezeHoldPreset.builtInPresets) {
        final plan = planner.plan(request(preset: preset));
        for (final graph in [plan.coreFilter, plan.exportFilterGraph]) {
          expect(graph.contains('setpts'), isFalse);
          expect(graph.contains('atempo'), isFalse);
          expect(graph.contains('xfade'), isFalse);
          expect(graph.contains('loop'), isFalse);
          expect(RegExp(r'(^|[,\[\]])fade=').hasMatch(graph), isFalse);
        }
        expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
      }
    });
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 321),
        throwsA(
          isA<FreezeHoldException>().having(
            (error) => error.code,
            'code',
            FreezeHoldErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => request(frameRate: 0.0),
        throwsA(isA<FreezeHoldException>()),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(isA<FreezeHoldException>()),
      );
      expect(
        () => request(durationSeconds: -1.0),
        throwsA(isA<FreezeHoldException>()),
      );
    });

    test('enum fromId rejects unknowns and non-clone pad modes', () {
      expect(
        () => FreezeHoldPosition.fromId('middle'),
        throwsA(isA<FreezeHoldException>()),
      );
      expect(
        () => FreezeHoldOutputIntent.fromId('render'),
        throwsA(isA<FreezeHoldException>()),
      );
      expect(
        () => FreezeHoldWarningCode.fromId('nope'),
        throwsA(isA<FreezeHoldException>()),
      );
      expect(
        () => FreezeHoldPadMode.fromId('add'),
        throwsA(isA<FreezeHoldException>()),
      );
    });
  });

  group('serialization', () {
    test('preset and request round-trip through canonical JSON', () {
      final original = request(
        headHoldSeconds: 0.25,
        tailHoldSeconds: 0.75,
      );
      final restored = FreezeHoldRequest.fromJson(
        jsonDecode(original.toCanonicalJson()),
      );
      expect(restored, original);
      expect(restored.toCanonicalJson(), original.toCanonicalJson());

      final plan = planner.plan(original);
      final planRestored = FreezeHoldPlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(planRestored, plan);
      expect(planRestored.toCanonicalJson(), plan.toCanonicalJson());
    });

    test('invalid-spec plan round-trips with errorCode', () {
      final plan = planner.plan(request(inPointSeconds: 0.8));
      expect(plan.errorCode, FreezeHoldErrorCode.invalidFreezeSpec);
      final restored = FreezeHoldPlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(restored.errorCode, FreezeHoldErrorCode.invalidFreezeSpec);
      expect(restored.ok, isFalse);
      expect(restored.filterGraph, isEmpty);
    });
  });
}
