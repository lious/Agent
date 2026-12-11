@Tags(['audio_service'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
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
  String color, {
  bool withAudio = false,
}) async {
  final clip = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v', 'error',
    '-f', 'lavfi', '-i', 'color=c=$color:s=128x72:r=30:d=1',
  ];
  if (withAudio) {
    args.addAll([
      '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=1',
    ]);
  }
  args.addAll([
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
  ]);
  if (withAudio) {
    args.addAll(['-c:a', 'aac', '-shortest']);
  } else {
    args.add('-an');
  }
  args.add(clip.path);
  final gen = await Process.run('ffmpeg', args);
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

void _rewriteProject(String dbPath, String projectId, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads WHERE project_id=?',
      [doc.hash, doc.canonicalJson, projectId],
    );
    db.execute(
      'UPDATE project_heads SET snapshot_hash=? WHERE project_id=?',
      [doc.hash, projectId],
    );
  } finally {
    db.dispose();
  }
}

StudioWorkspace _open(Directory root, String workspaceId) => StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: workspaceId,
      mediaLibraryPath: _mediaLibrary(),
      mediaRootPath: '${root.path}/media',
    );

Future<Map<String, dynamic>> _until(
  StudioWorkspace w,
  bool Function(Map<String, dynamic>) predicate,
) async {
  final end = DateTime.now().add(const Duration(seconds: 8));
  Map<String, dynamic> last = {};
  while (DateTime.now().isBefore(end)) {
    last = w.timelinePlayback;
    if (predicate(last)) return last;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  throw StateError('service timeout $last');
}

void main() {
  final lib = _mediaLibrary();

  test(
    'Foundation previewTimelineAt stacks two video tracks via S1 (no multi-track refuse)',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('foundation-multi-still-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');

      var w = _open(root, 'foundation-multi-still');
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

      final twoTrackDoc = ProjectDocument.fromJson(
        _twoVideoTracks(w.current.toJson()),
      );
      final pid = w.current.projectId;
      w.close();
      _rewriteProject('${root.path}/db', pid, twoTrackDoc);

      w = _open(root, 'foundation-multi-still');
      addTearDown(w.close);
      w.openDemo();
      expect(
        ((w.current.toJson()['sequences'][0]['tracks'] as List)
                .where((t) => t is Map && t['kind'] == 'video'))
            .length,
        2,
      );

      SourcePreviewFrame? foundation;
      Object? error;
      try {
        foundation = await w.previewTimelineAt(Q.of(0));
      } catch (e) {
        error = e;
      }
      expect(
        error,
        isNull,
        reason:
            'Foundation still preview must stack multi video tracks, not refuse. '
            'got: $error',
      );
      expect(foundation, isNotNull);
      expect(foundation!.width, 128);
      expect(foundation.height, 72);

      final source = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 128,
        canvasHeight: 72,
        nativeFrameSource: source,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final s1 = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: Map<String, dynamic>.from(w.current.toJson()),
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(s1.width, foundation.width);
      expect(s1.height, foundation.height);
      final cx = (foundation.width ~/ 2) * 4 +
          (foundation.height ~/ 2) * foundation.width * 4;
      expect(
        foundation.rgba[cx + 2],
        greaterThan(foundation.rgba[cx]),
        reason: 'order=1 blue should cover order=0 red',
      );
      expect(foundation.rgba[cx], s1.rgba[cx]);
      expect(foundation.rgba[cx + 1], s1.rgba[cx + 1]);
      expect(foundation.rgba[cx + 2], s1.rgba[cx + 2]);
    },
  );

  test(
    'Foundation renderTimelineFromAudioClock stacks two video tracks on delivery grid',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root =
          Directory.systemTemp.createTempSync('foundation-multi-clock-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final red = await _colorClip(root, 'red', 'red', withAudio: true);
      final blue = await _colorClip(root, 'blue', 'blue', withAudio: true);

      var w = _open(root, 'foundation-multi-clock');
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

      final twoTrackDoc = ProjectDocument.fromJson(
        _twoVideoTracks(w.current.toJson()),
      );
      final pid = w.current.projectId;
      w.close();
      _rewriteProject('${root.path}/db', pid, twoTrackDoc);

      w = _open(root, 'foundation-multi-clock');
      addTearDown(w.close);
      w.openDemo();

      await w.playTimeline(includeEmbeddedAudioInProgramAudio: true);
      await _until(
        w,
        (s) =>
            s['clockValid'] == true &&
            s['state'] == 'playing' &&
            (s['presentedSample'] as int) >= 0,
      );

      TimelinePreviewFrame? frame;
      Object? error;
      for (var i = 0; i < 40; i++) {
        try {
          frame = await w.renderTimelineFromAudioClock();
          if (frame != null) break;
        } on StudioException catch (e) {
          if (e.code != 'TIMELINE_FRAME_STALE' &&
              e.code != 'TIMELINE_RENDER_BUSY') {
            error = e;
            break;
          }
        } catch (e) {
          error = e;
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(error, isNull, reason: 'audio-clock multi-track must not refuse: $error');
      expect(frame, isNotNull);
      expect(frame!.pixels.width, 128);
      expect(frame.pixels.height, 72);
      final rgba = frame.pixels.rgba;
      final cx = 64 * 4 + 36 * 128 * 4;
      expect(rgba[cx + 2], greaterThan(rgba[cx]));

      final clock = w.timelinePlayback;
      final sample = clock['presentedSample'] as int;
      final seq = w.current.toJson()['sequences'][0] as Map;
      final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
      var time = Q.of(sample, 48000);
      final duration = Q.fromJson(
        Map<String, dynamic>.from(seq['duration'] as Map),
      );
      if (time >= duration && time - duration <= Q.of(1, 48000)) {
        time = time - Q.of(1, 48000);
      }
      final frameCount =
          fps.frameIndex(duration, Rounding.tiesToEven).toInt();
      var deliveryFrameIndex =
          fps.frameIndex(time, Rounding.floor).toInt();
      if (frameCount > 0 && deliveryFrameIndex >= frameCount) {
        deliveryFrameIndex = frameCount - 1;
      }
      if (deliveryFrameIndex < 0) deliveryFrameIndex = 0;
      final source = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 128,
        canvasHeight: 72,
        nativeFrameSource: source,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final s1 = await compositor.composePixels(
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
      expect(frame.pixels.width, s1.width);
      expect(frame.pixels.height, s1.height);
      expect(
        Uint8List.fromList(frame.pixels.rgba).sublist(cx, cx + 3),
        equals(s1.rgba.sublist(cx, cx + 3)),
      );
    },
  );
}
