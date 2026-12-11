import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

/// Task 13 Step 1 via [StudioWorkspace.exportVideo].
///
/// Distinguishes:
/// A) compositor preview composePixels ↔ encodeS1 preEncoderSamples (byte equal)
/// B) compositor preview ↔ MP4 decode (measure quant; design allows encoder loss)
///
/// Design §2: one compositor, two outlets — captureFrames must be compositor
/// program frames (`program-yuv420-before-first-encode`); RGBA stage is diagnostic.
/// Does not claim product preview=export consistency.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(rebuilt).existsSync()) return rebuilt;
  return null;
}


void _rewriteCanvas(String dbPath, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads',
      [doc.hash, doc.canonicalJson],
    );
    db.execute('UPDATE project_heads SET snapshot_hash=?', [doc.hash]);
  } finally {
    db.dispose();
  }
}

void main() {
  final lib = _mediaLibrary();

  test(
    'Task13 A: exportVideo encodeS1 preEncoderSamples match composePixels',
    () async {
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final root = Directory.systemTemp.createTempSync('task13-ev-a-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/red.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=red:s=320x180:r=30:d=1',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
        '-c:v',
        'libx264',
        '-pix_fmt',
        'yuv420p',
        '-color_primaries',
        'bt709',
        '-color_trc',
        'bt709',
        '-colorspace',
        'bt709',
        '-color_range',
        'tv',
        '-an',
        '-y',
        clip.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'task13-ev-a',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final canvas = w.current.toJson()['sequences'][0]['canvas'] as Map;
      final cw = canvas['width'] as int;
      final ch = canvas['height'] as int;
      final compositor = S1ProgramCompositor(
        canvasWidth: cw,
        canvasHeight: ch,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => w.current,
          previewDocumentAt: w.previewTimelineDocumentAt,
        ).call,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      const deliveryFrameIndex = 0;
      final preview = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: Map<String, dynamic>.from(w.current.toJson()),
          ),
          deliveryFrameIndex: deliveryFrameIndex,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      // needsRemap forces encodeS1 (program-yuv420-before-first-encode; size remap may refuse).
      final out = File('${root.path}/half.mp4');
      final halfW = cw ~/ 2;
      final halfH = ch ~/ 2;
      final receipt = await w.exportVideo(
        out,
        captureFrames: const [deliveryFrameIndex],
        outputSelection: ExportOutputSelection(
          resolution: ExportResolutionOption.custom,
          customWidth: halfW.isEven ? halfW : halfW + 1,
          customHeight: halfH.isEven ? halfH : halfH + 1,
        ),
      );
      expect(receipt['postComposeRemap'], isTrue);
      expect(receipt['videoReencodedAfterCompose'], isFalse);
      final samples = receipt['preEncoderRgbaDiagnostic'] as List? ??
          receipt['preEncoderSamples'] as List;
      expect(samples, isNotEmpty);
      final sample = samples.first as Map;
      expect(
        sample['stage'],
        'program-rgba-before-first-encode',
        reason: 'Task13 A requires compositor program frames, not native yuv',
      );
      expect(sample['width'], cw);
      expect(sample['height'], ch);
      final preEncode = ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: deliveryFrameIndex,
          effectEvaluationId: 'exportVideo-preEncoder',
        ),
        width: sample['width'] as int,
        height: sample['height'] as int,
        rgba: Uint8List.fromList((sample['rgba'] as List).cast<int>()),
      );
      expect(
        sameDeliveryFramePixels(preview: preview, exportSample: preEncode),
        isTrue,
        reason:
            'A: composePixels must equal exportVideo encodeS1 preEncoderSamples',
      );
    },
  );

  test(
    'Task13 B: exportVideo MP4 decode vs composePixels — measure quant only',
    () async {
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final root = Directory.systemTemp.createTempSync('task13-ev-b-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/red.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=red:s=128x72:r=30:d=1',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
        '-c:v',
        'libx264',
        '-pix_fmt',
        'yuv420p',
        '-color_primaries',
        'bt709',
        '-color_trc',
        'bt709',
        '-colorspace',
        'bt709',
        '-color_range',
        'tv',
        '-an',
        '-y',
        clip.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'task13-ev-b',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final canvas = w.current.toJson()['sequences'][0]['canvas'] as Map;
      final cw = canvas['width'] as int;
      final ch = canvas['height'] as int;
      final compositor = S1ProgramCompositor(
        canvasWidth: cw,
        canvasHeight: ch,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => w.current,
          previewDocumentAt: w.previewTimelineDocumentAt,
        ).call,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      const deliveryFrameIndex = 0;
      final preview = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: Map<String, dynamic>.from(w.current.toJson()),
          ),
          deliveryFrameIndex: deliveryFrameIndex,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      // Empty captureFrames → encodeS1 (same compositor as preview).
      final out = File('${root.path}/full.mp4');
      final receipt = await w.exportVideo(out);
      expect(receipt['videoReencodedAfterCompose'], isFalse);
      expect(out.existsSync(), isTrue);

      final decoded = File('${root.path}/decoded0.rgba');
      final decode = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-i',
        out.path,
        '-vf',
        'select=eq(n\\,0),scale=${cw}:${ch}:flags=neighbor',
        '-vframes',
        '1',
        '-pix_fmt',
        'rgba',
        '-f',
        'rawvideo',
        '-y',
        decoded.path,
      ]);
      expect(decode.exitCode, 0, reason: '${decode.stderr}');
      final decodedBytes = decoded.readAsBytesSync();
      expect(decodedBytes.length, preview.rgba.length);
      final decodedFrame = ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: deliveryFrameIndex,
          effectEvaluationId: 'exportVideo-mp4-decode',
        ),
        width: preview.width,
        height: preview.height,
        rgba: Uint8List.fromList(decodedBytes),
      );
      final diff = measureDeliveryFramePixelDiff(
        preview: preview,
        exportSample: decodedFrame,
      );
      print(
        'Task13 B exportVideo preview↔MP4-decode: '
        'maxChannelDelta=${diff.maxChannelDelta} '
        'differingPixelCount=${diff.differingPixelCount} '
        'identical=${diff.identical} json=${diff.toJson()}',
      );
      final totalPixels = preview.width * preview.height;
      final differingRatio = diff.differingPixelCount / totalPixels;
      // Design: encoder quant allowed; near-total rewrite suggests two paths.
      if (differingRatio > 0.95 && diff.maxChannelDelta > 64) {
        fail(
          'Task13 B: preview vs MP4-decode differs on '
          '${diff.differingPixelCount}/$totalPixels (ratio=$differingRatio) '
          'maxChannelDelta=${diff.maxChannelDelta}. Investigate; do not invent '
          'tolerance. Do not claim preview/export consistency.',
        );
      }
    },
  );

  test(
    'Task13: captureFrames alone (rate=1 size-matched) yields compositor program-rgba',
    () async {
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final root = Directory.systemTemp.createTempSync('task13-ev-cap-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/red.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=red:s=128x72:r=30:d=1',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
        '-c:v',
        'libx264',
        '-pix_fmt',
        'yuv420p',
        '-color_primaries',
        'bt709',
        '-color_trc',
        'bt709',
        '-colorspace',
        'bt709',
        '-color_range',
        'tv',
        '-an',
        '-y',
        clip.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      var w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'task13-ev-cap',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      // Match canvas to source so only captureFrames would have kept native path.
      final raw = w.current.toJson();
      final canvas = (raw['sequences'] as List).first['canvas'] as Map;
      canvas['width'] = 128;
      canvas['height'] = 72;
      final mutated = ProjectDocument.fromJson(raw);
      w.close();
      _rewriteCanvas('${root.path}/db', mutated);
      w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'task13-ev-cap',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      expect(w.current.toJson()['sequences'][0]['canvas']['width'], 128);
      expect(w.current.toJson()['sequences'][0]['canvas']['height'], 72);

      final compositor = S1ProgramCompositor(
        canvasWidth: 128,
        canvasHeight: 72,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => w.current,
          previewDocumentAt: w.previewTimelineDocumentAt,
        ).call,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      const deliveryFrameIndex = 0;
      final preview = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: Map<String, dynamic>.from(w.current.toJson()),
          ),
          deliveryFrameIndex: deliveryFrameIndex,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      final out = File('${root.path}/cap.mp4');
      final receipt = await w.exportVideo(out, captureFrames: const [0]);
      expect(receipt['videoReencodedAfterCompose'], isFalse);
      final samples = receipt['preEncoderRgbaDiagnostic'] as List? ??
          receipt['preEncoderSamples'] as List;
      expect(samples, isNotEmpty);
      final sample = samples.first as Map;
      expect(
        sample['stage'],
        'program-rgba-before-first-encode',
        reason:
            'Design: captureFrames must be compositor program frames '
            '(encodeS1), not native actual-yuv420-before-encoder',
      );
      final preEncode = ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: deliveryFrameIndex,
          effectEvaluationId: 'exportVideo-captureFrames',
        ),
        width: sample['width'] as int,
        height: sample['height'] as int,
        rgba: Uint8List.fromList((sample['rgba'] as List).cast<int>()),
      );
      expect(
        sameDeliveryFramePixels(preview: preview, exportSample: preEncode),
        isTrue,
      );
    },
  );
}
