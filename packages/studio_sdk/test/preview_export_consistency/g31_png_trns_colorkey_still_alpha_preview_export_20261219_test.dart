// ignore_for_file: prefer_interpolation_to_compose_strings

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G31: grayscale (colour type 0) and RGB truecolour (colour type 2) still
/// PNGs with a tRNS colour key keep their own alpha in the timeline preview and
/// the real encodeS1 export (preEncoderRgbaDiagnostic): preview == export.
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

List<int> gradientMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) (x * 255) ~/ (w - 1),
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
List<int> gradAlpha([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [40, 200, 90, (x * 255) ~/ (w - 1)]);
List<int> opaqueRgba([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [20, 60, 220, 255]);
List<int> semiAlpha([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [210, 150, 30, 128]);
List<int> gaHalf([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) ...[180, x < w ~/ 2 ? 0 : 255],
];

typedef Still = ({Uint8List bytes, String mime});
Still _png(Uint8List b) => (bytes: b, mime: 'image/png');

Future<File> _ffmpegStill(Directory root, String name, String lavfi, String ext) async {
  final f = File(root.path + '/' + name + '.' + ext);
  final r = await Process.run('ffmpeg', [
    '-v', 'error', '-y', '-f', 'lavfi', '-i', lavfi, '-frames:v', '1', f.path,
  ]);
  expect(r.exitCode, 0, reason: r.stderr.toString());
  return f;
}

Future<File> _toneClip(Directory root, String name, String color) async {
  final f = File(root.path + '/' + name + '.mp4');
  final r = await Process.run('ffmpeg', <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=' + color + ':s=128x72:r=30:d=1',
    '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=1',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-c:a', 'aac', '-ar', '48000', '-ac', '2',
    f.path,
  ]);
  expect(r.exitCode, 0, reason: r.stderr.toString());
  return f;
}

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
      'packagePath': 'originals/' + hash.substring(7),
      'role': 'original',
    });
    (clip['source'] as Map)['streamId'] = null;
  }
  if (background != null) {
    (raw['sequences'] as List).first['backgroundRGBA'] = background;
  }
  final doc = ProjectDocument.fromJson(raw);
  w.close();
  _rewriteStoredSnapshot(root.path + '/db', doc);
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

String _hashOf(Uint8List b) => rawBytesHash(b);


// ---- G28 mask helper (copied from G28 SDK test) ----
Future<StudioWorkspace> _attachMask(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  List<String> clipIds,
  Uint8List png, {
  bool invert = false,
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
    final eid = 'g28-mask-${n++}-${cid.substring(cid.length - 6)}';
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
        'transform': [1, 0, 0, 1, 0, 0],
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



// ---- G29 fixture helpers ---------------------------------------------------

/// Packs palette [indices] (w*h) at [bitDepth] high-bits-first.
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

/// Indexed-colour PNG (colour type 3) at [bitDepth] 1/2/4/8 from [indices].
Uint8List palettePng(
  int w,
  int h,
  List<int> indices, {
  required int bitDepth,
  required List<int> palette,
  List<int>? trns,
  int interlace = 0,
  bool corruptCrc = false,
  bool corruptIdat = false,
}) {
  final packed = packIndices(w, h, bitDepth, indices);
  final rowBytes = (w * bitDepth + 7) ~/ 8;
  final raw = BytesBuilder();
  var prev = List<int>.filled(rowBytes, 0);
  for (var y = 0; y < h; y++) {
    final row = packed.sublist(y * rowBytes, (y + 1) * rowBytes);
    final f = y % 5;
    raw.addByte(f);
    for (var x = 0; x < rowBytes; x++) {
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
  ihdr.add([bitDepth, 3, 0, 0, interlace]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'PLTE', palette);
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

int down16(int v) {
  final r = (v + 128) >> 8;
  return r > 255 ? 255 : r;
}

/// 16-bit big-endian sample bytes from 8-bit values v -> v << 8, which
/// down-converts back to exactly v.
List<int> up16(List<int> eight) => [for (final v in eight) ...[v, 0]];

/// Encoding used when the RED-phase baselines were recorded: v -> (v << 8) | v.
List<int> up16Red(List<int> eight) => [for (final v in eight) ...[v, v]];

List<int> leftIdx(int idxL, int idxR, [int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) x < w ~/ 2 ? idxL : idxR,
];

List<int> topMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) y < h ~/ 2 ? 0 : 255,
];

List<int> whiteMask([int w = _w, int h = _h]) => List<int>.filled(w * h, 255);


// ---- G31 fixture helpers ---------------------------------------------------

/// Packs grayscale [samples] (w*h) at [bitDepth] high-bits-first.
List<int> packGray(int w, int h, int bitDepth, List<int> samples) {
  if (bitDepth >= 8) return List<int>.of(samples);
  final rowBytes = (w * bitDepth + 7) ~/ 8;
  final out = List<int>.filled(rowBytes * h, 0);
  final perByte = 8 ~/ bitDepth;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final slot = x % perByte;
      final shift = 8 - bitDepth * (slot + 1);
      out[y * rowBytes + x ~/ perByte] |=
          (samples[y * w + x] & ((1 << bitDepth) - 1)) << shift;
    }
  }
  return out;
}

List<int> be16(List<int> samples) => [
  for (final v in samples) ...[(v >> 8) & 0xff, v & 0xff],
];

List<int> trnsGray(int key) => [(key >> 8) & 0xff, key & 0xff];
List<int> trnsRgb(int r, int g, int b) => [...trnsGray(r), ...trnsGray(g), ...trnsGray(b)];


/// Generic PNG writer. [rows] are unfiltered scanline bytes. [before] chunks
/// go between IHDR and IDAT, [after] between IDAT and IEND.
Uint8List pngOf(
  int w,
  int h,
  int bitDepth,
  int colorType,
  List<int> rows, {
  required int bpp,
  List<(String, List<int>)> before = const [],
  List<(String, List<int>)> after = const [],
  int interlace = 0,
  String? corruptCrcOf,
  bool corruptIdatData = false,
}) {
  final rowBytes = rows.length ~/ h;
  final raw = BytesBuilder();
  var prev = List<int>.filled(rowBytes, 0);
  for (var y = 0; y < h; y++) {
    final row = rows.sublist(y * rowBytes, (y + 1) * rowBytes);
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
  void chunk(String type, List<int> data, {bool badCrc = false}) {
    _u32(out, data.length);
    final td = [...ascii.encode(type), ...data];
    out.add(td);
    _u32(out, _crc32(td) ^ (badCrc ? 1 : 0));
  }

  out.add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([bitDepth, colorType, 0, 0, interlace]);
  chunk('IHDR', ihdr.toBytes());
  for (final c in before) {
    chunk(c.$1, c.$2, badCrc: corruptCrcOf == c.$1);
  }
  var z = Uint8List.fromList(ZLibCodec().encode(raw.toBytes()));
  if (corruptIdatData) {
    z = Uint8List.fromList(z);
    for (var i = 2; i < z.length - 4; i++) {
      z[i] ^= 0xff;
    }
  }
  chunk('IDAT', z, badCrc: corruptCrcOf == 'IDAT');
  for (final c in after) {
    chunk(c.$1, c.$2, badCrc: corruptCrcOf == c.$1);
  }
  chunk('IEND', const []);
  return out.toBytes();
}

/// Grayscale PNG of colour type 0 at [bitDepth] from raw [samples] (w*h).
Uint8List grayPng(int w, int h, int bitDepth, List<int> samples,
        {int? key,
        List<(String, List<int>)> before = const [],
        List<(String, List<int>)> after = const [],
        int interlace = 0,
        String? corruptCrcOf,
        bool corruptIdatData = false}) =>
    pngOf(w, h, bitDepth, 0,
        bitDepth == 16 ? be16(samples) : packGray(w, h, bitDepth, samples),
        bpp: bitDepth == 16 ? 2 : 1,
        before: [if (key != null) ('tRNS', trnsGray(key)), ...before],
        after: after,
        interlace: interlace,
        corruptCrcOf: corruptCrcOf,
        corruptIdatData: corruptIdatData);

/// RGB PNG of colour type 2 at [bitDepth] from raw [samples] (w*h*3).
Uint8List rgbPng(int w, int h, int bitDepth, List<int> samples,
        {List<int>? key,
        List<(String, List<int>)> before = const [],
        List<(String, List<int>)> after = const [],
        int interlace = 0,
        String? corruptCrcOf,
        bool corruptIdatData = false}) =>
    pngOf(w, h, bitDepth, 2, bitDepth == 16 ? be16(samples) : samples,
        bpp: bitDepth == 16 ? 6 : 3,
        before: [if (key != null) ('tRNS', trnsRgb(key[0], key[1], key[2])), ...before],
        after: after,
        interlace: interlace,
        corruptCrcOf: corruptCrcOf,
        corruptIdatData: corruptIdatData);

int scaleGray(int s, int bd) => s * 255 ~/ ((1 << bd) - 1);

const List<int> _keyRgb = [230, 40, 60];
const List<int> _otherRgb = [20, 180, 90];

List<int> rgbLeftKey([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) ...(x < w ~/ 2 ? _keyRgb : _otherRgb),
];

List<int> grayLeftKey(int key, int other, [int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) x < w ~/ 2 ? key : other,
];


void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File seed, int cw, int ch})> media(String tag) async {
    final root = Directory.systemTemp.createTempSync('g31-' + tag + '-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final seed = await _colorClip(root, 'seed', 'red');
    final probe = await _importedStills(root, lib!, tag + '-probe', [seed], {});
    final canvas = (probe.current.toJson()['sequences'] as List).first['canvas'];
    probe.close();
    return (
      root: root,
      seed: seed,
      cw: canvas['width'] as int,
      ch: canvas['height'] as int,
    );
  }

  Future<StudioWorkspace> still(
    Directory root,
    String id,
    List<File> seeds,
    Map<int, Still> stills, {
    void Function(StudioWorkspace w)? beforeStills,
    List<Object?>? background,
  }) async {
    final w = await _importedStills(root, lib!, id, seeds, stills,
        beforeStills: beforeStills, background: background);
    addTearDown(w.close);
    return w;
  }

  Future<StudioWorkspace> maskedStill(
    Directory root,
    String id,
    List<File> seeds,
    Map<int, Still> stills,
    List<int> mask,
  ) async {
    var w = await _importedStills(root, lib!, id, seeds, stills);
    final cid = _trackClipIds(_videoTracks(w).first).first;
    w = await _attachMask(w, root, lib, id, [cid], encodePng(_w, _h, mask));
    addTearDown(w.close);
    return w;
  }

  // Out-of-subset baseline outputs recorded on 8f251558 before the G31
  // implementation (RED phase); S5 / S6 assert byte equality with these hashes.
  const baseline = <String, String>{
    's5-ffmpeg-rgb': 'sha256:93c11643664e45d5c0698eb690c9162789f01ba58f36b09ba1bc9cd3b9d49603',
    's5-gray1-no-trns': 'sha256:93c6f506c87773d9768e3b36a8f2c3a8c7104e41234553af645bbb761ae97224',
    's5-gray2-no-trns': 'sha256:a860710778596d4518664288d42b4e26e4738049acf7064d02cc5b1ff5bd4c91',
    's5-gray4-no-trns': 'sha256:b048332554c3615e022ff9bb7b86d8647bcb2ded380d6f0d24680dac0784742b',
    's5-gray8-no-trns': 'sha256:2e8b51b57b59b10d9e2212b5ad2556a0b78172f5f2f06b64e9f3a9226718f34f',
    's5-gray16-no-trns': 'sha256:57ba1764c4969b33be632756c7ff48fc8eddaf1f4a042010c6f3346e44a2f65f',
    's5-rgb8-no-trns': 'sha256:c3331d044df37dfed210cf6a4688a5b0c49e331118b3b5a48af0339bd4419058',
    's5-rgb16-no-trns': 'sha256:3085cba852d7b321dfaefc6fa2411c9417634fa6ac5dbdb47526dc1ad4647913',
    's5-gray8-trns-nohit': 'sha256:99a06a167fb9ff1a0b642edbd374abcd860bb7e72c6da24e6ec565b9ca830b9b',
    's5-rgb8-trns-nohit': 'sha256:c3331d044df37dfed210cf6a4688a5b0c49e331118b3b5a48af0339bd4419058',
    's5-g27-rgba': 'sha256:984a17e27c236236ee73d429fc6bd8bb84008974f33e1ed1a3fed45a006b3e52',
    's5-g29-palette': 'sha256:d5a5352603e861347e2ba8b4fcb12b077e4faf0edd7a724c8b478b83e9bea652',
    's6-interlaced-gray': 'sha256:930b19170bc35e0d10d4c2bb23edd43650b0d4055983b9227d79676e019f976e',
    's6-interlaced-rgb': 'sha256:bc709dbd07ec21dc25f6d35afecbac49249ea28bb768bac1686351e19df75ecb',
    's6-odd-gray': 'sha256:ee6c77e9b3e853f1c871db7976f12e1f20094d77ab667819f26efad6973d4167',
    's6-odd-rgb': 'sha256:2724d28b7439f2e0f4afd04f7e46b3bc87792316e32ad4f5887b67521a234862',
    // G33: RGB + tRNS transparent still + non-identity transform2d now
    // preserves self alpha; pre-G33 baseline kept as history only (Plan §3.8).
    's6-transform': 'sha256:51e02d3e6d550f5c6331479221d3a574561f5e90afb32f07c5ebb7686a78a179',

  };

  void expectBaseline(String key, Uint8List bytes) {
    final h = baseline[key];
    if (h == null || h.isEmpty) {
      // ignore: avoid_print
      print('BASELINE ' + key + ' ' + _hashOf(bytes));
      return;
    }
    expect(_hashOf(bytes), h, reason: key + ' differs from baseline');
  }

  Future<Uint8List> bothSides(StudioWorkspace w, Directory root, String key) async {
    final pre = await _preview(w, 1);
    final exp = (await _exportCaptures(w, root, key, [1]))[1]!;
    expect(_bytesEqual(pre, exp), isTrue, reason: key + ' preview != export');
    return pre;
  }

  /// Records the outcome of [w] (error code or output hash) for baseline use.
  Future<void> checkBaselineOrCode(StudioWorkspace w, Directory root, String key) async {
    final pc = await _codeOf(() => _preview(w, 1));
    if (pc != 'NO_ERROR') {
      final ec = await _codeOf(() => _exportCaptures(w, root, key, [1]));
      // ignore: avoid_print
      print(key + ' preview=' + pc + ' export=' + ec);
      expect(ec, pc, reason: key + ': both sides same outcome');
      expectBaseline(key + '-code', Uint8List.fromList(utf8.encode(pc)));
      return;
    }
    final pre = await bothSides(w, root, key);
    // ignore: avoid_print
    print(key + ' px=' + _rgbaAt(pre, _w, 4, 4).toString() + ' ' + _hashOf(pre));
    expectBaseline(key, pre);
  }

  group('PEC G31 colour type 0 / 2 + tRNS colour-key still alpha', () {
    test('canvas equals fixture size', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('probe');
      expect(m.cw, _w);
      expect(m.ch, _h);
    });

    test('S1: single track black, 8-bit RGB + tRNS (left hits key, right misses): preview == export; left [0,0,0,255], right original RGB', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await still(m.root, 'g31-s1', [m.seed], {
        0: _png(rgbPng(_w, _h, 8, rgbLeftKey(), key: _keyRgb)),
      });
      final pre = await bothSides(w, m.root, 's1-out');
      // ignore: avoid_print
      print('S1 left=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' right=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 2).toString());
      for (var y = 0; y < m.ch; y += 7) {
        for (var x = 0; x < m.cw ~/ 2; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'keyed left');
        }
        for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [..._otherRgb, 255], reason: 'opaque right');
        }
      }
    });

    test('S2: single track + G15 non-black background, 8-bit gray + tRNS and 4-bit gray + non-zero key tRNS: preview == export; hit == background, miss == gray', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final cases = <String, ({Uint8List png, int other8})>{
        'gray8': (png: grayPng(_w, _h, 8, grayLeftKey(90, 200), key: 90), other8: 200),
        'gray4': (png: grayPng(_w, _h, 4, grayLeftKey(7, 12), key: 7), other8: scaleGray(12, 4)),
      };
      for (final e in cases.entries) {
        final w = await still(m.root, 'g31-s2-' + e.key, [m.seed], {0: _png(e.value.png)},
            background: [0, 0, 1, 1]);
        final pre = await bothSides(w, m.root, 's2-' + e.key);
        // ignore: avoid_print
        print('S2 ' + e.key + ' left=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' right=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 2).toString());
        for (var y = 0; y < m.ch; y += 9) {
          for (var x = 0; x < m.cw ~/ 2; x += 5) {
            final p = _rgbaAt(pre, m.cw, x, y);
            expect(p[2], greaterThan(200), reason: e.key + ' keyed -> blue background');
            expect(p[0], lessThan(40), reason: e.key + ' keyed -> background');
          }
          for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
            final p = _rgbaAt(pre, m.cw, x, y);
            for (var ch = 0; ch < 3; ch++) {
              expect((p[ch] - e.value.other8).abs(), lessThanOrEqualTo(2), reason: e.key + ' opaque gray');
            }
          }
        }
      }
    });

    test('S3: multi-track PiP: upper 1-bit / 2-bit gray, 16-bit gray, 16-bit RGB + tRNS over lower video; keyed area shows lower; 16-bit raw-different but down-converted-equal pixels stay opaque', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final green = await _colorClip(m.root, 'green', 'lime');
      final ref = await still(m.root, 'g31-s3-ref', [green], {});
      final refPre = await _preview(ref, 1);
      // 16-bit gray: left raw 0x1234 (key), right raw 0x1235 (down-converts to same 18).
      // 16-bit RGB: left raw key, right raw differs by 1 in R only.
      const g16 = [0x1234, 0x5678, 0x9abc];
      final cases = <String, ({Uint8List png, List<int> opaque})>{
        'gray1': (png: grayPng(_w, _h, 1, grayLeftKey(0, 1), key: 0), opaque: [255, 255, 255]),
        'gray2': (png: grayPng(_w, _h, 2, grayLeftKey(1, 3), key: 1), opaque: [255, 255, 255]),
        'gray16': (png: grayPng(_w, _h, 16, grayLeftKey(0x1234, 0x1235), key: 0x1234), opaque: [down16(0x1235), down16(0x1235), down16(0x1235)]),
        'rgb16': (png: rgbPng(_w, _h, 16, [
          for (var y = 0; y < _h; y++)
            for (var x = 0; x < _w; x++) ...(x < _w ~/ 2 ? g16 : [0x1235, 0x5678, 0x9abc]),
        ], key: g16), opaque: [down16(0x1235), down16(0x5678), down16(0x9abc)]),
      };
      for (final e in cases.entries) {
        final w = await still(m.root, 'g31-s3-' + e.key, [green, m.seed], {1: _png(e.value.png)},
            beforeStills: _setupPiP);
        final pre = await bothSides(w, m.root, 's3-' + e.key);
        // ignore: avoid_print
        print('S3 ' + e.key + ' left=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' ref=' + _rgbaAt(refPre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' right=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 2).toString());
        for (var y = 0; y < m.ch; y += 7) {
          for (var x = 0; x < m.cw ~/ 2; x += 5) {
            expect(_rgbaAt(pre, m.cw, x, y), _rgbaAt(refPre, m.cw, x, y), reason: e.key + ' lower shows');
          }
          for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
            final p = _rgbaAt(pre, m.cw, x, y);
            for (var ch = 0; ch < 3; ch++) {
              expect((p[ch] - e.value.opaque[ch]).abs(), lessThanOrEqualTo(2), reason: e.key + ' upper opaque');
            }
          }
        }
      }
    });

    test('S4: G26 combination: 8-bit RGB + tRNS still + top-0 / bottom-255 mask: preview == export; keyed and mask-0 areas black; all-255 mask == unmasked', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final s = _png(rgbPng(_w, _h, 8, rgbLeftKey(), key: _keyRgb));
      final un = await still(m.root, 'g31-s4-un', [m.seed], {0: s});
      final unPre = await bothSides(un, m.root, 's4-un');
      final wm = await maskedStill(m.root, 'g31-s4-top', [m.seed], {0: s}, topMask());
      final pm = await bothSides(wm, m.root, 's4-top');
      // ignore: avoid_print
      print('S4 TL=' + _rgbaAt(pm, m.cw, m.cw ~/ 4, m.ch ~/ 4).toString() + ' TR=' + _rgbaAt(pm, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 4).toString() + ' BR=' + _rgbaAt(pm, m.cw, 3 * m.cw ~/ 4, 3 * m.ch ~/ 4).toString());
      for (var y = 0; y < m.ch; y += 3) {
        for (var x = 0; x < m.cw ~/ 2; x += 5) {
          expect(_rgbaAt(pm, m.cw, x, y), [0, 0, 0, 255], reason: 'keyed left');
        }
        for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
          if (y < m.ch ~/ 2) {
            expect(_rgbaAt(pm, m.cw, x, y), [0, 0, 0, 255], reason: 'mask 0 top-right');
          } else {
            expect(_rgbaAt(pm, m.cw, x, y), _rgbaAt(unPre, m.cw, x, y), reason: 'bottom-right == unmasked');
          }
        }
      }
      expect(_rgbaAt(unPre, m.cw, 3 * m.cw ~/ 4, 3 * m.ch ~/ 4), [..._otherRgb, 255]);
      final ww = await maskedStill(m.root, 'g31-s4-white', [m.seed], {0: s}, whiteMask());
      final pw = await bothSides(ww, m.root, 's4-white');
      final unExp = (await _exportCaptures(un, m.root, 's4-un2', [1]))[1]!;
      final wExp = (await _exportCaptures(ww, m.root, 's4-white2', [1]))[1]!;
      expect(_bytesEqual(pw, unPre), isTrue, reason: 'all-255 mask preview != unmasked');
      expect(_bytesEqual(wExp, unExp), isTrue, reason: 'all-255 mask export != unmasked');
    });

    test('S5: opaque baseline regression: colour type 0 / 2 without tRNS (all legal bit depths, ffmpeg RGB PNG), tRNS with no hit, G27 transparent RGBA, G29 palette + tRNS', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final rgb = await _ffmpegStill(m.root, 'rgb', 'color=c=white:s=128x72:d=1', 'png');
      final cases = <String, Still>{
        'ffmpeg-rgb': (bytes: rgb.readAsBytesSync(), mime: 'image/png'),
        for (final bd in [1, 2, 4, 8, 16])
          'gray' + bd.toString() + '-no-trns': _png(grayPng(_w, _h, bd, grayLeftKey(1, 2))),
        'rgb8-no-trns': _png(rgbPng(_w, _h, 8, rgbLeftKey())),
        'rgb16-no-trns': _png(rgbPng(_w, _h, 16, [for (final v in rgbLeftKey()) (v << 8) | v])),
        'gray8-trns-nohit': _png(grayPng(_w, _h, 8, [for (var i = 0; i < _w * _h; i++) 90], key: 0)),
        'rgb8-trns-nohit': _png(rgbPng(_w, _h, 8, rgbLeftKey(), key: [1, 2, 3])),
        'g27-rgba': _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6)),
        'g29-palette': _png(palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: [230, 40, 60, 20, 180, 90], trns: [0, 255])),
      };
      var i = 0;
      for (final e in cases.entries) {
        final w = await still(m.root, 'g31-s5-' + (i++).toString(), [m.seed], {0: e.value});
        await checkBaselineOrCode(w, m.root, 's5-' + e.key);
      }
    });

    test('S6: out-of-subset byte-identical to RED baseline; in-subset corrupt fails closed on both sides with the same code', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final rgbT = rgbPng(_w, _h, 8, rgbLeftKey(), key: _keyRgb);
      final cases = <String, Still>{
        'interlaced-gray': _png(grayPng(_w, _h, 8, grayLeftKey(90, 200), key: 90, interlace: 1)),
        'interlaced-rgb': _png(rgbPng(_w, _h, 8, rgbLeftKey(), key: _keyRgb, interlace: 1)),
        'odd-gray': _png(grayPng(65, 37, 8, grayLeftKey(90, 200, 65, 37), key: 90)),
        'odd-rgb': _png(rgbPng(65, 37, 8, rgbLeftKey(65, 37), key: _keyRgb)),
      };
      var i = 0;
      for (final e in cases.entries) {
        final w = await still(m.root, 'g31-s6-' + (i++).toString(), [m.seed], {0: e.value});
        await checkBaselineOrCode(w, m.root, 's6-' + e.key);
      }
      final wt = await still(m.root, 'g31-s6-tf', [m.seed], {0: _png(rgbT)}, beforeStills: (w) {
        final ct = _trackClipIds(_videoTracks(w).first).first;
        w.edit(SetClipTransform(ct, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision);
      });
      // G33 migration (Plan §3.8): RGB + tRNS left half hits colour key
      // (transparent), right half opaque _otherRgb [20, 180, 90] with scale 0.5.
      final pt = await bothSides(wt, m.root, 's6-transform');
      final ty = m.ch ~/ 2;
      expect(_rgbaAt(pt, m.cw, 4, ty), [0, 0, 0, 255]);
      expect(_rgbaAt(pt, m.cw, m.cw - 4, ty), [0, 0, 0, 255]);
      for (final x in [36, 48, 58]) {
        expect(_rgbaAt(pt, m.cw, x, ty), [0, 0, 0, 255]);
      }
      for (final x in [68, 80, 92]) {
        final px = _rgbaAt(pt, m.cw, x, ty);
        expect(px[3], 255);
        expect((px[0] - _otherRgb[0]).abs(), lessThanOrEqualTo(1));
        expect((px[1] - _otherRgb[1]).abs(), lessThanOrEqualTo(1));
        expect((px[2] - _otherRgb[2]).abs(), lessThanOrEqualTo(1));
      }

      final corrupt = <String, Uint8List>{
        'rgb-trns-len5': rgbPng(_w, _h, 8, rgbLeftKey(), before: [('tRNS', [0, 230, 0, 40, 0])]),
        'gray-trns-len3': grayPng(_w, _h, 8, grayLeftKey(90, 200), before: [('tRNS', [0, 90, 0])]),
        'rgb-trns-after-idat': rgbPng(_w, _h, 8, rgbLeftKey(), after: [('tRNS', trnsRgb(230, 40, 60))]),
        'gray-dup-trns': grayPng(_w, _h, 8, grayLeftKey(90, 200), key: 90, before: [('tRNS', [0, 90])]),
        'rgb-trns-crc': rgbPng(_w, _h, 8, rgbLeftKey(), key: _keyRgb, corruptCrcOf: 'tRNS'),
        'rgb-idat-crc': rgbPng(_w, _h, 8, rgbLeftKey(), key: _keyRgb, corruptCrcOf: 'IDAT'),
        'gray-idat-corrupt': grayPng(_w, _h, 8, grayLeftKey(90, 200), key: 90, corruptIdatData: true),
      };
      var j = 0;
      for (final e in corrupt.entries) {
        final w = await still(m.root, 'g31-s6-bad-' + (j++).toString(), [m.seed], {0: _png(e.value)});
        final pc = await _codeOf(() => _preview(w, 1));
        final ec = await _codeOf(() => _exportCaptures(w, m.root, 's6-bad-' + e.key, [1]));
        // ignore: avoid_print
        print('S6 corrupt ' + e.key + ' preview=' + pc + ' export=' + ec);
        expect(pc, isNot('NO_ERROR'), reason: e.key + ' preview must fail closed');
        expect(ec, isNot('NO_ERROR'), reason: e.key + ' export must fail closed');
        expect(ec, pc, reason: e.key + ' preview/export error codes differ');
      }
    });

    test('S7: program audio PCM unchanged with/without colour type 0 / 2 + tRNS transparent still', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final tone = await _toneClip(m.root, 'tone', 'blue');
      final wNo = await still(m.root, 'g31-s7-no', [tone, m.seed],
          {1: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
          beforeStills: _setupPiP);
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(wNo, m.root, 's7-no', [1], includeAudio: true);
      });
      expect(pcmNo.length, greaterThan(0));
      final variants = <String, Still>{
        'rgb8': _png(rgbPng(_w, _h, 8, rgbLeftKey(), key: _keyRgb)),
        'gray4': _png(grayPng(_w, _h, 4, grayLeftKey(7, 12), key: 7)),
      };
      for (final e in variants.entries) {
        final wA = await still(m.root, 'g31-s7-' + e.key, [tone, m.seed], {1: e.value},
            beforeStills: _setupPiP);
        final pcmA = await captureExportProgramPcm(() async {
          await _exportCaptures(wA, m.root, 's7-' + e.key, [1], includeAudio: true);
        });
        // ignore: avoid_print
        print('S7 ' + e.key + ' pcm bytes no=' + pcmNo.length.toString() + ' with=' + pcmA.length.toString());
        expect(_bytesEqual(pcmNo, pcmA), isTrue, reason: e.key + ' program audio PCM unchanged');
      }
    });
  });
}

