// ignore_for_file: prefer_interpolation_to_compose_strings

import 'dart:math' as math;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G26: clip-owned 'mask' effect (8-bit grayscale non-interlaced PNG
/// coverage, identity mask transform) preview == real encodeS1 export
/// (preEncoderRgbaDiagnostic) inside the bounded subset.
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


double _dec(int v) {
  final e = v / 255.0;
  return e < 0.081 ? e / 4.5 : math.pow((e + 0.099) / 1.099, 1 / 0.45).toDouble();
}

int _enc(double l) {
  final c = l < 0 ? 0.0 : (l > 1 ? 1.0 : l);
  final v = c < 0.018 ? 4.5 * c : 1.099 * math.pow(c, 0.45).toDouble() - 0.099;
  return (v * 255.0).round().clamp(0, 255);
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

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File seed, int cw, int ch})> media(String tag) async {
    final root = Directory.systemTemp.createTempSync('g29-' + tag + '-');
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
    List<int> mask, {
    bool upper = false,
    void Function(StudioWorkspace w)? beforeStills,
  }) async {
    var w = await _importedStills(root, lib!, id, seeds, stills,
        beforeStills: beforeStills);
    final tracks = _videoTracks(w);
    final track = upper ? tracks.last : tracks.first;
    final cid = _trackClipIds(track).first;
    w = await _attachMask(w, root, lib, id, [cid], encodePng(_w, _h, mask));
    addTearDown(w.close);
    return w;
  }

  // Out-of-subset baseline outputs recorded on ac3a0541 before the G29
  // implementation (RED phase); S6 asserts byte equality with these hashes.
  const baseline = <String, String>{
    's5-g27-rgba': 'sha256:984a17e27c236236ee73d429fc6bd8bb84008974f33e1ed1a3fed45a006b3e52',
    's5-g27-ga': 'sha256:7287a2dd3106e5449dd84435acffb13bf074cde2175199182aaf29fe20c29946',
    's5-rgb': 'sha256:93c11643664e45d5c0698eb690c9162789f01ba58f36b09ba1bc9cd3b9d49603',
    's5-opaque-rgba': 'sha256:b23fd9582e1917d1413bde518659e35281f66baeb125778f46f71c9ff7834a10',
    's5-palette-no-trns': 'sha256:71240e4ede79c9322c0f37f134021dd0486345d6e461f9c44b9172363ffb2da6',
    's5-palette-trns-opaque': 'sha256:71240e4ede79c9322c0f37f134021dd0486345d6e461f9c44b9172363ffb2da6',
    's5-png16-opaque': 'sha256:1f9318df15cdf7db5c4d415c2a03b81c252719caf9217f4771d6b75e287f7371',
    's5-g28': 'sha256:b9325249c313006a48bb4119a4ee987cb5e79d16c02b134e0df10bacd3f95178',
    's6-webp-code': 'sha256:a9623db99d57e15184483552be49d3d85c20526cf9bb42794187428e10298883',
    's6-interlaced-palette': 'sha256:55a606966f1b4df58f7a05422f7a6ebad5cb85cf543baec018e0f24725c88db7',
    's6-interlaced-16': 'sha256:c1ce0a2441042118ab547b53450001a2ac7cb30673e6752051e7fdc15cfef6d4',
    's6-odd-palette': 'sha256:71240e4ede79c9322c0f37f134021dd0486345d6e461f9c44b9172363ffb2da6',
    's6-odd-16': 'sha256:390585ed15102a7574659ee0c033693aa48aed8cd0b16a87ddca671e867ed925',
    's6-gray-trns': 'sha256:99a06a167fb9ff1a0b642edbd374abcd860bb7e72c6da24e6ec565b9ca830b9b',
    's6-rgb-trns': 'sha256:79af23edc0e2801de87cf630fa3ce24afecf44ff59663c3a3546c7d1121a5319',
    // G31: since G31 this format's colour key takes effect; constant kept as history only.
    // G33: palette + tRNS transparent still + non-identity transform2d now
    // preserves self alpha; pre-G33 baseline kept as history only (Plan §3.8).
    's6-transform': 'sha256:9a5625260f9086ebd94be56ff17af1f850546981180b742b3c0429ea4d4973c1',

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

  Future<Uint8List> bothSides(
    StudioWorkspace w,
    Directory root,
    String key,
  ) async {
    final pre = await _preview(w, 1);
    final exp = (await _exportCaptures(w, root, key, [1]))[1]!;
    expect(_bytesEqual(pre, exp), isTrue, reason: key + ' preview != export');
    return pre;
  }

  const pal2 = <int>[230, 40, 60, 230, 40, 60];

  group('PEC G29 palette+tRNS / 16-bit still alpha', () {
    test('canvas equals fixture size', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('probe');
      expect(m.cw, _w);
      expect(m.ch, _h);
    });

    test('S1: single track black, 8-bit palette + tRNS (left transparent, right opaque): preview == export; left black, right PLTE colour', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await still(m.root, 'g29-s1', [m.seed], {
        0: _png(palettePng(_w, _h, leftIdx(0, 1),
            bitDepth: 8, palette: pal2, trns: [0, 255])),
      });
      final pre = await bothSides(w, m.root, 's1-out');
      // ignore: avoid_print
      print('S1 left=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' right=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 2).toString());
      for (var y = 0; y < m.ch; y += 7) {
        for (var x = 0; x < m.cw ~/ 2; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'transparent left');
        }
        for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [230, 40, 60, 255], reason: 'opaque right');
        }
      }
    });

    test('S2: single track + G15 non-black background, 4-bit palette + tRNS with alpha 128 index: preview == export; A=0 -> bg; semi == hand calc', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      // thirds: index 0 (alpha 0) | index 1 (alpha 128) | index 2 (alpha 255)
      final idx = [
        for (var y = 0; y < _h; y++)
          for (var x = 0; x < _w; x++) x < _w ~/ 3 ? 0 : (x < 2 * _w ~/ 3 ? 1 : 2),
      ];
      final w = await still(m.root, 'g29-s2', [m.seed], {
        0: _png(palettePng(_w, _h, idx,
            bitDepth: 4,
            palette: [40, 200, 90, 40, 200, 90, 40, 200, 90],
            trns: [0, 128, 255])),
      }, background: [0, 0, 1, 1]);
      final pre = await bothSides(w, m.root, 's2-out');
      // ignore: avoid_print
      print('S2 x4=' + _rgbaAt(pre, m.cw, 4, 10).toString() + ' x64=' + _rgbaAt(pre, m.cw, 64, 10).toString() + ' x120=' + _rgbaAt(pre, m.cw, 120, 10).toString());
      const src = [40, 200, 90];
      const bg = [0, 0, 255];
      for (var y = 0; y < m.ch; y += 9) {
        for (var x = 0; x < m.cw; x += 3) {
          final p = _rgbaAt(pre, m.cw, x, y);
          if (x < m.cw ~/ 3) {
            expect(p[2], greaterThan(200), reason: 'bg blue');
            expect(p[0], lessThan(40));
          } else if (x >= 2 * m.cw ~/ 3) {
            expect(p.sublist(0, 3), src, reason: 'opaque');
          } else {
            const a = 128 / 255;
            for (var ch = 0; ch < 3; ch++) {
              final e = _enc(_dec(src[ch]) * a + _dec(bg[ch]) * (1 - a));
              expect((p[ch] - e).abs(), lessThanOrEqualTo(1), reason: 'semi ch');
            }
          }
        }
      }
    });

    test('S3: multi-track: upper 1-bit and 2-bit palette + tRNS still over lower video; transparent area shows lower', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final green = await _colorClip(m.root, 'green', 'lime');
      final ref = await still(m.root, 'g29-s3-ref', [green], {});
      final refPre = await _preview(ref, 1);
      for (final bd in [1, 2]) {
        final w = await still(m.root, 'g29-s3-' + bd.toString(), [green, m.seed], {
          1: _png(palettePng(_w, _h, leftIdx(0, 1),
              bitDepth: bd, palette: pal2, trns: [0, 255])),
        }, beforeStills: _setupPiP);
        final pre = await bothSides(w, m.root, 's3-out-' + bd.toString());
        // ignore: avoid_print
        print('S3 bd=' + bd.toString() + ' left=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' ref=' + _rgbaAt(refPre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' right=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 2).toString());
        for (var y = 0; y < m.ch; y += 7) {
          for (var x = 0; x < m.cw ~/ 2; x += 5) {
            expect(_rgbaAt(pre, m.cw, x, y), _rgbaAt(refPre, m.cw, x, y), reason: 'lower shows');
          }
          for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
            expect(_rgbaAt(pre, m.cw, x, y).sublist(0, 3), [230, 40, 60], reason: 'upper opaque');
          }
        }
      }
    });

    test('S4: 16-bit RGBA gradient alpha, black and G15 background: preview == export; equals G27 8-bit equivalent; opacity 0.5 once', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final p16 = _png(encodeG27Png(_w, _h, up16(gradAlpha()), colorType: 6, bitDepth: 16));
      final p8 = _png(encodeG27Png(_w, _h, gradAlpha(), colorType: 6));
      final w = await still(m.root, 'g29-s4', [m.seed], {0: p16});
      final ref = await still(m.root, 'g29-s4-ref', [m.seed], {0: p8});
      final pre = await bothSides(w, m.root, 's4-out');
      final refPre = await bothSides(ref, m.root, 's4-ref');
      // ignore: avoid_print
      print('S4 black x0=' + _rgbaAt(pre, m.cw, 0, 10).toString() + ' x64=' + _rgbaAt(pre, m.cw, 64, 10).toString());
      expect(_bytesEqual(pre, refPre), isTrue, reason: '16-bit != down-converted 8-bit G27');
      expect(_rgbaAt(pre, m.cw, 0, 10), [0, 0, 0, 255]);

      final wb = await still(m.root, 'g29-s4-bg', [m.seed], {0: p16}, background: [0, 0, 1, 1]);
      final rb = await still(m.root, 'g29-s4-bgref', [m.seed], {0: p8}, background: [0, 0, 1, 1]);
      final preB = await bothSides(wb, m.root, 's4-bg');
      final refB = await bothSides(rb, m.root, 's4-bgref');
      // ignore: avoid_print
      print('S4 bg x0=' + _rgbaAt(preB, m.cw, 0, 10).toString() + ' x64=' + _rgbaAt(preB, m.cw, 64, 10).toString());
      expect(_bytesEqual(preB, refB), isTrue, reason: '16-bit bg != 8-bit G27');
      expect(_rgbaAt(preB, m.cw, 0, 10)[2], greaterThan(200));

      void half(StudioWorkspace w) {
        final cid = _trackClipIds(_videoTracks(w).first).first;
        w.edit(SetClipOpacity(cid, 0.5), expectedRevision: w.current.revision);
      }
      final wo = await still(m.root, 'g29-s4-op', [m.seed], {0: p16}, beforeStills: half);
      final ro = await still(m.root, 'g29-s4-opref', [m.seed], {0: p8}, beforeStills: half);
      final preO = await bothSides(wo, m.root, 's4-op');
      final refO = await bothSides(ro, m.root, 's4-opref');
      expect(_bytesEqual(preO, refO), isTrue, reason: '16-bit opacity != 8-bit G27');
      // Hand calc at x = w-1 (alpha 255): opacity 0.5 applied once.
      final po = _rgbaAt(preO, m.cw, m.cw - 1, 10);
      for (var ch = 0; ch < 3; ch++) {
        final e = _enc(_dec([40, 200, 90][ch]) * 0.5);
        expect((po[ch] - e).abs(), lessThanOrEqualTo(1), reason: 'opacity once');
      }
    });

    test('S5: regression: 8-bit G27 RGBA/GA, ffmpeg RGB PNG, opaque RGBA, opaque palette (no tRNS / all-255 tRNS), 16-bit opaque, G28 masked transparent still', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final rgb = await _ffmpegStill(m.root, 'rgb', 'color=c=white:s=128x72:d=1', 'png');
      final cases = <String, Still>{
        'g27-rgba': _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6)),
        'g27-ga': _png(encodeG27Png(_w, _h, gaHalf(), colorType: 4)),
        'rgb': (bytes: rgb.readAsBytesSync(), mime: 'image/png'),
        'opaque-rgba': _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6)),
        'palette-no-trns': _png(palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: pal2)),
        'palette-trns-opaque': _png(palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: pal2, trns: [255, 255])),
        'png16-opaque': _png(encodeG27Png(_w, _h, up16Red(opaqueRgba()), colorType: 6, bitDepth: 16)),
      };
      final outs = <String, Uint8List>{};
      var i = 0;
      for (final e in cases.entries) {
        final w = await still(m.root, 'g29-s5-' + (i++).toString(), [m.seed], {0: e.value});
        final pre = await bothSides(w, m.root, 's5-' + e.key);
        outs[e.key] = pre;
        // ignore: avoid_print
        print('S5 ' + e.key + ' px=' + _rgbaAt(pre, m.cw, 4, 4).toString() + ' ' + _hashOf(pre));
        expectBaseline('s5-' + e.key, pre);
      }
      // G27 transparent still keeps its own alpha (left black).
      expect(_rgbaAt(outs['g27-rgba']!, m.cw, 4, 4), [0, 0, 0, 255]);
      // Opaque palette stills stay on the native path: identical to each other.
      expect(_bytesEqual(outs['palette-no-trns']!, outs['palette-trns-opaque']!), isTrue);
      // G28: transparent 8-bit RGBA still + top mask unchanged.
      final wg = await maskedStill(m.root, 'g29-s5-g28', [m.seed],
          {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))}, topMask());
      final pg = await bothSides(wg, m.root, 's5-g28');
      // ignore: avoid_print
      print('S5 g28 ' + _hashOf(pg));
      expectBaseline('s5-g28', pg);
    });

    test('S6: out-of-subset byte-identical to baseline; in-subset corrupt fails closed on both sides with the same code', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final webp = await _ffmpegStill(m.root, 'wa', 'color=c=red@0.0:s=128x72:d=1,format=rgba', 'webp');
      final cases = <String, Still>{
        'webp': (bytes: webp.readAsBytesSync(), mime: 'image/webp'),
        'interlaced-palette': _png(palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: pal2, trns: [0, 255], interlace: 1)),
        'interlaced-16': _png(encodeG27Png(_w, _h, up16Red(halfAlpha()), colorType: 6, bitDepth: 16, interlace: 1)),
        'odd-palette': _png(palettePng(65, 37, leftIdx(0, 1, 65, 37), bitDepth: 8, palette: pal2, trns: [0, 255])),
        'odd-16': _png(encodeG27Png(65, 37, up16Red(halfAlpha(65, 37)), colorType: 6, bitDepth: 16)),
        'gray-trns': _png(encodeG27Png(_w, _h, [for (var i = 0; i < _w * _h; i++) 90], colorType: 0, trns: [0, 0])),
        'rgb-trns': _png(encodeG27Png(_w, _h, [for (var i = 0; i < _w * _h; i++) ...[230, 40, 60]], colorType: 2, trns: [0, 230, 0, 40, 0, 60])),
      };
      var i = 0;
      for (final e in cases.entries) {
        final w = await still(m.root, 'g29-s6-' + (i++).toString(), [m.seed], {0: e.value});
        final pc = await _codeOf(() => _preview(w, 1));
        if (pc != 'NO_ERROR') {
          final ec = await _codeOf(() => _exportCaptures(w, m.root, 's6-' + e.key, [1]));
          // ignore: avoid_print
          print('S6 ' + e.key + ' preview=' + pc + ' export=' + ec);
          expect(ec, pc, reason: e.key + ': both sides same outcome');
          expectBaseline('s6-' + e.key + '-code', Uint8List.fromList(utf8.encode(pc)));
          continue;
        }
        final pre = await bothSides(w, m.root, 's6-' + e.key);
        // ignore: avoid_print
        print('S6 ' + e.key + ' px=' + _rgbaAt(pre, m.cw, 4, 4).toString() + ' ' + _hashOf(pre));
        if (e.key == 'rgb-trns') {
          // G31 migration (G31 plan §3.8, 4/4 confirmed): every pixel hits the
          // colour key, so the single-track black-background output is all black.
          for (var y = 0; y < m.ch; y++) {
            for (var x = 0; x < m.cw; x++) {
              expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'rgb-trns all black');
            }
          }
          continue;
        }
        // 'gray-trns': G31 migration (G31 plan §3.8) - in the subset since G31,
        // but no pixel hits the colour key, hasTransparency == false, native
        // frame kept, output equals the baseline.
        expectBaseline('s6-' + e.key, pre);
      }
      // Palette + tRNS still with non-identity transform2d: stays on the old path.
      final wt = await still(m.root, 'g29-s6-tf', [m.seed], {
        0: _png(palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: pal2, trns: [0, 255])),
      }, beforeStills: (w) {
        final ct = _trackClipIds(_videoTracks(w).first).first;
        w.edit(SetClipTransform(ct, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision);
      });
      final tfCode = await _codeOf(() => _preview(wt, 1));
      if (tfCode == 'NO_ERROR') {
        final pt = await bothSides(wt, m.root, 's6-tf');
        // ignore: avoid_print
        print('S6 transform px=' + _rgbaAt(pt, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' ' + _hashOf(pt));
        // G33 migration (Plan §3.8): palette + tRNS left idx 0 transparent,
        // right idx 1 opaque [230, 40, 60] with scale 0.5 preserves alpha.
        final y = m.ch ~/ 2;
        expect(_rgbaAt(pt, m.cw, 4, y), [0, 0, 0, 255]);
        expect(_rgbaAt(pt, m.cw, m.cw - 4, y), [0, 0, 0, 255]);
        for (final x in [36, 48, 58]) {
          expect(_rgbaAt(pt, m.cw, x, y), [0, 0, 0, 255]);
        }
        for (final x in [68, 80, 92]) {
          final px = _rgbaAt(pt, m.cw, x, y);
          expect(px[3], 255);
          expect((px[0] - 230).abs(), lessThanOrEqualTo(1));
          expect((px[1] - 40).abs(), lessThanOrEqualTo(1));
          expect((px[2] - 60).abs(), lessThanOrEqualTo(1));
        }
      } else {
        final ec = await _codeOf(() => _exportCaptures(wt, m.root, 's6-tf', [1]));
        // ignore: avoid_print
        print('S6 transform preview=' + tfCode + ' export=' + ec);
        expect(ec, tfCode);
        expectBaseline('s6-transform-code', Uint8List.fromList(utf8.encode(tfCode)));
      }

      // In-subset corrupt inputs: both sides fail closed with the same code.
      final idxBad = leftIdx(0, 3); // index 3 outside a 2-entry palette
      final corrupt = <String, Uint8List>{
        'palette-index-oob': palettePng(_w, _h, idxBad, bitDepth: 8, palette: pal2, trns: [0, 255]),
        'palette-trns-too-long': palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: pal2, trns: [0, 255, 255]),
        'palette-crc': palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: pal2, trns: [0, 255], corruptCrc: true),
        'palette-idat': palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: pal2, trns: [0, 255], corruptIdat: true),
        'png16-crc': encodeG27Png(_w, _h, up16(halfAlpha()), colorType: 6, bitDepth: 16, corruptCrc: true),
        'png16-idat': encodeG27Png(_w, _h, up16(halfAlpha()), colorType: 6, bitDepth: 16, corruptIdat: true),
        'ga16-crc': encodeG27Png(_w, _h, up16(gaHalf()), colorType: 4, bitDepth: 16, corruptCrc: true),
      };
      var j = 0;
      for (final e in corrupt.entries) {
        final w = await still(m.root, 'g29-s6-bad-' + (j++).toString(), [m.seed], {0: _png(e.value)});
        final pc = await _codeOf(() => _preview(w, 1));
        final ec = await _codeOf(() => _exportCaptures(w, m.root, 's6-bad-' + e.key, [1]));
        // ignore: avoid_print
        print('S6 corrupt ' + e.key + ' preview=' + pc + ' export=' + ec);
        expect(pc, isNot('NO_ERROR'), reason: e.key + ' preview must fail closed');
        expect(ec, isNot('NO_ERROR'), reason: e.key + ' export must fail closed');
        expect(ec, pc, reason: e.key + ' preview/export error codes differ');
      }
    });

    test('S7: 16-bit GA; palette + tRNS + G26 mask; 16-bit RGBA + G26 mask; all-255 mask == unmasked', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final ga = await still(m.root, 'g29-s7-ga', [m.seed],
          {0: _png(encodeG27Png(_w, _h, up16(gaHalf()), colorType: 4, bitDepth: 16))});
      final pre = await bothSides(ga, m.root, 's7-ga');
      // ignore: avoid_print
      print('S7 ga left=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' right=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 2).toString());
      for (var y = 0; y < m.ch; y += 7) {
        for (var x = 0; x < m.cw ~/ 2; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255]);
        }
        for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [180, 180, 180, 255]);
        }
      }

      final stills = <String, Still>{
        'palette': _png(palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: pal2, trns: [0, 255])),
        'png16': _png(encodeG27Png(_w, _h, up16(halfAlpha()), colorType: 6, bitDepth: 16)),
      };
      for (final e in stills.entries) {
        final un = await still(m.root, 'g29-s7-un-' + e.key, [m.seed], {0: e.value});
        final unPre = await bothSides(un, m.root, 's7-un-' + e.key);
        final wm = await maskedStill(m.root, 'g29-s7-top-' + e.key, [m.seed], {0: e.value}, topMask());
        final pm = await bothSides(wm, m.root, 's7-top-' + e.key);
        // ignore: avoid_print
        print('S7 ' + e.key + ' TL=' + _rgbaAt(pm, m.cw, m.cw ~/ 4, m.ch ~/ 4).toString() + ' TR=' + _rgbaAt(pm, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 4).toString() + ' BR=' + _rgbaAt(pm, m.cw, 3 * m.cw ~/ 4, 3 * m.ch ~/ 4).toString());
        for (var y = 0; y < m.ch; y += 3) {
          for (var x = 0; x < m.cw ~/ 2; x += 5) {
            expect(_rgbaAt(pm, m.cw, x, y), [0, 0, 0, 255], reason: e.key + ' transparent left');
          }
          for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
            if (y < m.ch ~/ 2) {
              expect(_rgbaAt(pm, m.cw, x, y), [0, 0, 0, 255], reason: e.key + ' mask 0 top-right');
            } else {
              expect(_rgbaAt(pm, m.cw, x, y), _rgbaAt(unPre, m.cw, x, y), reason: e.key + ' bottom-right == unmasked');
            }
          }
        }
        expect(_rgbaAt(unPre, m.cw, 3 * m.cw ~/ 4, 3 * m.ch ~/ 4), [230, 40, 60, 255]);
        final ww = await maskedStill(m.root, 'g29-s7-white-' + e.key, [m.seed], {0: e.value}, whiteMask());
        final pw = await bothSides(ww, m.root, 's7-white-' + e.key);
        final unExp = (await _exportCaptures(un, m.root, 's7-un2-' + e.key, [1]))[1]!;
        final wExp = (await _exportCaptures(ww, m.root, 's7-white2-' + e.key, [1]))[1]!;
        expect(_bytesEqual(pw, unPre), isTrue, reason: e.key + ' all-255 mask preview != unmasked');
        expect(_bytesEqual(wExp, unExp), isTrue, reason: e.key + ' all-255 mask export != unmasked');
      }
    });

    test('S8: program audio PCM unchanged with/without palette / 16-bit transparent still', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8');
      final tone = await _toneClip(m.root, 'tone', 'blue');
      final wNo = await still(m.root, 'g29-s8-no', [tone, m.seed],
          {1: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
          beforeStills: _setupPiP);
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(wNo, m.root, 's8-no', [1], includeAudio: true);
      });
      expect(pcmNo.length, greaterThan(0));
      final variants = <String, Still>{
        'palette': _png(palettePng(_w, _h, leftIdx(0, 1), bitDepth: 8, palette: pal2, trns: [0, 255])),
        'png16': _png(encodeG27Png(_w, _h, up16(halfAlpha()), colorType: 6, bitDepth: 16)),
      };
      for (final e in variants.entries) {
        final wA = await still(m.root, 'g29-s8-' + e.key, [tone, m.seed], {1: e.value},
            beforeStills: _setupPiP);
        final pcmA = await captureExportProgramPcm(() async {
          await _exportCaptures(wA, m.root, 's8-' + e.key, [1], includeAudio: true);
        });
        // ignore: avoid_print
        print('S8 ' + e.key + ' pcm bytes no=' + pcmNo.length.toString() + ' with=' + pcmA.length.toString());
        expect(_bytesEqual(pcmNo, pcmA), isTrue, reason: e.key + ' program audio PCM unchanged');
      }
    });
  });
}

