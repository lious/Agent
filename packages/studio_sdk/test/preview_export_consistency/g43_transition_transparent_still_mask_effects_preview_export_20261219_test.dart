import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G43: single-track dissolve leg that is a decodable transparent still
/// (G27 / G29 / G31 subset) + identity-transform static mask + non-identity
/// static same-clip crop / transform2d / colorBasic (incl. static opacity),
/// preview == real exportVideo preEncoderRgbaDiagnostic.
/// Linux host CPU verification only; preview/export remain inconsistent overall.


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
List<int> opaqueRightRgba([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [40, 180, 60, 255]);
typedef Still = ({Uint8List bytes, String mime});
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



// ---- G34 helpers ------------------------------------------------------------


// ---- G37 helpers ------------------------------------------------------------

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

const int _w = 128, _h = 72;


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

/// Single-track a [0..0.5s) -> b [0.5s..1s) with transition [kind]
/// (before = after = 1/6 s), same layout as the G30 / G32 S1 cases.
Future<StudioWorkspace> _singleTrackTransition(
  Directory root,
  String lib,
  String id,
  File a,
  File b,
  String kind,
) async {
  final w = await _importedStills(root, lib, id, [a, b], const {});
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

/// Rewrites the asset of [clipId] into a still-image asset backed by [png].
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
  final asset =
      (raw['assets'] as List).cast<Map>().singleWhere((a) => a['id'] == assetId);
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

/// Attaches [png] as clip mask to each clip in [clipIds]; optional mask
/// [transform] (identity by default).
Future<StudioWorkspace> _attachMaskT(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  List<String> clipIds,
  Uint8List png, {
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  bool invert = false,
}) async {
  final hash = rawBytesHash(png);
  await w.putVerifiedBlob(hash, png);
  final d = w.current.toJson();
  if (!(d['blobs'] as List).cast<Map>().any((b) => b['hash'] == hash)) {
    (d['blobs'] as List).add({
      'hash': hash,
      'bytes': '${png.length}',
      'mime': 'image/png',
      'packagePath': 'assets/g37-mask.png',
      'role': 'mask',
    });
  }
  var n = 0;
  for (final cid in clipIds) {
    final eid = 'g43-mask-${n++}-${cid.substring(cid.length - 6)}';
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
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', doc);
  return _open(root, lib, id)..openDemo();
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

List<int> up16(List<int> eight) => [for (final v in eight) ...[v, v]];

List<int> all255Mask([int w = _w, int h = _h]) => List<int>.filled(w * h, 255);

int _maxDiff(List<int> a, List<int> b) {
  if (a.length != b.length) return 255;
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
}

void main() {
  final lib = _mediaLibrary();
  final halfPng = encodePng(_w, _h, halfMask());
  final all255Png = encodePng(_w, _h, all255Mask());
  final transPng = encodeG27Png(_w, _h, halfAlpha(), colorType: 6);

  late Directory sharedRoot;
  late File redClip, greenClip, blueClip, redToneClip;

  setUpAll(() async {
    sharedRoot = await Directory.systemTemp.createTemp('g43-shared-media-');
    redClip = await _colorClip(sharedRoot, 'red', 'red');
    greenClip = await _colorClip(sharedRoot, 'green', 'green');
    blueClip = await _colorClip(sharedRoot, 'blue', 'blue');
    redToneClip =
        await _colorClip(sharedRoot, 'red_tone', 'red', withTone: true);
  });

  tearDownAll(() async {
    if (sharedRoot.existsSync()) {
      await sharedRoot.delete(recursive: true);
    }
  });

  Future<Directory> tempDir(String tag) async {
    final d = await Directory.systemTemp.createTemp('g43-$tag-');
    addTearDown(() async {
      if (d.existsSync()) await d.delete(recursive: true);
    });
    return d;
  }

  void cropLeft(StudioWorkspace w, String cid, [double left = 0.25]) => w.edit(
      SetClipCrop(cid, {...identityCrop, 'left': left}),
      expectedRevision: w.current.revision);
  void exposure(StudioWorkspace w, String cid, [double stops = 1.0]) => w.edit(
      SetClipColorBasic(cid, {...identityColorBasic, 'exposureStops': stops}),
      expectedRevision: w.current.revision);
  void scaleHalf(StudioWorkspace w, String cid) => w.edit(
      SetClipTransform(
          cid, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
      expectedRevision: w.current.revision);
  void rotate(StudioWorkspace w, String cid, double deg) => w.edit(
      SetClipTransform(cid, {...identityTransform2d, 'rotationDeg': deg}),
      expectedRevision: w.current.revision);
  void setOpacity(StudioWorkspace w, String cid, double op) =>
      w.edit(SetClipOpacity(cid, op), expectedRevision: w.current.revision);

  (int, int) canvasOf(StudioWorkspace w) {
    final c = (w.current.toJson()['sequences'] as List).first['canvas'];
    return (c['width'] as int, c['height'] as int);
  }

  /// Compositor preview + product preview path w.previewTimelineAt must both
  /// succeed, and compositor preview == real export preEncoderRgbaDiagnostic.
  Future<Uint8List> bothSides(
      StudioWorkspace w, Directory root, String tag, int frame) async {
    final pre = await _preview(w, frame);
    final tl = await _codeOf(() => w.previewTimelineAt(_q(frame, 30)));
    expect(tl, 'NO_ERROR', reason: '$tag f$frame previewTimelineAt');
    final exp = (await _exportCaptures(w, root, tag, [frame]))[frame]!;
    expect(_bytesEqual(pre, exp), isTrue, reason: '$tag f$frame preview != export');
    return pre;
  }

  /// (compositor preview, export, previewTimelineAt) codes.
  Future<(String, String, String)> allCodes(
      StudioWorkspace w, Directory root, String tag, int frame) async {
    final p = await _codeOf(() => _preview(w, frame));
    final e = await _codeOf(() => _exportCaptures(w, root, tag, [frame]));
    final t = await _codeOf(() => w.previewTimelineAt(_q(frame, 30)));
    // ignore: avoid_print
    print('G43 $tag f$frame preview=$p export=$e previewTimelineAt=$t');
    return (p, e, t);
  }

  Future<void> allOk(StudioWorkspace w, Directory root, String tag,
      List<int> frames) async {
    for (final f in frames) {
      final c = await allCodes(w, root, tag, f);
      expect(c.$1, 'NO_ERROR', reason: '$tag f$f preview');
      expect(c.$2, 'NO_ERROR', reason: '$tag f$f export');
      expect(c.$3, 'NO_ERROR', reason: '$tag f$f previewTimelineAt');
      await bothSides(w, root, '$tag-eq', f);
    }
  }

  /// Single-track [kind] transition; leg [leg] (0 left / 1 right) becomes the
  /// still [still] with optional identity-transform mask [maskPng].
  Future<StudioWorkspace> legProject(
    Directory root,
    String id,
    String kind,
    int leg, {
    Uint8List? still,
    Uint8List? maskPng,
    bool invert = false,
    List<num> transform = const [1, 0, 0, 1, 0, 0],
    void Function(StudioWorkspace w, String cid)? effect,
    void Function(StudioWorkspace w, String cid)? otherLegEffect,
  }) async {
    var w = await _singleTrackTransition(root, lib!, id, redClip, greenClip, kind);
    var ids = _trackClipIds(_videoTracks(w).first);
    effect?.call(w, ids[leg]);
    otherLegEffect?.call(w, ids[1 - leg]);
    if (still != null) {
      w = await _makeStill(w, root, lib, id, ids[leg], still);
    }
    ids = _trackClipIds(_videoTracks(w).first);
    if (maskPng != null) {
      w = await _attachMaskT(w, root, lib, id, [ids[leg]], maskPng,
          transform: transform, invert: invert);
    }
    addTearDown(w.close);
    return w;
  }

  group('PEC G43 single-track dissolve transparent still + identity mask + same-clip effects preview == export (S1-S8)', () {
    test('S1: left leg transparent RGBA still + left/right half mask + crop left 0.25: in-window f12/f15/f18 both succeed, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s1');
      final w = await legProject(root, 'g43-s1', 'dissolve', 0,
          still: transPng, maskPng: halfPng,
          effect: (w, c) => cropLeft(w, c, 0.25));
      await allOk(w, root, 's1', [12, 15, 18]);
    });

    test('S2: same project out-of-window f2 / f28 succeed on both sides and match (fixes out-of-window export refusal)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s2');
      final w = await legProject(root, 'g43-s2', 'dissolve', 0,
          still: transPng, maskPng: halfPng,
          effect: (w, c) => cropLeft(w, c, 0.25));
      await allOk(w, root, 's2', [2, 28]);
    });

    test('S3: right leg transparent still + identity mask + exposure +1; invert=true: in-window and out-of-window both succeed and match', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s3');
      final w = await legProject(root, 'g43-s3', 'dissolve', 1,
          still: transPng, maskPng: halfPng, invert: true,
          effect: (w, c) => exposure(w, c, 1.0));
      await allOk(w, root, 's3', [2, 12, 15, 18, 28]);
      // Right leg without invert as well.
      final w2 = await legProject(root, 'g43-s3b', 'dissolve', 1,
          still: transPng, maskPng: halfPng,
          effect: (w, c) => exposure(w, c, 1.0));
      await allOk(w2, root, 's3b', [2, 12, 15, 18, 28]);
    });

    test('S4: transform2d scale 0.5 / rotation + static opacity 0.5 applied once; G29 palette+tRNS / 16-bit and G31 colorType 0/2+tRNS', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s4');
      final wS = await legProject(root, 'g43-s4-scale', 'dissolve', 0,
          still: transPng, maskPng: halfPng,
          effect: (w, c) => scaleHalf(w, c));
      await allOk(wS, root, 's4-scale', [2, 12, 15, 18, 28]);
      final wR = await legProject(root, 'g43-s4-rot', 'dissolve', 1,
          still: transPng, maskPng: halfPng,
          effect: (w, c) => rotate(w, c, 15.0));
      await allOk(wR, root, 's4-rot', [2, 12, 15, 18, 28]);

      // Opacity once: right leg opacity 0.5 vs 1.0, out-of-window frame 28
      // (only the right leg is visible).
      final wO1 = await legProject(root, 'g43-s4-op1', 'dissolve', 1,
          still: transPng, maskPng: halfPng,
          effect: (w, c) { cropLeft(w, c, 0.25); setOpacity(w, c, 1.0); });
      final pO1 = await bothSides(wO1, root, 's4-op1', 28);
      final wO5 = await legProject(root, 'g43-s4-op05', 'dissolve', 1,
          still: transPng, maskPng: halfPng,
          effect: (w, c) { cropLeft(w, c, 0.25); setOpacity(w, c, 0.5); });
      final pO5 = await bothSides(wO5, root, 's4-op05', 28);
      await allOk(wO5, root, 's4-op05', [2, 12, 15, 18]);
      final (cw, ch) = canvasOf(wO5);
      final y = ch ~/ 2;
      var best = 0, bx = -1;
      for (var x = 0; x < cw; x++) {
        final v = _rgbaAt(pO1, cw, x, y)[0];
        if (v > best) { best = v; bx = x; }
      }
      expect(best, greaterThan(100), reason: 'visible still pixel exists');
      final rHalf = _rgbaAt(pO5, cw, bx, y)[0];
      final ratio = decodeBt709(rHalf) / decodeBt709(best);
      // ignore: avoid_print
      print('G43 S4 opacity ratio=$ratio at x=$bx full=$best half=$rHalf');
      expect(ratio, closeTo(0.5, 0.06), reason: 'opacity 0.5 applied once');

      // Left leg opacity 0.5, out-of-window frame 2.
      final wL1 = await legProject(root, 'g43-s4-lop1', 'dissolve', 0,
          still: transPng, maskPng: halfPng,
          effect: (w, c) { cropLeft(w, c, 0.25); setOpacity(w, c, 1.0); });
      final pL1 = await bothSides(wL1, root, 's4-lop1', 2);
      final wL5 = await legProject(root, 'g43-s4-lop05', 'dissolve', 0,
          still: transPng, maskPng: halfPng,
          effect: (w, c) { cropLeft(w, c, 0.25); setOpacity(w, c, 0.5); });
      final pL5 = await bothSides(wL5, root, 's4-lop05', 2);
      await allOk(wL5, root, 's4-lop05', [12, 15, 18, 28]);
      var lbest = 0, lx = -1;
      for (var x = 0; x < cw; x++) {
        final v = _rgbaAt(pL1, cw, x, y)[0];
        if (v > lbest) { lbest = v; lx = x; }
      }
      expect(lbest, greaterThan(100), reason: 'visible still pixel exists (left)');
      final lHalf = _rgbaAt(pL5, cw, lx, y)[0];
      final lratio = decodeBt709(lHalf) / decodeBt709(lbest);
      // ignore: avoid_print
      print('G43 S4 left opacity ratio=$lratio at x=$lx full=$lbest half=$lHalf');
      expect(lratio, closeTo(0.5, 0.06), reason: 'left leg opacity 0.5 applied once');

      final idxPng = encodeIndexedPng(
        _w, _h,
        [for (var y = 0; y < _h; y++) for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 0 : 1],
        palette: [230, 40, 60, 230, 40, 60],
        trns: [0, 255],
      );
      final rgba16Png = encodeG27Png(_w, _h, up16(halfAlpha()), colorType: 6, bitDepth: 16);
      final g0Trns = encodeG27Png(
        _w, _h,
        [for (var y = 0; y < _h; y++) for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 0 : 200],
        colorType: 0, trns: [0, 0],
      );
      final g2Trns = encodeG27Png(
        _w, _h,
        [
          for (var y = 0; y < _h; y++)
            for (var x = 0; x < _w; x++)
              if (x < _w ~/ 2) ...[1, 2, 3] else ...[220, 50, 70],
        ],
        colorType: 2, trns: [0, 1, 0, 2, 0, 3],
      );
      final variants = <String, Uint8List>{
        'g29-plte': idxPng,
        'g29-16b': rgba16Png,
        'g31-ct0': g0Trns,
        'g31-ct2': g2Trns,
      };
      for (final e in variants.entries) {
        for (final leg in [0, 1]) {
          final w = await legProject(root, 'g43-s4-${e.key}-$leg', 'dissolve', leg,
              still: e.value, maskPng: halfPng,
              effect: (w, c) { cropLeft(w, c, 0.125); exposure(w, c, 0.5); });
          await allOk(w, root, 's4-${e.key}-$leg', [2, 15, 28]);
        }
      }
    }, timeout: const Timeout(Duration(minutes: 8)));

    test('S5: pixels: still-transparent and mask-0 areas black on black bg; crop-removed area black; visible area keeps still colour', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s5');
      // Left leg, out-of-window f2: still left half alpha 0; mask left half 0;
      // crop left 0.25. Still right half opaque red (230,40,60).
      final w = await legProject(root, 'g43-s5', 'dissolve', 0,
          still: transPng, maskPng: halfPng,
          effect: (w, c) => cropLeft(w, c, 0.25));
      final pre = await bothSides(w, root, 's5', 2);
      final (cw, ch) = canvasOf(w);
      final y = ch ~/ 2;
      int sx(double f) => (f * cw).floor();
      for (final f in [0.05, 0.2, 0.3, 0.45]) {
        expect(_rgbaAt(pre, cw, sx(f), y).sublist(0, 3), [0, 0, 0],
            reason: 'transparent/masked x=$sx(f)');
      }
      final vis = _rgbaAt(pre, cw, sx(0.75), y);
      // ignore: avoid_print
      print('G43 S5 visible pixel $vis');
      expect(vis[0], greaterThan(150), reason: 'visible still red');
      expect(vis[0], greaterThan(vis[1] + 80));

      // Crop-removed area: mask all 255; still alpha 0 on the right half so the
      // left quarter isolates the crop.
      final rightAlpha = encodeG27Png(_w, _h,
          _rgbaOf(_w, _h, (x, y) => [230, 40, 60, x >= _w ~/ 2 ? 0 : 255]),
          colorType: 6);
      final wc = await legProject(root, 'g43-s5-crop', 'dissolve', 0,
          still: rightAlpha, maskPng: all255Png,
          effect: (w, c) => cropLeft(w, c, 0.25));
      final pc = await bothSides(wc, root, 's5-crop', 2);
      expect(_rgbaAt(pc, cw, sx(0.1), y).sublist(0, 3), [0, 0, 0],
          reason: 'crop-removed area black');
      expect(_rgbaAt(pc, cw, sx(0.35), y)[0], greaterThan(150),
          reason: 'kept area visible');
      expect(_rgbaAt(pc, cw, sx(0.75), y).sublist(0, 3), [0, 0, 0],
          reason: 'still-transparent right half black');
    });

    test('S6: invariants: all-255 non-invert mask == no mask; identity effects == identity mask no effects; multi-track upper-track same combo succeeds', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s6');
      for (final leg in [0, 1]) {
        final wm = await legProject(root, 'g43-s6-all255-$leg', 'dissolve', leg,
            still: transPng, maskPng: all255Png,
            effect: (w, c) => cropLeft(w, c, 0.25));
        final wn = await legProject(root, 'g43-s6-nomask-$leg', 'dissolve', leg,
            still: transPng,
            effect: (w, c) => cropLeft(w, c, 0.25));
        for (final f in [2, 28]) {
          final a = await bothSides(wm, root, 's6-all255-$leg', f);
          final b = await bothSides(wn, root, 's6-nomask-$leg', f);
          final d = _maxDiff(a, b);
          // ignore: avoid_print
          print('G43 S6 all255 leg=$leg f$f maxChannelDiff=$d');
          expect(d, 0,
              reason:
                  'out-of-window: all-255 mask == no mask leg=$leg f$f');
        }
        {
          // In-window f15. bothSides asserts previewTimelineAt NO_ERROR and
          // compositor preview == real export preEncoderRgbaDiagnostic.
          final a = await bothSides(wm, root, 's6-all255-$leg', 15);
          final b = await bothSides(wn, root, 's6-nomask-$leg', 15);
          final (cw, ch) = canvasOf(wm);
          final y = ch ~/ 2;
          // transPng: still alpha 0 on the left half, opaque on the right
          // half; crop left 0.25, so x=0.35 is inside the still-transparent
          // area and x=0.75 is inside the opaque area.
          final maskedTrans = _rgbaAt(a, cw, (0.35 * cw).floor(), y);
          final maskedOpaque = _rgbaAt(a, cw, (0.75 * cw).floor(), y);
          final noMaskTrans = _rgbaAt(b, cw, (0.35 * cw).floor(), y);
          final noMaskOpaque = _rgbaAt(b, cw, (0.75 * cw).floor(), y);
          final maskedHalves = _maxDiff(maskedTrans, maskedOpaque);
          final noMaskHalves = _maxDiff(noMaskTrans, noMaskOpaque);
          final d = _maxDiff(a, b);
          // ignore: avoid_print
          print('G43 S6 all255 leg=$leg f15 in-window maxChannelDiff=$d '
              'masked halvesDiff=$maskedHalves maskedTrans=$maskedTrans '
              'maskedOpaque=$maskedOpaque noMask halvesDiff=$noMaskHalves '
              'noMaskTrans=$noMaskTrans noMaskOpaque=$noMaskOpaque');
          // The G43 masked path keeps preview == export (asserted by
          // bothSides above) and preserves the transparent still's alpha:
          // the still-transparent half shows the other dissolve leg and
          // therefore differs from the opaque half.
          expect(maskedHalves, greaterThan(0),
              reason:
                  'masked path preserves still alpha in-window leg=$leg f15');
          // PEC G44 (Plan §5 migration): no-mask dissolve now routes decodable
          // transparent still legs through _composeMaskedDissolveLegs, so
          // all-255 non-invert mask == no mask at in-window f15 as well.
          expect(d, 0,
              reason: 'in-window: all-255 mask == no mask leg=$leg f15 (PEC G44)');
          expect(noMaskHalves, maskedHalves,
              reason: 'no-mask path preserves still alpha in-window leg=$leg f15 (PEC G44)');
        }
        final wi = await legProject(root, 'g43-s6-idfx-$leg', 'dissolve', leg,
            still: transPng, maskPng: halfPng,
            effect: (w, c) => setOpacity(w, c, 1.0));
        final wg = await legProject(root, 'g43-s6-nofx-$leg', 'dissolve', leg,
            still: transPng, maskPng: halfPng);
        for (final f in [2, 15, 28]) {
          final a = await bothSides(wi, root, 's6-idfx-$leg', f);
          final b = await bothSides(wg, root, 's6-nofx-$leg', f);
          final d = _maxDiff(a, b);
          // ignore: avoid_print
          print('G43 S6 identity-effects leg=$leg f$f maxChannelDiff=$d');
          expect(d, 0, reason: 'identity effects == no effects leg=$leg f$f');
        }
      }

      // Multi-track upper-track dissolve, upper leg transparent still +
      // identity mask + crop (already supported; regression).
      for (final leg in [0, 1]) {
        final id = 'g43-s6-upper-$leg';
        var w = await _importedStills(root, lib, id, [redClip, blueClip, greenClip], const {});
        final u = _setupUpperTransition(w, 'dissolve');
        final target = leg == 0 ? u.upperLeftId : u.upperRightId;
        cropLeft(w, target);
        w = await _makeStill(w, root, lib, id, target, transPng);
        w = await _attachMaskT(w, root, lib, id, [target], halfPng);
        addTearDown(w.close);
        await allOk(w, root, id, [2, 15, 28]);
      }
    }, timeout: const Timeout(Duration(minutes: 8)));

    test('S7: fail-closed boundaries and G35/G37/G39/G40/G41/G42 regressions; migrated g37 dissolve case succeeds', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s7');

      Future<void> refusedSame(StudioWorkspace w, String tag, List<int> frames,
          {String? code}) async {
        for (final f in frames) {
          final c = await allCodes(w, root, tag, f);
          if (code != null) {
            expect(c.$1, code, reason: '$tag f$f preview');
            expect(c.$2, code, reason: '$tag f$f export');
          } else {
            expect(c.$1, isNot('NO_ERROR'), reason: '$tag f$f preview refused');
            expect(c.$2, c.$1, reason: '$tag f$f export code == preview code');
          }
        }
      }

      // 1. PEC G45 migration (plan §4): transparent still + non-identity mt
      // (± effects) on dissolve left/right legs now succeeds on f2 / f15 / f28
      // on all three paths with preview == export byte-for-byte.
      for (final leg in [0, 1]) {
        for (final fx in [false, true]) {
          final id = 'g43-s7-mt-$leg-$fx';
          final w = await legProject(root, id, 'dissolve', leg,
              still: transPng, maskPng: halfPng,
              transform: const [2, 0, 0, 1, 0, 0],
              effect: fx ? (w, c) => cropLeft(w, c, 0.25) : null);
          final exp = await _exportCaptures(w, root, id, [2, 15, 28]);
          for (final f in [2, 15, 28]) {
            final pre = await _preview(w, f);
            final tl = await w.previewTimelineAt(_q(f, 30));
            expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '$id f$f preview == export');
            expect(_bytesEqual(tl.rgba, exp[f]!), isTrue, reason: '$id f$f previewTimelineAt == export');
          }
        }
      }

      // 2. Non-dissolve wipe transparent still leg -> HANDLE_UNAVAILABLE.
      for (final leg in [0, 1]) {
        final id = 'g43-s7-wipe-$leg';
        final w = await legProject(root, id, 'wipe', leg,
            still: transPng, maskPng: halfPng,
            effect: (w, c) => cropLeft(w, c, 0.25));
        await refusedSame(w, id, [15], code: 'HANDLE_UNAVAILABLE');
      }

      // 3. PEC G48 migration: effect keyframes + static mask on transparent
      // still dissolve leg is now admitted with preview == export parity.
      {
        final id = 'g43-s7-kf';
        var w = await legProject(root, id, 'dissolve', 0,
            still: transPng, maskPng: halfPng,
            effect: (w, c) => cropLeft(w, c, 0.25));
        final d = w.current.toJson();
        (d['effects'] as List).cast<Map>().singleWhere((e) => e['type'] == 'crop')['keyframes'] = [
          {
            'id': 'g43-kf1',
            'param': 'left',
            'localTime': {'n': '0', 'd': 1},
            'value': 0.1,
            'interpolation': 'linear',
            'easing': null,
          },
        ];
        final doc = ProjectDocument.fromJson(d);
        w.close();
        _rewriteStoredSnapshot('${root.path}/db', doc);
        w = _open(root, lib, id)..openDemo();
        addTearDown(w.close);
        final exp = await _exportCaptures(w, root, id, [15]);
        final pre = await _preview(w, 15);
        final tl = await w.previewTimelineAt(_q(15, 30));
        expect(_bytesEqual(pre, exp[15]!), isTrue, reason: 'g43 s7-kf f15 preview == export');
        expect(_bytesEqual(tl.rgba, exp[15]!), isTrue, reason: 'g43 s7-kf f15 previewTimelineAt == export');
      }

      // 4. PEC G53 migration: transition leg transparent still + 64x36 mask
      // admitted; preview == export.
      {
        final id = 'g43-s7-size';
        final w = await legProject(root, id, 'dissolve', 0,
            still: transPng, maskPng: encodePng(64, 36, halfMask(64, 36)),
            effect: (w, c) => cropLeft(w, c, 0.25));
        final pre = await _preview(w, 15);
        final exp = (await _exportCaptures(w, root, id, [15]))[15]!;
        expect(_bytesEqual(pre, exp), isTrue, reason: 'g43 s7-size f15 preview == export');
      }

      // 5. Undeterminable-alpha still (interlaced RGBA).
      {
        final id = 'g43-s7-undet';
        final interlaced = encodeG27Png(_w, _h, halfAlpha(), colorType: 6, interlace: 1);
        final w = await legProject(root, id, 'dissolve', 0,
            still: interlaced, maskPng: halfPng,
            effect: (w, c) => cropLeft(w, c, 0.25));
        await refusedSame(w, id, [15], code: 'UNSUPPORTED_EDIT_TECHNIQUE');
      }

      // 6. Corrupt mask: same non-success code both sides.
      {
        final id = 'g43-s7-corrupt';
        final w = await legProject(root, id, 'dissolve', 0,
            still: transPng, maskPng: encodePng(_w, _h, halfMask(), corruptCrc: true),
            effect: (w, c) => cropLeft(w, c, 0.25));
        await refusedSame(w, id, [15]);
      }

      // 7. Regression: video / opaque still leg + identity mask + crop (G37).
      {
        final w = await legProject(root, 'g43-s7-video', 'dissolve', 0,
            maskPng: halfPng, effect: (w, c) => cropLeft(w, c, 0.25));
        await allOk(w, root, 's7-video', [2, 15, 28]);
        final opaque = encodeG27Png(_w, _h, opaqueRgba(), colorType: 6);
        final wo = await legProject(root, 'g43-s7-opaque', 'dissolve', 1,
            still: opaque, maskPng: halfPng, effect: (w, c) => scaleHalf(w, c));
        await allOk(wo, root, 's7-opaque', [2, 15, 28]);
      }
      // 8. Regression: transparent still + identity mask, no effects.
      {
        final w = await legProject(root, 'g43-s7-noeffect', 'dissolve', 0,
            still: transPng, maskPng: halfPng);
        await allOk(w, root, 's7-noeffect', [2, 15, 28]);
      }
    });

    test('S8: program audio PCM byte-identical with/without dissolve transparent still + identity mask + effects', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s8');
      Future<Uint8List> pcm(String id, bool g43) async {
        var w = await _importedStills(root, lib, id, [redToneClip, blueClip, greenClip], const {});
        final u = _setupUpperTransition(w, 'dissolve');
        if (g43) cropLeft(w, u.upperLeftId);
        w = await _makeStill(w, root, lib, id, u.upperLeftId, transPng);
        if (g43) {
          w = await _attachMaskT(w, root, lib, id, [u.upperLeftId], halfPng);
        }
        addTearDown(w.close);
        return captureExportProgramPcm(() async {
          await _exportCaptures(w, root, id, [15], includeAudio: true);
        });
      }
      final a = await pcm('s8-plain', false);
      final b = await pcm('s8-g43', true);
      // ignore: avoid_print
      print('G43 S8 PCM bytes plain=${a.length} g43=${b.length}');
      expect(a.length, greaterThan(0));
      expect(_bytesEqual(a, b), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
