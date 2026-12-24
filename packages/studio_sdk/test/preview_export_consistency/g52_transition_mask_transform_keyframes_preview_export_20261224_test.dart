import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G52 (helpers reused from G51 test fixtures) SDK end-to-end tests (S1-S8): clip mask own `transform` keyframes
/// (hold / linear) + decodable transparent still (G27 / G29 / G31 subsets),
/// with or without active same-clip crop / transform2d / colorBasic effects, non-transition legs.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const int _w = 128, _h = 72;
const List<num> _idTf = [1, 0, 0, 1, 0, 0];

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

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

StudioWorkspace _open(Directory root, String lib, String id) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db_$id',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media_$id',
    );

Future<File> _colorClip(
  Directory root,
  String name,
  String color, {
  bool withTone = false,
}) async {
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v',
    'error',
    '-y',
    '-f',
    'lavfi',
    '-i',
    'color=c=$color:s=${_w}x$_h:r=30:d=1',
    if (withTone) ...[
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:sample_rate=48000:duration=1',
    ],
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v',
    'libx264',
    '-pix_fmt',
    'yuv420p',
    '-color_primaries',
    'bt709',
    '-color_trc',
    'bt709',
    '-colorspace',
    'bt709',
    '-color_range',
    'tv',
    if (withTone) ...['-c:a', 'aac', '-ar', '48000', '-ac', '2'] else '-an',
    f.path,
  ];
  final r = await Process.run('ffmpeg', args);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

// ---- Minimal PNG writers (test fixture only) -------------------------------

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

void _chunk(
  BytesBuilder b,
  String type,
  List<int> data, {
  bool corruptCrc = false,
}) {
  _u32(b, data.length);
  final td = [...ascii.encode(type), ...data];
  b.add(td);
  _u32(b, corruptCrc ? (_crc32(td) ^ 0x1) : _crc32(td));
}

Uint8List _encodeGrayPng(
  int w,
  int h,
  List<int> gray, {
  bool corruptCrc = false,
}) {
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(gray.sublist(y * w, (y + 1) * w));
  }
  final out = BytesBuilder()
    ..add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 0, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(
    out,
    'IDAT',
    ZLibCodec().encode(raw.toBytes()),
    corruptCrc: corruptCrc,
  );
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

Uint8List _encodeRgbaPng(int w, int h, List<int> rgba) {
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(rgba.sublist(y * w * 4, (y + 1) * w * 4));
  }
  final out = BytesBuilder()
    ..add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 6, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

Uint8List _rectMaskPng(
  int w,
  int h, {
  int x0 = 24,
  int y0 = 14,
  int x1 = 80,
  int y1 = 56,
  bool corruptCrc = false,
}) {
  final g = List<int>.filled(w * h, 0);
  for (var y = y0; y < y1 && y < h; y++) {
    for (var x = x0; x < x1 && x < w; x++) {
      g[y * w + x] = 255;
    }
  }
  return _encodeGrayPng(w, h, g, corruptCrc: corruptCrc);
}

Uint8List _stillPng(int r, int g, int b, {int alpha = 255}) {
  final rgba = List<int>.filled(_w * _h * 4, 0);
  for (var i = 0; i < _w * _h; i++) {
    rgba[i * 4] = r;
    rgba[i * 4 + 1] = g;
    rgba[i * 4 + 2] = b;
    rgba[i * 4 + 3] = alpha;
  }
  return _encodeRgbaPng(_w, _h, rgba);
}

// ---- Document / DB helpers -------------------------------------------------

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

Map _clipById(Map<String, dynamic> d, String clipId) {
  for (final s in d['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        if (c is Map && c['id'] == clipId) return c;
      }
    }
  }
  throw StateError('clip $clipId not found');
}

Map<String, dynamic> _mkf(
  String id,
  int n,
  int d,
  dynamic value, {
  String param = 'transform',
  String interpolation = 'linear',
  dynamic easing,
}) => {
  'id': id,
  'param': param,
  'localTime': {'n': '$n', 'd': d},
  'value': value,
  'interpolation': interpolation,
  'easing': easing,
};

Future<StudioWorkspace> _importVideos(
  Directory root,
  String lib,
  String id,
  List<File> files, {
  bool acknowledgeVideoOnly = true,
}) async {
  final w = _open(root, lib, id)..openDemo();
  for (final f in files) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: acknowledgeVideoOnly,
    );
  }
  return w;
}

Future<StudioWorkspace> _mutateAndReopen(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  void Function(Map<String, dynamic> d) mutate,
) async {
  final d = w.current.toJson();
  mutate(d);
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db_$id', doc);
  return _open(root, lib, id)..openDemo();
}

Future<StudioWorkspace> _replaceClipsWithStills(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  Map<String, Uint8List> clipStills,
) async {
  final d = w.current.toJson();
  final assets = (d['assets'] as List).cast<Map>();
  for (final e in clipStills.entries) {
    final clip = _clipById(d, e.key);
    final assetId = (clip['source'] as Map)['id'];
    final asset = assets.singleWhere((a) => a['id'] == assetId);
    final hash = rawBytesHash(e.value);
    await w.putVerifiedBlob(hash, e.value);
    asset['kind'] = 'image';
    asset['streams'] = <dynamic>[];
    asset['name'] = 'still_${e.key}';
    asset['originalBlobHash'] = hash;
    asset['contentFingerprint'] = hash;
    if (!(d['blobs'] as List).cast<Map>().any((b) => b['hash'] == hash)) {
      (d['blobs'] as List).add({
        'bytes': e.value.length.toString(),
        'hash': hash,
        'mime': 'image/png',
        'packagePath': 'originals/${hash.substring(7)}',
        'role': 'original',
      });
    }
    (clip['source'] as Map)['streamId'] = null;
  }
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db_$id', doc);
  return _open(root, lib, id)..openDemo();
}

Future<StudioWorkspace> _attachMask(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  String clipId,
  Uint8List maskPng, {
  bool invert = false,
  List<num> transform = _idTf,
  List<dynamic>? keyframes,
}) async {
  final hash = rawBytesHash(maskPng);
  await w.putVerifiedBlob(hash, maskPng);
  return _mutateAndReopen(w, root, lib, id, (d) {
    final blobs = d['blobs'] as List;
    if (!blobs.any((b) => b is Map && b['hash'] == hash)) {
      blobs.add({
        'bytes': maskPng.length.toString(),
        'hash': hash,
        'mime': 'image/png',
        'packagePath': 'assets/g50-mask-${hash.substring(7, 15)}.png',
        'role': 'mask',
      });
    }
    final eid = 'g50-mask-$clipId';
    (d['effects'] as List).add({
      'id': eid,
      'version': '1',
      'owner': {'kind': 'clip', 'id': clipId},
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
    (_clipById(d, clipId)['effectIds'] as List).add(eid);
  });
}

Future<StudioWorkspace> _attachClipEffect(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  String clipId, {
  required String effectId,
  required String type,
  required Map<String, dynamic> parameters,
  List<dynamic>? keyframes,
}) => _mutateAndReopen(w, root, lib, id, (d) {
  (d['effects'] as List).add({
    'id': effectId,
    'version': '1',
    'owner': {'kind': 'clip', 'id': clipId},
    'pluginVersion': '1.0.0',
    'enabled': true,
    'keyframes': keyframes ?? <dynamic>[],
    'extensions': <String, dynamic>{},
    'type': type,
    'parameters': parameters,
  });
  (_clipById(d, clipId)['effectIds'] as List).add(effectId);
});

Future<Uint8List> _compositorPreview(StudioWorkspace w, int frame) async {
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
  final out = <int, Uint8List>{};
  for (var i = 0; i < frames.length; i += 4) {
    final chunk = frames.sublist(
      i,
      i + 4 > frames.length ? frames.length : i + 4,
    );
    final receipt = await w.exportVideo(
      File('${root.path}/${name}_c$i.mp4'),
      captureFrames: chunk,
      includeEmbeddedAudio: includeAudio,
      includeEmbeddedAudioInProgramAudio: includeAudio,
    );
    final caps = receipt['preEncoderRgbaDiagnostic'] as List;
    expect(caps.length, chunk.length);
    for (final c in caps.cast<Map>()) {
      out[c['frame'] as int] = Uint8List.fromList(
        (c['rgba'] as List).cast<int>(),
      );
    }
  }
  return out;
}

Future<Map<int, Uint8List>> _assertThreeWayParity(
  StudioWorkspace w,
  Directory root,
  String name,
  List<int> frames,
) async {
  final exported = await _exportCaptures(w, root, name, frames);
  for (final f in frames) {
    final comp = await _compositorPreview(w, f);
    final direct = (await w.previewTimelineAt(_q(f, 30))).rgba;
    expect(
      _bytesEqual(comp, exported[f]!),
      isTrue,
      reason: '$name frame $f: compositor preview != export preEncoderRgba',
    );
    expect(
      _bytesEqual(direct, exported[f]!),
      isTrue,
      reason: '$name frame $f: previewTimelineAt != export preEncoderRgba',
    );
  }
  return exported;
}

Future<String> _captureCode(Future<void> Function() fn) async {
  try {
    await fn();
    return 'NO_ERROR';
  } on StudioException catch (e) {
    return e.code;
  }
}

EditOperation _transitionOp(String kind, String leftId, String rightId) {
  final b = _q(1, 6);
  return switch (kind) {
    'dissolve' => SetDissolve(leftId, rightId, b, b),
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
  w.edit(
    TrimClip(ids0[0], 'out', _q(-1, 2)),
    expectedRevision: w.current.revision,
  );
  w.edit(
    TrimClip(ids0[1], 'in', _q(3, 10)),
    expectedRevision: w.current.revision,
  );
  w.edit(
    TrimClip(ids0[1], 'out', _q(-1, 5)),
    expectedRevision: w.current.revision,
  );
  final right = buildClipboard(w.current, [ids0[1]]);
  w.edit(
    DeleteClip(ids0[1], ripple: false),
    expectedRevision: w.current.revision,
  );
  w.edit(PasteClips(right, at: _q(1, 2)), expectedRevision: w.current.revision);
  final ids = _trackClipIds(_videoTracks(w).first);
  w.edit(
    _transitionOp(kind, ids[0], ids[1]),
    expectedRevision: w.current.revision,
  );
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
  w.edit(
    PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final ul = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .single;
  w.edit(
    PasteClips(p2, at: _q(1, 2), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final ur = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != ul);
  w.edit(_transitionOp(kind, ul, ur), expectedRevision: w.current.revision);
  return (bottomClipId: c0, upperLeftId: ul, upperRightId: ur);
}

({String baseLeftId, String baseRightId, String upperClipId})
_setupBaseTransition(StudioWorkspace w, String kind) {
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
  final pRight = buildClipboard(w.current, [c1]);
  final pUpper = buildClipboard(w.current, [c2]);
  w.edit(DeleteClip(c2, ripple: true), expectedRevision: w.current.revision);
  w.edit(DeleteClip(c1, ripple: false), expectedRevision: w.current.revision);
  w.edit(
    PasteClips(pRight, at: _q(1, 2)),
    expectedRevision: w.current.revision,
  );
  w.edit(
    PasteClips(pUpper, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final baseIds = _trackClipIds(_videoTracks(w).first);
  final upperId = _trackClipIds(
    _videoTracks(w).singleWhere((t) => t['id'] == v1Id),
  ).single;
  w.edit(
    _transitionOp(kind, baseIds[0], baseIds[1]),
    expectedRevision: w.current.revision,
  );
  return (
    baseLeftId: baseIds[0],
    baseRightId: baseIds[1],
    upperClipId: upperId,
  );
}

// ---- G51 still fixture writers (test fixture only) -------------------------

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  return pb <= pc ? b : c;
}

/// Encodes 8-bit [samples] (w*h*channels bytes) as PNG with [colorType].
Uint8List _encodeG27Png(
  int w,
  int h,
  List<int> samples, {
  required int colorType,
  int interlace = 0,
  List<int>? trns,
}) {
  final channels = switch (colorType) {
    6 => 4,
    4 => 2,
    2 => 3,
    _ => 1,
  };
  final bpp = channels;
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
  final out = BytesBuilder()
    ..add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, colorType, 0, 0, interlace]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  if (trns != null) _chunk(out, 'tRNS', trns);
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

/// Indexed-colour PNG (colour type 3) at bit depth 8 from [indices].
Uint8List _palettePng(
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
  final out = BytesBuilder()
    ..add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 3, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'PLTE', palette);
  if (trns != null) _chunk(out, 'tRNS', trns);
  _chunk(out, 'IEND', const []);
  final withIdat = BytesBuilder()
    ..add(out.toBytes().sublist(0, out.toBytes().length - 12));
  _chunk(withIdat, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(withIdat, 'IEND', const []);
  return withIdat.toBytes();
}

List<int> _rgbaOf(int w, int h, List<int> Function(int x, int y) px) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) ...px(x, y),
];

/// RGBA still: left half fully transparent, right half opaque red.
Uint8List _halfAlphaStill([int w = _w, int h = _h]) => _encodeG27Png(
  w,
  h,
  _rgbaOf(w, h, (x, y) => [230, 40, 60, x < w ~/ 2 ? 0 : 255]),
  colorType: 6,
);

/// Palette + tRNS still: left half transparent, right half opaque red.
Uint8List _paletteTrnsStill() => _palettePng(
  _w,
  _h,
  [
    for (var y = 0; y < _h; y++)
      for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 0 : 1,
  ],
  palette: [230, 40, 60, 230, 40, 60],
  trns: [0, 255],
);

/// Interlaced RGBA PNG header: outside the decoder subset (undeterminable).
Uint8List _interlacedStill() => _encodeG27Png(
  _w,
  _h,
  _rgbaOf(_w, _h, (x, y) => [230, 40, 60, x < _w ~/ 2 ? 0 : 255]),
  colorType: 6,
  interlace: 1,
);

List<int> _px(Uint8List rgba, int x, int y) {
  final o = (y * _w + x) * 4;
  return rgba.sublist(o, o + 4);
}

final List<Map<String, dynamic>> _kfTranslate = [
  _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
  _mkf('k1', 1, 2, [1, 0, 0, 1, 24, 0]),
];

/// Removes all transitions from the stored document (out-of-window comparison
/// against the same clip without any transition).
Future<StudioWorkspace> _dropTransitions(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
) =>
    _mutateAndReopen(w, root, lib, id, (d) {
      d['transitions'] = <dynamic>[];
      if (d['requiredFeatures'] is List) {
        d['requiredFeatures'] = [
          for (final f in d['requiredFeatures'] as List)
            if (!(f is String && f.contains('transition')) &&
                !(f is String && f.contains('dissolve')))
              f,
        ];
      }
    });

void main() {
  final lib = _mediaLibrary();
  final skipReason = lib == null ? 'STUDIO_MEDIA_LIBRARY not available' : null;
  late Directory root;
  late File redMp4, blueMp4, greenMp4, toneMp4;
  late Uint8List maskPng;

  setUpAll(() async {
    if (lib == null) return;
    root = await Directory.systemTemp.createTemp('g52_trans_mask_kf_');
    redMp4 = await _colorClip(root, 'red', 'red');
    blueMp4 = await _colorClip(root, 'blue', 'blue');
    greenMp4 = await _colorClip(root, 'green', 'green');
    toneMp4 = await _colorClip(root, 'tone', 'yellow', withTone: true);
    maskPng = _rectMaskPng(_w, _h);
  });

  tearDownAll(() async {
    if (lib != null && root.existsSync()) {
      await root.delete(recursive: true);
    }
  });

  Future<StudioWorkspace> single(
    String id,
    String kind, {
    List<dynamic>? keyframes,
    bool invert = false,
    List<num> transform = _idTf,
    bool rightLeg = false,
    bool bothLegs = false,
    Uint8List? mask,
  }) async {
    var w = await _singleTrackTransition(root, lib!, id, redMp4, blueMp4, kind);
    final ids = _trackClipIds(_videoTracks(w).first);
    final targets = bothLegs ? ids : [rightLeg ? ids[1] : ids[0]];
    var n = 0;
    for (final c in targets) {
      final kfs = [
        for (final k in (keyframes ?? _kfTranslate))
          <String, dynamic>{...k as Map<String, dynamic>, 'id': '${k['id']}_$n'},
      ];
      n++;
      w = await _attachMask(w, root, lib, id, c, mask ?? maskPng,
          invert: invert, transform: transform, keyframes: kfs);
    }
    return w;
  }

  void crop(StudioWorkspace w, String cid, [double left = 0.1]) => w.edit(
        SetClipCrop(cid, {...identityCrop, 'left': left}),
        expectedRevision: w.current.revision,
      );

  test(
      'S1: single-track dissolve left leg video + mask translateX linear keyframes (G49 subset): in-window and out-of-window f2 3-way parity; varies over time',
      () async {
    final w = await single('s1', 'dissolve');
    try {
      final frames =
          await _assertThreeWayParity(w, root, 's1', [2, 11, 15, 18]);
      expect(_bytesEqual(frames[11]!, frames[18]!), isFalse,
          reason: 'in-window result changes with mask keyframes');
    } finally {
      w.close();
    }
  }, skip: skipReason);

  test(
      'S2: single-track dissolve right leg and both legs + rotate/scale mask keyframes (hold segment) + invert; right leg left-handle zone',
      () async {
    final theta = 0.3;
    final c = math.cos(theta), s = math.sin(theta);
    final kfs = [
      _mkf('k0', 0, 1, [1.1, 0, 0, 1.1, -4, -2], interpolation: 'linear'),
      _mkf('k1', 1, 5, [c, s, -s, c, 10, -2], interpolation: 'hold'),
      _mkf('k2', 2, 5, [0.9, 0, 0, 0.9, 16, 4], interpolation: 'linear'),
    ];
    final wr = await single('s2_right', 'dissolve',
        keyframes: kfs, invert: true, rightLeg: true);
    try {
      // f12..f14 right leg left-handle zone; f28 right leg out-of-window.
      await _assertThreeWayParity(
          wr, root, 's2_right', [12, 14, 16, 18, 22, 28]);
      // Left-handle zone frames succeed on all three paths (asserted above);
      // pixel equality between frames is not expected because the dissolve
      // mix itself changes per frame.
    } finally {
      wr.close();
    }
    final wb =
        await single('s2_both', 'dissolve', keyframes: kfs, bothLegs: true);
    try {
      await _assertThreeWayParity(wb, root, 's2_both', [2, 12, 15, 19, 28]);
    } finally {
      wb.close();
    }
  }, skip: skipReason);

  test(
      'S3: single-track non-dissolve transitions (video) + opaque still dissolve leg + mask keyframes + active same-clip effects (G50 subset, animated transform2d / colorBasic)',
      () async {
    for (final kind in [
      'wipe',
      'push',
      'slide',
      'dipToColor',
      'irisWipe',
      'clockWipe',
      'lumaWipe',
      'zoom',
    ]) {
      final id = 's3_$kind';
      var w = await _singleTrackTransition(root, lib!, id, redMp4, blueMp4, kind);
      final c = _trackClipIds(_videoTracks(w).first).first;
      if (kind == 'wipe' || kind == 'zoom') {
        crop(w, c);
      } else if (kind == 'push' || kind == 'irisWipe') {
        w = await _attachClipEffect(w, root, lib, id, c,
            effectId: 'g52-tf-$kind',
            type: 'transform2d',
            parameters: Map<String, dynamic>.from(identityTransform2d),
            keyframes: [
              _mkf('tk0', 0, 1, 0.0, param: 'translateX'),
              _mkf('tk1', 1, 2, 6.0, param: 'translateX'),
            ]);
      } else {
        w = await _attachClipEffect(w, root, lib, id, c,
            effectId: 'g52-col-$kind',
            type: 'colorBasic',
            parameters: Map<String, dynamic>.from(identityColorBasic),
            keyframes: [
              _mkf('ck0', 0, 1, 0.0, param: 'exposureStops'),
              _mkf('ck1', 1, 2, 0.3, param: 'exposureStops'),
            ]);
      }
      w = await _attachMask(w, root, lib, id, c, maskPng, keyframes: _kfTranslate);
      try {
        final f = await _assertThreeWayParity(w, root, id, [2, 12, 15, 18]);
        expect(_bytesEqual(f[12]!, f[18]!), isFalse, reason: kind);
      } finally {
        w.close();
      }
    }

    // Opaque still leg on a dissolve (non-dissolve still legs are refused
    // earlier with HANDLE_UNAVAILABLE by the existing still-handle rule).
    var ws = await _singleTrackTransition(
        root, lib!, 's3_opaque_dissolve', redMp4, blueMp4, 'dissolve');
    final cs = _trackClipIds(_videoTracks(ws).first).first;
    crop(ws, cs);
    ws = await _replaceClipsWithStills(
        ws, root, lib, 's3_opaque_dissolve', {cs: _stillPng(200, 120, 40)});
    ws = await _attachMask(
        ws, root, lib, 's3_opaque_dissolve', cs, maskPng, keyframes: _kfTranslate);
    try {
      await _assertThreeWayParity(ws, root, 's3_opaque_dissolve', [2, 12, 15, 18]);
    } finally {
      ws.close();
    }
  }, skip: skipReason);

  test(
      'S4: dissolve leg decodable transparent still + mask keyframes (G49 & G50); multi-track bottom & upper dissolve / wipe legs (video)',
      () async {
    // Transparent still, G49 subset.
    var w1 = await _singleTrackTransition(root, lib!, 's4_ts', redMp4, blueMp4, 'dissolve');
    final c1 = _trackClipIds(_videoTracks(w1).first).first;
    w1 = await _replaceClipsWithStills(w1, root, lib, 's4_ts', {c1: _halfAlphaStill()});
    w1 = await _attachMask(w1, root, lib, 's4_ts', c1, maskPng, keyframes: _kfTranslate);
    try {
      final f = await _assertThreeWayParity(w1, root, 's4_ts', [2, 12, 15, 18]);
      // Still-transparent left half stays black on single-track black canvas
      // outside the shifted mask; alpha of the composite is opaque.
      expect(_px(f[15]!, 2, 2)[3], 255);
    } finally {
      w1.close();
    }
    // Transparent still, G50 subset.
    var w2 = await _singleTrackTransition(root, lib, 's4_ts_fx', redMp4, blueMp4, 'dissolve');
    final c2 = _trackClipIds(_videoTracks(w2).first).first;
    crop(w2, c2);
    w2 = await _replaceClipsWithStills(w2, root, lib, 's4_ts_fx', {c2: _paletteTrnsStill()});
    w2 = await _attachMask(w2, root, lib, 's4_ts_fx', c2, maskPng, keyframes: _kfTranslate);
    try {
      await _assertThreeWayParity(w2, root, 's4_ts_fx', [2, 12, 15, 18]);
    } finally {
      w2.close();
    }
    // Multi-track bottom dissolve leg.
    var w3 = await _importVideos(root, lib, 's4_bot', [redMp4, blueMp4, greenMp4]);
    final b3 = _setupBaseTransition(w3, 'dissolve');
    w3 = await _attachMask(w3, root, lib, 's4_bot', b3.baseLeftId, maskPng, keyframes: _kfTranslate);
    try {
      await _assertThreeWayParity(w3, root, 's4_bot', [2, 12, 15, 18]);
    } finally {
      w3.close();
    }
    // Multi-track upper dissolve leg (G50 crop).
    var w4 = await _importVideos(root, lib, 's4_up_dis', [redMp4, blueMp4, greenMp4]);
    final u4 = _setupUpperTransition(w4, 'dissolve');
    crop(w4, u4.upperLeftId);
    w4 = await _attachMask(w4, root, lib, 's4_up_dis', u4.upperLeftId, maskPng, keyframes: _kfTranslate);
    try {
      final codes = <String>[];
      for (final fr in [2, 15]) {
        codes.add(await _captureCode(() async => w4.previewTimelineAt(_q(fr, 30))));
      }
      // ignore: avoid_print
      print('G52_S4_MT_UPPER_DISSOLVE_CODES=${codes.join(',')}');
      await _assertThreeWayParity(w4, root, 's4_up_dis', [2, 12, 15, 18]);
    } finally {
      w4.close();
    }
    // Multi-track upper wipe leg.
    var w5 = await _importVideos(root, lib, 's4_up_wipe', [redMp4, blueMp4, greenMp4]);
    final u5 = _setupUpperTransition(w5, 'wipe');
    w5 = await _attachMask(w5, root, lib, 's4_up_wipe', u5.upperLeftId, maskPng, keyframes: _kfTranslate);
    try {
      final codes = <String>[];
      for (final fr in [2, 15]) {
        codes.add(await _captureCode(() async => w5.previewTimelineAt(_q(fr, 30))));
      }
      // ignore: avoid_print
      print('G52_S4_MT_UPPER_WIPE_CODES=${codes.join(',')}');
      await _assertThreeWayParity(w5, root, 's4_up_wipe', [2, 12, 15, 18]);
    } finally {
      w5.close();
    }
  }, skip: skipReason);

  test(
      'S5: degeneration: constant mask kf == static; identity-evaluated frame == identity static mask; out-of-window == same clip without transition',
      () async {
    const cst = [1, 0, 0, 1, 12, 3];
    final constKf = [
      _mkf('k0', 0, 1, cst),
      _mkf('k1', 1, 2, cst),
    ];
    Future<Map<int, Uint8List>> render(
      String id,
      Future<StudioWorkspace> Function(StudioWorkspace w, String left) finish,
    ) async {
      var w = await _singleTrackTransition(root, lib!, id, redMp4, blueMp4, 'dissolve');
      final c = _trackClipIds(_videoTracks(w).first).first;
      w = await finish(w, c);
      try {
        return await _exportCaptures(w, root, id, [2, 12, 15, 18]);
      } finally {
        w.close();
      }
    }

    final kfConst = await render('s5_kf_const', (w, c) =>
        _attachMask(w, root, lib!, 's5_kf_const', c, maskPng, keyframes: constKf));
    final stat = await render('s5_static', (w, c) =>
        _attachMask(w, root, lib!, 's5_static', c, maskPng, transform: cst));
    for (final f in [2, 12, 15, 18]) {
      expect(_bytesEqual(kfConst[f]!, stat[f]!), isTrue,
          reason: 'constant kf == static G39 f$f');
    }

    // Identity-evaluated frame: translateX 24 -> 0 over [0, 1/2]; frame 15 is
    // local 1/2 of the left leg -> identity.
    final toId = [
      _mkf('k0', 0, 1, [1, 0, 0, 1, 24, 0]),
      _mkf('k1', 1, 2, [1, 0, 0, 1, 0, 0]),
    ];
    final kfId = await render('s5_kf_id', (w, c) =>
        _attachMask(w, root, lib!, 's5_kf_id', c, maskPng, keyframes: toId));
    final statId = await render('s5_static_id', (w, c) =>
        _attachMask(w, root, lib!, 's5_static_id', c, maskPng));
    expect(_bytesEqual(kfId[15]!, statId[15]!), isTrue,
        reason: 'identity-evaluated frame == static identity mask');

    // Out-of-window f2 equals same clip with transitions removed.
    var wo = await single('s5_out', 'dissolve');
    var wn = await single('s5_notrans', 'dissolve');
    wn = await _dropTransitions(wn, root, lib!, 's5_notrans');
    try {
      final a = (await wo.previewTimelineAt(_q(2, 30))).rgba;
      final b = (await wn.previewTimelineAt(_q(2, 30))).rgba;
      expect(_bytesEqual(a, b), isTrue, reason: 'out-of-window == G49 no transition');
    } finally {
      wo.close();
      wn.close();
    }
  }, skip: skipReason);

  test(
      'S6: fail-closed on transition legs in-window and out-of-window, preview and export same code',
      () async {
    Future<void> refused(String tag, StudioWorkspace w, {String? code}) async {
      try {
        final pOut = await _captureCode(() async => w.previewTimelineAt(_q(2, 30)));
        final pIn = await _captureCode(() async => w.previewTimelineAt(_q(15, 30)));
        final exp = await _captureCode(() async => w.exportVideo(File('${root.path}/$tag.mp4')));
        // ignore: avoid_print
        print('G52_S6_${tag.toUpperCase()}=out:$pOut/in:$pIn/exp:$exp');
        expect(pOut, isNot('NO_ERROR'), reason: '$tag out');
        expect(pIn, pOut, reason: '$tag in == out');
        expect(exp, pOut, reason: '$tag export == preview');
        if (code != null) expect(pOut, code, reason: tag);
      } finally {
        w.close();
      }
    }

    // PEC G53 migration: 64x36 keyframed mask on transition leg admitted;
    // three-way preview == export.
    {
      final w = await single('s6_size', 'dissolve', mask: _rectMaskPng(64, 36, x0: 8, y0: 4, x1: 40, y1: 24));
      try {
        await _assertThreeWayParity(w, root, 's6_size_parity', [2, 15, 28]);
      } finally {
        w.close();
      }
    }
    await refused('s6_corrupt',
        await single('s6_corrupt', 'dissolve', mask: _rectMaskPng(_w, _h, corruptCrc: true)));
    await refused('s6_invert_kf',
        await single('s6_invert_kf', 'dissolve', keyframes: [_mkf('k0', 0, 1, 1, param: 'invert')]),
        code: 'UNSUPPORTED_EDIT_TECHNIQUE');
    await refused('s6_blob_kf',
        await single('s6_blob_kf', 'wipe', keyframes: [_mkf('k0', 0, 1, 1, param: 'blobHash')]),
        code: 'UNSUPPORTED_EDIT_TECHNIQUE');
    await refused('s6_sing',
        await single('s6_sing', 'dissolve', keyframes: [
          _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
          _mkf('k1', 1, 3, [-1, 0, 0, -1, 0, 0]),
        ]),
        code: 'UNSUPPORTED_EDIT_TECHNIQUE');

    Future<StudioWorkspace> stillLeg(String id, Uint8List still) async {
      var w = await _singleTrackTransition(root, lib!, id, redMp4, blueMp4, 'dissolve');
      final c = _trackClipIds(_videoTracks(w).first).first;
      w = await _replaceClipsWithStills(w, root, lib, id, {c: still});
      return _attachMask(w, root, lib, id, c, maskPng, keyframes: _kfTranslate);
    }

    await refused('s6_undet', await stillLeg('s6_undet', _interlacedStill()));
    // Decoded size != frame size transparent still on a dissolve leg: the
    // in-window preview reports DISSOLVE_SOURCE_MISMATCH (isolated legs decode
    // to different sizes) while the out-of-window preview and the export
    // report UNSUPPORTED_EDIT_TECHNIQUE. A one-shot check with a STATIC
    // (non-keyframed) mask on the same fixture measured identical codes
    // (out:UNSUPPORTED_EDIT_TECHNIQUE/in:DISSOLVE_SOURCE_MISMATCH/exp:UNSUPPORTED_EDIT_TECHNIQUE),
    // so this asymmetry is pre-existing dissolve-still behaviour, not
    // introduced by PEC G52. All three paths still refuse (fail-closed).
    {
      final w = await stillLeg('s6_stillsize', _halfAlphaStill(64, 36));
      try {
        final pOut = await _captureCode(() async => w.previewTimelineAt(_q(2, 30)));
        final pIn = await _captureCode(() async => w.previewTimelineAt(_q(15, 30)));
        final exp = await _captureCode(
            () async => w.exportVideo(File('${root.path}/s6_stillsize.mp4')));
        // ignore: avoid_print
        print('G52_S6_S6_STILLSIZE=out:$pOut/in:$pIn/exp:$exp');
        expect(pOut, 'UNSUPPORTED_EDIT_TECHNIQUE');
        expect(pIn, 'DISSOLVE_SOURCE_MISMATCH');
        expect(exp, 'UNSUPPORTED_EDIT_TECHNIQUE');
      } finally {
        w.close();
      }
    }
    var w8 = await single('s6_fx_badkf', 'dissolve');
    final c8 = _trackClipIds(_videoTracks(w8).first).first;
    w8 = await _attachClipEffect(w8, root, lib!, 's6_fx_badkf', c8,
        effectId: 'g52-crop-badkf',
        type: 'crop',
        parameters: Map<String, dynamic>.from(identityCrop),
        keyframes: [_mkf('ck0', 1, 60, 0.2, param: 'left')]);
    await refused('s6_fx_badkf', w8);
  }, skip: skipReason);

  test(
      'S7: boundaries kept: non-dissolve transparent still legs HANDLE_UNAVAILABLE; non-transition G49/G50/G51 unchanged',
      () async {
    Future<void> codes(String tag, StudioWorkspace w) async {
      try {
        final pOut = await _captureCode(() async => w.previewTimelineAt(_q(2, 30)));
        final pIn = await _captureCode(() async => w.previewTimelineAt(_q(15, 30)));
        final exp = await _captureCode(() async => w.exportVideo(File('${root.path}/$tag.mp4')));
        // ignore: avoid_print
        print('G52_S7_${tag.toUpperCase()}=out:$pOut/in:$pIn/exp:$exp');
        expect(pOut, 'HANDLE_UNAVAILABLE', reason: tag);
        expect(pIn, 'HANDLE_UNAVAILABLE', reason: tag);
        expect(exp, 'HANDLE_UNAVAILABLE', reason: tag);
      } finally {
        w.close();
      }
    }

    var w1 = await _singleTrackTransition(root, lib!, 's7_st_wipe', redMp4, blueMp4, 'wipe');
    final c1 = _trackClipIds(_videoTracks(w1).first).first;
    w1 = await _replaceClipsWithStills(w1, root, lib, 's7_st_wipe', {c1: _halfAlphaStill()});
    w1 = await _attachMask(w1, root, lib, 's7_st_wipe', c1, maskPng, keyframes: _kfTranslate);
    await codes('st_wipe', w1);

    var w2 = await _importVideos(root, lib, 's7_up_wipe', [redMp4, blueMp4, greenMp4]);
    final u2 = _setupUpperTransition(w2, 'wipe');
    w2 = await _replaceClipsWithStills(w2, root, lib, 's7_up_wipe', {u2.upperLeftId: _halfAlphaStill()});
    w2 = await _attachMask(w2, root, lib, 's7_up_wipe', u2.upperLeftId, maskPng, keyframes: _kfTranslate);
    await codes('mt_upper_wipe', w2);

    // Non-transition legs: single clip video + mask keyframes (G49).
    var w3 = await _importVideos(root, lib, 's7_g49', [redMp4]);
    final c3 = _trackClipIds(_videoTracks(w3).first).single;
    w3 = await _attachMask(w3, root, lib, 's7_g49', c3, maskPng, keyframes: _kfTranslate);
    try {
      await _assertThreeWayParity(w3, root, 's7_g49', [0, 15, 29]);
    } finally {
      w3.close();
    }
    // G51 non-transition transparent still.
    var w4 = await _importVideos(root, lib, 's7_g51', [redMp4]);
    final c4 = _trackClipIds(_videoTracks(w4).first).single;
    w4 = await _replaceClipsWithStills(w4, root, lib, 's7_g51', {c4: _halfAlphaStill()});
    w4 = await _attachMask(w4, root, lib, 's7_g51', c4, maskPng, keyframes: _kfTranslate);
    try {
      await _assertThreeWayParity(w4, root, 's7_g51', [0, 15, 29]);
    } finally {
      w4.close();
    }
  }, skip: skipReason);

  test(
      'S8: program audio PCM byte-for-byte parity with vs without transition leg + mask transform keyframes (G50 subset, transparent still)',
      () async {
    Future<StudioWorkspace> build(String id,
        {required bool masked, bool fx = false, bool still = false}) async {
      var w = await _importVideos(root, lib!, id, [toneMp4, redMp4, blueMp4]);
      final u = _setupUpperTransition(w, 'dissolve');
      if (fx) {
        // G50 subset on an opaque still leg, mirroring G48 S8: a crop effect on
        // a video clip that carries embedded audio is refused by the audio
        // gain admission (admittedAudioClipEffects), unrelated to G52.
        crop(w, u.upperLeftId);
        w = await _replaceClipsWithStills(
            w, root, lib, id, {u.upperLeftId: _stillPng(200, 120, 40)});
      }
      if (still) {
        w = await _replaceClipsWithStills(
            w, root, lib, id, {u.upperLeftId: _halfAlphaStill()});
      }
      if (masked) {
        w = await _attachMask(w, root, lib, id, u.upperLeftId, maskPng,
            keyframes: _kfTranslate);
      }
      return w;
    }

    final wp = await build('s8_plain', masked: false);
    final wm = await build('s8_mask', masked: true);
    final wf = await build('s8_fx', masked: true, fx: true);
    final ws = await build('s8_still', masked: true, still: true);
    try {
      Future<Uint8List> pcm(StudioWorkspace w, String n) =>
          captureExportProgramPcm(
            () => w.exportVideo(File('${root.path}/$n.mp4'),
                includeEmbeddedAudio: true,
                includeEmbeddedAudioInProgramAudio: true),
            expectedSamples: 48000,
          );
      final p = await pcm(wp, 's8_plain');
      final m = await pcm(wm, 's8_mask');
      final f = await pcm(wf, 's8_fx');
      final st = await pcm(ws, 's8_still');
      // ignore: avoid_print
      print('G52_S8_PCM_BYTES=${m.length}');
      expect(m.length, greaterThan(0));
      expect(_bytesEqual(p, m), isTrue);
      expect(_bytesEqual(p, f), isTrue);
      expect(_bytesEqual(p, st), isTrue);
    } finally {
      wp.close();
      wm.close();
      wf.close();
      ws.close();
    }
  }, skip: skipReason);
}
