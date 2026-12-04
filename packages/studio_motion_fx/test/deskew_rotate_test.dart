import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeskewRotatePlanner();

  DeskewRotateRequest request({
    DeskewRotatePreset preset = DeskewRotatePreset.deskewCcw1deg,
    int width = 640,
    int height = 360,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? angleDegrees,
    String? fillColor,
    bool? bilinear,
    DeskewRotateOutputIntent intent = DeskewRotateOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return DeskewRotateRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      angleDegrees: angleDegrees,
      fillColor: fillColor,
      bilinear: bilinear,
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
      'rotate',
      'format',
      'select',
      'eq',
      'n',
      'a',
      'ow',
      'oh',
      'c',
      'bilinear',
      'PI',
    };
    final filterNames = RegExp(
      r'(?:^|[,;[\]])([A-Za-z][A-Za-z0-9_]*)(?==|,|\[|$)',
    ).allMatches(graph).map((match) => match.group(1)!);
    for (final name in filterNames) {
      if (!verified.contains(name)) {
        return false;
      }
    }
    return !graph.contains('transpose') &&
        !graph.contains('hflip') &&
        !graph.contains('vflip') &&
        !graph.contains('setpts') &&
        !graph.contains('atempo') &&
        !graph.contains('xfade') &&
        !graph.contains('loop') &&
        !RegExp(r'(^|[,\[\]])fade=').hasMatch(graph);
  }

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(DeskewRotatePreset.builtInPresets, hasLength(4));
      expect(DeskewRotatePreset.builtInPresets.map((preset) => preset.id), [
        'deskew_ccw_1deg',
        'deskew_cw_1deg',
        'deskew_ccw_2deg',
        'report_only',
      ]);
      expect(
        DeskewRotatePreset.byId('deskew_ccw_1deg'),
        DeskewRotatePreset.deskewCcw1deg,
      );
      expect(
        DeskewRotatePreset.byId(' deskew_cw_1deg '),
        DeskewRotatePreset.deskewCw1deg,
      );
      expect(
        DeskewRotatePreset.byId('deskew_ccw_2deg'),
        DeskewRotatePreset.deskewCcw2deg,
      );
      expect(
        DeskewRotatePreset.byId('report_only'),
        DeskewRotatePreset.reportOnlyPreset,
      );
      expect(deskewRotateReportOnlyId, 'report_only');
    });

    test('deskew_ccw_1deg is a +1 degree counterclockwise rotate', () {
      const preset = DeskewRotatePreset.deskewCcw1deg;
      expect(preset.angleDegrees, 1.0);
      expect(preset.fillColor, 'black');
      expect(preset.bilinear, isTrue);
      expect(preset.reportOnly, isFalse);
      expect(preset.direction, DeskewRotateDirection.counterclockwise);
    });

    test('deskew_cw_1deg is a -1 degree clockwise rotate', () {
      const preset = DeskewRotatePreset.deskewCw1deg;
      expect(preset.angleDegrees, -1.0);
      expect(preset.direction, DeskewRotateDirection.clockwise);
    });

    test('deskew_ccw_2deg is a +2 degree counterclockwise rotate', () {
      const preset = DeskewRotatePreset.deskewCcw2deg;
      expect(preset.angleDegrees, 2.0);
      expect(preset.direction, DeskewRotateDirection.counterclockwise);
    });

    test('report_only has a zero angle and empty expression path', () {
      const preset = DeskewRotatePreset.reportOnlyPreset;
      expect(preset.reportOnly, isTrue);
      expect(preset.angleDegrees, 0.0);
      expect(preset.direction, DeskewRotateDirection.none);
    });

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => DeskewRotatePreset.byId('not_a_preset'),
        throwsA(
          isA<DeskewRotateException>().having(
            (error) => error.code,
            'code',
            DeskewRotateErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('planner filter graphs', () {
    test('deskew_ccw_1deg export graph uses locked PI*-1/180 spelling', () {
      final plan = planner.plan(request());
      expect(
        plan.coreFilter,
        'rotate=a=PI*-1/180:ow=iw:oh=ih:c=black:bilinear=1',
      );
      expect(
        plan.exportFilterGraph,
        'rotate=a=PI*-1/180:ow=iw:oh=ih:c=black:bilinear=1,format=yuv420p',
      );
      expect(plan.filterGraph, plan.exportFilterGraph);
      expect(plan.angleExpression, 'PI*-1/180');
      expect(plan.appliedAngleDegrees, 1.0);
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.direction, DeskewRotateDirection.counterclockwise);
      expect(plan.sourceDurationSeconds, 2.0);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.width, 640);
      expect(plan.height, 360);
      expect(plan.filterNames, ['rotate', 'format']);
      expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
      expect(plan.coreFilter.contains('a=0.017'), isFalse);
    });

    test('deskew_cw_1deg emits PI*1/180 (API clockwise = FFmpeg positive)', () {
      final plan = planner.plan(
        request(preset: DeskewRotatePreset.deskewCw1deg),
      );
      expect(
        plan.coreFilter,
        'rotate=a=PI*1/180:ow=iw:oh=ih:c=black:bilinear=1',
      );
      expect(plan.angleExpression, 'PI*1/180');
      expect(plan.appliedAngleDegrees, -1.0);
      expect(plan.direction, DeskewRotateDirection.clockwise);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.coreFilter.contains('-PI*'), isFalse);
    });

    test('deskew_ccw_2deg emits PI*-2/180 and keeps source size', () {
      final plan = planner.plan(
        request(preset: DeskewRotatePreset.deskewCcw2deg),
      );
      expect(
        plan.coreFilter,
        'rotate=a=PI*-2/180:ow=iw:oh=ih:c=black:bilinear=1',
      );
      expect(plan.appliedAngleDegrees, 2.0);
      expect(plan.direction, DeskewRotateDirection.counterclockwise);
      expect(plan.width, 640);
      expect(plan.height, 360);
    });

    test('custom fill color and bilinear=false are emitted explicitly', () {
      final plan = planner.plan(
        request(fillColor: '0x0000FF', bilinear: false),
      );
      expect(
        plan.coreFilter,
        'rotate=a=PI*-1/180:ow=iw:oh=ih:c=0x0000FF:bilinear=0',
      );
      expect(plan.fillColor, '0x0000FF');
      expect(plan.bilinear, isFalse);
    });

    test('report_only emits empty graphs and keeps pixels unchanged', () {
      final plan = planner.plan(
        request(preset: DeskewRotatePreset.reportOnlyPreset),
      );
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph, isEmpty);
      expect(plan.exportFilterGraph, isEmpty);
      expect(plan.previewFilterGraph, isEmpty);
      expect(plan.angleExpression, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.reportOnly, isTrue);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.filterNames, isEmpty);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.appliedAngleDegrees, 0.0);
      expect(plan.angleSummary, contains('applied=0.0deg'));
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(DeskewRotateWarningCode.reportOnlyEmpty),
      );
    });

    test('report_only echoes a clamped angle override without a graph', () {
      final plan = planner.plan(
        request(
          preset: DeskewRotatePreset.reportOnlyPreset,
          angleDegrees: 20.0,
        ),
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.ok, isTrue);
      expect(plan.requestedAngleDegrees, 20.0);
      expect(plan.appliedAngleDegrees, 15.0);
      expect(plan.outputDurationSeconds, 2.0);
      expect(
        plan.warnings.map((warning) => warning.code),
        containsAll([
          DeskewRotateWarningCode.angleClamped,
          DeskewRotateWarningCode.reportOnlyEmpty,
        ]),
      );
    });

    test('a 0 degree request emits an empty graph, never rotate=a=0', () {
      final plan = planner.plan(request(angleDegrees: 0.0));
      expect(plan.ok, isTrue);
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.appliedAngleDegrees, 0.0);
      expect(plan.coreFilter.contains('rotate='), isFalse);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(DeskewRotateWarningCode.zeroAngleEmpty),
      );
    });

    test('negative zero is folded and treated as a 0 degree empty graph', () {
      final plan = planner.plan(request(angleDegrees: -0.0));
      expect(plan.appliedAngleDegrees, 0.0);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
    });

    test('angles beyond 15 degrees are clamped with a warning', () {
      final plan = planner.plan(request(angleDegrees: 20.0));
      expect(plan.ok, isTrue);
      expect(plan.appliedAngleDegrees, 15.0);
      expect(plan.angleExpression, 'PI*-15/180');
      expect(
        plan.coreFilter,
        'rotate=a=PI*-15/180:ow=iw:oh=ih:c=black:bilinear=1',
      );
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(DeskewRotateWarningCode.angleClamped),
      );
    });

    test('angles below -15 degrees are clamped to the clockwise bound', () {
      final plan = planner.plan(request(angleDegrees: -27.0));
      expect(plan.appliedAngleDegrees, -15.0);
      expect(plan.angleExpression, 'PI*15/180');
      expect(plan.direction, DeskewRotateDirection.clockwise);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(DeskewRotateWarningCode.angleClamped),
      );
    });

    test('inclusive window endpoints 15 and -15 are not clamped', () {
      final plus = planner.plan(request(angleDegrees: 15.0));
      expect(plus.appliedAngleDegrees, 15.0);
      expect(plus.warnings, isEmpty);
      final minus = planner.plan(request(angleDegrees: -15.0));
      expect(minus.appliedAngleDegrees, -15.0);
      expect(minus.warnings, isEmpty);
    });

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: DeskewRotateOutputIntent.preview,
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
        'deskew_ccw_1deg',
        width: 640,
        height: 360,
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

    test('honesty locks the a= spelling and forbids horizon detection', () {
      final plan = planner.plan(request());
      expect(plan.honesty, contains('a= spelling is PI*<ffmpeg_deg>/180'));
      expect(plan.honesty, contains('positive = counterclockwise'));
      expect(plan.honesty, contains('ffmpeg_deg = -api_deg'));
      expect(plan.honesty, contains('visual clockwise'));
      expect(plan.honesty, contains('does not invent horizon detection'));
      expect(plan.honesty, contains('does not read EXIF'));
      expect(plan.honesty, contains('transpose'));
      expect(plan.honesty, contains('ow=iw:oh=ih'));
      expect(plan.toMarkdown(), contains('Deskew-rotate plan'));
      expect(plan.toMarkdown(), contains('a=PI*-1/180'));
    });

    test('never emits transpose, flips, setpts, atempo or decimal radians', () {
      for (final preset in DeskewRotatePreset.builtInPresets) {
        final plan = planner.plan(request(preset: preset));
        for (final graph in [plan.coreFilter, plan.exportFilterGraph]) {
          expect(graph.contains('transpose'), isFalse);
          expect(graph.contains('hflip'), isFalse);
          expect(graph.contains('vflip'), isFalse);
          expect(graph.contains('setpts'), isFalse);
          expect(graph.contains('atempo'), isFalse);
          expect(graph.contains('a=0.0'), isFalse);
          expect(RegExp(r'a=-?[0-9]+\.[0-9]+').hasMatch(graph), isFalse);
        }
        expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
      }
    });
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 641),
        throwsA(
          isA<DeskewRotateException>().having(
            (error) => error.code,
            'code',
            DeskewRotateErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => request(frameRate: 0.0),
        throwsA(isA<DeskewRotateException>()),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(isA<DeskewRotateException>()),
      );
      expect(
        () => request(durationSeconds: -1.0),
        throwsA(isA<DeskewRotateException>()),
      );
    });

    test('rejects NaN and infinite angles', () {
      expect(
        () => request(angleDegrees: double.nan),
        throwsA(isA<DeskewRotateException>()),
      );
      expect(
        () => request(angleDegrees: double.infinity),
        throwsA(isA<DeskewRotateException>()),
      );
    });

    test('rejects a filter-breaking fill color token', () {
      expect(
        () => request(fillColor: 'black,red'),
        throwsA(isA<DeskewRotateException>()),
      );
      expect(
        () => request(fillColor: 'black:0xFF'),
        throwsA(isA<DeskewRotateException>()),
      );
    });

    test('reportOnly custom presets must use a zero angle', () {
      expect(
        () => DeskewRotatePreset(
          id: 'bad_report',
          nameEn: 'Bad Report',
          nameZh: '错误报告',
          angleDegrees: 1.0,
          reportOnly: true,
        ),
        throwsA(isA<DeskewRotateException>()),
      );
    });

    test('enum fromId rejects unknowns', () {
      expect(
        () => DeskewRotateDirection.fromId('upside_down'),
        throwsA(isA<DeskewRotateException>()),
      );
      expect(
        () => DeskewRotateOutputIntent.fromId('render'),
        throwsA(isA<DeskewRotateException>()),
      );
      expect(
        () => DeskewRotateWarningCode.fromId('nope'),
        throwsA(isA<DeskewRotateException>()),
      );
    });
  });

  group('serialization', () {
    test('preset and request round-trip through canonical JSON', () {
      final original = request(
        angleDegrees: 2.5,
        fillColor: 'blue',
        bilinear: false,
      );
      final restored = DeskewRotateRequest.fromJson(
        jsonDecode(original.toCanonicalJson()),
      );
      expect(restored, original);
      expect(restored.toCanonicalJson(), original.toCanonicalJson());

      final plan = planner.plan(original);
      expect(plan.angleExpression, 'PI*-2.5/180');
      final planRestored = DeskewRotatePlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(planRestored, plan);
      expect(planRestored.toCanonicalJson(), plan.toCanonicalJson());
    });

    test('zero-angle plan round-trips with an empty graph', () {
      final plan = planner.plan(request(angleDegrees: 0.0));
      expect(plan.filterGraph, isEmpty);
      final restored = DeskewRotatePlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(restored.filterGraph, isEmpty);
      expect(restored.ok, isTrue);
      expect(restored.pixelsUnchanged, isTrue);
      expect(restored.toCanonicalJson(), plan.toCanonicalJson());
    });
  });

  group('locked expression helper', () {
    test('compileDeskewRotateExpression nails the a= spelling', () {
      expect(
        compileDeskewRotateExpression(
          angleDegrees: 1.0,
          fillColor: 'black',
          bilinear: true,
        ),
        'rotate=a=PI*-1/180:ow=iw:oh=ih:c=black:bilinear=1',
      );
      expect(
        compileDeskewRotateExpression(
          angleDegrees: -1.0,
          fillColor: 'black',
          bilinear: true,
        ),
        'rotate=a=PI*1/180:ow=iw:oh=ih:c=black:bilinear=1',
      );
      expect(
        lockedAngleExpression(2.0),
        'PI*-2/180',
      );
      expect(ffmpegRotateDegrees(1.0), -1.0);
      expect(ffmpegRotateDegrees(-1.0), 1.0);
      expect(compileDeskewRotateExpression(
        angleDegrees: 0.0,
        fillColor: 'black',
        bilinear: true,
      ), isEmpty);
    });
  });
}
