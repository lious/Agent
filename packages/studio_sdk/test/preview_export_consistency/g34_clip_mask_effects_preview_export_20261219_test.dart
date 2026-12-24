import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G34: G26 clip mask combined with same-clip non-identity crop /
/// colorBasic / transform2d preview == real encodeS1 export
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
        'transform': [1, 0, 0, 1, 0, 0],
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

bool _isBlack(List<int> p) => p[0] == 0 && p[1] == 0 && p[2] == 0;

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File green, int cw, int ch})> media(
      String tag) async {
    final root = Directory.systemTemp.createTempSync('g34-$tag-');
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
  final fullPng = encodePng(_w, _h, List<int>.filled(_w * _h, 255));

  /// Single video clip, optional mask, optional effect edits.
  Future<StudioWorkspace> videoCase(
    ({Directory root, File red, File green, int cw, int ch}) m,
    String id, {
    Uint8List? maskPng,
    bool invert = false,
    void Function(StudioWorkspace w, String cid)? edits,
  }) async {
    var w = await _videoProject(m.root, lib!, id, [m.red]);
    final cid = _firstClip(w);
    edits?.call(w, cid);
    if (maskPng != null) {
      w = await _attachMask(w, m.root, lib, id, [cid], maskPng, invert: invert);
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
    return (p, e);
  }

  group('PEC G34 clip mask + same-clip crop / colorBasic / transform2d', () {
    test('S1: video + left 0 / right 255 mask + crop left 0.25: preview == export; mask boundary in source coordinates', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await videoCase(m, 'g34-s1',
          maskPng: halfPng, edits: (w, c) => cropLeft(w, c));
      final pre = await bothSides(w, m.root, 's1');
      final y = m.ch ~/ 2;
      for (final x in [2, 16, 31, 32, 40, 48, 60]) {
        expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'black x=$x');
      }
      for (final x in [66, 80, 100, 124]) {
        final p = _rgbaAt(pre, m.cw, x, y);
        expect(p[0], greaterThan(150), reason: 'red visible x=$x $p');
        expect(p[1], lessThan(90), reason: 'red visible x=$x $p');
      }
    });

    test('S2: video + mask + exposure +1: preview == export; unmasked ~= no-mask exposure; masked black', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final w = await videoCase(m, 'g34-s2',
          maskPng: halfPng, edits: (w, c) => exposure(w, c));
      final ref = await videoCase(m, 'g34-s2-ref', edits: (w, c) => exposure(w, c));
      final pre = await bothSides(w, m.root, 's2');
      final rp = await bothSides(ref, m.root, 's2-ref');
      final y = m.ch ~/ 2;
      for (final x in [2, 30, 60]) {
        expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'masked x=$x');
      }
      for (final x in [68, 96, 124]) {
        final a = _rgbaAt(pre, m.cw, x, y), b = _rgbaAt(rp, m.cw, x, y);
        expect(_maxDiff(a, b), lessThanOrEqualTo(1), reason: 'unmasked x=$x $a vs $b');
      }
    });

    test('S3: video + mask + scale 0.5: preview == export; mask scales with content; outside transform black', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final w = await videoCase(m, 'g34-s3',
          maskPng: halfPng, edits: (w, c) => scaleHalf(w, c));
      final pre = await bothSides(w, m.root, 's3');
      final y = m.ch ~/ 2;
      // scaled content x in [32, 96); mask boundary source 64 -> output 64.
      for (final x in [4, 28, 34, 48, 60, 98, 120]) {
        expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'black x=$x');
      }
      for (final yy in [4, m.ch - 4]) {
        expect(_rgbaAt(pre, m.cw, 80, yy), [0, 0, 0, 255], reason: 'outside y=$yy');
      }
      for (final x in [68, 80, 92]) {
        expect(_rgbaAt(pre, m.cw, x, y)[0], greaterThan(150), reason: 'visible x=$x');
      }
    });

    test('S4: video + mask + crop 0.25 + exposure +1, and all three non-identity incl. rotation/translation: preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final a = await videoCase(m, 'g34-s4a', maskPng: halfPng, edits: (w, c) {
        cropLeft(w, c);
        exposure(w, c);
      });
      final pa = await bothSides(a, m.root, 's4a');
      final y = m.ch ~/ 2;
      for (final x in [4, 40, 60]) {
        expect(_rgbaAt(pa, m.cw, x, y), [0, 0, 0, 255], reason: 's4a black x=$x');
      }
      expect(_rgbaAt(pa, m.cw, 90, y)[0], greaterThan(150));

      final b = await videoCase(m, 'g34-s4b', maskPng: halfPng, edits: (w, c) {
        cropLeft(w, c, 0.2);
        w.edit(
            SetClipColorBasic(c, {
              'exposureStops': 0.5,
              'contrast': 1.2,
              'saturation': 0.7,
            }),
            expectedRevision: w.current.revision);
        w.edit(
            SetClipTransform(c, {
              ...identityTransform2d,
              'rotationDeg': 15.0,
              'translateX': 6.0,
              'scaleX': 0.8,
              'scaleY': 0.8,
            }),
            expectedRevision: w.current.revision);
      });
      final pb = await bothSides(b, m.root, 's4b');
      final noMask = await videoCase(m, 'g34-s4b-nomask', edits: (w, c) {
        cropLeft(w, c, 0.2);
        w.edit(
            SetClipColorBasic(c, {
              'exposureStops': 0.5,
              'contrast': 1.2,
              'saturation': 0.7,
            }),
            expectedRevision: w.current.revision);
        w.edit(
            SetClipTransform(c, {
              ...identityTransform2d,
              'rotationDeg': 15.0,
              'translateX': 6.0,
              'scaleX': 0.8,
              'scaleY': 0.8,
            }),
            expectedRevision: w.current.revision);
      });
      final pn = await _preview(noMask, 1);
      expect(_bytesEqual(pb, pn), isFalse, reason: 'mask must change output');
      var black = 0, visible = 0;
      for (var yy = 0; yy < m.ch; yy++) {
        for (var x = 0; x < m.cw; x++) {
          final p = _rgbaAt(pb, m.cw, x, yy);
          if (_isBlack(p)) {
            black++;
          } else {
            visible++;
          }
        }
      }
      expect(black, greaterThan(0));
      expect(visible, greaterThan(0));
    });

    test('S5: opaque still + mask + crop / colorBasic / transform2d: preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final variants = <String, void Function(StudioWorkspace, String)>{
        'crop': (w, c) => cropLeft(w, c),
        'exposure': (w, c) => exposure(w, c),
        'scale': (w, c) => scaleHalf(w, c),
      };
      for (final e in variants.entries) {
        var w = await _importedStills(m.root, lib, 'g34-s5-${e.key}', [m.red],
            {0: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
            beforeStills: (w) => e.value(w, _firstClip(w)));
        w = await _attachMask(w, m.root, lib, 'g34-s5-${e.key}', [_firstClip(w)], halfPng);
        addTearDown(w.close);
        final pre = await bothSides(w, m.root, 's5-${e.key}');
        var visible = 0;
        for (var yy = 0; yy < m.ch; yy += 2) {
          for (var x = 0; x < m.cw; x += 2) {
            if (!_isBlack(_rgbaAt(pre, m.cw, x, yy))) visible++;
          }
        }
        expect(visible, greaterThan(0), reason: e.key);
        final y = m.ch ~/ 2;
        if (e.key == 'crop') {
          for (final x in [4, 36, 60]) {
            expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'crop black x=$x');
          }
          // Opaque still goes through the native YUV path: compare with the
          // same opaque still + crop without mask (unmasked area).
          final wn = await _importedStills(m.root, lib, 'g34-s5-crop-nomask',
              [m.red],
              {0: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
              beforeStills: (w) => cropLeft(w, _firstClip(w)));
          addTearDown(wn.close);
          final pn = await bothSides(wn, m.root, 's5-crop-nomask');
          expect(_rgbaAt(pre, m.cw, 90, y), _rgbaAt(pn, m.cw, 90, y));
          expect(_maxDiff(_rgbaAt(pre, m.cw, 90, y), [20, 60, 220, 255]),
              lessThanOrEqualTo(4), reason: 'native still colour near PNG');
        }
      }
    });

    test('S6: invariant: all-255 mask + each effect == no mask + same effect byte-for-byte (max channel diff recorded)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final variants = <String, void Function(StudioWorkspace, String)>{
        'crop': (w, c) => cropLeft(w, c),
        'exposure': (w, c) => exposure(w, c),
        'scale': (w, c) => scaleHalf(w, c),
        'rotate': (w, c) => w.edit(
            SetClipTransform(c, {...identityTransform2d, 'rotationDeg': 30.0}),
            expectedRevision: w.current.revision),
        'combo': (w, c) {
          cropLeft(w, c, 0.1);
          exposure(w, c, 0.5);
          w.edit(
              SetClipTransform(c, {
                ...identityTransform2d,
                'rotationDeg': 20.0,
                'translateY': 3.0,
              }),
              expectedRevision: w.current.revision);
        },
      };
      for (final e in variants.entries) {
        final wm = await videoCase(m, 'g34-s6-mask-${e.key}',
            maskPng: fullPng, edits: e.value);
        final wn = await videoCase(m, 'g34-s6-nomask-${e.key}', edits: e.value);
        final pm = await bothSides(wm, m.root, 's6-mask-${e.key}');
        final pn = await bothSides(wn, m.root, 's6-nomask-${e.key}');
        final diff = _maxDiff(pm, pn);
        expect(diff, lessThanOrEqualTo(1), reason: e.key);
        expect(diff, 0, reason: '${e.key} expected byte-identical');
      }
    });

    test('S7: PiP upper video + mask + scale 0.5 shows lower in masked area; opacity 0.5 applied once; invert mask', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      Future<StudioWorkspace> pip(String id,
          {Uint8List? mask, bool invert = false, double? opacity}) async {
        var w = await _videoProject(m.root, lib, id, [m.green, m.red],
            before: (w) {
          final p = _setupPiP(w);
          scaleHalf(w, p.upperClipId);
          if (opacity != null) {
            w.edit(SetClipOpacity(p.upperClipId, opacity),
                expectedRevision: w.current.revision);
          }
        });
        if (mask != null) {
          final upper = _trackClipIds(_videoTracks(w)[1]).single;
          w = await _attachMask(w, m.root, lib, id, [upper], mask, invert: invert);
        }
        addTearDown(w.close);
        return w;
      }

      final lower = await _videoProject(m.root, lib, 'g34-s7-lower', [m.green]);
      addTearDown(lower.close);
      final pl = await _preview(lower, 1);

      final wm = await pip('g34-s7-mask', mask: halfPng);
      final pm = await bothSides(wm, m.root, 's7-mask');
      final y = m.ch ~/ 2;
      // Scaled upper content x in [32, 96): left half masked -> lower green.
      for (final x in [36, 48, 60]) {
        final a = _rgbaAt(pm, m.cw, x, y), b = _rgbaAt(pl, m.cw, x, y);
        expect(_maxDiff(a, b), lessThanOrEqualTo(1), reason: 'lower shows x=$x $a vs $b');
      }
      for (final x in [68, 80, 92]) {
        expect(_rgbaAt(pm, m.cw, x, y)[0], greaterThan(150), reason: 'upper red x=$x');
      }

      final wi = await pip('g34-s7-inv', mask: halfPng, invert: true);
      final pi = await bothSides(wi, m.root, 's7-inv');
      for (final x in [68, 80, 92]) {
        final a = _rgbaAt(pi, m.cw, x, y), b = _rgbaAt(pl, m.cw, x, y);
        expect(_maxDiff(a, b), lessThanOrEqualTo(1), reason: 'invert lower x=$x');
      }
      expect(_rgbaAt(pi, m.cw, 48, y)[0], greaterThan(150), reason: 'invert upper');

      final wo = await pip('g34-s7-op', mask: halfPng, opacity: 0.5);
      final po = await bothSides(wo, m.root, 's7-op');
      final wu = await pip('g34-s7-op-nomask', opacity: 0.5);
      final pu = await _preview(wu, 1);
      for (final x in [68, 80, 92]) {
        final a = _rgbaAt(po, m.cw, x, y), b = _rgbaAt(pu, m.cw, x, y);
        expect(_maxDiff(a, b), lessThanOrEqualTo(1),
            reason: 'opacity once x=$x $a vs $b');
      }
    });

    test('S8: boundaries kept: transparent still + mask + crop, transition-window mask + effect, keyframed effect + mask, mask size mismatch refused both sides; mask + identity crop unchanged', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8');

      // Transparent still + mask + crop (C1g / G28 S6): PEC G35 migration
      // (G35 plan §3.8 #3): both sides succeed, preview == export.
      var wt = await _importedStills(m.root, lib, 'g34-s8-trans', [m.red],
          {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
          beforeStills: (w) => cropLeft(w, _firstClip(w), 0.1));
      wt = await _attachMask(wt, m.root, lib, 'g34-s8-trans', [_firstClip(wt)], halfPng);
      addTearDown(wt.close);
      final preT = await bothSides(wt, m.root, 's8-trans');
      final yt = m.ch ~/ 2;
      for (final x in [4, 36, 60]) {
        expect(_rgbaAt(preT, m.cw, x, yt), [0, 0, 0, 255], reason: 'G35 migrated S8 black x=$x');
      }
      for (final x in [68, 96, 120]) {
        final px = _rgbaAt(preT, m.cw, x, yt);
        expect(px[3], 255);
        for (var c = 0; c < 3; c++) {
          expect((px[c] - [230, 40, 60][c]).abs(), lessThanOrEqualTo(1),
              reason: 'G35 migrated S8 visible x=$x $px');
        }
      }

      // Transition window: dissolve between two clips, left leg mask + crop.
      var wx = await _singleTrackTransitionForG34(m.root, lib, 'g34-s8-dissolve', m.red, m.green);
      final ids = _trackClipIds(_videoTracks(wx).first);
      wx.edit(SetClipCrop(ids[0], {...identityCrop, 'left': 0.25}),
          expectedRevision: wx.current.revision);
      wx = await _attachMask(wx, m.root, lib, 'g34-s8-dissolve', [ids[0]], halfPng);
      addTearDown(wx.close);
      // PEC G37 migration (G37 plan §3.8 #1): transition-window leg mask +
      // non-identity crop now succeeds on both sides, preview == export,
      // inside the window (frame 15) and outside it (frames 2 / 28).
      for (final f in [15, 2, 28]) {
        final cx = await bothCodes(wx, m.root, 's8-dissolve-f$f', f);
        expect(cx.$1, 'NO_ERROR', reason: 'G37 migrated s8-dissolve f$f preview');
        expect(cx.$2, 'NO_ERROR', reason: 'G37 migrated s8-dissolve f$f export');
        await bothSides(wx, m.root, 's8-dissolve-eq$f', f);
      }

      // Keyframed crop + mask.
      var wk = await _videoProject(m.root, lib, 'g34-s8-kf', [m.red],
          before: (w) => cropLeft(w, _firstClip(w)), mutate: (d) {
        final e = (d['effects'] as List).cast<Map>().singleWhere((e) => e['type'] == 'crop');
        e['keyframes'] = [
          {
            'id': 'g34-kf1',
            'param': 'left',
            'localTime': {'n': '0', 'd': 1},
            'value': 0.1,
            'interpolation': 'linear',
            'easing': null,
          },
        ];
      });
      wk = await _attachMask(wk, m.root, lib, 'g34-s8-kf', [_firstClip(wk)], halfPng);
      addTearDown(wk.close);
      // PEC G46 migration (G46 plan §4 #2): static identity mask + keyframed
      // crop now succeeds on both sides with preview == export parity.
      final ck = await bothCodes(wk, m.root, 's8-kf');
      expect(ck.$1, 'NO_ERROR', reason: 'G46 migrated s8-kf preview');
      expect(ck.$2, 'NO_ERROR', reason: 'G46 migrated s8-kf export');
      await bothSides(wk, m.root, 's8-kf-eq');

      // Mask size mismatch (C3c): video + 64x36 mask + crop.
      var ws = await _videoProject(m.root, lib, 'g34-s8-size', [m.red],
          before: (w) => cropLeft(w, _firstClip(w)));
      ws = await _attachMask(ws, m.root, lib, 'g34-s8-size', [_firstClip(ws)],
          encodePng(64, 36, halfMask(64, 36)));
      addTearDown(ws.close);
      // PEC G53 migration: 64x36 mask admitted; preview == export.
      final cs = await bothCodes(ws, m.root, 's8-size');
      expect(cs.$1, 'NO_ERROR');
      expect(cs.$2, 'NO_ERROR');
      await bothSides(ws, m.root, 's8-size-parity');

      // Mask + identity crop (C1h) == mask only.
      final wi = await videoCase(m, 'g34-s8-ident',
          maskPng: halfPng, edits: (w, c) => cropLeft(w, c, 0.0));
      final wo = await videoCase(m, 'g34-s8-maskonly', maskPng: halfPng);
      final pi = await bothSides(wi, m.root, 's8-ident');
      final po = await bothSides(wo, m.root, 's8-maskonly');
      expect(_bytesEqual(pi, po), isTrue, reason: 'identity crop changes mask output');
    });

    test('S9: program audio PCM unchanged with/without mask + effects', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s9');
      final tone = await _toneClip(m.root, 'tone', 'blue');
      Future<Uint8List> pcm(String id, bool masked) async {
        // Same layout as G33 S9: audio-bearing clip on the bottom track and
        // the edited clip (an opaque still) on the upper PiP track.
        var w = await _importedStills(m.root, lib, id, [tone, m.red],
            {1: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
            beforeStills: (w) {
          final upper = _setupPiP(w).upperClipId;
          cropLeft(w, upper);
          exposure(w, upper);
        });
        if (masked) {
          final upper = _trackClipIds(_videoTracks(w)[1]).single;
          w = await _attachMask(w, m.root, lib, id, [upper], halfPng);
        }
        addTearDown(w.close);
        return captureExportProgramPcm(() async {
          await _exportCaptures(w, m.root, id, [1], includeAudio: true);
        });
      }

      final a = await pcm('g34-s9-nomask', false);
      final b = await pcm('g34-s9-mask', true);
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
