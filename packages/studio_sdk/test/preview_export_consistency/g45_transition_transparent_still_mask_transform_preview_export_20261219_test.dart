import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G45: dissolve transition window & out-of-window decodable transparent
/// still (G27 / G29 / G31 subset) + non-identity invertible static
/// mask.transform (+ optional same-clip non-identity static effects),
/// preview == real exportVideo preEncoderRgbaDiagnostic.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const int _w = 128, _h = 72;
Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  return null;
}

int _maxDiff(Uint8List a, Uint8List b) {
  expect(a.length, b.length);
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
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

// ---- Minimal PNG encoders (test fixtures only) -----------------------------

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

Uint8List encodeGrayPng(
  int w,
  int h,
  List<int> gray, {
  bool corruptCrc = false,
}) {
  final raw = BytesBuilder();
  var prev = List<int>.filled(w, 0);
  for (var y = 0; y < h; y++) {
    final row = gray.sublist(y * w, (y + 1) * w);
    final f = y % 5;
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
  ihdr.add([8, 0, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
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

Uint8List encodeG27Png(
  int w,
  int h,
  List<int> samples, {
  required int colorType,
  int bitDepth = 8,
  int interlace = 0,
  List<int>? palette,
  List<int>? trns,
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
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

List<int> _rgbaOf(int w, int h, List<int> Function(int x, int y) px) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) ...px(x, y),
];

List<int> halfAlphaLeftZero([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [230, 40, 60, x < w ~/ 2 ? 0 : 255]);

List<int> halfAlphaTopZero([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [40, 200, 120, y < h ~/ 2 ? 0 : 255]);

List<int> opaqueRgba([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [20, 60, 220, 255]);

List<int> halfMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) x < w ~/ 2 ? 0 : 255,
];

List<int> solidMask(int v, [int w = _w, int h = _h]) => List<int>.filled(w * h, v);

Uint8List paletteTrnsPng([int w = _w, int h = _h]) {
  final idx = [
    for (var y = 0; y < h; y++)
      for (var x = 0; x < w; x++) x < w ~/ 2 ? 0 : 1,
  ];
  return encodeG27Png(
    w,
    h,
    idx,
    colorType: 3,
    palette: [230, 40, 60, 230, 40, 60],
    trns: [0, 255],
  );
}

Uint8List rgba16BitPng([int w = _w, int h = _h]) {
  final s = <int>[];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final a = x < w ~/ 2 ? 0 : 255;
      for (final ch in [230, 40, 60, a]) {
        s.add(ch);
        s.add(ch);
      }
    }
  }
  return encodeG27Png(w, h, s, colorType: 6, bitDepth: 16);
}

Uint8List rgbTrnsPng([int w = _w, int h = _h]) {
  final s = <int>[];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (x < w ~/ 2) {
        s.addAll([1, 2, 3]);
      } else {
        s.addAll([230, 40, 60]);
      }
    }
  }
  return encodeG27Png(w, h, s, colorType: 2, trns: [0, 1, 0, 2, 0, 3]);
}

// ---- Project helpers -------------------------------------------------------

void _rewriteStoredSnapshot(String dbPath, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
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

EditOperation _transitionOp(String kind, String leftId, String rightId) {
  final b = _q(1, 6);
  return switch (kind) {
    'dissolve' => SetDissolve(leftId, rightId, b, b),
    'wipe' => SetWipeTransition(leftId, rightId, b, b, direction: 'left'),
    _ => throw ArgumentError('unknown transition: $kind'),
  };
}

Future<StudioWorkspace> _videoProject(
  Directory root,
  String lib,
  String id,
  List<File> files,
) async {
  final w = _open(root, lib, id)..openDemo();
  for (final f in files) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  return w;
}

Future<StudioWorkspace> _singleTrackTransition(
  Directory root,
  String lib,
  String id,
  File a,
  File b,
  String kind,
) async {
  final w = await _videoProject(root, lib, id, [a, b]);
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

({String baseLeftId, String baseRightId, String upperClipId})
_setupBaseDissolveWithUpperTrack(StudioWorkspace w) {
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
  final p2 = buildClipboard(w.current, [c2]);
  w.edit(DeleteClip(c2, ripple: true), expectedRevision: w.current.revision);
  final p1 = buildClipboard(w.current, [c1]);
  w.edit(DeleteClip(c1, ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(p1, at: _q(1, 2)), expectedRevision: w.current.revision);
  final baseIds = _trackClipIds(_videoTracks(w).first);
  w.edit(_transitionOp('dissolve', baseIds[0], baseIds[1]),
      expectedRevision: w.current.revision);
  w.edit(PasteClips(p2, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final upperId =
      _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  return (baseLeftId: baseIds[0], baseRightId: baseIds[1], upperClipId: upperId);
}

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

Future<StudioWorkspace> _attachMaskT(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  List<String> clipIds,
  Uint8List png, {
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  bool invert = false,
  List<Map<String, dynamic>> keyframes = const [],
}) async {
  final hash = rawBytesHash(png);
  await w.putVerifiedBlob(hash, png);
  final d = w.current.toJson();
  if (!(d['blobs'] as List).cast<Map>().any((b) => b['hash'] == hash)) {
    (d['blobs'] as List).add({
      'hash': hash,
      'bytes': '${png.length}',
      'mime': 'image/png',
      'packagePath': 'assets/g45-mask-${hash.substring(7, 15)}.png',
      'role': 'mask',
    });
  }
  var n = 0;
  for (final cid in clipIds) {
    final eid = 'g45-mask-${n++}-${cid.substring(cid.length - 6)}';
    (d['effects'] as List).add({
      'id': eid,
      'version': '1',
      'owner': {'kind': 'clip', 'id': cid},
      'pluginVersion': '1.0.0',
      'type': 'mask',
      'enabled': true,
      'parameters': {
        'blobHash': hash,
        'invert': invert,
        'transform': transform,
      },
      'keyframes': keyframes,
      'extensions': <String, dynamic>{},
    });
    (_clipById(d, cid)['effectIds'] as List).add(eid);
  }
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', doc);
  return _open(root, lib, id)..openDemo();
}

void _cropLeft(StudioWorkspace w, String clipId, [double left = 0.25]) {
  w.edit(
    SetClipCrop(clipId, {...identityCrop, 'left': left}),
    expectedRevision: w.current.revision,
  );
}

void _exposure(StudioWorkspace w, String clipId, [double stops = 0.6]) {
  w.edit(
    SetClipColorBasic(clipId, {...identityColorBasic, 'exposureStops': stops}),
    expectedRevision: w.current.revision,
  );
}

void _transform2d(StudioWorkspace w, String clipId) {
  w.edit(
    SetClipTransform(clipId, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
    expectedRevision: w.current.revision,
  );
}

void _opacity(StudioWorkspace w, String clipId, double value) {
  w.edit(
    SetClipOpacity(clipId, value),
    expectedRevision: w.current.revision,
  );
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

void main() {
  final lib = _mediaLibrary();
  if (lib == null) {
    test('skip: STUDIO_MEDIA_LIBRARY unavailable', () {}, skip: 'no native lib');
    return;
  }

  late Directory root;
  late File redClip, greenClip, blueClip, greenToneClip;
  late Uint8List transLeftPng, transTopPng, opaquePng, halfMaskPng, all255MaskPng;
  const mt = <num>[1, 0, 0, 1, 4, 0];

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('studio_pec_g45_');
    redClip = await _colorClip(root, 'red', '0xdd3333');
    greenClip = await _colorClip(root, 'green', '0x33bb44');
    blueClip = await _colorClip(root, 'blue', '0x2244cc');
    greenToneClip = await _colorClip(root, 'green_tone', '0x33bb44', withTone: true);
    transLeftPng = encodeG27Png(_w, _h, halfAlphaLeftZero(), colorType: 6);
    transTopPng = encodeG27Png(_w, _h, halfAlphaTopZero(), colorType: 6);
    opaquePng = encodeG27Png(_w, _h, opaqueRgba(), colorType: 6);
    halfMaskPng = encodeGrayPng(_w, _h, halfMask());
    all255MaskPng = encodeGrayPng(_w, _h, solidMask(255));
  });

  tearDownAll(() async {
    if (root.existsSync()) await root.delete(recursive: true);
  });

  Future<Map<int, Uint8List>> assertThreeWayParity(
    StudioWorkspace w,
    String tag,
    List<int> frames,
  ) async {
    final exp = await _exportCaptures(w, root, tag, frames);
    for (final f in frames) {
      final comp = await _preview(w, f);
      final tp = Uint8List.fromList((await w.previewTimelineAt(_q(f, 30))).rgba);
      final dComp = _maxDiff(comp, exp[f]!);
      final dTp = _maxDiff(tp, exp[f]!);
      expect(dComp, 0, reason: '$tag f$f compositor vs export maxChannelDiff=$dComp');
      expect(dTp, 0, reason: '$tag f$f previewTimelineAt vs export maxChannelDiff=$dTp');
    }
    return exp;
  }

  test('S1: single-track dissolve left leg transparent still + mt (no effects) f12/f15/f18 3-way parity', () async {
    var w = await _singleTrackTransition(root, lib, 'g45-s1', redClip, greenClip, 'dissolve');
    var ids = _trackClipIds(_videoTracks(w).first);
    w = await _makeStill(w, root, lib, 'g45-s1', ids[0], transLeftPng);
    ids = _trackClipIds(_videoTracks(w).first);
    w = await _attachMaskT(w, root, lib, 'g45-s1', [ids[0]], halfMaskPng, transform: mt);
    addTearDown(w.close);
    await assertThreeWayParity(w, 'g45-s1', [12, 15, 18]);
  });

  test('S2: out-of-window frames f2/f28 and right leg f2/f15/f28 3-way parity', () async {
    var wl = await _singleTrackTransition(root, lib, 'g45-s2-l', redClip, greenClip, 'dissolve');
    var idsL = _trackClipIds(_videoTracks(wl).first);
    wl = await _makeStill(wl, root, lib, 'g45-s2-l', idsL[0], transLeftPng);
    idsL = _trackClipIds(_videoTracks(wl).first);
    wl = await _attachMaskT(wl, root, lib, 'g45-s2-l', [idsL[0]], halfMaskPng, transform: mt);
    addTearDown(wl.close);
    await assertThreeWayParity(wl, 'g45-s2-l', [2, 15, 28]);

    var wr = await _singleTrackTransition(root, lib, 'g45-s2-r', redClip, greenClip, 'dissolve');
    var idsR = _trackClipIds(_videoTracks(wr).first);
    wr = await _makeStill(wr, root, lib, 'g45-s2-r', idsR[1], transLeftPng);
    idsR = _trackClipIds(_videoTracks(wr).first);
    wr = await _attachMaskT(wr, root, lib, 'g45-s2-r', [idsR[1]], halfMaskPng, transform: mt);
    addTearDown(wr.close);
    await assertThreeWayParity(wr, 'g45-s2-r', [2, 15, 28]);
  });

  test('S3: left/right leg transparent still + mt + crop/exposure/transform2d & invert=true', () async {
    for (final leg in [0, 1]) {
      for (final fxName in ['crop', 'exposure', 'transform2d']) {
        final id = 'g45-s3-$leg-$fxName';
        var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'dissolve');
        var ids = _trackClipIds(_videoTracks(w).first);
        if (fxName == 'crop') _cropLeft(w, ids[leg], 0.25);
        if (fxName == 'exposure') _exposure(w, ids[leg], 0.6);
        if (fxName == 'transform2d') _transform2d(w, ids[leg]);
        w = await _makeStill(w, root, lib, id, ids[leg], transLeftPng);
        ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMaskT(
          w, root, lib, id, [ids[leg]], halfMaskPng,
          transform: mt,
          invert: fxName == 'crop',
        );
        addTearDown(w.close);
        await assertThreeWayParity(w, id, [2, 15, 28]);
      }
    }
  });

  test('S4: static opacity 0.5 once, G29 palette+tRNS / 16-bit, G31 RGB+tRNS, both legs transparent still + mt', () async {
    var wOp = await _singleTrackTransition(root, lib, 'g45-s4-op', redClip, greenClip, 'dissolve');
    var idsOp = _trackClipIds(_videoTracks(wOp).first);
    _opacity(wOp, idsOp[1], 0.5);
    wOp = await _makeStill(wOp, root, lib, 'g45-s4-op', idsOp[1], transLeftPng);
    idsOp = _trackClipIds(_videoTracks(wOp).first);
    wOp = await _attachMaskT(wOp, root, lib, 'g45-s4-op', [idsOp[1]], all255MaskPng, transform: mt);
    addTearDown(wOp.close);
    final opExp = await assertThreeWayParity(wOp, 'g45-s4-op', [2, 15, 28]);
    final pxOp = _rgbaAt(opExp[28]!, _w, 100, 36);
    expect(pxOp[0], greaterThan(135), reason: 'opacity 0.5 applied once, got R=${pxOp[0]}');
    expect(pxOp[0], lessThan(200), reason: 'opacity 0.5 attenuated, got R=${pxOp[0]}');

    final variants = <(String, Uint8List, bool)>[
      ('pal', paletteTrnsPng(), false),
      ('16bit', rgba16BitPng(), true),
      ('rgbtrns', rgbTrnsPng(), true),
    ];
    for (final (name, png, withCrop) in variants) {
      final id = 'g45-s4-$name';
      var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(w).first);
      if (withCrop) _cropLeft(w, ids[0], 0.25);
      w = await _makeStill(w, root, lib, id, ids[0], png);
      ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMaskT(w, root, lib, id, [ids[0]], halfMaskPng, transform: mt);
      addTearDown(w.close);
      await assertThreeWayParity(w, id, [2, 15, 28]);
    }

    var wb = await _singleTrackTransition(root, lib, 'g45-s4-both', redClip, greenClip, 'dissolve');
    var idsB = _trackClipIds(_videoTracks(wb).first);
    wb = await _makeStill(wb, root, lib, 'g45-s4-both', idsB[0], transLeftPng);
    wb = await _makeStill(wb, root, lib, 'g45-s4-both', idsB[1], transTopPng);
    idsB = _trackClipIds(_videoTracks(wb).first);
    wb = await _attachMaskT(wb, root, lib, 'g45-s4-both', [idsB[0], idsB[1]], halfMaskPng, transform: mt);
    addTearDown(wb.close);
    await assertThreeWayParity(wb, 'g45-s4-both', [2, 15, 28]);
  });

  test('S5: pixel geometry (transparent black, mask transform shift, visible color, alpha=255)', () async {
    const mtShift = <num>[1, 0, 0, 1, 16, 0];
    var w = await _singleTrackTransition(root, lib, 'g45-s5', redClip, greenClip, 'dissolve');
    var ids = _trackClipIds(_videoTracks(w).first);
    w = await _makeStill(w, root, lib, 'g45-s5', ids[0], transLeftPng);
    ids = _trackClipIds(_videoTracks(w).first);
    w = await _attachMaskT(w, root, lib, 'g45-s5', [ids[0]], halfMaskPng, transform: mtShift);
    addTearDown(w.close);
    final exp = await assertThreeWayParity(w, 'g45-s5', [2, 15]);

    final f2 = exp[2]!;
    final pTrans = _rgbaAt(f2, _w, 20, 36);
    expect(pTrans[0], lessThan(12));
    expect(pTrans[1], lessThan(12));
    expect(pTrans[2], lessThan(12));
    expect(pTrans[3], 255);
    final pMasked = _rgbaAt(f2, _w, 70, 36);
    expect(pMasked[0], lessThan(12), reason: 'shifted mask should hide x=70, got $pMasked');
    expect(pMasked[3], 255);
    final pVis = _rgbaAt(f2, _w, 100, 36);
    expect(pVis[0], greaterThan(180), reason: 'visible red at x=100, got $pVis');
    expect(pVis[1], lessThan(70));
    expect(pVis[3], 255);

    for (final buf in [f2, exp[15]!]) {
      for (var i = 3; i < buf.length; i += 4) {
        expect(buf[i], 255);
      }
    }
  });

  test('S6: invariants (opaque still parity, identity mt parity, all255 vs G44 no-mask, upper-track & base-track dissolve)', () async {
    var wOpq = await _singleTrackTransition(root, lib, 'g45-s6-opq', redClip, greenClip, 'dissolve');
    var idsOpq = _trackClipIds(_videoTracks(wOpq).first);
    _cropLeft(wOpq, idsOpq[0], 0.25);
    wOpq = await _makeStill(wOpq, root, lib, 'g45-s6-opq', idsOpq[0], opaquePng);
    idsOpq = _trackClipIds(_videoTracks(wOpq).first);
    wOpq = await _attachMaskT(wOpq, root, lib, 'g45-s6-opq', [idsOpq[0]], halfMaskPng, transform: mt);
    addTearDown(wOpq.close);
    await assertThreeWayParity(wOpq, 'g45-s6-opq', [2, 15, 28]);

    var wId = await _singleTrackTransition(root, lib, 'g45-s6-id', redClip, greenClip, 'dissolve');
    var idsId = _trackClipIds(_videoTracks(wId).first);
    _cropLeft(wId, idsId[0], 0.25);
    wId = await _makeStill(wId, root, lib, 'g45-s6-id', idsId[0], transLeftPng);
    idsId = _trackClipIds(_videoTracks(wId).first);
    wId = await _attachMaskT(wId, root, lib, 'g45-s6-id', [idsId[0]], halfMaskPng,
        transform: const [1, 0, 0, 1, 0, 0]);
    addTearDown(wId.close);
    await assertThreeWayParity(wId, 'g45-s6-id', [2, 15, 28]);

    var wNoMask = await _singleTrackTransition(root, lib, 'g45-s6-nomask', redClip, greenClip, 'dissolve');
    var idsNM = _trackClipIds(_videoTracks(wNoMask).first);
    wNoMask = await _makeStill(wNoMask, root, lib, 'g45-s6-nomask', idsNM[0], transLeftPng);
    addTearDown(wNoMask.close);
    final expNoMask = await assertThreeWayParity(wNoMask, 'g45-s6-nomask', [2, 15]);

    var wAll255 = await _singleTrackTransition(root, lib, 'g45-s6-all255', redClip, greenClip, 'dissolve');
    var ids255 = _trackClipIds(_videoTracks(wAll255).first);
    wAll255 = await _makeStill(wAll255, root, lib, 'g45-s6-all255', ids255[0], transLeftPng);
    ids255 = _trackClipIds(_videoTracks(wAll255).first);
    wAll255 = await _attachMaskT(wAll255, root, lib, 'g45-s6-all255', [ids255[0]], all255MaskPng, transform: mt);
    addTearDown(wAll255.close);
    final expAll255 = await assertThreeWayParity(wAll255, 'g45-s6-all255', [2, 15]);
    expect(_maxDiff(expNoMask[2]!, expAll255[2]!), 0, reason: 'all255 vs G44 no-mask f2');
    expect(_maxDiff(expNoMask[15]!, expAll255[15]!), 0, reason: 'all255 vs G44 no-mask f15');

    for (final withCrop in [false, true]) {
      final id = 'g45-s6-upper-$withCrop';
      var wu = await _videoProject(root, lib, id, [blueClip, redClip, greenClip]);
      final u = _setupUpperTransition(wu, 'dissolve');
      if (withCrop) _cropLeft(wu, u.upperLeftId, 0.25);
      wu = await _makeStill(wu, root, lib, id, u.upperLeftId, transLeftPng);
      wu = await _attachMaskT(wu, root, lib, id, [u.upperLeftId], halfMaskPng, transform: mt);
      addTearDown(wu.close);
      await assertThreeWayParity(wu, id, [2, 15, 28]);
    }

    {
      const id = 'g45-s6-base';
      var wb = await _videoProject(root, lib, id, [redClip, greenClip, blueClip]);
      final b = _setupBaseDissolveWithUpperTrack(wb);
      wb = await _makeStill(wb, root, lib, id, b.baseLeftId, transLeftPng);
      wb = await _attachMaskT(wb, root, lib, id, [b.baseLeftId], halfMaskPng, transform: mt);
      addTearDown(wb.close);
      await assertThreeWayParity(wb, id, [2, 15, 28]);
    }
  });

  test('S7: fail-closed (wipe HANDLE_UNAVAILABLE, keyframes, singular, size mismatch, undeterminable, corrupt mask)', () async {
    Future<void> expectBoth(StudioWorkspace w, String tag, int f, String code) async {
      final tp = await _codeOf(() => w.previewTimelineAt(_q(f, 30)));
      final ex = await _codeOf(() => _exportCaptures(w, root, tag, [f]));
      expect(tp, code, reason: '$tag f$f previewTimelineAt');
      expect(ex, code, reason: '$tag f$f export');
    }

    for (final (name, png) in [('trans', transLeftPng), ('opq', opaquePng)]) {
      final id = 'g45-s7-wipe-$name';
      var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'wipe');
      var ids = _trackClipIds(_videoTracks(w).first);
      _cropLeft(w, ids[0], 0.25);
      w = await _makeStill(w, root, lib, id, ids[0], png);
      ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMaskT(w, root, lib, id, [ids[0]], halfMaskPng, transform: mt);
      addTearDown(w.close);
      await expectBoth(w, id, 15, 'HANDLE_UNAVAILABLE');
    }

    {
      const id = 'g45-s7-upper-wipe';
      var wu = await _videoProject(root, lib, id, [blueClip, redClip, greenClip]);
      final u = _setupUpperTransition(wu, 'wipe');
      wu = await _makeStill(wu, root, lib, id, u.upperLeftId, transLeftPng);
      wu = await _attachMaskT(wu, root, lib, id, [u.upperLeftId], halfMaskPng, transform: mt);
      addTearDown(wu.close);
      await expectBoth(wu, id, 15, 'HANDLE_UNAVAILABLE');
    }

    {
      const id = 'g45-s7-kf';
      var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(w).first);
      w = await _makeStill(w, root, lib, id, ids[0], transLeftPng);
      ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMaskT(
        w, root, lib, id, [ids[0]], halfMaskPng,
        transform: mt,
        keyframes: [
          {
            'id': const Uuid().v7(),
            'param': 'invert',
            'localTime': Q.of(0).toJson(),
            'value': 1,
            'interpolation': 'hold',
            'easing': null,
          },
        ],
      );
      addTearDown(w.close);
      await expectBoth(w, id, 15, 'UNSUPPORTED_EDIT_TECHNIQUE');
    }

    {
      const id = 'g45-s7-sing';
      var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(w).first);
      w = await _makeStill(w, root, lib, id, ids[0], transLeftPng);
      ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMaskT(w, root, lib, id, [ids[0]], halfMaskPng,
          transform: const [0, 0, 0, 0, 0, 0]);
      addTearDown(w.close);
      await expectBoth(w, id, 15, 'UNSUPPORTED_EDIT_TECHNIQUE');
    }

    {
      const id = 'g45-s7-msize';
      final smallMask = encodeGrayPng(64, 36, halfMask(64, 36));
      var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(w).first);
      w = await _makeStill(w, root, lib, id, ids[0], transLeftPng);
      ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMaskT(w, root, lib, id, [ids[0]], smallMask, transform: mt);
      addTearDown(w.close);
      // PEC G53 migration: transition leg transparent still + 64x36 mask
      // admitted; three-way preview == export.
      await assertThreeWayParity(w, id, [15]);
    }

    {
      const id = 'g45-s7-interlaced';
      final interlaced = encodeG27Png(_w, _h, halfAlphaLeftZero(), colorType: 6, interlace: 1);
      var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(w).first);
      _cropLeft(w, ids[0], 0.25);
      w = await _makeStill(w, root, lib, id, ids[0], interlaced);
      ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMaskT(w, root, lib, id, [ids[0]], halfMaskPng, transform: mt);
      addTearDown(w.close);
      await expectBoth(w, id, 15, 'UNSUPPORTED_EDIT_TECHNIQUE');
    }

    {
      const id = 'g45-s7-corrupt';
      final badMask = encodeGrayPng(_w, _h, halfMask(), corruptCrc: true);
      var w = await _singleTrackTransition(root, lib, id, redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(w).first);
      w = await _makeStill(w, root, lib, id, ids[0], transLeftPng);
      ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMaskT(w, root, lib, id, [ids[0]], badMask, transform: mt);
      addTearDown(w.close);
      final tp = await _codeOf(() => w.previewTimelineAt(_q(15, 30)));
      final ex = await _codeOf(() => _exportCaptures(w, root, id, [15]));
      expect(tp, isNot('NO_ERROR'));
      expect(ex, tp);
    }
  });

  test('S8: program audio PCM byte-for-byte parity with vs without transparent still + mt dissolve', () async {
    var wPlain = await _singleTrackTransition(root, lib, 'g45-s8-plain', redClip, greenToneClip, 'dissolve');
    var idsP = _trackClipIds(_videoTracks(wPlain).first);
    wPlain = await _makeStill(wPlain, root, lib, 'g45-s8-plain', idsP[0], transLeftPng);
    addTearDown(wPlain.close);
    final pcmPlain = await captureExportProgramPcm(() async {
      await _exportCaptures(wPlain, root, 'g45-s8-plain', [15], includeAudio: true);
    });

    var wG45 = await _singleTrackTransition(root, lib, 'g45-s8-g45', redClip, greenToneClip, 'dissolve');
    var ids = _trackClipIds(_videoTracks(wG45).first);
    wG45 = await _makeStill(wG45, root, lib, 'g45-s8-g45', ids[0], transLeftPng);
    ids = _trackClipIds(_videoTracks(wG45).first);
    wG45 = await _attachMaskT(wG45, root, lib, 'g45-s8-g45', [ids[0]], halfMaskPng, transform: mt);
    addTearDown(wG45.close);
    final pcmG45 = await captureExportProgramPcm(() async {
      await _exportCaptures(wG45, root, 'g45-s8-g45', [15], includeAudio: true);
    });

    // ignore: avoid_print
    print('G45 S8 PCM bytes plain=${pcmPlain.length} g45=${pcmG45.length}');
    expect(pcmPlain.length, greaterThan(0));
    expect(_bytesEqual(pcmPlain, pcmG45), isTrue);
  });
}
