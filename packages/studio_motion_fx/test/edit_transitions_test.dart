import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = EditTransitionPlanner();

  List<EditTransitionClip> twoClips({
    double firstDuration = 2.0,
    double secondDuration = 2.0,
  }) {
    return [
      EditTransitionClip(id: 'clip_a', inPoint: 0.0, outPoint: firstDuration),
      EditTransitionClip(id: 'clip_b', inPoint: 0.0, outPoint: secondDuration),
    ];
  }

  EditTransitionRequest request({
    EditTransitionPreset preset = EditTransitionPreset.youtubeDissolve,
    List<EditTransitionClip>? clips,
    int width = 320,
    int height = 240,
    double frameRate = 30.0,
    double? durationSeconds,
    bool? acrossfadeEnabled,
    EditTransitionOutputIntent intent = EditTransitionOutputIntent.export,
    bool includeAudio = true,
    bool generatePreviewFrame = true,
    int previewFrameIndex = 0,
  }) {
    return EditTransitionRequest(
      preset: preset,
      clips: clips ?? twoClips(),
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      acrossfadeEnabled: acrossfadeEnabled,
      intent: intent,
      includeAudio: includeAudio,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(EditTransitionPreset.builtInPresets, hasLength(4));
      expect(EditTransitionPreset.builtInPresets.map((preset) => preset.id), [
        'youtube_dissolve',
        'film_dip_black',
        'social_whip_cut',
        'podcast_soft_fade',
      ]);
      expect(
        EditTransitionPreset.byId('youtube_dissolve'),
        EditTransitionPreset.youtubeDissolve,
      );
      expect(
        EditTransitionPreset.byId(' film_dip_black '),
        EditTransitionPreset.filmDipBlack,
      );
      expect(
        EditTransitionPreset.byId('social_whip_cut'),
        EditTransitionPreset.socialWhipCut,
      );
      expect(
        EditTransitionPreset.byId('podcast_soft_fade'),
        EditTransitionPreset.podcastSoftFade,
      );
    });

    test('youtube_dissolve is a 0.80s linear fade with hsin acrossfade', () {
      const preset = EditTransitionPreset.youtubeDissolve;
      expect(preset.transition, EditTransitionXfade.fade);
      expect(preset.durationSeconds, 0.80);
      expect(preset.acrossfadeEnabled, isTrue);
      expect(preset.curve1, EditTransitionAudioCurve.hsin);
      expect(preset.curve2, EditTransitionAudioCurve.hsin);
    });

    test('film_dip_black is a 1.50s fadeblack with linear acrossfade', () {
      const preset = EditTransitionPreset.filmDipBlack;
      expect(preset.transition, EditTransitionXfade.fadeblack);
      expect(preset.durationSeconds, 1.50);
      expect(preset.acrossfadeEnabled, isTrue);
      expect(preset.curve1, EditTransitionAudioCurve.tri);
      expect(preset.curve2, EditTransitionAudioCurve.tri);
    });

    test('social_whip_cut is a 0.20s slideleft with short acrossfade', () {
      const preset = EditTransitionPreset.socialWhipCut;
      expect(preset.transition, EditTransitionXfade.slideleft);
      expect(preset.durationSeconds, 0.20);
      expect(preset.acrossfadeEnabled, isTrue);
      expect(preset.curve1, EditTransitionAudioCurve.tri);
    });

    test('podcast_soft_fade is a shorter 0.40s fade than youtube_dissolve', () {
      const preset = EditTransitionPreset.podcastSoftFade;
      expect(preset.transition, EditTransitionXfade.fade);
      expect(preset.durationSeconds, 0.40);
      expect(
        preset.durationSeconds,
        lessThan(EditTransitionPreset.youtubeDissolve.durationSeconds),
      );
      expect(preset.curve1, EditTransitionAudioCurve.hsin);
    });

    test('each built-in preset survives canonical JSON round-trip', () {
      for (final preset in EditTransitionPreset.builtInPresets) {
        final encoded = preset.toCanonicalJson();
        final restored = EditTransitionPreset.fromJson(jsonDecode(encoded));
        expect(restored, preset);
        expect(restored.toCanonicalJson(), encoded);
      }
    });

    test('byId rejects an empty or unknown id', () {
      expect(
        () => EditTransitionPreset.byId(''),
        throwsA(
          isA<EditTransitionException>().having(
            (error) => error.code,
            'code',
            EditTransitionErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => EditTransitionPreset.byId('not_a_preset'),
        throwsA(
          isA<EditTransitionException>().having(
            (error) => error.code,
            'code',
            EditTransitionErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('parameter guardrails', () {
    test('accepts a custom verified transition and validated parameters', () {
      final preset = EditTransitionPreset(
        id: 'custom_wipe',
        nameEn: 'Custom Wipe',
        nameZh: '自定义擦除',
        transition: EditTransitionXfade.wipeleft,
        durationSeconds: 0.5,
        acrossfadeEnabled: false,
        curve1: EditTransitionAudioCurve.tri,
        curve2: EditTransitionAudioCurve.tri,
      );
      final plan = planner.plan(request(preset: preset, includeAudio: true));
      expect(plan.exportFilterGraph, contains('xfade=transition=wipeleft'));
      expect(plan.audioFilterGraph, contains('concat=n=2:v=0:a=1'));
      expect(plan.audioFilterGraph, isNot(contains('acrossfade')));
    });

    test('rejects an unverified xfade name and out-of-range duration', () {
      expect(
        () => EditTransitionXfade.fromId('not_a_real_transition'),
        throwsA(isA<EditTransitionException>()),
      );
      expect(
        () => EditTransitionPreset(
          id: 'bad',
          nameEn: 'Bad',
          nameZh: '坏',
          transition: EditTransitionXfade.fade,
          durationSeconds: 0.0,
        ),
        throwsA(isA<EditTransitionException>()),
      );
      expect(
        () => EditTransitionPreset(
          id: 'bad',
          nameEn: 'Bad',
          nameZh: '坏',
          transition: EditTransitionXfade.fade,
          durationSeconds: double.nan,
        ),
        throwsA(isA<EditTransitionException>()),
      );
    });

    test('rejects odd dimensions, duplicate ids and a single clip', () {
      expect(
        () => request(width: 321),
        throwsA(isA<EditTransitionException>()),
      );
      expect(
        () => request(
          clips: [
            EditTransitionClip(id: 'same', inPoint: 0, outPoint: 2),
            EditTransitionClip(id: 'same', inPoint: 0, outPoint: 2),
          ],
        ),
        throwsA(isA<EditTransitionException>()),
      );
      expect(
        () => EditTransitionRequest(
          preset: EditTransitionPreset.youtubeDissolve,
          clips: [EditTransitionClip(id: 'only', inPoint: 0, outPoint: 2)],
          width: 320,
          height: 240,
        ),
        throwsA(isA<EditTransitionException>()),
      );
    });

    test('folds -0.0 on in-point and duration override', () {
      final clip = EditTransitionClip(id: 'a', inPoint: -0.0, outPoint: 2.0);
      expect(clip.inPoint, 0.0);
      expect(clip.inPoint.isNegative, isFalse);
      final planned = planner.plan(
        request(
          clips: [
            clip,
            EditTransitionClip(id: 'b', inPoint: 0, outPoint: 2),
          ],
          durationSeconds: 0.5,
        ),
      );
      expect(planned.request.durationSeconds, 0.5);
      expect(planned.toCanonicalJson(), isNot(contains('-0.0')));
    });

    test('rejects a reversed or empty in/out window', () {
      expect(
        () => EditTransitionClip(id: 'a', inPoint: 2.0, outPoint: 2.0),
        throwsA(isA<EditTransitionException>()),
      );
      expect(
        () => EditTransitionClip(id: 'a', inPoint: 2.0, outPoint: 1.0),
        throwsA(isA<EditTransitionException>()),
      );
    });
  });

  group('planner filter graphs and timing', () {
    test('youtube_dissolve compiles xfade fade and hsin acrossfade', () {
      final plan = planner.plan(request());
      expect(plan.appliedDurationSeconds, 0.80);
      expect(plan.outputDurationSeconds, 3.20);
      expect(plan.seams, hasLength(1));
      expect(plan.seams.single.offsetSeconds, 1.20);
      expect(plan.seams.single.startSeconds, 1.20);
      expect(plan.seams.single.midpointSeconds, 1.60);
      expect(plan.seams.single.endSeconds, 2.00);
      expect(
        plan.exportFilterGraph,
        contains('xfade=transition=fade:duration=0.8000:offset=1.2000'),
      );
      expect(plan.exportFilterGraph, contains('format=yuv420p[vout]'));
      expect(
        plan.audioFilterGraph,
        contains(
          'acrossfade=duration=0.8000:overlap=1:curve1=hsin:curve2=hsin[aout]',
        ),
      );
      expect(plan.filterGraph, contains(plan.audioFilterGraph));
      expect(plan.wasShortened, isFalse);
      expect(plan.warnings, isEmpty);
    });

    test('film_dip_black, whip and podcast use their own timings', () {
      final dip = planner.plan(
        request(preset: EditTransitionPreset.filmDipBlack),
      );
      expect(dip.appliedDurationSeconds, 1.50);
      expect(dip.outputDurationSeconds, 2.50);
      expect(dip.seams.single.offsetSeconds, 0.50);
      expect(dip.exportFilterGraph, contains('xfade=transition=fadeblack'));
      expect(dip.audioFilterGraph, contains('curve1=tri:curve2=tri'));

      final whip = planner.plan(
        request(preset: EditTransitionPreset.socialWhipCut),
      );
      expect(whip.appliedDurationSeconds, 0.20);
      expect(whip.outputDurationSeconds, 3.80);
      expect(whip.seams.single.offsetSeconds, 1.80);
      expect(whip.exportFilterGraph, contains('xfade=transition=slideleft'));

      final podcast = planner.plan(
        request(preset: EditTransitionPreset.podcastSoftFade),
      );
      expect(podcast.appliedDurationSeconds, 0.40);
      expect(podcast.outputDurationSeconds, 3.60);
      expect(podcast.seams.single.offsetSeconds, 1.60);
      expect(podcast.exportFilterGraph, contains('xfade=transition=fade'));
    });

    test('identical requests compile to byte-identical graphs', () {
      final first = planner.plan(request());
      final second = planner.plan(request());
      expect(first, second);
      expect(first.exportFilterGraph, second.exportFilterGraph);
      expect(first.previewFilterGraph, second.previewFilterGraph);
      expect(first.audioFilterGraph, second.audioFilterGraph);
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expect(first.toMarkdown(), second.toMarkdown());
    });

    test('preview graph uses rgb24 and an optional select frame', () {
      final plan = planner.plan(
        request(
          intent: EditTransitionOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 12,
        ),
      );
      expect(plan.outputPixelFormat, 'rgb24');
      expect(plan.previewFilterGraph, contains('format=rgb24'));
      expect(plan.previewFilterGraph, contains("select='eq(n,12)'"));
      expect(plan.previewFilterGraph, isNot(contains('yuv420p')));
      expect(plan.filterGraph, plan.previewFilterGraph);
    });

    test('audio can be omitted or hard-joined with concat', () {
      final silent = planner.plan(request(includeAudio: false));
      expect(silent.audioFilterGraph, isEmpty);
      expect(silent.exportFilterGraph, isNot(contains('acrossfade')));
      expect(silent.exportFilterGraph, isNot(contains('[aout]')));

      final hard = planner.plan(request(acrossfadeEnabled: false));
      expect(hard.audioFilterGraph, contains('concat=n=2:v=0:a=1[aout]'));
      expect(hard.audioFilterGraph, isNot(contains('acrossfade')));
    });

    test('three clips chain xfade offsets and acrossfade labels', () {
      final plan = planner.plan(
        request(
          clips: [
            EditTransitionClip(id: 'a', inPoint: 1.0, outPoint: 3.0),
            EditTransitionClip(id: 'b', inPoint: 0.0, outPoint: 2.0),
            EditTransitionClip(id: 'c', inPoint: 0.5, outPoint: 2.5),
          ],
        ),
      );
      expect(plan.seams, hasLength(2));
      expect(plan.seams[0].offsetSeconds, 1.20);
      expect(plan.seams[1].offsetSeconds, 2.40);
      expect(plan.outputDurationSeconds, 4.40);
      expect(plan.exportFilterGraph, contains('[v0][v1]xfade='));
      expect(plan.exportFilterGraph, contains('[vx1][v2]xfade='));
      expect(plan.exportFilterGraph, contains('offset=1.2000'));
      expect(plan.exportFilterGraph, contains('offset=2.4000'));
      expect(plan.audioFilterGraph, contains('[a0][a1]acrossfade='));
      expect(plan.audioFilterGraph, contains('[ax1][a2]acrossfade='));
      expect(plan.exportFilterGraph, contains('trim=start=1.0000:end=3.0000'));
    });

    test('short handles warn and shorten instead of going negative', () {
      final plan = planner.plan(
        request(clips: twoClips(firstDuration: 0.50, secondDuration: 0.50)),
      );
      expect(plan.appliedDurationSeconds, 0.50);
      expect(plan.wasShortened, isTrue);
      expect(plan.seams.single.offsetSeconds, 0.0);
      expect(plan.outputDurationSeconds, 0.50);
      expect(
        plan.warnings.map((warning) => warning.code),
        containsAll([
          EditTransitionWarningCode.transitionShortened,
          EditTransitionWarningCode.transitionConsumesEntireClip,
        ]),
      );
    });

    test('handles shorter than the minimum duration throw', () {
      expect(
        () => planner.plan(
          request(
            clips: twoClips(firstDuration: 0.0004, secondDuration: 0.0004),
          ),
        ),
        throwsA(
          isA<EditTransitionException>().having(
            (error) => error.code,
            'code',
            EditTransitionErrorCode.insufficientHandle,
          ),
        ),
      );
    });
  });

  group('canonical JSON and Markdown', () {
    test('plan JSON key order is canonical and round-trips', () {
      final plan = planner.plan(request());
      final encoded = plan.toCanonicalJson();
      final decoded = jsonDecode(encoded) as Map<String, dynamic>;
      expect(decoded.keys.toList(), [
        'appliedDurationSeconds',
        'audioFilterGraph',
        'exportFilterGraph',
        'exportPixelFormat',
        'filterGraph',
        'outputDurationSeconds',
        'outputPixelFormat',
        'previewFilterGraph',
        'previewPixelFormat',
        'request',
        'requestedDurationSeconds',
        'seams',
        'version',
        'warnings',
      ]);
      final restored = EditTransitionPlan.fromJson(decoded);
      expect(restored, plan);
      expect(restored.toCanonicalJson(), encoded);
    });

    test('request JSON rejects NaN and non-finite frameRate', () {
      final valid = request().toJson();
      valid['frameRate'] = double.nan;
      expect(
        () => EditTransitionRequest.fromJson(valid),
        throwsA(isA<EditTransitionException>()),
      );
      valid['frameRate'] = double.infinity;
      expect(
        () => EditTransitionRequest.fromJson(valid),
        throwsA(isA<EditTransitionException>()),
      );
    });

    test('Markdown summary is byte-identical across calls', () {
      final plan = planner.plan(
        request(preset: EditTransitionPreset.filmDipBlack),
      );
      final first = plan.toMarkdown();
      final second = plan.toMarkdown();
      expect(first, second);
      expect(first, contains('# Editorial Transition Plan'));
      expect(first, contains('`fadeblack`'));
      expect(first, contains('xfade=transition=fadeblack'));
    });

    test('verified xfade and acrossfade names cover the FFmpeg 7.1.5 set', () {
      expect(EditTransitionXfade.values, hasLength(58));
      expect(
        EditTransitionXfade.values.map((value) => value.id),
        isNot(contains('custom')),
      );
      expect(EditTransitionAudioCurve.values, hasLength(24));
      expect(EditTransitionXfade.fromId('fadeblack').id, 'fadeblack');
      expect(EditTransitionAudioCurve.fromId('hsin').id, 'hsin');
    });
  });
}
