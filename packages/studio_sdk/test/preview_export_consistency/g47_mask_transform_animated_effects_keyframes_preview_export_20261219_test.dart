import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G47 SDK end-to-end tests (S1-S8): non-identity invertible static
/// mask.transform clip mask + same-clip animated crop / transform2d /
/// colorBasic keyframes preview == real encodeS1 export
/// (preEncoderRgbaDiagnostic).
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const int _w = 128, _h = 72;

/// Non-identity invertible mask transform (translate +10 px in x).
const List<num> _tf = [1, 0, 0, 1, 10, 0];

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

Future<File> _colorClip(Directory root, String name, String color) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=${_w}x$_h:r=30:d=1',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-an',
    f.path,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

Future<File> _toneClip(Directory root, String name, String color) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=${_w}x$_h:r=30:d=1',
    '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=1',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-c:a', 'aac', '-ar', '48000', '-ac', '2',
    f.path,
  ]);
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

void _chunk(BytesBuilder b, String type, List<int> data) {
  _u32(b, data.length);
  final td = [...ascii.encode(type), ...data];
  b.add(td);
  _u32(b, _crc32(td));
}

Uint8List _encodeGrayPng(int w, int h, List<int> gray) {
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
  _chunk(out, 'IDAT', ZLibCodec().encode(raw.toBytes()));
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

// ---- Workspace helpers -----------------------------------------------------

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

String _firstClip(StudioWorkspace w) => _trackClipIds(_videoTracks(w).first).first;

Map _clipById(Map<String, dynamic> d, String id) {
  for (final t in (d['sequences'] as List).first['tracks'] as List) {
    for (final i in (t as Map)['items'] as List) {
      if ((i as Map)['id'] == id) return i;
    }
  }
  throw StateError('clip $id');
}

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
  w.edit(
    PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final upper = _trackClipIds(
    _videoTracks(w).singleWhere((t) => t['id'] == v1Id),
  ).single;
  return (bottomClipId: c0, upperClipId: upper);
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
  _rewriteStoredSnapshot('${root.path}/db', doc);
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
  List<num> transform = _tf,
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
        'packagePath': 'assets/${hash.substring(7)}.png',
        'role': 'mask',
      });
    }
    for (final cid in clipIds) {
      final eid = 'g47-mask-$cid';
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

Future<StudioWorkspace> _projectWithStills(
  Directory root,
  String lib,
  String id,
  List<File> seeds,
  Map<int, Uint8List> stills, {
  void Function(StudioWorkspace w)? beforeStills,
  void Function(Map<String, dynamic> d)? mutate,
}) async {
  var w = _open(root, lib, id)..openDemo();
  for (final f in seeds) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  beforeStills?.call(w);
  if (stills.isEmpty && mutate == null) return w;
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
    final hash = rawBytesHash(e.value);
    await w.putVerifiedBlob(hash, e.value);
    asset['kind'] = 'image';
    asset['streams'] = <dynamic>[];
    asset['name'] = 'still';
    asset['originalBlobHash'] = hash;
    asset['contentFingerprint'] = hash;
    (raw['blobs'] as List).add({
      'bytes': e.value.length.toString(),
      'hash': hash,
      'mime': 'image/png',
      'packagePath': 'originals/${hash.substring(7)}',
      'role': 'original',
    });
    (clip['source'] as Map)['streamId'] = null;
  }
  mutate?.call(raw);
  final doc = ProjectDocument.fromJson(raw);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', doc);
  return _open(root, lib, id)..openDemo();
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

Future<Map<int, Uint8List>> _assertThreeWayParity(
  StudioWorkspace w,
  Directory root,
  String name,
  List<int> frames,
) async {
  final exported = await _exportCaptures(w, root, name, frames);
  for (final f in frames) {
    final comp = await _preview(w, f);
    final tl = await w.previewTimelineAt(Q(BigInt.from(f), BigInt.from(30)));
    expect(
      _bytesEqual(comp, exported[f]!),
      isTrue,
      reason: '$name frame $f compositor != export',
    );
    expect(
      _bytesEqual(tl.rgba, exported[f]!),
      isTrue,
      reason: '$name frame $f previewTimelineAt != export',
    );
  }
  return exported;
}

Future<(String, String)> _bothCodes(
  StudioWorkspace w,
  Directory root,
  String name,
  int frame,
) async {
  final p = await _codeOf(() => _preview(w, frame));
  final e = await _codeOf(() => _exportCaptures(w, root, name, [frame]));
  return (p, e);
}

Future<StudioWorkspace> _singleTrackTransition(
  Directory root,
  String lib,
  String id,
  File a,
  File b, {
  required String kind,
}) async {
  var w = await _projectWithStills(root, lib, id, [a, b], const {}, beforeStills: (w) {
    final ids0 = _trackClipIds(_videoTracks(w).first);
    w.edit(TrimClip(ids0[0], 'out', Q(BigInt.from(-1), BigInt.from(2))),
        expectedRevision: w.current.revision);
    w.edit(TrimClip(ids0[1], 'in', Q(BigInt.from(3), BigInt.from(10))),
        expectedRevision: w.current.revision);
    w.edit(TrimClip(ids0[1], 'out', Q(BigInt.from(-1), BigInt.from(5))),
        expectedRevision: w.current.revision);
    final right = buildClipboard(w.current, [ids0[1]]);
    w.edit(DeleteClip(ids0[1], ripple: false),
        expectedRevision: w.current.revision);
    w.edit(PasteClips(right, at: Q(BigInt.from(1), BigInt.from(2))),
        expectedRevision: w.current.revision);
    final ids = _trackClipIds(_videoTracks(w).first);
    final b = Q(BigInt.one, BigInt.from(6));
    w.edit(
      kind == 'dissolve'
          ? SetDissolve(ids[0], ids[1], b, b)
          : SetWipeTransition(ids[0], ids[1], b, b, direction: 'left'),
      expectedRevision: w.current.revision,
    );
    w.edit(
      SetClipCrop(ids[0], identityCrop),
      expectedRevision: w.current.revision,
    );
  }, mutate: (d) {
    final crop = (d['effects'] as List)
        .cast<Map>()
        .singleWhere((e) => e['type'] == 'crop');
    crop['keyframes'] = [
      _kf('tr-c1', 'left', 0, 1, 0.0),
      _kf('tr-c2', 'left', 1, 2, 0.3),
    ];
  });
  return w;
}

void main() {
  final lib = _mediaLibrary();
  final halfPng = _encodeGrayPng(_w, _h, _halfMask());
  final all255Png = _encodeGrayPng(_w, _h, _all255Mask());
  final opaquePng = _encodeRgbaPng(_w, _h, _opaqueStillRgba());
  final transPng = _encodeRgbaPng(_w, _h, _transparentStillRgba());

  Future<({Directory root, File red, File green, File blue})> setup(
    String tag,
  ) async {
    final root = await Directory.systemTemp.createTemp('g47_${tag}_');
    addTearDown(() => root.delete(recursive: true));
    final red = await _colorClip(root, 'red', 'red');
    final green = await _colorClip(root, 'green', 'green');
    final blue = await _colorClip(root, 'blue', 'blue');
    return (root: root, red: red, green: green, blue: blue);
  }

  group('PEC G47 SDK preview == export (S1-S8)', () {
    test('S1: single-track video + non-identity mask.transform + animated crop (3-way parity & frame change)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await setup('s1');
      var w = await _projectWithStills(
        m.root, lib, 'g47-s1', [m.red], const {},
        beforeStills: (w) {
          w.edit(
            SetClipCrop(_firstClip(w), identityCrop),
            expectedRevision: w.current.revision,
          );
        },
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'crop');
          e['keyframes'] = [
            _kf('s1-k1', 'left', 0, 1, 0.0),
            _kf('s1-k2', 'left', 1, 1, 0.9),
          ];
        },
      );
      w = await _attachMask(w, m.root, lib, 'g47-s1', [_firstClip(w)], halfPng);
      addTearDown(w.close);

      final out = await _assertThreeWayParity(w, m.root, 's1-out', [2, 15, 25]);
      expect(_bytesEqual(out[2]!, out[25]!), isFalse,
          reason: 'animated crop must change masked boundary across frames');
      // Mask boundary (mask x=64) is shifted by +10 to source x~74.
      // At frame 2 (left ~ 0.047), x=84 is inside both shifted mask and crop -> red visible.
      // At frame 25 (left ~ 0.75 -> ~96px), x=84 is cropped out -> black.
      expect(_rgbaAt(out[2]!, _w, 84, _h ~/ 2)[0], greaterThan(150));
      expect(_rgbaAt(out[25]!, _w, 84, _h ~/ 2)[0], lessThan(20));
    });

    test('S2: single-track video + non-identity mask.transform + animated colorBasic and animated transform2d', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await setup('s2');

      // Animated colorBasic
      var wc = await _projectWithStills(
        m.root, lib, 'g47-s2-cb', [m.blue], const {},
        beforeStills: (w) {
          w.edit(
            SetClipColorBasic(_firstClip(w), identityColorBasic),
            expectedRevision: w.current.revision,
          );
        },
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'colorBasic');
          e['keyframes'] = [
            _kf('s2-cb1', 'exposureStops', 0, 1, -1.0),
            _kf('s2-cb2', 'exposureStops', 1, 1, 1.5),
          ];
        },
      );
      wc = await _attachMask(wc, m.root, lib, 'g47-s2-cb', [_firstClip(wc)], halfPng);
      addTearDown(wc.close);
      final outCb = await _assertThreeWayParity(wc, m.root, 's2-cb-out', [2, 15, 25]);
      expect(_bytesEqual(outCb[2]!, outCb[25]!), isFalse);

      // Animated transform2d
      var wt = await _projectWithStills(
        m.root, lib, 'g47-s2-tf', [m.red], const {},
        beforeStills: (w) {
          w.edit(
            SetClipTransform(_firstClip(w), identityTransform2d),
            expectedRevision: w.current.revision,
          );
        },
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'transform2d');
          e['keyframes'] = [
            _kf('s2-tf1', 'scaleX', 0, 1, 1.0),
            _kf('s2-tf2', 'scaleX', 1, 1, 0.5),
          ];
        },
      );
      wt = await _attachMask(wt, m.root, lib, 'g47-s2-tf', [_firstClip(wt)], halfPng);
      addTearDown(wt.close);
      final outTf = await _assertThreeWayParity(wt, m.root, 's2-tf-out', [2, 15, 25]);
      expect(_bytesEqual(outTf[2]!, outTf[25]!), isFalse);
    });

    test('S3: opaque still + non-identity mask.transform + animated effects; invert mask; static opacity 0.5 once', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await setup('s3');

      Future<StudioWorkspace> makeCase(
        String id, {
        required bool invert,
        required double opacity,
      }) async {
        var w = await _projectWithStills(
          m.root, lib, id, [m.red], {0: opaquePng},
          beforeStills: (w) {
            final cid = _firstClip(w);
            w.edit(SetClipCrop(cid, identityCrop),
                expectedRevision: w.current.revision);
            if (opacity != 1.0) {
              w.edit(SetClipOpacity(cid, opacity),
                  expectedRevision: w.current.revision);
            }
          },
          mutate: (d) {
            final e = (d['effects'] as List)
                .cast<Map>()
                .singleWhere((e) => e['type'] == 'crop');
            e['keyframes'] = [
              _kf('$id-k1', 'left', 0, 1, 0.0),
              _kf('$id-k2', 'left', 1, 1, 0.3),
            ];
          },
        );
        w = await _attachMask(w, m.root, lib, id, [_firstClip(w)], halfPng,
            invert: invert);
        addTearDown(w.close);
        return w;
      }

      final wFull = await makeCase('g47-s3-full', invert: true, opacity: 1.0);
      final wHalf = await makeCase('g47-s3-half', invert: true, opacity: 0.5);
      final outFull = await _assertThreeWayParity(wFull, m.root, 's3-full', [2, 20]);
      final outHalf = await _assertThreeWayParity(wHalf, m.root, 's3-half', [2, 20]);
      // With invert:true, left half is visible; opacity 0.5 dims blue channel once (~half linear, not quarter).
      final bFull = _rgbaAt(outFull[2]!, _w, 16, _h ~/ 2)[2];
      final bHalf = _rgbaAt(outHalf[2]!, _w, 16, _h ~/ 2)[2];
      expect(bFull, greaterThan(180));
      expect(bHalf, inInclusiveRange(120, 185));
    });

    test('S4: decodable transparent still (G27) + non-identity mask.transform + animated effects', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await setup('s4');
      var w = await _projectWithStills(
        m.root, lib, 'g47-s4', [m.red], {0: transPng},
        beforeStills: (w) {
          w.edit(SetClipCrop(_firstClip(w), identityCrop),
              expectedRevision: w.current.revision);
        },
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'crop');
          e['keyframes'] = [
            _kf('s4-k1', 'left', 0, 1, 0.0),
            _kf('s4-k2', 'left', 1, 1, 0.7),
          ];
        },
      );
      w = await _attachMask(w, m.root, lib, 'g47-s4', [_firstClip(w)], halfPng);
      addTearDown(w.close);
      final out = await _assertThreeWayParity(w, m.root, 's4-out', [2, 15, 25]);
      // Top half of transparent still has alpha=0 -> black even on right side.
      expect(_rgbaAt(out[2]!, _w, 100, 10).sublist(0, 3), [0, 0, 0]);
      // Bottom-right has alpha=255 and mask=255 -> red visible.
      expect(_rgbaAt(out[2]!, _w, 100, 56)[0], greaterThan(180));
      expect(_bytesEqual(out[2]!, out[25]!), isFalse);
    });

    test('S5: multi-track upper-track video and transparent still + non-identity mask.transform + animated effects', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await setup('s5');

      // Upper-track video over green bottom track
      var wv = await _projectWithStills(
        m.root, lib, 'g47-s5-vid', [m.green, m.red], const {},
        beforeStills: (w) {
          final pip = _setupPiP(w);
          w.edit(SetClipCrop(pip.upperClipId, identityCrop),
              expectedRevision: w.current.revision);
        },
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'crop');
          e['keyframes'] = [
            _kf('s5v-k1', 'left', 0, 1, 0.0),
            _kf('s5v-k2', 'left', 1, 1, 0.4),
          ];
        },
      );
      final upperVid = _trackClipIds(_videoTracks(wv)[1]).single;
      wv = await _attachMask(wv, m.root, lib, 'g47-s5-vid', [upperVid], halfPng);
      addTearDown(wv.close);
      final outV = await _assertThreeWayParity(wv, m.root, 's5-vid-out', [2, 20]);
      // Left masked region shows green bottom track.
      expect(_rgbaAt(outV[2]!, _w, 16, _h ~/ 2)[1], greaterThan(100));
      expect(_rgbaAt(outV[2]!, _w, 100, _h ~/ 2)[0], greaterThan(150));

      // Upper-track transparent still over green bottom track
      var ws = await _projectWithStills(
        m.root, lib, 'g47-s5-still', [m.green, m.red], {1: transPng},
        beforeStills: (w) {
          final pip = _setupPiP(w);
          w.edit(SetClipTransform(pip.upperClipId, identityTransform2d),
              expectedRevision: w.current.revision);
        },
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'transform2d');
          e['keyframes'] = [
            _kf('s5s-k1', 'scaleX', 0, 1, 1.0),
            _kf('s5s-k2', 'scaleX', 1, 1, 0.7),
          ];
        },
      );
      final upperStill = _trackClipIds(_videoTracks(ws)[1]).single;
      ws = await _attachMask(ws, m.root, lib, 'g47-s5-still', [upperStill], halfPng);
      addTearDown(ws.close);
      final outS = await _assertThreeWayParity(ws, m.root, 's5-still-out', [2, 20]);
      // Top-right transparent region reveals green bottom track.
      expect(_rgbaAt(outS[2]!, _w, 100, 10)[1], greaterThan(100));
      // Bottom-right opaque+masked-in region shows red still.
      expect(_rgbaAt(outS[2]!, _w, 100, 56)[0], greaterThan(180));
    });

    test('S6: invariants — all-255 transformed mask == no-mask; constant-kf == static G38/G42; identity mask.transform == G46', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await setup('s6');

      // Scale 2x with (-2, -2) shift keeps every source pixel centre strictly
      // inside the all-255 mask (no border falloff), as in G42 S6.
      const cover = <num>[2, 0, 0, 2, -2, -2];

      // 1) all-255 transformed mask + animated crop == no-mask animated crop
      Future<StudioWorkspace> animCrop(String id, bool masked) async {
        var w = await _projectWithStills(
          m.root, lib, id, [m.red], const {},
          beforeStills: (w) {
            w.edit(SetClipCrop(_firstClip(w), identityCrop),
                expectedRevision: w.current.revision);
          },
          mutate: (d) {
            final e = (d['effects'] as List)
                .cast<Map>()
                .singleWhere((e) => e['type'] == 'crop');
            e['keyframes'] = [
              _kf('$id-k1', 'left', 0, 1, 0.0),
              _kf('$id-k2', 'left', 1, 1, 0.4),
            ];
          },
        );
        if (masked) {
          w = await _attachMask(w, m.root, lib, id, [_firstClip(w)], all255Png,
              transform: cover);
        }
        addTearDown(w.close);
        return w;
      }

      final wNoMask = await animCrop('g47-s6-nomask', false);
      final wAll255 = await animCrop('g47-s6-all255', true);
      final pNoMask = await _assertThreeWayParity(wNoMask, m.root, 's6-nomask', [2, 15, 25]);
      final pAll255 = await _assertThreeWayParity(wAll255, m.root, 's6-all255', [2, 15, 25]);
      for (final f in [2, 15, 25]) {
        expect(_bytesEqual(pNoMask[f]!, pAll255[f]!), isTrue,
            reason: 'all-255 transformed mask must match no-mask at frame $f');
      }

      // 2) constant-kf == static G38 (video) and static G42 (transparent still)
      for (final isTrans in [false, true]) {
        final tag = isTrans ? 'g42' : 'g38';
        final stills = isTrans ? {0: transPng} : const <int, Uint8List>{};
        var wStatic = await _projectWithStills(
          m.root, lib, 'g47-s6-static-$tag', [m.red], stills,
          beforeStills: (w) {
            w.edit(
              SetClipCrop(_firstClip(w), {...identityCrop, 'left': 0.25}),
              expectedRevision: w.current.revision,
            );
          },
        );
        wStatic = await _attachMask(
            wStatic, m.root, lib, 'g47-s6-static-$tag', [_firstClip(wStatic)], halfPng);
        addTearDown(wStatic.close);

        var wConst = await _projectWithStills(
          m.root, lib, 'g47-s6-const-$tag', [m.red], stills,
          beforeStills: (w) {
            w.edit(SetClipCrop(_firstClip(w), identityCrop),
                expectedRevision: w.current.revision);
          },
          mutate: (d) {
            final e = (d['effects'] as List)
                .cast<Map>()
                .singleWhere((e) => e['type'] == 'crop');
            e['keyframes'] = [
              _kf('$tag-c1', 'left', 0, 1, 0.25),
              _kf('$tag-c2', 'left', 1, 1, 0.25),
            ];
          },
        );
        wConst = await _attachMask(
            wConst, m.root, lib, 'g47-s6-const-$tag', [_firstClip(wConst)], halfPng);
        addTearDown(wConst.close);

        final pSt = await _assertThreeWayParity(wStatic, m.root, 's6-st-$tag', [10]);
        final pCo = await _assertThreeWayParity(wConst, m.root, 's6-co-$tag', [10]);
        expect(_bytesEqual(pSt[10]!, pCo[10]!), isTrue,
            reason: 'constant-kf must match static $tag byte-for-byte');
      }

      // 3) mask.transform identity == G46 identity-mask animated combination
      Future<StudioWorkspace> idCase(String id, List<num> tf) async {
        var w = await _projectWithStills(
          m.root, lib, id, [m.red], const {},
          beforeStills: (w) {
            w.edit(SetClipCrop(_firstClip(w), identityCrop),
                expectedRevision: w.current.revision);
          },
          mutate: (d) {
            final e = (d['effects'] as List)
                .cast<Map>()
                .singleWhere((e) => e['type'] == 'crop');
            e['keyframes'] = [
              _kf('$id-i1', 'left', 0, 1, 0.0),
              _kf('$id-i2', 'left', 1, 1, 0.7),
            ];
          },
        );
        w = await _attachMask(w, m.root, lib, id, [_firstClip(w)], halfPng,
            transform: tf);
        addTearDown(w.close);
        return w;
      }
      final wIdA = await idCase('g47-s6-id-a', const [1, 0, 0, 1, 0, 0]);
      final wIdB = await idCase('g47-s6-id-b', const [1, 0, 0, 1, 0, 0]);
      final pA = await _assertThreeWayParity(wIdA, m.root, 's6-id-a', [2, 15, 25]);
      final pB = await _assertThreeWayParity(wIdB, m.root, 's6-id-b', [2, 15, 25]);
      for (final f in [2, 15, 25]) {
        expect(_bytesEqual(pA[f]!, pB[f]!), isTrue);
      }
      expect(_bytesEqual(pA[2]!, pA[25]!), isFalse,
          reason: 'animated keyframes change the frame');
    });

    test('S7: fail-closed boundaries (singular mask.transform, mask kf, dissolve/wipe legs, size mismatch, undeterminable still)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await setup('s7');

      // 1) Singular (non-invertible) mask.transform + animated crop
      var wTf = await _projectWithStills(
        m.root, lib, 'g47-s7-tf', [m.red], const {},
        beforeStills: (w) => w.edit(
          SetClipCrop(_firstClip(w), identityCrop),
          expectedRevision: w.current.revision,
        ),
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'crop');
          e['keyframes'] = [_kf('tf1', 'left', 0, 1, 0.1)];
        },
      );
      wTf = await _attachMask(
        wTf, m.root, lib, 'g47-s7-tf', [_firstClip(wTf)], halfPng,
        transform: const [1, 2, 2, 4, 0, 0],
      );
      addTearDown(wTf.close);
      final cTf = await _bothCodes(wTf, m.root, 's7-tf', 5);
      expect(cTf.$1, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(cTf.$2, cTf.$1);

      // 2) Mask own keyframes + animated crop
      var wMkf = await _projectWithStills(
        m.root, lib, 'g47-s7-mkf', [m.red], const {},
        beforeStills: (w) => w.edit(
          SetClipCrop(_firstClip(w), identityCrop),
          expectedRevision: w.current.revision,
        ),
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'crop');
          e['keyframes'] = [_kf('mkf1', 'left', 0, 1, 0.1)];
        },
      );
      wMkf = await _attachMask(
        wMkf, m.root, lib, 'g47-s7-mkf', [_firstClip(wMkf)], halfPng,
        keyframes: [_kf('m-own', 'invert', 0, 1, 0)],
      );
      addTearDown(wMkf.close);
      final cMkf = await _bothCodes(wMkf, m.root, 's7-mkf', 5);
      expect(cMkf.$1, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(cMkf.$2, cMkf.$1);

      // 3) Dissolve transition leg with mask + animated crop (inside f=15 & outside f=2)
      var wDis = await _singleTrackTransition(
          m.root, lib, 'g47-s7-dis', m.red, m.green, kind: 'dissolve');
      wDis = await _attachMask(
          wDis, m.root, lib, 'g47-s7-dis', [_firstClip(wDis)], halfPng);
      addTearDown(wDis.close);
      for (final f in [15, 2]) {
        final cDis = await _bothCodes(wDis, m.root, 's7-dis-f$f', f);
        expect(cDis.$1, 'UNSUPPORTED_EDIT_TECHNIQUE',
            reason: 'dissolve leg f=$f preview refused');
        expect(cDis.$2, 'UNSUPPORTED_EDIT_TECHNIQUE',
            reason: 'dissolve leg f=$f export refused');
      }

      // 4) Wipe transition leg with mask + animated crop (inside f=15 & outside f=2)
      var wWipe = await _singleTrackTransition(
          m.root, lib, 'g47-s7-wipe', m.red, m.green, kind: 'wipe');
      wWipe = await _attachMask(
          wWipe, m.root, lib, 'g47-s7-wipe', [_firstClip(wWipe)], halfPng);
      addTearDown(wWipe.close);
      for (final f in [15, 2]) {
        final cWipe = await _bothCodes(wWipe, m.root, 's7-wipe-f$f', f);
        expect(cWipe.$1, isNot('NO_ERROR'),
            reason: 'wipe leg f=$f preview refused');
        expect(cWipe.$2, cWipe.$1,
            reason: 'wipe leg f=$f preview/export same error code');
      }

      // 5) Mask size mismatch (64x36 mask on 128x72 video) + animated crop
      var wSz = await _projectWithStills(
        m.root, lib, 'g47-s7-sz', [m.red], const {},
        beforeStills: (w) => w.edit(
          SetClipCrop(_firstClip(w), identityCrop),
          expectedRevision: w.current.revision,
        ),
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'crop');
          e['keyframes'] = [_kf('sz1', 'left', 0, 1, 0.1)];
        },
      );
      wSz = await _attachMask(
        wSz, m.root, lib, 'g47-s7-sz', [_firstClip(wSz)],
        _encodeGrayPng(64, 36, _halfMask(64, 36)),
      );
      addTearDown(wSz.close);
      final cSz = await _bothCodes(wSz, m.root, 's7-sz', 5);
      expect(cSz.$1, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(cSz.$2, cSz.$1);

      // 6) Undeterminable still (valid JPEG, decodable by FFmpeg, undeterminable opacity in Dart) + mask + animated crop
      final jpgFile = File('${m.root.path}/undet.jpg');
      final jpgRes = await Process.run('ffmpeg', [
        '-v', 'error', '-y', '-f', 'lavfi', '-i', 'color=c=red:s=${_w}x$_h',
        '-frames:v', '1', jpgFile.path,
      ]);
      expect(jpgRes.exitCode, 0, reason: '${jpgRes.stderr}');
      var wUndet = await _projectWithStills(
        m.root, lib, 'g47-s7-undet', [m.red], {0: await jpgFile.readAsBytes()},
        beforeStills: (w) => w.edit(
          SetClipCrop(_firstClip(w), identityCrop),
          expectedRevision: w.current.revision,
        ),
        mutate: (d) {
          final e = (d['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'crop');
          e['keyframes'] = [_kf('u1', 'left', 0, 1, 0.1)];
        },
      );
      wUndet = await _attachMask(
          wUndet, m.root, lib, 'g47-s7-undet', [_firstClip(wUndet)], halfPng);
      addTearDown(wUndet.close);
      final cUndet = await _bothCodes(wUndet, m.root, 's7-undet', 5);
      expect(cUndet.$1, 'UNSUPPORTED_EDIT_TECHNIQUE');
      expect(cUndet.$2, cUndet.$1);
    });

    test('S8: program audio PCM byte-for-byte parity with/without non-identity mask.transform + animated effects', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await setup('s8');
      final tone = await _toneClip(m.root, 'tone', 'blue');

      Future<Uint8List> pcm(String id, bool masked) async {
        var w = await _projectWithStills(
          m.root, lib, id, [tone, m.red], {1: opaquePng},
          beforeStills: (w) {
            final upper = _setupPiP(w).upperClipId;
            w.edit(SetClipCrop(upper, identityCrop),
                expectedRevision: w.current.revision);
          },
          mutate: (d) {
            final e = (d['effects'] as List)
                .cast<Map>()
                .singleWhere((e) => e['type'] == 'crop');
            e['keyframes'] = [
              _kf('$id-a1', 'left', 0, 1, 0.0),
              _kf('$id-a2', 'left', 1, 1, 0.3),
            ];
          },
        );
        if (masked) {
          final upper = _trackClipIds(_videoTracks(w)[1]).single;
          w = await _attachMask(w, m.root, lib, id, [upper], halfPng);
        }
        addTearDown(w.close);
        return captureExportProgramPcm(() async {
          await _exportCaptures(w, m.root, id, [1], includeAudio: true);
        });
      }

      final a = await pcm('g47-s8-nomask', false);
      final b = await pcm('g47-s8-mask', true);
      print('G47_S8_PCM_BYTES=${a.length}');
      expect(a.length, greaterThan(0));
      expect(_bytesEqual(a, b), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
