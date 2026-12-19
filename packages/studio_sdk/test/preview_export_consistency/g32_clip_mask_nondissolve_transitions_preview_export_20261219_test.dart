@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G32 SDK end-to-end tests (S1-S9): clip mask inside all 8 non-dissolve
/// transition windows (wipe, push, slide, dipToColor, irisWipe, clockWipe,
/// lumaWipe, zoom) — preview (S1ProgramCompositor) == real encodeS1 export
/// (preEncoderRgbaDiagnostic) byte-for-byte.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const int _w = 128, _h = 72;

const List<String> _allEight = <String>[
  'wipe',
  'push',
  'slide',
  'dipToColor',
  'irisWipe',
  'clockWipe',
  'lumaWipe',
  'zoom',
];

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  return null;
}

bool _bytesEqual(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

List<int> _rgbaAt(Uint8List rgba, int width, int x, int y) {
  final off = (y * width + x) * 4;
  return [rgba[off], rgba[off + 1], rgba[off + 2], rgba[off + 3]];
}

String _px(Uint8List rgba, int x, int y) => '${_rgbaAt(rgba, _w, x, y)}';

int _maxDelta(Uint8List a, Uint8List b, Iterable<int> xs, Iterable<int> ys) {
  var mx = 0;
  for (final y in ys) {
    for (final x in xs) {
      final pa = _rgbaAt(a, _w, x, y);
      final pb = _rgbaAt(b, _w, x, y);
      for (var ch = 0; ch < 4; ch++) {
        final d = (pa[ch] - pb[ch]).abs();
        if (d > mx) mx = d;
      }
    }
  }
  return mx;
}

StudioWorkspace _open(Directory root, String lib, String id) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );

Future<File> _colorClip(
  Directory root,
  String name,
  String color, {
  bool withTone = false,
}) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=${_w}x$_h:r=30:d=1',
    if (withTone) ...[
      '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=1',
    ],
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    if (withTone) ...['-c:a', 'aac', '-ar', '48000', '-ac', '2'] else '-an',
    f.path,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

// ---- Minimal PNG writer (test fixture only) -------------------------------

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xffffffff;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xff] ^ (c >> 8);
  }
  return (c ^ 0xffffffff) & 0xffffffff;
}

void _u32(BytesBuilder b, int v) =>
    b.add([(v >> 24) & 0xff, (v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff]);

void _chunk(BytesBuilder b, String type, List<int> data) {
  _u32(b, data.length);
  final td = [...ascii.encode(type), ...data];
  b.add(td);
  _u32(b, _crc32(td));
}

Uint8List _encodeGrayPng(int w, int h, List<int> gray) {
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(gray.sublist(y * w, (y + 1) * w));
  }
  final out = BytesBuilder();
  out.add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 0, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

Uint8List _encodeRgbaPng(int w, int h, List<int> rgba) {
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(rgba.sublist(y * w * 4, (y + 1) * w * 4));
  }
  final out = BytesBuilder();
  out.add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 6, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

/// Left half (x < w/2) = 0, right half (x >= w/2) = 255.
List<int> _leftZeroMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) x < w ~/ 2 ? 0 : 255,
];

/// Right half (x >= w/2) = 0, left half (x < w/2) = 255.
List<int> _rightZeroMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) x >= w ~/ 2 ? 0 : 255,
];

// ---- Project helpers -------------------------------------------------------

void _rewriteStoredSnapshot(String dbPath, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    final nsj = doc.toJson()['namespace'] as Map;
    final ns = jsonEncode([nsj['appId'], nsj['tenantId'], nsj['workspaceId']]);
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) VALUES(?, ?, ?)',
      [ns, doc.hash, doc.canonicalJson],
    );
    db.execute(
      'UPDATE project_heads SET snapshot_hash=? WHERE ns=? AND project_id=?',
      [doc.hash, ns, doc.toJson()['projectId']],
    );
  } finally {
    db.dispose();
  }
}

List<Map> _videoTracks(StudioWorkspace w) =>
    ((w.current.toJson()['sequences'] as List).first['tracks'] as List)
        .cast<Map>()
        .where((t) => t['kind'] == 'video')
        .toList()
      ..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));

List<String> _trackClipIds(Map track) => [
  for (final i in (track['items'] as List).cast<Map>())
    if (i['source'] != null) i['id'] as String,
];

Map _clipById(Map<String, dynamic> d, String id) {
  for (final t in (d['sequences'] as List).first['tracks'] as List) {
    for (final i in (t as Map)['items'] as List) {
      if ((i as Map)['id'] == id) return i;
    }
  }
  throw StateError('clip $id');
}

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

EditOperation _transitionOp(String kind, String leftId, String rightId) {
  final b = _q(1, 6);
  return switch (kind) {
    'wipe' => SetWipeTransition(leftId, rightId, b, b, direction: 'left'),
    'push' => SetPushTransition(leftId, rightId, b, b, direction: 'left'),
    'slide' => SetSlideTransition(leftId, rightId, b, b, direction: 'left'),
    'dipToColor' => SetDipToColorTransition(
      leftId,
      rightId,
      b,
      b,
      colorRgb: const [0, 0, 0],
    ),
    'irisWipe' => SetIrisWipeTransition(leftId, rightId, b, b),
    'clockWipe' => SetClockWipeTransition(
      leftId,
      rightId,
      b,
      b,
      direction: 'clockwise',
    ),
    'lumaWipe' => SetLumaWipe(leftId, rightId, b, b, softness: 0.1),
    'zoom' => SetZoomTransition(leftId, rightId, b, b),
    'dissolve' => SetDissolve(leftId, rightId, b, b),
    _ => throw ArgumentError('unknown transition: $kind'),
  };
}

Future<StudioWorkspace> _imported(
  Directory root,
  String lib,
  String id,
  List<File> files,
) async {
  final w = _open(root, lib, id);
  w.openDemo();
  for (final f in files) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  return w;
}

/// Attaches one or more (clipId -> mask PNG) entries in a single snapshot rewrite.
Future<StudioWorkspace> _attachMasks(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  Map<String, Uint8List> masksByClipId, {
  bool invert = false,
  List<num> transform = const [1, 0, 0, 1, 0, 0],
}) async {
  final d = w.current.toJson();
  final existingBlobHashes = {
    for (final b in (d['blobs'] as List).cast<Map>()) b['hash'] as String,
  };
  var n = 0;
  for (final e in masksByClipId.entries) {
    final hash = rawBytesHash(e.value);
    await w.putVerifiedBlob(hash, e.value);
    if (existingBlobHashes.add(hash)) {
      (d['blobs'] as List).add({
        'hash': hash,
        'bytes': '${e.value.length}',
        'mime': 'image/png',
        'packagePath': 'assets/g32-mask-${hash.substring(7, 15)}.png',
        'role': 'mask',
      });
    }
    final eid = 'g32-mask-${n++}-${e.key.substring(e.key.length - 6)}';
    (d['effects'] as List).add({
      'id': eid,
      'version': '1',
      'owner': {'kind': 'clip', 'id': e.key},
      'pluginVersion': '1.0.0',
      'enabled': true,
      'keyframes': <dynamic>[],
      'extensions': <String, dynamic>{},
      'type': 'mask',
      'parameters': {
        'blobHash': hash,
        'transform': transform,
        'invert': invert,
      },
    });
    (_clipById(d, e.key)['effectIds'] as List).add(eid);
  }
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', doc);
  return _open(root, lib, id)..openDemo();
}

Future<StudioWorkspace> _singleTrackTransition(
  Directory root,
  String lib,
  String id,
  File a,
  File b,
  String kind,
) async {
  final w = await _imported(root, lib, id, [a, b]);
  final ids0 = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(ids0[0], 'out', _q(-1, 2)), expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'in', _q(3, 10)), expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'out', _q(-1, 5)), expectedRevision: w.current.revision);
  final right = buildClipboard(w.current, [ids0[1]]);
  w.edit(DeleteClip(ids0[1], ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(right, at: _q(1, 2)), expectedRevision: w.current.revision);
  final ids = _trackClipIds(_videoTracks(w).first);
  w.edit(_transitionOp(kind, ids[0], ids[1]), expectedRevision: w.current.revision);
  return w;
}

({String bottomClipId, String upperLeftId, String upperRightId})
_setupUpperTransition(StudioWorkspace w, String kind) {
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final orig = _trackClipIds(v0);
  final c0 = orig[0], c1 = orig[1], c2 = orig[2];
  w.edit(TrimClip(c1, 'out', _q(-1, 2)), expectedRevision: w.current.revision);
  w.edit(TrimClip(c2, 'in', _q(3, 10)), expectedRevision: w.current.revision);
  w.edit(TrimClip(c2, 'out', _q(-1, 5)), expectedRevision: w.current.revision);
  final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(v0)) as Map);
  final v1Id = const Uuid().v7();
  v1['id'] = v1Id;
  v1['items'] = <dynamic>[];
  v1['order'] = 1;
  v1['name'] = 'Video 2';
  w.edit(AddTrack(v1), expectedRevision: w.current.revision);
  final p1 = buildClipboard(w.current, [c1]);
  final p2 = buildClipboard(w.current, [c2]);
  w.edit(DeleteClip(c2, ripple: true), expectedRevision: w.current.revision);
  w.edit(DeleteClip(c1, ripple: true), expectedRevision: w.current.revision);
  w.edit(PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final ul = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(PasteClips(p2, at: _q(1, 2), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final ur = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != ul);
  w.edit(_transitionOp(kind, ul, ur), expectedRevision: w.current.revision);
  return (bottomClipId: c0, upperLeftId: ul, upperRightId: ur);
}

({String bottomLeftId, String bottomRightId, String upperClipId})
_setupBottomTransition(StudioWorkspace w, String kind) {
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final orig = _trackClipIds(v0);
  final c0 = orig[0], c1 = orig[1], c2 = orig[2];
  w.edit(TrimClip(c0, 'out', _q(-1, 2)), expectedRevision: w.current.revision);
  w.edit(TrimClip(c1, 'in', _q(3, 10)), expectedRevision: w.current.revision);
  w.edit(TrimClip(c1, 'out', _q(-1, 5)), expectedRevision: w.current.revision);
  final p1 = buildClipboard(w.current, [c1]);
  final p2 = buildClipboard(w.current, [c2]);
  w.edit(DeleteClip(c2, ripple: true), expectedRevision: w.current.revision);
  w.edit(DeleteClip(c1, ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(p1, at: _q(1, 2)), expectedRevision: w.current.revision);
  final bl = c0;
  final br = _trackClipIds(_videoTracks(w).first).firstWhere((id) => id != bl);
  w.edit(_transitionOp(kind, bl, br), expectedRevision: w.current.revision);
  final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(v0)) as Map);
  final v1Id = const Uuid().v7();
  v1['id'] = v1Id;
  v1['items'] = <dynamic>[];
  v1['order'] = 1;
  v1['name'] = 'Video 2';
  w.edit(AddTrack(v1), expectedRevision: w.current.revision);
  w.edit(PasteClips(p2, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final up = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(SetClipTransform(up, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
      expectedRevision: w.current.revision);
  return (bottomLeftId: bl, bottomRightId: br, upperClipId: up);
}

Future<Uint8List> _preview(StudioWorkspace w, int frame) async {
  final d = w.current.toJson();
  final seq = (d['sequences'] as List).first as Map;
  final media = w.media!;
  final doc = w.current;
  final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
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
    sequenceFps: fps,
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
  List<int> frames, {
  bool includeAudio = false,
}) async {
  final receipt = await w.exportVideo(
    File('${root.path}/$name.mp4'),
    captureFrames: frames,
    includeEmbeddedAudio: includeAudio,
    includeEmbeddedAudioInProgramAudio: includeAudio,
  );
  final caps = receipt['preEncoderRgbaDiagnostic'] as List;
  expect(caps.length, frames.length);
  return {
    for (final c in caps.cast<Map>())
      c['frame'] as int: Uint8List.fromList((c['rgba'] as List).cast<int>()),
  };
}

Future<String> _codeOf(Future<Object?> Function() f) async {
  try {
    await f();
    return 'NO_ERROR';
  } on StudioException catch (e) {
    return e.code;
  }
}

void main() {
  final lib = _mediaLibrary();
  final leftMask = _encodeGrayPng(_w, _h, _leftZeroMask());
  final rightMask = _encodeGrayPng(_w, _h, _rightZeroMask());

  late Directory sharedRoot;
  late File redClip, greenClip, blueClip, redToneClip, greenToneClip;

  setUpAll(() async {
    sharedRoot = await Directory.systemTemp.createTemp('g32-shared-media-');
    redClip = await _colorClip(sharedRoot, 'red', 'red');
    greenClip = await _colorClip(sharedRoot, 'green', 'green');
    blueClip = await _colorClip(sharedRoot, 'blue', 'blue');
    redToneClip = await _colorClip(sharedRoot, 'red_tone', 'red', withTone: true);
    greenToneClip = await _colorClip(sharedRoot, 'green_tone', 'green', withTone: true);
  });

  tearDownAll(() async {
    if (sharedRoot.existsSync()) {
      await sharedRoot.delete(recursive: true);
    }
  });

  Future<Directory> tempDir(String tag) async {
    final d = await Directory.systemTemp.createTemp('g32-$tag-');
    addTearDown(() async {
      if (d.existsSync()) await d.delete(recursive: true);
    });
    return d;
  }

  group('PEC G32 SDK: clip mask inside all 8 non-dissolve transition windows', () {
    test('S1: single-track black composite — all 8 transitions x left-leg mask (frames 13/15/17) preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s1');
      for (final kind in _allEight) {
        final ref = await _singleTrackTransition(root, lib, 's1-ref-$kind', redClip, greenClip, kind);
        addTearDown(ref.close);
        final refF13 = await _preview(ref, 13);
        final refF15 = await _preview(ref, 15);
        final refF17 = await _preview(ref, 17);

        var w = await _singleTrackTransition(root, lib, 's1-$kind', redClip, greenClip, kind);
        final ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMasks(w, root, lib, 's1-$kind', {ids[0]: leftMask});
        addTearDown(w.close);

        final exps = await _exportCaptures(w, root, 's1-$kind-out', [13, 15, 17]);
        var anyDiff = false;
        for (final entry in [(13, refF13), (15, refF15), (17, refF17)]) {
          final f = entry.$1;
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exps[f]!), isTrue, reason: 'S1 $kind f$f preview==export');
          if (!_bytesEqual(pre, entry.$2)) anyDiff = true;
        }
        expect(anyDiff, isTrue, reason: 'S1 $kind left mask must change output vs no-mask');
        final pre13 = await _preview(w, 13);
        final unmaskedDelta = _maxDelta(pre13, refF13, [112], [20]);
        print('G32 S1 $kind f13 left=${_px(pre13, 8, 36)} right=${_px(pre13, 112, 36)} unmaskedMaxDelta=$unmaskedDelta');
        expect(unmaskedDelta, lessThanOrEqualTo(2), reason: 'S1 $kind unmasked delta <= 2');
      }
    });

    test('S2: single-track black composite — all 8 transitions x right-leg-only mask + invert complementarity', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s2');
      for (final kind in _allEight) {
        final ref = await _singleTrackTransition(root, lib, 's2-ref-$kind', redClip, greenClip, kind);
        addTearDown(ref.close);
        final ref15 = await _preview(ref, 15);
        final ref17 = await _preview(ref, 17);

        var w = await _singleTrackTransition(root, lib, 's2-$kind', redClip, greenClip, kind);
        final ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMasks(w, root, lib, 's2-$kind', {ids[1]: rightMask});
        addTearDown(w.close);

        final exps = await _exportCaptures(w, root, 's2-$kind-out', [15, 17]);
        final pre15 = await _preview(w, 15);
        final pre17 = await _preview(w, 17);
        expect(_bytesEqual(pre15, exps[15]!), isTrue, reason: 'S2 $kind f15 preview==export');
        expect(_bytesEqual(pre17, exps[17]!), isTrue, reason: 'S2 $kind f17 preview==export');
        expect(
          !_bytesEqual(pre15, ref15) || !_bytesEqual(pre17, ref17),
          isTrue,
          reason: 'S2 $kind right mask must change output vs no-mask',
        );
      }

      // Invert complementarity on wipe and push.
      for (final kind in ['wipe', 'push']) {
        var wn = await _singleTrackTransition(root, lib, 's2-inv0-$kind', redClip, greenClip, kind);
        final idsN = _trackClipIds(_videoTracks(wn).first);
        wn = await _attachMasks(wn, root, lib, 's2-inv0-$kind', {idsN[1]: leftMask}, invert: false);
        addTearDown(wn.close);

        var wi = await _singleTrackTransition(root, lib, 's2-inv1-$kind', redClip, greenClip, kind);
        final idsI = _trackClipIds(_videoTracks(wi).first);
        wi = await _attachMasks(wi, root, lib, 's2-inv1-$kind', {idsI[1]: leftMask}, invert: true);
        addTearDown(wi.close);

        final pn = await _preview(wn, 17);
        final pi = await _preview(wi, 17);
        final ei = (await _exportCaptures(wi, root, 's2-inv1-$kind-out', [17]))[17]!;
        expect(_bytesEqual(pi, ei), isTrue, reason: 'S2 invert $kind preview==export');
        expect(_bytesEqual(pn, pi), isFalse, reason: 'S2 invert $kind complementary');
      }
    });

    test('S3: single-track black composite — all 8 transitions x both-legs different masks + push/slide/zoom motion proof', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s3');
      for (final kind in _allEight) {
        var w = await _singleTrackTransition(root, lib, 's3-$kind', redClip, greenClip, kind);
        final ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMasks(w, root, lib, 's3-$kind', {
          ids[0]: leftMask,
          ids[1]: rightMask,
        });
        addTearDown(w.close);
        final exps = await _exportCaptures(w, root, 's3-$kind-out', [13, 15, 17]);
        for (final f in [13, 15, 17]) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exps[f]!), isTrue, reason: 'S3 $kind f$f preview==export');
        }
        if (kind == 'push' || kind == 'slide' || kind == 'zoom') {
          final p15 = await _preview(w, 15);
          print('G32 S3 $kind f15 x8=${_px(p15, 8, 36)} x48=${_px(p15, 48, 36)} x80=${_px(p15, 80, 36)} x120=${_px(p15, 120, 36)}');
        }
      }

      // Motion proof for push: at frame 15 (p=0.5, direction='left'), right leg
      // enters from right so canvas x >= 64 samples right leg's source x in [0, 64).
      // With rightMask (source x < 64 unmasked, x >= 64 masked=0), canvas x=80
      // is unmasked green, whereas with leftMask on right leg, canvas x=80 is black!
      var pushRightLeftMask = await _singleTrackTransition(root, lib, 's3-push-move', redClip, greenClip, 'push');
      final pIds = _trackClipIds(_videoTracks(pushRightLeftMask).first);
      pushRightLeftMask = await _attachMasks(pushRightLeftMask, root, lib, 's3-push-move', {pIds[1]: leftMask});
      addTearDown(pushRightLeftMask.close);
      final pm15 = await _preview(pushRightLeftMask, 15);
      // Right leg's left half (masked to 0) has shifted into canvas right half (x=80, 112)!
      expect(_rgbaAt(pm15, _w, 80, 36).sublist(0, 3), [0, 0, 0], reason: 'push moves right-leg mask into x>=64');
      expect(_rgbaAt(pm15, _w, 112, 36).sublist(0, 3), [0, 0, 0]);
    });

    test('S4: out-of-window consistency (frames 2 & 28) + public previewTimelineAt for all 8 transitions', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s4');
      for (final kind in _allEight) {
        var w = await _singleTrackTransition(root, lib, 's4-$kind', redClip, greenClip, kind);
        final ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMasks(w, root, lib, 's4-$kind', {ids[0]: leftMask});
        addTearDown(w.close);

        final exps = await _exportCaptures(w, root, 's4-$kind-out', [2, 28]);
        final pre2 = await _preview(w, 2);
        final pre28 = await _preview(w, 28);
        expect(_bytesEqual(pre2, exps[2]!), isTrue, reason: 'S4 $kind f2 preview==export');
        expect(_bytesEqual(pre28, exps[28]!), isTrue, reason: 'S4 $kind f28 preview==export');
        // Frame 2 is on masked left leg: left half black, right half red.
        expect(_rgbaAt(pre2, _w, 8, 36).sublist(0, 3), [0, 0, 0]);
        expect(_rgbaAt(pre2, _w, 112, 36)[0], greaterThan(200));

        // Public previewTimelineAt succeeds outside window as well.
        final pub2 = await w.previewTimelineAt(_q(2, 30));
        final pub28 = await w.previewTimelineAt(_q(28, 30));
        expect(pub2.width, _w);
        expect(pub28.width, _w);
      }
    });

    test('S5: single-track G15 blue background & multi-track bottom track (with upper PiP) — all 8 transitions', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s5');
      for (final kind in _allEight) {
        // Single-track G15 blue background [0, 0, 1, 1] with left-leg mask
        var wg = await _singleTrackTransition(root, lib, 's5-g15-$kind', redClip, greenClip, kind);
        final seqId = (wg.current.toJson()['sequences'] as List).first['id'] as String;
        wg.edit(SetSequenceBackgroundRgba(seqId, const [0, 0, 1, 1]),
            expectedRevision: wg.current.revision);
        final gIds = _trackClipIds(_videoTracks(wg).first);
        wg = await _attachMasks(wg, root, lib, 's5-g15-$kind', {gIds[0]: leftMask});
        addTearDown(wg.close);

        final gExp = (await _exportCaptures(wg, root, 's5-g15-$kind-out', [13]))[13]!;
        final gPre = await _preview(wg, 13);
        expect(_bytesEqual(gPre, gExp), isTrue, reason: 'S5 G15 $kind f13 preview==export');
        // Left-leg mask = 0 on left half exposes G15 blue background at x=8
        // (for dipToColor phase 1, u=0.6 blends with black dip color, still blue > 0 or >= 0;
        // for wipe/push/slide/irisWipe/clockWipe/lumaWipe/zoom, blue shows clearly).
        if (kind != 'dipToColor' && kind != 'push') {
          final bx = (kind == 'wipe' || kind == 'slide') ? 48 : 8;
          expect(_rgbaAt(gPre, _w, bx, 36)[2], greaterThan(100),
              reason: 'S5 G15 $kind exposes blue bg at x=$bx: ${_px(gPre, bx, 36)}');
        }

        // Multi-track bottom visible track (with upper green PiP) + right-leg mask
        var wb = await _imported(root, lib, 's5-bot-$kind', [redClip, blueClip, greenClip]);
        final b = _setupBottomTransition(wb, kind);
        wb = await _attachMasks(wb, root, lib, 's5-bot-$kind', {b.bottomRightId: rightMask});
        addTearDown(wb.close);
        final bExp = (await _exportCaptures(wb, root, 's5-bot-$kind-out', [15]))[15]!;
        final bPre = await _preview(wb, 15);
        expect(_bytesEqual(bPre, bExp), isTrue, reason: 'S5 bottom $kind f15 preview==export');
      }
    });

    test('S6: upper track — all 8 transitions x left/right/bothDiff masks preview == export + wipe/push pixel proof', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s6');
      for (final kind in _allEight) {
        var w = await _imported(root, lib, 's6-up-$kind', [redClip, blueClip, greenClip]);
        final u = _setupUpperTransition(w, kind);
        // rightMask (x >= 64 masked=0) on upperLeftId, leftMask (x < 64 masked=0) on upperRightId:
        // for wipe direction='left' at f15 (boundary=64), x=8 selects masked right leg & x=120 selects masked left leg!
        // for push direction='left' at f15 (s=64), x=8 samples left leg's sx=72 (masked by rightMask)!
        w = await _attachMasks(w, root, lib, 's6-up-$kind', {
          u.upperLeftId: rightMask,
          u.upperRightId: leftMask,
        });
        addTearDown(w.close);
        final exp = (await _exportCaptures(w, root, 's6-up-$kind-out', [15]))[15]!;
        final pre = await _preview(w, 15);
        expect(_bytesEqual(pre, exp), isTrue, reason: 'S6 upper $kind f15 preview==export');
        if (kind == 'wipe' || kind == 'push') {
          final pLeft = _rgbaAt(pre, _w, 8, 36);
          final pRight = _rgbaAt(pre, _w, 120, 36);
          print('G32 S6 upper $kind f15 x8=$pLeft x120=$pRight');
          expect(pLeft[0], greaterThan(200),
              reason: 'S6 upper $kind mask exposes bottom red at x=8: $pLeft');
          if (kind == 'wipe') {
            expect(pRight[0], greaterThan(200),
                reason: 'S6 upper wipe left-leg mask exposes bottom red at x=120: $pRight');
          }
        }
      }
    });

    test('S7: leg opacity != 1 (left 0.5 / right 0.5) on wipe & push + mask matches native no-mask semantics', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s7');
      for (final kind in ['wipe', 'push']) {
        for (final which in ['left', 'right']) {
          // Reference without mask
          final ref = await _singleTrackTransition(root, lib, 's7-ref-$kind-$which', redClip, greenClip, kind);
          final refIds = _trackClipIds(_videoTracks(ref).first);
          ref.edit(SetClipOpacity(which == 'left' ? refIds[0] : refIds[1], 0.5),
              expectedRevision: ref.current.revision);
          addTearDown(ref.close);
          final ref15 = await _preview(ref, 15);

          // With mask on left leg (left half masked, right half unmasked)
          var w = await _singleTrackTransition(root, lib, 's7-$kind-$which', redClip, greenClip, kind);
          final ids = _trackClipIds(_videoTracks(w).first);
          w.edit(SetClipOpacity(which == 'left' ? ids[0] : ids[1], 0.5),
              expectedRevision: w.current.revision);
          // Attach mask to the OTHER leg so the 0.5-opacity leg is completely unmasked
          // and directly comparable to native no-mask transition output!
          w = await _attachMasks(w, root, lib, 's7-$kind-$which', {
            which == 'left' ? ids[1] : ids[0]: leftMask,
          });
          addTearDown(w.close);

          final exp15 = (await _exportCaptures(w, root, 's7-$kind-$which-out', [15]))[15]!;
          final pre15 = await _preview(w, 15);
          expect(_bytesEqual(pre15, exp15), isTrue, reason: 'S7 $kind $which preview==export');

          // At f15 (p=0.5, direction='left'):
          // - wipe: x < 64 is incoming (right leg), x >= 64 is outgoing (left leg)
          // - push: x < 64 is outgoing (left leg), x >= 64 is incoming (right leg)
          final sampleX = kind == 'wipe'
              ? (which == 'left' ? 96 : 16)
              : (which == 'left' ? 16 : 96);
          final got = _rgbaAt(pre15, _w, sampleX, 36);
          final want = _rgbaAt(ref15, _w, sampleX, 36);
          final delta = _maxDelta(pre15, ref15, [sampleX], [36]);
          print('G32 S7 $kind $which-opacity=0.5 x=$sampleX masked=$got nativeNoMask=$want delta=$delta');
          expect(delta, lessThanOrEqualTo(3),
              reason: 'S7 $kind $which opacity=0.5 must match native once-applied opacity: got=$got want=$want');
        }
      }
    });

    test('S8: fail-closed out-of-subset mask, baselines invariance & stillAlpha measurement', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s8');

      // PEC G39 migration (plan §3.8 #3): non-identity mask transform inside
      // wipe & lumaWipe (no same-clip effects) now succeeds on both sides with
      // preview == export at f15 and outside-window frames 2 / 28.
      for (final kind in ['wipe', 'lumaWipe']) {
        var w = await _singleTrackTransition(root, lib, 's8-bad-$kind', redClip, greenClip, kind);
        final ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMasks(
          w,
          root,
          lib,
          's8-bad-$kind',
          {ids[0]: leftMask},
          transform: const [2, 0, 0, 1, 0, 0],
        );
        addTearDown(w.close);
        for (final f in [2, 15, 28]) {
          final pre = await _preview(w, f);
          final exp = (await _exportCaptures(w, root, 's8-bad-$kind-out-f$f', [f]))[f]!;
          expect(_bytesEqual(pre, exp), isTrue, reason: 'S8 G39 $kind f$f');
        }
      }

      // Baselines: no-mask wipe/lumaWipe and G30 dissolve+mask still preview == export.
      for (final kind in ['wipe', 'lumaWipe']) {
        final w = await _singleTrackTransition(root, lib, 's8-base-$kind', redClip, greenClip, kind);
        addTearDown(w.close);
        final pre = await _preview(w, 15);
        final exp = (await _exportCaptures(w, root, 's8-base-$kind-out', [15]))[15]!;
        expect(_bytesEqual(pre, exp), isTrue, reason: 'S8 baseline $kind');
      }
      var wd = await _singleTrackTransition(root, lib, 's8-g30-dissolve', redClip, greenClip, 'dissolve');
      final dIds = _trackClipIds(_videoTracks(wd).first);
      wd = await _attachMasks(wd, root, lib, 's8-g30-dissolve', {dIds[0]: leftMask});
      addTearDown(wd.close);
      expect(
        _bytesEqual(await _preview(wd, 15), (await _exportCaptures(wd, root, 's8-g30-out', [15]))[15]!),
        isTrue,
        reason: 'S8 G30 dissolve+mask invariance',
      );

      // stillAlpha measurement (§3.7): transparent RGBA PNG still (top half alpha=128,
      // bottom half alpha=255) as left leg of wipe, with mask vs without mask.
      final rgbaStill = List<int>.filled(_w * _h * 4, 0);
      for (var y = 0; y < _h; y++) {
        for (var x = 0; x < _w; x++) {
          final o = (y * _w + x) * 4;
          rgbaStill[o] = 240;
          rgbaStill[o + 1] = 20;
          rgbaStill[o + 2] = 10;
          rgbaStill[o + 3] = y < _h ~/ 2 ? 128 : 255;
        }
      }
      final stillPng = _encodeRgbaPng(_w, _h, rgbaStill);
      Future<StudioWorkspace> stillWipe(String id, {required bool withMask}) async {
        var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'wipe');
        final raw = w.current.toJson();
        final leftClipId = _trackClipIds(_videoTracks(w).first)[0];
        final clip = _clipById(raw, leftClipId);
        final assetId = (clip['source'] as Map)['id'];
        final asset = (raw['assets'] as List).cast<Map>().singleWhere((a) => a['id'] == assetId);
        final hash = rawBytesHash(stillPng);
        await w.putVerifiedBlob(hash, stillPng);
        asset['kind'] = 'image';
        asset['streams'] = <dynamic>[];
        asset['name'] = 'still-alpha';
        asset['originalBlobHash'] = hash;
        asset['contentFingerprint'] = hash;
        (raw['blobs'] as List).add({
          'bytes': '${stillPng.length}',
          'hash': hash,
          'mime': 'image/png',
          'packagePath': 'originals/${hash.substring(7)}',
          'role': 'original',
        });
        (clip['source'] as Map)['streamId'] = null;
        final doc = ProjectDocument.fromJson(raw);
        w.close();
        _rewriteStoredSnapshot('${root.path}/db', doc);
        w = _open(root, lib, id)..openDemo();
        if (withMask) {
          final ids = _trackClipIds(_videoTracks(w).first);
          // Attach mask on right leg so left leg still is completely unmasked at x=16
          w = await _attachMasks(w, root, lib, id, {ids[1]: rightMask});
        }
        return w;
      }

      final wNoMask = await stillWipe('s8-still-nomask', withMask: false);
      addTearDown(wNoMask.close);
      final wMasked = await stillWipe('s8-still-mask', withMask: true);
      addTearDown(wMasked.close);

      // Measured finding (§3.7): image assets require streams=[] / streamId=null
      // (timeline_graph.dart:119-124), while lumaHandlesAvailable (luma_wipe.dart:145-148,
      // shared by all 8 non-dissolve transitions) requires a matching stream handle.
      // Thus stillAlpha asymmetry is unreachable in non-dissolve transitions: both
      // still+wipe (no mask) and still+wipe+mask fail closed identically with HANDLE_UNAVAILABLE.
      final pNoCode = await _codeOf(() => _preview(wNoMask, 15));
      final eNoCode = await _codeOf(() => _exportCaptures(wNoMask, root, 's8-still-nomask-out', [15]));
      final pMCode = await _codeOf(() => _preview(wMasked, 15));
      final eMCode = await _codeOf(() => _exportCaptures(wMasked, root, 's8-still-mask-out', [15]));
      print('G32 S8 stillAlpha wipe f15 noMask(preview=$pNoCode, export=$eNoCode) withMask(preview=$pMCode, export=$eMCode)');
      expect(pNoCode, 'HANDLE_UNAVAILABLE');
      expect(eNoCode, 'HANDLE_UNAVAILABLE');
      expect(pMCode, 'HANDLE_UNAVAILABLE');
      expect(eMCode, 'HANDLE_UNAVAILABLE');
    });

    test('S9: program audio PCM unchanged between wipe+mask and wipe without mask', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s9');
      final ref = await _singleTrackTransition(root, lib, 's9-ref', redToneClip, greenToneClip, 'wipe');
      addTearDown(ref.close);
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(ref, root, 's9-no-mask', [15], includeAudio: true);
      });
      var w = await _singleTrackTransition(root, lib, 's9-mask', redToneClip, greenToneClip, 'wipe');
      final ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMasks(w, root, lib, 's9-mask', {ids[0]: leftMask});
      addTearDown(w.close);
      final pcmWith = await captureExportProgramPcm(() async {
        await _exportCaptures(w, root, 's9-with-mask', [15], includeAudio: true);
      });
      print('G32 S9 PCM bytes noMask=${pcmNo.length} withMask=${pcmWith.length}');
      expect(pcmNo.length, greaterThan(0));
      expect(_bytesEqual(pcmNo, pcmWith), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
