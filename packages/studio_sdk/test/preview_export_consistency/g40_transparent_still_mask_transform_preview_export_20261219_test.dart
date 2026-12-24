import 'dart:math' as math;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G36: clip mask with non-identity mask transform (Canvas/SVG
/// [a, b, c, d, e, f] pixel affine matrix) preview == real encodeS1 export
/// (preEncoderRgbaDiagnostic).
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

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

/// Encodes [gray] (w*h bytes) as PNG. [filters] selects the row filter per row.
Uint8List encodePng(
  int w,
  int h,
  List<int> gray, {
  int bitDepth = 8,
  int colorType = 0,
  int interlace = 0,
  List<int>? extraChunkAfterIhdr,
  String extraChunkType = 'tRNS',
  int Function(int y)? filters,
  bool corruptCrc = false,
}) {
  final raw = BytesBuilder();
  var prev = List<int>.filled(w, 0);
  for (var y = 0; y < h; y++) {
    final row = gray.sublist(y * w, (y + 1) * w);
    final f = filters == null ? y % 5 : filters(y);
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
        4 => row[x] - _paeth(a, b, c),
        _ => row[x],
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
  if (extraChunkAfterIhdr != null) {
    _chunk(out, extraChunkType, extraChunkAfterIhdr);
  }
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

List<int> halfMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) x < w ~/ 2 ? 0 : 255,
];

// ---- Project helpers -------------------------------------------------------

void _rewriteStoredSnapshot(String dbPath, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    // Scope to this workspace namespace: several workspaces share one db file.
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


typedef MaskEdit = void Function(Map<String, dynamic> effect, Map<String, dynamic> blob);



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

/// Move the 2nd imported clip onto a new upper video track.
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


// ---- G27 fixture PNG writer & project helpers ------------------------------

/// Encodes 8-bit [samples] (w*h*channels bytes) as PNG with [colorType].
Uint8List encodeG27Png(
  int w,
  int h,
  List<int> samples, {
  required int colorType,
  int bitDepth = 8,
  int interlace = 0,
  List<int>? palette,
  List<int>? trns,
  bool corruptCrc = false,
  bool corruptIdat = false,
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
  var z = Uint8List.fromList(ZLibCodec().encode(raw.toBytes()));
  if (corruptIdat) {
    z = Uint8List.fromList(z);
    for (var i = 2; i < z.length - 4; i++) {
      z[i] ^= 0xff;
    }
  }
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

List<int> _rgbaOf(int w, int h, List<int> Function(int x, int y) px) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) ...px(x, y),
];

List<int> halfAlpha([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [230, 40, 60, x < w ~/ 2 ? 0 : 255]);
List<int> opaqueRgba([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [20, 60, 220, 255]);
typedef Still = ({Uint8List bytes, String mime});
Still _png(Uint8List b) => (bytes: b, mime: 'image/png');


/// Imports [seeds] videos, then rewrites the asset of video-track clip index
/// k for each entry k -> still in [stills] into a still-image asset.
Future<StudioWorkspace> _importedStills(
  Directory root,
  String lib,
  String id,
  List<File> seeds,
  Map<int, Still> stills, {
  void Function(StudioWorkspace w)? beforeStills,
  List<Object?>? background,
}) async {
  var w = _imported0(root, lib, id);
  w.openDemo();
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
  w = _imported0(root, lib, id)..openDemo();
  return w;
}

StudioWorkspace _imported0(Directory root, String lib, String id) =>
    _open(root, lib, id);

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
    final eid = 'g33-mask-${n++}-${cid.substring(cid.length - 6)}';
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

// ---- G34 helpers ------------------------------------------------------------

/// Imports [files] videos; optional [mutate] rewrites the project JSON.
Future<StudioWorkspace> _videoProject(
  Directory root,
  String lib,
  String id,
  List<File> files, {
  void Function(StudioWorkspace w)? before,
  void Function(Map<String, dynamic> d)? mutate,
}) async {
  var w = _open(root, lib, id);
  w.openDemo();
  for (final f in files) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  before?.call(w);
  if (mutate != null) {
    final d = w.current.toJson();
    mutate(d);
    final doc = ProjectDocument.fromJson(d);
    w.close();
    _rewriteStoredSnapshot('${root.path}/db', doc);
    w = _open(root, lib, id)..openDemo();
  }
  return w;
}

String _firstClip(StudioWorkspace w) =>
    _trackClipIds(_videoTracks(w).first).first;

int _maxDiff(List<int> a, List<int> b) {
  if (a.length != b.length) return 255;
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
}



List<int> gradientMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) (x * 255) ~/ (w - 1),
];

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

/// Replace the asset of [clipId] with still [png] (same approach as G39 tests).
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

/// Single-track red [0..0.5s) -> green [0.5s..1s) with a dissolve
/// (before = after = 1/6 s), same layout as the G30 S1 case.
Future<StudioWorkspace> _singleTrackTransitionForG34(
  Directory root,
  String lib,
  String id,
  File a,
  File b,
) async {
  final w = await _videoProject(root, lib, id, [a, b]);
  Q q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));
  final ids0 = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(ids0[0], 'out', q(-1, 2)), expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'in', q(3, 10)), expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'out', q(-1, 5)), expectedRevision: w.current.revision);
  final right = buildClipboard(w.current, [ids0[1]]);
  w.edit(DeleteClip(ids0[1], ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(right, at: q(1, 2)), expectedRevision: w.current.revision);
  final ids = _trackClipIds(_videoTracks(w).first);
  w.edit(SetDissolve(ids[0], ids[1], q(1, 6), q(1, 6)),
      expectedRevision: w.current.revision);
  return w;
}

List<int> packIndices(int w, int h, int bitDepth, List<int> indices) {
  final rowBytes = (w * bitDepth + 7) ~/ 8;
  final out = List<int>.filled(rowBytes * h, 0);
  final perByte = 8 ~/ bitDepth;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final slot = x % perByte;
      final shift = 8 - bitDepth * (slot + 1);
      out[y * rowBytes + x ~/ perByte] |=
          (indices[y * w + x] & ((1 << bitDepth) - 1)) << shift;
    }
  }
  return out;
}

/// Indexed-colour PNG (colour type 3) at bit depth 8 from [indices].
Uint8List palettePng(
  int w,
  int h,
  List<int> indices, {
  required List<int> palette,
  List<int>? trns,
}) {
  final packed = packIndices(w, h, 8, indices);
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(packed.sublist(y * w, (y + 1) * w));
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

List<int> up16(List<int> eight) => [for (final v in eight) ...[v, v]];
List<int> leftIdx(int idxL, int idxR, [int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) x < w ~/ 2 ? idxL : idxR,
];
List<int> gaHalf([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) ...[180, x < w ~/ 2 ? 0 : 255],
];

/// Half mask shifted right by [dx] px, 0 outside (G28 reference for integer
/// translation [1, 0, 0, 1, dx, 0]).
Uint8List shiftedHalfPng(int dx) => encodePng(_w, _h, [
  for (var y = 0; y < _h; y++)
    for (var x = 0; x < _w; x++)
      ((x - dx) < 0 || (x - dx) >= _w) ? 0 : ((x - dx) < _w ~/ 2 ? 0 : 255),
]);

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
  final ul =
      _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(PasteClips(p2, at: _q(1, 2), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final ur = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != ul);
  w.edit(_transitionOp(kind, ul, ur), expectedRevision: w.current.revision);
  return (bottomClipId: c0, upperLeftId: ul, upperRightId: ur);
}

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File green, File blue, File tone, int cw, int ch})> media(
      String tag) async {
    final root = Directory.systemTemp.createTempSync('g40-$tag-');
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
  final gradPng = encodePng(_w, _h, gradientMask());
  final transPng = encodeG27Png(_w, _h, halfAlpha(), colorType: 6);

  void cropLeft(StudioWorkspace w, String cid, [double left = 0.25]) => w.edit(
      SetClipCrop(cid, {...identityCrop, 'left': left}),
      expectedRevision: w.current.revision);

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
    print('G40 $tag f$frame preview=$p export=$e');
    return (p, e);
  }

  /// Still project from [seeds]; [stillIndex] indexes clips across video tracks
  /// (track order). Optional mask on that clip.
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

  group('PEC G40 transparent still + non-identity static mask.transform preview == export (S1-S8)', () {
    test('S1: single track black bg, RGBA transparent still + halfMask + [1,0,0,1,4,0]: both succeed, preview == export, equals same still + shifted mask G28', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await stillCase(m.root, 'g40-s1', [m.red], _png(transPng), maskPng: halfPng);
      final pre = await bothSides(w, m.root, 's1');
      final ref = await stillCase(m.root, 'g40-s1-g28', [m.red], _png(transPng),
          maskPng: shiftedHalfPng(4), transform: const [1, 0, 0, 1, 0, 0]);
      final refPre = await bothSides(ref, m.root, 's1-g28');
      expect(_bytesEqual(pre, refPre), isTrue, reason: 'S1 == shifted-mask G28');
      final y = m.ch ~/ 2;
      for (final x in [4, 40, 66]) {
        expect(_rgbaAt(pre, m.cw, x, y).sublist(0, 3), [0, 0, 0], reason: 'black x=$x');
      }
      expect(_rgbaAt(pre, m.cw, 100, y)[0], greaterThan(150), reason: 'visible still colour');
    });

    test('S2: scale [2,0,0,2,0,0] and shrink [0.5,0,0,0.5,0,0]; invert=true: both succeed and match; outside mapped range 0 (invert 1)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final y = m.ch ~/ 2;
      final ws = await stillCase(m.root, 'g40-s2-scale', [m.red], _png(transPng),
          maskPng: halfPng, transform: const [2, 0, 0, 2, 0, 0]);
      final ps = await bothSides(ws, m.root, 's2-scale');
      // scale 2 about origin: mask coord ~ x/2 < 64 for all x -> mask 0 -> black.
      for (final x in [70, 100, 124]) {
        expect(_rgbaAt(ps, m.cw, x, y).sublist(0, 3), [0, 0, 0], reason: 'scale2 mask0 x=$x');
      }
      final wsh = await stillCase(m.root, 'g40-s2-shrink', [m.red], _png(transPng),
          maskPng: halfPng, transform: const [0.5, 0, 0, 0.5, 0, 0]);
      final psh = await bothSides(wsh, m.root, 's2-shrink');
      // shrink 0.5: mask coord ~ 2x -> outside mask for x >= 64 -> coverage 0 -> black.
      for (final x in [70, 100, 124]) {
        expect(_rgbaAt(psh, m.cw, x, y).sublist(0, 3), [0, 0, 0], reason: 'shrink outside x=$x');
      }
      final wi = await stillCase(m.root, 'g40-s2-shrink-inv', [m.red], _png(transPng),
          maskPng: halfPng, transform: const [0.5, 0, 0, 0.5, 0, 0], invert: true);
      final pi = await bothSides(wi, m.root, 's2-shrink-inv');
      expect(_rgbaAt(pi, m.cw, 100, y)[0], greaterThan(150), reason: 'invert outside visible');
    });

    test('S3: rotation 30deg + translation, shear, gradient mask: both succeed and match; slanted edge has bilinear transition', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final rad = 30.0 * math.pi / 180.0;
      final c = math.cos(rad), s = math.sin(rad);
      final wr = await stillCase(m.root, 'g40-s3-rot', [m.red], _png(transPng),
          maskPng: halfPng, transform: [c, s, -s, c, 20.0, -10.0]);
      final pr = await bothSides(wr, m.root, 's3-rot');
      int edge(Uint8List p, int yy) {
        for (var x = 0; x < m.cw; x++) {
          if (_rgbaAt(p, m.cw, x, yy)[0] > 20) return x;
        }
        return -1;
      }
      expect(edge(pr, 4), isNot(edge(pr, m.ch - 5)), reason: 'rotated edge slanted');
      final wsh = await stillCase(m.root, 'g40-s3-shear', [m.red], _png(transPng),
          maskPng: gradPng, transform: const [1, 0.25, 0.15, 1, 2, -2]);
      final psh = await bothSides(wsh, m.root, 's3-shear');
      final y = m.ch ~/ 2;
      final l = _rgbaAt(psh, m.cw, 70, y)[0], mid = _rgbaAt(psh, m.cw, 95, y)[0], rr = _rgbaAt(psh, m.cw, 124, y)[0];
      // ignore: avoid_print
      print('G40 S3 shear l=$l mid=$mid r=$rr');
      expect(rr, greaterThan(l), reason: 'gradient rises left->right');
      var partial = 0;
      for (var x = 0; x < m.cw; x++) {
        final v = _rgbaAt(psh, m.cw, x, y)[0];
        if (v > 20 && v < 200) partial++;
      }
      expect(partial, greaterThan(3), reason: 'bilinear / gradient transition pixels');
    });

    test('S4: G29 palette + tRNS, 16-bit RGBA / gray+alpha, G31 colour type 0 / 2 + tRNS, gray+alpha transparent still + mt: both succeed and match', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final cases = <String, Still>{
        'palette': _png(palettePng(_w, _h, leftIdx(0, 1), palette: [230, 40, 60, 230, 40, 60], trns: [0, 255])),
        'rgba16': _png(encodeG27Png(_w, _h, up16(halfAlpha()), colorType: 6, bitDepth: 16)),
        'ga16': _png(encodeG27Png(_w, _h, up16(gaHalf()), colorType: 4, bitDepth: 16)),
        'gray-trns': _png(encodeG27Png(_w, _h, [for (var y = 0; y < _h; y++) for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 0 : 180], colorType: 0, trns: [0, 0])),
        'rgb-trns': _png(encodeG27Png(_w, _h, [for (var y = 0; y < _h; y++) for (var x = 0; x < _w; x++) ...(x < _w ~/ 2 ? [10, 200, 30] : [230, 40, 60])], colorType: 2, trns: [0, 10, 0, 200, 0, 30])),
        'ga8': _png(encodeG27Png(_w, _h, gaHalf(), colorType: 4)),
      };
      final y = m.ch ~/ 2;
      for (final e in cases.entries) {
        final w = await stillCase(m.root, 'g40-s4-${e.key}', [m.red], e.value, maskPng: halfPng);
        final p = await bothSides(w, m.root, 's4-${e.key}');
        for (final x in [4, 40, 66]) {
          expect(_rgbaAt(p, m.cw, x, y).sublist(0, 3), [0, 0, 0], reason: '${e.key} black x=$x');
        }
        final v = _rgbaAt(p, m.cw, 100, y);
        expect(v[0] + v[1] + v[2], greaterThan(60), reason: '${e.key} visible $v');
      }
    });

    test('S5: multi-track PiP upper transparent still + mt: both succeed and match; opacity 0.5 once; still-transparent and mask-0 areas show lower', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final y = m.ch ~/ 2;
      final refW = await _videoProject(m.root, lib, 'g40-s5-green', [m.green]);
      addTearDown(refW.close);
      final green = _rgbaAt(await _preview(refW, 1), m.cw, 4, y);
      Future<StudioWorkspace> pip(String id, {double? opacity}) => stillCase(
            m.root, id, [m.green, m.red], _png(transPng),
            maskPng: halfPng, stillIndex: 1,
            beforeStills: (w) {
              final p = _setupPiP(w);
              if (opacity != null) {
                w.edit(SetClipOpacity(p.upperClipId, opacity),
                    expectedRevision: w.current.revision);
              }
            },
          );
      final w = await pip('g40-s5');
      final p = await bothSides(w, m.root, 's5');
      for (final x in [4, 40, 66]) {
        expect(_maxDiff(_rgbaAt(p, m.cw, x, y), green), lessThanOrEqualTo(1), reason: 'lower visible x=$x');
      }
      final full = _rgbaAt(p, m.cw, 100, y);
      expect(full[0], greaterThan(150), reason: 'upper still visible $full');
      final wo = await pip('g40-s5-op', opacity: 0.5);
      final po = await bothSides(wo, m.root, 's5-op');
      final got = _rgbaAt(po, m.cw, 100, y);
      // ignore: avoid_print
      print('G40 S5 full=$full op=$got green=$green');
      expect(_maxDiff(got, full), greaterThan(3), reason: 'opacity applied');
      expect(_maxDiff(got, green), greaterThan(3), reason: 'opacity not zero');
      for (final x in [4, 40, 66]) {
        expect(_maxDiff(_rgbaAt(po, m.cw, x, y), green), lessThanOrEqualTo(1), reason: 'lower visible op x=$x');
      }
    });

    test('S6: G15 non-black background single track transparent still + mt: both succeed and match; background visible in transparent areas', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final w = await stillCase(m.root, 'g40-s6', [m.red], _png(transPng),
          maskPng: halfPng, background: [0, 0, 1, 1]);
      final p = await bothSides(w, m.root, 's6');
      final y = m.ch ~/ 2;
      for (final x in [4, 40, 66]) {
        final v = _rgbaAt(p, m.cw, x, y);
        expect(v[2], greaterThan(150), reason: 'blue background x=$x $v');
        expect(v[0], lessThan(60), reason: 'blue background x=$x $v');
      }
      expect(_rgbaAt(p, m.cw, 100, y)[0], greaterThan(150), reason: 'visible still');
    });


    test('S7: fail-closed boundaries and regressions', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      Future<void> refused(String tag, StudioWorkspace w, [int frame = 1]) async {
        final c = await bothCodes(w, m.root, tag, frame);
        expect(c.$1, 'UNSUPPORTED_EDIT_TECHNIQUE', reason: '$tag preview');
        expect(c.$2, c.$1, reason: '$tag export');
      }

      // 1. PEC G45 migration (plan §4): single-track dissolve, left leg
      // transparent still + mt now succeeds on f2 / f15 / f28 with
      // preview == export byte-for-byte.
      {
        var w = await _singleTrackTransitionForG34(m.root, lib, 'g40-s7-trans', m.red, m.green);
        var ids = _trackClipIds(_videoTracks(w).first);
        w = await _makeStill(w, m.root, lib, 'g40-s7-trans', ids[0], transPng);
        ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMask(w, m.root, lib, 'g40-s7-trans', [ids[0]], halfPng,
            transform: [1, 0, 0, 1, 4, 0]);
        addTearDown(w.close);
        final exp = await _exportCaptures(w, m.root, 's7-trans-g45', [2, 15, 28]);
        for (final f in [2, 15, 28]) {
          final pre = await _preview(w, f);
          final tl = await w.previewTimelineAt(_q(f, 30));
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'g40 s7-trans f$f preview == export');
          expect(_bytesEqual(tl.rgba, exp[f]!), isTrue, reason: 'g40 s7-trans f$f previewTimelineAt == export');
        }
      }

      // 2. PEC G45 migration (plan §4): multi-track upper-track dissolve now
      // succeeds on f2 / f15 / f28 with previewTimelineAt == export; upper
      // wipe stays HANDLE_UNAVAILABLE on both sides.
      for (final kind in ['dissolve', 'wipe']) {
        var w = await _videoProject(m.root, lib, 'g40-s7-upper-$kind', [m.blue, m.red, m.green]);
        final u = _setupUpperTransition(w, kind);
        w = await _makeStill(w, m.root, lib, 'g40-s7-upper-$kind', u.upperLeftId, transPng);
        w = await _attachMask(w, m.root, lib, 'g40-s7-upper-$kind', [u.upperLeftId], halfPng,
            transform: [1, 0, 0, 1, 4, 0]);
        addTearDown(w.close);
        if (kind == 'wipe') {
          for (final f in [2, 15, 28]) {
            final tp = await _codeOf(() => w.previewTimelineAt(_q(f, 30)));
            final ex = await _codeOf(() => _exportCaptures(w, m.root, 's7-upper-$kind-f$f', [f]));
            expect(tp, 'HANDLE_UNAVAILABLE', reason: 'upper wipe f$f previewTimelineAt');
            expect(ex, tp, reason: 'upper wipe f$f export');
          }
        } else {
          final exp = await _exportCaptures(w, m.root, 's7-upper-dissolve-g45', [2, 15, 28]);
          for (final f in [2, 15, 28]) {
            final tl = await w.previewTimelineAt(_q(f, 30));
            expect(_bytesEqual(tl.rgba, exp[f]!), isTrue,
                reason: 'upper dissolve f$f previewTimelineAt == export');
          }
        }
      }

      // 3. PEC G42 migration (plan §3.8 #2): transparent still + mt +
      // non-identity crop now succeeds on both sides with preview == export.
      {
        final p = await bothSides(
            await stillCase(m.root, 'g40-s7-trans-crop', [m.red], _png(transPng),
                maskPng: halfPng, beforeStills: (w) => cropLeft(w, _firstClip(w))),
            m.root, 's7-trans-crop');
        final y = m.ch ~/ 2;
        for (final x in [4, 40, 66]) {
          expect(_rgbaAt(p, m.cw, x, y).sublist(0, 3), [0, 0, 0],
              reason: 's7-trans-crop black x=$x');
        }
        expect(_rgbaAt(p, m.cw, 100, y)[0], greaterThan(150),
            reason: 's7-trans-crop visible still colour');
      }

      // 4. Mask size mismatch.
      // PEC G53 migration: transparent still + 64x36 non-identity mask admitted;
      // preview == export.
      await bothSides(
          await stillCase(m.root, 'g40-s7-size', [m.red], _png(transPng),
              maskPng: encodePng(64, 36, halfMask(64, 36))),
          m.root, 's7-size-parity');

      // 5. Singular matrix.
      await refused('s7-singular',
          await stillCase(m.root, 'g40-s7-singular', [m.red], _png(transPng),
              maskPng: halfPng, transform: [1, 2, 2, 4, 0, 0]));

      // 6. Mask keyframes.
      await refused('s7-maskkf',
          await stillCase(m.root, 'g40-s7-maskkf', [m.red], _png(transPng),
              maskPng: halfPng, mutate: (d) {
        final e = (d['effects'] as List).cast<Map>().lastWhere((e) => e['type'] == 'mask');
        e['keyframes'] = [
          {
            'id': 'g40-kf1',
            'param': 'invert',
            'localTime': {'n': '0', 'd': 1},
            'value': 1,
            'interpolation': 'hold',
            'easing': null,
          },
        ];
      }));

      // 7. Effect keyframes (crop keyframed).
      // PEC G47 migration (G47 plan §4.1 #6): fixture is a single-track
      // transparent still (no transition) with non-identity mask.transform +
      // keyframed crop; now succeeds on both sides with preview == export.
      await bothSides(
          await stillCase(m.root, 'g40-s7-effectkf', [m.red], _png(transPng),
              maskPng: halfPng, beforeStills: (w) => cropLeft(w, _firstClip(w)),
              mutate: (d) {
        final e = (d['effects'] as List).cast<Map>().lastWhere((e) => e['type'] == 'crop');
        e['keyframes'] = [
          {
            'id': 'g40-kf2',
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

      // 8. Corrupt mask: same code both sides, not success.
      {
        final wc = await stillCase(m.root, 'g40-s7-corrupt', [m.red], _png(transPng),
            maskPng: encodePng(_w, _h, halfMask(), corruptCrc: true));
        final cc = await bothCodes(wc, m.root, 's7-corrupt');
        expect(cc.$1, isNot('NO_ERROR'));
        expect(cc.$2, cc.$1);
      }

      // 9. Regressions: G28 transparent still + identity mask; G36 opaque still + mt;
      // G27 transparent still without mask.
      {
        final w28 = await stillCase(m.root, 'g40-s7-g28', [m.red], _png(transPng),
            maskPng: halfPng, transform: const [1, 0, 0, 1, 0, 0]);
        final p28 = await bothSides(w28, m.root, 's7-g28');
        final y = m.ch ~/ 2;
        expect(_rgbaAt(p28, m.cw, 4, y).sublist(0, 3), [0, 0, 0]);
        expect(_rgbaAt(p28, m.cw, 100, y)[0], greaterThan(150));
        final w36 = await stillCase(m.root, 'g40-s7-g36', [m.red],
            _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6)), maskPng: halfPng);
        final p36 = await bothSides(w36, m.root, 's7-g36');
        expect(_rgbaAt(p36, m.cw, 4, y).sublist(0, 3), [0, 0, 0]);
        expect(_rgbaAt(p36, m.cw, 100, y)[2], greaterThan(150));
        final w27 = await stillCase(m.root, 'g40-s7-g27', [m.red], _png(transPng));
        final p27 = await bothSides(w27, m.root, 's7-g27');
        expect(_rgbaAt(p27, m.cw, 4, y).sublist(0, 3), [0, 0, 0]);
        expect(_rgbaAt(p27, m.cw, 100, y)[0], greaterThan(150));
      }
    });

    test('S8: program audio PCM unchanged with/without transparent still + non-identity mask.transform', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8');
      Future<Uint8List> pcm(String id, bool masked) async {
        // Same layout as G36 S8: audio-bearing clip on the bottom track and
        // the edited clip (a transparent still) on the upper PiP track.
        var w = await _importedStills(m.root, lib, id, [m.tone, m.red],
            {1: _png(transPng)}, beforeStills: (w) {
          _setupPiP(w);
        });
        if (masked) {
          final upper = _trackClipIds(_videoTracks(w)[1]).single;
          w = await _attachMask(w, m.root, lib, id, [upper], halfPng,
              transform: [1, 0, 0, 1, 4, 0]);
        }
        addTearDown(w.close);
        return captureExportProgramPcm(() async {
          await _exportCaptures(w, m.root, id, [1], includeAudio: true);
        });
      }
      final a = await pcm('g40-s8-nomask', false);
      final b = await pcm('g40-s8-mask', true);
      // ignore: avoid_print
      print('G40 S8 PCM bytes noMask=${a.length} withMask=${b.length}');
      expect(a.length, greaterThan(0));
      expect(_bytesEqual(a, b), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}

