import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

/// Design v6 §6.4 S1: rebuilt libstudio_media.so must return composed canvas
/// size from sm_preview (no 128 product long-edge cap). Point this worktree's
/// consistency check at the rebuilt .so via STUDIO_MEDIA_LIBRARY — do not
/// overwrite /workspace/agent-media-native-peer/libstudio_media.so.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(rebuilt).existsSync()) return rebuilt;
  return null;
}

NormalizedTimelineSnapshot _snap(ProjectDocument doc) {
  final tracks = (doc.toJson()['sequences'] as List).first['tracks'] as List;
  final items = <Map<String, dynamic>>[];
  for (final t in tracks) {
    if (t['kind'] == 'video') {
      items.addAll((t['items'] as List).cast<Map<String, dynamic>>());
    }
  }
  return NormalizedTimelineSnapshot(
    mediaVersionsByClipId: {
      for (final c in items)
        if (c['source'] != null)
          c['id'] as String: c['source']['version'] as String,
    },
    captionEntries: const [],
    captionFonts: const [],
    clipGainsByClipId: const {},
    includeEmbeddedAudioInProgramAudio: false,
  );
}

void main() {
  final lib = _mediaLibrary();

  test(
    'sm_preview and S1 encode return full canvas size for 320x180',
    () async {
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final root = Directory.systemTemp.createTempSync('s1-full-canvas-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/green.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=green:s=320x180:r=30:d=1',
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
      expect(gen.exitCode, 0, reason: gen.stderr.toString());

      final media = NativeMedia.open(
        lib!,
        Namespace('studio', 'local', 's1-full-canvas'),
      );
      addTearDown(media.close);
      final preview = await media.previewAsync(clip, Q.of(0));
      expect(preview['width'], 320);
      expect(preview['height'], 180);
      expect((preview['rgba'] as List).length, 320 * 180 * 4);

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's1-full-canvas',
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
      expect(canvas['width'], 320);
      expect(canvas['height'], 180);

      final source = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 320,
        canvasHeight: 180,
        nativeFrameSource: source,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final input = ProgramCompositorInput(
        snapshot: _snap(w.current),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      );
      final pixels = await compositor.composePixels(input);
      expect(pixels.width, 320);
      expect(pixels.height, 180);

      final out = File('${root.path}/s1.mp4');
      final encoded = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: _snap(w.current),
        frameCount: 1,
        outputPath: out.path,
        fpsNum: 30,
        fpsDen: 1,
      );
      expect(encoded['width'], 320);
      expect(encoded['height'], 180);
      expect(out.existsSync(), isTrue);
    },
  );

  test(
    'Pulse playback admits PCM longer than 120s; still refuses above 8h top',
    () async {
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final media = NativeMedia.open(
        lib!,
        Namespace('studio', 'local', 's1-pulse-range'),
      );
      addTearDown(media.close);
      if (media.capabilities['pulseServicePlaybackV1'] != true) {
        print('PULSE_CAPABILITY_MISSING');
        return;
      }

      final root = Directory.systemTemp.createTempSync('s1-pulse-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      const samples = 121 * 48000;
      final pcm = File('${root.path}/long.f32');
      final raf = pcm.openSync(mode: FileMode.write);
      raf.truncateSync(samples * 8);
      raf.closeSync();

      Object? openError;
      try {
        media.playback({
          'op': 'open',
          'path': pcm.absolute.path,
          'sampleCount': samples,
          'startSample': 0,
          'paused': true,
        });
        media.playback({'op': 'stop'});
      } catch (e) {
        openError = e;
      }

      if (openError != null) {
        final msg = openError.toString();
        expect(
          msg.contains('PLAYBACK_RANGE'),
          isFalse,
          reason: '121s must not hit PLAYBACK_RANGE; got: $msg',
        );
        print('PULSE_OPEN_NON_RANGE_ERROR: $msg');
      } else {
        print('PULSE_OPEN_OK_121S');
      }

      const over = 8 * 3600 * 48000 + 1;
      final overPcm = File('${root.path}/over.f32');
      overPcm.writeAsBytesSync(Uint8List(8));
      expect(
        () => media.playback({
          'op': 'open',
          'path': overPcm.absolute.path,
          'sampleCount': over,
          'startSample': 0,
          'paused': true,
        }),
        throwsA(isA<StudioException>()),
      );
    },
  );
}
