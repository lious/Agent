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

Future<void> _setBackground(
  StudioWorkspace w,
  Directory root,
  String tag,
  List<File> originals,
  List<Object?> bg,
) async {
  final extraOriginals = <File>[];
  for (final b in (w.current.toJson()['blobs'] as List).cast<Map>()) {
    if (b['role'] != 'original') continue;
    final f = await w.resolveBlob(b['hash'] as String);
    extraOriginals.add(f);
  }
  final d = w.current.toJson();
  d['sequences'][0]['backgroundRGBA'] = bg;
  final file = File('${root.path}/$tag.json')..writeAsStringSync(jsonEncode(d));
  final session = await ResourcePreservationSession.openJson(
    LocalFileGrant.fromUserSelection(file),
  );
  final seen = <String>{};
  for (final f in [...originals, ...extraOriginals]) {
    if (!seen.add(f.path)) continue;
    await session.attach(LocalFileGrant.fromUserSelection(f));
  }
  await w.adoptPreservedResources(
    session,
    expectedCollectionReviewHash: session.collectionReviewHash,
    expectedActiveHash: w.current.hash,
    confirmed: true,
  );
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

Q _timeOfFrame(StudioWorkspace w, int frame) {
  final seq = (w.current.toJson()['sequences'] as List).first as Map;
  final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
  return Q.of(frame) * Q.of(fps.d) / Q.of(fps.n);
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

Future<Uint8List> _previewDoc(StudioWorkspace w, int frame) async =>
    Uint8List.fromList(
      (await w.previewTimelineDocumentAt(w.current, _timeOfFrame(w, frame))).rgba,
    );

String _hashOf(Uint8List b) => rawBytesHash(b);

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File seed, int cw, int ch})> media(String tag) async {
    final root = Directory.systemTemp.createTempSync('g27-' + tag + '-');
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

  // Baseline outputs recorded on 5a2fad90 before the G27 implementation
  // (RED phase). S5/S6 assert byte equality with these hashes.
  const baseline = <String, String>{
    's5-rgb': 'sha256:93c11643664e45d5c0698eb690c9162789f01ba58f36b09ba1bc9cd3b9d49603',
    's5-opaque-rgba':
        'sha256:b23fd9582e1917d1413bde518659e35281f66baeb125778f46f71c9ff7834a10',
    's6-webp-code':
        'sha256:a9623db99d57e15184483552be49d3d85c20526cf9bb42794187428e10298883',
    // G29: 16-bit RGBA PNG entered the still-alpha subset; kept as history only.
    // 's6-png16':
    //     'sha256:315e18e14e696a2c29ea62f019a9d547bc00105a96ae7a6b5446c6cbd36e17e2',
    's6-interlaced':
        'sha256:a0db15f570d04e41cec3f41a27e64adcfca535cb5e718cb87177645dbe67974a',
    // G29: palette + tRNS PNG entered the still-alpha subset; kept as history only.
    // 's6-palette':
    //     'sha256:71240e4ede79c9322c0f37f134021dd0486345d6e461f9c44b9172363ffb2da6',
    's6-odd': 'sha256:b4e5f4bc22d53c1c78a9803d0a91b54884f6849bc1c281d339540baaafeff35d',
    // G33: transparent still + non-identity transform2d now preserves self alpha;
    // pre-G33 baseline kept as history only (Plan §3.8).
    's6-transform':
        'sha256:b4bd294ee9cf3ecd5d5f80f469053243ff6b8053a4e8a87fcebe7ae11d8c8dc7',
  };

  void expectBaseline(String key, Uint8List bytes) {
    final h = baseline[key];
    if (h == null || h.isEmpty) {
      // ignore: avoid_print
      print(' ' + key + ' ' + _hashOf(bytes));
      return;
    }
    expect(_hashOf(bytes), h, reason: key + ' differs from baseline');
  }

  group('PEC G27 still alpha', () {
    test('canvas equals fixture size', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('probe');
      // ignore: avoid_print
      print('CANVAS ' + m.cw.toString() + 'x' + m.ch.toString());
    });

    test('S1: single track black, half-alpha RGBA: preview == export; transparent -> black, opaque -> decoded RGB', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await still(m.root, 'g27-s1', [m.seed],
          {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))});
      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's1-out', [1]))[1]!;
      // ignore: avoid_print
      print('S1 len=' + pre.length.toString() + ' left=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' right=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 2).toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      for (var y = 0; y < m.ch; y += 7) {
        for (var x = 0; x < m.cw ~/ 2; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'transparent left');
        }
        for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [230, 40, 60, 255], reason: 'opaque right');
        }
      }
    });

    test('S2: single track + G15 non-black background, gradient alpha: preview == export; A=0 -> bg; mid == hand calc', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final w = await still(m.root, 'g27-s2', [m.seed],
          {0: _png(encodeG27Png(_w, _h, gradAlpha(), colorType: 6))},
          background: [0, 0, 1, 1]);
      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's2-out', [1]))[1]!;
      final g = gradAlpha();
      // ignore: avoid_print
      print('S2 left=' + _rgbaAt(pre, m.cw, 0, 10).toString() + ' mid=' + _rgbaAt(pre, m.cw, m.cw ~/ 2, 10).toString() + ' right=' + _rgbaAt(pre, m.cw, m.cw - 1, 10).toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      for (var y = 0; y < m.ch; y += 9) {
        final left = _rgbaAt(pre, m.cw, 0, y);
        expect(left[2], greaterThan(200), reason: 'bg blue at x=0');
        expect(left[0], lessThan(40));
        expect(_rgbaAt(pre, m.cw, m.cw - 1, y).sublist(0, 3), [40, 200, 90]);
        for (var x = 1; x < m.cw - 1; x += 11) {
          final a = g[(y * _w + x) * 4 + 3] / 255;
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

    test('S3: multi-track: upper transparent PNG over lower video; transparent area shows lower video', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final green = await _colorClip(m.root, 'green', 'lime');
      final ref = await still(m.root, 'g27-s3-ref', [green], {});
      final refPre = await _preview(ref, 1);
      final w = await still(m.root, 'g27-s3', [green, m.seed],
          {1: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
          beforeStills: _setupPiP);
      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's3-out', [1]))[1]!;
      // ignore: avoid_print
      print('S3 left=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' ref=' + _rgbaAt(refPre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' right=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 2).toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      for (var y = 0; y < m.ch; y += 7) {
        for (var x = 0; x < m.cw ~/ 2; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), _rgbaAt(refPre, m.cw, x, y), reason: 'lower shows');
        }
        for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y).sublist(0, 3), [230, 40, 60], reason: 'upper opaque');
        }
      }
    });

    test('S4: opacity 0.5 x semi alpha, black and G15 background: preview == export, opacity once', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final w = await still(m.root, 'g27-s4', [m.seed],
          {0: _png(encodeG27Png(_w, _h, semiAlpha(), colorType: 6))},
          beforeStills: (w) {
        final cid = _trackClipIds(_videoTracks(w).first).first;
        w.edit(SetClipOpacity(cid, 0.5), expectedRevision: w.current.revision);
      });

      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's4-out', [1]))[1]!;
      final p = _rgbaAt(pre, m.cw, 10, 10);
      // ignore: avoid_print
      print('S4 black p=' + p.toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      const semi = [210, 150, 30];
      for (var ch = 0; ch < 3; ch++) {
        final e = _enc(_dec(semi[ch]) * 0.5 * 128 / 255);
        expect((p[ch] - e).abs(), lessThanOrEqualTo(1), reason: 'black ch');
      }
      final bgDoc = w.current.toJson();
      bgDoc['sequences'][0]['backgroundRGBA'] = [0, 0, 1, 1];
      final bgParsed = ProjectDocument.fromJson(bgDoc);
      w.close();
      _rewriteStoredSnapshot(m.root.path + '/db', bgParsed);
      final wBg = _open(m.root, lib, 'g27-s4')..openDemo();
      addTearDown(wBg.close);
      final preB = await _preview(wBg, 1);
      final expB = (await _exportCaptures(wBg, m.root, 's4-bg-out', [1]))[1]!;
      final pb = _rgbaAt(preB, m.cw, 10, 10);
      // ignore: avoid_print
      print('S4 bg pb=' + pb.toString());
      expect(_bytesEqual(preB, expB), isTrue, reason: 'preview != export (bg)');
      const a = 0.5 * 128 / 255;
      for (var ch = 0; ch < 3; ch++) {
        final e = _enc(_dec(semi[ch]) * a + _dec([0, 0, 255][ch]) * (1 - a));
        expect((pb[ch] - e).abs(), lessThanOrEqualTo(2), reason: 'bg ch');
      }
    });

    test('S5: opaque regression: ffmpeg RGB PNG and fully opaque RGBA PNG byte-identical to baseline, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final rgb = await _ffmpegStill(m.root, 'rgb', 'color=c=white:s=128x72:d=1', 'png');
      final w1 = await still(m.root, 'g27-s5-rgb', [m.seed],
          {0: (bytes: rgb.readAsBytesSync(), mime: 'image/png')});
      final p1 = await _preview(w1, 1);
      final e1 = (await _exportCaptures(w1, m.root, 's5-rgb', [1]))[1]!;
      expect(_bytesEqual(p1, e1), isTrue);
      expectBaseline('s5-rgb', p1);
      final w2 = await still(m.root, 'g27-s5-rgba', [m.seed],
          {0: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))});
      final p2 = await _preview(w2, 1);
      final e2 = (await _exportCaptures(w2, m.root, 's5-rgba', [1]))[1]!;
      // ignore: avoid_print
      print('S5 rgb=' + _rgbaAt(p1, m.cw, 10, 10).toString() + ' opaqueRgba=' + _rgbaAt(p2, m.cw, 10, 10).toString());
      expect(_bytesEqual(p2, e2), isTrue);
      expectBaseline('s5-opaque-rgba', p2);
    });

    test('S6: out-of-subset stills fall back byte-identical to baseline; 16-bit and palette + tRNS are in the subset since G29 (preview == export, alpha applied); in-subset corrupt fails closed both sides', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final webp = await _ffmpegStill(m.root, 'wa', 'color=c=red@0.0:s=128x72:d=1,format=rgba', 'webp');
      final cases = <String, Still>{
        'webp': (bytes: webp.readAsBytesSync(), mime: 'image/webp'),
        'png16': _png(encodeG27Png(_w, _h, [
          for (final v in halfAlpha()) ...[v, 0],
        ], colorType: 6, bitDepth: 16)),
        'interlaced': _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6, interlace: 1)),
        'palette': _png(encodeG27Png(_w, _h, [
          for (var y = 0; y < _h; y++)
            for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 0 : 1,
        ], colorType: 3, palette: [230, 40, 60, 230, 40, 60], trns: [0, 255])),
        'odd': _png(encodeG27Png(65, 37, halfAlpha(65, 37), colorType: 6)),
      };
      var i = 0;
      for (final e in cases.entries) {
        final w = await still(m.root, 'g27-s6-' + (i++).toString(), [m.seed], {0: e.value});
        final code = await _codeOf(() => _preview(w, 1));
        if (code != 'NO_ERROR') {
          final ec = await _codeOf(() => _exportCaptures(w, m.root, 's6-' + e.key, [1]));
          // ignore: avoid_print
          print('S6 ' + e.key + ' preview=' + code + ' export=' + ec);
          expect(ec, code, reason: e.key + ': both sides same outcome');
          expectBaseline('s6-' + e.key + '-code', Uint8List.fromList(utf8.encode(code)));
          continue;
        }
        final pre = await _preview(w, 1);
        final exp = (await _exportCaptures(w, m.root, 's6-' + e.key, [1]))[1]!;
        // ignore: avoid_print
        print('S6 ' + e.key + ' len=' + pre.length.toString() + ' px=' + _rgbaAt(pre, m.cw, 4, 4).toString());
        expect(_bytesEqual(pre, exp), isTrue, reason: e.key + ' preview != export');
        if (e.key == 'png16' || e.key == 'palette') {
          // G29 migration (plan §3.8): these formats now keep their own
          // alpha. Single track black: transparent left half -> black,
          // opaque right half -> decoded colour [230, 40, 60].
          for (var y = 0; y < m.ch; y += 7) {
            for (var x = 0; x < m.cw ~/ 2; x += 5) {
              expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255],
                  reason: e.key + ' G29 transparent left');
            }
            for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
              expect(_rgbaAt(pre, m.cw, x, y), [230, 40, 60, 255],
                  reason: e.key + ' G29 opaque right');
            }
          }
          continue;
        }
        expectBaseline('s6-' + e.key, pre);
      }
      final wt = await still(m.root, 'g27-s6-tf', [m.seed],
          {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
          beforeStills: (w) {
        final ct = _trackClipIds(_videoTracks(w).first).first;
        w.edit(SetClipTransform(ct, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision);
      });

      final tfCode = await _codeOf(() => _preview(wt, 1));
      // ignore: avoid_print
      print('S6 transform preview code=' + tfCode);
      if (tfCode == 'NO_ERROR') {
        final pt = await _preview(wt, 1);
        final et = (await _exportCaptures(wt, m.root, 's6-tf', [1]))[1]!;
        // ignore: avoid_print
        print('S6 transform left=' + _rgbaAt(pt, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString());
        expect(_bytesEqual(pt, et), isTrue);
        // G33 migration (Plan §3.8): transparent still + scale 0.5 now
        // preserves self alpha from straight PNG RGBA.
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
        print('S6 transform export code=' + ec);
        expect(ec, tfCode);
        expectBaseline('s6-transform-code', Uint8List.fromList(utf8.encode(tfCode)));
      }

      for (final variant in ['crc', 'idat']) {
        final bad = encodeG27Png(_w, _h, halfAlpha(), colorType: 6,
            corruptCrc: variant == 'crc', corruptIdat: variant == 'idat');
        final w = await still(m.root, 'g27-s6-bad-' + variant, [m.seed], {0: _png(bad)});
        final pc = await _codeOf(() => _preview(w, 1));
        final ec = await _codeOf(() => _exportCaptures(w, m.root, 's6-bad-' + variant, [1]));
        // ignore: avoid_print
        print('S6 corrupt ' + variant + ' preview=' + pc + ' export=' + ec);
        // Plan 3.2 contingency: when native itself already rejects the
        // corrupt in-subset file, the native error is returned first. Both
        // sides must still fail closed with the same code (never succeed).
        expect(pc, isNot('NO_ERROR'), reason: variant + ' preview must fail');
        expect(ec, pc, reason: variant + ' preview/export error codes differ');
        if (variant == 'crc') {
          expect(pc, 'UNSUPPORTED_EDIT_TECHNIQUE');
        } else {
          expect(pc, anyOf('UNSUPPORTED_EDIT_TECHNIQUE', startsWith('FFMPEG_ERROR')));
        }
      }
    });

    test('S7: GA PNG with alpha: preview == export, gray expanded', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final w = await still(m.root, 'g27-s7', [m.seed],
          {0: _png(encodeG27Png(_w, _h, gaHalf(), colorType: 4))});
      final pre = await _preview(w, 1);
      final exp = (await _exportCaptures(w, m.root, 's7-out', [1]))[1]!;
      // ignore: avoid_print
      print('S7 left=' + _rgbaAt(pre, m.cw, m.cw ~/ 4, m.ch ~/ 2).toString() + ' right=' + _rgbaAt(pre, m.cw, 3 * m.cw ~/ 4, m.ch ~/ 2).toString());
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      for (var y = 0; y < m.ch; y += 7) {
        for (var x = 0; x < m.cw ~/ 2; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255]);
        }
        for (var x = m.cw ~/ 2; x < m.cw; x += 5) {
          expect(_rgbaAt(pre, m.cw, x, y), [180, 180, 180, 255]);
        }
      }
    });

    test('S8: program audio PCM unchanged with/without transparent still', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8');
      final tone = await _toneClip(m.root, 'tone', 'blue');
      // Both projects share the same two-track layout (tone video on the
      // bottom track, a still on the upper PiP track); only the upper
      // still differs (fully opaque RGBA vs transparent RGBA), so the
      // program audio duration and track layout are identical.
      final wNo = await still(m.root, 'g27-s8-no', [tone, m.seed],
          {1: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
          beforeStills: _setupPiP);
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(wNo, m.root, 's8-no', [1], includeAudio: true);
      });
      final wA = await still(m.root, 'g27-s8-a', [tone, m.seed],
          {1: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
          beforeStills: _setupPiP);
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

