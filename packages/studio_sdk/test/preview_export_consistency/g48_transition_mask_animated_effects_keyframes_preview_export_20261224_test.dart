import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G48 SDK end-to-end tests (S1-S8): transition-window clip static mask
/// (identity & non-identity invertible static mask.transform) + same-clip
/// animated crop / transform2d / colorBasic keyframes preview == real encodeS1
/// export (preEncoderRgbaDiagnostic).
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const int _w = 128, _h = 72;
const List<num> _idTf = [1, 0, 0, 1, 0, 0];
const List<num> _tf = [1, 0, 0, 1, 10, 0];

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

int _maxDiff(List<int> a, List<int> b) {
  if (a.length != b.length) return 999;
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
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

void _chunk(BytesBuilder b, String type, List<int> data, {bool corruptCrc = false}) {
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
  final out = BytesBuilder()..add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 0, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()), corruptCrc: corruptCrc);
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

Uint8List _encodeRgbaPng(int w, int h, List<int> rgba) {
  final raw = BytesBuilder();
  final rowBytes = w * 4;
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(rgba.sublist(y * rowBytes, (y + 1) * rowBytes));
  }
  final out = BytesBuilder()..add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([8, 6, 0, 0, 0]);
  _chunk(out, 'IHDR', ihdr.toBytes());
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
  _chunk(out, 'IEND', const []);
  return out.toBytes();
}

List<int> _halfMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) x < w ~/ 2 ? 0 : 255,
];

List<int> _all255Mask([int w = _w, int h = _h]) => List<int>.filled(w * h, 255);

List<int> _rgbaOf(int w, int h, List<int> Function(int x, int y) px) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) ...px(x, y),
];

List<int> _opaqueStillRgba([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [20, 60, 220, 255]);

List<int> _transparentStillRgba([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [230, 40, 60, y < h ~/ 2 ? 0 : 255]);

// ---- Workspace & transition helpers ----------------------------------------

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

Map<String, dynamic> _kf(
  String id,
  String param,
  int n,
  int d,
  num value, {
  String interpolation = 'linear',
}) => {
  'id': id,
  'param': param,
  'localTime': {'n': '$n', 'd': d},
  'value': value,
  'interpolation': interpolation,
  'easing': null,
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
  w.edit(PasteClips(right, at: _q(1, 2)),
      expectedRevision: w.current.revision);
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
  w.edit(TrimClip(c1, 'out', _q(-1, 2)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(c2, 'in', _q(3, 10)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(c2, 'out', _q(-1, 5)),
      expectedRevision: w.current.revision);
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

({String baseLeftId, String baseRightId, String upperClipId})
_setupBaseTransitionWithUpperPiP(StudioWorkspace w, String kind) {
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final orig = _trackClipIds(v0);
  final c0 = orig[0], c1 = orig[1], c2 = orig[2];
  w.edit(TrimClip(c0, 'out', _q(-1, 2)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(c1, 'in', _q(3, 10)),
      expectedRevision: w.current.revision);
  w.edit(TrimClip(c1, 'out', _q(-1, 5)),
      expectedRevision: w.current.revision);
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
  w.edit(PasteClips(pRight, at: _q(1, 2)),
      expectedRevision: w.current.revision);
  w.edit(PasteClips(pUpper, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final baseIds = _trackClipIds(_videoTracks(w).first);
  final upperId =
      _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(
    SetClipTransform(upperId, {
      ...identityTransform2d,
      'scaleX': 0.35,
      'scaleY': 0.35,
      'translateX': 32.0,
      'translateY': 18.0,
    }),
    expectedRevision: w.current.revision,
  );
  w.edit(_transitionOp(kind, baseIds[0], baseIds[1]),
      expectedRevision: w.current.revision);
  return (baseLeftId: baseIds[0], baseRightId: baseIds[1], upperClipId: upperId);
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
  Map<String, Uint8List> clipStills, {
  void Function(Map<String, dynamic> d)? mutate,
}) async {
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
  mutate?.call(d);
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
  List<String> clipIds,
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
        'packagePath': 'assets/g48-mask-${hash.substring(7, 15)}.png',
        'role': 'mask',
      });
    }
    var n = 0;
    for (final cid in clipIds) {
      final eid = 'g48-mask-${n++}-$cid';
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
  });
}

void _setEffectKeyframes(
  Map<String, dynamic> d,
  String clipId,
  String effectType,
  List<Map<String, dynamic>> kfs,
) {
  final e = (d['effects'] as List).cast<Map>().singleWhere(
        (e) =>
            e['type'] == effectType &&
            (e['owner'] as Map)['id'] == clipId,
      );
  e['keyframes'] = kfs;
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
  final out = <int, Uint8List>{};
  for (var i = 0; i < frames.length; i += 4) {
    final chunk = frames.sublist(i, i + 4 > frames.length ? frames.length : i + 4);
    final receipt = await w.exportVideo(
      File('${root.path}/${name}_c$i.mp4'),
      captureFrames: chunk,
      includeEmbeddedAudio: includeAudio,
      includeEmbeddedAudioInProgramAudio: includeAudio,
    );
    final caps = receipt['preEncoderRgbaDiagnostic'] as List;
    expect(caps.length, chunk.length);
    for (final c in caps.cast<Map>()) {
      out[c['frame'] as int] =
          Uint8List.fromList((c['rgba'] as List).cast<int>());
    }
  }
  return out;
}

Future<String> _codeOf(Future<Object?> Function() f) async {
  try {
    await f();
    return 'NO_ERROR';
  } on StudioException catch (e) {
    return e.code;
  }
}

Future<(String, String)> _bothCodes(
  StudioWorkspace w,
  Directory root,
  String tag,
  int frame,
) async {
  final p = await _codeOf(() => w.previewTimelineAt(_q(frame, 30)));
  final e = await _codeOf(() => _exportCaptures(w, root, tag, [frame]));
  return (p, e);
}

Future<Map<int, Uint8List>> _assertThreeWayParity(
  StudioWorkspace w,
  Directory root,
  String tag,
  List<int> frames,
) async {
  final exp = await _exportCaptures(w, root, tag, frames);
  for (final f in frames) {
    final comp = await _preview(w, f);
    final tp = Uint8List.fromList((await w.previewTimelineAt(_q(f, 30))).rgba);
    final dComp = _maxDiff(comp, exp[f]!);
    final dTp = _maxDiff(tp, exp[f]!);
    expect(dComp, 0,
        reason: '$tag f$f compositor vs export maxChannelDiff=$dComp');
    expect(dTp, 0,
        reason: '$tag f$f previewTimelineAt vs export maxChannelDiff=$dTp');
  }
  return exp;
}

void main() {
  final lib = _mediaLibrary();
  if (lib == null) {
    test('skip: STUDIO_MEDIA_LIBRARY unavailable', () {},
        skip: 'no native lib');
    return;
  }

  late Directory root;
  late File redClip, greenClip, blueClip, redTone;
  late Uint8List halfMaskPng, all255MaskPng, opaqueStillPng, transStillPng;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('studio_pec_g48_');
    redClip = await _colorClip(root, 'red', '0xdd3333');
    greenClip = await _colorClip(root, 'green', '0x33bb44');
    blueClip = await _colorClip(root, 'blue', '0x2244cc');
    redTone = await _colorClip(root, 'red_tone', '0xdd3333', withTone: true);
    halfMaskPng = _encodeGrayPng(_w, _h, _halfMask());
    all255MaskPng = _encodeGrayPng(_w, _h, _all255Mask());
    opaqueStillPng = _encodeRgbaPng(_w, _h, _opaqueStillRgba());
    transStillPng = _encodeRgbaPng(_w, _h, _transparentStillRgba());
  });

  tearDownAll(() async {
    if (root.existsSync()) await root.delete(recursive: true);
  });

  group('PEC G48 transition-window mask + animated effects keyframes', () {
    test(
      'S1: single-track dissolve leg + identity static mask + animated crop keyframes',
      () async {
        var w = await _singleTrackTransition(
            root, lib, 'g48-s1', redClip, greenClip, 'dissolve');
        final left = _trackClipIds(_videoTracks(w).first)[0];
        w.edit(SetClipCrop(left, identityCrop),
            expectedRevision: w.current.revision);
        w = await _mutateAndReopen(w, root, lib, 'g48-s1', (d) {
          _setEffectKeyframes(d, left, 'crop', [
            _kf('s1-c0', 'left', 0, 1, 0.0),
            _kf('s1-c1', 'left', 1, 2, 0.45),
          ]);
        });
        w = await _attachMask(w, root, lib, 'g48-s1', [left], halfMaskPng,
            transform: _idTf);
        addTearDown(w.close);

        final exp = await _assertThreeWayParity(
            w, root, 'g48-s1', [2, 12, 15, 18, 28]);
        expect(_bytesEqual(exp[12]!, exp[18]!), isFalse,
            reason: 'animated crop keyframes must change frames across window');
      },
    );

    test(
      'S2: single-track dissolve right/both legs + non-identity mask.transform + animated transform2d & colorBasic + invert + opacity',
      () async {
        var w = await _singleTrackTransition(
            root, lib, 'g48-s2', redClip, greenClip, 'dissolve');
        final ids = _trackClipIds(_videoTracks(w).first);
        final left = ids[0], right = ids[1];
        w.edit(SetClipTransform(left, identityTransform2d),
            expectedRevision: w.current.revision);
        w.edit(SetClipColorBasic(right, identityColorBasic),
            expectedRevision: w.current.revision);
        w.edit(SetClipOpacity(right, 0.5),
            expectedRevision: w.current.revision);
        w = await _mutateAndReopen(w, root, lib, 'g48-s2', (d) {
          _setEffectKeyframes(d, left, 'transform2d', [
            _kf('s2-t0', 'translateX', 0, 1, -20.0),
            _kf('s2-t1', 'translateX', 1, 2, 20.0),
          ]);
          _setEffectKeyframes(d, right, 'colorBasic', [
            _kf('s2-b0', 'exposureStops', 0, 1, -0.8),
            _kf('s2-b1', 'exposureStops', 1, 2, 0.8),
          ]);
        });
        w = await _attachMask(w, root, lib, 'g48-s2', [left], halfMaskPng,
            transform: _tf, invert: false);
        w = await _attachMask(w, root, lib, 'g48-s2', [right], halfMaskPng,
            transform: _tf, invert: true);
        addTearDown(w.close);

        final exp = await _assertThreeWayParity(
            w, root, 'g48-s2', [2, 12, 15, 18, 28]);
        expect(_bytesEqual(exp[12]!, exp[18]!), isFalse,
            reason: 'animated transform2d + colorBasic must vary across window');
      },
    );

    test(
      'S3: single-track non-dissolve transitions (all 8) + identity & non-identity mask.transform + opaque still + animated keyframes',
      () async {
        for (var i = 0; i < _allEight.length; i++) {
          final kind = _allEight[i];
          final id = 'g48-s3-$kind';
          final useNonId = i.isOdd;
          final onRight = i % 3 == 2;
          var w = await _singleTrackTransition(
              root, lib, id, redClip, greenClip, kind);
          final ids = _trackClipIds(_videoTracks(w).first);
          final leg = onRight ? ids[1] : ids[0];
          w.edit(SetClipCrop(leg, identityCrop),
              expectedRevision: w.current.revision);
          w = await _mutateAndReopen(w, root, lib, id, (d) {
            _setEffectKeyframes(d, leg, 'crop', [
              _kf('$id-k0', 'left', 0, 1, 0.05),
              _kf('$id-k1', 'left', 1, 2, 0.35),
            ]);
          });
          w = await _attachMask(w, root, lib, id, [leg], halfMaskPng,
              transform: useNonId ? _tf : _idTf);
          addTearDown(w.close);
          await _assertThreeWayParity(w, root, id, [2, 15, 28]);
        }

        // Opaque still leg on dissolve (non-dissolve still legs return HANDLE_UNAVAILABLE via lumaHandlesAvailable, verified in S7)
        for (final kind in ['dissolve']) {
          final id = 'g48-s3-opaque-$kind';
          var w = await _singleTrackTransition(
              root, lib, id, redClip, greenClip, kind);
          final left = _trackClipIds(_videoTracks(w).first)[0];
          w.edit(SetClipColorBasic(left, identityColorBasic),
              expectedRevision: w.current.revision);
          w = await _replaceClipsWithStills(
            w, root, lib, id, {left: opaqueStillPng},
            mutate: (d) {
              _setEffectKeyframes(d, left, 'colorBasic', [
                _kf('$id-e0', 'exposureStops', 0, 1, -0.5),
                _kf('$id-e1', 'exposureStops', 1, 2, 0.6),
              ]);
            },
          );
          w = await _attachMask(w, root, lib, id, [left], halfMaskPng,
              transform: _tf);
          addTearDown(w.close);
          await _assertThreeWayParity(w, root, id, [2, 15, 28]);
        }
      },
    );

    test(
      'S4: single-track dissolve leg + decodable transparent still (G27) + identity & non-identity mask.transform + animated keyframes',
      () async {
        for (final entry in [('id', _idTf), ('tf', _tf)]) {
          final id = 'g48-s4-${entry.$1}';
          var w = await _singleTrackTransition(
              root, lib, id, redClip, greenClip, 'dissolve');
          final left = _trackClipIds(_videoTracks(w).first)[0];
          w.edit(SetClipCrop(left, identityCrop),
              expectedRevision: w.current.revision);
          w = await _replaceClipsWithStills(
            w, root, lib, id, {left: transStillPng},
            mutate: (d) {
              _setEffectKeyframes(d, left, 'crop', [
                _kf('$id-c0', 'left', 0, 1, 0.0),
                _kf('$id-c1', 'left', 1, 2, 0.35),
              ]);
            },
          );
          w = await _attachMask(w, root, lib, id, [left], halfMaskPng,
              transform: entry.$2);
          addTearDown(w.close);
          final exp = await _assertThreeWayParity(w, root, id, [2, 12, 15, 18, 28]);
          expect(_bytesEqual(exp[12]!, exp[18]!), isFalse,
              reason: '$id animated crop on transparent still leg changes frames');
        }
      },
    );

    test(
      'S5: multi-track bottom visible track & upper-track dissolve/wipe legs + static mask + animated keyframes',
      () async {
        // 2) Upper-track dissolve & wipe legs + non-identity mask.transform + animated crop
        final upperWorkspaces = <(String, StudioWorkspace)>[];
        for (final kind in ['dissolve', 'wipe']) {
          final id = 'g48-s5-upper-$kind';
          var w = await _importVideos(root, lib, id, [blueClip, redClip, greenClip]);
          final up = _setupUpperTransition(w, kind);
          w.edit(SetClipCrop(up.upperLeftId, identityCrop),
              expectedRevision: w.current.revision);
          w = await _mutateAndReopen(w, root, lib, id, (d) {
            _setEffectKeyframes(d, up.upperLeftId, 'crop', [
              _kf('$id-u0', 'left', 0, 1, 0.0),
              _kf('$id-u1', 'left', 1, 2, 0.35),
            ]);
          });
          w = await _attachMask(w, root, lib, id, [up.upperLeftId], halfMaskPng,
              transform: _tf);
          addTearDown(w.close);
          final codes = await _bothCodes(w, root, '$id-probe', 15);
          print('G48_S5_UPPER_${kind.toUpperCase()}_F15_CODES=${codes.$1}/${codes.$2}');
          upperWorkspaces.add((id, w));
        }
        for (final (id, w) in upperWorkspaces) {
          await _assertThreeWayParity(w, root, id, [2, 15, 28]);
        }

        // 1) Bottom visible track dissolve leg + non-identity mask.transform + animated crop
        {
          const id = 'g48-s5-base';
          var w = await _importVideos(root, lib, id, [redClip, greenClip, blueClip]);
          final mt = _setupBaseTransitionWithUpperPiP(w, 'dissolve');
          w.edit(SetClipCrop(mt.baseLeftId, identityCrop),
              expectedRevision: w.current.revision);
          w = await _mutateAndReopen(w, root, lib, id, (d) {
            _setEffectKeyframes(d, mt.baseLeftId, 'crop', [
              _kf('s5-b0', 'left', 0, 1, 0.0),
              _kf('s5-b1', 'left', 1, 2, 0.35),
            ]);
          });
          w = await _attachMask(w, root, lib, id, [mt.baseLeftId], halfMaskPng,
              transform: _tf);
          addTearDown(w.close);
          await _assertThreeWayParity(w, root, id, [2, 15, 28]);
        }

      },
    );

    test(
      'S6: invariants (constant keyframes == static G37/G41/G43; all-255 mask == no-mask; identity mask.transform == identity path)',
      () async {
        // 1) Constant crop keyframes == static crop (non-identity mask.transform, dissolve)
        var wStatic = await _singleTrackTransition(
            root, lib, 'g48-s6-stat', redClip, greenClip, 'dissolve');
        final leftS = _trackClipIds(_videoTracks(wStatic).first)[0];
        wStatic.edit(SetClipCrop(leftS, {...identityCrop, 'left': 0.25}),
            expectedRevision: wStatic.current.revision);
        wStatic = await _attachMask(
            wStatic, root, lib, 'g48-s6-stat', [leftS], halfMaskPng,
            transform: _tf);
        addTearDown(wStatic.close);
        final expStatic =
            await _assertThreeWayParity(wStatic, root, 'g48-s6-stat', [2, 15]);

        var wConst = await _singleTrackTransition(
            root, lib, 'g48-s6-const', redClip, greenClip, 'dissolve');
        final leftC = _trackClipIds(_videoTracks(wConst).first)[0];
        wConst.edit(SetClipCrop(leftC, identityCrop),
            expectedRevision: wConst.current.revision);
        wConst = await _mutateAndReopen(wConst, root, lib, 'g48-s6-const', (d) {
          _setEffectKeyframes(d, leftC, 'crop', [
            _kf('s6-c0', 'left', 0, 1, 0.25),
            _kf('s6-c1', 'left', 1, 2, 0.25),
          ]);
        });
        wConst = await _attachMask(
            wConst, root, lib, 'g48-s6-const', [leftC], halfMaskPng,
            transform: _tf);
        addTearDown(wConst.close);
        final expConst =
            await _assertThreeWayParity(wConst, root, 'g48-s6-const', [2, 15]);
        for (final f in [2, 15]) {
          expect(_maxDiff(expStatic[f]!, expConst[f]!), 0,
              reason: 'constant keyframe must equal static G41 at f$f');
        }

        // 2) All-255 identity mask == no-mask with same animated crop
        var wNoMask = await _singleTrackTransition(
            root, lib, 'g48-s6-nomask', redClip, greenClip, 'dissolve');
        final leftN = _trackClipIds(_videoTracks(wNoMask).first)[0];
        wNoMask.edit(SetClipCrop(leftN, identityCrop),
            expectedRevision: wNoMask.current.revision);
        wNoMask = await _mutateAndReopen(wNoMask, root, lib, 'g48-s6-nomask', (d) {
          _setEffectKeyframes(d, leftN, 'crop', [
            _kf('s6-n0', 'left', 0, 1, 0.0),
            _kf('s6-n1', 'left', 1, 2, 0.25),
          ]);
        });
        addTearDown(wNoMask.close);
        final expNoMask =
            await _assertThreeWayParity(wNoMask, root, 'g48-s6-nomask', [2, 15]);

        var wAll255 = await _singleTrackTransition(
            root, lib, 'g48-s6-all255', redClip, greenClip, 'dissolve');
        final leftA = _trackClipIds(_videoTracks(wAll255).first)[0];
        wAll255.edit(SetClipCrop(leftA, identityCrop),
            expectedRevision: wAll255.current.revision);
        wAll255 = await _mutateAndReopen(wAll255, root, lib, 'g48-s6-all255', (d) {
          _setEffectKeyframes(d, leftA, 'crop', [
            _kf('s6-a0', 'left', 0, 1, 0.0),
            _kf('s6-a1', 'left', 1, 2, 0.25),
          ]);
        });
        wAll255 = await _attachMask(
            wAll255, root, lib, 'g48-s6-all255', [leftA], all255MaskPng,
            transform: _idTf);
        addTearDown(wAll255.close);
        final expAll255 =
            await _assertThreeWayParity(wAll255, root, 'g48-s6-all255', [2, 15]);
        expect(_maxDiff(expNoMask[2]!, expAll255[2]!), 0,
            reason: 'all-255 identity mask must match no-mask exactly at f2');
        expect(_maxDiff(expNoMask[15]!, expAll255[15]!), lessThanOrEqualTo(2),
            reason: 'all-255 identity mask must match no-mask within <=2 rounding at dissolve f15');
      },
    );

    test(
      'S7: fail-closed boundaries preserved (mask keyframes, size mismatch, corrupt mask, singular transform, undeterminable still, wipe transparent still)',
      () async {
        // 1) Mask own keyframes
        {
          const id = 'g48-s7-maskkf';
          var w = await _singleTrackTransition(
              root, lib, id, redClip, greenClip, 'dissolve');
          final left = _trackClipIds(_videoTracks(w).first)[0];
          w.edit(SetClipCrop(left, identityCrop),
              expectedRevision: w.current.revision);
          w = await _mutateAndReopen(w, root, lib, id, (d) {
            _setEffectKeyframes(d, left, 'crop', [_kf('mk0', 'left', 0, 1, 0.1)]);
          });
          w = await _attachMask(
            w, root, lib, id, [left], halfMaskPng,
            transform: _tf,
            keyframes: [_kf('mkf', 'invert', 0, 1, 1)],
          );
          addTearDown(w.close);
          final c = await _bothCodes(w, root, id, 15);
          expect(c.$1, 'UNSUPPORTED_EDIT_TECHNIQUE');
          expect(c.$2, c.$1);
        }

        // 2) PEC G53 migration: 64x36 mask on 128x72 transition leg admitted;
        // three-way preview == export.
        {
          const id = 'g48-s7-size';
          var w = await _singleTrackTransition(
              root, lib, id, redClip, greenClip, 'dissolve');
          final left = _trackClipIds(_videoTracks(w).first)[0];
          w.edit(SetClipCrop(left, identityCrop),
              expectedRevision: w.current.revision);
          w = await _mutateAndReopen(w, root, lib, id, (d) {
            _setEffectKeyframes(d, left, 'crop', [_kf('sz0', 'left', 0, 1, 0.1)]);
          });
          w = await _attachMask(
            w, root, lib, id, [left], _encodeGrayPng(64, 36, _halfMask(64, 36)),
            transform: _tf,
          );
          addTearDown(w.close);
          final c = await _bothCodes(w, root, id, 15);
          expect(c.$1, 'NO_ERROR');
          expect(c.$2, 'NO_ERROR');
          await _assertThreeWayParity(w, root, 'g48-s7-size-parity', [15, 2]);
        }

        // 3) Corrupt mask PNG (bad CRC)
        {
          const id = 'g48-s7-corrupt';
          var w = await _singleTrackTransition(
              root, lib, id, redClip, greenClip, 'dissolve');
          final left = _trackClipIds(_videoTracks(w).first)[0];
          w.edit(SetClipCrop(left, identityCrop),
              expectedRevision: w.current.revision);
          w = await _mutateAndReopen(w, root, lib, id, (d) {
            _setEffectKeyframes(d, left, 'crop', [_kf('cr0', 'left', 0, 1, 0.1)]);
          });
          w = await _attachMask(
            w, root, lib, id, [left],
            _encodeGrayPng(_w, _h, _halfMask(), corruptCrc: true),
            transform: _tf,
          );
          addTearDown(w.close);
          final c = await _bothCodes(w, root, id, 15);
          expect(c.$1, isNot('NO_ERROR'));
          expect(c.$2, c.$1);
        }

        // 4) Singular mask.transform
        {
          const id = 'g48-s7-singular';
          var w = await _singleTrackTransition(
              root, lib, id, redClip, greenClip, 'dissolve');
          final left = _trackClipIds(_videoTracks(w).first)[0];
          w.edit(SetClipCrop(left, identityCrop),
              expectedRevision: w.current.revision);
          w = await _mutateAndReopen(w, root, lib, id, (d) {
            _setEffectKeyframes(d, left, 'crop', [_kf('sg0', 'left', 0, 1, 0.1)]);
          });
          w = await _attachMask(
            w, root, lib, id, [left], halfMaskPng,
            transform: const [0, 0, 0, 0, 0, 0],
          );
          addTearDown(w.close);
          final c = await _bothCodes(w, root, id, 15);
          expect(c.$1, 'UNSUPPORTED_EDIT_TECHNIQUE');
          expect(c.$2, c.$1);
        }

        // 5) Undeterminable still
        {
          const id = 'g48-s7-undet';
          var w = await _singleTrackTransition(
              root, lib, id, redClip, greenClip, 'dissolve');
          final left = _trackClipIds(_videoTracks(w).first)[0];
          w.edit(SetClipCrop(left, identityCrop),
              expectedRevision: w.current.revision);
          w = await _replaceClipsWithStills(
            w, root, lib, id, {left: Uint8List.fromList([0x00, 0x01, 0x02, 0x03])},
            mutate: (d) {
              _setEffectKeyframes(d, left, 'crop', [_kf('ud0', 'left', 0, 1, 0.1)]);
            },
          );
          w = await _attachMask(w, root, lib, id, [left], halfMaskPng,
              transform: _tf);
          addTearDown(w.close);
          final c = await _bothCodes(w, root, id, 15);
          expect(c.$1, isNot('NO_ERROR'));
          expect(c.$2, c.$1);
        }

        // 6) Transparent still on non-dissolve wipe leg -> HANDLE_UNAVAILABLE
        {
          const id = 'g48-s7-wipe-trans';
          var w = await _singleTrackTransition(
              root, lib, id, redClip, greenClip, 'wipe');
          final left = _trackClipIds(_videoTracks(w).first)[0];
          w.edit(SetClipCrop(left, identityCrop),
              expectedRevision: w.current.revision);
          w = await _replaceClipsWithStills(
            w, root, lib, id, {left: transStillPng},
            mutate: (d) {
              _setEffectKeyframes(d, left, 'crop', [
                _kf('wt0', 'left', 0, 1, 0.0),
                _kf('wt1', 'left', 1, 2, 0.3),
              ]);
            },
          );
          w = await _attachMask(w, root, lib, id, [left], halfMaskPng,
              transform: _tf);
          addTearDown(w.close);
          final c = await _bothCodes(w, root, id, 15);
          expect(c.$1, 'HANDLE_UNAVAILABLE');
          expect(c.$2, 'HANDLE_UNAVAILABLE');
        }
      },
    );

    test(
      'S8: program audio PCM byte-for-byte parity with/without transition-leg mask + animated effects',
      () async {
        Future<Uint8List> pcm(String id, bool masked) async {
          var w = await _importVideos(root, lib, id, [redTone, redClip, greenClip]);
          final up = _setupUpperTransition(w, 'dissolve');
          w.edit(SetClipCrop(up.upperLeftId, identityCrop),
              expectedRevision: w.current.revision);
          w = await _replaceClipsWithStills(
            w, root, lib, id, {up.upperLeftId: opaqueStillPng},
            mutate: (d) {
              _setEffectKeyframes(d, up.upperLeftId, 'crop', [
                _kf('$id-a0', 'left', 0, 1, 0.0),
                _kf('$id-a1', 'left', 1, 2, 0.3),
              ]);
            },
          );
          if (masked) {
            w = await _attachMask(
                w, root, lib, id, [up.upperLeftId], halfMaskPng,
                transform: _tf);
          }
          addTearDown(w.close);
          return captureExportProgramPcm(() async {
            await _exportCaptures(w, root, id, [15], includeAudio: true);
          });
        }

        final a = await pcm('g48-s8-nomask', false);
        final b = await pcm('g48-s8-mask', true);
        print('G48_S8_PCM_BYTES=${a.length}');
        expect(a.length, 768000);
        expect(_bytesEqual(a, b), isTrue,
            reason: 'program audio PCM must be byte-for-byte identical');
      },
    );
  });
}
