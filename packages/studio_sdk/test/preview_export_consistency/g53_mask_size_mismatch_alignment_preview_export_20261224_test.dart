import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G53 SDK end-to-end tests (S1-S8): clip mask vs video frame size mismatch
/// alignment (M1 stretch-to-frame + bilinear sampling; identity clamp-to-edge,
/// non-identity inverse-map-then-scale with out-of-bounds 0; same-size
/// structural fast path byte-identical; non-transition & transition legs).
/// Redo after the unpushed G53 implementation was lost in the cloud computer
/// outage.
/// Linux host Dart VM CPU verification only (dart2js/wasm may differ by up to
/// 1 ULP on trig/half-way rounding); preview/export remain inconsistent overall.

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
  final res = await Process.run('ffmpeg', args);
  expect(res.exitCode, 0, reason: '${res.stderr}');
  return f;
}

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
  bool corruptCrc = false,
}) {
  final g = List<int>.filled(w * h, 0);
  final x0 = w ~/ 5;
  final y0 = h ~/ 5;
  final x1 = (w * 4) ~/ 5;
  final y1 = (h * 4) ~/ 5;
  for (var y = y0; y < y1 && y < h; y++) {
    for (var x = x0; x < x1 && x < w; x++) {
      g[y * w + x] = 255;
    }
  }
  return _encodeGrayPng(w, h, g, corruptCrc: corruptCrc);
}

Uint8List _halfAlphaStill({int w = _w, int h = _h}) {
  final rgba = List<int>.filled(w * h * 4, 0);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final o = (y * w + x) * 4;
      rgba[o] = 230;
      rgba[o + 1] = 170;
      rgba[o + 2] = 40;
      rgba[o + 3] = x < w ~/ 2 ? 0 : 192;
    }
  }
  return _encodeRgbaPng(w, h, rgba);
}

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
        'packagePath': 'assets/g53-mask-${hash.substring(7, 15)}.png',
        'role': 'mask',
      });
    }
    final eid = 'g53-mask-$clipId';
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
  w.edit(
    PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final ul = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(
    PasteClips(p2, at: _q(1, 2), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final ur = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != ul);
  w.edit(_transitionOp(kind, ul, ur), expectedRevision: w.current.revision);
  return (bottomClipId: c0, upperLeftId: ul, upperRightId: ur);
}

void _addCrop(StudioWorkspace w, String clipId) {
  w.edit(
    SetClipCrop(clipId, {...identityCrop, 'left': 0.1}),
    expectedRevision: w.current.revision,
  );
}

void main() {
  final lib = _mediaLibrary();
  final skipReason = lib == null ? 'STUDIO_MEDIA_LIBRARY unavailable' : null;
  late Directory root;
  late File redMp4, blueMp4, greenMp4, toneMp4;
  late Uint8List mask64x36, mask128x72, mask512x512, mask72x128;

  final kfTranslate = [
    _mkf('kf-0', 0, 1, [1, 0, 0, 1, -8, 0]),
    _mkf('kf-1', 29, 30, [1, 0, 0, 1, 12, 6]),
  ];
  final kfTranslateLeg = [
    _mkf('kf-l0', 0, 1, [1, 0, 0, 1, -8, 0]),
    _mkf('kf-l1', 7, 15, [1, 0, 0, 1, 10, 4]),
  ];

  setUpAll(() async {
    if (lib == null) return;
    root = await Directory.systemTemp.createTemp('g53_mask_size_mismatch_');
    redMp4 = await _colorClip(root, 'red', '0xd04030');
    blueMp4 = await _colorClip(root, 'blue', '0x3060d0');
    greenMp4 = await _colorClip(root, 'green', '0x30b050');
    toneMp4 = await _colorClip(root, 'tone', '0xc05040', withTone: true);
    mask64x36 = _rectMaskPng(64, 36);
    mask128x72 = _rectMaskPng(128, 72);
    mask512x512 = _rectMaskPng(512, 512);
    mask72x128 = _rectMaskPng(72, 128);
  });

  tearDownAll(() async {
    if (lib == null) return;
    if (root.existsSync()) await root.delete(recursive: true);
  });

  test('S1: single-track video + 64x36 static identity mask (upscale to 128x72) 3-way parity', () async {
    var wPlain = await _importVideos(root, lib!, 's1_plain', [redMp4]);
    var wMask = await _importVideos(root, lib, 's1_mask', [redMp4]);
    final c = _trackClipIds(_videoTracks(wMask).first).single;
    wMask = await _attachMask(wMask, root, lib, 's1_mask', c, mask64x36);
    try {
      final plainCap = await _assertThreeWayParity(wPlain, root, 's1_plain', [0, 15]);
      final maskCap = await _assertThreeWayParity(wMask, root, 's1_mask', [0, 15]);
      expect(_bytesEqual(plainCap[0]!, maskCap[0]!), isFalse);
    } finally {
      wPlain.close();
      wMask.close();
    }
  }, skip: skipReason);

  test('S2: non-uniform aspect masks (512x512, 72x128) + invert 3-way parity', () async {
    for (final entry in [
      ('sq512', mask512x512, false),
      ('port72x128_inv', mask72x128, true),
    ]) {
      var w = await _importVideos(root, lib!, 's2_${entry.$1}', [blueMp4]);
      final c = _trackClipIds(_videoTracks(w).first).single;
      w = await _attachMask(w, root, lib, 's2_${entry.$1}', c, entry.$2, invert: entry.$3);
      try {
        await _assertThreeWayParity(w, root, 's2_${entry.$1}', [0, 10]);
      } finally {
        w.close();
      }
    }
  }, skip: skipReason);

  test('S3: static non-identity transform & keyframed transform (G49/G50) + 64x36 mask 3-way parity', () async {
    var wStatic = await _importVideos(root, lib!, 's3_static', [redMp4]);
    final cs = _trackClipIds(_videoTracks(wStatic).first).single;
    wStatic = await _attachMask(
      wStatic,
      root,
      lib,
      's3_static',
      cs,
      mask64x36,
      transform: const [1, 0, 0, 1, 10, -4],
    );

    var wKf = await _importVideos(root, lib, 's3_kf', [redMp4]);
    final ck = _trackClipIds(_videoTracks(wKf).first).single;
    wKf = await _attachMask(wKf, root, lib, 's3_kf', ck, mask64x36, keyframes: kfTranslate);

    var wKfFx = await _importVideos(root, lib, 's3_kf_fx', [redMp4]);
    final ckf = _trackClipIds(_videoTracks(wKfFx).first).single;
    _addCrop(wKfFx, ckf);
    wKfFx = await _attachMask(wKfFx, root, lib, 's3_kf_fx', ckf, mask64x36, keyframes: kfTranslate);

    try {
      await _assertThreeWayParity(wStatic, root, 's3_static', [0, 15]);
      final kfCap = await _assertThreeWayParity(wKf, root, 's3_kf', [0, 15, 29]);
      expect(_bytesEqual(kfCap[0]!, kfCap[29]!), isFalse);
      final kfxCap = await _assertThreeWayParity(wKfFx, root, 's3_kf_fx', [0, 15, 29]);
      expect(_bytesEqual(kfxCap[0]!, kfxCap[29]!), isFalse);
    } finally {
      wStatic.close();
      wKf.close();
      wKfFx.close();
    }
  }, skip: skipReason);

  test('S4: same-clip effects + transparent still with 64x36 mask 3-way parity', () async {
    var wFx = await _importVideos(root, lib!, 's4_fx', [redMp4]);
    final cfx = _trackClipIds(_videoTracks(wFx).first).single;
    _addCrop(wFx, cfx);
    wFx = await _attachMask(wFx, root, lib, 's4_fx', cfx, mask64x36);

    var wStill = await _importVideos(root, lib, 's4_still', [redMp4]);
    final cst = _trackClipIds(_videoTracks(wStill).first).single;
    _addCrop(wStill, cst);
    wStill = await _replaceClipsWithStills(wStill, root, lib, 's4_still', {cst: _halfAlphaStill()});
    wStill = await _attachMask(wStill, root, lib, 's4_still', cst, mask64x36, keyframes: kfTranslate);

    var wStillTf = await _importVideos(root, lib, 's4_still_tf', [redMp4]);
    final cst2 = _trackClipIds(_videoTracks(wStillTf).first).single;
    wStillTf = await _replaceClipsWithStills(wStillTf, root, lib, 's4_still_tf', {cst2: _halfAlphaStill()});
    wStillTf = await _attachMask(
      wStillTf,
      root,
      lib,
      's4_still_tf',
      cst2,
      mask64x36,
      transform: const [1, 0, 0, 1, 6, 3],
    );

    try {
      await _assertThreeWayParity(wFx, root, 's4_fx', [0, 10]);
      final stCap = await _assertThreeWayParity(wStill, root, 's4_still', [0, 15, 29]);
      expect(_bytesEqual(stCap[0]!, stCap[29]!), isFalse);
      await _assertThreeWayParity(wStillTf, root, 's4_still_tf', [0, 10]);
    } finally {
      wFx.close();
      wStill.close();
      wStillTf.close();
    }
  }, skip: skipReason);

  test('S5: transition legs (dissolve & wipe, single & multi-track, G52 keyframes) + 64x36 mask 3-way parity', () async {
    var wDis = await _singleTrackTransition(root, lib!, 's5_dis', redMp4, blueMp4, 'dissolve');
    final disIds = _trackClipIds(_videoTracks(wDis).first);
    wDis = await _attachMask(wDis, root, lib, 's5_dis', disIds[0], mask64x36, keyframes: kfTranslateLeg);

    var wWipe = await _singleTrackTransition(root, lib, 's5_wipe', redMp4, blueMp4, 'wipe');
    final wipeIds = _trackClipIds(_videoTracks(wWipe).first);
    wWipe = await _attachMask(
      wWipe,
      root,
      lib,
      's5_wipe',
      wipeIds[1],
      mask64x36,
      transform: const [1, 0, 0, 1, -6, 4],
    );

    var wMt = await _importVideos(root, lib, 's5_mt', [greenMp4, redMp4, blueMp4]);
    final u = _setupUpperTransition(wMt, 'dissolve');
    wMt = await _attachMask(wMt, root, lib, 's5_mt', u.upperLeftId, mask64x36, keyframes: kfTranslateLeg);
    wMt = await _attachMask(wMt, root, lib, 's5_mt', u.upperRightId, mask72x128);

    try {
      await _assertThreeWayParity(wDis, root, 's5_dis', [0, 12, 15, 22]);
      await _assertThreeWayParity(wWipe, root, 's5_wipe', [0, 12, 15, 22]);
      await _assertThreeWayParity(wMt, root, 's5_mt', [0, 12, 15, 22]);
    } finally {
      wDis.close();
      wWipe.close();
      wMt.close();
    }
  }, skip: skipReason);

  test('S6: same-size degeneration (128x72 mask across G26/G36/G49/G52) 3-way parity', () async {
    var wG26 = await _importVideos(root, lib!, 's6_g26', [redMp4]);
    final c26 = _trackClipIds(_videoTracks(wG26).first).single;
    wG26 = await _attachMask(wG26, root, lib, 's6_g26', c26, mask128x72);

    var wG49 = await _importVideos(root, lib, 's6_g49', [redMp4]);
    final c49 = _trackClipIds(_videoTracks(wG49).first).single;
    wG49 = await _attachMask(wG49, root, lib, 's6_g49', c49, mask128x72, keyframes: kfTranslate);

    var wG52 = await _singleTrackTransition(root, lib, 's6_g52', redMp4, blueMp4, 'dissolve');
    final ids52 = _trackClipIds(_videoTracks(wG52).first);
    wG52 = await _attachMask(wG52, root, lib, 's6_g52', ids52[0], mask128x72, keyframes: kfTranslateLeg);

    try {
      await _assertThreeWayParity(wG26, root, 's6_g26', [0, 15]);
      await _assertThreeWayParity(wG49, root, 's6_g49', [0, 15, 29]);
      await _assertThreeWayParity(wG52, root, 's6_g52', [0, 12, 15, 22]);
    } finally {
      wG26.close();
      wG49.close();
      wG52.close();
    }
  }, skip: skipReason);

  test('S7: fail-closed preserved (corrupt mask, non-grayscale, wrong still size, invert kf, singular)', () async {
    Future<void> checkRefused(String tag, StudioWorkspace w, String expectedCode) async {
      try {
        final pCode = await _captureCode(() async {
          await _compositorPreview(w, 0);
        });
        final eCode = await _captureCode(() async {
          await w.exportVideo(File('${root.path}/s7_$tag.mp4'));
        });
        expect(pCode, expectedCode, reason: '$tag preview');
        expect(eCode, expectedCode, reason: '$tag export');
      } finally {
        w.close();
      }
    }

    var wCorrupt = await _importVideos(root, lib!, 's7_corrupt', [redMp4]);
    final c1 = _trackClipIds(_videoTracks(wCorrupt).first).single;
    wCorrupt = await _attachMask(wCorrupt, root, lib, 's7_corrupt', c1, _rectMaskPng(64, 36, corruptCrc: true));
    await checkRefused('corrupt', wCorrupt, 'MASK_MEDIA_UNSUPPORTED');

    var wRgba = await _importVideos(root, lib, 's7_rgba', [redMp4]);
    final c2 = _trackClipIds(_videoTracks(wRgba).first).single;
    wRgba = await _attachMask(wRgba, root, lib, 's7_rgba', c2, _halfAlphaStill(w: 64, h: 36));
    await checkRefused('rgba', wRgba, 'MASK_MEDIA_UNSUPPORTED');

    // Transparent still decoded size != canvas (64x36 still on 128x72 canvas), keyframed canvas-size mask (G51 path).
    var wBadStill = await _importVideos(root, lib, 's7_bad_still', [redMp4]);
    final c3 = _trackClipIds(_videoTracks(wBadStill).first).single;
    wBadStill = await _replaceClipsWithStills(wBadStill, root, lib, 's7_bad_still', {c3: _halfAlphaStill(w: 64, h: 36)});
    wBadStill = await _attachMask(wBadStill, root, lib, 's7_bad_still', c3, mask128x72, keyframes: kfTranslate);
    await checkRefused('bad_still', wBadStill, 'UNSUPPORTED_EDIT_TECHNIQUE');

    var wInvKf = await _importVideos(root, lib, 's7_inv_kf', [redMp4]);
    final c4 = _trackClipIds(_videoTracks(wInvKf).first).single;
    wInvKf = await _attachMask(wInvKf, root, lib, 's7_inv_kf', c4, mask64x36, keyframes: [
      _mkf('kf-inv', 0, 1, 1, param: 'invert'),
    ]);
    await checkRefused('inv_kf', wInvKf, 'UNSUPPORTED_EDIT_TECHNIQUE');

    var wSing = await _importVideos(root, lib, 's7_sing', [redMp4]);
    final c5 = _trackClipIds(_videoTracks(wSing).first).single;
    wSing = await _attachMask(wSing, root, lib, 's7_sing', c5, mask64x36, transform: const [0, 0, 0, 0, 0, 0]);
    await checkRefused('singular', wSing, 'UNSUPPORTED_EDIT_TECHNIQUE');
  }, skip: skipReason);

  test('S8: program audio PCM byte-for-byte parity (mismatched-size mask vs same-size mask)', () async {
    Future<StudioWorkspace> build(String id, Uint8List maskPng) async {
      var w = await _importVideos(root, lib!, id, [toneMp4, redMp4, blueMp4]);
      final u = _setupUpperTransition(w, 'dissolve');
      w = await _attachMask(w, root, lib, id, u.upperLeftId, maskPng, keyframes: kfTranslateLeg);
      return w;
    }

    final wSame = await build('s8_same', mask128x72);
    final wMis = await build('s8_mismatch', mask64x36);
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
      final samePcm = await pcm(wSame, 's8_same');
      final misPcm = await pcm(wMis, 's8_mismatch');
      // ignore: avoid_print
      print('G53_S8_PCM_BYTES=${misPcm.length}');
      expect(misPcm.length, greaterThan(0));
      expect(_bytesEqual(samePcm, misPcm), isTrue);
    } finally {
      wSame.close();
      wMis.close();
    }
  }, skip: skipReason);
}
