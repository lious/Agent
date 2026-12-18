import 'dart:io';
import 'dart:typed_data';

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

Future<File> _colorClip(Directory root, String name, String color) async {
  final clip = File('${root.path}/$name.mp4');
  final gen = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-f',
    'lavfi',
    '-i',
    'color=c=$color:s=128x72:r=30:d=1',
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
    clip.path,
  ]);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  return clip;
}

/// Split the single video track into two tracks (order 0 under, order 1 over)
/// after two imports so each track holds one clip.
Map<String, dynamic> _twoVideoTracks(Map<String, dynamic> json) {
  final d = Map<String, dynamic>.from(json);
  final seq = Map<String, dynamic>.from(
    (d['sequences'] as List).first as Map,
  );
  final tracks = (seq['tracks'] as List)
      .map((t) => Map<String, dynamic>.from(t as Map))
      .toList();
  final videoIdx = tracks.indexWhere((t) => t['kind'] == 'video');
  expect(videoIdx, greaterThanOrEqualTo(0));
  final video = Map<String, dynamic>.from(tracks[videoIdx]);
  final items = (video['items'] as List)
      .map((i) => Map<String, dynamic>.from(i as Map))
      .toList();
  expect(items.length, greaterThanOrEqualTo(2),
      reason: 'need two imported clips');
  final lower = Map<String, dynamic>.from(video);
  final upper = Map<String, dynamic>.from(video);
  final upperId = const Uuid().v7();
  // Place both clips at timeline 0 so each track is contiguous (no IMPLICIT_GAP).
  final lowerItem = Map<String, dynamic>.from(items[0]);
  final upperItem = Map<String, dynamic>.from(items[1]);
  for (final item in [lowerItem, upperItem]) {
    final tr = Map<String, dynamic>.from(item['timelineRange'] as Map);
    tr['start'] = {'n': '0', 'd': 1};
    item['timelineRange'] = tr;
    final sr = Map<String, dynamic>.from(item['sourceRange'] as Map);
    // Keep source duration; align start to 0 for the still/color clip.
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
  // Sequence duration = max clip duration (both ~1s).
  final dur = Map<String, dynamic>.from(lowerItem['timelineRange']['duration'] as Map);
  seq['duration'] = dur;
  tracks[videoIdx] = lower;
  tracks.insert(videoIdx + 1, upper);
  seq['tracks'] = tracks;
  d['sequences'] = [seq];
  return d;
}

void main() {
  final lib = _mediaLibrary();

  test(
    'S5: two video tracks source-over — upper opaque covers lower',
    () async {
      if (lib == null) {
        fail('native libstudio_media.so required');
      }
      final root = Directory.systemTemp.createTempSync('s5-multi-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-multi',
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
      // Validate schema admits the split.
      final twoTrackDoc = ProjectDocument.fromJson(twoTrackJson);

      final source = S1NativeCpuFrameSource(
        liveDocument: () => twoTrackDoc,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 128,
        canvasHeight: 72,
        nativeFrameSource: source,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(twoTrackDoc.toJson()),
      );

      // Must not throw S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED on compositor path.
      final frame = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      expect(frame.width, 128);
      expect(frame.height, 72);
      // Upper track is blue (second import) — B channel should dominate R.
      expect(
        frame.rgba[2],
        greaterThan(frame.rgba[0]),
        reason:
            'order=1 blue track should source-over cover order=0 red. '
            'R=${frame.rgba[0]} G=${frame.rgba[1]} B=${frame.rgba[2]}',
      );
    },
  );

  test(
    'S5: upper 50% opacity applies once — matches single source-over, not double darken',
    () async {
      if (lib == null) {
        fail('native libstudio_media.so required');
      }
      final root = Directory.systemTemp.createTempSync('s5-opacity-once-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-opacity-once',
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
      // Upper track (order=1) clip gets 50% opacity.
      final seq = (twoTrackJson['sequences'] as List).first as Map;
      final tracks = seq['tracks'] as List;
      final upper = tracks.cast<Map>().singleWhere(
        (t) => t['kind'] == 'video' && t['order'] == 1,
      );
      final upperClip = (upper['items'] as List).first as Map;
      final upperClipId = upperClip['id'] as String;
      final eid = const Uuid().v7();
      final effects = List<dynamic>.from(twoTrackJson['effects'] as List? ?? []);
      effects.add({
        'id': eid,
        'version': '1',
        'owner': {'kind': 'clip', 'id': upperClipId},
        'type': 'opacity',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': {'value': 0.5},
        'keyframes': <dynamic>[],
        'extensions': <String, dynamic>{},
      });
      twoTrackJson['effects'] = effects;
      upperClip['effectIds'] = [
        ...List<dynamic>.from(upperClip['effectIds'] as List? ?? const []),
        eid,
      ];

      final twoTrackDoc = ProjectDocument.fromJson(twoTrackJson);
      final source = S1NativeCpuFrameSource(
        liveDocument: () => twoTrackDoc,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 128,
        canvasHeight: 72,
        nativeFrameSource: source,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(twoTrackDoc.toJson()),
      );

      final stacked = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      // Reference: lower full + upper full, source-over once at 50%.
      final lowerTrack = tracks.cast<Map>().singleWhere(
        (t) => t['kind'] == 'video' && t['order'] == 0,
      );
      final lowerOnly = ProjectDocument.fromJson(
        projectJsonWithSingleVideoTrack(
          projectJson: twoTrackDoc.toJson(),
          videoTrack: Map<String, dynamic>.from(lowerTrack),
        ),
      );
      final upperFullJson = projectJsonWithFullOpacityForTrackStack(
        projectJsonWithSingleVideoTrack(
          projectJson: twoTrackDoc.toJson(),
          videoTrack: Map<String, dynamic>.from(upper),
        ),
        clipId: upperClipId,
      );
      final upperOnly = ProjectDocument.fromJson(upperFullJson);
      final lowerPrev = await w.previewTimelineDocumentAt(lowerOnly, Q.of(0));
      final upperPrev = await w.previewTimelineDocumentAt(upperOnly, Q.of(0));
      final ref = Uint8List.fromList(lowerPrev.rgba);
      sourceOverVideoTrackLinearLightReference(
        destination: ref,
        source: Uint8List.fromList(upperPrev.rgba),
        opacityQ16: 32768,
      );

      // Center pixel: stacked must match once-blend, not double-darken.
      final mid = (stacked.width ~/ 2) + (stacked.height ~/ 2) * stacked.width;
      final si = mid * 4;
      for (var c = 0; c < 3; c++) {
        expect(
          (stacked.rgba[si + c] - ref[si + c]).abs(),
          lessThanOrEqualTo(8),
          reason:
              'channel $c stacked=${stacked.rgba[si + c]} ref=${ref[si + c]} '
              '(double opacity would push blue well below once-blend)',
        );
      }
      // And not nearly black from double darken toward black.
      expect(stacked.rgba[si] + stacked.rgba[si + 2], greaterThan(80));
    },
  );

  test(
    'S5: opacity once — independent control without projectJsonWithFullOpacity helper',
    () async {
      if (lib == null) {
        fail('native libstudio_media.so required');
      }
      final root = Directory.systemTemp.createTempSync('s5-opacity-indep-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-opacity-indep',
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
      final seq = (twoTrackJson['sequences'] as List).first as Map;
      final tracks = seq['tracks'] as List;
      final upper = tracks.cast<Map>().singleWhere(
        (t) => t['kind'] == 'video' && t['order'] == 1,
      );
      final upperClip = (upper['items'] as List).first as Map;
      final upperClipId = upperClip['id'] as String;
      final eid = const Uuid().v7();
      final effects = List<dynamic>.from(twoTrackJson['effects'] as List? ?? []);
      effects.add({
        'id': eid,
        'version': '1',
        'owner': {'kind': 'clip', 'id': upperClipId},
        'type': 'opacity',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': {'value': 0.5},
        'keyframes': <dynamic>[],
        'extensions': <String, dynamic>{},
      });
      twoTrackJson['effects'] = effects;
      upperClip['effectIds'] = [
        ...List<dynamic>.from(upperClip['effectIds'] as List? ?? const []),
        eid,
      ];

      final twoTrackDoc = ProjectDocument.fromJson(twoTrackJson);
      final source = S1NativeCpuFrameSource(
        liveDocument: () => twoTrackDoc,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 128,
        canvasHeight: 72,
        nativeFrameSource: source,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(twoTrackDoc.toJson()),
      );

      final stacked = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      // Fresh track maps from serialized doc — avoid shallow-copy mutation
      // of the shared twoTrackJson track/item maps.
      final docTracks =
          (twoTrackDoc.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
      final lowerTrackFresh = Map<String, dynamic>.from(
        docTracks.singleWhere((t) => t['kind'] == 'video' && t['order'] == 0),
      );
      lowerTrackFresh['items'] = [
        for (final i in (lowerTrackFresh['items'] as List))
          Map<String, dynamic>.from(i as Map),
      ];
      final upperTrackFresh = Map<String, dynamic>.from(
        docTracks.singleWhere((t) => t['kind'] == 'video' && t['order'] == 1),
      );
      upperTrackFresh['items'] = [
        for (final i in (upperTrackFresh['items'] as List))
          Map<String, dynamic>.from(i as Map),
      ];

      // Independent control: lower alone (no opacity) + upper alone with the
      // opacity effect REMOVED (not rewritten by helper). Confirms upper sample
      // is full brightness before one source-over at 50%.
      final lowerOnly = ProjectDocument.fromJson(
        projectJsonWithSingleVideoTrack(
          projectJson: twoTrackDoc.toJson(),
          videoTrack: lowerTrackFresh,
        ),
      );
      final upperNoOpacityJson = projectJsonWithSingleVideoTrack(
        projectJson: twoTrackDoc.toJson(),
        videoTrack: upperTrackFresh,
      );
      // Strip opacity effects entirely (do not use projectJsonWithFullOpacity*).
      upperNoOpacityJson['effects'] = [
        for (final raw in (upperNoOpacityJson['effects'] as List? ?? const []))
          if (raw is Map && raw['type'] != 'opacity')
            Map<String, dynamic>.from(raw),
      ];
      final upperItems =
          ((upperNoOpacityJson['sequences'] as List).first as Map)['tracks']
              as List;
      for (final t in upperItems) {
        if (t is! Map || t['kind'] != 'video') continue;
        for (final item in (t['items'] as List)) {
          if (item is Map) {
            item['effectIds'] = [
              for (final id in (item['effectIds'] as List? ?? const []))
                if (id != eid) id,
            ];
          }
        }
      }
      final upperNoOpacity = ProjectDocument.fromJson(upperNoOpacityJson);

      // Upper WITH 50% opacity alone (native composites onto black) — must be
      // darker than upper with opacity removed. Fresh track copy again.
      final upperHalfTrack = Map<String, dynamic>.from(
        docTracks.singleWhere((t) => t['kind'] == 'video' && t['order'] == 1),
      );
      upperHalfTrack['items'] = [
        for (final i in (upperHalfTrack['items'] as List))
          Map<String, dynamic>.from(i as Map),
      ];
      final upperHalfJson = projectJsonWithSingleVideoTrack(
        projectJson: twoTrackDoc.toJson(),
        videoTrack: upperHalfTrack,
      );
      final upperHalf = ProjectDocument.fromJson(upperHalfJson);

      final lowerPrev = await w.previewTimelineDocumentAt(lowerOnly, Q.of(0));
      final upperFullPrev =
          await w.previewTimelineDocumentAt(upperNoOpacity, Q.of(0));
      final upperHalfPrev =
          await w.previewTimelineDocumentAt(upperHalf, Q.of(0));

      final mid =
          (lowerPrev.width ~/ 2) + (lowerPrev.height ~/ 2) * lowerPrev.width;
      final si = mid * 4;
      expect(
        upperFullPrev.rgba[si + 2],
        greaterThan(upperHalfPrev.rgba[si + 2] + 40),
        reason:
            'upper without opacity must be brighter blue than native 50% onto black; '
            'fullB=${upperFullPrev.rgba[si + 2]} halfB=${upperHalfPrev.rgba[si + 2]}',
      );

      final ref = Uint8List.fromList(lowerPrev.rgba);
      sourceOverVideoTrackLinearLightReference(
        destination: ref,
        source: Uint8List.fromList(upperFullPrev.rgba),
        opacityQ16: 32768,
      );

      for (var c = 0; c < 3; c++) {
        expect(
          (stacked.rgba[si + c] - ref[si + c]).abs(),
          lessThanOrEqualTo(8),
          reason:
              'channel $c stacked=${stacked.rgba[si + c]} ref=${ref[si + c]} '
              '(independent full-upper + once 50% source-over)',
        );
      }
      expect(stacked.rgba[si] + stacked.rgba[si + 2], greaterThan(80));
    },
  );

  test(
    'TimelineVideoGraph still refuses multi-track (encoder graph path)',
    () {
      expect(
        () => admitS5ProgramScope(
          videoTrackCount: 2,
          clipRates: const [],
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED',
          ),
        ),
      );
    },
  );
}
