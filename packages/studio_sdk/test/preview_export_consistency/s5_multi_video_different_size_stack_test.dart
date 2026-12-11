import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';
import '../support/fake_program_yuv420.dart';

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

Future<File> _colorClip(
  Directory root,
  String name,
  String color,
  String size,
) async {
  final clip = File('${root.path}/$name.mp4');
  final gen = await Process.run('ffmpeg', [
    '-v', 'error',
    '-f', 'lavfi', '-i', 'color=c=$color:s=$size:r=30:d=1',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-an', clip.path,
  ]);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  return clip;
}

Map<String, dynamic> _twoVideoTracks(Map<String, dynamic> json) {
  final d = Map<String, dynamic>.from(json);
  final seq = Map<String, dynamic>.from((d['sequences'] as List).first as Map);
  final tracks = (seq['tracks'] as List)
      .map((t) => Map<String, dynamic>.from(t as Map))
      .toList();
  final videoIdx = tracks.indexWhere((t) => t['kind'] == 'video');
  expect(videoIdx, greaterThanOrEqualTo(0));
  final video = Map<String, dynamic>.from(tracks[videoIdx]);
  final items = (video['items'] as List)
      .map((i) => Map<String, dynamic>.from(i as Map))
      .toList();
  expect(items.length, greaterThanOrEqualTo(2));
  final lower = Map<String, dynamic>.from(video);
  final upper = Map<String, dynamic>.from(video);
  final upperId = const Uuid().v7();
  final lowerItem = Map<String, dynamic>.from(items[0]);
  final upperItem = Map<String, dynamic>.from(items[1]);
  for (final item in [lowerItem, upperItem]) {
    final tr = Map<String, dynamic>.from(item['timelineRange'] as Map);
    tr['start'] = {'n': '0', 'd': 1};
    item['timelineRange'] = tr;
    final sr = Map<String, dynamic>.from(item['sourceRange'] as Map);
    sr['start'] = {'n': '0', 'd': 1};
    item['sourceRange'] = sr;
  }
  lowerItem['trackId'] = lower['id'];
  upperItem['trackId'] = upperId;
  lower['items'] = [lowerItem];
  lower['order'] = 0;
  upper['id'] = upperId;
  upper['name'] = 'Video 2';
  upper['order'] = 1;
  upper['items'] = [upperItem];
  seq['duration'] = Map<String, dynamic>.from(
    lowerItem['timelineRange']['duration'] as Map,
  );
  tracks[videoIdx] = lower;
  tracks.insert(videoIdx + 1, upper);
  seq['tracks'] = tracks;
  d['sequences'] = [seq];
  return d;
}

void main() {
  final lib = _mediaLibrary();

  test(
    'S5: two differently sized video tracks — program canvas size; upper pad leaves lower visible',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root =
          Directory.systemTemp.createTempSync('s5-multi-diff-size-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      // Lower 320×180 red, upper 80×80 blue, canvas 480×360 — all different.
      final red = await _colorClip(root, 'red', 'red', '320x180');
      final blue = await _colorClip(root, 'blue', 'blue', '80x80');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-multi-diff-size',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);

      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(red),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(blue),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final twoTrackJson = _twoVideoTracks(w.current.toJson());
      final canvas = twoTrackJson['sequences'][0]['canvas'] as Map;
      canvas['width'] = 480;
      canvas['height'] = 360;
      final sizes = <String>{};
      for (final a in (twoTrackJson['assets'] as List).cast<Map>()) {
        final streams = a['streams'];
        if (streams is! List) continue;
        for (final s in streams) {
          if (s is Map && s['type'] == 'video') {
            sizes.add('${s['width']}x${s['height']}');
          }
        }
      }
      expect(sizes.contains('320x180') && sizes.contains('80x80'), isTrue);
      expect(sizes.contains('480x360'), isFalse);

      final twoTrackDoc = ProjectDocument.fromJson(twoTrackJson);
      final source = S1NativeCpuFrameSource(
        liveDocument: () => twoTrackDoc,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 480,
        canvasHeight: 360,
        nativeFrameSource: source,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final frame = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: Map<String, dynamic>.from(twoTrackDoc.toJson()),
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      expect(frame.width, 480);
      expect(frame.height, 360);
      // Corner outside both fits → opaque program black.
      expect(
        [frame.rgba[0], frame.rgba[1], frame.rgba[2], frame.rgba[3]],
        [0, 0, 0, 255],
      );
      // Center: upper blue.
      final mid = ((360 ~/ 2) * 480 + (480 ~/ 2)) * 4;
      expect(frame.rgba[mid + 2], greaterThan(frame.rgba[mid]));
      // Side inside lower fit, outside upper fit → lower red through transparent pad.
      // lower 320x180 → scale 1.5 → 480x270, y pad 45; upper 80x80 → 360x360, x pad 60.
      final side = (180 * 480 + 20) * 4;
      expect(frame.rgba[side], greaterThan(150));
      for (var i = 3; i < frame.rgba.length; i += 4) {
        expect(frame.rgba[i], 255);
      }
    },
  );
}
