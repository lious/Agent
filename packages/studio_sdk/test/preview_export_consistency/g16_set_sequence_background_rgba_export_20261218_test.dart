import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G16: reversible SetSequenceBackgroundRgba edit command -> G15 preview
/// vs real exportVideo encodeS1, and official undo back to black.
/// Linux host CPU only; preview and export remain inconsistent overall
/// (six-platform device acceptance not claimed).

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  return null;
}

StudioWorkspace _open(Directory root, String lib, String id) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db-$id',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media-$id',
    );

Future<File> _colorClip(
  Directory root,
  String name,
  String color, {
  bool withTone = false,
  int durationSeconds = 2,
}) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-y',
    '-f',
    'lavfi',
    '-i',
    'color=c=$color:s=128x72:r=30:d=$durationSeconds',
    if (withTone) ...[
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:sample_rate=48000:duration=$durationSeconds',
    ],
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
    if (withTone) ...['-c:a', 'aac', '-ar', '48000', '-ac', '2'] else '-an',
    f.path,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

Map _seq(StudioWorkspace w) => w.current.toJson()['sequences'][0] as Map;

List<Map> _videoTracks(StudioWorkspace w) =>
    ((_seq(w)['tracks'] as List).cast<Map>())
        .where((t) => t['kind'] == 'video')
        .toList()
      ..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));

List<String> _videoClipIds(StudioWorkspace w) => [
  for (final t in _videoTracks(w))
    for (final i in (t['items'] as List).cast<Map>())
      if (i['source'] != null) i['id'] as String,
];

/// Move the second sequential video clip onto a new upper video track and
/// scale it to 50% so the canvas background shows around it.
String _makePipUpperTrack(StudioWorkspace w) {
  final vt = _videoTracks(w).first;
  final second = _videoClipIds(w)[1];
  final payload = buildClipboard(w.current, [second]);
  final newTrack = Map<String, dynamic>.from(jsonDecode(jsonEncode(vt)) as Map);
  final newTrackId = const Uuid().v7();
  newTrack['id'] = newTrackId;
  newTrack['items'] = <dynamic>[];
  newTrack['order'] = 1;
  newTrack['name'] = 'Video 2';
  w.edit(AddTrack(newTrack), expectedRevision: w.current.revision);
  w.edit(
    DeleteClip(second, ripple: true),
    expectedRevision: w.current.revision,
  );
  w.edit(
    PasteClips(
      payload,
      at: Q.of(0),
      targetTrackMap: {vt['id'] as String: newTrackId},
    ),
    expectedRevision: w.current.revision,
  );
  final upper = _videoTracks(w).singleWhere((t) => t['id'] == newTrackId);
  final upperId =
      ((upper['items'] as List).cast<Map>().firstWhere(
            (i) => i['source'] != null,
          ))['id']
          as String;
  w.edit(
    SetClipTransform(upperId, {
      ...identityTransform2d,
      'scaleX': .5,
      'scaleY': .5,
    }),
    expectedRevision: w.current.revision,
  );
  return upperId;
}

Future<Uint8List> _preview(StudioWorkspace w, int frame) async {
  final d = w.current.toJson();
  final seq = (d['sequences'] as List).first as Map;
  final media = w.media!;
  final doc = w.current;
  final compositor = S1ProgramCompositor(
    canvasWidth: seq['canvas']['width'] as int,
    canvasHeight: seq['canvas']['height'] as int,
    nativeFrameSource: S1NativeCpuFrameSource(
      liveDocument: () => doc,
      previewDocumentAt: w.previewTimelineDocumentAt,
      previewLayerDocumentAt: w.previewTimelineLayerDocumentAt,
      composeVideoTrackStack: media.composeVideoTrackStackAsync,
      admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
    ).call,
    rgbaToYuv420: media.convertProgramRgbaToYuv420,
    yuv420ToDisplayRgba: media.previewProgramYuv420,
    sequenceFps: FrameRate(seq['frameRate']['n'], seq['frameRate']['d']),
  );
  final rgba = await compositor.composePixels(
    ProgramCompositorInput(
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: captionEntriesFromProjectJson(d),
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(d),
      ),
      deliveryFrameIndex: frame,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  return Uint8List.fromList(rgba.rgba);
}

Future<Map<int, Uint8List>> _exportCaptures(
  StudioWorkspace w,
  Directory root,
  String name,
  List<int> frames,
) async {
  final receipt = await w.exportVideo(
    File('${root.path}/$name.mp4'),
    captureFrames: frames,
  );
  final caps = receipt['preEncoderRgbaDiagnostic'] as List;
  expect(caps.length, frames.length);
  return {
    for (final c in caps.cast<Map>())
      c['frame'] as int: Uint8List.fromList((c['rgba'] as List).cast<int>()),
  };
}

bool _eq(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

List<int> _canvas(StudioWorkspace w) {
  final c = _seq(w)['canvas'] as Map;
  return [c['width'] as int, c['height'] as int];
}

List<int> _px(StudioWorkspace w, Uint8List rgba, int x, int y) {
  final o = (y * _canvas(w)[0] + x) * 4;
  return [rgba[o], rgba[o + 1], rgba[o + 2]];
}

void _expectNear(List<int> actual, List<int> expected, {int tol = 3}) {
  for (var c = 0; c < 3; c++) {
    expect(
      (actual[c] - expected[c]).abs(),
      lessThanOrEqualTo(tol),
      reason: 'actual=$actual expected=$expected',
    );
  }
}

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final lib = _mediaLibrary();

  Future<(Directory, StudioWorkspace, File)> setup(
    String id, {
    int clips = 1,
    bool tone = false,
  }) async {
    if (lib == null) fail('native libstudio_media.so required');
    final root = Directory.systemTemp.createTempSync('g16-$id-');
    addTearDown(() => root.deleteSync(recursive: true));
    final w = _open(root, lib, id);
    addTearDown(w.close);
    w.openDemo();
    File? first;
    for (var i = 0; i < clips; i++) {
      final f = await _colorClip(
        root,
        'c$id$i',
        i == 0 ? 'red' : 'blue',
        withTone: tone && i == 0,
      );
      first ??= f;
      await w.importVideo(
        LocalFileGrant.fromUserSelection(f),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
    }
    return (root, w, first!);
  }

  Future<void> expectPreviewEqualsExport(
    StudioWorkspace w,
    Directory root,
    String name,
    List<int> frames,
  ) async {
    final exported = await _exportCaptures(w, root, name, frames);
    for (final f in frames) {
      final p = await _preview(w, f);
      expect(_eq(p, exported[f]!), isTrue, reason: '$name frame $f');
    }
  }

  test('gap frame: SetSequenceBackgroundRgba blue -> preview == real encodeS1 export; undo -> black preview == export == before', () async {
    final (root, w, _) = await setup('gap');
    w.edit(LiftClips(_videoClipIds(w)), expectedRevision: w.current.revision);
    final blackBefore = _seq(w)['backgroundRGBA'];
    expect(blackBefore, [0, 0, 0, 1]);
    final beforePreview = await _preview(w, 0);
    expect(_px(w, beforePreview, 2, 2), [0, 0, 0]);
    await expectPreviewEqualsExport(w, root, 'gap-before', [0, 10]);

    final seqId = _seq(w)['id'] as String;
    w.edit(
      SetSequenceBackgroundRgba(seqId, [0, 0, 1, 1]),
      expectedRevision: w.current.revision,
    );
    expect(_seq(w)['backgroundRGBA'], [0, 0, 1, 1]);
    final blue = await _preview(w, 0);
    _expectNear(_px(w, blue, 2, 2), [0, 0, 255]);
    await expectPreviewEqualsExport(w, root, 'gap-blue', [0, 10]);

    expect(w.canUndo, isTrue);
    w.undo(expectedRevision: w.current.revision);
    expect(_seq(w)['backgroundRGBA'], [0, 0, 0, 1]);
    final undone = await _preview(w, 0);
    expect(_eq(undone, beforePreview), isTrue);
    await expectPreviewEqualsExport(w, root, 'gap-undo', [0, 10]);

    w.redo(expectedRevision: w.current.revision);
    expect(_seq(w)['backgroundRGBA'], [0, 0, 1, 1]);
    final redone = await _preview(w, 0);
    expect(_eq(redone, blue), isTrue);
    await expectPreviewEqualsExport(w, root, 'gap-redo', [0, 10]);
  });

  test('crop + scale exposed canvas: command sets opaque white; preview == export; undo restores black', () async {
    final (root, w, _) = await setup('cropscale');
    final id = _videoClipIds(w).single;
    w.edit(
      SetClipCrop(id, {...identityCrop, 'left': .25}),
      expectedRevision: w.current.revision,
    );
    w.edit(
      SetClipTransform(id, {
        ...identityTransform2d,
        'scaleX': .6,
        'scaleY': .6,
      }),
      expectedRevision: w.current.revision,
    );
    final beforePreview = await _preview(w, 0);
    _expectNear(_px(w, beforePreview, 1, 1), [0, 0, 0]);

    w.edit(
      SetSequenceBackgroundRgba(_seq(w)['id'] as String, [1, 1, 1, 1]),
      expectedRevision: w.current.revision,
    );
    for (final f in [0, 15]) {
      _expectNear(_px(w, await _preview(w, f), 1, 1), [255, 255, 255]);
    }
    await expectPreviewEqualsExport(w, root, 'cs-white', [0, 15]);

    w.undo(expectedRevision: w.current.revision);
    expect(_seq(w)['backgroundRGBA'], [0, 0, 0, 1]);
    expect(_eq(await _preview(w, 0), beforePreview), isTrue);
    _expectNear(_px(w, await _preview(w, 0), 1, 1), [0, 0, 0]);
    await expectPreviewEqualsExport(w, root, 'cs-undo', [0, 15]);
  });

  test('multi-track PiP stack over command-set green background: exposed canvas is background, preview == export; undo black', () async {
    final (root, w, _) = await setup('pip', clips: 2);
    final upper = _makePipUpperTrack(w);
    final lower = _videoClipIds(w).firstWhere((c) => c != upper);
    w.edit(LiftClips([lower]), expectedRevision: w.current.revision);
    final beforePreview = await _preview(w, 0);

    w.edit(
      SetSequenceBackgroundRgba(_seq(w)['id'] as String, [0, 1, 0, 1]),
      expectedRevision: w.current.revision,
    );
    final p = await _preview(w, 0);
    _expectNear(_px(w, p, 2, 2), [0, 255, 0]);
    final cw = _canvas(w);
    final center = _px(w, p, cw[0] ~/ 2, cw[1] ~/ 2);
    expect(center[2], greaterThan(180), reason: 'center is upper PiP: $center');
    await expectPreviewEqualsExport(w, root, 'pip-green', [0]);

    w.undo(expectedRevision: w.current.revision);
    expect(_seq(w)['backgroundRGBA'], [0, 0, 0, 1]);
    expect(_eq(await _preview(w, 0), beforePreview), isTrue);
    await expectPreviewEqualsExport(w, root, 'pip-undo', [0]);
  });

  test('workspace rejects transparent / invalid rgba and unknown sequence fail-closed; document unchanged', () async {
    final (root, w, _) = await setup('reject');
    final seqId = _seq(w)['id'] as String;
    final hash = w.current.hash;
    for (final bad in <List<num>>[
      [1, 0, 0, 0.5],
      [1.5, 0, 0, 1],
      [0, 0, 1],
    ]) {
      expect(
        () => w.edit(
          SetSequenceBackgroundRgba(seqId, bad),
          expectedRevision: w.current.revision,
        ),
        _code('TIMELINE_BACKGROUND_UNSUPPORTED'),
        reason: '$bad',
      );
    }
    expect(
      () => w.edit(
        SetSequenceBackgroundRgba('not-the-root', [0, 0, 1, 1]),
        expectedRevision: w.current.revision,
      ),
      _code('PARENT_MISMATCH'),
    );
    expect(w.current.hash, hash);
    expect(root.existsSync(), isTrue);
  });

  test(
    'program audio PCM unchanged by command-set background and by undo',
    () async {
      final (root, w, _) = await setup('pcm', tone: true);
      Future<Uint8List> pcmOf(String name) => captureExportProgramPcm(() async {
        await w.exportVideo(
          File('${root.path}/$name.mp4'),
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        );
      });
      final black = await pcmOf('pcm-black');
      w.edit(
        SetSequenceBackgroundRgba(_seq(w)['id'] as String, [0, 0, 1, 1]),
        expectedRevision: w.current.revision,
      );
      expect(_seq(w)['backgroundRGBA'], [0, 0, 1, 1]);
      final blue = await pcmOf('pcm-blue');
      w.undo(expectedRevision: w.current.revision);
      final undone = await pcmOf('pcm-undo');
      expect(black.length, greaterThan(0));
      expect(_eq(black, blue), isTrue);
      expect(_eq(black, undone), isTrue);
    },
  );
}
