import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G42: transparent still (G27 / G29 / G31 decode subset) + non-identity
/// invertible static mask.transform + non-identity static same-clip crop /
/// transform2d / colorBasic / static opacity (outside transition windows).
/// Preview == real encodeS1 export (preEncoderRgbaDiagnostic).
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const int _w = 128, _h = 72;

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

int _maxDiff(List<int> a, List<int> b) {
  if (a.length != b.length) return 255;
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
}

List<int> _rgbaAt(Uint8List rgba, int width, int x, int y) {
  final off = (y * width + x) * 4;
  return [rgba[off], rgba[off + 1], rgba[off + 2], rgba[off + 3]];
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

void _chunk(BytesBuilder b, String type, List<int> data) {
  _u32(b, data.length);
  final td = [...ascii.encode(type), ...data];
  b.add(td);
  _u32(b, _crc32(td));
}

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

Uint8List encodePng(
  int w,
  int h,
  List<int> gray, {
  int bitDepth = 8,
  int colorType = 0,
  int interlace = 0,
  bool corruptCrc = false,
}) {
  final raw = BytesBuilder();
  var prev = List<int>.filled(w, 0);
  for (var y = 0; y < h; y++) {
    final row = gray.sublist(y * w, (y + 1) * w);
    final f = y % 5;
    raw.addByte(f);
    for (var x = 0; x < w; x++) {
      final a = x > 0 ? row[x - 1] : 0;
      final b = prev[x];
      final c = x > 0 ? prev[x - 1] : 0;
      final v = switch (f) {
        0 => row[x],
        1 => row[x] - a,
        2 => row[x] - b,
        3 => row[x] - ((a + b) >> 1),
        _ => row[x] - _paeth(a, b, c),
      };
      raw.addByte(v & 0xff);
    }
    prev = row;
  }
  final out = BytesBuilder();
  out.add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([bitDepth, colorType, 0, 0, interlace]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  final z = ZLibCodec().encode(raw.toBytes());
  if (corruptCrc) {
    _u32(out, z.length);
    final td = [...ascii.encode('IDAT'), ...z];
    out.add(td);
    _u32(out, _crc32(td) ^ 0x1);
  } else {
    _chunk(out, 'IDAT', z);
  }
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

Uint8List encodeG27Png(
  int w,
  int h,
  List<int> samples, {
  required int colorType,
  int bitDepth = 8,
  int interlace = 0,
  List<int>? palette,
  List<int>? trns,
}) {
  final channels = switch (colorType) { 6 => 4, 4 => 2, 2 => 3, _ => 1 };
  final bpp = channels * (bitDepth == 16 ? 2 : 1);
  final rowBytes = w * bpp;
  final raw = BytesBuilder();
  var prev = List<int>.filled(rowBytes, 0);
  for (var y = 0; y < h; y++) {
    final row = samples.sublist(y * rowBytes, (y + 1) * rowBytes);
    final f = y % 5;
    raw.addByte(f);
    for (var x = 0; x < rowBytes; x++) {
      final a = x >= bpp ? row[x - bpp] : 0;
      final b = prev[x];
      final c = x >= bpp ? prev[x - bpp] : 0;
      final v = switch (f) {
        0 => row[x],
        1 => row[x] - a,
        2 => row[x] - b,
        3 => row[x] - ((a + b) >> 1),
        _ => row[x] - _paeth(a, b, c),
      };
      raw.addByte(v & 0xff);
    }
    prev = row;
  }
  final out = BytesBuilder();
  out.add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([bitDepth, colorType, 0, 0, interlace]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  if (palette != null) _chunk(out, 'PLTE', palette);
  if (trns != null) _chunk(out, 'tRNS', trns);
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

Uint8List encodeIndexedPng(
  int w,
  int h,
  List<int> indices, {
  required List<int> palette,
  List<int>? trns,
}) {
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(indices.sublist(y * w, (y + 1) * w));
  }
  final out = BytesBuilder();
  out.add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 3, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'PLTE', palette);
  if (trns != null) _chunk(out, 'tRNS', trns);
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

List<int> _rgbaOf(int w, int h, List<int> Function(int x, int y) px) => [
      for (var y = 0; y < h; y++)
        for (var x = 0; x < w; x++) ...px(x, y),
    ];

List<int> halfAlpha([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [230, 40, 60, x < w ~/ 2 ? 0 : 255]);

List<int> opaqueRgba([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [20, 60, 220, 255]);

List<int> halfMask([int w = _w, int h = _h]) => [
      for (var y = 0; y < h; y++)
        for (var x = 0; x < w; x++) x < w ~/ 2 ? 0 : 255,
    ];

List<int> all255Mask([int w = _w, int h = _h]) => List<int>.filled(w * h, 255);

List<int> gradientMask([int w = _w, int h = _h]) => [
      for (var y = 0; y < h; y++)
        for (var x = 0; x < w; x++) (x * 255) ~/ (w - 1),
    ];

Uint8List shiftedHalfPng(int dx) => encodePng(_w, _h, [
      for (var y = 0; y < _h; y++)
        for (var x = 0; x < _w; x++)
          ((x - dx) < 0 || (x - dx) >= _w) ? 0 : ((x - dx) < _w ~/ 2 ? 0 : 255),
    ]);

List<int> up16(List<int> eight) => [for (final v in eight) ...[v, v]];

typedef Still = ({Uint8List bytes, String mime});
Still _png(Uint8List b) => (bytes: b, mime: 'image/png');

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

String _firstClip(StudioWorkspace w) =>
    _trackClipIds(_videoTracks(w).first).first;

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

({String bottomClipId, String upperClipId}) _setupPiP(StudioWorkspace w) {
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final clips = _trackClipIds(v0);
  final c0 = clips[0], c1 = clips[1];
  final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(v0)) as Map);
  final v1Id = const Uuid().v7();
  v1['id'] = v1Id;
  v1['items'] = <dynamic>[];
  v1['order'] = 1;
  v1['name'] = 'Video 2';
  w.edit(AddTrack(v1), expectedRevision: w.current.revision);
  final p1 = buildClipboard(w.current, [c1]);
  w.edit(DeleteClip(c1, ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final upper = _trackClipIds(
    _videoTracks(w).singleWhere((t) => t['id'] == v1Id),
  ).single;
  return (bottomClipId: c0, upperClipId: upper);
}

Future<StudioWorkspace> _importedStills(
  Directory root,
  String lib,
  String id,
  List<File> seeds,
  Map<int, Still> stills, {
  void Function(StudioWorkspace w)? beforeStills,
  List<Object?>? background,
}) async {
  var w = _open(root, lib, id)..openDemo();
  for (final f in seeds) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  beforeStills?.call(w);
  if (stills.isEmpty && background == null) return w;
  final raw = w.current.toJson();
  final assets = (raw['assets'] as List).cast<Map>();
  final clips = [
    for (final t in _videoTracks(w))
      for (final c in _trackClipIds(t)) _clipById(raw, c),
  ];
  for (final e in stills.entries) {
    final clip = clips[e.key];
    final assetId = (clip['source'] as Map)['id'];
    final asset = assets.singleWhere((a) => a['id'] == assetId);
    final hash = rawBytesHash(e.value.bytes);
    await w.putVerifiedBlob(hash, e.value.bytes);
    asset['kind'] = 'image';
    asset['streams'] = <dynamic>[];
    asset['name'] = 'still';
    asset['originalBlobHash'] = hash;
    asset['contentFingerprint'] = hash;
    (raw['blobs'] as List).add({
      'bytes': e.value.bytes.length.toString(),
      'hash': hash,
      'mime': e.value.mime,
      'packagePath': 'originals/${hash.substring(7)}',
      'role': 'original',
    });
    (clip['source'] as Map)['streamId'] = null;
  }
  if (background != null) {
    (raw['sequences'] as List).first['backgroundRGBA'] = background;
  }
  final doc = ProjectDocument.fromJson(raw);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', doc);
  return _open(root, lib, id)..openDemo();
}

Future<StudioWorkspace> _attachMask(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  List<String> clipIds,
  Uint8List png, {
  bool invert = false,
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  void Function(Map<String, dynamic> d)? mutate,
}) async {
  final hash = rawBytesHash(png);
  await w.putVerifiedBlob(hash, png);
  final d = w.current.toJson();
  (d['blobs'] as List).add({
    'hash': hash,
    'bytes': '${png.length}',
    'mime': 'image/png',
    'packagePath': 'assets/g26-mask.png',
    'role': 'mask',
  });
  var n = 0;
  for (final cid in clipIds) {
    final eid = 'g42-mask-${n++}-${cid.substring(cid.length - 6)}';
    (d['effects'] as List).add({
      'id': eid,
      'version': '1',
      'owner': {'kind': 'clip', 'id': cid},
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
    (_clipById(d, cid)['effectIds'] as List).add(eid);
  }
  mutate?.call(d);
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', doc);
  return _open(root, lib, id)..openDemo();
}

Future<StudioWorkspace> _videoProject(
  Directory root,
  String lib,
  String id,
  List<File> files, {
  void Function(StudioWorkspace w)? before,
}) async {
  final w = _open(root, lib, id)..openDemo();
  for (final f in files) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  before?.call(w);
  return w;
}

Future<StudioWorkspace> _makeStill(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  String clipId,
  Uint8List png,
) async {
  final raw = w.current.toJson();
  final clip = _clipById(raw, clipId);
  final assetId = (clip['source'] as Map)['id'];
  final asset = (raw['assets'] as List)
      .cast<Map>()
      .singleWhere((a) => a['id'] == assetId);
  final hash = rawBytesHash(png);
  await w.putVerifiedBlob(hash, png);
  asset['kind'] = 'image';
  asset['streams'] = <dynamic>[];
  asset['name'] = 'still';
  asset['originalBlobHash'] = hash;
  asset['contentFingerprint'] = hash;
  (raw['blobs'] as List).add({
    'bytes': png.length.toString(),
    'hash': hash,
    'mime': 'image/png',
    'packagePath': 'originals/${hash.substring(7)}',
    'role': 'original',
  });
  (clip['source'] as Map)['streamId'] = null;
  final doc = ProjectDocument.fromJson(raw);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', doc);
  return _open(root, lib, id)..openDemo();
}

Future<StudioWorkspace> _singleTrackDissolve(
  Directory root,
  String lib,
  String id,
  File a,
  File b,
) async {
  final w = await _videoProject(root, lib, id, [a, b]);
  final ids0 = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(ids0[0], 'out', _q(-1, 2)), expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'in', _q(3, 10)), expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'out', _q(-1, 5)), expectedRevision: w.current.revision);
  final right = buildClipboard(w.current, [ids0[1]]);
  w.edit(DeleteClip(ids0[1], ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(right, at: _q(1, 2)), expectedRevision: w.current.revision);
  final ids = _trackClipIds(_videoTracks(w).first);
  w.edit(SetDissolve(ids[0], ids[1], _q(1, 6), _q(1, 6)),
      expectedRevision: w.current.revision);
  return w;
}


({String bottomClipId, String upperLeftId, String upperRightId})
    _setupUpperDissolve(StudioWorkspace w) {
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
  final ul =
      _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(PasteClips(p2, at: _q(1, 2), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final ur = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != ul);
  w.edit(SetDissolve(ul, ur, _q(1, 6), _q(1, 6)),
      expectedRevision: w.current.revision);
  return (bottomClipId: c0, upperLeftId: ul, upperRightId: ur);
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

  Future<({Directory root, File red, File green, File blue, File tone, int cw, int ch})> media(
      String tag) async {
    final root = Directory.systemTemp.createTempSync('g42-$tag-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final red = await _colorClip(root, 'red', 'red');
    final green = await _colorClip(root, 'green', 'green');
    final blue = await _colorClip(root, 'blue', 'blue');
    final tone = await _colorClip(root, 'tone', 'red', withTone: true);
    final probe = await _videoProject(root, lib!, '$tag-probe', [red]);
    final canvas = (probe.current.toJson()['sequences'] as List).first['canvas'];
    probe.close();
    return (
      root: root,
      red: red,
      green: green,
      blue: blue,
      tone: tone,
      cw: canvas['width'] as int,
      ch: canvas['height'] as int,
    );
  }

  final halfPng = encodePng(_w, _h, halfMask());
  final all255Png = encodePng(_w, _h, all255Mask());
  final gradPng = encodePng(_w, _h, gradientMask());
  final transPng = encodeG27Png(_w, _h, halfAlpha(), colorType: 6);

  void cropLeft(StudioWorkspace w, String cid, [double left = 0.25]) => w.edit(
      SetClipCrop(cid, {...identityCrop, 'left': left}),
      expectedRevision: w.current.revision);

  void expose(StudioWorkspace w, String cid, [double stops = 1.0]) => w.edit(
      SetClipColorBasic(cid, {...identityColorBasic, 'exposureStops': stops}),
      expectedRevision: w.current.revision);

  void setTf(StudioWorkspace w, String cid, Map<String, double> tf) =>
      w.edit(SetClipTransform(cid, {...identityTransform2d, ...tf}),
          expectedRevision: w.current.revision);

  void setOpacity(StudioWorkspace w, String cid, double op) =>
      w.edit(SetClipOpacity(cid, op), expectedRevision: w.current.revision);

  Future<Uint8List> bothSides(
      StudioWorkspace w, Directory root, String tag,
      [int frame = 1]) async {
    final pre = await _preview(w, frame);
    final exp = (await _exportCaptures(w, root, tag, [frame]))[frame]!;
    expect(_bytesEqual(pre, exp), isTrue, reason: '$tag f$frame preview != export');
    return pre;
  }

  Future<(String, String)> bothCodes(
      StudioWorkspace w, Directory root, String tag,
      [int frame = 1]) async {
    final p = await _codeOf(() => _preview(w, frame));
    final e = await _codeOf(() => _exportCaptures(w, root, tag, [frame]));
    // ignore: avoid_print
    print('G42 $tag f$frame preview=$p export=$e');
    return (p, e);
  }

  Future<StudioWorkspace> stillCase(
    Directory root,
    String id,
    List<File> seeds,
    Still still, {
    Uint8List? maskPng,
    List<num> transform = const [1, 0, 0, 1, 4, 0],
    bool invert = false,
    int stillIndex = 0,
    void Function(StudioWorkspace w)? beforeStills,
    List<Object?>? background,
    void Function(Map<String, dynamic> d)? mutate,
  }) async {
    var w = await _importedStills(root, lib!, id, seeds, {stillIndex: still},
        beforeStills: beforeStills, background: background);
    if (maskPng != null) {
      final clips = [for (final t in _videoTracks(w)) ..._trackClipIds(t)];
      w = await _attachMask(w, root, lib, id, [clips[stillIndex]], maskPng,
          invert: invert, transform: transform, mutate: mutate);
    }
    addTearDown(w.close);
    return w;
  }

  group('PEC G42 transparent still + non-identity mask.transform + same-clip effects preview == export (S1-S8)', () {
    test('S1: single-track black bg, RGBA transparent still + halfMask + [1,0,0,1,4,0] + crop left 0.25: both succeed, preview == export, == shifted-mask G35', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await stillCase(m.root, 'g42-s1', [m.red], _png(transPng),
          maskPng: halfPng,
          beforeStills: (w) => cropLeft(w, _firstClip(w), 0.25));
      final pre = await bothSides(w, m.root, 's1');

      final ref = await stillCase(m.root, 'g42-s1-g35', [m.red], _png(transPng),
          maskPng: shiftedHalfPng(4),
          transform: const [1, 0, 0, 1, 0, 0],
          beforeStills: (w) => cropLeft(w, _firstClip(w), 0.25));
      final refPre = await bothSides(ref, m.root, 's1-g35');
      expect(_bytesEqual(pre, refPre), isTrue, reason: 'S1 == shifted-mask G35');

      final y = m.ch ~/ 2;
      for (final x in [4, 40, 66]) {
        expect(_rgbaAt(pre, m.cw, x, y).sublist(0, 3), [0, 0, 0], reason: 'black x=$x');
      }
      expect(_rgbaAt(pre, m.cw, 100, y)[0], greaterThan(150), reason: 'visible still red');
    });

    test('S2: single-track G15 non-black bg + scale [2,0,0,2,0,0] / [0.5,0,0,0.5,0,0] + exposure +1; invert=true: transparent/masked show bg', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      const bg = <Object?>[0.1, 0.7, 0.2, 1.0];
      for (final entry in <String, List<num>>{
        'scale2': [2, 0, 0, 2, 0, 0],
        'scale05': [0.5, 0, 0, 0.5, 0, 0],
      }.entries) {
        final w = await stillCase(m.root, 'g42-s2-${entry.key}', [m.red], _png(transPng),
            maskPng: halfPng,
            transform: entry.value,
            background: bg,
            beforeStills: (w) => expose(w, _firstClip(w), 1.0));
        final pre = await bothSides(w, m.root, 's2-${entry.key}');
        final y = m.ch ~/ 2;
        // Left quarter is still-transparent -> shows green G15 background.
        final bgPx = _rgbaAt(pre, m.cw, 8, y);
        expect(bgPx[1], greaterThan(bgPx[0] + 60), reason: '${entry.key} bg green');
      }

      // invert = true with [0.5,0,0,0.5,0,0] + exposure +1: right half (x >= 64)
      // has still A=255 and mask outside 0 -> invert gives m=1, so exposed red shows!
      final wi = await stillCase(m.root, 'g42-s2-inv', [m.red], _png(transPng),
          maskPng: halfPng,
          transform: const [0.5, 0, 0, 0.5, 0, 0],
          invert: true,
          background: bg,
          beforeStills: (w) => expose(w, _firstClip(w), 1.0));
      final preInv = await bothSides(wi, m.root, 's2-inv');
      final y = m.ch ~/ 2;
      expect(_rgbaAt(preInv, m.cw, 8, y)[1], greaterThan(120), reason: 'still transparent shows bg');
      expect(_rgbaAt(preInv, m.cw, 100, y)[0], greaterThan(200), reason: 'inverted mask exposes red');
    });

    test('S3: transform2d scale 0.5 / rotation + 30deg rotated mask.transform + gradient mask: preview == export, diagonal bilinear transition', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final c30 = math.cos(math.pi / 6), s30 = math.sin(math.pi / 6);
      final rot30 = <num>[c30, s30, -s30, c30, 12, -8];
      final w = await stillCase(m.root, 'g42-s3', [m.red], _png(transPng),
          maskPng: gradPng,
          transform: rot30,
          beforeStills: (w) => setTf(w, _firstClip(w), {
                'scaleX': 0.5,
                'scaleY': 0.5,
                'rotationDeg': 15.0,
              }));
      final pre = await bothSides(w, m.root, 's3');
      // Verify non-trivial intermediate luma/red values exist (diagonal bilinear transition).
      var midCount = 0;
      for (var y = 0; y < m.ch; y++) {
        for (var x = 0; x < m.cw; x++) {
          final r = _rgbaAt(pre, m.cw, x, y)[0];
          if (r > 20 && r < 200) midCount++;
        }
      }
      expect(midCount, greaterThan(10), reason: 'bilinear transition pixels present');
    });

    test('S4: crop + colorBasic + transform2d all non-identity + mt + opacity 0.5 (applied once); G29 palette+tRNS / 16-bit & G31 colorType 0/2+tRNS', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      void allFx(StudioWorkspace w, String cid, {double opacity = 1.0}) {
        cropLeft(w, cid, 0.125);
        expose(w, cid, 0.5);
        setTf(w, cid, {'scaleX': 0.85, 'scaleY': 0.85, 'translateX': 4.0});
        if (opacity != 1.0) setOpacity(w, cid, opacity);
      }

      // Opacity 0.5 vs 1.0: verify preview == export and opacity applied once.
      final wFull = await stillCase(m.root, 'g42-s4-op1', [m.red], _png(transPng),
          maskPng: halfPng, beforeStills: (w) => allFx(w, _firstClip(w), opacity: 1.0));
      final pFull = await bothSides(wFull, m.root, 's4-op1');

      final wHalf = await stillCase(m.root, 'g42-s4-op05', [m.red], _png(transPng),
          maskPng: halfPng, beforeStills: (w) => allFx(w, _firstClip(w), opacity: 0.5));
      final pHalf = await bothSides(wHalf, m.root, 's4-op05');

      // Check a visible interior pixel: black-composite linear luminance at op=0.5
      // should be ~0.5x of op=1.0 (not 0.25x if applied twice!).
      final y = m.ch ~/ 2;
      final rFull = _rgbaAt(pFull, m.cw, 96, y)[0];
      final rHalf = _rgbaAt(pHalf, m.cw, 96, y)[0];
      expect(rFull, greaterThan(150));
      final ratio = decodeBt709(rHalf) / decodeBt709(rFull);
      expect(ratio, closeTo(0.5, 0.05), reason: 'opacity 0.5 applied once (ratio=$ratio)');

      // G29 palette + tRNS.
      final idxPng = encodeIndexedPng(
        _w, _h,
        [for (var y = 0; y < _h; y++) for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 0 : 1],
        palette: [230, 40, 60, 230, 40, 60],
        trns: [0, 255],
      );
      await bothSides(
        await stillCase(m.root, 'g42-s4-g29-plte', [m.red], _png(idxPng),
            maskPng: halfPng, beforeStills: (w) => allFx(w, _firstClip(w), opacity: 0.5)),
        m.root, 's4-g29-plte',
      );

      // G29 16-bit RGBA.
      final rgba16Png = encodeG27Png(_w, _h, up16(halfAlpha()), colorType: 6, bitDepth: 16);
      await bothSides(
        await stillCase(m.root, 'g42-s4-g29-16b', [m.red], _png(rgba16Png),
            maskPng: halfPng, beforeStills: (w) => allFx(w, _firstClip(w), opacity: 0.5)),
        m.root, 's4-g29-16b',
      );

      // G31 colorType 0 (gray) + tRNS.
      final g0Trns = encodeG27Png(
        _w, _h,
        [for (var y = 0; y < _h; y++) for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 0 : 200],
        colorType: 0,
        trns: [0, 0],
      );
      await bothSides(
        await stillCase(m.root, 'g42-s4-g31-ct0', [m.red], _png(g0Trns),
            maskPng: halfPng, beforeStills: (w) => allFx(w, _firstClip(w), opacity: 0.5)),
        m.root, 's4-g31-ct0',
      );

      // G31 colorType 2 (RGB) + tRNS.
      final g2Trns = encodeG27Png(
        _w, _h,
        [
          for (var y = 0; y < _h; y++)
            for (var x = 0; x < _w; x++)
              if (x < _w ~/ 2) ...[1, 2, 3] else ...[220, 50, 70],
        ],
        colorType: 2,
        trns: [0, 1, 0, 2, 0, 3],
      );
      await bothSides(
        await stillCase(m.root, 'g42-s4-g31-ct2', [m.red], _png(g2Trns),
            maskPng: halfPng, beforeStills: (w) => allFx(w, _firstClip(w), opacity: 0.5)),
        m.root, 's4-g31-ct2',
      );
    });

    test('S5: multi-track PiP upper transparent still + mt + effects: preview == export; transparent & mask-0 areas reveal lower track', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final w = await stillCase(m.root, 'g42-s5', [m.green, m.red], _png(transPng),
          stillIndex: 1,
          maskPng: halfPng,
          transform: const [1, 0, 0, 1, 8, 0],
          beforeStills: (w) {
            final pip = _setupPiP(w);
            cropLeft(w, pip.upperClipId, 0.25);
            expose(w, pip.upperClipId, 0.5);
          });
      final pre = await bothSides(w, m.root, 's5');
      final y = m.ch ~/ 2;
      // Left (still transparent) and x=68 (mask-0 due to +8 shift) reveal green lower track.
      for (final x in [10, 68]) {
        final px = _rgbaAt(pre, m.cw, x, y);
        expect(px[1], greaterThan(px[0] + 60), reason: 'lower green at x=$x');
      }
      // Right (x=104) shows exposed red upper still.
      final vis = _rgbaAt(pre, m.cw, 104, y);
      expect(vis[0], greaterThan(vis[1] + 60), reason: 'upper red at x=104');
    });

    test('S6: invariants: all-255 non-inverted mask + mt + effects == G33 no-mask same effects; opacity 0.5 + invert', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      void fx(StudioWorkspace w, String cid) {
        cropLeft(w, cid, 0.25);
        expose(w, cid, 0.5);
      }

      // Scale 2x with (-2, -2) shift maps every source pixel centre strictly
      // inside [0.5, w-0.5] x [0.5, h-0.5] of the all-255 mask (no border falloff).
      final wMask = await stillCase(m.root, 'g42-s6-mask', [m.red], _png(transPng),
          maskPng: all255Png,
          transform: const [2, 0, 0, 2, -2, -2],
          beforeStills: (w) => fx(w, _firstClip(w)));
      final pMask = await bothSides(wMask, m.root, 's6-mask');

      final wG33 = await stillCase(m.root, 'g42-s6-g33', [m.red], _png(transPng),
          beforeStills: (w) => fx(w, _firstClip(w)));
      final pG33 = await bothSides(wG33, m.root, 's6-g33');

      final diff = _maxDiff(pMask, pG33);
      // ignore: avoid_print
      print('G42 S6 all-255 mask + mt + effects vs G33 maxChannelDiff=$diff');
      expect(diff, 0, reason: 'all-255 non-inverted mask == G33 byte-for-byte');

      // opacity 0.5 with invert=true.
      final wInv = await stillCase(m.root, 'g42-s6-inv-op05', [m.red], _png(transPng),
          maskPng: halfPng,
          transform: const [1, 0, 0, 1, 8, 0],
          invert: true,
          beforeStills: (w) {
            final cid = _firstClip(w);
            fx(w, cid);
            setOpacity(w, cid, 0.5);
          });
      await bothSides(wInv, m.root, 's6-inv-op05');
    });

    test('S7: fail-closed boundaries (transition legs in/out window, isolated leg, keyframes, singular, size mismatch, undeterminable still, corrupt mask) & G35/G38/G40/G36 regressions', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');

      Future<void> refused(String tag, StudioWorkspace w, [int frame = 1]) async {
        final c = await bothCodes(w, m.root, tag, frame);
        expect(c.$1, 'UNSUPPORTED_EDIT_TECHNIQUE', reason: '$tag preview');
        expect(c.$2, c.$1, reason: '$tag export');
      }

      // 1. PEC G45 migration (plan §4): single-track dissolve transparent still
      // leg + mt + crop now succeeds on f2 / f15 / f28 with preview == export.
      {
        var wt = await _singleTrackDissolve(m.root, lib, 'g42-s7-dissolve', m.red, m.green);
        final ids = _trackClipIds(_videoTracks(wt).first);
        cropLeft(wt, ids[0], 0.25);
        wt = await _makeStill(wt, m.root, lib, 'g42-s7-dissolve', ids[0], transPng);
        wt = await _attachMask(wt, m.root, lib, 'g42-s7-dissolve', [ids[0]], halfPng,
            transform: const [1, 0, 0, 1, 4, 0]);
        addTearDown(wt.close);
        final exp = await _exportCaptures(wt, m.root, 's7-dissolve-g45', [2, 15, 28]);
        for (final f in [2, 15, 28]) {
          final pre = await _preview(wt, f);
          final tl = await wt.previewTimelineAt(_q(f, 30));
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'g42 s7-dissolve f$f preview == export');
          expect(_bytesEqual(tl.rgba, exp[f]!), isTrue, reason: 'g42 s7-dissolve f$f previewTimelineAt == export');
        }
      }
      // 1b. PEC G45 migration (plan §4): multi-track upper-track dissolve with
      // transparent still + mt + crop now succeeds on f2 / f15 / f28 with
      // previewTimelineAt == export.
      {
        var wu = await _videoProject(m.root, lib, 'g42-s7-upper-dissolve', [m.blue, m.red, m.green]);
        final u = _setupUpperDissolve(wu);
        cropLeft(wu, u.upperLeftId, 0.25);
        wu = await _makeStill(wu, m.root, lib, 'g42-s7-upper-dissolve', u.upperLeftId, transPng);
        wu = await _attachMask(wu, m.root, lib, 'g42-s7-upper-dissolve', [u.upperLeftId], halfPng,
            transform: const [1, 0, 0, 1, 4, 0]);
        addTearDown(wu.close);
        final exp = await _exportCaptures(wu, m.root, 's7-upper-g45', [2, 15, 28]);
        for (final f in [2, 15, 28]) {
          final tl = await wu.previewTimelineAt(_q(f, 30));
          expect(_bytesEqual(tl.rgba, exp[f]!), isTrue, reason: 'g42 upper dissolve f$f previewTimelineAt == export');
        }
      }

      // 2. Mask keyframes refused.
      await refused('s7-maskkf',
          await stillCase(m.root, 'g42-s7-maskkf', [m.red], _png(transPng),
              maskPng: halfPng,
              beforeStills: (w) => cropLeft(w, _firstClip(w)),
              mutate: (d) {
        final e = (d['effects'] as List).cast<Map>().lastWhere((e) => e['type'] == 'mask');
        e['keyframes'] = [
          {
            'id': 'g42-kf1',
            'param': 'invert',
            'localTime': {'n': '0', 'd': 1},
            'value': 1,
            'interpolation': 'hold',
            'easing': null,
          },
        ];
      }));

      // 3. Effect keyframes refused.
      // PEC G47 migration (G47 plan §4.1 #5): fixture is a single-track
      // transparent still (no transition) with non-identity mask.transform +
      // keyframed crop; now succeeds on both sides with preview == export.
      await bothSides(
          await stillCase(m.root, 'g42-s7-effectkf', [m.red], _png(transPng),
              maskPng: halfPng,
              beforeStills: (w) => cropLeft(w, _firstClip(w)),
              mutate: (d) {
        final e = (d['effects'] as List).cast<Map>().lastWhere((e) => e['type'] == 'crop');
        e['keyframes'] = [
          {
            'id': 'g42-kf2',
            'param': 'left',
            'localTime': {'n': '0', 'd': 1},
            'value': 0.1,
            'interpolation': 'linear',
            'easing': null,
          },
        ];
      }),
          m.root,
          's7-effectkf');

      // 4. Singular matrix refused.
      await refused('s7-singular',
          await stillCase(m.root, 'g42-s7-singular', [m.red], _png(transPng),
              maskPng: halfPng,
              transform: const [1, 2, 2, 4, 0, 0],
              beforeStills: (w) => cropLeft(w, _firstClip(w))));

      // 5. PEC G53 migration: transparent still + 64x36 mask + crop admitted;
      // preview == export.
      await bothSides(
          await stillCase(m.root, 'g42-s7-size', [m.red], _png(transPng),
              maskPng: encodePng(64, 36, halfMask(64, 36)),
              beforeStills: (w) => cropLeft(w, _firstClip(w))),
          m.root, 's7-size-parity');

      // 6. Undeterminable transparency still (interlaced PNG -> decodeStillAlphaPng == null
      // and not opaque no-tRNS? Use colorType 6 interlaced -> decodeStillAlphaPng returns null
      // and _isOpaqueNoTrnsPng returns false).
      final interlacedRgba = encodeG27Png(_w, _h, halfAlpha(), colorType: 6, interlace: 1);
      await refused('s7-undeterminable',
          await stillCase(m.root, 'g42-s7-undet', [m.red], _png(interlacedRgba),
              maskPng: halfPng,
              beforeStills: (w) => cropLeft(w, _firstClip(w))));

      // 7. Corrupt mask -> same non-success code both sides.
      {
        final wc = await stillCase(m.root, 'g42-s7-corrupt', [m.red], _png(transPng),
            maskPng: encodePng(_w, _h, halfMask(), corruptCrc: true),
            beforeStills: (w) => cropLeft(w, _firstClip(w)));
        final cc = await bothCodes(wc, m.root, 's7-corrupt');
        expect(cc.$1, isNot('NO_ERROR'));
        expect(cc.$2, cc.$1);
      }

      // 8. Regressions: G35 (identity mt + crop), G38 (opaque still + mt + crop),
      // G40 (transparent still + mt, no effects), G36 (opaque still + mt, no effects).
      final y = m.ch ~/ 2;
      {
        final w35 = await stillCase(m.root, 'g42-s7-g35', [m.red], _png(transPng),
            maskPng: halfPng, transform: const [1, 0, 0, 1, 0, 0],
            beforeStills: (w) => cropLeft(w, _firstClip(w)));
        final p35 = await bothSides(w35, m.root, 's7-g35');
        expect(_rgbaAt(p35, m.cw, 100, y)[0], greaterThan(150));

        final opaquePng = encodeG27Png(_w, _h, opaqueRgba(), colorType: 6);
        final w38 = await stillCase(m.root, 'g42-s7-g38', [m.red], _png(opaquePng),
            maskPng: halfPng, beforeStills: (w) => cropLeft(w, _firstClip(w)));
        final p38 = await bothSides(w38, m.root, 's7-g38');
        expect(_rgbaAt(p38, m.cw, 100, y)[2], greaterThan(150));

        final w40 = await stillCase(m.root, 'g42-s7-g40', [m.red], _png(transPng),
            maskPng: halfPng);
        final p40 = await bothSides(w40, m.root, 's7-g40');
        expect(_rgbaAt(p40, m.cw, 100, y)[0], greaterThan(150));

        final w36 = await stillCase(m.root, 'g42-s7-g36', [m.red], _png(opaquePng),
            maskPng: halfPng);
        final p36 = await bothSides(w36, m.root, 's7-g36');
        expect(_rgbaAt(p36, m.cw, 100, y)[2], greaterThan(150));
      }
    });

    test('S8: program audio PCM unchanged with/without transparent still + non-identity mask.transform + same-clip effects', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8');
      Future<Uint8List> pcm(String id, bool masked) async {
        var w = await _importedStills(m.root, lib, id, [m.tone, m.red],
            {1: _png(transPng)}, beforeStills: (w) {
          final pip = _setupPiP(w);
          cropLeft(w, pip.upperClipId, 0.25);
          expose(w, pip.upperClipId, 0.5);
        });
        if (masked) {
          final upper = _trackClipIds(_videoTracks(w)[1]).single;
          w = await _attachMask(w, m.root, lib, id, [upper], halfPng,
              transform: const [1, 0, 0, 1, 4, 0]);
        }
        addTearDown(w.close);
        return captureExportProgramPcm(() async {
          await _exportCaptures(w, m.root, id, [1], includeAudio: true);
        });
      }
      final a = await pcm('g42-s8-nomask', false);
      final b = await pcm('g42-s8-mask', true);
      // ignore: avoid_print
      print('G42 S8 PCM bytes noMask=${a.length} withMask=${b.length}');
      expect(a.length, greaterThan(0));
      expect(_bytesEqual(a, b), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
