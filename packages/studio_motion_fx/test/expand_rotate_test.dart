import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = ExpandRotatePlanner();

  ExpandRotateRequest request({
    ExpandRotatePreset preset = ExpandRotatePreset.expandCcw30deg,
    int width = 640,
    int height = 360,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? angleDegrees,
    String? fillColor,
    bool? bilinear,
    ExpandRotateOutputIntent intent = ExpandRotateOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return ExpandRotateRequest(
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
        !graph.contains('rotw') &&
        !graph.contains('roth') &&
        !graph.contains('hypot') &&
        !graph.contains('ow=iw') &&
        !graph.contains('oh=ih') &&
        !RegExp(r'(^|[,\[\]])fade=').hasMatch(graph);
  }

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(ExpandRotatePreset.builtInPresets, hasLength(4));
      expect(ExpandRotatePreset.builtInPresets.map((preset) => preset.id), [
        'expand_ccw_30deg',
        'expand_cw_30deg',
        'expand_ccw_45deg',
        'report_only',
      ]);
      expect(
        ExpandRotatePreset.byId('expand_ccw_30deg'),
        ExpandRotatePreset.expandCcw30deg,
      );
      expect(
        ExpandRotatePreset.byId(' expand_cw_30deg '),
        ExpandRotatePreset.expandCw30deg,
      );
      expect(
        ExpandRotatePreset.byId('expand_ccw_45deg'),
        ExpandRotatePreset.expandCcw45deg,
      );
      expect(
        ExpandRotatePreset.byId('report_only'),
        ExpandRotatePreset.reportOnlyPreset,
      );
      expect(expandRotateReportOnlyId, 'report_only');
      expect(expandRotateReportOnlyId, deskewRotateReportOnlyId);
    });

    test('expand_ccw_30deg is a +30 degree counterclockwise rotate', () {
      const preset = ExpandRotatePreset.expandCcw30deg;
      expect(preset.angleDegrees, 30.0);
      expect(preset.fillColor, 'black');
      expect(preset.bilinear, isTrue);
      expect(preset.reportOnly, isFalse);
      expect(preset.direction, ExpandRotateDirection.counterclockwise);
    });

    test('expand_cw_30deg is a -30 degree clockwise rotate', () {
      const preset = ExpandRotatePreset.expandCw30deg;
      expect(preset.angleDegrees, -30.0);
      expect(preset.direction, ExpandRotateDirection.clockwise);
    });

    test('expand_ccw_45deg is a +45 degree counterclockwise rotate', () {
      const preset = ExpandRotatePreset.expandCcw45deg;
      expect(preset.angleDegrees, 45.0);
      expect(preset.direction, ExpandRotateDirection.counterclockwise);
    });

    test('report_only has a zero angle and empty expression path', () {
      const preset = ExpandRotatePreset.reportOnlyPreset;
      expect(preset.reportOnly, isTrue);
      expect(preset.angleDegrees, 0.0);
      expect(preset.direction, ExpandRotateDirection.none);
    });

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => ExpandRotatePreset.byId('not_a_preset'),
        throwsA(
          isA<ExpandRotateException>().having(
            (error) => error.code,
            'code',
            ExpandRotateErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('bounding box (Phase 30 §2)', () {
    test('evenCeil ceils then lifts odd values by one', () {
      expect(expandRotateEvenCeil(734.2562584212407), 736);
      expect(expandRotateEvenCeil(631.7691453623979), 632);
      expect(expandRotateEvenCeil(707.1067811865476), 708);
      expect(expandRotateEvenCeil(712.0), 712);
      expect(expandRotateEvenCeil(711.1), 712);
      expect(expandRotateEvenCeil(0.0), 0);
    });

    test('640x360 at 15/30/45 degrees matches the documented boxes', () {
      expect(
        expandRotateBoundingBox(width: 640, height: 360, angleDegrees: 15),
        (width: 712, height: 514),
      );
      expect(
        expandRotateBoundingBox(width: 640, height: 360, angleDegrees: 30),
        (width: 736, height: 632),
      );
      expect(
        expandRotateBoundingBox(width: 640, height: 360, angleDegrees: -30),
        (width: 736, height: 632),
      );
      expect(
        expandRotateBoundingBox(width: 640, height: 360, angleDegrees: 45),
        (width: 708, height: 708),
      );
      expect(
        expandRotateBoundingBox(width: 640, height: 360, angleDegrees: -45),
        (width: 708, height: 708),
      );
    });

    test('rejects 0 and |angle| >= 90 for the bounding-box helper', () {
      expect(
        () =>
            expandRotateBoundingBox(width: 640, height: 360, angleDegrees: 0.0),
        throwsA(isA<ExpandRotateException>()),
      );
      expect(
        () => expandRotateBoundingBox(
          width: 640,
          height: 360,
          angleDegrees: 90.0,
        ),
        throwsA(isA<ExpandRotateException>()),
      );
    });
  });

  group('planner filter graphs', () {
    test('expand_ccw_30deg uses PI*-30/180 and even 736x632 literals', () {
      final plan = planner.plan(request());
      expect(
        plan.coreFilter,
        'rotate=a=PI*-30/180:ow=736:oh=632:c=black:bilinear=1',
      );
      expect(
        plan.exportFilterGraph,
        'rotate=a=PI*-30/180:ow=736:oh=632:c=black:bilinear=1,format=yuv420p',
      );
      expect(plan.filterGraph, plan.exportFilterGraph);
      expect(plan.angleExpression, 'PI*-30/180');
      expect(plan.appliedAngleDegrees, 30.0);
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.direction, ExpandRotateDirection.counterclockwise);
      expect(plan.sourceDurationSeconds, 2.0);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.sourceWidth, 640);
      expect(plan.sourceHeight, 360);
      expect(plan.outputWidth, 736);
      expect(plan.outputHeight, 632);
      expect(plan.width, 736);
      expect(plan.height, 632);
      expect(plan.filterNames, ['rotate', 'format']);
      expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
      expect(plan.coreFilter.contains('a=0.52'), isFalse);
      expect(plan.coreFilter.contains('ow=iw'), isFalse);
      expect(plan.coreFilter.contains('rotw'), isFalse);
    });

    test('expand_cw_30deg emits PI*30/180 at the same 736x632 box', () {
      final plan = planner.plan(
        request(preset: ExpandRotatePreset.expandCw30deg),
      );
      expect(
        plan.coreFilter,
        'rotate=a=PI*30/180:ow=736:oh=632:c=black:bilinear=1',
      );
      expect(plan.angleExpression, 'PI*30/180');
      expect(plan.appliedAngleDegrees, -30.0);
      expect(plan.direction, ExpandRotateDirection.clockwise);
      expect(plan.outputWidth, 736);
      expect(plan.outputHeight, 632);
      expect(plan.coreFilter.contains('-PI*'), isFalse);
    });

    test('expand_ccw_45deg emits PI*-45/180 and a 708x708 box', () {
      final plan = planner.plan(
        request(preset: ExpandRotatePreset.expandCcw45deg),
      );
      expect(
        plan.coreFilter,
        'rotate=a=PI*-45/180:ow=708:oh=708:c=black:bilinear=1',
      );
      expect(plan.appliedAngleDegrees, 45.0);
      expect(plan.direction, ExpandRotateDirection.counterclockwise);
      expect(plan.outputWidth, 708);
      expect(plan.outputHeight, 708);
    });

    test('custom fill color and bilinear=false are emitted explicitly', () {
      final plan = planner.plan(
        request(fillColor: '0x0000FF', bilinear: false),
      );
      expect(
        plan.coreFilter,
        'rotate=a=PI*-30/180:ow=736:oh=632:c=0x0000FF:bilinear=0',
      );
      expect(plan.fillColor, '0x0000FF');
      expect(plan.bilinear, isFalse);
    });

    test('report_only emits empty graphs and keeps source size', () {
      final plan = planner.plan(
        request(preset: ExpandRotatePreset.reportOnlyPreset),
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
      expect(plan.outputWidth, 640);
      expect(plan.outputHeight, 360);
      expect(plan.angleSummary, contains('applied=0.0deg'));
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(ExpandRotateWarningCode.reportOnlyEmpty),
      );
    });

    test('report_only echoes a valid angle override and planned box', () {
      final plan = planner.plan(
        request(
          preset: ExpandRotatePreset.reportOnlyPreset,
          angleDegrees: 30.0,
        ),
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.ok, isTrue);
      expect(plan.requestedAngleDegrees, 30.0);
      expect(plan.appliedAngleDegrees, 30.0);
      expect(plan.outputWidth, 736);
      expect(plan.outputHeight, 632);
      expect(plan.angleSummary, contains('planned 736x632'));
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(ExpandRotateWarningCode.reportOnlyEmpty),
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
      expect(plan.outputWidth, 640);
      expect(plan.outputHeight, 360);
      expect(plan.coreFilter.contains('rotate='), isFalse);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(ExpandRotateWarningCode.zeroAngleEmpty),
      );
    });

    test('negative zero is folded and treated as a 0 degree empty graph', () {
      final plan = planner.plan(request(angleDegrees: -0.0));
      expect(plan.appliedAngleDegrees, 0.0);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.ok, isTrue);
    });

    test('90 degrees is rejected, not clamped, and not swapped', () {
      final plan = planner.plan(request(angleDegrees: 90.0));
      expect(plan.ok, isFalse);
      expect(
        plan.errorCode,
        ExpandRotateErrorCode.rightAngleUseOrientationOrFlip,
      );
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.outputWidth, 640);
      expect(plan.outputHeight, 360);
      expect(plan.requestedAngleDegrees, 90.0);
      expect(plan.coreFilter.contains('rotate='), isFalse);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(ExpandRotateWarningCode.rightAngleUseOrientationOrFlip),
      );
    });

    test('negative 90, 180 and 270 are likewise rejected', () {
      for (final angle in [-90.0, 180.0, -180.0, 270.0, -270.0, 90.0001]) {
        final plan = planner.plan(request(angleDegrees: angle));
        expect(plan.ok, isFalse, reason: 'angle $angle');
        expect(
          plan.errorCode,
          ExpandRotateErrorCode.rightAngleUseOrientationOrFlip,
          reason: 'angle $angle',
        );
        expect(plan.filterGraph, isEmpty, reason: 'angle $angle');
        expect(plan.outputWidth, 640);
        expect(plan.outputHeight, 360);
      }
    });

    test('89 degrees is accepted and is not clamped to a smaller window', () {
      final plan = planner.plan(request(angleDegrees: 89.0));
      expect(plan.ok, isTrue);
      expect(plan.appliedAngleDegrees, 89.0);
      expect(plan.appliedFilter, isTrue);
      expect(plan.warnings, isEmpty);
      expect(plan.angleExpression, 'PI*-89/180');
      expect(plan.coreFilter, startsWith('rotate=a=PI*-89/180:ow='));
      expect(plan.outputWidth.isEven, isTrue);
      expect(plan.outputHeight.isEven, isTrue);
      // Must not become a 360x640 (or evenCeil-lifted 362x640) swap.
      expect(plan.outputWidth, isNot(360));
      expect(plan.outputWidth, isNot(362));
    });

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: ExpandRotateOutputIntent.preview,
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
        'expand_ccw_30deg',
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
      expect(plan.honesty, contains('evenCeil'));
      expect(plan.honesty, contains('rotw'));
      expect(plan.toMarkdown(), contains('Expand-rotate plan'));
      expect(plan.toMarkdown(), contains('a=PI*-30/180'));
      expect(plan.toMarkdown(), contains('736x632'));
    });

    test('never emits transpose, flips, setpts, atempo or decimal radians', () {
      for (final preset in ExpandRotatePreset.builtInPresets) {
        final plan = planner.plan(request(preset: preset));
        for (final graph in [plan.coreFilter, plan.exportFilterGraph]) {
          expect(graph.contains('transpose'), isFalse);
          expect(graph.contains('hflip'), isFalse);
          expect(graph.contains('vflip'), isFalse);
          expect(graph.contains('setpts'), isFalse);
          expect(graph.contains('atempo'), isFalse);
          expect(graph.contains('rotw'), isFalse);
          expect(graph.contains('roth'), isFalse);
          expect(graph.contains('hypot'), isFalse);
          expect(graph.contains('ow=iw'), isFalse);
          expect(graph.contains('oh=ih'), isFalse);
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
          isA<ExpandRotateException>().having(
            (error) => error.code,
            'code',
            ExpandRotateErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => request(frameRate: 0.0),
        throwsA(isA<ExpandRotateException>()),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(isA<ExpandRotateException>()),
      );
      expect(
        () => request(durationSeconds: -1.0),
        throwsA(isA<ExpandRotateException>()),
      );
    });

    test('rejects NaN and infinite angles at request construction', () {
      expect(
        () => request(angleDegrees: double.nan),
        throwsA(isA<ExpandRotateException>()),
      );
      expect(
        () => request(angleDegrees: double.infinity),
        throwsA(isA<ExpandRotateException>()),
      );
    });

    test('rejects a filter-breaking fill color token', () {
      expect(
        () => request(fillColor: 'black,red'),
        throwsA(isA<ExpandRotateException>()),
      );
      expect(
        () => request(fillColor: 'black:0xFF'),
        throwsA(isA<ExpandRotateException>()),
      );
    });

    test('reportOnly custom presets must use a zero angle', () {
      expect(
        () => ExpandRotatePreset(
          id: 'bad_report',
          nameEn: 'Bad Report',
          nameZh: '错误报告',
          angleDegrees: 30.0,
          reportOnly: true,
        ),
        throwsA(isA<ExpandRotateException>()),
      );
    });

    test('enum fromId rejects unknowns', () {
      expect(
        () => ExpandRotateDirection.fromId('upside_down'),
        throwsA(isA<ExpandRotateException>()),
      );
      expect(
        () => ExpandRotateOutputIntent.fromId('render'),
        throwsA(isA<ExpandRotateException>()),
      );
      expect(
        () => ExpandRotateWarningCode.fromId('nope'),
        throwsA(isA<ExpandRotateException>()),
      );
    });
  });

  group('serialization', () {
    test('preset and request round-trip through canonical JSON', () {
      final original = request(
        angleDegrees: 15.0,
        fillColor: 'blue',
        bilinear: false,
      );
      final restored = ExpandRotateRequest.fromJson(
        jsonDecode(original.toCanonicalJson()),
      );
      expect(restored, original);
      expect(restored.toCanonicalJson(), original.toCanonicalJson());

      final plan = planner.plan(original);
      expect(plan.angleExpression, 'PI*-15/180');
      expect(plan.outputWidth, 712);
      expect(plan.outputHeight, 514);
      final planRestored = ExpandRotatePlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(planRestored, plan);
      expect(planRestored.toCanonicalJson(), plan.toCanonicalJson());
    });

    test('zero-angle and 90-degree plans round-trip with empty graphs', () {
      final zero = planner.plan(request(angleDegrees: 0.0));
      expect(zero.filterGraph, isEmpty);
      final zeroRestored = ExpandRotatePlan.fromJson(
        jsonDecode(zero.toCanonicalJson()),
      );
      expect(zeroRestored.filterGraph, isEmpty);
      expect(zeroRestored.ok, isTrue);
      expect(zeroRestored.pixelsUnchanged, isTrue);
      expect(zeroRestored.toCanonicalJson(), zero.toCanonicalJson());

      final right = planner.plan(request(angleDegrees: 90.0));
      expect(right.ok, isFalse);
      final rightRestored = ExpandRotatePlan.fromJson(
        jsonDecode(right.toCanonicalJson()),
      );
      expect(rightRestored.ok, isFalse);
      expect(
        rightRestored.errorCode,
        ExpandRotateErrorCode.rightAngleUseOrientationOrFlip,
      );
      expect(rightRestored.filterGraph, isEmpty);
      expect(rightRestored.toCanonicalJson(), right.toCanonicalJson());
    });
  });

  group('locked expression helper', () {
    test(
      'compileExpandRotateExpression nails the a= spelling and literals',
      () {
        expect(
          compileExpandRotateExpression(
            angleDegrees: 30.0,
            outputWidth: 736,
            outputHeight: 632,
            fillColor: 'black',
            bilinear: true,
          ),
          'rotate=a=PI*-30/180:ow=736:oh=632:c=black:bilinear=1',
        );
        expect(
          compileExpandRotateExpression(
            angleDegrees: -30.0,
            outputWidth: 736,
            outputHeight: 632,
            fillColor: 'black',
            bilinear: true,
          ),
          'rotate=a=PI*30/180:ow=736:oh=632:c=black:bilinear=1',
        );
        expect(expandRotateLockedAngleExpression(45.0), 'PI*-45/180');
        expect(expandRotateFfmpegDegrees(30.0), -30.0);
        expect(expandRotateFfmpegDegrees(-30.0), 30.0);
        expect(
          compileExpandRotateExpression(
            angleDegrees: 0.0,
            outputWidth: 640,
            outputHeight: 360,
            fillColor: 'black',
            bilinear: true,
          ),
          isEmpty,
        );
      },
    );
  });
}
