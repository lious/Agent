import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G37: clip mask + non-identity static same-clip crop / colorBasic /
/// transform2d inside dissolve and 8 non-dissolve transition windows,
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



// ---- G34 helpers ------------------------------------------------------------


// ---- G37 helpers ------------------------------------------------------------

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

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
    final eid = 'g37-mask-${n++}-${cid.substring(cid.length - 6)}';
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
        'invert': false,
      },
    });
    (_clipById(d, cid)['effectIds'] as List).add(eid);
  }
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', doc);
  return _open(root, lib, id)..openDemo();
}

void main() {
  final lib = _mediaLibrary();
  final halfPng = encodePng(_w, _h, halfMask());

  late Directory sharedRoot;
  late File redClip, greenClip, blueClip, redToneClip;

  setUpAll(() async {
    sharedRoot = await Directory.systemTemp.createTemp('g37-shared-media-');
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
    final d = await Directory.systemTemp.createTemp('g37-$tag-');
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

  Future<Uint8List> bothSides(
      StudioWorkspace w, Directory root, String tag, int frame) async {
    final pre = await _preview(w, frame);
    final exp = (await _exportCaptures(w, root, tag, [frame]))[frame]!;
    expect(_bytesEqual(pre, exp), isTrue, reason: '$tag f$frame preview != export');
    return pre;
  }

  Future<(String, String)> bothCodes(
      StudioWorkspace w, Directory root, String tag, int frame) async {
    final p = await _codeOf(() => _preview(w, frame));
    final e = await _codeOf(() => _exportCaptures(w, root, tag, [frame]));
    return (p, e);
  }

  /// Outside-window frames 2 / 28 must succeed on both sides and match.
  Future<void> outsideOk(
      StudioWorkspace w, Directory root, String tag) async {
    for (final f in [2, 28]) {
      final c = await bothCodes(w, root, '$tag-out$f', f);
      expect(c.$1, 'NO_ERROR', reason: '$tag f$f preview');
      expect(c.$2, 'NO_ERROR', reason: '$tag f$f export');
      await bothSides(w, root, '$tag-eq$f', f);
    }
  }

  group('PEC G37 SDK: transition-window clip mask + same-clip non-identity effects', () {
    test('S1: single-track dissolve, left leg mask + crop left 0.25: f15 both succeed, preview == export; mask changes output', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s1');
      final ref = await _singleTrackTransition(root, lib, 's1-ref', redClip, greenClip, 'dissolve');
      final refIds = _trackClipIds(_videoTracks(ref).first);
      cropLeft(ref, refIds[0]);
      addTearDown(ref.close);
      final ref15 = await _preview(ref, 15);

      var w = await _singleTrackTransition(root, lib, 's1', redClip, greenClip, 'dissolve');
      final ids = _trackClipIds(_videoTracks(w).first);
      cropLeft(w, ids[0]);
      w = await _attachMaskT(w, root, lib, 's1', [ids[0]], halfPng);
      addTearDown(w.close);
      final pre = await bothSides(w, root, 's1', 15);
      expect(_bytesEqual(pre, ref15), isFalse,
          reason: 'S1 left-leg mask must change the dissolve output vs no mask');
    });

    test('S2: single-track dissolve, right leg mask + exposure +1; both legs mask + effects: f15 both succeed and match', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s2');
      var w = await _singleTrackTransition(root, lib, 's2-right', redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(w).first);
      exposure(w, ids[1]);
      w = await _attachMaskT(w, root, lib, 's2-right', [ids[1]], halfPng);
      addTearDown(w.close);
      await bothSides(w, root, 's2-right', 15);

      var wb = await _singleTrackTransition(root, lib, 's2-both', redClip, greenClip, 'dissolve');
      ids = _trackClipIds(_videoTracks(wb).first);
      cropLeft(wb, ids[0]);
      scaleHalf(wb, ids[1]);
      wb = await _attachMaskT(wb, root, lib, 's2-both', [ids[0], ids[1]], halfPng);
      addTearDown(wb.close);
      await bothSides(wb, root, 's2-both', 15);
      await bothSides(wb, root, 's2-both-13', 13);
      await bothSides(wb, root, 's2-both-17', 17);
    });

    test('S3: 8 non-dissolve transitions, left or right leg mask + scale / crop / exposure: f15 both succeed and match', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s3');
      final effects = <String, void Function(StudioWorkspace, String)>{
        'scale': scaleHalf,
        'crop': cropLeft,
        'exposure': exposure,
      };
      var i = 0;
      for (final kind in _allEight) {
        for (final leg in [0, 1]) {
          final e = effects.entries.elementAt(i % 3);
          i++;
          final id = 's3-$kind-$leg-${e.key}';
          var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, kind);
          final ids = _trackClipIds(_videoTracks(w).first);
          e.value(w, ids[leg]);
          w = await _attachMaskT(w, root, lib, id, [ids[leg]], halfPng);
          addTearDown(w.close);
          await bothSides(w, root, id, 15);
        }
      }
    });

    test('S4: outside-window frames 2 / 28 of S1-S3 projects succeed on both sides and match (fixes preview OK / export refused)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s4');
      var i = 0;
      for (final kind in ['dissolve', ..._allEight]) {
        for (final leg in [0, 1]) {
          final id = 's4-$kind-$leg';
          var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, kind);
          final ids = _trackClipIds(_videoTracks(w).first);
          switch (i++ % 3) {
            case 0:
              cropLeft(w, ids[leg]);
            case 1:
              scaleHalf(w, ids[leg]);
            default:
              exposure(w, ids[leg]);
          }
          w = await _attachMaskT(w, root, lib, id, [ids[leg]], halfPng);
          addTearDown(w.close);
          await outsideOk(w, root, id);
        }
      }
      // 18 projects x 2 frames x (preview + export + parity export) needs
      // more than the default 30 s.
    }, timeout: const Timeout(Duration(minutes: 8)));

    test('S5: multi-track upper-track and bottom-track transitions, leg mask + non-identity effect, leg opacity 0.5: both succeed and match; opacity once', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s5');
      for (final kind in ['dissolve', 'wipe', 'push']) {
        var wu = await _importedStills(root, lib, 's5-up-$kind', [redClip, blueClip, greenClip], const {});
        final u = _setupUpperTransition(wu, kind);
        cropLeft(wu, u.upperLeftId);
        wu.edit(SetClipOpacity(u.upperLeftId, 0.5), expectedRevision: wu.current.revision);
        wu = await _attachMaskT(wu, root, lib, 's5-up-$kind', [u.upperLeftId], halfPng);
        addTearDown(wu.close);
        final pu = await bothSides(wu, root, 's5-up-$kind', 15);

        // Same project with full opacity: the 0.5 leg must be darker where it
        // is visible and unmasked, proving opacity is applied (and not twice
        // beyond native semantics: compared against the no-mask 0.5 leg).
        var uf = await _importedStills(root, lib, 's5-upfull-$kind', [redClip, blueClip, greenClip], const {});
        final uf2 = _setupUpperTransition(uf, kind);
        cropLeft(uf, uf2.upperLeftId);
        uf.edit(SetClipOpacity(uf2.upperLeftId, 0.5), expectedRevision: uf.current.revision);
        addTearDown(uf.close);
        final puf = await bothSides(uf, root, 's5-upfull-$kind', 15);
        // Same masked project at full leg opacity (1.0).
        var uo = await _importedStills(root, lib, 's5-upone-$kind', [redClip, blueClip, greenClip], const {});
        final uo2 = _setupUpperTransition(uo, kind);
        cropLeft(uo, uo2.upperLeftId);
        uo = await _attachMaskT(uo, root, lib, 's5-upone-$kind', [uo2.upperLeftId], halfPng);
        addTearDown(uo.close);
        final puo = await bothSides(uo, root, 's5-upone-$kind', 15);
        const y = _h ~/ 2;
        // Unmasked right half of the upper left leg: the 0.5-opacity masked
        // leg must equal the 0.5-opacity no-mask leg (opacity applied exactly
        // once, with the mask) and differ from the full-opacity leg.
        for (final x in [72, 88, 104, 120]) {
          final a = _rgbaAt(pu, _w, x, y);
          final b = _rgbaAt(puf, _w, x, y);
          final o = _rgbaAt(puo, _w, x, y);
          for (var c = 0; c < 3; c++) {
            expect((a[c] - b[c]).abs(), lessThanOrEqualTo(1),
                reason: 'S5 upper $kind opacity once x=$x $a vs $b');
          }
          expect(a[3], 255);
          final diff = [for (var c = 0; c < 3; c++) (a[c] - o[c]).abs()]
              .reduce((m, v) => v > m ? v : m);
          expect(diff, greaterThan(8),
              reason: 'S5 upper $kind opacity 0.5 must change x=$x $a vs $o');
        }
        // Masked left part of the leg: the mask changes the output.
        if (kind == 'dissolve') {
          expect(_bytesEqual(pu, puf), isFalse,
              reason: 'S5 upper dissolve mask must change output');
        }

        var wb = await _importedStills(root, lib, 's5-bot-$kind', [redClip, blueClip, greenClip], const {});
        final b = _setupBottomTransition(wb, kind);
        exposure(wb, b.bottomRightId);
        wb.edit(SetClipOpacity(b.bottomRightId, 0.5), expectedRevision: wb.current.revision);
        wb = await _attachMaskT(wb, root, lib, 's5-bot-$kind', [b.bottomRightId], halfPng);
        addTearDown(wb.close);
        final pb = await bothSides(wb, root, 's5-bot-$kind', 15);
        // Same bottom-track project without the leg mask, leg opacity 0.5.
        var bn = await _importedStills(root, lib, 's5-botn-$kind', [redClip, blueClip, greenClip], const {});
        final bn2 = _setupBottomTransition(bn, kind);
        exposure(bn, bn2.bottomRightId);
        bn.edit(SetClipOpacity(bn2.bottomRightId, 0.5), expectedRevision: bn.current.revision);
        addTearDown(bn.close);
        final pbn = await bothSides(bn, root, 's5-botn-$kind', 15);
        // The leg mask must change the bottom-track transition output, and the
        // masked half of the edited leg must be black (masked out).
        expect(_bytesEqual(pb, pbn), isFalse,
            reason: 'S5 bottom $kind mask must change output');
        final maskedX = switch (kind) { 'wipe' => 8, 'push' => 120, _ => -1 };
        if (maskedX >= 0) {
          expect(_rgbaAt(pb, _w, maskedX, _h ~/ 2), [0, 0, 0, 255],
              reason: 'S5 bottom $kind masked region black');
          expect(_rgbaAt(pbn, _w, maskedX, _h ~/ 2), isNot([0, 0, 0, 255]),
              reason: 'S5 bottom $kind no-mask region not black');
        } else {
          // dissolve: left part of the right leg is masked -> differs from no mask.
          final a = _rgbaAt(pb, _w, 8, _h ~/ 2);
          final b = _rgbaAt(pbn, _w, 8, _h ~/ 2);
          expect(a, isNot(b), reason: 'S5 bottom dissolve masked x=8 $a vs $b');
        }
      }
    });

    test('S6: opaque still leg + mask + non-identity effect inside dissolve window: both succeed and match', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s6');
      final opaque = encodeG27Png(_w, _h, opaqueRgba(), colorType: 6);
      for (final leg in [0, 1]) {
        final id = 's6-$leg';
        var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'dissolve');
        var ids = _trackClipIds(_videoTracks(w).first);
        if (leg == 0) {
          cropLeft(w, ids[leg]);
        } else {
          scaleHalf(w, ids[leg]);
        }
        w = await _makeStill(w, root, lib, id, ids[leg], opaque);
        ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMaskT(w, root, lib, id, [ids[leg]], halfPng);
        addTearDown(w.close);
        await bothSides(w, root, id, 15);
        await outsideOk(w, root, id);
      }
    });

    test('S7: fail-closed boundaries: transparent still, non-identity mask transform, effect keyframes, mask size mismatch, corrupt mask; G30/G32/G34 regression', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s7');

      // Transparent still + mask + non-identity effect inside dissolve window.
      final transparent = encodeG27Png(_w, _h, halfAlpha(), colorType: 6);
      for (final kind in ['dissolve', 'wipe']) {
        final id = 's7-trans-$kind';
        var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, kind);
        var ids = _trackClipIds(_videoTracks(w).first);
        scaleHalf(w, ids[0]);
        w = await _makeStill(w, root, lib, id, ids[0], transparent);
        ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMaskT(w, root, lib, id, [ids[0]], halfPng);
        addTearDown(w.close);
        final c = await bothCodes(w, root, id, 15);
        // ignore: avoid_print
        print('G37 S7 transparent $kind f15 preview=${c.$1} export=${c.$2}');
        // PEC G43 migration: dissolve now admits the decodable transparent
        // still + identity mask + non-identity effect leg (f15 both sides
        // NO_ERROR, preview == export; out-of-window f2 / f28 succeed and
        // match). Wipe keeps its pre-existing HANDLE_UNAVAILABLE refusal;
        // both sides must fail with the same exact code.
        if (kind == 'dissolve') {
          expect(c.$1, 'NO_ERROR', reason: '$id preview');
          expect(c.$2, 'NO_ERROR', reason: '$id export');
          await bothSides(w, root, '$id-eq15', 15);
          await outsideOk(w, root, id);
        } else {
          const expected = 'HANDLE_UNAVAILABLE';
          expect(c.$1, expected, reason: '$id preview');
          expect(c.$2, expected, reason: '$id export');
        }
      }

      // Non-identity mask transform (+ non-identity effect) inside window ->
      // admitted by PEC G41: frame 15 and outside frames succeed on both sides
      // and preview == export byte-for-byte.
      for (final kind in ['dissolve', 'wipe', 'lumaWipe']) {
        final id = 's7-mt-$kind';
        var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, kind);
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _attachMaskT(w, root, lib, id, [ids[0]], halfPng,
            transform: const [2, 0, 0, 1, 0, 0]);
        addTearDown(w.close);
        for (final f in [15, 2, 28]) {
          await bothSides(w, root, '$id-f$f', f);
        }
      }

      // PEC G48 migration: effect keyframes + static mask on transition leg
      // is now admitted with preview == export parity.
      {
        var w = await _singleTrackTransition(root, lib, 's7-kf', redClip, greenClip, 'dissolve');
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _attachMaskT(w, root, lib, 's7-kf', [ids[0]], halfPng);
        final d = w.current.toJson();
        (d['effects'] as List).cast<Map>().singleWhere((e) => e['type'] == 'crop')['keyframes'] = [
          {
            'id': 'g37-kf1',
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
        w = _open(root, lib, 's7-kf')..openDemo();
        addTearDown(w.close);
        final c = await bothCodes(w, root, 's7-kf', 15);
        expect(c.$1, 'NO_ERROR');
        expect(c.$2, 'NO_ERROR');
        await bothSides(w, root, 's7-kf-parity', 15);
      }

      // Mask size mismatch (64x36) + crop inside window.
      {
        var w = await _singleTrackTransition(root, lib, 's7-size', redClip, greenClip, 'wipe');
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[1]);
        w = await _attachMaskT(w, root, lib, 's7-size', [ids[1]],
            encodePng(64, 36, halfMask(64, 36)));
        addTearDown(w.close);
        // PEC G53 migration: 64x36 mask on transition leg admitted;
        // preview == export.
        final c = await bothCodes(w, root, 's7-size', 15);
        expect(c.$1, 'NO_ERROR');
        expect(c.$2, 'NO_ERROR');
        await bothSides(w, root, 's7-size-parity', 15);
      }

      // Corrupt mask PNG + crop inside window: both sides same code, not success.
      {
        var w = await _singleTrackTransition(root, lib, 's7-corrupt', redClip, greenClip, 'dissolve');
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _attachMaskT(w, root, lib, 's7-corrupt', [ids[0]],
            encodePng(_w, _h, halfMask(), corruptCrc: true));
        addTearDown(w.close);
        final c = await bothCodes(w, root, 's7-corrupt', 15);
        // ignore: avoid_print
        print('G37 S7 corrupt mask f15 preview=${c.$1} export=${c.$2}');
        expect(c.$1, isNot('NO_ERROR'));
        expect(c.$2, c.$1);
      }

      // Regression: G30 dissolve + identity-effect mask, G32 wipe + mask.
      for (final kind in ['dissolve', 'wipe']) {
        var w = await _singleTrackTransition(root, lib, 's7-reg-$kind', redClip, greenClip, kind);
        final ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMaskT(w, root, lib, 's7-reg-$kind', [ids[0]], halfPng);
        addTearDown(w.close);
        await bothSides(w, root, 's7-reg-$kind', 15);
      }
      // Regression: no-mask dissolve.
      final wn = await _singleTrackTransition(root, lib, 's7-nomask', redClip, greenClip, 'dissolve');
      addTearDown(wn.close);
      await bothSides(wn, root, 's7-nomask', 15);
    });

    test('S8: program audio PCM unchanged with/without leg mask + non-identity effect in a transition', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s8');
      Future<Uint8List> pcm(String id, bool masked) async {
        // G34 S9 layout: the audio-bearing clip is the bottom track; the
        // edited transition legs live on the upper track (audio admission
        // refuses crop on an audio clip).
        // Edited upper legs are opaque stills (as in G34 S9), so audio
        // admission does not refuse crop on a video clip carrying audio.
        final stillL = _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6));
        final stillR = _png(encodeG27Png(_w, _h, opaqueRightRgba(), colorType: 6));
        var w = await _importedStills(root, lib, id, [redToneClip, blueClip, greenClip], const {});
        final u = _setupUpperTransition(w, 'dissolve');
        cropLeft(w, u.upperLeftId);
        w = await _makeStill(w, root, lib, id, u.upperLeftId, stillL.bytes);
        w = await _makeStill(w, root, lib, id, u.upperRightId, stillR.bytes);
        final ids = [u.upperLeftId];
        if (masked) {
          w = await _attachMaskT(w, root, lib, id, [ids[0]], halfPng);
        }
        addTearDown(w.close);
        return captureExportProgramPcm(() async {
          await _exportCaptures(w, root, id, [15], includeAudio: true);
        });
      }

      final a = await pcm('s8-nomask', false);
      final b = await pcm('s8-mask', true);
      // ignore: avoid_print
      print('G37 S8 PCM bytes noMask=${a.length} withMask=${b.length}');
      expect(a.length, greaterThan(0));
      expect(_bytesEqual(a, b), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}

