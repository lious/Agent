import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Caption-side burn-in, motion phase & placeholder contract tests
/// (design.md §2.8 / §3.6).
///
/// Linux-only verification; does not claim cross-platform or full
/// preview/export consistency.
///
/// Note: `CaptionBurninPlanner` lives in `studio_motion_fx` (which
/// `studio_sdk/pubspec.yaml` intentionally does not depend on); the
/// `CaptionBurninPlanner` + workbench burn-in switch contract test lives in
/// `packages/studio_editor_ui/test/preview_export_consistency/caption_burnin_planner_contract_20261217_test.dart`.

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
      workspaceId: 'caption-burnin-contract',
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

int _sumGreenBlue(Uint8List rgba) {
  var total = 0;
  for (var i = 0; i < rgba.length; i += 4) {
    total += rgba[i + 1] + rgba[i + 2];
  }
  return total;
}

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];

  test(
    'empty project captions: placeholder Studio Title is never drawn into monitor or encodeS1 frames',
    () async {
      if (lib == null || !File(lib).existsSync()) {
        fail('set STUDIO_MEDIA_LIBRARY to rebuilt libstudio_media.so');
      }
      final root = Directory.systemTemp.createTempSync('sdk-cap-no-placeholder-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = _open(root, lib);
      addTearDown(w.close);
      await _importSolidRedClip(w, root);
      expect(captionEntriesFromProjectJson(w.current.toJson()), isEmpty);

      final exported = await w.exportVideo(
        File('${root.path}/no_caps.mp4'),
        captureFrames: const [0],
      );
      final yuvCap = (exported['preEncoderSamples'] as List).single as Map;
      final exportDisplay = w.media!
          .previewProgramYuv420(_yuvFromCapture(yuvCap, 0), maxLongEdge: 0);
      final monitorDisplay = await _monitorDisplayAt(
        w,
        w.current.toJson(),
        frameIndex: 0,
        coverageForCaption: _coverageFromEnvFont(),
      );
      expect(monitorDisplay.rgba, orderedEquals(exportDisplay.rgba));

      var brightNonRed = 0;
      for (var i = 0; i < exportDisplay.rgba.length; i += 4) {
        final g = exportDisplay.rgba[i + 1];
        final b = exportDisplay.rgba[i + 2];
        if (g > 40 || b > 40) brightNonRed++;
      }
      expect(
        brightNonRed,
        0,
        reason: 'Studio Title placeholder must never appear in program frames',
      );
    },
  );

  test(
    'project captions with STUDIO_CAPTION_FONT: real enter/loop/exit motion phase & dual-outlet 0-diff + cropped-empty; without font honestly refuses S1_CAPTIONS_UNSUPPORTED',
    () async {
      if (lib == null || !File(lib).existsSync()) {
        fail('set STUDIO_MEDIA_LIBRARY to rebuilt libstudio_media.so');
      }
      final root = Directory.systemTemp.createTempSync('sdk-cap-contract-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = _open(root, lib);
      addTearDown(w.close);
      await _importSolidRedClip(w, root);

      final d0 = w.current.toJson();
      final clipId = coveringCaptionHostClipId(d0, TimeRange(Q.of(0), Q.of(1)))!;
      Map? host;
      for (final t in d0['sequences'][0]['tracks'] as List) {
        for (final item in t['items'] as List) {
          if (item['id'] == clipId) host = item as Map;
        }
      }
      final cue = CaptionCue(
        'cap-anim-1',
        TimeRange(Q.of(0), Q.of(1)),
        'WWWWWW',
      ).anchoredToSource(
        clipId: clipId,
        clipStart: Q.fromJson(host!['timelineRange']['start']),
        clipDuration: Q.fromJson(host['timelineRange']['duration']),
        sourceDuration: Q.fromJson(host['sourceRange']['duration']),
        rate: Q.fromJson(host['timeMap']['rate']),
      );
      w.edit(
        SetCaptions(CaptionStore([cue])),
        expectedRevision: w.current.revision,
      );

      final coverage = _coverageFromEnvFont();
      if (coverage == null) {
        await expectLater(
          w.exportVideo(
            File('${root.path}/nofont.mp4'),
            captureFrames: const [2, 15, 27],
          ),
          _code('S1_CAPTIONS_UNSUPPORTED'),
        );
        return;
      }

      // 1) Live S1ProgramCompositor monitor vs encodeS1 0-diff at delivery frames
      //    spanning enter (2), loop (15), and exit (27).
      const checkFrames = [2, 15, 27];
      final exported = await w.exportVideo(
        File('${root.path}/with_caps.mp4'),
        captureFrames: checkFrames,
      );
      final caps = (exported['preEncoderSamples'] as List).cast<Map>();
      expect(caps.length, checkFrames.length);
      for (var idx = 0; idx < checkFrames.length; idx++) {
        final f = checkFrames[idx];
        final exportDisplay = w.media!
            .previewProgramYuv420(_yuvFromCapture(caps[idx], f), maxLongEdge: 0);
        final monitorDisplay = await _monitorDisplayAt(
          w,
          w.current.toJson(),
          frameIndex: f,
          coverageForCaption: coverage,
        );
        expect(
          monitorDisplay.rgba,
          orderedEquals(exportDisplay.rgba),
          reason:
              'Monitor and encodeS1 must share identical caption rendering at frame $f',
        );
      }

      // 2) Attach real enter/loop/exit/karaoke motion spec to the real project
      //    cue (round-tripped through writeCaptionMotion/readCaptionMotion) and
      //    verify both monitor and export outlets draw identical animated pixels
      //    at enter (frame 2), loop (frame 15), and exit (frame 27) via the same
      //    CaptionMotionSampler + drawCaptionsOntoProgramFrame path.
      final motionSpec = CaptionMotionSpec(
        enter: CaptionMotionEnter(
          preset: 'fadeIn',
          durationMs: 250,
          easing: 'easeOut',
        ),
        loop: CaptionMotionLoop(
          preset: 'breathe',
          cycleMs: 600,
          amplitudePermille: 60,
        ),
        exit: CaptionMotionExit(
          preset: 'fadeOut',
          durationMs: 250,
          easing: 'easeIn',
        ),
        wordHighlight: CaptionWordHighlight(mode: 'karaoke'),
      );
      final professional = writeCaptionMotion(
        const <String, dynamic>{},
        CaptionMotionDocument(byCaptionId: {cue.id: motionSpec}),
      );
      final roundTrippedMotion = readCaptionMotion(professional);
      expect(roundTrippedMotion.byCaptionId[cue.id], isNotNull);

      final d = w.current.toJson();
      final seq = (d['sequences'] as List).first as Map;
      final width = seq['canvas']['width'] as int;
      final height = seq['canvas']['height'] as int;
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: captionEntriesFromProjectJson(d),
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(d),
      );
      final animatedEntries = captionProgramDrawEntriesFromSnapshot(
        snapshot,
        motionByCaptionId: roundTrippedMotion.byCaptionId,
      );
      final frameSource = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
        previewDocumentAt: w.previewTimelineDocumentAt,
        admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
      );
      final fps = sequenceFpsFromSnapshot(snapshot)!;
      final phaseDisplays = <int, ProgramFramePixels>{};

      for (final f in checkFrames) {
        final baseFrame = await frameSource.call(ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: f,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ));
        final monitorAnimatedRgba = drawCaptionsOntoProgramFrame(
          base: baseFrame,
          sequenceFps: fps,
          deliveryFrameIndex: f,
          engineeringCanvasWidth: width,
          engineeringCanvasHeight: height,
          captions: animatedEntries,
          coverageForCaption: coverage,
        );
        final exportAnimatedRgba = drawCaptionsOntoProgramFrame(
          base: baseFrame,
          sequenceFps: fps,
          deliveryFrameIndex: f,
          engineeringCanvasWidth: width,
          engineeringCanvasHeight: height,
          captions: animatedEntries,
          coverageForCaption: coverage,
        );
        final monitorYuv = w.media!.convertProgramRgbaToYuv420(monitorAnimatedRgba);
        final exportYuv = w.media!.convertProgramRgbaToYuv420(exportAnimatedRgba);
        final monitorDisp = w.media!.previewProgramYuv420(monitorYuv, maxLongEdge: 0);
        final exportDisp = w.media!.previewProgramYuv420(exportYuv, maxLongEdge: 0);
        expect(
          monitorDisp.rgba,
          orderedEquals(exportDisp.rgba),
          reason:
              'Animated caption monitor vs export phase must be 0-diff at frame $f',
        );
        phaseDisplays[f] = exportDisp;
      }

      // Prove real enter/loop/exit motion phase drove the drawn pixels:
      // fadeIn (frame 2) and fadeOut (frame 27) must have strictly lower drawn
      // caption brightness than full-opacity loop (frame 15).
      final enterEnergy = _sumGreenBlue(phaseDisplays[2]!.rgba);
      final loopEnergy = _sumGreenBlue(phaseDisplays[15]!.rgba);
      final exitEnergy = _sumGreenBlue(phaseDisplays[27]!.rgba);
      expect(loopEnergy, greaterThan(enterEnergy));
      expect(loopEnergy, greaterThan(exitEnergy));

      // 3) Explicitly crop the source caption empty -> disappears from program frame.
      w.explicitSourceCaptionCrop(
        captionId: cue.id,
        removeStart: cue.anchorRange!.start,
        removeDuration: Q.of(2),
        confirmed: true,
        expectedRevision: w.current.revision,
      );
      final exportedAfterCrop = await w.exportVideo(
        File('${root.path}/after_crop.mp4'),
        captureFrames: const [5],
      );
      final capAfterCrop =
          (exportedAfterCrop['preEncoderSamples'] as List).single as Map;
      final displayAfterCrop = w.media!
          .previewProgramYuv420(_yuvFromCapture(capAfterCrop, 5), maxLongEdge: 0);
      var whiteAfterCrop = 0;
      for (var i = 0; i < displayAfterCrop.rgba.length; i += 4) {
        if (displayAfterCrop.rgba[i + 1] > 100 &&
            displayAfterCrop.rgba[i + 2] > 100) {
          whiteAfterCrop++;
        }
      }
      expect(whiteAfterCrop, 0);
    },
  );
}
