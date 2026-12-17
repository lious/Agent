import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/caption_shaper_coverage.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_text_shaper/studio_text_shaper.dart';
import 'package:test/test.dart';

import '../support/expect_export_video_draws_captions.dart';
import '../support/fake_program_yuv420.dart';

Uint8List _fixture(String name) {
  for (final path in [
    'packages/studio_text_shaper/test/fixtures/$name',
    '../studio_text_shaper/test/fixtures/$name',
    'test/fixtures/$name',
  ]) {
    final f = File(path);
    if (f.existsSync()) return f.readAsBytesSync();
  }
  throw StateError('missing fixture $name (cwd=${Directory.current.path})');
}

void main() {
  test(
    'coverageForCaptionFromFontBytes draws shaped glyphs via S1ProgramCompositor',
    () async {
      final coverage = coverageForCaptionFromFontBytes(
        fontBytes: _fixture('latin_primary.ttf'),
        fontRef: 'font:demo-latin',
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 160,
        canvasHeight: 90,
        sequenceFps: FrameRate(30, 1),
        coverageForCaption: coverage,
        nativeFrameSource: (input) {
          final rgba = Uint8List(160 * 90 * 4);
          for (var i = 0; i < rgba.length; i += 4) {
            rgba[i + 3] = 255;
          }
          return ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'base',
            ),
            width: 160,
            height: 90,
            rgba: rgba,
          );
        },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final pixels = await compositor.composePixels(
        ProgramCompositorInput(
          deliveryFrameIndex: 0,
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: captionEntriesFromProjectJson({
              'captions': [
                {
                  'id': 'cue:a',
                  'text': 'A',
                  'timelineRange': {
                    'start': {'n': '0', 'd': 1},
                    'duration': {'n': '1', 'd': 1},
                  },
                },
              ],
            }),
            captionFonts: const ['font:demo-latin'],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: {
              'sequences': [
                {
                  'frameRate': {'n': 30, 'd': 1},
                  'canvas': {'width': 160, 'height': 90},
                },
              ],
            },
          ),
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(pixels.frame.effectEvaluationId, contains('caption'));
      var lit = 0;
      for (var i = 0; i < pixels.rgba.length; i += 4) {
        if (pixels.rgba[i] > 0 ||
            pixels.rgba[i + 1] > 0 ||
            pixels.rgba[i + 2] > 0) {
          lit++;
        }
      }
      expect(lit, greaterThan(0));
    },
  );

  test(
    'studio_demo main injects coverageForCaptionFromFontBytes / SharedTextShaper',
    () {
      final mainFile = File('apps/studio_demo/lib/main.dart');
      final helper = File('apps/studio_demo/lib/demo_caption_font.dart');
      if (!mainFile.existsSync()) {
        // Cwd may be package root in some runners.
        final alt = File('lib/main.dart');
        final altHelper = File('lib/demo_caption_font.dart');
        expect(alt.existsSync(), isTrue);
        expect(altHelper.existsSync(), isTrue);
        final src = alt.readAsStringSync();
        expect(src.contains('resolveDemoCaptionFontBytes()'), isTrue);
        expect(
          src.contains('coverageForCaption') ||
              src.contains('coverageForCaptionFromFontBytes'),
          isTrue,
        );
        return;
      }
      expect(
        helper.existsSync(),
        isTrue,
        reason: 'resolveDemoCaptionFontBytes must be defined (not string-only)',
      );
      final helperSrc = helper.readAsStringSync();
      expect(helperSrc.contains('Uint8List? resolveDemoCaptionFontBytes'), isTrue);
      expect(helperSrc.contains('STUDIO_CAPTION_FONT'), isTrue);
      expect(helperSrc.contains('latin_primary.ttf'), isTrue);
      final src = mainFile.readAsStringSync();
      expect(src.contains('resolveDemoCaptionFontBytes()'), isTrue);
      expect(
        src.contains('coverageForCaptionFromFontBytes') ||
            src.contains('coverageForCaptionFromSharedTextShaper'),
        isTrue,
        reason: 'Product shell compositor must inject studio_text_shaper coverage',
      );
      expect(src.contains('coverageForCaption:'), isTrue);
    },
  );

  test(
    'StudioWorkspace.exportVideo draws project captions into program frames',
    () async {
      final root = Directory.systemTemp.createTempSync('s4-export-captions-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final sdk = File('packages/studio_sdk/lib/studio_sdk.dart');
      final src = sdk.readAsStringSync();
      // TimelineVideoGraph still refuses caption-bearing docs for sampling.
      expect(src.contains("CAPTION_RENDER_POLICY_NOT_IMPLEMENTED"), isTrue);
      // exportVideo must not keep the old captions refuse gate.
      expect(
        src.contains(
          "if ((snapshot.toJson()['captions'] as List).isNotEmpty)",
        ),
        isFalse,
        reason: 'design 3.11 item 5 removed exportVideo caption refuse gate',
      );
      expect(
        src.contains('hasProjectCaptions'),
        isTrue,
        reason: 'exportVideo forces encodeS1 when project captions are present',
      );

      final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
      final video = Platform.environment['STUDIO_TEST_VIDEO'];
      if (lib == null ||
          lib.isEmpty ||
          !File(lib).existsSync() ||
          video == null ||
          video.isEmpty ||
          !File(video).existsSync()) {
        return;
      }
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's4-draw-captions',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(() async {
        await w.closeAsync();
      });
      w.openDemo();
      final av = File('${root.path}/av.mp4');
      final made = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-i',
        video,
        '-c',
        'copy',
        av.path,
      ]);
      expect(made.exitCode, 0, reason: '${made.stderr}');
      await w.importVideo(
        LocalFileGrant.fromUserSelection(av),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      w.edit(
        SetCaptions(
          CaptionStore([
            CaptionCue(
              'manual',
              TimeRange(Q.of(0), Q.of(1)),
              'Hi',
            ),
          ]),
        ),
        expectedRevision: w.current.revision,
      );
      await expectExportVideoDrawsProjectCaptions(
        w,
        File('${root.path}/with-captions.mp4'),
        expectedCaptionText: 'Hi',
      );
    },
  );
}
