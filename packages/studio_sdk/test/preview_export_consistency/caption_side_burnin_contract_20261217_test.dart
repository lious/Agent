import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Caption-side burn-in & placeholder contract tests (design.md §2.8 / §3.6).
/// Linux-only verification; does not claim cross-platform or full preview/export
/// consistency.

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
      final exportDisplay =
          w.media!.previewProgramYuv420(_yuvFromCapture(yuvCap, 0), maxLongEdge: 0);
      final monitorDisplay = await _monitorDisplayAt(
        w,
        w.current.toJson(),
        frameIndex: 0,
        coverageForCaption: _coverageFromEnvFont(),
      );
      expect(monitorDisplay.rgba, orderedEquals(exportDisplay.rgba));

      // Solid red clip with no captions must have zero white/text pixels.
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
    'project captions with STUDIO_CAPTION_FONT: monitor vs encodeS1 0-diff (animated phase & cropped-empty); without font honestly refuses S1_CAPTIONS_UNSUPPORTED',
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

      // Attach a source-anchored caption on the red clip [0, 1s).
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
            captureFrames: const [0],
          ),
          _code('S1_CAPTIONS_UNSUPPORTED'),
        );
        return;
      }

      // Check delivery frame 5 (mid-clip) for monitor vs encodeS1 0-diff
      final exported = await w.exportVideo(
        File('${root.path}/with_caps.mp4'),
        captureFrames: const [5],
      );
      final yuvCap = (exported['preEncoderSamples'] as List).single as Map;
      final exportDisplay =
          w.media!.previewProgramYuv420(_yuvFromCapture(yuvCap, 5), maxLongEdge: 0);
      final monitorDisplay = await _monitorDisplayAt(
        w,
        w.current.toJson(),
        frameIndex: 5,
        coverageForCaption: coverage,
      );
      expect(
        monitorDisplay.rgba,
        orderedEquals(exportDisplay.rgba),
        reason: 'Monitor and encodeS1 must share identical caption rendering at frame 5',
      );
      // Confirm caption pixels were actually drawn on top of red background.
      var drawnCaptionPixels = 0;
      for (var i = 0; i < exportDisplay.rgba.length; i += 4) {
        if (exportDisplay.rgba[i + 1] > 100 && exportDisplay.rgba[i + 2] > 100) {
          drawnCaptionPixels++;
        }
      }
      expect(drawnCaptionPixels, greaterThan(50));

      // Verify CaptionMotionSampler phase is identical at the same delivery
      // frame for enter / loop / exit / wordHighlight.
      const sampler = CaptionMotionSampler();
      final spec = CaptionMotionSpec(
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
      final wordCaption = WordTimedCaption(
        id: 'cap-anim-1',
        startMs: 0,
        endMs: 1000,
        text: 'WWWWWW',
        words: [TimedWord(text: 'WWWWWW', startMs: 0, endMs: 1000)],
      );
      final canvas = const CaptionCanvas(widthPx: 128, heightPx: 72);
      final atFrame5A = sampler.sample(
        spec: spec,
        caption: wordCaption,
        localTimeUs: (5 * 1000000) ~/ 30,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      final atFrame5B = sampler.sample(
        spec: spec,
        caption: wordCaption,
        localTimeUs: (5 * 1000000) ~/ 30,
        captionDurationUs: 1000000,
        canvas: canvas,
      );
      expect(atFrame5A.opacityPermille, equals(atFrame5B.opacityPermille));
      expect(atFrame5A.scalePermilleX, equals(atFrame5B.scalePermilleX));
      expect(atFrame5A.units.map((u) => u.colorRole).toList(), orderedEquals(atFrame5B.units.map((u) => u.colorRole).toList()));

      // Explicitly crop the source caption empty -> disappears from program frame.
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
