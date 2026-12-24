import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G41 SDK end-to-end tests (S1-S8): non-identity, invertible, static
/// mask.transform together with non-identity static same-clip crop /
/// transform2d / colorBasic inside dissolve
/// and 8 non-dissolve transition windows, preview == real exportVideo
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

Uint8List encodePng(
  int w,
  int h,
  List<int> gray, {
  int bitDepth = 8,
  int colorType = 0,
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
  ihdr.add([bitDepth, colorType, 0, 0, 0]);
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

Uint8List encodeRgbaPng(int w, int h, List<int> rgba) {
  const bpp = 4;
  final rowBytes = w * bpp;
  final raw = BytesBuilder();
  var prev = List<int>.filled(rowBytes, 0);
  for (var y = 0; y < h; y++) {
    final row = rgba.sublist(y * rowBytes, (y + 1) * rowBytes);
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
  ihdr.add([8, 6, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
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

Future<StudioWorkspace> _importVideos(
  Directory root,
  String lib,
  String id,
  List<File> seeds,
) async {
  final w = _open(root, lib, id)..openDemo();
  for (final f in seeds) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  return w;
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
  return rgba.rgba;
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

Future<StudioWorkspace> _singleTrackTransition(
  Directory root,
  String lib,
  String id,
  File a,
  File b,
  String kind,
) async {
  final w = await _importVideos(root, lib, id, [a, b]);
  final ids0 = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(ids0[0], 'out', _q(-1, 2)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'in', _q(3, 10)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'out', _q(-1, 5)),
      expectedRevision: w.current.revision);
  final right = buildClipboard(w.current, [ids0[1]]);
  w.edit(DeleteClip(ids0[1], ripple: false),
      expectedRevision: w.current.revision);
  w.edit(PasteClips(right, at: _q(1, 2)), expectedRevision: w.current.revision);
  final ids = _trackClipIds(_videoTracks(w).first);
  w.edit(_transitionOp(kind, ids[0], ids[1]),
      expectedRevision: w.current.revision);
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
  final ul =
      _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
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
  final up =
      _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(
      SetClipTransform(
          up, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
      expectedRevision: w.current.revision);
  return (bottomLeftId: bl, bottomRightId: br, upperClipId: up);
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
  final asset = (raw['assets'] as List)
      .cast<Map>()
      .singleWhere((a) => a['id'] == assetId);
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

Future<StudioWorkspace> _attachMaskT(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  List<String> clipIds,
  Uint8List png, {
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  bool invert = false,
  List<dynamic>? keyframes,
}) async {
  final hash = rawBytesHash(png);
  await w.putVerifiedBlob(hash, png);
  final d = w.current.toJson();
  if (!(d['blobs'] as List).cast<Map>().any((b) => b['hash'] == hash)) {
    (d['blobs'] as List).add({
      'hash': hash,
      'bytes': '${png.length}',
      'mime': 'image/png',
      'packagePath': 'assets/g41-mask.png',
      'role': 'mask',
    });
  }
  var n = 0;
  for (final cid in clipIds) {
    final eid = 'g41-mask-${n++}-${cid.substring(cid.length - 6)}';
    (d['effects'] as List).add({
      'id': eid,
      'version': '1',
      'owner': {'kind': 'clip', 'id': cid},
      'pluginVersion': '1.0.0',
      'enabled': true,
      'keyframes': keyframes ?? <dynamic>[],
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

void main() {
  final lib = _mediaLibrary();
  final halfPng = encodePng(_w, _h, halfMask());
  final gradPng = encodePng(_w, _h, gradientMask());

  late Directory sharedRoot;
  late File redClip, greenClip, blueClip, redToneClip;

  setUpAll(() async {
    sharedRoot = await Directory.systemTemp.createTemp('g41-shared-media-');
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
    final d = await Directory.systemTemp.createTemp('g41-$tag-');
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
  void allThree(StudioWorkspace w, String cid) {
    cropLeft(w, cid);
    rotate(w, cid, 20);
    exposure(w, cid, 0.5);
  }

  Future<Uint8List> bothSides(
      StudioWorkspace w, Directory root, String tag, int frame) async {
    final pre = await _preview(w, frame);
    final exp = (await _exportCaptures(w, root, tag, [frame]))[frame]!;
    expect(_bytesEqual(pre, exp), isTrue,
        reason: '$tag f$frame preview != export');
    return pre;
  }

  Future<(String, String)> bothCodes(
      StudioWorkspace w, Directory root, String tag, int frame) async {
    final p = await _codeOf(() => _preview(w, frame));
    final e = await _codeOf(() => _exportCaptures(w, root, tag, [frame]));
    return (p, e);
  }

  Future<void> checkFrames(
      StudioWorkspace w, Directory root, String tag, List<int> frames) async {
    final caps = await _exportCaptures(w, root, tag, frames);
    for (final f in frames) {
      final pre = await _preview(w, f);
      expect(_bytesEqual(pre, caps[f]!), isTrue,
          reason: '$tag f$f preview != export');
    }
  }

  const mt = <num>[1, 0, 0, 1, 4, 0];

  group(
      'PEC G41 SDK: transition-window non-identity static mask.transform + non-identity static same-clip effects',
      () {
    test(
        'S1: dissolve, left leg video mt [1,0,0,1,4,0] + crop left 0.25: f15 both succeed, preview == export, equals shifted-mask G37',
        () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s1');

      var w = await _singleTrackTransition(
          root, lib, 's1-mt', redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(w).first);
      cropLeft(w, ids[0]);
      w = await _attachMaskT(w, root, lib, 's1-mt', [ids[0]], halfPng,
          transform: mt);
      addTearDown(w.close);
      final pre = await bothSides(w, root, 's1-mt', 15);
      await bothSides(w, root, 's1-mt-out', 2);

      final shiftedHalf = encodePng(_w, _h, [
        for (var y = 0; y < _h; y++)
          for (var x = 0; x < _w; x++)
            ((x - 4) < 0 || (x - 4) >= _w)
                ? 0
                : ((x - 4) < _w ~/ 2 ? 0 : 255),
      ]);
      var ref = await _singleTrackTransition(
          root, lib, 's1-g37', redClip, greenClip, 'dissolve');
      final refIds = _trackClipIds(_videoTracks(ref).first);
      cropLeft(ref, refIds[0]);
      ref = await _attachMaskT(
          ref, root, lib, 's1-g37', [refIds[0]], shiftedHalf);
      addTearDown(ref.close);
      final ref15 = await bothSides(ref, root, 's1-g37', 15);

      expect(_bytesEqual(pre, ref15), isTrue,
          reason: 'S1 integer-translated mask + crop must equal shifted-mask G37');

      // Crop must actually change the output relative to G39 (mt, no crop).
      var g39 = await _singleTrackTransition(
          root, lib, 's1-g39', redClip, greenClip, 'dissolve');
      ids = _trackClipIds(_videoTracks(g39).first);
      g39 = await _attachMaskT(g39, root, lib, 's1-g39', [ids[0]], halfPng,
          transform: mt);
      addTearDown(g39.close);
      final g3915 = await bothSides(g39, root, 's1-g39', 15);
      expect(_bytesEqual(pre, g3915), isFalse,
          reason: 'S1 non-identity crop must change the leg output');
    });

    test(
        'S2: dissolve, right leg and both legs mt + scale / exposure, invert=true: f15 and outside f2/f28 succeed and match',
        () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s2');

      var wr = await _singleTrackTransition(
          root, lib, 's2-right', redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(wr).first);
      scaleHalf(wr, ids[1]);
      wr = await _attachMaskT(wr, root, lib, 's2-right', [ids[1]], halfPng,
          transform: const [2, 0, 0, 1, 0, 0], invert: true);
      addTearDown(wr.close);
      for (final f in [2, 15, 28]) {
        await bothSides(wr, root, 's2-right-f$f', f);
      }

      var wb = await _singleTrackTransition(
          root, lib, 's2-both', redClip, greenClip, 'dissolve');
      ids = _trackClipIds(_videoTracks(wb).first);
      exposure(wb, ids[0]);
      scaleHalf(wb, ids[1]);
      wb = await _attachMaskT(wb, root, lib, 's2-both', [ids[0]], halfPng,
          transform: const [2, 0, 0, 1, 0, 0]);
      wb = await _attachMaskT(wb, root, lib, 's2-both', [ids[1]], halfPng,
          transform: const [2, 0, 0, 2, 0, 0], invert: true);
      addTearDown(wb.close);
      for (final f in [2, 15, 28]) {
        await bothSides(wb, root, 's2-both-f$f', f);
      }
    });

    test(
        'S3: dissolve, rotation + translation and shear mt + combined effects; gradient mask soft edge',
        () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s3');

      final rad = 30.0 * math.pi / 180.0;
      final c = math.cos(rad), s = math.sin(rad);
      var wRot = await _singleTrackTransition(
          root, lib, 's3-rot', redClip, greenClip, 'dissolve');
      var ids = _trackClipIds(_videoTracks(wRot).first);
      cropLeft(wRot, ids[0]);
      exposure(wRot, ids[0], 0.5);
      wRot = await _attachMaskT(wRot, root, lib, 's3-rot', [ids[0]], halfPng,
          transform: [c, s, -s, c, 20.0, -10.0]);
      addTearDown(wRot.close);
      final rot15 = await bothSides(wRot, root, 's3-rot', 15);
      await bothSides(wRot, root, 's3-rot-out', 2);
      final topR = _rgbaAt(rot15, _w, _w ~/ 2, 4)[0];
      final botR = _rgbaAt(rot15, _w, _w ~/ 2, _h - 5)[0];
      expect(topR, isNot(botR),
          reason: 'S3 rotated mask edge must differ between top and bottom');

      var wShear = await _singleTrackTransition(
          root, lib, 's3-shear', redClip, greenClip, 'dissolve');
      ids = _trackClipIds(_videoTracks(wShear).first);
      allThree(wShear, ids[1]);
      wShear = await _attachMaskT(
          wShear, root, lib, 's3-shear', [ids[1]], gradPng,
          transform: const [1, 0.25, 0.15, 1, 2, -2]);
      addTearDown(wShear.close);
      await bothSides(wShear, root, 's3-shear', 15);
      await bothSides(wShear, root, 's3-shear-out', 28);
    });

    test(
        'S4: 8 non-dissolve transitions (left, right, both legs) video mt + non-identity effects: f15 and outside frames succeed and match',
        () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s4');

      for (final kind in _allEight) {
        var wl = await _singleTrackTransition(
            root, lib, 's4-l-$kind', redClip, greenClip, kind);
        var ids = _trackClipIds(_videoTracks(wl).first);
        cropLeft(wl, ids[0]);
        wl = await _attachMaskT(wl, root, lib, 's4-l-$kind', [ids[0]], halfPng,
            transform: mt);
        addTearDown(wl.close);
        await checkFrames(wl, root, 's4-l-$kind', [2, 15]);

        var wr = await _singleTrackTransition(
            root, lib, 's4-r-$kind', redClip, greenClip, kind);
        ids = _trackClipIds(_videoTracks(wr).first);
        exposure(wr, ids[1]);
        wr = await _attachMaskT(wr, root, lib, 's4-r-$kind', [ids[1]], halfPng,
            transform: const [2, 0, 0, 1, 0, 0], invert: true);
        addTearDown(wr.close);
        await checkFrames(wr, root, 's4-r-$kind', [15, 28]);

        var wb = await _singleTrackTransition(
            root, lib, 's4-b-$kind', redClip, greenClip, kind);
        ids = _trackClipIds(_videoTracks(wb).first);
        scaleHalf(wb, ids[0]);
        cropLeft(wb, ids[1], 0.2);
        wb = await _attachMaskT(
            wb, root, lib, 's4-b-$kind', [ids[0], ids[1]], halfPng,
            transform: mt);
        addTearDown(wb.close);
        await checkFrames(wb, root, 's4-b-$kind', [15]);
      }
    }, timeout: const Timeout(Duration(minutes: 4)));

    test(
        'S5: dissolve, left/right leg opaque still mt + non-identity effects: both succeed and match',
        () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s5');
      final opaque = encodeRgbaPng(_w, _h, opaqueRgba());

      for (final leg in [0, 1]) {
        final id = 's5-still-$leg';
        var w = await _singleTrackTransition(
            root, lib, id, redClip, greenClip, 'dissolve');
        var ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[leg]);
        exposure(w, ids[leg], 0.5);
        w = await _makeStill(w, root, lib, id, ids[leg], opaque);
        ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMaskT(w, root, lib, id, [ids[leg]], halfPng,
            transform: mt);
        addTearDown(w.close);
        await bothSides(w, root, '$id-f15', 15);
        await bothSides(w, root, '$id-out', leg == 0 ? 2 : 28);
      }
    });

    test(
        'S6: multi-track bottom visible track dissolve & wipe, leg mt + non-identity effects + opacity 0.5: succeed and match, opacity applied once; upper track dissolve/wipe regression',
        () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s6');

      // Upper track transition regression (dissolve & wipe), already
      // consistent before G41.
      for (final kind in ['dissolve', 'wipe']) {
        var wu = await _importVideos(
            root, lib, 's6-up-$kind', [blueClip, redClip, greenClip]);
        final u = _setupUpperTransition(wu, kind);
        wu.edit(SetClipOpacity(u.upperLeftId, 0.5),
            expectedRevision: wu.current.revision);
        cropLeft(wu, u.upperLeftId);
        wu = await _attachMaskT(
            wu, root, lib, 's6-up-$kind', [u.upperLeftId], halfPng,
            transform: mt);
        addTearDown(wu.close);
        final c = await bothCodes(wu, root, 's6-up-probe-$kind', 15);
        // ignore: avoid_print
        print('G41 S6 upper $kind f15 preview=${c.$1} export=${c.$2}');
        expect(c.$1, 'NO_ERROR', reason: 'S6 upper $kind preview');
        expect(c.$2, 'NO_ERROR', reason: 'S6 upper $kind export');
        await bothSides(wu, root, 's6-up-$kind', 15);
      }

      // Bottom visible track transition (dissolve & wipe)
      for (final kind in ['dissolve', 'wipe']) {
        var wb = await _importVideos(
            root, lib, 's6-bot-$kind', [redClip, greenClip, blueClip]);
        final b = _setupBottomTransition(wb, kind);
        wb.edit(SetClipOpacity(b.bottomRightId, 0.5),
            expectedRevision: wb.current.revision);
        cropLeft(wb, b.bottomRightId);
        wb = await _attachMaskT(
            wb, root, lib, 's6-bot-$kind', [b.bottomRightId], halfPng,
            transform: mt);
        addTearDown(wb.close);
        final pb = await bothSides(wb, root, 's6-bot-$kind', 15);

        var wn = await _importVideos(
            root, lib, 's6-botn-$kind', [redClip, greenClip, blueClip]);
        final bn = _setupBottomTransition(wn, kind);
        wn.edit(SetClipOpacity(bn.bottomRightId, 0.5),
            expectedRevision: wn.current.revision);
        cropLeft(wn, bn.bottomRightId);
        addTearDown(wn.close);
        final pbn = await bothSides(wn, root, 's6-botn-$kind', 15);
        expect(_bytesEqual(pb, pbn), isFalse,
            reason: 'S6 bottom $kind mask must change output');
        final got = _rgbaAt(pb, _w, 120, _h ~/ 2);
        final want = _rgbaAt(pbn, _w, 120, _h ~/ 2);
        for (var ch = 0; ch < 4; ch++) {
          expect((got[ch] - want[ch]).abs(), lessThanOrEqualTo(2),
              reason:
                  'S6 bottom $kind opacity applied once at x=120: got=$got want=$want');
        }
      }
    });

    test('S7: fail-closed boundaries and regressions', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s7');

      Future<void> expectRefused(
          String tag, StudioWorkspace w, int frame, String want) async {
        final c = await bothCodes(w, root, tag, frame);
        expect(c.$1, want, reason: '$tag preview');
        expect(c.$2, want, reason: '$tag export');
      }

      // 1. PEC G45 migration (plan §4): transparent still + mt + non-identity
      // effects on dissolve now succeeds inside & outside window (f2 / f15 / f28)
      // with preview == export byte-for-byte.
      {
        final trans = encodeRgbaPng(_w, _h, halfAlpha());
        var w = await _singleTrackTransition(
            root, lib, 's7-trans', redClip, greenClip, 'dissolve');
        var ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _makeStill(w, root, lib, 's7-trans', ids[0], trans);
        ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMaskT(w, root, lib, 's7-trans', [ids[0]], halfPng,
            transform: mt);
        addTearDown(w.close);
        final exp = await _exportCaptures(w, root, 's7-trans-g45', [2, 15, 28]);
        for (final f in [2, 15, 28]) {
          final pre = await _preview(w, f);
          final tl = await w.previewTimelineAt(_q(f, 30));
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'g41 s7-trans f$f preview == export');
          expect(_bytesEqual(tl.rgba, exp[f]!), isTrue, reason: 'g41 s7-trans f$f previewTimelineAt == export');
        }
      }

      // 2. Non-dissolve still leg + mt + effects -> HANDLE_UNAVAILABLE on both sides
      {
        final opaque = encodeRgbaPng(_w, _h, opaqueRgba());
        var w = await _singleTrackTransition(
            root, lib, 's7-wipe-still', redClip, greenClip, 'wipe');
        var ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _makeStill(w, root, lib, 's7-wipe-still', ids[0], opaque);
        ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMaskT(
            w, root, lib, 's7-wipe-still', [ids[0]], halfPng,
            transform: mt);
        addTearDown(w.close);
        await expectRefused('s7-wipe-still-f15', w, 15, 'HANDLE_UNAVAILABLE');
      }

      // 3. Singular matrix + crop
      {
        var w = await _singleTrackTransition(
            root, lib, 's7-singular', redClip, greenClip, 'dissolve');
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _attachMaskT(w, root, lib, 's7-singular', [ids[0]], halfPng,
            transform: const [1, 2, 2, 4, 0, 0]);
        addTearDown(w.close);
        await expectRefused('s7-singular', w, 15, 'UNSUPPORTED_EDIT_TECHNIQUE');
      }

      // 4. Mask keyframes + crop
      {
        var w = await _singleTrackTransition(
            root, lib, 's7-mkf', redClip, greenClip, 'dissolve');
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _attachMaskT(
          w,
          root,
          lib,
          's7-mkf',
          [ids[0]],
          halfPng,
          transform: mt,
          keyframes: [
            {
              'id': 'g41-s7-mkf',
              'param': 'invert',
              'localTime': {'n': '0', 'd': 1},
              'value': 1,
              'interpolation': 'hold',
              'easing': null,
            },
          ],
        );
        addTearDown(w.close);
        await expectRefused('s7-mkf', w, 15, 'UNSUPPORTED_EDIT_TECHNIQUE');
      }

      // 5. PEC G48 migration: effect keyframes + non-identity mask.transform
      // on transition leg is now admitted with preview == export parity.
      {
        var w = await _singleTrackTransition(
            root, lib, 's7-ekf', redClip, greenClip, 'dissolve');
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0], 0.25);
        w = await _attachMaskT(w, root, lib, 's7-ekf', [ids[0]], halfPng,
            transform: mt);
        final d = w.current.toJson();
        (d['effects'] as List)
            .cast<Map>()
            .singleWhere((e) => e['type'] == 'crop')['keyframes'] = [
          {
            'id': 'g41-s7-ekf',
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
        w = _open(root, lib, 's7-ekf')..openDemo();
        addTearDown(w.close);
        final c = await bothCodes(w, root, 's7-ekf', 15);
        expect(c.$1, 'NO_ERROR');
        expect(c.$2, 'NO_ERROR');
        await bothSides(w, root, 's7-ekf-parity', 15);
      }

      // 6. Mask size mismatch (64x36) + crop
      {
        var w = await _singleTrackTransition(
            root, lib, 's7-size', redClip, greenClip, 'wipe');
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _attachMaskT(
          w,
          root,
          lib,
          's7-size',
          [ids[0]],
          encodePng(64, 36, halfMask(64, 36)),
          transform: mt,
        );
        addTearDown(w.close);
        // PEC G53 migration: 64x36 mask on transition leg admitted;
        // preview == export.
        await bothSides(w, root, 's7-size-parity', 15);
      }

      // 7. Corrupt mask PNG + crop -> same non-NO_ERROR code on both sides
      {
        var w = await _singleTrackTransition(
            root, lib, 's7-corrupt', redClip, greenClip, 'dissolve');
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _attachMaskT(
          w,
          root,
          lib,
          's7-corrupt',
          [ids[0]],
          encodePng(_w, _h, halfMask(), corruptCrc: true),
          transform: mt,
        );
        addTearDown(w.close);
        final c = await bothCodes(w, root, 's7-corrupt', 15);
        expect(c.$1, isNot('NO_ERROR'));
        expect(c.$2, c.$1);
      }

      // 8. G39 regression: mt + static opacity 0.5 (no crop etc.)
      for (final kind in ['dissolve', 'zoom']) {
        var w = await _singleTrackTransition(
            root, lib, 's7-g39op-$kind', redClip, greenClip, kind);
        final ids = _trackClipIds(_videoTracks(w).first);
        w.edit(SetClipOpacity(ids[0], 0.5),
            expectedRevision: w.current.revision);
        w = await _attachMaskT(w, root, lib, 's7-g39op-$kind', [ids[0]], halfPng,
            transform: mt);
        addTearDown(w.close);
        await checkFrames(w, root, 's7-g39op-$kind', [2, 15]);
      }

      // 9. Regressions: G30 dissolve / G32 wipe + G26 mask; G37 dissolve + G26 mask + crop;
      //    G39 dissolve + mt (identity effects)
      for (final kind in ['dissolve', 'wipe']) {
        var w = await _singleTrackTransition(
            root, lib, 's7-reg-$kind', redClip, greenClip, kind);
        final ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMaskT(w, root, lib, 's7-reg-$kind', [ids[0]], halfPng);
        addTearDown(w.close);
        await bothSides(w, root, 's7-reg-$kind', 15);
      }
      {
        var w = await _singleTrackTransition(
            root, lib, 's7-reg-g37', redClip, greenClip, 'dissolve');
        final ids = _trackClipIds(_videoTracks(w).first);
        cropLeft(w, ids[0]);
        w = await _attachMaskT(w, root, lib, 's7-reg-g37', [ids[0]], halfPng);
        addTearDown(w.close);
        await bothSides(w, root, 's7-reg-g37', 15);
      }
      {
        var w = await _singleTrackTransition(
            root, lib, 's7-reg-g39', redClip, greenClip, 'dissolve');
        final ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMaskT(w, root, lib, 's7-reg-g39', [ids[0]], halfPng,
            transform: mt);
        addTearDown(w.close);
        await bothSides(w, root, 's7-reg-g39', 15);
      }
      // G36 / G38 regression outside transitions: single clip mt (+ crop)
      // is covered by the G36 / G38 suites run in the regression set.
    });

    test(
        'S8: program audio PCM unchanged with/without leg mt + non-identity effects in a transition',
        () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = await tempDir('s8');

      Future<Uint8List> pcm(String id, bool masked) async {
        final stillL = encodeRgbaPng(_w, _h, opaqueRgba());
        final stillR = encodeRgbaPng(_w, _h, opaqueRightRgba());
        var w = await _importVideos(
            root, lib, id, [redToneClip, blueClip, greenClip]);
        final u = _setupUpperTransition(w, 'dissolve');
        if (masked) {
          cropLeft(w, u.upperLeftId);
          exposure(w, u.upperLeftId, 0.5);
        }
        w = await _makeStill(w, root, lib, id, u.upperLeftId, stillL);
        w = await _makeStill(w, root, lib, id, u.upperRightId, stillR);
        if (masked) {
          w = await _attachMaskT(
            w,
            root,
            lib,
            id,
            [u.upperLeftId],
            halfPng,
            transform: mt,
          );
        }
        addTearDown(w.close);
        return captureExportProgramPcm(() async {
          await _exportCaptures(w, root, id, [15], includeAudio: true);
        });
      }

      final a = await pcm('s8-nomask', false);
      final b = await pcm('s8-mask', true);
      // ignore: avoid_print
      print('G41 S8 PCM bytes noMask=${a.length} withMask=${b.length}');
      expect(a.length, greaterThan(0));
      expect(_bytesEqual(a, b), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
