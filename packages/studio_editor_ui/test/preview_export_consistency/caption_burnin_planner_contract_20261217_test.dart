import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_sdk/studio_sdk.dart';

/// CaptionBurninPlanner & export/preview burn-in toggle contract test
/// (design.md §2.8 / §3.6).
///
/// Linux-only verification; does not claim cross-platform or full
/// preview/export consistency.

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

StudioWorkspace _open(Directory root, String lib) => StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: 'caption-burnin-planner-contract',
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );

Future<void> _importSolidRedClip(StudioWorkspace w, Directory root) async {
  w.openDemo();
  final clip = File('${root.path}/red.mp4');
  final gen = await Process.run('ffmpeg', [
    '-v', 'error',
    '-f', 'lavfi',
    '-i', 'color=c=red:s=128x72:r=30:d=1',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-an',
    clip.path,
  ]);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  await w.importVideo(
    LocalFileGrant.fromUserSelection(clip),
    expectedRevision: w.current.revision,
    acknowledgeVideoOnly: true,
  );
}

ProgramYuv420Pixels _yuvFromCapture(Map cap, int frameIndex) =>
    ProgramYuv420Pixels(
      frame: ProgramFrame(
        deliveryFrameIndex: frameIndex,
        effectEvaluationId: 'encode-s1-pre-encoder',
      ),
      width: cap['width'] as int,
      height: cap['height'] as int,
      y: Uint8List.fromList(List<int>.from(cap['y'] as List)),
      u: Uint8List.fromList(List<int>.from(cap['u'] as List)),
      v: Uint8List.fromList(List<int>.from(cap['v'] as List)),
    );

CaptionCoverageForCaption? _coverageFromEnvFont() {
  final path = Platform.environment['STUDIO_CAPTION_FONT'];
  if (path == null || path.isEmpty || !File(path).existsSync()) return null;
  return coverageForCaptionFromFontBytes(
    fontBytes: File(path).readAsBytesSync(),
    fontRef: 'font:demo-latin',
  );
}

Future<ProgramFramePixels> _monitorDisplayAt(
  StudioWorkspace w,
  Map<String, dynamic> d, {
  required int frameIndex,
  CaptionCoverageForCaption? coverageForCaption,
}) async {
  final seq = (d['sequences'] as List).first as Map;
  final media = w.media!;
  final compositor = S1ProgramCompositor(
    canvasWidth: seq['canvas']['width'] as int,
    canvasHeight: seq['canvas']['height'] as int,
    coverageForCaption: coverageForCaption,
    nativeFrameSource: S1NativeCpuFrameSource(
      liveDocument: () => w.current,
      previewDocumentAt: w.previewTimelineDocumentAt,
      admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
    ).call,
    rgbaToYuv420: media.convertProgramRgbaToYuv420,
    yuv420ToDisplayRgba: media.previewProgramYuv420,
  );
  final yuv = await compositor.composeProgramYuv420(ProgramCompositorInput(
    snapshot: NormalizedTimelineSnapshot(
      mediaVersionsByClipId: const {},
      captionEntries: captionEntriesFromProjectJson(d),
      captionFonts: const [],
      clipGainsByClipId: const {},
      includeEmbeddedAudioInProgramAudio: false,
      fixedProjectJson: Map<String, dynamic>.from(d),
    ),
    deliveryFrameIndex: frameIndex,
    limiterChoice: const ProgramLimiterChoice(enabled: false),
  ));
  return media.previewProgramYuv420(yuv, maxLongEdge: 0);
}

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];

  test(
    'CaptionBurninPlanner presets and workbench/export toggles never drop or diverge project captions between monitor and encodeS1',
    () async {
      if (lib == null || !File(lib).existsSync()) {
        fail('set STUDIO_MEDIA_LIBRARY to rebuilt libstudio_media.so');
      }
      final root =
          Directory.systemTemp.createTempSync('ui-cap-burnin-planner-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = _open(root, lib);
      addTearDown(w.close);
      await _importSolidRedClip(w, root);

      final cue = CaptionCue('cap-burnin-1', TimeRange(Q.of(0), Q.of(1)), 'WWWWWW');
      w.edit(
        SetCaptions(CaptionStore([cue])),
        expectedRevision: w.current.revision,
      );

      final coverage = _coverageFromEnvFont();
      if (coverage == null) {
        await expectLater(
          w.exportVideo(
            File('${root.path}/nofont.mp4'),
            captureFrames: const [5],
          ),
          _code('S1_CAPTIONS_UNSUPPORTED'),
        );
        return;
      }

      // Baseline monitor vs encodeS1 at frame 5.
      final baseExport = await w.exportVideo(
        File('${root.path}/base.mp4'),
        captureFrames: const [5],
      );
      final baseCap = (baseExport['preEncoderSamples'] as List).single as Map;
      final baseExportDisplay = w.media!
          .previewProgramYuv420(_yuvFromCapture(baseCap, 5), maxLongEdge: 0);
      final baseMonitorDisplay = await _monitorDisplayAt(
        w,
        w.current.toJson(),
        frameIndex: 5,
        coverageForCaption: coverage,
      );
      expect(baseMonitorDisplay.rgba, orderedEquals(baseExportDisplay.rgba));

      var baselineDrawn = 0;
      for (var i = 0; i < baseExportDisplay.rgba.length; i += 4) {
        if (baseExportDisplay.rgba[i + 1] > 100 &&
            baseExportDisplay.rgba[i + 2] > 100) {
          baselineDrawn++;
        }
      }
      expect(baselineDrawn, greaterThan(50));

      // Exercise CaptionBurninPlanner directly and via ProfessionalWorkbenchController
      // across multiple presets, plus preview text and export-side toggle changes.
      final workbench = StudioWorkbenchController();
      final session = DesktopWorkbenchSession();
      final pro = ProfessionalWorkbenchController(session);

      for (final presetId in const [
        'tiktok_center',
        'reels_bottom',
        'youtube_open_caption',
      ]) {
        final directPlan = const motion.CaptionBurninPlanner().plan(
          motion.CaptionBurninRequest(
            frame: motion.CaptionFrameSize(width: 128, height: 72),
            presetId: presetId,
            words: [
              motion.CaptionWordCue(
                text: 'WWWWWW',
                startMs: 0,
                endMs: 1000,
                lineId: 'l1',
              ),
            ],
          ),
        );
        expect(directPlan.canonicalHash, isNotEmpty);
        expect(directPlan.ass, isNotEmpty);

        pro.setCaptionBurninPreset(presetId);
        expect(pro.captionBurninPlan, isNotNull);
        workbench.setCaptionPreviewText(
          presetId == 'tiktok_center' ? 'Studio Title' : 'Preview Override',
        );
        pro.requireExportFontSnapshot = presetId == 'reels_bottom';

        final afterExport = await w.exportVideo(
          File('${root.path}/after_$presetId.mp4'),
          captureFrames: const [5],
        );
        final afterCap =
            (afterExport['preEncoderSamples'] as List).single as Map;
        final afterExportDisplay = w.media!
            .previewProgramYuv420(_yuvFromCapture(afterCap, 5), maxLongEdge: 0);
        final afterMonitorDisplay = await _monitorDisplayAt(
          w,
          w.current.toJson(),
          frameIndex: 5,
          coverageForCaption: coverage,
        );

        expect(
          afterMonitorDisplay.rgba,
          orderedEquals(afterExportDisplay.rgba),
          reason:
              'Monitor and encodeS1 must stay 0-diff under CaptionBurninPlanner preset $presetId',
        );
        expect(
          afterExportDisplay.rgba,
          orderedEquals(baseExportDisplay.rgba),
          reason:
              'CaptionBurninPlanner / preview toggle must not drop or diverge project captions',
        );
      }
    },
  );
}
