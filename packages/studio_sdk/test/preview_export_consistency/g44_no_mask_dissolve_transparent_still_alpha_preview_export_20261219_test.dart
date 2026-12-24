import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G44: no-mask dissolve transition window decodable transparent still
/// (G27 / G29 / G31 subset) alpha preservation, preview == real exportVideo
/// preEncoderRgbaDiagnostic.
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
  if (!(raw['blobs'] as List).cast<Map>().any((b) => b['hash'] == hash)) {
    (raw['blobs'] as List).add({
      'bytes': png.length.toString(),
      'hash': hash,
      'mime': 'image/png',
      'packagePath': 'originals/${hash.substring(7)}',
      'role': 'original',
    });
  }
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
  Future<StudioWorkspace> bothStillsProject(
    Directory root,
    String id,
    String kind, {
    required Uint8List leftStill,
    required Uint8List rightStill,
    Uint8List? maskPng,
    void Function(StudioWorkspace w, String clipId)? leftEffect,
    void Function(StudioWorkspace w, String clipId)? rightEffect,
  }) async {
    var w = await _singleTrackTransition(root, lib!, id, redClip, greenClip, kind);
    var ids = _trackClipIds(_videoTracks(w).first);
    if (leftEffect != null) leftEffect(w, ids[0]);
    if (rightEffect != null) rightEffect(w, ids[1]);
    w = await _makeStill(w, root, lib, id, ids[0], leftStill);
    ids = _trackClipIds(_videoTracks(w).first);
    w = await _makeStill(w, root, lib, id, ids[1], rightStill);
    ids = _trackClipIds(_videoTracks(w).first);
    if (maskPng != null) {
      w = await _attachMaskT(w, root, lib, id, [ids[0], ids[1]], maskPng);
    }
    addTearDown(w.close);
    return w;
  }

  Future<({StudioWorkspace w, String baseLeftId, String baseRightId, String upperId})>
  baseTransitionWithUpperPip(
    Directory root,
    String id, {
    required int leg,
    required Uint8List still,
    Uint8List? maskPng,
  }) async {
    var w = await _importedStills(root, lib!, id, [redClip, greenClip, blueClip], const {});
    final v0 = _videoTracks(w).first;
    final v0Id = v0['id'] as String;
    final orig = _trackClipIds(v0);
    final c0 = orig[0], c1 = orig[1], c2 = orig[2];
    w.edit(TrimClip(c0, 'out', _q(-1, 2)), expectedRevision: w.current.revision);
    w.edit(TrimClip(c1, 'in', _q(3, 10)), expectedRevision: w.current.revision);
    w.edit(TrimClip(c1, 'out', _q(-1, 5)), expectedRevision: w.current.revision);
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
    w.edit(PasteClips(p1, at: _q(1, 2)), expectedRevision: w.current.revision);
    w.edit(PasteClips(p2, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
        expectedRevision: w.current.revision);
    final upperId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
    // Scale upper PiP to 0.5 so base track dissolve is exposed around it.
    scaleHalf(w, upperId);
    final bIds0 = _trackClipIds(_videoTracks(w).first);
    w.edit(_transitionOp('dissolve', bIds0[0], bIds0[1]),
        expectedRevision: w.current.revision);
    final bIds = _trackClipIds(_videoTracks(w).first);
    final target = bIds[leg];
    w = await _makeStill(w, root, lib, id, target, still);
    if (maskPng != null) {
      w = await _attachMaskT(w, root, lib, id, [target], maskPng);
    }
    addTearDown(w.close);
    return (w: w, baseLeftId: bIds[0], baseRightId: bIds[1], upperId: upperId);
  }

  group('PEC G44 no-mask dissolve transparent still alpha preservation preview == export (S1-S8)', () {
    test('S1: single-track dissolve, left leg transparent RGBA still, no mask: matches all-255 mask at f2/f12/f15/f18/f28', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s1');
      final wn = await legProject(root, 'g44-s1-nomask', 'dissolve', 0, still: transPng);
      final wm = await legProject(root, 'g44-s1-all255', 'dissolve', 0,
          still: transPng, maskPng: all255Png);
      for (final f in [2, 12, 15, 18, 28]) {
        final a = await bothSides(wn, root, 's1-nomask', f);
        final b = await bothSides(wm, root, 's1-all255', f);
        final d = _maxDiff(a, b);
        // ignore: avoid_print
        print('G44 S1 left-leg f$f maxChannelDiff=$d');
        expect(d, 0, reason: 'S1 left leg no-mask == all-255 mask at f$f');
      }
    });

    test('S2: single-track dissolve, right leg transparent RGBA still, no mask: matches all-255 mask at f2/f12/f15/f18/f28', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s2');
      final wn = await legProject(root, 'g44-s2-nomask', 'dissolve', 1, still: transPng);
      final wm = await legProject(root, 'g44-s2-all255', 'dissolve', 1,
          still: transPng, maskPng: all255Png);
      for (final f in [2, 12, 15, 18, 28]) {
        final a = await bothSides(wn, root, 's2-nomask', f);
        final b = await bothSides(wm, root, 's2-all255', f);
        final d = _maxDiff(a, b);
        // ignore: avoid_print
        print('G44 S2 right-leg f$f maxChannelDiff=$d');
        expect(d, 0, reason: 'S2 right leg no-mask == all-255 mask at f$f');
      }
    });

    test('S3: single-track dissolve, both legs transparent stills, no mask: matches all-255 mask at f2/f12/f15/f18/f28', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s3');
      final wn = await bothStillsProject(root, 'g44-s3-nomask', 'dissolve',
          leftStill: transPng, rightStill: transPng);
      final wm = await bothStillsProject(root, 'g44-s3-all255', 'dissolve',
          leftStill: transPng, rightStill: transPng, maskPng: all255Png);
      for (final f in [2, 12, 15, 18, 28]) {
        final a = await bothSides(wn, root, 's3-nomask', f);
        final b = await bothSides(wm, root, 's3-all255', f);
        final d = _maxDiff(a, b);
        // ignore: avoid_print
        print('G44 S3 both-legs f$f maxChannelDiff=$d');
        expect(d, 0, reason: 'S3 both legs no-mask == all-255 mask at f$f');
      }
    });

    test('S4: static opacity 0.5 (applied once), crop/colorBasic/transform2d without mask, and G29/G31 PNG variants', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s4');

      // 1. Static opacity 0.5 on left and right legs: matches all-255 mask and applied once.
      for (final leg in [0, 1]) {
        final wn = await legProject(root, 'g44-s4-op-n-$leg', 'dissolve', leg,
            still: transPng, effect: (w, c) => setOpacity(w, c, 0.5));
        final wm = await legProject(root, 'g44-s4-op-m-$leg', 'dissolve', leg,
            still: transPng, maskPng: all255Png, effect: (w, c) => setOpacity(w, c, 0.5));
        for (final f in [2, 15, 28]) {
          final a = await bothSides(wn, root, 's4-op-n-$leg', f);
          final b = await bothSides(wm, root, 's4-op-m-$leg', f);
          final d = _maxDiff(a, b);
          // ignore: avoid_print
          print('G44 S4 opacity 0.5 leg=$leg f$f maxChannelDiff=$d');
          expect(d, 0, reason: 'opacity 0.5 leg=$leg f$f no-mask == all-255');
        }
        // Verify opacity 0.5 applied once (not squared) on out-of-window frame.
        final outF = leg == 0 ? 2 : 28;
        final w1 = await legProject(root, 'g44-s4-op1-$leg', 'dissolve', leg,
            still: transPng, effect: (w, c) => setOpacity(w, c, 1.0));
        final p1 = await bothSides(w1, root, 's4-op1-$leg', outF);
        final p5 = await bothSides(wn, root, 's4-op5-$leg', outF);
        final (cw, ch) = canvasOf(wn);
        final r1 = _rgbaAt(p1, cw, (0.75 * cw).floor(), ch ~/ 2)[0];
        final r5 = _rgbaAt(p5, cw, (0.75 * cw).floor(), ch ~/ 2)[0];
        final ratio = decodeBt709(r5) / decodeBt709(r1);
        // ignore: avoid_print
        print('G44 S4 opacity-once leg=$leg ratio=$ratio full=$r1 half=$r5');
        expect(ratio, closeTo(0.5, 0.06), reason: 'opacity 0.5 applied once leg=$leg');
      }

      // 2. Non-identity static effects without mask: crop / colorBasic / transform2d
      // match G43 all-255 mask + same effect.
      final effects = <String, void Function(StudioWorkspace, String)>{
        'crop': (w, c) => cropLeft(w, c, 0.25),
        'color': (w, c) => exposure(w, c, 1.0),
        'scale': (w, c) => scaleHalf(w, c),
      };
      for (final e in effects.entries) {
        final wn = await legProject(root, 'g44-s4-${e.key}-n', 'dissolve', 0,
            still: transPng, effect: e.value);
        final wm = await legProject(root, 'g44-s4-${e.key}-m', 'dissolve', 0,
            still: transPng, maskPng: all255Png, effect: e.value);
        for (final f in [2, 15, 28]) {
          final a = await bothSides(wn, root, 's4-${e.key}-n', f);
          final b = await bothSides(wm, root, 's4-${e.key}-m', f);
          final d = _maxDiff(a, b);
          // ignore: avoid_print
          print('G44 S4 effect=${e.key} f$f maxChannelDiff=$d');
          expect(d, 0, reason: 'effect=${e.key} f$f no-mask == all-255');
        }
      }

      // 3. G29 palette+tRNS / 16-bit RGBA and G31 colorType 0/2+tRNS.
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
      for (final v in variants.entries) {
        final wn = await legProject(root, 'g44-s4-${v.key}-n', 'dissolve', 0, still: v.value);
        final wm = await legProject(root, 'g44-s4-${v.key}-m', 'dissolve', 0,
            still: v.value, maskPng: all255Png);
        final a = await bothSides(wn, root, 's4-${v.key}-n', 15);
        final b = await bothSides(wm, root, 's4-${v.key}-m', 15);
        final d = _maxDiff(a, b);
        // ignore: avoid_print
        print('G44 S4 variant=${v.key} f15 maxChannelDiff=$d');
        expect(d, 0, reason: 'variant=${v.key} f15 no-mask == all-255');
      }
    }, timeout: const Timeout(Duration(minutes: 8)));

    test('S5: pixels: in-window f15 transparent half T differs from opaque half O and reveals other leg; alpha == 255', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s5');
      // Left leg transparent still (red right half, alpha 0 left half) + right leg green video.
      final wl = await legProject(root, 'g44-s5-left', 'dissolve', 0, still: transPng);
      final pl = await bothSides(wl, root, 's5-left', 15);
      final (cw, ch) = canvasOf(wl);
      final y = ch ~/ 2;
      final tL = _rgbaAt(pl, cw, (0.25 * cw).floor(), y);
      final oL = _rgbaAt(pl, cw, (0.75 * cw).floor(), y);
      // ignore: avoid_print
      print('G44 S5 left f15 T=$tL O=$oL');
      expect(tL[0], lessThan(10), reason: 'transparent half does not show still red');
      expect(tL[1], greaterThan(40), reason: 'transparent half reveals green right leg');
      expect(oL[0], greaterThan(100), reason: 'opaque half shows still red');
      expect(tL[3], 255);
      expect(oL[3], 255);

      // Both legs transparent stills: transparent half is pure black [0, 0, 0, 255].
      final wb = await bothStillsProject(root, 'g44-s5-both', 'dissolve',
          leftStill: transPng, rightStill: transPng);
      final pb = await bothSides(wb, root, 's5-both', 15);
      final tB = _rgbaAt(pb, cw, (0.25 * cw).floor(), y);
      final oB = _rgbaAt(pb, cw, (0.75 * cw).floor(), y);
      // ignore: avoid_print
      print('G44 S5 both f15 T=$tB O=$oB');
      expect(tB, [0, 0, 0, 255], reason: 'both-legs transparent half stays black');
      expect(oB[0], greaterThan(180), reason: 'both-legs opaque half stays red');
      expect(oB[3], 255);
    });

    test('S6: invariants: opaque still & pure video stay on native path; multi-track upper unchanged; multi-track base preserves alpha', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s6');

      // 1. Opaque still stays on native path (1-2 level diff vs all-255 isolated leg, not rerouted).
      final opaque = encodeG27Png(_w, _h, opaqueRgba(), colorType: 6);
      final woN = await legProject(root, 'g44-s6-op-n', 'dissolve', 0, still: opaque);
      final woM = await legProject(root, 'g44-s6-op-m', 'dissolve', 0,
          still: opaque, maskPng: all255Png);
      final opN = await bothSides(woN, root, 's6-op-n', 15);
      final opM = await bothSides(woM, root, 's6-op-m', 15);
      final opD = _maxDiff(opN, opM);
      // ignore: avoid_print
      print('G44 S6 opaque still f15 no-mask vs all-255 maxChannelDiff=$opD');
      expect(opD, inInclusiveRange(1, 3),
          reason: 'opaque still keeps native dissolve path (1-2 level rounding diff vs isolated leg)');

      // 2. Pure video dissolve stays on native path and passes.
      final wv = await legProject(root, 'g44-s6-video', 'dissolve', 0);
      await allOk(wv, root, 's6-video', [2, 15, 28]);

      // 3. Multi-track upper-track dissolve with transparent still (no mask) unchanged.
      for (final leg in [0, 1]) {
        final idN = 'g44-s6-upper-n-$leg';
        var wn = await _importedStills(root, lib, idN, [redClip, blueClip, greenClip], const {});
        final un = _setupUpperTransition(wn, 'dissolve');
        wn = await _makeStill(wn, root, lib, idN, leg == 0 ? un.upperLeftId : un.upperRightId, transPng);
        addTearDown(wn.close);

        final idM = 'g44-s6-upper-m-$leg';
        var wm = await _importedStills(root, lib, idM, [redClip, blueClip, greenClip], const {});
        final um = _setupUpperTransition(wm, 'dissolve');
        final tId = leg == 0 ? um.upperLeftId : um.upperRightId;
        wm = await _makeStill(wm, root, lib, idM, tId, transPng);
        wm = await _attachMaskT(wm, root, lib, idM, [tId], all255Png);
        addTearDown(wm.close);

        final a = await bothSides(wn, root, idN, 15);
        final b = await bothSides(wm, root, idM, 15);
        expect(_maxDiff(a, b), 0, reason: 'upper track leg=$leg f15 unchanged');
      }

      // 4. Multi-track base-track dissolve with transparent still (no mask) preserves alpha.
      for (final leg in [0, 1]) {
        final bn = await baseTransitionWithUpperPip(root, 'g44-s6-base-n-$leg',
            leg: leg, still: transPng);
        final bm = await baseTransitionWithUpperPip(root, 'g44-s6-base-m-$leg',
            leg: leg, still: transPng, maskPng: all255Png);
        for (final f in [2, 15, 28]) {
          final a = await bothSides(bn.w, root, 's6-base-n-$leg', f);
          final b = await bothSides(bm.w, root, 's6-base-m-$leg', f);
          final d = _maxDiff(a, b);
          // ignore: avoid_print
          print('G44 S6 base-track leg=$leg f$f maxChannelDiff=$d');
          expect(d, 0, reason: 'multi-track base leg=$leg f$f no-mask == all-255');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 8)));

    test('S7: fail-closed: wipe HANDLE_UNAVAILABLE, non-identity mask.transform, keyframes, corrupt/undeterminable PNG', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s7');

      Future<void> refusedSame(StudioWorkspace w, String tag, List<int> frames,
          {String? code}) async {
        for (final f in frames) {
          final c = await allCodes(w, root, tag, f);
          if (code != null) {
            expect(c.$1, code, reason: '$tag f$f preview');
            expect(c.$2, code, reason: '$tag f$f export');
            expect(c.$3, code, reason: '$tag f$f previewTimelineAt');
          } else {
            expect(c.$1, isNot('NO_ERROR'), reason: '$tag f$f preview refused');
            expect(c.$2, c.$1, reason: '$tag f$f export matches preview');
            expect(c.$3, c.$1, reason: '$tag f$f previewTimelineAt matches');
          }
        }
      }

      // 1. Wipe with transparent still (no mask): HANDLE_UNAVAILABLE x3.
      for (final leg in [0, 1]) {
        final w = await legProject(root, 'g44-s7-wipe-$leg', 'wipe', leg, still: transPng);
        await refusedSame(w, 's7-wipe-$leg', [2, 15, 28], code: 'HANDLE_UNAVAILABLE');
      }

      // 2. PEC G45 migration (G44 merged after G45 R1 baseline 4116170e):
      // non-identity mask.transform on transparent still dissolve leg now
      // succeeds on f2 / f15 / f28 with preview == export byte-for-byte.
      {
        final w = await legProject(root, 'g44-s7-xform', 'dissolve', 0,
            still: transPng, maskPng: halfPng, transform: const [1, 0, 0, 1, 0.25, 0]);
        final exp = await _exportCaptures(w, root, 's7-xform-g45', [2, 15, 28]);
        for (final f in [2, 15, 28]) {
          final pre = await _preview(w, f);
          final tl = await w.previewTimelineAt(_q(f, 30));
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'g44 s7-xform f$f preview == export');
          expect(_bytesEqual(tl.rgba, exp[f]!), isTrue, reason: 'g44 s7-xform f$f previewTimelineAt == export');
        }
      }

      // 3. PEC G48 migration: keyframed effect with static mask on transparent
      // still dissolve leg is now admitted with preview == export parity.
      {
        final w = await legProject(root, 'g44-s7-kf', 'dissolve', 0,
            still: transPng, maskPng: halfPng, effect: (w, c) => cropLeft(w, c, 0.25));
        final d = w.current.toJson();
        (d['effects'] as List).cast<Map>().singleWhere((e) => e['type'] == 'crop')['keyframes'] = [
          {
            'id': 'g44-kf1',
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
        final wk = _open(root, lib, 'g44-s7-kf')..openDemo();
        addTearDown(wk.close);
        final exp = await _exportCaptures(wk, root, 's7-kf', [15]);
        final pre = await _preview(wk, 15);
        final tl = await wk.previewTimelineAt(_q(15, 30));
        expect(_bytesEqual(pre, exp[15]!), isTrue, reason: 'g44 s7-kf f15 preview == export');
        expect(_bytesEqual(tl.rgba, exp[15]!), isTrue, reason: 'g44 s7-kf f15 previewTimelineAt == export');
      }

      // 4. Corrupt / undeterminable PNG in no-mask dissolve stays refused identically.
      {
        final corrupt = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0]);
        final w = await legProject(root, 'g44-s7-corrupt', 'dissolve', 0, still: corrupt);
        await refusedSame(w, 's7-corrupt', [15]);
      }
    });

    test('S8: program audio PCM byte-identical with/without no-mask transparent still dissolve', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s8');
      Future<Uint8List> pcm(String id, bool withStill) async {
        var w = await _importedStills(root, lib, id, [redToneClip, blueClip, greenClip], const {});
        final u = _setupUpperTransition(w, 'dissolve');
        if (withStill) {
          w = await _makeStill(w, root, lib, id, u.upperLeftId, transPng);
        }
        addTearDown(w.close);
        return captureExportProgramPcm(() async {
          await _exportCaptures(w, root, id, [15], includeAudio: true);
        });
      }
      final a = await pcm('s8-plain', false);
      final b = await pcm('s8-g44', true);
      // ignore: avoid_print
      print('G44 S8 PCM bytes plain=${a.length} g44=${b.length}');
      expect(a.length, greaterThan(0));
      expect(_bytesEqual(a, b), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
