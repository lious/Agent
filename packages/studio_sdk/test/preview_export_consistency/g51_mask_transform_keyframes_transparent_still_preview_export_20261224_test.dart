import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G51 SDK end-to-end tests (S1-S8): clip mask own `transform` keyframes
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
    'wipe' => SetWipeTransition(leftId, rightId, b, b),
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

({String bottomClipId, String upperClipId}) _setupTwoTrackStack(
  StudioWorkspace w,
) {
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final orig = _trackClipIds(v0);
  final c0 = orig[0], c1 = orig[1];
  final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(v0)) as Map);
  final v1Id = const Uuid().v7();
  v1['id'] = v1Id;
  v1['items'] = <dynamic>[];
  v1['order'] = 1;
  v1['name'] = 'Video 2';
  w.edit(AddTrack(v1), expectedRevision: w.current.revision);
  final p1 = buildClipboard(w.current, [c1]);
  w.edit(DeleteClip(c1, ripple: true), expectedRevision: w.current.revision);
  w.edit(
    PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final upperId = _trackClipIds(
    _videoTracks(w).singleWhere((t) => t['id'] == v1Id),
  ).single;
  return (bottomClipId: c0, upperClipId: upperId);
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

/// RGB + tRNS still (G31): left half keyed transparent, right half opaque.
Uint8List _rgbTrnsStill() => _encodeG27Png(
  _w,
  _h,
  [
    for (var y = 0; y < _h; y++)
      for (var x = 0; x < _w; x++)
        ...(x < _w ~/ 2 ? [10, 200, 30] : [230, 40, 60]),
  ],
  colorType: 2,
  trns: [0, 10, 0, 200, 0, 30],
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

int _rgbSum(Uint8List rgba, int x, int y) {
  final p = _px(rgba, x, y);
  return p[0] + p[1] + p[2];
}

final List<Map<String, dynamic>> _kfTranslate = [
  _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
  _mkf('k1', 1, 1, [1, 0, 0, 1, 18, 0]),
];

final List<Map<String, dynamic>> _kfTransition = [
  _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
  _mkf('k1', 1, 2, [1, 0, 0, 1, 10, 0]),
];

void main() {
  final lib = _mediaLibrary();
  final skipReason = lib == null ? 'STUDIO_MEDIA_LIBRARY not available' : null;

  late Directory root;
  late File redMp4;
  late File blueMp4;
  late File greenMp4;
  late File toneMp4;
  late Uint8List maskPng;

  setUpAll(() async {
    if (lib == null) return;
    root = await Directory.systemTemp.createTemp('g51_mask_kf_tstill_');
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

  Future<StudioWorkspace> stillClip(
    String id,
    Uint8List still, {
    List<dynamic>? keyframes,
    bool invert = false,
    List<num> transform = _idTf,
    Uint8List? mask,
    double? cropLeft,
  }) async {
    var w = await _importVideos(root, lib!, id, [redMp4]);
    final cid = _trackClipIds(_videoTracks(w).first).single;
    if (cropLeft != null) {
      w.edit(
        SetClipCrop(cid, {...identityCrop, 'left': cropLeft}),
        expectedRevision: w.current.revision,
      );
    }
    w = await _replaceClipsWithStills(w, root, lib, id, {cid: still});
    w = await _attachMask(
      w,
      root,
      lib,
      id,
      cid,
      mask ?? maskPng,
      invert: invert,
      transform: transform,
      keyframes: keyframes,
    );
    return w;
  }

  test('S1: single-track decodable transparent still + mask translateX linear keyframes (G49 subset) 3-way parity', () async {
    final w = await stillClip('s1', _halfAlphaStill(), keyframes: _kfTranslate);
    try {
      final frames = await _assertThreeWayParity(w, root, 's1', [0, 8, 15, 25]);
      expect(_bytesEqual(frames[0]!, frames[15]!), isFalse);
      expect(_bytesEqual(frames[15]!, frames[25]!), isFalse);
      // Single-track black composite: alpha is 255 everywhere, still-transparent
      // left half is black, and the mask rectangle (x 24..80) reveals colour.
      for (final f in [0, 8, 15, 25]) {
        final img = frames[f]!;
        expect(img.length, _w * _h * 4);
        expect(_px(img, 10, 36)[3], 255);
        expect(
          _rgbSum(img, 10, 36),
          0,
          reason: 'f$f still-transparent area black',
        );
        expect(_rgbSum(img, 120, 36), 0, reason: 'f$f outside mask black');
      }
      expect(
        _rgbSum(frames[0]!, 70, 36),
        greaterThan(60),
        reason: 'masked-in opaque area visible at f0',
      );
    } finally {
      w.close();
    }
  }, skip: skipReason);

  test('S2: transparent still + non-identity mask base + rotate/scale keyframes (hold) + invert; palette+tRNS and RGB+tRNS subsets', () async {
    final theta = math.pi / 12;
    final c = math.cos(theta), s = math.sin(theta);
    final kfs = [
      _mkf('mk0', 0, 1, [1.0, 0.0, 0.0, 1.0, 0.0, 0.0], interpolation: 'hold'),
      _mkf('mk1', 1, 2, [
        0.9 * c,
        0.9 * s,
        -0.9 * s,
        0.9 * c,
        6.0,
        2.0,
      ], interpolation: 'linear'),
      _mkf('mk2', 1, 1, [
        1.1,
        0.0,
        0.0,
        1.1,
        -4.0,
        4.0,
      ], interpolation: 'linear'),
    ];
    final stills = <String, Uint8List>{
      'rgba': _halfAlphaStill(),
      'palette': _paletteTrnsStill(),
      'rgbtrns': _rgbTrnsStill(),
    };
    for (final e in stills.entries) {
      final w = await stillClip(
        's2_${e.key}',
        e.value,
        invert: true,
        transform: [1.1, 0, 0, 1.1, 2, 1],
        keyframes: kfs,
      );
      try {
        final frames = await _assertThreeWayParity(w, root, 's2_${e.key}', [
          2,
          10,
          15,
          24,
        ]);
        expect(_bytesEqual(frames[2]!, frames[15]!), isFalse, reason: e.key);
        expect(_bytesEqual(frames[15]!, frames[24]!), isFalse, reason: e.key);
        // invert: outside the mapped mask the coverage is 1 -> opaque right half visible.
        expect(
          _rgbSum(frames[10]!, 120, 4),
          greaterThan(30),
          reason: '${e.key} inverted outside visible',
        );
      } finally {
        w.close();
      }
    }
  }, skip: skipReason);

  test('S3: transparent still + mask transform keyframes + active same-clip effects (G50 subset), multi-track bottom & upper (coverage)', () async {
    // 1. Single-track + non-identity static crop.
    final w1 = await stillClip(
      's3_crop',
      _halfAlphaStill(),
      keyframes: _kfTranslate,
      cropLeft: 0.1,
    );
    try {
      final f1 = await _assertThreeWayParity(w1, root, 's3_crop', [0, 15, 25]);
      expect(_bytesEqual(f1[0]!, f1[25]!), isFalse);
    } finally {
      w1.close();
    }

    // 2. Multi-track bottom visible track: transparent still + animated colorBasic.
    var wBot = await _importVideos(root, lib!, 's3_bot', [redMp4, blueMp4]);
    final stBot = _setupTwoTrackStack(wBot);
    wBot.edit(
      SetClipOpacity(stBot.upperClipId, 0.4),
      expectedRevision: wBot.current.revision,
    );
    wBot = await _replaceClipsWithStills(wBot, root, lib, 's3_bot', {
      stBot.bottomClipId: _halfAlphaStill(),
    });
    wBot = await _attachClipEffect(
      wBot,
      root,
      lib,
      's3_bot',
      stBot.bottomClipId,
      effectId: 'g51-col-bot',
      type: 'colorBasic',
      parameters: Map<String, dynamic>.from(identityColorBasic),
      keyframes: [
        _mkf('ck0', 0, 1, -0.15, param: 'exposureStops'),
        _mkf('ck1', 1, 1, 0.25, param: 'exposureStops'),
      ],
    );
    wBot = await _attachMask(
      wBot,
      root,
      lib,
      's3_bot',
      stBot.bottomClipId,
      maskPng,
      keyframes: [
        _mkf('mk0', 0, 1, [1, 0, 0, 1, 0, 0]),
        _mkf('mk1', 1, 1, [1, 0, 0, 1, 14, 0]),
      ],
    );
    try {
      final fBot = await _assertThreeWayParity(wBot, root, 's3_bot', [
        0,
        15,
        25,
      ]);
      expect(_bytesEqual(fBot[0]!, fBot[25]!), isFalse);
    } finally {
      wBot.close();
    }

    // 3. Multi-track upper track (coverage): transparent still + animated transform2d.
    var wUp = await _importVideos(root, lib, 's3_up', [redMp4, blueMp4]);
    final stUp = _setupTwoTrackStack(wUp);
    wUp = await _replaceClipsWithStills(wUp, root, lib, 's3_up', {
      stUp.upperClipId: _halfAlphaStill(),
    });
    wUp = await _attachClipEffect(
      wUp,
      root,
      lib,
      's3_up',
      stUp.upperClipId,
      effectId: 'g51-tf-up',
      type: 'transform2d',
      parameters: Map<String, dynamic>.from(identityTransform2d),
      keyframes: [
        _mkf('tk0', 0, 1, 0.0, param: 'translateX'),
        _mkf('tk1', 1, 1, 6.0, param: 'translateX'),
      ],
    );
    wUp = await _attachMask(
      wUp,
      root,
      lib,
      's3_up',
      stUp.upperClipId,
      maskPng,
      keyframes: [
        _mkf('mk0', 0, 1, [1, 0, 0, 1, -6, 0]),
        _mkf('mk1', 1, 1, [1, 0, 0, 1, 12, 4]),
      ],
    );
    try {
      final fUp = await _assertThreeWayParity(wUp, root, 's3_up', [0, 15, 25]);
      expect(_bytesEqual(fUp[0]!, fUp[25]!), isFalse);
    } finally {
      wUp.close();
    }
  }, skip: skipReason);

  test('S4: degenerate parity: constant kf == static G40/G42; identity-evaluated frame == G28/G35; opaque still == G49/G50', () async {
    const List<num> konst = [1, 0, 0, 1, 10, 4];
    final constKf = [_mkf('k0', 0, 1, konst), _mkf('k1', 1, 1, konst)];
    final idKf = [
      _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
      _mkf('k1', 1, 1, [1, 0, 0, 1, 12, 0]),
    ];

    // 1. Constant non-identity mask kf + transparent still == static G40.
    final a1 = await stillClip('s4_c40', _halfAlphaStill(), keyframes: constKf);
    final b1 = await stillClip('s4_g40', _halfAlphaStill(), transform: konst);
    try {
      final fa = await _assertThreeWayParity(a1, root, 's4_c40', [5, 15]);
      final fb = await _assertThreeWayParity(b1, root, 's4_g40', [5, 15]);
      expect(_bytesEqual(fa[5]!, fb[5]!), isTrue);
      expect(_bytesEqual(fa[15]!, fb[15]!), isTrue);
    } finally {
      a1.close();
      b1.close();
    }

    // 2. Constant non-identity mask kf + static crop + transparent still == static G42.
    final a2 = await stillClip(
      's4_c42',
      _halfAlphaStill(),
      keyframes: constKf,
      cropLeft: 0.1,
    );
    final b2 = await stillClip(
      's4_g42',
      _halfAlphaStill(),
      transform: konst,
      cropLeft: 0.1,
    );
    try {
      final fa = await _assertThreeWayParity(a2, root, 's4_c42', [5, 15]);
      final fb = await _assertThreeWayParity(b2, root, 's4_g42', [5, 15]);
      expect(_bytesEqual(fa[5]!, fb[5]!), isTrue);
      expect(_bytesEqual(fa[15]!, fb[15]!), isTrue);
    } finally {
      a2.close();
      b2.close();
    }

    // 3. Frame 0 evaluates to identity: == G28 (no effects) and G35 (crop).
    final a3 = await stillClip('s4_id28', _halfAlphaStill(), keyframes: idKf);
    final b3 = await stillClip('s4_g28', _halfAlphaStill());
    final a4 = await stillClip(
      's4_id35',
      _halfAlphaStill(),
      keyframes: idKf,
      cropLeft: 0.1,
    );
    final b4 = await stillClip('s4_g35', _halfAlphaStill(), cropLeft: 0.1);
    try {
      final f3 = await _assertThreeWayParity(a3, root, 's4_id28', [0, 15]);
      final g28 = await _assertThreeWayParity(b3, root, 's4_g28', [0]);
      expect(
        _bytesEqual(f3[0]!, g28[0]!),
        isTrue,
        reason: 'identity frame == G28',
      );
      expect(_bytesEqual(f3[0]!, f3[15]!), isFalse);
      final f4 = await _assertThreeWayParity(a4, root, 's4_id35', [0, 15]);
      final g35 = await _assertThreeWayParity(b4, root, 's4_g35', [0]);
      expect(
        _bytesEqual(f4[0]!, g35[0]!),
        isTrue,
        reason: 'identity frame + crop == G35',
      );
    } finally {
      a3.close();
      b3.close();
      a4.close();
      b4.close();
    }

    // 4. Opaque still + mask transform keyframes (G49 / G50 paths unchanged).
    final op = _stillPng(180, 70, 50);
    final a5 = await stillClip('s4_opq49', op, keyframes: _kfTranslate);
    final a6 = await stillClip(
      's4_opq50',
      op,
      keyframes: _kfTranslate,
      cropLeft: 0.1,
    );
    try {
      final f5 = await _assertThreeWayParity(a5, root, 's4_opq49', [0, 15]);
      final f6 = await _assertThreeWayParity(a6, root, 's4_opq50', [0, 15]);
      expect(_bytesEqual(f5[0]!, f5[15]!), isFalse);
      expect(_bytesEqual(f6[0]!, f6[15]!), isFalse);
      expect(_px(f5[15]!, 70, 36)[3], 255);
    } finally {
      a5.close();
      a6.close();
    }
  }, skip: skipReason);

  test('S5: endpoint hold before first / after last mask keyframe; effect keyframe endpoint hold', () async {
    var w = await stillClip(
      's5',
      _halfAlphaStill(),
      keyframes: [
        _mkf('mk0', 1, 5, [1, 0, 0, 1, 2, 0]),
        _mkf('mk1', 1, 2, [1, 0, 0, 1, 14, 0]),
      ],
    );
    final cid = _trackClipIds(_videoTracks(w).first).single;
    w = await _attachClipEffect(
      w,
      root,
      lib!,
      's5',
      cid,
      effectId: 'g51-crop-s5',
      type: 'crop',
      parameters: Map<String, dynamic>.from(identityCrop),
      keyframes: [
        _mkf('ck0', 1, 5, 0.05, param: 'left'),
        _mkf('ck1', 1, 2, 0.20, param: 'left'),
      ],
    );
    try {
      final frames = await _assertThreeWayParity(w, root, 's5', [
        0,
        3,
        15,
        20,
        27,
      ]);
      expect(_bytesEqual(frames[0]!, frames[3]!), isTrue);
      expect(_bytesEqual(frames[15]!, frames[20]!), isTrue);
      expect(_bytesEqual(frames[20]!, frames[27]!), isTrue);
      expect(_bytesEqual(frames[0]!, frames[15]!), isFalse);
    } finally {
      w.close();
    }
  }, skip: skipReason);

  test('S6: fail-closed matrix (undeterminable still, decoded size mismatch, invert/blobHash kf, singular mid-frame, mask size mismatch, corrupt mask, invalid effect kf)', () async {
    Future<void> expectBothRefused(
      String tag,
      StudioWorkspace w, {
      String code = 'UNSUPPORTED_EDIT_TECHNIQUE',
    }) async {
      try {
        final p = await _captureCode(
          () async => w.previewTimelineAt(_q(10, 30)),
        );
        final e = await _captureCode(
          () async => w.exportVideo(File('${root.path}/$tag.mp4')),
        );
        // ignore: avoid_print
        print('G51_S6_${tag.toUpperCase()}=preview:$p/export:$e');
        expect(p, code, reason: '$tag preview');
        expect(e, code, reason: '$tag export');
      } finally {
        w.close();
      }
    }

    // 1. undeterminable transparency still (interlaced RGBA PNG)
    await expectBothRefused(
      's6_undet',
      await stillClip('s6_undet', _interlacedStill(), keyframes: _kfTranslate),
    );

    // 2. decoded size != frame size transparent still
    await expectBothRefused(
      's6_stillsize',
      await stillClip(
        's6_stillsize',
        _halfAlphaStill(64, 36),
        keyframes: _kfTranslate,
      ),
    );

    // 3. invert keyframe on transparent still
    await expectBothRefused(
      's6_inv',
      await stillClip(
        's6_inv',
        _halfAlphaStill(),
        keyframes: [_mkf('k0', 0, 1, 1, param: 'invert')],
      ),
    );

    // 4. blobHash keyframe on transparent still
    await expectBothRefused(
      's6_blob',
      await stillClip(
        's6_blob',
        _halfAlphaStill(),
        keyframes: [_mkf('k0', 0, 1, 1, param: 'blobHash')],
      ),
    );

    // 5. singular intermediate delivery frame
    await expectBothRefused(
      's6_sing',
      await stillClip(
        's6_sing',
        _halfAlphaStill(),
        keyframes: [
          _mkf('k0', 0, 1, [1, 0, 0, 1, 0, 0]),
          _mkf('k1', 1, 1, [-1, 0, 0, -1, 0, 0]),
        ],
      ),
    );

    // 6. PEC G53 migration: canvas-size transparent still + 64x36 keyframed
    // mask admitted; three-way preview == export.
    {
      final w = await stillClip(
        's6_size',
        _halfAlphaStill(),
        mask: _rectMaskPng(64, 36, x0: 8, y0: 4, x1: 40, y1: 24),
        keyframes: _kfTranslate,
      );
      try {
        await _assertThreeWayParity(w, root, 's6_size_parity', [0, 10, 29]);
      } finally {
        w.close();
      }
    }

    // 7. corrupt mask
    await expectBothRefused(
      's6_corrupt',
      await stillClip(
        's6_corrupt',
        _halfAlphaStill(),
        mask: _rectMaskPng(_w, _h, corruptCrc: true),
        keyframes: _kfTranslate,
      ),
      code: 'MASK_MEDIA_UNSUPPORTED',
    );

    // 8. invalid same-clip effect keyframe (1/60 at 30fps)
    var w8 = await stillClip(
      's6_fx_badkf',
      _halfAlphaStill(),
      keyframes: _kfTranslate,
    );
    w8 = await _attachClipEffect(
      w8,
      root,
      lib!,
      's6_fx_badkf',
      _trackClipIds(_videoTracks(w8).first).single,
      effectId: 'g51-crop-badkf',
      type: 'crop',
      parameters: Map<String, dynamic>.from(identityCrop),
      keyframes: [_mkf('ck0', 1, 60, 0.2, param: 'left')],
    );
    await expectBothRefused('s6_fx_badkf', w8, code: 'KEYFRAME_NOT_ON_FRAME');

    // 9. corrupt transparent still PNG: record measured codes (both sides same).
    {
      final bad = Uint8List.fromList(_halfAlphaStill());
      for (var i = 45; i < 60 && i < bad.length; i++) {
        bad[i] ^= 0xff;
      }
      final w9 = await stillClip(
        's6_corruptstill',
        bad,
        keyframes: _kfTranslate,
      );
      try {
        final p = await _captureCode(
          () async => w9.previewTimelineAt(_q(10, 30)),
        );
        final e = await _captureCode(
          () async => w9.exportVideo(File('${root.path}/s6_corruptstill.mp4')),
        );
        // ignore: avoid_print
        print('G51_S6_CORRUPT_STILL=preview:$p/export:$e');
        expect(p, isNot('NO_ERROR'));
        expect(e, p);
      } finally {
        w9.close();
      }
    }
  }, skip: skipReason);

  test('S7: PEC G52 migration: transparent still dissolve transition legs 3-way parity; non-dissolve still wipe legs fail closed HANDLE_UNAVAILABLE (single-track, bottom, upper; G49 & G50 subsets)', () async {
    Future<StudioWorkspace> toStill(
      StudioWorkspace w,
      String id,
      String clipId,
    ) =>
        _replaceClipsWithStills(w, root, lib!, id, {clipId: _halfAlphaStill()});

    Future<void> checkTrans(
      String tag,
      StudioWorkspace w, {
      String code = 'UNSUPPORTED_EDIT_TECHNIQUE',
    }) async {
      try {
        final pOut = await _captureCode(
          () async => w.previewTimelineAt(_q(2, 30)),
        );
        final pIn = await _captureCode(
          () async => w.previewTimelineAt(_q(15, 30)),
        );
        final exp = await _captureCode(
          () async => w.exportVideo(File('${root.path}/$tag.mp4')),
        );
        // ignore: avoid_print
        print('G51_S7_${tag.toUpperCase()}=out:$pOut/in:$pIn/exp:$exp');
        expect(pOut, code, reason: '$tag out-of-window preview');
        expect(pIn, code, reason: '$tag in-window preview');
        expect(exp, code, reason: '$tag export');
      } finally {
        w.close();
      }
    }

    void crop(StudioWorkspace w, String cid) => w.edit(
      SetClipCrop(cid, {...identityCrop, 'left': 0.1}),
      expectedRevision: w.current.revision,
    );

    // PEC G52 migration: transparent still (alpha 128) dissolve transition legs
    // with mask transform keyframes are now baked per isolated leg (plan R1,
    // option A2). Previously the 3 dissolve groups asserted
    // UNSUPPORTED_EDIT_TECHNIQUE on out-of-window preview, in-window preview
    // and export; they now assert 3-way byte-for-byte parity (compositor
    // preview == previewTimelineAt == export preEncoderRgba) on out-of-window
    // frames 2/28 and in-window frames 11/15/18, and that the still's
    // transparency is kept (transparent left half of the still shows black on
    // the single-track black canvas / the bottom track on multi-track).
    // The 2 non-dissolve transparent still wipe legs keep HANDLE_UNAVAILABLE.
    Future<void> checkParity(String tag, StudioWorkspace w) async {
      try {
        final frames =
            await _assertThreeWayParity(w, root, tag, [2, 11, 15, 18, 28]);
        for (final f in [2, 11, 15, 18, 28]) {
          expect(frames[f]!.length, _w * _h * 4);
          expect(_px(frames[f]!, 2, 2)[3], 255,
              reason: '$tag f$f composite alpha');
        }
      } finally {
        w.close();
      }
    }

    // 1. Single-track dissolve leg (G49 subset; PEC G52 migration)
    var w1 = await _singleTrackTransition(
      root,
      lib!,
      's7_st_dis',
      redMp4,
      blueMp4,
      'dissolve',
    );
    final c1 = _trackClipIds(_videoTracks(w1).first).first;
    w1 = await toStill(w1, 's7_st_dis', c1);
    w1 = await _attachMask(
      w1,
      root,
      lib,
      's7_st_dis',
      c1,
      maskPng,
      keyframes: _kfTransition,
    );
    await checkParity('st_dissolve', w1);

    // 2. Single-track wipe leg (G50 subset: static crop)
    var w2 = await _singleTrackTransition(
      root,
      lib,
      's7_st_wipe',
      redMp4,
      blueMp4,
      'wipe',
    );
    final c2 = _trackClipIds(_videoTracks(w2).first).first;
    crop(w2, c2);
    w2 = await toStill(w2, 's7_st_wipe', c2);
    w2 = await _attachMask(
      w2,
      root,
      lib,
      's7_st_wipe',
      c2,
      maskPng,
      keyframes: _kfTransition,
    );
    // Single-track still wipe leg: refused earlier with HANDLE_UNAVAILABLE
    // (same as G40 S7 / G41 / G43-G45 still wipe legs), still fail-closed on
    // both sides, in-window and out-of-window.
    await checkTrans('st_wipe', w2, code: 'HANDLE_UNAVAILABLE');

    // 3. Multi-track bottom dissolve leg (PEC G52 migration)
    var w3 = await _importVideos(root, lib, 's7_mt_bot', [
      redMp4,
      blueMp4,
      greenMp4,
    ]);
    final b3 = _setupBaseTransition(w3, 'dissolve');
    w3 = await toStill(w3, 's7_mt_bot', b3.baseLeftId);
    w3 = await _attachMask(
      w3,
      root,
      lib,
      's7_mt_bot',
      b3.baseLeftId,
      maskPng,
      keyframes: _kfTransition,
    );
    await checkParity('mt_bottom_dissolve', w3);

    // 4. Multi-track upper dissolve leg (isolated-leg guard, G50 subset; PEC G52 migration)
    var w4 = await _importVideos(root, lib, 's7_mt_up_dis', [
      redMp4,
      blueMp4,
      greenMp4,
    ]);
    final u4 = _setupUpperTransition(w4, 'dissolve');
    crop(w4, u4.upperLeftId);
    w4 = await toStill(w4, 's7_mt_up_dis', u4.upperLeftId);
    w4 = await _attachMask(
      w4,
      root,
      lib,
      's7_mt_up_dis',
      u4.upperLeftId,
      maskPng,
      keyframes: _kfTransition,
    );
    await checkParity('mt_upper_dissolve', w4);

    // 5. Multi-track upper wipe leg (isolated-leg guard)
    var w5 = await _importVideos(root, lib, 's7_mt_up_wipe', [
      redMp4,
      blueMp4,
      greenMp4,
    ]);
    final u5 = _setupUpperTransition(w5, 'wipe');
    w5 = await toStill(w5, 's7_mt_up_wipe', u5.upperLeftId);
    w5 = await _attachMask(
      w5,
      root,
      lib,
      's7_mt_up_wipe',
      u5.upperLeftId,
      maskPng,
      keyframes: _kfTransition,
    );
    // Multi-track upper still wipe leg: also refused with HANDLE_UNAVAILABLE
    // (same still-wipe behaviour as the single-track case / G40 S7), still
    // fail-closed on both sides, in-window and out-of-window.
    await checkTrans('mt_upper_wipe', w5, code: 'HANDLE_UNAVAILABLE');
  }, skip: skipReason);

  test('S8: program audio PCM byte-for-byte parity with vs without transparent still + mask transform keyframes', () async {
    var wPlain = await _importVideos(root, lib!, 's8_plain', [toneMp4, redMp4]);
    final stPlain = _setupTwoTrackStack(wPlain);
    wPlain = await _replaceClipsWithStills(wPlain, root, lib, 's8_plain', {
      stPlain.upperClipId: _halfAlphaStill(),
    });

    Future<StudioWorkspace> masked(String id, {bool cropOn = false}) async {
      var w = await _importVideos(root, lib, id, [toneMp4, redMp4]);
      final st = _setupTwoTrackStack(w);
      if (cropOn) {
        w.edit(
          SetClipCrop(st.upperClipId, {...identityCrop, 'left': 0.12}),
          expectedRevision: w.current.revision,
        );
      }
      w = await _replaceClipsWithStills(w, root, lib, id, {
        st.upperClipId: _halfAlphaStill(),
      });
      return _attachMask(
        w,
        root,
        lib,
        id,
        st.upperClipId,
        maskPng,
        keyframes: _kfTranslate,
      );
    }

    final wMask = await masked('s8_mask');
    final wMaskFx = await masked('s8_mask_fx', cropOn: true);
    try {
      Future<Uint8List> pcm(StudioWorkspace w, String n) =>
          captureExportProgramPcm(
            () => w.exportVideo(
              File('${root.path}/$n.mp4'),
              includeEmbeddedAudio: true,
              includeEmbeddedAudioInProgramAudio: true,
            ),
            expectedSamples: 48000,
          );
      final pcmPlain = await pcm(wPlain, 's8_plain');
      final pcmMask = await pcm(wMask, 's8_mask');
      final pcmFx = await pcm(wMaskFx, 's8_mask_fx');
      // ignore: avoid_print
      print('G51_S8_PCM_BYTES=${pcmMask.length}');
      expect(pcmMask.length, greaterThan(0));
      expect(_bytesEqual(pcmPlain, pcmMask), isTrue);
      expect(_bytesEqual(pcmPlain, pcmFx), isTrue);
    } finally {
      wPlain.close();
      wMask.close();
      wMaskFx.close();
    }
  }, skip: skipReason);
}
