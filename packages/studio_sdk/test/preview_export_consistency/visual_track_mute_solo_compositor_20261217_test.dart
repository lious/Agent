import 'dart:io';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import '../support/fake_program_yuv420.dart';

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  for (final candidate in const [
    '/workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so',
    '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so',
  ]) {
    if (File(candidate).existsSync()) return candidate;
  }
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

Map<String, dynamic> _twoVideoTracks(Map<String, dynamic> json) {
  final d = Map<String, dynamic>.from(json);
  final seq = Map<String, dynamic>.from(
    (d['sequences'] as List).first as Map,
  );
  final tracks = (seq['tracks'] as List)
      .map((t) => Map<String, dynamic>.from(t as Map))
      .toList();
  final videoIdx = tracks.indexWhere((t) => t['kind'] == 'video');
  final video = Map<String, dynamic>.from(tracks[videoIdx]);
  final items = (video['items'] as List)
      .map((i) => Map<String, dynamic>.from(i as Map))
      .toList();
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

ProjectDocument _edit(ProjectDocument doc, EditOperation op) {
  var tick = 100;
  return applyEdit(
    doc,
    op,
    newId: () => '01950000-0000-7000-8000-${(++tick).toString().padLeft(12, '0')}',
    nextVersion: (_) => '${++tick}',
  );
}

Future<ProgramFramePixels> _compose(
  StudioWorkspace w,
  ProjectDocument doc, {
  List<Map<String, dynamic>>? overrideCaptions,
}) async {
  final source = S1NativeCpuFrameSource(
    liveDocument: () => doc,
    previewDocumentAt: w.previewTimelineDocumentAt,
  );
  final compositor = S1ProgramCompositor(
    canvasWidth: 128,
    canvasHeight: 72,
    nativeFrameSource: source.call,
    rgbaToYuv420: fakeProgramRgbaToYuv420,
    yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
  );
  final docJson = Map<String, dynamic>.from(doc.toJson());
  final snapshot = NormalizedTimelineSnapshot(
    mediaVersionsByClipId: const {},
    captionEntries:
        overrideCaptions ?? captionEntriesFromProjectJson(docJson, visibleOnly: true),
    captionFonts: const [],
    clipGainsByClipId: const {},
    includeEmbeddedAudioInProgramAudio: false,
    fixedProjectJson: docJson,
  );
  return compositor.composePixels(
    ProgramCompositorInput(
      snapshot: snapshot,
      deliveryFrameIndex: 0,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
}

void main() {
  final lib = _mediaLibrary();

  test(
    'Multi-track video mute / solo / all-muted render exact expected track or black on S1 compositor',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('vis-mute-solo-');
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
        workspaceId: 'vis-mute-solo',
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

      final twoTrackDoc = ProjectDocument.fromJson(_twoVideoTracks(w.current.toJson()));
      final videoTracks = ((twoTrackDoc.toJson()['sequences'][0]['tracks'] as List)
              .cast<Map<String, dynamic>>())
          .where((t) => t['kind'] == 'video')
          .toList();
      final v1Id = videoTracks[0]['id'] as String;
      final v2Id = videoTracks[1]['id'] as String;

      int centerR(ProgramFramePixels f) => f.rgba[((36 * 128 + 64) * 4) + 0];
      int centerG(ProgramFramePixels f) => f.rgba[((36 * 128 + 64) * 4) + 1];
      int centerB(ProgramFramePixels f) => f.rgba[((36 * 128 + 64) * 4) + 2];
      int centerA(ProgramFramePixels f) => f.rgba[((36 * 128 + 64) * 4) + 3];

      // 1. Default: V2 (blue) on top.
      final fDefault = await _compose(w, twoTrackDoc);
      expect(centerB(fDefault), greaterThan(180));
      expect(centerR(fDefault), lessThan(40));

      // 2. V2 muted -> V1 (red) becomes visible.
      final v2Muted = _edit(
        twoTrackDoc,
        SetVisualTrackMuteSolo(v2Id, muted: true, solo: false),
      );
      final fV2Muted = await _compose(w, v2Muted);
      expect(centerR(fV2Muted), greaterThan(180));
      expect(centerB(fV2Muted), lessThan(40));

      // 3. V1 solo -> V1 (red) becomes visible (hides non-solo V2).
      final v1Solo = _edit(
        twoTrackDoc,
        SetVisualTrackMuteSolo(v1Id, muted: false, solo: true),
      );
      final fV1Solo = await _compose(w, v1Solo);
      expect(centerR(fV1Solo), greaterThan(180));
      expect(centerB(fV1Solo), lessThan(40));
      expect(fV1Solo.rgba, orderedEquals(fV2Muted.rgba));

      // 4. V1 muted + solo -> all video tracks hidden -> opaque black (0,0,0,255).
      final v1MutedSolo = _edit(
        twoTrackDoc,
        SetVisualTrackMuteSolo(v1Id, muted: true, solo: true),
      );
      final fBlack = await _compose(w, v1MutedSolo);
      expect(centerR(fBlack), 0);
      expect(centerG(fBlack), 0);
      expect(centerB(fBlack), 0);
      expect(centerA(fBlack), 255);
      expect(fBlack.rgba, orderedEquals(opaqueBlackProgramRgba(128, 72)));
    },
  );

  test(
    'Caption track muted suppresses program-frame caption draw without S1_CAPTIONS_UNSUPPORTED or S4_CAPTION_SNAPSHOT_MISMATCH, keeps sidecar export intact, and visible caption omission still refuses',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('cap-mute-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final red = await _colorClip(root, 'red', 'red');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'cap-mute',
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

      final raw = Map<String, dynamic>.from(w.current.toJson());
      final seq = Map<String, dynamic>.from((raw['sequences'] as List).first as Map);
      final tracks = (seq['tracks'] as List)
          .map((t) => Map<String, dynamic>.from(t as Map))
          .toList();
      final capTrackId = const Uuid().v7();
      tracks.add({
        'id': capTrackId,
        'sequenceId': seq['id'],
        'kind': 'caption',
        'name': 'Captions',
        'order': 10,
        'locked': false,
        'targeted': false,
        'muted': false,
        'solo': false,
        'syncLock': false,
        'busId': null,
        'items': const <Object>[],
      });
      seq['tracks'] = tracks;
      raw['sequences'] = [seq];
      raw['captions'] = [
        {
          'id': const Uuid().v7(),
          'trackId': capTrackId,
          'version': seq['version'],
          'language': 'en',
          'text': 'Visible Caption',
          'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
          'timelineRange': {
            'start': {'n': '0', 'd': 1},
            'duration': {'n': '1', 'd': 1},
          },
          'styleEffectId': null,
          'manualFields': <String>[],
          'words': <Object>[],
          'speakerId': null,
        },
      ];
      final docWithVisibleCaption = ProjectDocument.fromJson(raw);

      // 1. Visible caption with omitted snapshot.captionEntries MUST still throw S4_CAPTION_SNAPSHOT_MISMATCH.
      await expectLater(
        () => _compose(w, docWithVisibleCaption, overrideCaptions: const []),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'S4_CAPTION_SNAPSHOT_MISMATCH'),
        ),
      );

      // 2. Mute caption track -> no font needed, no S1_CAPTIONS_UNSUPPORTED, no S4_CAPTION_SNAPSHOT_MISMATCH.
      final docWithMutedCaption = _edit(
        docWithVisibleCaption,
        SetVisualTrackMuteSolo(capTrackId, muted: true, solo: false),
      );
      final fMutedCap = await _compose(w, docWithMutedCaption);
      expect(fMutedCap.rgba[((36 * 128 + 64) * 4) + 0], greaterThan(180));

      // 3. Sidecar SRT/VTT exports on the muted-caption document remain completely untouched.
      final store = CaptionStore([
        for (final c in docWithMutedCaption.toJson()['captions'] as List)
          CaptionCue.fromProjectJson(Map<String, dynamic>.from(c as Map)),
      ]);
      final srt = CaptionFormats.encode(store, CaptionFormat.srt);
      final vtt = CaptionFormats.encode(store, CaptionFormat.vtt);
      expect(srt, contains('Visible Caption'));
      expect(vtt, contains('Visible Caption'));
    },
  );
}
