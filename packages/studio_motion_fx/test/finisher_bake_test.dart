import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = MotionFinisherBakePlanner();

  MotionFinisherBakeRequest request({
    MotionFinisherBakePreset preset = MotionFinisherBakePreset.smartblurMild,
    int width = 320,
    int height = 180,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    List<String>? segmentPresetIds,
    MotionFinisherBakeOutputIntent intent =
        MotionFinisherBakeOutputIntent.export,
  }) {
    return MotionFinisherBakeRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      segmentPresetIds: segmentPresetIds,
      intent: intent,
    );
  }

  const mildExport =
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]';
  const strongExport =
      '[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]';
  const horizontalExport =
      '[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]';
  const verticalExport =
      '[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]';
  const mildThenHorizontalExport =
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[mf0];'
      '[mf0]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]';

  group('built-in bake presets', () {
    test('exposes six presets, default suggestion and byId lookups', () {
      expect(MotionFinisherBakePreset.builtInPresets, hasLength(6));
      expect(
        MotionFinisherBakePreset.byId(motionBakeSmartblurMildId),
        same(MotionFinisherBakePreset.smartblurMild),
      );
      expect(
        MotionFinisherBakePreset.byId(motionBakeSmartblurStrongId),
        same(MotionFinisherBakePreset.smartblurStrong),
      );
      expect(
        MotionFinisherBakePreset.byId(motionBakeDblurHorizontalId),
        same(MotionFinisherBakePreset.dblurHorizontal),
      );
      expect(
        MotionFinisherBakePreset.byId(motionBakeDblurVerticalId),
        same(MotionFinisherBakePreset.dblurVertical),
      );
      expect(
        MotionFinisherBakePreset.byId(motionBakeMildThenHorizontalId),
        same(MotionFinisherBakePreset.mildThenHorizontal),
      );
      expect(
        MotionFinisherBakePreset.byId(motionFinisherBakeReportOnlyId),
        same(MotionFinisherBakePreset.reportOnlyPreset),
      );
      expect(motionFinisherBakeDefaultPresetId, motionBakeSmartblurMildId);
      expect(motionFinisherBakeDefaultPresetId, 'motion_bake_smartblur_mild');
    });

    test('locked export graph constants match Phase 34/35 short graphs', () {
      expect(motionBakeSmartblurMildExportGraph, mildExport);
      expect(motionBakeSmartblurStrongExportGraph, strongExport);
      expect(motionBakeDblurHorizontalExportGraph, horizontalExport);
      expect(motionBakeDblurVerticalExportGraph, verticalExport);
      expect(motionBakeMildThenHorizontalExportGraph, mildThenHorizontalExport);
    });

    test('unknown bake preset id throws unknownPreset', () {
      expect(
        () => MotionFinisherBakePreset.byId('nope'),
        throwsA(
          isA<MotionFinisherBakeException>().having(
            (e) => e.code,
            'code',
            MotionFinisherBakeErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('planner bake graphs', () {
    test('motion_bake_smartblur_mild matches Phase 35.01 mild character-for-character',
        () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.errorCode, isNull);
      expect(plan.filterGraph, mildExport);
      expect(plan.exportFilterGraph, mildExport);
      expect(plan.coreFilter, 'smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0');
      expect(plan.appliedSegments, hasLength(1));
      expect(plan.appliedSegments.single.segmentPresetId, 'smartblur_mild');
      expect(plan.outputWidth, 320);
      expect(plan.outputHeight, 180);
      expect(plan.outputFrameRate, 24.0);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.filterGraph.contains('enable='), isFalse);
      expect(plan.filterGraph.contains('gblur'), isFalse);
      expect(plan.filterGraph.endsWith('[vout]'), isTrue);
    });

    test('motion_bake_smartblur_strong emits the locked strong graph', () {
      final plan = planner.plan(
        request(preset: MotionFinisherBakePreset.smartblurStrong),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, strongExport);
    });

    test('motion_bake_dblur_horizontal emits the locked horizontal graph', () {
      final plan = planner.plan(
        request(preset: MotionFinisherBakePreset.dblurHorizontal),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, horizontalExport);
    });

    test('motion_bake_dblur_vertical emits the locked vertical graph', () {
      final plan = planner.plan(
        request(preset: MotionFinisherBakePreset.dblurVertical),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, verticalExport);
    });

    test('mild then horizontal rewrites an intermediate mf0 pad', () {
      final plan = planner.plan(
        request(preset: MotionFinisherBakePreset.mildThenHorizontal),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, mildThenHorizontalExport);
      expect(plan.appliedSegments, hasLength(2));
      expect(plan.coreFilter,
          'smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0;dblur=angle=0:radius=5:planes=15');
      expect(plan.filterGraph.contains('[mf0]'), isTrue);
      expect(plan.filterGraph.endsWith('[vout]'), isTrue);
    });

    test('report_only bake emits an empty graph', () {
      final plan = planner.plan(
        request(preset: MotionFinisherBakePreset.reportOnlyPreset),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.coreFilter, isEmpty);
      expect(plan.errorCode, isNull);
    });

    test('all-skipped segment list yields insufficientBakeSpec', () {
      final plan = planner.plan(
        request(
          preset: MotionFinisherBakePreset.smartblurMild,
          segmentPresetIds: ['report_only', 'report_only'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, MotionFinisherBakeErrorCode.insufficientBakeSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedSegments, isEmpty);
      expect(plan.skippedSegmentIds, ['report_only', 'report_only']);
    });

    test('empty segment list yields insufficientBakeSpec', () {
      final plan = planner.plan(
        request(
          preset: MotionFinisherBakePreset.smartblurMild,
          segmentPresetIds: const [],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, MotionFinisherBakeErrorCode.insufficientBakeSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test('unknown segment id yields invalidBakeSpec and an empty graph', () {
      final plan = planner.plan(
        request(
          preset: MotionFinisherBakePreset.smartblurMild,
          segmentPresetIds: ['social_fit'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, MotionFinisherBakeErrorCode.invalidBakeSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterGraph.contains('social_fit'), isFalse);
    });

    test('skips report_only between applied segments and keeps pads stable', () {
      final plan = planner.plan(
        request(
          preset: MotionFinisherBakePreset.smartblurMild,
          segmentPresetIds: [
            'smartblur_mild',
            'report_only',
            'dblur_horizontal',
          ],
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, mildThenHorizontalExport);
      expect(plan.skippedSegmentIds, ['report_only']);
      expect(plan.appliedSegments.map((s) => s.segmentPresetId).toList(),
          ['smartblur_mild', 'dblur_horizontal']);
    });

    test('preview intent rewrites format to rgb24 and keeps pad rules', () {
      final plan = planner.plan(
        request(intent: MotionFinisherBakeOutputIntent.preview),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=rgb24[vout]',
      );
      expect(plan.outputPixelFormat, 'rgb24');
      expect(plan.exportFilterGraph, mildExport);
    });

    test('planPreset convenience matches plan()', () {
      final viaConvenience = planner.planPreset(
        motionBakeSmartblurMildId,
        width: 320,
        height: 180,
      );
      final viaPlan = planner.plan(request());
      expect(viaConvenience.filterGraph, viaPlan.filterGraph);
      expect(viaConvenience.toCanonicalJson(), viaPlan.toCanonicalJson());
    });

    test('repeated plans are byte-identical', () {
      final first = planner.plan(request());
      final second = planner.plan(request());
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expect(first, second);
    });

    test('honesty forbids substitutes and claims composition-only semantics', () {
      final plan = planner.plan(request());
      expect(plan.honesty.contains('SmartblurPlanner'), isTrue);
      expect(plan.honesty.contains('DblurPlanner'), isTrue);
      expect(plan.honesty.contains('gblur'), isTrue);
      expect(plan.honesty.contains('social_fit'), isTrue);
      expect(plan.honesty.contains('enable='), isTrue);
    });
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 321),
        throwsA(isA<MotionFinisherBakeException>()),
      );
      expect(
        () => request(frameRate: 0.0),
        throwsA(isA<MotionFinisherBakeException>()),
      );
    });

    test('rejects NaN duration with ArgumentError', () {
      expect(
        () => request(durationSeconds: double.nan),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('enum fromId rejects unknowns', () {
      expect(
        () => MotionFinisherBakeOutputIntent.fromId('nope'),
        throwsA(isA<MotionFinisherBakeException>()),
      );
      expect(
        () => MotionFinisherBakeSegmentFamily.fromId('nope'),
        throwsA(isA<MotionFinisherBakeException>()),
      );
    });
  });

  group('serialization', () {
    test('preset, request and plan round-trip through canonical JSON', () {
      final plan = planner.plan(
        request(preset: MotionFinisherBakePreset.mildThenHorizontal),
      );
      final restored = MotionFinisherBakePlan.fromJson(
        // ignore: avoid_dynamic_calls
        (plan.toJson()),
      );
      expect(restored, plan);
      expect(restored.toCanonicalJson(), plan.toCanonicalJson());
    });
  });

  group('segment catalog', () {
    test('supports the four required segment ids plus dblur siblings', () {
      expect(isKnownMotionFinisherBakeSegmentId('smartblur_mild'), isTrue);
      expect(isKnownMotionFinisherBakeSegmentId('smartblur_strong'), isTrue);
      expect(isKnownMotionFinisherBakeSegmentId('dblur_horizontal'), isTrue);
      expect(isKnownMotionFinisherBakeSegmentId('dblur_vertical'), isTrue);
      expect(isKnownMotionFinisherBakeSegmentId('dblur_diagonal'), isTrue);
      expect(isKnownMotionFinisherBakeSegmentId('dblur_strong'), isTrue);
      expect(isKnownMotionFinisherBakeSegmentId('report_only'), isTrue);
      expect(isKnownMotionFinisherBakeSegmentId('social_fit'), isFalse);
      expect(
        tryResolveMotionFinisherBakeSegmentFamily('smartblur_mild'),
        MotionFinisherBakeSegmentFamily.smartblur,
      );
      expect(
        tryResolveMotionFinisherBakeSegmentFamily('dblur_vertical'),
        MotionFinisherBakeSegmentFamily.dblur,
      );
      expect(tryResolveMotionFinisherBakeSegmentFamily('report_only'), isNull);
    });
  });
}
