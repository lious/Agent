import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G15: opaque sequence.backgroundRGBA preview vs real exportVideo
/// encodeS1. Linux host CPU only; preview and export remain inconsistent
/// overall (six-platform device acceptance not claimed).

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

/// Test-only: persist a modified project JSON (e.g. sequence.backgroundRGBA)
/// into the workspace through the same preserved-resource adoption path used
/// by existing preview/export consistency tests. No product edit command for
/// backgroundRGBA exists in this slice.
Future<void> _adoptJson(
  StudioWorkspace w,
  Directory root,
  String tag,
  Map<String, dynamic> d,
  List<File> originals,
) async {
  final file = File('${root.path}/$tag.json')..writeAsStringSync(jsonEncode(d));
  final session = await ResourcePreservationSession.openJson(
    LocalFileGrant.fromUserSelection(file),
  );
  for (final f in originals) {
    await session.attach(LocalFileGrant.fromUserSelection(f));
  }
  await w.adoptPreservedResources(
    session,
    expectedCollectionReviewHash: session.collectionReviewHash,
    expectedActiveHash: w.current.hash,
    confirmed: true,
  );
}

Future<void> _setBackground(
  StudioWorkspace w,
  Directory root,
  String tag,
  List<Object?> bg,
  List<File> originals,
) async {
  final d = w.current.toJson();
  d['sequences'][0]['backgroundRGBA'] = bg;
  await _adoptJson(w, root, tag, d, originals);
  expect(w.current.toJson()['sequences'][0]['backgroundRGBA'], bg);
}

List<Map> _videoTracks(StudioWorkspace w) =>
    ((w.current.toJson()['sequences'] as List).first['tracks'] as List)
        .cast<Map>()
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

/// Decode one frame of the real exported MP4 to RGBA (display decode).
Future<Uint8List> _decodeExportFrame(File mp4, int frame) async {
  final out = File('${mp4.path}.f$frame.rgba');
  final r = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-y',
    '-i',
    mp4.path,
    '-vf',
    'select=eq(n\\,$frame)',
    '-frames:v',
    '1',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'rgba',
    out.path,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return out.readAsBytesSync();
}

bool _eq(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

List<int> _canvas(StudioWorkspace w) {
  final c = w.current.toJson()['sequences'][0]['canvas'] as Map;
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
    final root = Directory.systemTemp.createTempSync('g15-$id-');
    addTearDown(() => root.deleteSync(recursive: true));
    final w = _open(root, lib, id);
    addTearDown(w.close);
    w.openDemo();
    final files = <File>[];
    for (var i = 0; i < clips; i++) {
      final f = await _colorClip(
        root,
        'c$id$i',
        i == 0 ? 'red' : 'blue',
        withTone: tone && i == 0,
      );
      files.add(f);
      await w.importVideo(
        LocalFileGrant.fromUserSelection(f),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
    }
    return (root, w, files.first);
  }

  test('gap frame over opaque blue background: filled with background, preview == real encodeS1 export', () async {
    final (root, w, src) = await setup('gap');
    await _setBackground(w, root, 'gap-bg', [0, 0, 1, 1], [src]);
    w.edit(LiftClips(_videoClipIds(w)), expectedRevision: w.current.revision);
    final exported = await _exportCaptures(w, root, 'gap', [0, 10]);
    for (final f in [0, 10]) {
      final p = await _preview(w, f);
      expect(_eq(p, exported[f]!), isTrue, reason: 'frame $f');
      _expectNear(_px(w, p, 2, 2), [0, 0, 255]);
    }
    final decoded = await _decodeExportFrame(File('${root.path}/gap.mp4'), 0);
    _expectNear([decoded[0], decoded[1], decoded[2]], [0, 0, 255], tol: 8);
  });

  test(
    'all video tracks hidden over opaque green background shows background',
    () async {
      final (root, w, src) = await setup('hidden');
      await _setBackground(w, root, 'hidden-bg', [0, 1, 0, 1], [src]);
      final trackId = _videoTracks(w).first['id'] as String;
      w.edit(
        SetVisualTrackMuteSolo(trackId, muted: true, solo: false),
        expectedRevision: w.current.revision,
      );
      final exported = await _exportCaptures(w, root, 'hidden', [0]);
      final p = await _preview(w, 0);
      expect(_eq(p, exported[0]!), isTrue);
      _expectNear(_px(w, p, 2, 2), [0, 255, 0]);
    },
  );

  test('single-track 50% opacity clip over opaque blue background blends toward background', () async {
    final (root, w, src) = await setup('opacity');
    await _setBackground(w, root, 'opacity-bg', [0, 0, 1, 1], [src]);
    w.edit(
      SetClipOpacity(_videoClipIds(w).single, .5),
      expectedRevision: w.current.revision,
    );
    final exported = await _exportCaptures(w, root, 'opacity', [0, 20]);
    for (final f in [0, 20]) {
      final p = await _preview(w, f);
      expect(_eq(p, exported[f]!), isTrue, reason: 'frame $f');
      final px = _px(w, p, 10, 10);
      expect(
        px[2],
        greaterThan(100),
        reason: 'blue background shows through: $px',
      );
      expect(px[0], greaterThan(60), reason: 'red clip still contributes: $px');
    }
  });

  test(
    'single-track crop and scale expose opaque white background identically',
    () async {
      final (root, w, src) = await setup('cropscale');
      await _setBackground(w, root, 'cs-bg', [1, 1, 1, 1], [src]);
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
      final exported = await _exportCaptures(w, root, 'cs', [0, 15]);
      for (final f in [0, 15]) {
        final p = await _preview(w, f);
        expect(_eq(p, exported[f]!), isTrue, reason: 'frame $f');
        _expectNear(_px(w, p, 1, 1), [255, 255, 255]);
      }
    },
  );

  test('multi-track PiP stack over opaque blue background: exposed canvas is background, preview == export', () async {
    final (root, w, src) = await setup('pip', clips: 2);
    await _setBackground(
      w,
      root,
      'pip-bg',
      [0, 1, 0, 1],
      [src, File('${root.path}/cpip1.mp4')],
    );
    final upper = _makePipUpperTrack(w);
    final lower = _videoClipIds(w).firstWhere((c) => c != upper);
    w.edit(LiftClips([lower]), expectedRevision: w.current.revision);
    final exported = await _exportCaptures(w, root, 'pip', [0]);
    final p = await _preview(w, 0);
    expect(_eq(p, exported[0]!), isTrue);
    _expectNear(_px(w, p, 2, 2), [0, 255, 0]);
    final cw = _canvas(w);
    final center = _px(w, p, cw[0] ~/ 2, cw[1] ~/ 2);
    expect(
      center[2],
      greaterThan(180),
      reason: 'center is upper blue PiP: $center',
    );
    expect(
      center[1],
      lessThan(60),
      reason: 'center is upper blue PiP: $center',
    );
  });

  test(
    'black background [0, 0, 0, 1] unchanged: gap stays opaque black',
    () async {
      final (root, w, src) = await setup('black');
      w.edit(LiftClips(_videoClipIds(w)), expectedRevision: w.current.revision);
      final exported = await _exportCaptures(w, root, 'black', [0]);
      final p = await _preview(w, 0);
      expect(_eq(p, exported[0]!), isTrue);
      expect(_px(w, p, 2, 2), [0, 0, 0]);
      expect(src.existsSync(), isTrue);
    },
  );

  test('transparent / invalid backgroundRGBA stays fail-closed', () async {
    final (root, w, src) = await setup('reject');
    for (final bad in <List<Object?>>[
      [1, 0, 0, 0.5],
      [1.5, 0, 0, 1],
      [-0.2, 0, 0, 1],
    ]) {
      final d = w.current.toJson();
      d['sequences'][0]['backgroundRGBA'] = bad;
      Object? adoptError;
      try {
        await _adoptJson(w, root, 'bad', d, [src]);
      } catch (e) {
        adoptError = e;
      }
      if (adoptError != null) {
        expect(adoptError, isA<StudioException>(), reason: '$bad');
        expect(
          (adoptError as StudioException).code,
          anyOf(
            'TIMELINE_BACKGROUND_UNSUPPORTED',
            'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED',
            // Schema v9 range check rejects out-of-range values earlier.
            'SCHEMA_RANGE',
          ),
          reason: '$bad',
        );
      } else {
        await expectLater(
          w.exportVideo(File('${root.path}/bad.mp4'), captureFrames: [0]),
          _code('CANVAS_RENDER_POLICY_NOT_IMPLEMENTED'),
          reason: '$bad',
        );
      }
      expect(
        () => TimelineVideoGraph(ProjectDocument.fromJson(d)),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            anyOf('TIMELINE_BACKGROUND_UNSUPPORTED', 'SCHEMA_RANGE'),
          ),
        ),
      );
    }
  });

  test('program audio PCM unchanged by opaque non-black background', () async {
    final (root, w, src) = await setup('pcm', tone: true);
    Future<Uint8List> pcmOf(String name) => captureExportProgramPcm(() async {
      await w.exportVideo(
        File('${root.path}/$name.mp4'),
        includeEmbeddedAudio: true,
        includeEmbeddedAudioInProgramAudio: true,
      );
    });
    final black = await pcmOf('pcm-black');
    await _setBackground(w, root, 'pcm-bg', [0, 0, 1, 1], [src]);
    final blue = await pcmOf('pcm-blue');
    expect(black.length, greaterThan(0));
    expect(_eq(black, blue), isTrue);
  });
}
