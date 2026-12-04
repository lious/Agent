import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = SocialFitPlanner();

  SocialFitRequest request({
    SocialFitPreset preset = SocialFitPreset.youtubeLetterbox,
    int sourceWidth = 320,
    int sourceHeight = 180,
    int? width,
    int? height,
    SocialFitAspect? targetAspect,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    NormalizedRect? reframeWindow,
    SocialFitRgb? padColor,
    int? blurLumaRadius,
    int? blurLumaPower,
    SocialFitOutputIntent intent = SocialFitOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
    PlatformSafeZoneId? safeZonePlatformId,
  }) {
    return SocialFitRequest(
      preset: preset,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      width: width,
      height: height,
      targetAspect: targetAspect,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      reframeWindow: reframeWindow,
      padColor: padColor,
      blurLumaRadius: blurLumaRadius,
      blurLumaPower: blurLumaPower,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
      safeZonePlatformId: safeZonePlatformId,
    );
  }

  bool usesOnlyVerifiedFilters(String graph) {
    const verified = {
      'scale',
      'crop',
      'pad',
      'boxblur',
      'split',
      'overlay',
      'format',
      'select',
    };
    final names = RegExp(r'[A-Za-z][A-Za-z0-9_]*')
        .allMatches(graph)
        .map((match) {
          return match.group(0)!;
        });
    // Labels like vout / fg / bg / fgfit / bgblur and numeric args are
    // not filter names. Compare only tokens that precede '=' or sit at
    // a chain boundary after ',' / ';' / ']'.
    final filterNames = RegExp(
      r'(?:^|[,;[\]])([A-Za-z][A-Za-z0-9_]*)(?==|,|\[|$)',
    ).allMatches(graph).map((match) => match.group(1)!);
    for (final name in filterNames) {
      if (name == 'n' || name == 'eq') {
        continue;
      }
      if (!verified.contains(name)) {
        return false;
      }
    }
    return names.isNotEmpty;
  }

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(SocialFitPreset.builtInPresets, hasLength(4));
      expect(SocialFitPreset.builtInPresets.map((preset) => preset.id), [
        'youtube_letterbox',
        'shorts_blur_fill',
        'feed_center_crop',
        'square_pad',
      ]);
      expect(
        SocialFitPreset.byId('youtube_letterbox'),
        SocialFitPreset.youtubeLetterbox,
      );
      expect(
        SocialFitPreset.byId(' shorts_blur_fill '),
        SocialFitPreset.shortsBlurFill,
      );
      expect(
        SocialFitPreset.byId('feed_center_crop'),
        SocialFitPreset.feedCenterCrop,
      );
      expect(SocialFitPreset.byId('square_pad'), SocialFitPreset.squarePad);
    });

    test('youtube_letterbox pads the full picture into 16:9', () {
      const preset = SocialFitPreset.youtubeLetterbox;
      expect(preset.mode, SocialFitMode.letterbox);
      expect(preset.targetAspect, SocialFitAspect.landscape16x9);
      expect(preset.defaultWidth, 1920);
      expect(preset.defaultHeight, 1080);
      expect(preset.padColor, SocialFitRgb.black);
      expect(preset.targetAspect.admittedAspect, AdmittedAspects.source16x9);
    });

    test('shorts_blur_fill is a 16:9-to-9:16 boxblur fill', () {
      const preset = SocialFitPreset.shortsBlurFill;
      expect(preset.mode, SocialFitMode.blurFill);
      expect(preset.targetAspect, SocialFitAspect.portrait9x16);
      expect(preset.defaultWidth, 1080);
      expect(preset.defaultHeight, 1920);
      expect(preset.blurLumaRadius, 24);
      expect(preset.blurLumaPower, 2);
      expect(preset.targetAspect.admittedAspect, AdmittedAspects.nineBySixteen);
    });

    test('feed_center_crop defaults to a 1:1 centered crop', () {
      const preset = SocialFitPreset.feedCenterCrop;
      expect(preset.mode, SocialFitMode.centerCrop);
      expect(preset.targetAspect, SocialFitAspect.square1x1);
      expect(preset.defaultWidth, 1080);
      expect(preset.defaultHeight, 1080);
      expect(preset.targetAspect.admittedAspect, AdmittedAspects.oneByOne);
    });

    test('square_pad letterboxes into 1:1 without cropping the subject', () {
      const preset = SocialFitPreset.squarePad;
      expect(preset.mode, SocialFitMode.letterbox);
      expect(preset.targetAspect, SocialFitAspect.square1x1);
      expect(preset.defaultWidth, 1080);
      expect(preset.defaultHeight, 1080);
      final plan = planner.plan(
        request(preset: preset, width: 320, height: 320),
      );
      expect(
        plan.layout.sourceCrop,
        SocialFitRect(x: 0, y: 0, width: 320, height: 180),
      );
      expect(
        plan.layout.contentRect,
        SocialFitRect(x: 0, y: 70, width: 320, height: 180),
      );
      expect(plan.layout.padTop, 70);
      expect(plan.layout.padBottom, 70);
      expect(plan.layout.padLeft, 0);
      expect(plan.layout.padRight, 0);
      expect(
        plan.exportFilterGraph,
        contains('pad=320:320:0:70:color=0x000000'),
      );
      expect(plan.exportFilterGraph, isNot(contains('crop=')));
    });

    test('each built-in preset survives canonical JSON round-trip', () {
      for (final preset in SocialFitPreset.builtInPresets) {
        final encoded = preset.toCanonicalJson();
        final restored = SocialFitPreset.fromJson(jsonDecode(encoded));
        expect(restored, preset);
        expect(restored.toCanonicalJson(), encoded);
      }
    });

    test('byId rejects an empty or unknown id', () {
      expect(
        () => SocialFitPreset.byId(''),
        throwsA(
          isA<SocialFitException>().having(
            (error) => error.code,
            'code',
            SocialFitErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => SocialFitPreset.byId('not_a_preset'),
        throwsA(
          isA<SocialFitException>().having(
            (error) => error.code,
            'code',
            SocialFitErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('parameter guardrails', () {
    test('rejects odd dimensions, non-finite numbers and aspect mismatch', () {
      expect(
        () => request(width: 321, height: 180),
        throwsA(isA<SocialFitException>()),
      );
      expect(
        () => request(sourceWidth: 319, sourceHeight: 180),
        throwsA(isA<SocialFitException>()),
      );
      expect(
        () => request(durationSeconds: double.nan),
        throwsA(
          isA<SocialFitException>().having(
            (error) => error.code,
            'code',
            SocialFitErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => request(frameRate: double.infinity),
        throwsA(isA<SocialFitException>()),
      );
      expect(
        () => request(
          preset: SocialFitPreset.youtubeLetterbox,
          width: 320,
          height: 320,
        ),
        throwsA(
          isA<SocialFitException>().having(
            (error) => error.code,
            'code',
            SocialFitErrorCode.aspectMismatch,
          ),
        ),
      );
    });

    test('folds -0.0 on duration and reframe-window origin', () {
      final planned = planner.plan(
        request(
          durationSeconds: -0.0 + 2.0,
          reframeWindow: NormalizedRect(-0.0, -0.0, 1.0, 1.0),
        ),
      );
      expect(planned.request.durationSeconds, 2.0);
      expect(planned.request.durationSeconds.isNegative, isFalse);
      expect(planned.outputDurationSeconds.isNegative, isFalse);
      expect(planned.request.reframeWindow!.x, 0.0);
      expect(planned.request.reframeWindow!.x.isNegative, isFalse);
    });

    test('rejects a reframe window that shrinks below 2x2', () {
      expect(
        () => planner.plan(
          request(reframeWindow: NormalizedRect(0.0, 0.0, 0.001, 0.001)),
        ),
        throwsA(
          isA<SocialFitException>().having(
            (error) => error.code,
            'code',
            SocialFitErrorCode.invalidReframeWindow,
          ),
        ),
      );
    });
  });

  group('geometry and graphs', () {
    test('youtube_letterbox pillarboxes a 1:1 source into 16:9', () {
      final plan = planner.plan(
        request(sourceWidth: 180, sourceHeight: 180, width: 320, height: 180),
      );
      expect(plan.width, 320);
      expect(plan.height, 180);
      expect(plan.outputDurationSeconds, 2.0);
      expect(
        plan.layout.contentRect,
        SocialFitRect(x: 70, y: 0, width: 180, height: 180),
      );
      expect(plan.layout.padLeft, 70);
      expect(plan.layout.padRight, 70);
      expect(plan.layout.hasPad, isTrue);
      expect(
        plan.exportFilterGraph,
        contains('pad=320:180:70:0:color=0x000000'),
      );
      expect(plan.exportFilterGraph, isNot(contains('crop=')));
      expect(plan.exportFilterGraph, endsWith('[vout]'));
      expect(plan.exportPixelFormat, 'yuv420p');
    });

    test('same-aspect letterbox scales without inventing pads or a crop', () {
      final plan = planner.plan(request(width: 640, height: 360));
      expect(plan.layout.hasPad, isFalse);
      expect(
        plan.layout.contentRect,
        SocialFitRect(x: 0, y: 0, width: 640, height: 360),
      );
      expect(plan.exportFilterGraph, contains('scale=640:360:flags=bicubic'));
      expect(plan.exportFilterGraph, isNot(contains('pad=')));
      expect(plan.exportFilterGraph, isNot(contains('crop=')));
      expect(plan.exportFilterGraph, isNot(contains('boxblur')));
    });

    test('feed_center_crop cuts a 16:9 source to exact 1:1', () {
      final plan = planner.plan(
        request(
          preset: SocialFitPreset.feedCenterCrop,
          width: 180,
          height: 180,
        ),
      );
      expect(
        plan.layout.coverCrop,
        SocialFitRect(x: 70, y: 0, width: 180, height: 180),
      );
      expect(
        plan.layout.contentRect,
        SocialFitRect(x: 0, y: 0, width: 180, height: 180),
      );
      expect(plan.layout.hasPad, isFalse);
      expect(plan.exportFilterGraph, contains('crop=180:180:70:0'));
      expect(plan.exportFilterGraph, isNot(contains('pad=')));
      expect(plan.width, 180);
      expect(plan.height, 180);
    });

    test('feed_center_crop can be retargeted to 4:5', () {
      final plan = planner.plan(
        request(
          preset: SocialFitPreset.feedCenterCrop,
          targetAspect: SocialFitAspect.portrait4x5,
          width: 144,
          height: 180,
        ),
      );
      expect(plan.request.targetAspect, SocialFitAspect.portrait4x5);
      expect(
        plan.request.targetAspect.admittedAspect,
        AdmittedAspects.fourByFive,
      );
      expect(
        plan.layout.coverCrop,
        SocialFitRect(x: 88, y: 0, width: 144, height: 180),
      );
      expect(plan.exportFilterGraph, contains('crop=144:180:88:0'));
      expect(plan.width, 144);
      expect(plan.height, 180);
    });

    test('shorts_blur_fill emits split, boxblur and overlay at 9:16', () {
      final plan = planner.plan(
        request(
          preset: SocialFitPreset.shortsBlurFill,
          width: 180,
          height: 320,
        ),
      );
      expect(
        plan.layout.contentRect,
        SocialFitRect(x: 0, y: 110, width: 180, height: 100),
      );
      expect(plan.layout.padTop, 110);
      expect(plan.layout.padBottom, 110);
      expect(plan.layout.hasPad, isTrue);
      expect(plan.appliedBlurLumaRadius, 24);
      expect(plan.appliedBlurLumaPower, 2);
      expect(plan.exportFilterGraph, contains('split=2'));
      expect(
        plan.exportFilterGraph,
        contains(
          'boxblur=luma_radius=24:luma_power=2:chroma_radius=24:chroma_power=2',
        ),
      );
      expect(plan.exportFilterGraph, contains('overlay=0:110'));
      expect(plan.exportFilterGraph, contains('scale=180:100:flags=bicubic'));
      expect(plan.exportFilterGraph, contains('format=yuv420p'));
      expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
    });

    test('same-aspect blur-fill does not invent a blur background', () {
      final plan = planner.plan(
        request(
          preset: SocialFitPreset.shortsBlurFill,
          sourceWidth: 180,
          sourceHeight: 320,
          width: 180,
          height: 320,
        ),
      );
      expect(plan.layout.hasPad, isFalse);
      expect(plan.appliedBlurLumaRadius, 0);
      expect(plan.exportFilterGraph, isNot(contains('boxblur')));
      expect(plan.exportFilterGraph, isNot(contains('split=')));
      expect(plan.exportFilterGraph, isNot(contains('crop=')));
      expect(plan.exportFilterGraph, isNot(contains('pad=')));
      expect(plan.exportFilterGraph, contains('format=yuv420p'));
    });

    test('without a reframe window the planner does not invent tracking', () {
      final plan = planner.plan(
        request(
          preset: SocialFitPreset.feedCenterCrop,
          width: 180,
          height: 180,
        ),
      );
      expect(plan.layout.usedReframeWindow, isFalse);
      expect(
        plan.layout.sourceCrop,
        SocialFitRect(x: 0, y: 0, width: 320, height: 180),
      );
      expect(plan.honesty, socialFitHonesty);
      expect(plan.honesty, contains('does not invent a tracking window'));
      expect(plan.toMarkdown(), contains('none (centered fallback)'));
    });

    test('a caller-supplied reframe window is used as the source ROI', () {
      final plan = planner.plan(
        request(
          preset: SocialFitPreset.squarePad,
          width: 320,
          height: 320,
          reframeWindow: NormalizedRect(0.25, 0.0, 0.5, 1.0),
        ),
      );
      expect(plan.layout.usedReframeWindow, isTrue);
      // 0.25*320=80, 0.5*320=160, full height 180.
      expect(
        plan.layout.sourceCrop,
        SocialFitRect(x: 80, y: 0, width: 160, height: 180),
      );
      expect(plan.exportFilterGraph, contains('crop=160:180:80:0'));
      expect(plan.toMarkdown(), contains('caller-supplied'));
    });

    test('duration is preserved and the graph never retimes the source', () {
      final plan = planner.plan(
        request(
          preset: SocialFitPreset.shortsBlurFill,
          width: 180,
          height: 320,
          durationSeconds: 2.5,
        ),
      );
      expect(plan.outputDurationSeconds, 2.5);
      expect(plan.exportFilterGraph, isNot(contains('trim=')));
      expect(plan.exportFilterGraph, isNot(contains('setpts')));
      expect(plan.exportFilterGraph, isNot(contains('fps=')));
      expect(plan.exportFilterGraph, isNot(contains('atrim')));
    });

    test(
      'preview and export graphs differ only by pixel format and select',
      () {
        final exportPlan = planner.plan(
          request(
            width: 320,
            height: 180,
            intent: SocialFitOutputIntent.export,
          ),
        );
        final previewPlan = planner.plan(
          request(
            width: 320,
            height: 180,
            intent: SocialFitOutputIntent.preview,
            generatePreviewFrame: true,
            previewFrameIndex: 3,
          ),
        );
        expect(exportPlan.filterGraph, exportPlan.exportFilterGraph);
        expect(previewPlan.filterGraph, previewPlan.previewFilterGraph);
        expect(exportPlan.outputPixelFormat, 'yuv420p');
        expect(previewPlan.outputPixelFormat, 'rgb24');
        expect(previewPlan.previewFilterGraph, contains("select='eq(n,3)'"));
        expect(exportPlan.exportFilterGraph, isNot(contains('select=')));
        expect(previewPlan.previewFilterGraph, contains('format=rgb24'));
      },
    );

    test('plan JSON is canonical, deterministic and round-trips', () {
      final plan = planner.plan(
        request(
          preset: SocialFitPreset.shortsBlurFill,
          width: 180,
          height: 320,
        ),
      );
      final again = planner.plan(
        request(
          preset: SocialFitPreset.shortsBlurFill,
          width: 180,
          height: 320,
        ),
      );
      expect(plan.toCanonicalJson(), again.toCanonicalJson());
      expect(plan.exportFilterGraph, again.exportFilterGraph);
      final restored = SocialFitPlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(restored, plan);
      expect(restored.toCanonicalJson(), plan.toCanonicalJson());
      expect(plan.toMarkdown(), contains('# Social Fit Plan'));
      expect(plan.toMarkdown(), contains('shorts_blur_fill'));
      expect(plan.toMarkdown(), contains('180x320'));
    });

    test('clamps boxblur radius on a tiny frame and reports a warning', () {
      final plan = planner.plan(
        request(
          preset: SocialFitPreset.shortsBlurFill,
          sourceWidth: 32,
          sourceHeight: 18,
          width: 18,
          height: 32,
          blurLumaRadius: 24,
        ),
      );
      expect(plan.appliedBlurLumaRadius, lessThan(24));
      expect(plan.appliedBlurLumaRadius, 8);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(SocialFitWarningCode.blurRadiusClamped),
      );
    });

    test('safe-zone metadata is reported only when the aspect matches', () {
      final matched = planner.plan(
        request(
          preset: SocialFitPreset.shortsBlurFill,
          width: 180,
          height: 320,
          safeZonePlatformId: PlatformSafeZoneId.youtubeShorts,
        ),
      );
      expect(matched.outputSafeRect, isNotNull);
      final expectedSafe = PlatformSafeZoneSpec.of(
        PlatformSafeZoneId.youtubeShorts,
      ).insets.safeRect;
      expect(matched.outputSafeRect!.x, expectedSafe.x);
      expect(matched.outputSafeRect!.y, expectedSafe.y);
      expect(matched.outputSafeRect!.width, expectedSafe.width);
      expect(matched.outputSafeRect!.height, expectedSafe.height);
      final mismatched = planner.plan(
        request(
          width: 320,
          height: 180,
          safeZonePlatformId: PlatformSafeZoneId.youtubeShorts,
        ),
      );
      expect(mismatched.outputSafeRect, isNull);
      expect(
        mismatched.warnings.map((warning) => warning.code),
        contains(SocialFitWarningCode.safeZoneAspectMismatch),
      );
    });

    test('custom pad color is written as a verified pad color literal', () {
      final plan = planner.plan(
        request(
          sourceWidth: 180,
          sourceHeight: 180,
          width: 320,
          height: 180,
          padColor: SocialFitRgb(r: 16, g: 32, b: 48),
        ),
      );
      expect(plan.appliedPadColor.ffmpegColor, '0x102030');
      expect(plan.exportFilterGraph, contains('color=0x102030'));
      expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
    });
  });
}
