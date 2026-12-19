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

/// PEC G28: transparent still (G27 subset RGBA / gray+alpha PNG) combined with
/// an admitted G26 clip mask: preview == real encodeS1 export
/// (preEncoderRgbaDiagnostic), coverage = still alpha x mask coverage.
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

/// Attaches a clip mask (blob bytes in CAS + project JSON) to [clipIds].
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


List<int> topMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) y < h ~/ 2 ? 0 : 255,
];

List<int> whiteMask([int w = _w, int h = _h]) => List<int>.filled(w * h, 255);

List<int> compMask(List<int> g) => [for (final v in g) 255 - v];

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File seed, int cw, int ch})> media(String tag) async {
    final root = Directory.systemTemp.createTempSync('g28-' + tag + '-');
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

  /// Still project whose (single) clip at [clipIndex] carries [mask].
  Future<StudioWorkspace> maskedStill(
    Directory root,
    String id,
    List<File> seeds,
    Map<int, Still> stills,
    List<int> mask, {
    bool invert = false,
    int clipIndex = 0,
    bool upper = false,
    void Function(StudioWorkspace w)? beforeStills,
    List<Object?>? background,
    void Function(Map<String, dynamic> d)? mutate,
    Uint8List? maskPng,
  }) async {
    var w = await _importedStills(root, lib!, id, seeds, stills,
        beforeStills: beforeStills, background: background);
    final tracks = _videoTracks(w);
    final track = upper ? tracks.last : tracks.first;
    final ids = [
      for (final t in tracks)
        for (final c in _trackClipIds(t)) c,
    ];
    final cid = upper ? _trackClipIds(track).first : ids[clipIndex];
    w = await _attachMask(w, root, lib, id, [cid],
        maskPng ?? encodePng(_w, _h, mask),
        invert: invert, mutate: mutate);
    addTearDown(w.close);
    return w;
  }

  // Baseline outputs recorded on 106ec318 before the G28 implementation
  // (RED phase). S5/S6 assert byte equality with these hashes.
  const baseline = <String, String>{
    's5-g27': 'sha256:984a17e27c236236ee73d429fc6bd8bb84008974f33e1ed1a3fed45a006b3e52',
    's5-g26': 'sha256:623aa0a4e57697502058bea153aed6bad0e4a913bacef9e28a102f0bf69d8ebc',
    's5-g25': 'sha256:aa1a2d30f948b7638fa58aeacfdae3915dfcdeb5daac5dd50cb6639e4fcc0d22',
    's6-webp-code':
        'sha256:a9623db99d57e15184483552be49d3d85c20526cf9bb42794187428e10298883',
    // G29: 16-bit RGBA PNG entered the still-alpha subset; kept as history only.
    // 's6-png16':
    //     'sha256:03f68f21b738be3dcbd640f265a8ad83585a95a7f7e4dcd1102d241297c3db07',
    // G29: palette + tRNS PNG entered the still-alpha subset; kept as history only.
    // 's6-palette':
    //     'sha256:569e6ac7cb4496de5f66d58715c8522345ed657b1467e236ae00e3b04088f6cb',
    's6-odd-code':
        'sha256:490d50c94b7f329bf240db634b8455b878a69aadf1f381b6d229e44c1195098f',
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

  Future<void> sameOutcome(
    StudioWorkspace w,
    Directory root,
    String key,
    int cw,
  ) async {
    final pc = await _codeOf(() => _preview(w, 1));
    if (pc != 'NO_ERROR') {
      final ec = await _codeOf(() => _exportCaptures(w, root, key, [1]));
      // ignore: avoid_print
      print(key + ' preview=' + pc + ' export=' + ec);
      expect(ec, pc, reason: key + ': both sides same outcome');
      expectBaseline(key + '-code', Uint8List.fromList(utf8.encode(pc)));
      return;
    }
    final pre = await _preview(w, 1);
    final exp = (await _exportCaptures(w, root, key, [1]))[1]!;
    // ignore: avoid_print
    print(key + ' px=' + _rgbaAt(pre, cw, 4, 4).toString() + ' ' + _hashOf(pre));
    expect(_bytesEqual(pre, exp), isTrue, reason: key + ' preview != export');
    expectBaseline(key, pre);
  }

  group('PEC G28 still alpha x clip mask', () {
    test('canvas equals fixture size', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('probe');
      expect(m.cw, _w);
      expect(m.ch, _h);
    });

    test('S1: single track black, left transparent / right opaque RGBA + top 0 / bottom 255 mask: left black, bottom-right == G27 unmasked, top-right black', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final png = _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6));
      final ref = await still(m.root, 'g28-s1-ref', [m.seed], {0: png});
      final refPre = await _preview(ref, 1);
      final w = await maskedStill(m.root, 'g28-s1', [m.seed], {0: png}, topMask());
      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's1-out', [1]))[1]!;
      // ignore: avoid_print
      print('S1 TL=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 4).toString() + ' BL=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, 3 * m.ch ~/ 4).toString() + ' TR=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 4).toString() + ' BR=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, 3 * m.ch ~/ 4).toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      for (var y = 0; y < m.ch; y += 3) {
        for (var x = 0; x < m.cw ~/ 2; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'transparent left');
        }
        for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
          if (y < m.ch ~/ 2) {
            expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'mask 0 top-right');
          } else {
            expect(_rgbaAt(pre, m.cw, x, y), _rgbaAt(refPre, m.cw, x, y), reason: 'bottom-right == unmasked G27');
          }
        }
      }
      expect(_rgbaAt(refPre, m.cw, 3 * m.cw ~/ 4, 3 * m.ch ~/ 4), [230, 40, 60, 255]);
    });

    test('S2: single track + G15 non-black background, gradient alpha + gradient mask: A=0 or m=0 -> bg; mid == hand calc', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final w = await maskedStill(m.root, 'g28-s2', [m.seed],
          {0: _png(encodeG27Png(_w, _h, gradAlpha(), colorType: 6))},
          gradientMask(), background: [0, 0, 1, 1]);
      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's2-out', [1]))[1]!;
      final g = gradAlpha();
      final mk = gradientMask();
      // ignore: avoid_print
      print('S2 left=' + _rgbaAt(pre, m.cw, 0, 10).toString() + ' mid=' + _rgbaAt(pre, m.cw, m.cw ~/ 2, 10).toString() + ' right=' + _rgbaAt(pre, m.cw, m.cw - 1, 10).toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      for (var y = 0; y < m.ch; y += 9) {
        final left = _rgbaAt(pre, m.cw, 0, y);
        expect(left[2], greaterThan(200), reason: 'bg blue at x=0 (A=0, m=0)');
        expect(left[0], lessThan(40));
        for (var x = 1; x < m.cw; x += 11) {
          final a = g[(y * _w + x) * 4 + 3] / 255 * mk[y * _w + x] / 255;
          final p = _rgbaAt(pre, m.cw, x, y);
          const src = [40, 200, 90];
          const bg = [0, 0, 255];
          for (var ch = 0; ch < 3; ch++) {
            final e = _enc(_dec(src[ch]) * a + _dec(bg[ch]) * (1 - a));
            expect((p[ch] - e).abs(), lessThanOrEqualTo(2), reason: 'mid pixel');
          }
        }
      }
    });

    test('S3: multi-track: upper transparent PNG + mask over lower video; still-transparent and mask-0 areas show lower', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final green = await _colorClip(m.root, 'green', 'lime');
      final ref = await still(m.root, 'g28-s3-ref', [green], {});
      final refPre = await _preview(ref, 1);
      final w = await maskedStill(m.root, 'g28-s3', [green, m.seed],
          {1: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
          topMask(), upper: true, beforeStills: _setupPiP);
      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's3-out', [1]))[1]!;
      // ignore: avoid_print
      print('S3 BL=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, 3 * m.ch ~/ 4).toString() + ' ref=' + _rgbaAt(refPre, m.cw, m.cw ~/ 4, 3 * m.ch ~/ 4).toString() + ' TR=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 4).toString() + ' BR=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, 3 * m.ch ~/ 4).toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      for (var y = 0; y < m.ch; y += 3) {
        for (var x = 0; x < m.cw; x += 5) {
          final showsLower = x < m.cw ~/ 2 || y < m.ch ~/ 2;
          if (showsLower) {
            expect(_rgbaAt(pre, m.cw, x, y), _rgbaAt(refPre, m.cw, x, y), reason: 'lower shows');
          } else {
            expect(_rgbaAt(pre, m.cw, x, y).sublist(0, 3), [230, 40, 60], reason: 'upper opaque');
          }
        }
      }
    });

    test('S4: all-255 mask + transparent PNG == G27 without mask byte-for-byte; invert == complement mask; opacity 0.5 x alpha x mask once', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final png = _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6));
      final ref = await still(m.root, 'g28-s4-ref', [m.seed], {0: png});
      final refPre = await _preview(ref, 1);
      final refExp = (await _exportCaptures(ref, m.root, 's4-ref', [1]))[1]!;
      final w = await maskedStill(m.root, 'g28-s4-white', [m.seed], {0: png}, whiteMask());
      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's4-white', [1]))[1]!;
      // ignore: avoid_print
      print('S4 white==g27 preview ' + _bytesEqual(pre, refPre).toString() + ' export ' + _bytesEqual(exp, refExp).toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      expect(_bytesEqual(pre, refPre), isTrue, reason: 'all-255 mask != G27 preview');
      expect(_bytesEqual(exp, refExp), isTrue, reason: 'all-255 mask != G27 export');

      final grad = _png(encodeG27Png(_w, _h, gradAlpha(), colorType: 6));
      final wi = await maskedStill(m.root, 'g28-s4-inv', [m.seed], {0: grad}, gradientMask(), invert: true);
      final wc = await maskedStill(m.root, 'g28-s4-comp', [m.seed], {0: grad}, compMask(gradientMask()));
      final pi = await _preview(wi, 1);
      final ei = (await _exportCaptures(wi, m.root, 's4-inv', [1]))[1]!;
      final pc = await _preview(wc, 1);
      final plain = await maskedStill(m.root, 'g28-s4-grad', [m.seed], {0: grad}, gradientMask());
      final pg = await _preview(plain, 1);
      expect(_bytesEqual(pi, ei), isTrue, reason: 'invert preview != export');
      expect(_bytesEqual(pi, pc), isTrue, reason: 'invert != complement mask');
      expect(_bytesEqual(pi, pg), isFalse, reason: 'invert must differ from non-inverted');

      final wo = await maskedStill(m.root, 'g28-s4-op', [m.seed],
          {0: _png(encodeG27Png(_w, _h, semiAlpha(), colorType: 6))},
          gradientMask(), beforeStills: (w) {
        final cid = _trackClipIds(_videoTracks(w).first).first;
        w.edit(SetClipOpacity(cid, 0.5), expectedRevision: w.current.revision);
      });
      final po = await _preview(wo, 1);
      final eo = (await _exportCaptures(wo, m.root, 's4-op', [1]))[1]!;
      expect(_bytesEqual(po, eo), isTrue, reason: 'opacity preview != export');
      final mk = gradientMask();
      const semi = [210, 150, 30];
      for (var x = 4; x < m.cw; x += 13) {
        final p = _rgbaAt(po, m.cw, x, 10);
        for (var ch = 0; ch < 3; ch++) {
          final e = _enc(_dec(semi[ch]) * 0.5 * 128 / 255 * mk[10 * _w + x] / 255);
          expect((p[ch] - e).abs(), lessThanOrEqualTo(1), reason: 'opacity once');
        }
      }
    });

    test('S5: regression: G27 transparent still without mask, G26 masked video clip, G25 representative byte-identical to baseline', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final w1 = await still(m.root, 'g28-s5-g27', [m.seed],
          {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))});
      await sameOutcome(w1, m.root, 's5-g27', m.cw);
      final w2 = await maskedStill(m.root, 'g28-s5-g26', [m.seed], {}, halfMask());
      await sameOutcome(w2, m.root, 's5-g26', m.cw);
      final green = await _colorClip(m.root, 'green', 'lime');
      final w3 = await still(m.root, 'g28-s5-g25', [m.seed, green], {});
      await sameOutcome(w3, m.root, 's5-g25', m.cw);
    });

    test('S6: out-of-subset stills + mask byte-identical to baseline; 16-bit and palette + tRNS + mask are in the subset since G29 (preview == export, still-transparent and mask-0 areas black); masked non-identity crop refused both sides; corrupt in-subset + mask same code', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final webp = await _ffmpegStill(m.root, 'wa', 'color=c=red@0.0:s=128x72:d=1,format=rgba', 'webp');
      final cases = <String, Still>{
        'webp': (bytes: webp.readAsBytesSync(), mime: 'image/webp'),
        'png16': _png(encodeG27Png(_w, _h, [
          for (final v in halfAlpha()) ...[v, 0],
        ], colorType: 6, bitDepth: 16)),
        'palette': _png(encodeG27Png(_w, _h, [
          for (var y = 0; y < _h; y++)
            for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 0 : 1,
        ], colorType: 3, palette: [230, 40, 60, 230, 40, 60], trns: [0, 255])),
        'odd': _png(encodeG27Png(65, 37, halfAlpha(65, 37), colorType: 6)),
      };
      var i = 0;
      for (final e in cases.entries) {
        final odd = e.key == 'odd';
        final w = await maskedStill(m.root, 'g28-s6-' + (i++).toString(), [m.seed],
            {0: e.value}, topMask(),
            maskPng: odd ? encodePng(65, 37, topMask(65, 37)) : null);
        if (e.key == 'png16' || e.key == 'palette') {
          // G29 migration (plan §3.8): coverage = still alpha x top mask.
          final pre = await _preview(w, 1);
          final exp = (await _exportCaptures(w, m.root, 's6-' + e.key, [1]))[1]!;
          // ignore: avoid_print
          print('s6-' + e.key + ' G29 TL=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 4).toString() + ' TR=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 4).toString() + ' BR=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, 3 * m.ch ~/ 4).toString());
          expect(_bytesEqual(pre, exp), isTrue, reason: e.key + ' preview != export');
          for (var y = 0; y < m.ch; y += 3) {
            for (var x = 0; x < m.cw ~/ 2; x += 5) {
              expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255],
                  reason: e.key + ' G29 transparent left');
            }
            for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
              if (y < m.ch ~/ 2) {
                expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255],
                    reason: e.key + ' G29 mask 0 top-right');
              } else {
                expect(_rgbaAt(pre, m.cw, x, y), [230, 40, 60, 255],
                    reason: e.key + ' G29 opaque bottom-right');
              }
            }
          }
          continue;
        }
        await sameOutcome(w, m.root, 's6-' + e.key, m.cw);
      }
      final wc = await maskedStill(m.root, 'g28-s6-crop', [m.seed],
          {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
          topMask(), mutate: (d) {
        final cid = _clipById(d, _trackClipIds(_videoTracksOf(d)).first)['id'] as String;
        final eid = 'g28-crop';
        (d['effects'] as List).add({
          'id': eid,
          'version': '1',
          'owner': {'kind': 'clip', 'id': cid},
          'pluginVersion': '1.0.0',
          'enabled': true,
          'keyframes': <dynamic>[],
          'extensions': <String, dynamic>{},
          'type': 'crop',
          'parameters': {...identityCrop, 'left': 0.1},
        });
        (_clipById(d, cid)['effectIds'] as List).add(eid);
      });
      final pc = await _codeOf(() => _preview(wc, 1));
      final ec = await _codeOf(() => _exportCaptures(wc, m.root, 's6-crop', [1]));
      // ignore: avoid_print
      print('S6 crop preview=' + pc + ' export=' + ec);
      // PEC G35 migration (G35 plan §3.8 #1): transparent still + top mask +
      // non-identity crop left 0.1 now succeeds on both sides, preview == export.
      expect(pc, 'NO_ERROR');
      expect(ec, pc);
      final preCrop = await _preview(wc, 1);
      final expCrop = (await _exportCaptures(wc, m.root, 's6-crop-eq', [1]))[1]!;
      expect(_bytesEqual(preCrop, expCrop), isTrue, reason: 'G35 migrated S6 preview != export');
      for (var y = 0; y < m.ch; y += 3) {
        for (var x = 0; x < m.cw; x += 5) {
          final hidden = x < m.cw ~/ 2 || y < m.ch ~/ 2;
          if (hidden) {
            expect(_rgbaAt(preCrop, m.cw, x, y), [0, 0, 0, 255],
                reason: 'G35 migrated S6 black x=$x y=$y');
          } else {
            final px = _rgbaAt(preCrop, m.cw, x, y);
            expect(px[3], 255);
            for (var c = 0; c < 3; c++) {
              expect((px[c] - [230, 40, 60][c]).abs(), lessThanOrEqualTo(1),
                  reason: 'G35 migrated S6 visible x=$x y=$y $px');
            }
          }
        }
      }

      for (final variant in ['crc', 'idat']) {
        final bad = encodeG27Png(_w, _h, halfAlpha(), colorType: 6,
            corruptCrc: variant == 'crc', corruptIdat: variant == 'idat');
        final w = await maskedStill(m.root, 'g28-s6-bad-' + variant, [m.seed], {0: _png(bad)}, topMask());
        final p = await _codeOf(() => _preview(w, 1));
        final x = await _codeOf(() => _exportCaptures(w, m.root, 's6-bad-' + variant, [1]));
        // ignore: avoid_print
        print('S6 corrupt ' + variant + ' preview=' + p + ' export=' + x);
        expect(p, isNot('NO_ERROR'), reason: variant + ' preview must fail');
        expect(x, p, reason: variant + ' preview/export error codes differ');
        if (variant == 'crc') {
          expect(p, 'UNSUPPORTED_EDIT_TECHNIQUE');
        } else {
          expect(p, anyOf('UNSUPPORTED_EDIT_TECHNIQUE', startsWith('FFMPEG_ERROR')));
        }
      }
    });

    test('S7: GA PNG + top mask: preview == export, gray expanded', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final w = await maskedStill(m.root, 'g28-s7', [m.seed],
          {0: _png(encodeG27Png(_w, _h, gaHalf(), colorType: 4))}, topMask());
      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's7-out', [1]))[1]!;
      // ignore: avoid_print
      print('S7 BL=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, 3 * m.ch ~/ 4).toString() + ' BR=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, 3 * m.ch ~/ 4).toString() + ' TR=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 4).toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      for (var y = 0; y < m.ch; y += 3) {
        for (var x = 0; x < m.cw; x += 5) {
          if (x < m.cw ~/ 2 || y < m.ch ~/ 2) {
            expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255]);
          } else {
            expect(_rgbaAt(pre, m.cw, x, y), [180, 180, 180, 255]);
          }
        }
      }
    });

    test('S8: program audio PCM unchanged with/without transparent still + mask', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8');
      final tone = await _toneClip(m.root, 'tone', 'blue');
      final wNo = await maskedStill(m.root, 'g28-s8-no', [tone, m.seed],
          {1: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
          topMask(), upper: true, beforeStills: _setupPiP);
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(wNo, m.root, 's8-no', [1], includeAudio: true);
      });
      final wA = await maskedStill(m.root, 'g28-s8-a', [tone, m.seed],
          {1: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
          topMask(), upper: true, beforeStills: _setupPiP);
      final pcmA = await captureExportProgramPcm(() async {
        await _exportCaptures(wA, m.root, 's8-a', [1], includeAudio: true);
      });
      // ignore: avoid_print
      print('S8 pcm bytes no=' + pcmNo.length.toString() + ' with=' + pcmA.length.toString());
      expect(pcmNo.length, greaterThan(0));
      expect(_bytesEqual(pcmNo, pcmA), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}

Map _videoTracksOf(Map<String, dynamic> d) =>
    ((d['sequences'] as List).first['tracks'] as List)
        .cast<Map>()
        .where((t) => t['kind'] == 'video')
        .toList()
        .first;
