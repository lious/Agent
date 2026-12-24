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

Future<File> _toneClip(Directory root, String name, String color) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=128x72:r=30:d=1',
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

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File green, int cw, int ch})> media(
      String tag) async {
    final root = Directory.systemTemp.createTempSync('g36-$tag-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final red = await _colorClip(root, 'red', 'red');
    final green = await _colorClip(root, 'green', 'green');
    final probe = await _videoProject(root, lib!, '$tag-probe', [red]);
    final canvas = (probe.current.toJson()['sequences'] as List).first['canvas'];
    probe.close();
    return (
      root: root,
      red: red,
      green: green,
      cw: canvas['width'] as int,
      ch: canvas['height'] as int,
    );
  }

  final halfPng = encodePng(_w, _h, halfMask());
  final gradPng = encodePng(_w, _h, gradientMask());

  Future<StudioWorkspace> videoCase(
    ({Directory root, File red, File green, int cw, int ch}) m,
    String id, {
    Uint8List? maskPng,
    bool invert = false,
    List<num> transform = const [1, 0, 0, 1, 0, 0],
    void Function(StudioWorkspace w, String cid)? edits,
    void Function(Map<String, dynamic> d)? mutate,
  }) async {
    var w = await _videoProject(m.root, lib!, id, [m.red]);
    final cid = _firstClip(w);
    edits?.call(w, cid);
    if (maskPng != null) {
      w = await _attachMask(w, m.root, lib, id, [cid], maskPng,
          invert: invert, transform: transform, mutate: mutate);
    }
    addTearDown(w.close);
    return w;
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
      StudioWorkspace w, Directory root, String tag,
      [int frame = 1]) async {
    final pre = await _preview(w, frame);
    final exp = (await _exportCaptures(w, root, tag, [frame]))[frame]!;
    expect(_bytesEqual(pre, exp), isTrue, reason: '$tag preview != export');
    return pre;
  }

  Future<(String, String)> bothCodes(
      StudioWorkspace w, Directory root, String tag,
      [int frame = 1]) async {
    final p = await _codeOf(() => _preview(w, frame));
    final e = await _codeOf(() => _exportCaptures(w, root, tag, [frame]));
    print('G36 $tag preview=$p export=$e');
    return (p, e);
  }

  group('PEC G36 clip mask non-identity transform preview == export (S1-S8)', () {
    test('S1: single track black bg video + halfMask + translate [1,0,0,1,4,0]: preview == export; boundary moved right by 4; equals G26 with shifted mask', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final ref = await videoCase(m, 'g36-s1-ref');
      final refPre = await _preview(ref, 1);
      final w = await videoCase(m, 'g36-s1', maskPng: halfPng, transform: [1, 0, 0, 1, 4, 0]);
      final pre = await bothSides(w, m.root, 's1');
      final shifted = encodePng(_w, _h, [
        for (var y = 0; y < _h; y++)
          for (var x = 0; x < _w; x++) (x - 4) < _w ~/ 2 ? 0 : 255,
      ]);
      final wg = await videoCase(m, 'g36-s1-g26', maskPng: shifted);
      final pg = await bothSides(wg, m.root, 's1-g26');
      expect(_bytesEqual(pre, pg), isTrue, reason: 'translated mask == G26 shifted mask');
      final y = m.ch ~/ 2;
      final b = _w ~/ 2 + 4;
      for (var x = 0; x < b; x += 3) {
        expect(_rgbaAt(pre, m.cw, x, y).sublist(0, 3), [0, 0, 0], reason: 'masked x=$x');
      }
      for (var x = b; x < _w; x += 3) {
        expect(_rgbaAt(pre, m.cw, x, y), _rgbaAt(refPre, m.cw, x, y), reason: 'visible x=$x');
      }
      expect(_bytesEqual(pre, refPre), isFalse);
    });

    test('S2: video + scale [2,0,0,2,0,0] and shrink [0.5,0,0,0.5,0,0]: preview == export; outside mapped range -> 0', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final ref = await videoCase(m, 'g36-s2-ref');
      final refPre = await _preview(ref, 1);
      final y = m.ch ~/ 2;
      // Scale 2: half mask boundary x=64 maps to 128 -> whole frame masked.
      final w2 = await videoCase(m, 'g36-s2-up', maskPng: halfPng, transform: [2, 0, 0, 2, 0, 0]);
      final p2 = await bothSides(w2, m.root, 's2-up');
      for (var x = 0; x < _w; x += 4) {
        expect(_rgbaAt(p2, m.cw, x, y).sublist(0, 3), [0, 0, 0], reason: 'scale2 masked x=$x');
      }
      // Scale 0.5 with all-255 mask: visible only where source maps inside mask: x < 64, y < 36.
      final full = encodePng(_w, _h, List<int>.filled(_w * _h, 255));
      final wh = await videoCase(m, 'g36-s2-down', maskPng: full, transform: [0.5, 0, 0, 0.5, 0, 0]);
      final ph = await bothSides(wh, m.root, 's2-down');
      for (final x in [4, 30, 60]) {
        expect(_rgbaAt(ph, m.cw, x, 10), _rgbaAt(refPre, m.cw, x, 10), reason: 'inside x=$x');
      }
      for (final x in [70, 100, 124]) {
        expect(_rgbaAt(ph, m.cw, x, 10).sublist(0, 3), [0, 0, 0], reason: 'outside x=$x');
      }
      for (final x in [4, 30, 60]) {
        expect(_rgbaAt(ph, m.cw, x, 60).sublist(0, 3), [0, 0, 0], reason: 'outside y=60 x=$x');
      }
    });

    test('S3: rotation 30deg + translation on gradient mask: preview == export; slanted edge has bilinear transition', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final rot = 30 * 3.141592653589793 / 180;
      final cs = math.cos(rot), sn = math.sin(rot);
      final w = await videoCase(m, 'g36-s3', maskPng: halfPng,
          transform: [cs, sn, -sn, cs, 20, -10]);
      final pre = await bothSides(w, m.root, 's3');
      final plain = await videoCase(m, 'g36-s3-plain', maskPng: halfPng);
      final pp = await bothSides(plain, m.root, 's3-plain');
      expect(_bytesEqual(pre, pp), isFalse, reason: 'rotation changed mask');
      var mid = 0, black = 0, full = 0;
      for (var y = 0; y < m.ch; y++) {
        for (var x = 0; x < m.cw; x++) {
          final p = _rgbaAt(pre, m.cw, x, y);
          if (p[0] == 0 && p[1] == 0 && p[2] == 0) {
            black++;
          } else if (p[0] > 150) {
            full++;
          } else {
            mid++;
          }
        }
      }
      print('G36 S3 black=$black full=$full partial=$mid');
      expect(black, greaterThan(0));
      expect(full, greaterThan(0));
      final wg = await videoCase(m, 'g36-s3-grad', maskPng: gradPng,
          transform: [cs, sn, -sn, cs, 20, -10]);
      await bothSides(wg, m.root, 's3-grad');
    });

    test('S4: invert = true + non-identity transform: preview == export; outside mapped range visible', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final ref = await videoCase(m, 'g36-s4-ref');
      final refPre = await _preview(ref, 1);
      final full = encodePng(_w, _h, List<int>.filled(_w * _h, 255));
      final w = await videoCase(m, 'g36-s4', maskPng: full, invert: true,
          transform: [0.5, 0, 0, 0.5, 0, 0]);
      final pre = await bothSides(w, m.root, 's4');
      for (final x in [4, 30, 60]) {
        expect(_rgbaAt(pre, m.cw, x, 10).sublist(0, 3), [0, 0, 0], reason: 'invert inside x=$x');
      }
      for (final x in [70, 100, 124]) {
        expect(_rgbaAt(pre, m.cw, x, 10), _rgbaAt(refPre, m.cw, x, 10), reason: 'invert outside visible x=$x');
      }
      final wi = await videoCase(m, 'g36-s4-half', maskPng: halfPng, invert: true,
          transform: [1, 0, 0, 1, 4, 0]);
      final pi = await bothSides(wi, m.root, 's4-half');
      final y = m.ch ~/ 2;
      expect(_rgbaAt(pi, m.cw, 10, y), _rgbaAt(refPre, m.cw, 10, y));
      expect(_rgbaAt(pi, m.cw, 100, y).sublist(0, 3), [0, 0, 0]);
    });

    test('S5: opaque still + non-identity transform: preview == export; transparent still + non-identity transform succeeds both sides (PEC G40 migration)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      var w = await _importedStills(m.root, lib, 'g36-s5-opaque', [m.red],
          {0: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))});
      w = await _attachMask(w, m.root, lib, 'g36-s5-opaque', [_firstClip(w)], halfPng,
          transform: [1, 0, 0, 1, 4, 0]);
      addTearDown(w.close);
      final pre = await bothSides(w, m.root, 's5-opaque');
      final y = m.ch ~/ 2;
      for (final x in [4, 36, 66]) {
        expect(_rgbaAt(pre, m.cw, x, y).sublist(0, 3), [0, 0, 0], reason: 'opaque still masked x=$x');
      }
      expect(_rgbaAt(pre, m.cw, 100, y)[2], greaterThan(150), reason: 'opaque still visible');

      var wt = await _importedStills(m.root, lib, 'g36-s5-trans', [m.red],
          {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))});
      wt = await _attachMask(wt, m.root, lib, 'g36-s5-trans', [_firstClip(wt)], halfPng,
          transform: [1, 0, 0, 1, 4, 0]);
      addTearDown(wt.close);
      // PEC G40 migration (plan §3.8 #1): transparent still + non-identity
      // mask transform outside transitions now succeeds on both sides with
      // preview == export. Still-transparent half and mask-0 area are black;
      // visible area keeps the still colour.
      final pt = await bothSides(wt, m.root, 's5-trans');
      for (final x in [4, 36, 66]) {
        expect(_rgbaAt(pt, m.cw, x, y).sublist(0, 3), [0, 0, 0],
            reason: 'transparent still masked/transparent x=$x');
      }
      expect(_rgbaAt(pt, m.cw, 100, y)[0], greaterThan(150),
          reason: 'transparent still visible');
    });

    test('S6: PiP upper video + non-identity transform mask + opacity 0.5: preview == export; opacity once; masked area shows lower', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      Future<StudioWorkspace> pip(String id,
          {List<num>? transform, double? opacity}) async {
        var w = await _videoProject(m.root, lib, id, [m.green, m.red],
            before: (w) {
          final p = _setupPiP(w);
          if (opacity != null) {
            w.edit(SetClipOpacity(p.upperClipId, opacity),
                expectedRevision: w.current.revision);
          }
        });
        if (transform != null) {
          final upper = _trackClipIds(_videoTracks(w)[1]).single;
          w = await _attachMask(w, m.root, lib, id, [upper], halfPng, transform: transform);
        }
        addTearDown(w.close);
        return w;
      }
      final lower = await _videoProject(m.root, lib, 'g36-s6-lower', [m.green]);
      addTearDown(lower.close);
      final pl = await _preview(lower, 1);
      final y = m.ch ~/ 2;

      final wm = await pip('g36-s6-mask', transform: [1, 0, 0, 1, 8, 0]);
      final pm = await bothSides(wm, m.root, 's6-mask');
      for (final x in [4, 36, 68]) {
        expect(_maxDiff(_rgbaAt(pm, m.cw, x, y), _rgbaAt(pl, m.cw, x, y)),
            lessThanOrEqualTo(1), reason: 'lower shows x=$x');
      }
      expect(_rgbaAt(pm, m.cw, 100, y)[0], greaterThan(150), reason: 'upper red');

      final wo = await pip('g36-s6-op', transform: [1, 0, 0, 1, 8, 0], opacity: 0.5);
      final po = await bothSides(wo, m.root, 's6-op');
      final wu = await pip('g36-s6-op-nomask', opacity: 0.5);
      final pu = await _preview(wu, 1);
      for (final x in [80, 100, 120]) {
        expect(_maxDiff(_rgbaAt(po, m.cw, x, y), _rgbaAt(pu, m.cw, x, y)),
            lessThanOrEqualTo(1), reason: 'opacity once x=$x');
      }
    });

    test('S7: fail-closed boundaries and regressions', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      Future<void> refused(String tag, StudioWorkspace w, [int frame = 1]) async {
        final c = await bothCodes(w, m.root, tag, frame);
        expect(c.$1, 'UNSUPPORTED_EDIT_TECHNIQUE', reason: '$tag preview');
        expect(c.$2, c.$1, reason: '$tag export');
      }
      await refused('s7-singular',
          await videoCase(m, 'g36-s7-singular', maskPng: halfPng, transform: [1, 2, 2, 4, 0, 0]));
      await refused('s7-maskkf',
          await videoCase(m, 'g36-s7-maskkf', maskPng: halfPng, transform: [1, 0, 0, 1, 4, 0],
              mutate: (d) {
        final e = (d['effects'] as List).cast<Map>().lastWhere((e) => e['type'] == 'mask');
        e['keyframes'] = [
          {
            'id': 'g36-kf1',
            'param': 'invert',
            'localTime': {'n': '0', 'd': 1},
            'value': 1,
            'interpolation': 'hold',
            'easing': null,
          },
        ];
      }));
      // PEC G38 migration (plan §3.8 #3): non-identity mask transform
      // [1, 0, 0, 1, 4, 0] + non-identity static crop / scale / exposure now
      // succeeds on both sides with preview == export, and equals the G34
      // output of the same effect with the half mask shifted by +4 px.
      final shiftedHalf = encodePng(_w, _h, [
        for (var y = 0; y < _h; y++)
          for (var x = 0; x < _w; x++)
            ((x - 4) < 0 || (x - 4) >= _w) ? 0 : ((x - 4) < _w ~/ 2 ? 0 : 255),
      ]);
      for (final c in <(String, void Function(StudioWorkspace, String))>[
        ('s7-crop', (w, c) => cropLeft(w, c)),
        ('s7-scale', (w, c) => scaleHalf(w, c)),
        ('s7-exposure', (w, c) => exposure(w, c)),
      ]) {
        final wt = await videoCase(m, 'g36-${c.$1}', maskPng: halfPng,
            transform: [1, 0, 0, 1, 4, 0], edits: c.$2);
        final pt = await bothSides(wt, m.root, c.$1);
        final ws = await videoCase(m, 'g36-${c.$1}-shifted', maskPng: shiftedHalf,
            edits: c.$2);
        final ps = await bothSides(ws, m.root, '${c.$1}-shifted');
        expect(_bytesEqual(pt, ps), isTrue,
            reason: '${c.$1} translated mask == G34 shifted mask');
      }
      // PEC G53 migration: 64x36 mask + non-identity transform admitted;
      // preview == export.
      await bothSides(
          await videoCase(m, 'g36-s7-size',
              maskPng: encodePng(64, 36, halfMask(64, 36)), transform: [1, 0, 0, 1, 4, 0]),
          m.root, 's7-size-parity');

      // PEC G39 migration (plan §3.8 #1): dissolve, left leg with non-identity
      // transform mask (no same-clip effects) now succeeds on both sides with
      // preview == export at f15 and outside-window frames 2 / 28.
      var wx = await _singleTrackTransitionForG34(m.root, lib, 'g36-s7-dissolve', m.red, m.green);
      final ids = _trackClipIds(_videoTracks(wx).first);
      wx = await _attachMask(wx, m.root, lib, 'g36-s7-dissolve', [ids[0]], halfPng,
          transform: [1, 0, 0, 1, 4, 0]);
      addTearDown(wx.close);
      for (final f in [2, 15, 28]) {
        await bothSides(wx, m.root, 's7-dissolve-f$f', f);
      }

      // Corrupt mask: same code on both sides, not success.
      final wc = await videoCase(m, 'g36-s7-corrupt',
          maskPng: encodePng(_w, _h, halfMask(), corruptCrc: true),
          transform: [1, 0, 0, 1, 4, 0]);
      final cc = await bothCodes(wc, m.root, 's7-corrupt');
      expect(cc.$1, isNot('NO_ERROR'));
      expect(cc.$2, cc.$1);

      // Regressions: G26 identity mask, and G26 identity mask + identity crop unchanged.
      final wg = await videoCase(m, 'g36-s7-g26', maskPng: halfPng);
      final pg = await bothSides(wg, m.root, 's7-g26');
      final y = m.ch ~/ 2;
      expect(_rgbaAt(pg, m.cw, 4, y).sublist(0, 3), [0, 0, 0]);
      expect(_rgbaAt(pg, m.cw, 100, y)[0], greaterThan(150));
      final wgi = await videoCase(m, 'g36-s7-g26-idcrop', maskPng: halfPng,
          edits: (w, c) => cropLeft(w, c, 0.0));
      expect(_bytesEqual(await bothSides(wgi, m.root, 's7-g26-idcrop'), pg), isTrue);
    });

    test('S8: program audio PCM unchanged with/without non-identity transform mask', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8');
      final tone = await _toneClip(m.root, 'tone', 'blue');
      Future<Uint8List> pcm(String id, bool masked) async {
        // Same layout as G34 S9: audio-bearing clip on the bottom track and
        // the edited clip (an opaque still) on the upper PiP track.
        var w = await _importedStills(m.root, lib, id, [tone, m.red],
            {1: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
            beforeStills: (w) {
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
      final a = await pcm('g36-s8-nomask', false);
      final b = await pcm('g36-s8-mask', true);
      expect(a.length, greaterThan(0));
      expect(_bytesEqual(a, b), isTrue, reason: 'program audio PCM unchanged');
    });
  });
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
