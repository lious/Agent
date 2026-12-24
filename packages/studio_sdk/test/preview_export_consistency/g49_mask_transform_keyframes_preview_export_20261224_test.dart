import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G49 SDK end-to-end tests (S1-S8): clip mask own `transform` keyframes
/// (hold / linear, 6-element numeric array), non-transition legs, non-transparent
/// stills, preview == real encodeS1 export (preEncoderRgbaDiagnostic).
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const int _w = 128, _h = 72;
const List<num> _idTf = [1, 0, 0, 1, 0, 0];

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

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

StudioWorkspace _open(Directory root, String lib, String id) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db_$id',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media_$id',
    );

Future<File> _colorClip(
  Directory root,
  String name,
  String color, {
  bool withTone = false,
}) async {
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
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
  ];
  final r = await Process.run('ffmpeg', args);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

// ---- Minimal PNG writers (test fixture only) -------------------------------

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

void _chunk(BytesBuilder b, String type, List<int> data, {bool corruptCrc = false}) {
  _u32(b, data.length);
  final td = [...ascii.encode(type), ...data];
  b.add(td);
  _u32(b, corruptCrc ? (_crc32(td) ^ 0x1) : _crc32(td));
}

Uint8List _encodeGrayPng(
  int w,
  int h,
  List<int> gray, {
  bool corruptCrc = false,
}) {
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(gray.sublist(y * w, (y + 1) * w));
  }
  final out = BytesBuilder()..add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 0, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()), corruptCrc: corruptCrc);
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

Uint8List _encodeRgbaPng(int w, int h, List<int> rgba) {
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(rgba.sublist(y * w * 4, (y + 1) * w * 4));
  }
  final out = BytesBuilder()..add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 6, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

Uint8List _rectMaskPng(
  int w,
  int h, {
  int x0 = 24,
  int y0 = 14,
  int x1 = 80,
  int y1 = 56,
  bool corruptCrc = false,
}) {
  final g = List<int>.filled(w * h, 0);
  for (var y = y0; y < y1 && y < h; y++) {
    for (var x = x0; x < x1 && x < w; x++) {
      g[y * w + x] = 255;
    }
  }
  return _encodeGrayPng(w, h, g, corruptCrc: corruptCrc);
}

Uint8List _stillPng(int r, int g, int b, {int alpha = 255}) {
  final rgba = List<int>.filled(_w * _h * 4, 0);
  for (var i = 0; i < _w * _h; i++) {
    rgba[i * 4] = r;
    rgba[i * 4 + 1] = g;
    rgba[i * 4 + 2] = b;
    rgba[i * 4 + 3] = alpha;
  }
  return _encodeRgbaPng(_w, _h, rgba);
}

// ---- Document / DB helpers -------------------------------------------------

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

Map _clipById(Map<String, dynamic> d, String clipId) {
  for (final s in d['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        if (c is Map && c['id'] == clipId) return c;
      }
    }
  }
  throw StateError('clip $clipId not found');
}

Map<String, dynamic> _mkf(
  String id,
  int n,
  int d,
  dynamic value, {
  String param = 'transform',
  String interpolation = 'linear',
}) => {
  'id': id,
  'param': param,
  'localTime': {'n': '$n', 'd': d},
  'value': value,
  'interpolation': interpolation,
  'easing': null,
};

Future<StudioWorkspace> _importVideos(
  Directory root,
  String lib,
  String id,
  List<File> files, {
  bool acknowledgeVideoOnly = true,
}) async {
  final w = _open(root, lib, id)..openDemo();
  for (final f in files) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: acknowledgeVideoOnly,
    );
  }
  return w;
}

Future<StudioWorkspace> _mutateAndReopen(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  void Function(Map<String, dynamic> d) mutate,
) async {
  final d = w.current.toJson();
  mutate(d);
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db_$id', doc);
  return _open(root, lib, id)..openDemo();
}

Future<StudioWorkspace> _replaceClipsWithStills(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  Map<String, Uint8List> clipStills,
) async {
  final d = w.current.toJson();
  final assets = (d['assets'] as List).cast<Map>();
  for (final e in clipStills.entries) {
    final clip = _clipById(d, e.key);
    final assetId = (clip['source'] as Map)['id'];
    final asset = assets.singleWhere((a) => a['id'] == assetId);
    final hash = rawBytesHash(e.value);
    await w.putVerifiedBlob(hash, e.value);
    asset['kind'] = 'image';
    asset['streams'] = <dynamic>[];
    asset['name'] = 'still_${e.key}';
    asset['originalBlobHash'] = hash;
    asset['contentFingerprint'] = hash;
    if (!(d['blobs'] as List).cast<Map>().any((b) => b['hash'] == hash)) {
      (d['blobs'] as List).add({
        'bytes': e.value.length.toString(),
        'hash': hash,
        'mime': 'image/png',
        'packagePath': 'originals/${hash.substring(7)}',
        'role': 'original',
      });
    }
    (clip['source'] as Map)['streamId'] = null;
  }
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db_$id', doc);
  return _open(root, lib, id)..openDemo();
}

Future<StudioWorkspace> _attachMask(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  String clipId,
  Uint8List maskPng, {
  bool invert = false,
  List<num> transform = _idTf,
  List<dynamic>? keyframes,
}) async {
  final hash = rawBytesHash(maskPng);
  await w.putVerifiedBlob(hash, maskPng);
  return _mutateAndReopen(w, root, lib, id, (d) {
    final blobs = d['blobs'] as List;
    if (!blobs.any((b) => b is Map && b['hash'] == hash)) {
      blobs.add({
        'bytes': maskPng.length.toString(),
        'hash': hash,
        'mime': 'image/png',
        'packagePath': 'assets/g49-mask-${hash.substring(7, 15)}.png',
        'role': 'mask',
      });
    }
    final eid = 'g49-mask-$clipId';
    (d['effects'] as List).add({
      'id': eid,
      'version': '1',
      'owner': {'kind': 'clip', 'id': clipId},
      'pluginVersion': '1.0.0',
      'enabled': true,
      'keyframes': keyframes ?? <dynamic>[],
      'extensions': <String, dynamic>{},
      'type': 'mask',
      'parameters': {
        'blobHash': hash,
        'transform': transform,
        'invert': invert,
      },
    });
    (_clipById(d, clipId)['effectIds'] as List).add(eid);
  });
}

Future<Uint8List> _compositorPreview(StudioWorkspace w, int frame) async {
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
  return rgba.rgba;
}

Future<Map<int, Uint8List>> _exportCaptures(
  StudioWorkspace w,
  Directory root,
  String name,
  List<int> frames, {
  bool includeAudio = false,
}) async {
  final out = <int, Uint8List>{};
  for (var i = 0; i < frames.length; i += 4) {
    final chunk =
        frames.sublist(i, i + 4 > frames.length ? frames.length : i + 4);
    final receipt = await w.exportVideo(
      File('${root.path}/${name}_c$i.mp4'),
      captureFrames: chunk,
      includeEmbeddedAudio: includeAudio,
      includeEmbeddedAudioInProgramAudio: includeAudio,
    );
    final caps = receipt['preEncoderRgbaDiagnostic'] as List;
    expect(caps.length, chunk.length);
    for (final c in caps.cast<Map>()) {
      out[c['frame'] as int] =
          Uint8List.fromList((c['rgba'] as List).cast<int>());
    }
  }
  return out;
}

Future<Map<int, Uint8List>> _assertThreeWayParity(
  StudioWorkspace w,
  Directory root,
  String name,
  List<int> frames,
) async {
  final exported = await _exportCaptures(w, root, name, frames);
  for (final f in frames) {
    final comp = await _compositorPreview(w, f);
    final direct = (await w.previewTimelineAt(_q(f, 30))).rgba;
    expect(
      _bytesEqual(comp, exported[f]!),
      isTrue,
      reason: '$name frame $f: compositor preview != export preEncoderRgba',
    );
    expect(
      _bytesEqual(direct, exported[f]!),
      isTrue,
      reason: '$name frame $f: previewTimelineAt != export preEncoderRgba',
    );
  }
  return exported;
}

Future<String> _captureCode(Future<void> Function() fn) async {
  try {
    await fn();
    return 'NO_ERROR';
  } on StudioException catch (e) {
    return e.code;
  }
}

EditOperation _transitionOp(String kind, String leftId, String rightId) {
  final b = _q(1, 6);
  return switch (kind) {
    'dissolve' => SetDissolve(leftId, rightId, b, b),
    'wipe' => SetWipeTransition(leftId, rightId, b, b),
    _ => throw ArgumentError('unknown transition: $kind'),
  };
}

Future<StudioWorkspace> _singleTrackTransition(
  Directory root,
  String lib,
  String id,
  File a,
  File b,
  String kind,
) async {
  final w = await _importVideos(root, lib, id, [a, b]);
  final ids0 = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(ids0[0], 'out', _q(-1, 2)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'in', _q(3, 10)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'out', _q(-1, 5)),
      expectedRevision: w.current.revision);
  final right = buildClipboard(w.current, [ids0[1]]);
  w.edit(DeleteClip(ids0[1], ripple: false),
      expectedRevision: w.current.revision);
  w.edit(PasteClips(right, at: _q(1, 2)),
      expectedRevision: w.current.revision);
  final ids = _trackClipIds(_videoTracks(w).first);
  w.edit(_transitionOp(kind, ids[0], ids[1]),
      expectedRevision: w.current.revision);
  return w;
}

({String bottomClipId, String upperLeftId, String upperRightId})
_setupUpperTransition(StudioWorkspace w, String kind) {
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final orig = _trackClipIds(v0);
  final c0 = orig[0], c1 = orig[1], c2 = orig[2];
  w.edit(TrimClip(c1, 'out', _q(-1, 2)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(c2, 'in', _q(3, 10)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(c2, 'out', _q(-1, 5)),
      expectedRevision: w.current.revision);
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
  final ul =
      _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(PasteClips(p2, at: _q(1, 2), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final ur = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != ul);
  w.edit(_transitionOp(kind, ul, ur), expectedRevision: w.current.revision);
  return (bottomClipId: c0, upperLeftId: ul, upperRightId: ur);
}

({String baseLeftId, String baseRightId, String upperClipId})
_setupBaseTransition(StudioWorkspace w, String kind) {
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final orig = _trackClipIds(v0);
  final c0 = orig[0], c1 = orig[1], c2 = orig[2];
  w.edit(TrimClip(c0, 'out', _q(-1, 2)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(c1, 'in', _q(3, 10)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(c1, 'out', _q(-1, 5)),
      expectedRevision: w.current.revision);
  final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(v0)) as Map);
  final v1Id = const Uuid().v7();
  v1['id'] = v1Id;
  v1['items'] = <dynamic>[];
  v1['order'] = 1;
  v1['name'] = 'Video 2';
  w.edit(AddTrack(v1), expectedRevision: w.current.revision);
  final pRight = buildClipboard(w.current, [c1]);
  final pUpper = buildClipboard(w.current, [c2]);
  w.edit(DeleteClip(c2, ripple: true), expectedRevision: w.current.revision);
  w.edit(DeleteClip(c1, ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(pRight, at: _q(1, 2)),
      expectedRevision: w.current.revision);
  w.edit(PasteClips(pUpper, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final baseIds = _trackClipIds(_videoTracks(w).first);
  final upperId =
      _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(_transitionOp(kind, baseIds[0], baseIds[1]),
      expectedRevision: w.current.revision);
  return (baseLeftId: baseIds[0], baseRightId: baseIds[1], upperClipId: upperId);
}

void main() {
  final lib = _mediaLibrary();
  final skipReason = lib == null ? 'STUDIO_MEDIA_LIBRARY not available' : null;

  late Directory root;
  late File redMp4;
  late File blueMp4;
  late File greenMp4;
  late File toneMp4;
  late Uint8List maskPng;

  setUpAll(() async {
    if (lib == null) return;
    root = await Directory.systemTemp.createTemp('g49_mask_kf_');
    redMp4 = await _colorClip(root, 'red', 'red');
    blueMp4 = await _colorClip(root, 'blue', 'blue');
    greenMp4 = await _colorClip(root, 'green', 'green');
    toneMp4 = await _colorClip(root, 'tone', 'yellow', withTone: true);
    maskPng = _rectMaskPng(_w, _h);
  });

  tearDownAll(() async {
    if (lib != null && root.existsSync()) {
      await root.delete(recursive: true);
    }
  });

  test('S1: single-track video identity base + linear translateX mask keyframes 3-way parity', () async {
    var w = await _importVideos(root, lib!, 's1', [redMp4]);
    final cid = _trackClipIds(_videoTracks(w).first).single;
    w = await _attachMask(
      w, root, lib, 's1', cid, maskPng,
      keyframes: [
        _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0], interpolation: 'linear'),
        _mkf('k1', 1, 1, [1, 0, 0, 1, 16, 0], interpolation: 'linear'),
      ],
    );
    try {
      final frames = await _assertThreeWayParity(w, root, 's1', [0, 7, 15, 22, 29]);
      expect(_bytesEqual(frames[0]!, frames[15]!), isFalse);
      expect(_bytesEqual(frames[15]!, frames[29]!), isFalse);
    } finally {
      w.close();
    }
  }, skip: skipReason);

  test('S2: non-identity base + rotation/scale linear + hold segment + invert + opacity', () async {
    var w = await _importVideos(root, lib!, 's2', [blueMp4]);
    final cid = _trackClipIds(_videoTracks(w).first).single;
    w.edit(SetClipOpacity(cid, 0.75), expectedRevision: w.current.revision);
    final theta = 0.25;
    final c = math.cos(theta), s = math.sin(theta);
    w = await _attachMask(
      w, root, lib, 's2', cid, maskPng,
      invert: true,
      transform: [1.2, 0, 0, 1.2, -6, -4],
      keyframes: [
        _mkf('k0', 0, 1, [1.2, 0, 0, 1.2, -6, -4], interpolation: 'linear'),
        _mkf('k1', 1, 2, [c, s, -s, c, 12, -2], interpolation: 'hold'),
        _mkf('k2', 4, 5, [0.8, 0, 0, 0.8, 20, 6], interpolation: 'linear'),
      ],
    );
    try {
      final frames = await _assertThreeWayParity(w, root, 's2', [0, 7, 15, 20, 24, 28]);
      // Frames 15 and 20 are both inside the hold segment [1/2, 4/5) -> identical.
      expect(_bytesEqual(frames[15]!, frames[20]!), isTrue);
      // Linear segment moves; hold -> k2 jumps.
      expect(_bytesEqual(frames[0]!, frames[7]!), isFalse);
      expect(_bytesEqual(frames[20]!, frames[24]!), isFalse);
    } finally {
      w.close();
    }
  }, skip: skipReason);

  test('S3: opaque still + multi-track bottom & upper track non-transition mask keyframes', () async {
    // Part A: opaque still
    var ws = await _importVideos(root, lib!, 's3_still', [redMp4]);
    final scid = _trackClipIds(_videoTracks(ws).first).single;
    ws = await _replaceClipsWithStills(ws, root, lib, 's3_still', {
      scid: _stillPng(200, 120, 40),
    });
    ws = await _attachMask(
      ws, root, lib, 's3_still', scid, maskPng,
      keyframes: [
        _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _mkf('k1', 1, 1, [1, 0, 0, 1, 14, 4]),
      ],
    );
    try {
      final sf = await _assertThreeWayParity(ws, root, 's3_still', [0, 15, 28]);
      expect(_bytesEqual(sf[0]!, sf[28]!), isFalse);
    } finally {
      ws.close();
    }

    // Part B: multi-track (bottom visible track + upper coverage track, no transitions)
    var wm = await _importVideos(root, lib, 's3_mt', [redMp4, greenMp4]);
    final v0 = _videoTracks(wm).first;
    final v0Id = v0['id'] as String;
    final orig = _trackClipIds(v0);
    final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(v0)) as Map);
    final v1Id = const Uuid().v7();
    v1['id'] = v1Id;
    v1['items'] = <dynamic>[];
    v1['order'] = 1;
    v1['name'] = 'Video 2';
    wm.edit(AddTrack(v1), expectedRevision: wm.current.revision);
    final pUpper = buildClipboard(wm.current, [orig[1]]);
    wm.edit(DeleteClip(orig[1], ripple: true), expectedRevision: wm.current.revision);
    wm.edit(PasteClips(pUpper, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
        expectedRevision: wm.current.revision);
    final bottomId = _trackClipIds(_videoTracks(wm).first).single;
    final upperId =
        _trackClipIds(_videoTracks(wm).singleWhere((t) => t['id'] == v1Id)).single;

    wm = await _attachMask(
      wm, root, lib, 's3_mt', bottomId, maskPng,
      keyframes: [
        _mkf('kb0', 0, 1, [1, 0, 0, 1, -8, 0]),
        _mkf('kb1', 1, 1, [1, 0, 0, 1, 8, 0]),
      ],
    );
    wm = await _attachMask(
      wm, root, lib, 's3_mt', upperId, maskPng,
      keyframes: [
        _mkf('ku0', 0, 1, [1, 0, 0, 1, 12, -4]),
        _mkf('ku1', 1, 1, [1, 0, 0, 1, -12, 4]),
      ],
    );
    try {
      final mf = await _assertThreeWayParity(wm, root, 's3_mt', [0, 10, 20, 29]);
      expect(_bytesEqual(mf[0]!, mf[29]!), isFalse);
    } finally {
      wm.close();
    }
  }, skip: skipReason);

  test('S4: constant keyframes == static G36 parity; identity frame == G26 parity; endpoint hold', () async {
    const tf = [1, 0, 0, 1, 10, -4];

    // Static G36 reference
    var wg36 = await _importVideos(root, lib!, 's4_g36', [redMp4]);
    final c36 = _trackClipIds(_videoTracks(wg36).first).single;
    wg36 = await _attachMask(wg36, root, lib, 's4_g36', c36, maskPng, transform: tf);
    // Constant G49 keyframes
    var wg49c = await _importVideos(root, lib, 's4_g49c', [redMp4]);
    final c49c = _trackClipIds(_videoTracks(wg49c).first).single;
    wg49c = await _attachMask(
      wg49c, root, lib, 's4_g49c', c49c, maskPng,
      transform: tf,
      keyframes: [
        _mkf('k0', 1, 5, tf),
        _mkf('k1', 4, 5, tf),
      ],
    );
    // Static G26 reference
    var wg26 = await _importVideos(root, lib, 's4_g26', [redMp4]);
    final c26 = _trackClipIds(_videoTracks(wg26).first).single;
    wg26 = await _attachMask(wg26, root, lib, 's4_g26', c26, maskPng, transform: _idTf);
    // G49 hitting identity at frame 0 (before first kf at 1/5) and at frame 6 (exact kf)
    var wg49i = await _importVideos(root, lib, 's4_g49i', [redMp4]);
    final c49i = _trackClipIds(_videoTracks(wg49i).first).single;
    wg49i = await _attachMask(
      wg49i, root, lib, 's4_g49i', c49i, maskPng,
      keyframes: [
        _mkf('k0', 1, 5, _idTf),
        _mkf('k1', 4, 5, tf),
      ],
    );
    try {
      final ref36 = await _exportCaptures(wg36, root, 's4_g36', [0, 15, 29]);
      final got49c = await _assertThreeWayParity(wg49c, root, 's4_g49c', [0, 15, 29]);
      for (final f in [0, 15, 29]) {
        expect(_bytesEqual(ref36[f]!, got49c[f]!), isTrue, reason: 'G49 const != G36 at f$f');
      }

      final ref26 = await _exportCaptures(wg26, root, 's4_g26', [0, 6]);
      final got49i = await _assertThreeWayParity(wg49i, root, 's4_g49i', [0, 6, 24, 29]);
      expect(_bytesEqual(ref26[0]!, got49i[0]!), isTrue, reason: 'pre-first-kf hold != G26');
      expect(_bytesEqual(ref26[6]!, got49i[6]!), isTrue, reason: 'exact identity kf != G26');
      expect(_bytesEqual(ref36[29]!, got49i[24]!), isTrue, reason: 'exact k1 != G36');
      expect(_bytesEqual(got49i[24]!, got49i[29]!), isTrue, reason: 'post-last-kf hold');
    } finally {
      wg36.close();
      wg49c.close();
      wg26.close();
      wg49i.close();
    }
  }, skip: skipReason);

  test('S5: singular intermediate delivery frame fails closed on whole range (even at frame 0)', () async {
    var w = await _importVideos(root, lib!, 's5_sing', [redMp4]);
    final cid = _trackClipIds(_videoTracks(w).first).single;
    w = await _attachMask(
      w, root, lib, 's5_sing', cid, maskPng,
      keyframes: [
        _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _mkf('k1', 1, 1, [-1, 0, 0, -1, 0, 0]),
      ],
    );
    try {
      final p0 = await _captureCode(() async => w.previewTimelineAt(_q(0, 30)));
      final p15 = await _captureCode(() async => w.previewTimelineAt(_q(15, 30)));
      final exp = await _captureCode(() async => w.exportVideo(File('${root.path}/s5.mp4')));
      expect(p0, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(p15, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(exp, 'UNSUPPORTED_EDIT_TECHNIQUE');
    } finally {
      w.close();
    }
  }, skip: skipReason);

  test('S6: fail-closed matrix (invert/blobHash kf, size mismatch, corrupt mask; PEC G50 migration: animated crop admitted; PEC G51 migration: transparent still admitted)', () async {
    Future<void> expectBothRefused(
      String tag,
      StudioWorkspace w, {
      String code = 'UNSUPPORTED_EDIT_TECHNIQUE',
    }) async {
      try {
        final p = await _captureCode(() async => w.previewTimelineAt(_q(10, 30)));
        final e = await _captureCode(() async => w.exportVideo(File('${root.path}/$tag.mp4')));
        expect(p, code, reason: '$tag preview');
        expect(e, code, reason: '$tag export');
      } finally {
        w.close();
      }
    }

    // 1. invert keyframe
    var w1 = await _importVideos(root, lib!, 's6_inv', [redMp4]);
    w1 = await _attachMask(
      w1, root, lib, 's6_inv', _trackClipIds(_videoTracks(w1).first).single, maskPng,
      keyframes: [_mkf('k0', 0, 1, 1, param: 'invert')],
    );
    await expectBothRefused('s6_inv', w1);

    // 2. blobHash keyframe
    var w2 = await _importVideos(root, lib, 's6_blob', [redMp4]);
    w2 = await _attachMask(
      w2, root, lib, 's6_blob', _trackClipIds(_videoTracks(w2).first).single, maskPng,
      keyframes: [_mkf('k0', 0, 1, 1, param: 'blobHash')],
    );
    await expectBothRefused('s6_blob', w2);

    // 3. mask size mismatch
    var w3 = await _importVideos(root, lib, 's6_size', [redMp4]);
    w3 = await _attachMask(
      w3, root, lib, 's6_size', _trackClipIds(_videoTracks(w3).first).single,
      _rectMaskPng(64, 36, x0: 8, y0: 4, x1: 40, y1: 24),
      keyframes: [
        _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _mkf('k1', 1, 1, [1, 0, 0, 1, 8, 0]),
      ],
    );
    // PEC G53 migration: 64x36 keyframed mask admitted; three-way
    // preview == export.
    try {
      await _assertThreeWayParity(w3, root, 's6_size_parity', [0, 10, 29]);
    } finally {
      w3.close();
    }

    // 4. corrupt mask PNG
    var w4 = await _importVideos(root, lib, 's6_corrupt', [redMp4]);
    w4 = await _attachMask(
      w4, root, lib, 's6_corrupt', _trackClipIds(_videoTracks(w4).first).single,
      _rectMaskPng(_w, _h, corruptCrc: true),
      keyframes: [
        _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _mkf('k1', 1, 1, [1, 0, 0, 1, 8, 0]),
      ],
    );
    await expectBothRefused('s6_corrupt', w4, code: 'MASK_MEDIA_UNSUPPORTED');

    // 5. PEC G51 migration: transparent still + mask transform keyframes is now
    // admitted by PEC G51 (decodable transparent still, decoded size == frame
    // size, non-transition leg); assert 3-way byte-for-byte parity, time
    // variation, and that the still alpha is preserved (differs from the same
    // fixture with an opaque still).
    var w5 = await _importVideos(root, lib, 's6_tstill', [redMp4]);
    final c5 = _trackClipIds(_videoTracks(w5).first).single;
    w5 = await _replaceClipsWithStills(w5, root, lib, 's6_tstill', {
      c5: _stillPng(200, 80, 40, alpha: 128),
    });
    w5 = await _attachMask(
      w5, root, lib, 's6_tstill', c5, maskPng,
      keyframes: [
        _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _mkf('k1', 1, 1, [1, 0, 0, 1, 8, 0]),
      ],
    );
    var w5o = await _importVideos(root, lib, 's6_tstill_opaque', [redMp4]);
    final c5o = _trackClipIds(_videoTracks(w5o).first).single;
    w5o = await _replaceClipsWithStills(w5o, root, lib, 's6_tstill_opaque', {
      c5o: _stillPng(200, 80, 40),
    });
    w5o = await _attachMask(
      w5o, root, lib, 's6_tstill_opaque', c5o, maskPng,
      keyframes: [
        _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _mkf('k1', 1, 1, [1, 0, 0, 1, 8, 0]),
      ],
    );
    try {
      final f5 = await _assertThreeWayParity(w5, root, 's6_tstill', [0, 10, 25]);
      expect(_bytesEqual(f5[0]!, f5[25]!), isFalse);
      final f5o = await _assertThreeWayParity(w5o, root, 's6_tstill_opaque', [10]);
      expect(_bytesEqual(f5[10]!, f5o[10]!), isFalse,
          reason: 'transparent still keeps its alpha (differs from opaque still)');
    } finally {
      w5.close();
      w5o.close();
    }

    // 6. PEC G50 migration: same-clip animated crop + mask transform keyframes
    // is now admitted by PEC G50; assert 3-way byte-for-byte parity & time variation.
    var w6 = await _importVideos(root, lib, 's6_crop', [redMp4]);
    final c6 = _trackClipIds(_videoTracks(w6).first).single;
    w6.edit(
      SetClipCrop(c6, {...identityCrop, 'left': 0.1}),
      expectedRevision: w6.current.revision,
    );
    w6 = await _attachMask(
      w6, root, lib, 's6_crop', c6, maskPng,
      keyframes: [
        _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _mkf('k1', 1, 1, [1, 0, 0, 1, 8, 0]),
      ],
    );
    w6 = await _mutateAndReopen(w6, root, lib, 's6_crop', (d) {
      final ce = (d['effects'] as List).cast<Map>().singleWhere(
            (e) => e['type'] == 'crop' && (e['owner'] as Map)['id'] == c6,
          );
      ce['keyframes'] = [
        {
          'id': 'ck0',
          'param': 'left',
          'localTime': {'n': '0', 'd': 1},
          'value': 0.0,
          'interpolation': 'linear',
          'easing': null,
        },
        {
          'id': 'ck1',
          'param': 'left',
          'localTime': {'n': '1', 'd': 1},
          'value': 0.2,
          'interpolation': 'linear',
          'easing': null,
        },
      ];
    });
    try {
      final f6 = await _assertThreeWayParity(w6, root, 's6_crop', [0, 10, 20]);
      expect(_bytesEqual(f6[0]!, f6[20]!), isFalse);
    } finally {
      w6.close();
    }
  }, skip: skipReason);

  test('S7: PEC G52 migration: transition legs with mask transform keyframes render with 3-way parity (single-track, bottom, upper)', () async {
    final kfs = [
      _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
      _mkf('k1', 1, 2, [1, 0, 0, 1, 10, 0]),
    ];

    // PEC G52 migration: mask transform keyframes on transition legs are now
    // baked per isolated leg (plan R1, option A2). Previously these 5 groups
    // asserted UNSUPPORTED_EDIT_TECHNIQUE on out-of-window preview, in-window
    // preview and export; they now assert 3-way byte-for-byte parity
    // (compositor preview == previewTimelineAt == export preEncoderRgba) on
    // out-of-window frames 2/28 and in-window frames 11/15/18, plus that the
    // in-window result changes between frames as the mask keyframes advance.
    Future<void> checkTrans(String tag, StudioWorkspace w,
        {bool expectVaries = true}) async {
      try {
        final frames =
            await _assertThreeWayParity(w, root, tag, [2, 11, 15, 18, 28]);
        if (expectVaries) {
          expect(_bytesEqual(frames[11]!, frames[18]!), isFalse,
              reason: '$tag in-window result changes with mask keyframes');
        }
      } finally {
        w.close();
      }
    }

    // 1. Single-track dissolve leg
    var w1 = await _singleTrackTransition(root, lib!, 's7_st_dis', redMp4, blueMp4, 'dissolve');
    w1 = await _attachMask(w1, root, lib, 's7_st_dis', _trackClipIds(_videoTracks(w1).first).first, maskPng, keyframes: kfs);
    await checkTrans('st_dissolve', w1);

    // 2. Single-track wipe leg
    var w2 = await _singleTrackTransition(root, lib, 's7_st_wipe', redMp4, blueMp4, 'wipe');
    w2 = await _attachMask(w2, root, lib, 's7_st_wipe', _trackClipIds(_videoTracks(w2).first).first, maskPng, keyframes: kfs);
    await checkTrans('st_wipe', w2);

    // 3. Multi-track bottom dissolve leg
    var w3 = await _importVideos(root, lib, 's7_mt_bot', [redMp4, blueMp4, greenMp4]);
    final b3 = _setupBaseTransition(w3, 'dissolve');
    w3 = await _attachMask(w3, root, lib, 's7_mt_bot', b3.baseLeftId, maskPng, keyframes: kfs);
    // The bottom track is fully covered by the opaque upper clip of this
    // fixture, so its in-window frames need not differ; 3-way parity is the
    // assertion here.
    await checkTrans('mt_bottom_dissolve', w3, expectVaries: false);

    // 4. Multi-track upper dissolve leg (isolated-leg guard; PEC G52 migration)
    var w4 = await _importVideos(root, lib, 's7_mt_up_dis', [redMp4, blueMp4, greenMp4]);
    final u4 = _setupUpperTransition(w4, 'dissolve');
    w4 = await _attachMask(w4, root, lib, 's7_mt_up_dis', u4.upperLeftId, maskPng, keyframes: kfs);
    await checkTrans('mt_upper_dissolve', w4);

    // 5. Multi-track upper wipe leg (isolated-leg guard; PEC G52 migration)
    var w5 = await _importVideos(root, lib, 's7_mt_up_wipe', [redMp4, blueMp4, greenMp4]);
    final u5 = _setupUpperTransition(w5, 'wipe');
    w5 = await _attachMask(w5, root, lib, 's7_mt_up_wipe', u5.upperLeftId, maskPng, keyframes: kfs);
    await checkTrans('mt_upper_wipe', w5);
  }, skip: skipReason);

  test('S8: program audio PCM byte-for-byte parity with vs without mask transform keyframes', () async {
    var wPlain = await _importVideos(root, lib!, 's8_plain', [toneMp4]);
    var wMask = await _importVideos(root, lib, 's8_mask', [toneMp4]);
    final cid = _trackClipIds(_videoTracks(wMask).first).single;
    wMask = await _attachMask(
      wMask, root, lib, 's8_mask', cid, maskPng,
      keyframes: [
        _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _mkf('k1', 1, 1, [1, 0, 0, 1, 12, 0]),
      ],
    );
    try {
      final pcmPlain = await captureExportProgramPcm(
        () => wPlain.exportVideo(
          File('${root.path}/s8_plain.mp4'),
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        ),
        expectedSamples: 48000,
      );
      final pcmMask = await captureExportProgramPcm(
        () => wMask.exportVideo(
          File('${root.path}/s8_mask.mp4'),
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        ),
        expectedSamples: 48000,
      );
      // ignore: avoid_print
      print('G49_S8_PCM_BYTES=${pcmMask.length}');
      expect(pcmMask.length, greaterThan(0));
      expect(_bytesEqual(pcmPlain, pcmMask), isTrue);
    } finally {
      wPlain.close();
      wMask.close();
    }
  }, skip: skipReason);
}
