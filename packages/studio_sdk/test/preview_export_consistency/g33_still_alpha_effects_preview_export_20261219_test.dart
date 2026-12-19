import 'dart:math' as math;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G33: transparent still-image self alpha with non-identity crop /
/// colorBasic / transform2d preview == real encodeS1 export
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
List<int> opaqueRgba([int w = _w, int h = _h]) =>
    _rgbaOf(w, h, (x, y) => [20, 60, 220, 255]);
typedef Still = ({Uint8List bytes, String mime});
Still _png(Uint8List b) => (bytes: b, mime: 'image/png');

Future<File> _ffmpegStill(Directory root, String name, String lavfi, String ext) async {
  final f = File('${root.path}/$name.$ext');
  final r = await Process.run('ffmpeg', [
    '-v', 'error', '-y', '-f', 'lavfi', '-i', lavfi, '-frames:v', '1', f.path,
  ]);
  expect(r.exitCode, 0, reason: r.stderr.toString());
  return f;
}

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

List<int> _colorBasicExpected(
  List<int> rgb, {
  double exposureStops = 0.0,
  double contrast = 1.0,
  double saturation = 1.0,
}) {
  final e = math.pow(2.0, exposureStops).toDouble();
  final r0 = (_dec(rgb[0]) * e - 0.18) * contrast + 0.18;
  final g0 = (_dec(rgb[1]) * e - 0.18) * contrast + 0.18;
  final b0 = (_dec(rgb[2]) * e - 0.18) * contrast + 0.18;
  final luma = 0.2126 * r0 + 0.7152 * g0 + 0.0722 * b0;
  return [
    _enc(luma + saturation * (r0 - luma)),
    _enc(luma + saturation * (g0 - luma)),
    _enc(luma + saturation * (b0 - luma)),
  ];
}

void _expectCloseRgb(List<int> actual, List<int> expected, {int tol = 1, String? reason}) {
  expect(actual[3], 255, reason: reason);
  for (var c = 0; c < 3; c++) {
    expect((actual[c] - expected[c]).abs(), lessThanOrEqualTo(tol),
        reason: '$reason ch=$c actual=$actual expected=$expected');
  }
}

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File seed, int cw, int ch})> media(String tag) async {
    final root = Directory.systemTemp.createTempSync('g33-$tag-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final seed = await _colorClip(root, 'seed', 'red');
    final probe = await _importedStills(root, lib!, '$tag-probe', [seed], {});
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

  Future<Uint8List> bothSides(StudioWorkspace w, Directory root, String tag, [int frame = 1]) async {
    final pre = await _preview(w, frame);
    final exp = (await _exportCaptures(w, root, tag, [frame]))[frame]!;
    expect(_bytesEqual(pre, exp), isTrue, reason: '$tag preview != export');
    return pre;
  }

  group('PEC G33 still-alpha with crop / colorBasic / transform2d', () {
    test('S1: single-track black bg, transparent still + scale 0.5', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await still(
        m.root,
        'g33-s1',
        [m.seed],
        {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final pre = await bothSides(w, m.root, 's1');
      final y = m.ch ~/ 2;
      // Outside transform bounds: black
      expect(_rgbaAt(pre, m.cw, 4, y), [0, 0, 0, 255]);
      expect(_rgbaAt(pre, m.cw, m.cw - 4, y), [0, 0, 0, 255]);
      // Scaled transparent left half (x in [32, 64)): black
      for (final x in [36, 48, 58]) {
        expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 0, 255], reason: 'transparent scaled x=$x');
      }
      // Scaled opaque right half (x in [64, 96)): straight PNG [230, 40, 60]
      for (final x in [68, 80, 92]) {
        _expectCloseRgb(_rgbaAt(pre, m.cw, x, y), [230, 40, 60], tol: 1, reason: 'opaque scaled x=$x');
      }
    });

    test('S2: single-track non-black bg, transparent still + crop left 0.25', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final w = await still(
        m.root,
        'g33-s2',
        [m.seed],
        {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
        background: [0, 0, 1, 1],
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipCrop(c, {...identityCrop, 'left': 0.25}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final pre = await bothSides(w, m.root, 's2');
      final y = m.ch ~/ 2;
      // Cropped region (x < 32) and retained transparent source region (32 <= x < 64): blue bg [0, 0, 255, 255]
      for (final x in [4, 20, 36, 48, 60]) {
        expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 255, 255], reason: 'bg x=$x');
      }
      // Opaque right half (x >= 64): [230, 40, 60, 255]
      for (final x in [68, 96, 120]) {
        expect(_rgbaAt(pre, m.cw, x, y), [230, 40, 60, 255], reason: 'opaque x=$x');
      }
    });

    test('S3: single-track blue bg + colorBasic exposure +1', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final w = await still(
        m.root,
        'g33-s3',
        [m.seed],
        {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
        background: [0, 0, 1, 1],
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1.0}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final pre = await bothSides(w, m.root, 's3');
      final y = m.ch ~/ 2;
      // Transparent left half shows blue background unchanged
      for (final x in [4, 32, 60]) {
        expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 255, 255], reason: 'transparent bg x=$x');
      }
      // Opaque right half shows colorBasic exposure +1 applied to [230, 40, 60]
      final expColor = _colorBasicExpected([230, 40, 60], exposureStops: 1.0);
      for (final x in [68, 96, 120]) {
        _expectCloseRgb(_rgbaAt(pre, m.cw, x, y), expColor, tol: 1, reason: 'colored opaque x=$x');
      }
    });

    test('S4: simultaneous crop + colorBasic + transform2d with semi-transparent alpha 128', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      // Left half alpha 0, right half alpha 128
      final semiHalf = _rgbaOf(_w, _h, (x, y) => [230, 40, 60, x < _w ~/ 2 ? 0 : 128]);
      final w = await still(
        m.root,
        'g33-s4',
        [m.seed],
        {0: _png(encodeG27Png(_w, _h, semiHalf, colorType: 6))},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipCrop(c, {...identityCrop, 'left': 0.25}),
            expectedRevision: w.current.revision,
          );
          w.edit(
            SetClipColorBasic(c, {
              'exposureStops': 0.5,
              'contrast': 1.1,
              'saturation': 0.8,
            }),
            expectedRevision: w.current.revision,
          );
          w.edit(
            SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final pre = await bothSides(w, m.root, 's4');
      final y = m.ch ~/ 2;
      // Scaled transparent left half -> black
      expect(_rgbaAt(pre, m.cw, 48, y), [0, 0, 0, 255]);
      // Scaled semi-transparent right half (x in [68, 92]):
      // straight colorBasic over black with alpha = 128/255
      final graded = _colorBasicExpected(
        [230, 40, 60],
        exposureStops: 0.5,
        contrast: 1.1,
        saturation: 0.8,
      );
      final aEff = 128.0 / 255.0;
      final expectedBlack = [
        _enc(_dec(graded[0]) * aEff),
        _enc(_dec(graded[1]) * aEff),
        _enc(_dec(graded[2]) * aEff),
      ];
      for (final x in [72, 80, 88]) {
        _expectCloseRgb(_rgbaAt(pre, m.cw, x, y), expectedBlack, tol: 1, reason: 'semi combo x=$x');
      }
    });

    test('S5: PiP upper transparent still + scale 0.5 and + crop left 0.25', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final green = await _colorClip(m.root, 'green', 'green');
      // Reference lower green video pixel
      final refW = await still(m.root, 'g33-s5-ref', [green], {});
      final refGreen = _rgbaAt(await _preview(refW, 1), m.cw, m.cw ~/ 4, m.ch ~/ 2);

      // PiP + scale 0.5 on upper clip
      final wScale = await still(
        m.root,
        'g33-s5-scale',
        [green, m.seed],
        {1: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
        beforeStills: (w) {
          final upperClip = _setupPiP(w).upperClipId;
          w.edit(
            SetClipTransform(upperClip, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final pScale = await bothSides(wScale, m.root, 's5-scale');
      final y = m.ch ~/ 2;
      // Outside transform & scaled transparent half -> lower green video
      expect(_rgbaAt(pScale, m.cw, 8, y), refGreen);
      expect(_rgbaAt(pScale, m.cw, 48, y), refGreen);
      // Scaled opaque half -> upper red [230, 40, 60]
      _expectCloseRgb(_rgbaAt(pScale, m.cw, 80, y), [230, 40, 60], tol: 1);

      // PiP + crop left 0.25 on upper clip
      final wCrop = await still(
        m.root,
        'g33-s5-crop',
        [green, m.seed],
        {1: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
        beforeStills: (w) {
          final upperClip = _setupPiP(w).upperClipId;
          w.edit(
            SetClipCrop(upperClip, {...identityCrop, 'left': 0.25}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final pCrop = await bothSides(wCrop, m.root, 's5-crop');
      expect(_rgbaAt(pCrop, m.cw, 8, y), refGreen);
      expect(_rgbaAt(pCrop, m.cw, 48, y), refGreen);
      _expectCloseRgb(_rgbaAt(pCrop, m.cw, 96, y), [230, 40, 60], tol: 1);
    });

    test('S6: opacity 0.5 x still alpha x effect (opacity applied once)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final w = await still(
        m.root,
        'g33-s6',
        [m.seed],
        {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(SetClipOpacity(c, 0.5), expectedRevision: w.current.revision);
          w.edit(
            SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final pre = await bothSides(w, m.root, 's6');
      final y = m.ch ~/ 2;
      // Transparent scaled left half -> black
      expect(_rgbaAt(pre, m.cw, 48, y), [0, 0, 0, 255]);
      // Opaque scaled right half with opacity 0.5 applied ONCE (not 0.25)
      final once = [
        _enc(_dec(230) * 0.5),
        _enc(_dec(40) * 0.5),
        _enc(_dec(60) * 0.5),
      ];
      _expectCloseRgb(_rgbaAt(pre, m.cw, 80, y), once, tol: 1, reason: 'opacity once');
    });

    test('S7: regression (no-effect transparent still, opaque still + effect, video + effect)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      // 1) No-effect transparent still (G27 path untouched)
      final wNoEff = await still(
        m.root,
        'g33-s7-noeff',
        [m.seed],
        {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
      );
      final pNoEff = await bothSides(wNoEff, m.root, 's7-noeff');
      expect(_rgbaAt(pNoEff, m.cw, 32, m.ch ~/ 2), [0, 0, 0, 255]);
      expect(_rgbaAt(pNoEff, m.cw, 96, m.ch ~/ 2), [230, 40, 60, 255]);

      // 2) Opaque RGBA still + exposure +1 (hasTransparency == false -> stays on native)
      final wOpaque = await still(
        m.root,
        'g33-s7-opaque',
        [m.seed],
        {0: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': 1.0}),
            expectedRevision: w.current.revision,
          );
        },
      );
      await bothSides(wOpaque, m.root, 's7-opaque');

      // 3) Video + scale 0.5 (not an image asset -> stays on native)
      final wVid = await still(
        m.root,
        'g33-s7-vid',
        [m.seed],
        {},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      await bothSides(wVid, m.root, 's7-vid');
    });

    test('S8: boundaries (out-of-subset, canvas mismatch, mask+crop refused, corrupt fails closed, transition unchanged)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8');
      // 1) Interlaced Adam7 PNG + effect: stays out of subset, same code or byte-equal
      final interPng = encodeG27Png(_w, _h, halfAlpha(), colorType: 6, interlace: 1);
      final wInter = await still(
        m.root,
        'g33-s8-inter',
        [m.seed],
        {0: _png(interPng)},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final interPc = await _codeOf(() => _preview(wInter, 1));
      final interEc = await _codeOf(() => _exportCaptures(wInter, m.root, 's8-inter', [1]));
      expect(interEc, interPc);
      if (interPc == 'NO_ERROR') {
        await bothSides(wInter, m.root, 's8-inter-eq');
      }
      final wOdd = await still(
        m.root,
        'g33-s8-odd',
        [m.seed],
        {0: _png(encodeG27Png(65, 37, halfAlpha(65, 37), colorType: 6))},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final oddPc = await _codeOf(() => _preview(wOdd, 1));
      final oddEc = await _codeOf(() => _exportCaptures(wOdd, m.root, 's8-odd', [1]));
      expect(oddEc, oddPc);
      if (oddPc == 'NO_ERROR') {
        await bothSides(wOdd, m.root, 's8-odd-eq');
      }

      // Canvas mismatch (64x36 even size != 128x72 canvas) + effect -> stays native
      final wMismatch = await still(
        m.root,
        'g33-s8-mismatch',
        [m.seed],
        {0: _png(encodeG27Png(64, 36, halfAlpha(64, 36), colorType: 6))},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final mmPc = await _codeOf(() => _preview(wMismatch, 1));
      final mmEc = await _codeOf(() => _exportCaptures(wMismatch, m.root, 's8-mm', [1]));
      expect(mmEc, mmPc);
      if (mmPc == 'NO_ERROR') {
        await bothSides(wMismatch, m.root, 's8-mm-eq');
      }

      // WebP + effect -> stays out of subset, same code or byte-equal
      final webpFile = await _ffmpegStill(
        m.root,
        's8-webp',
        'color=c=red:s=${_w}x$_h,format=rgba',
        'webp',
      );
      final wWebp = await still(
        m.root,
        'g33-s8-webp',
        [m.seed],
        {0: (bytes: webpFile.readAsBytesSync(), mime: 'image/webp')},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipCrop(c, {...identityCrop, 'left': 0.25}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final wpPc = await _codeOf(() => _preview(wWebp, 1));
      final wpEc = await _codeOf(() => _exportCaptures(wWebp, m.root, 's8-webp', [1]));
      expect(wpEc, wpPc);

      // Mask + crop -> PEC G35 migration (G35 plan §3.8 #2): both sides succeed,
      // preview == export; cropped / still-transparent / mask-0 areas black.
      var wMask = await still(
        m.root,
        'g33-s8-mask',
        [m.seed],
        {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipCrop(c, {...identityCrop, 'left': 0.1}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final maskClipId = _trackClipIds(_videoTracks(wMask).first).first;
      wMask = await _attachMask(
        wMask,
        m.root,
        lib,
        'g33-s8-mask',
        [maskClipId],
        encodePng(_w, _h, halfMask()),
      );
      addTearDown(wMask.close);
      final preMask = await _preview(wMask, 1);
      final expMask = (await _exportCaptures(wMask, m.root, 's8-mask', [1]))[1]!;
      expect(_bytesEqual(preMask, expMask), isTrue, reason: 'G35 migrated S8 preview != export');
      final ym = m.ch ~/ 2;
      for (final x in [4, 36, 60]) {
        expect(_rgbaAt(preMask, m.cw, x, ym), [0, 0, 0, 255], reason: 'G35 migrated S8 black x=$x');
      }
      for (final x in [68, 96, 120]) {
        _expectCloseRgb(_rgbaAt(preMask, m.cw, x, ym), [230, 40, 60], tol: 1, reason: 'G35 migrated S8 visible x=$x');
      }

      // In-subset corrupt PNG + effect -> both sides fail closed with same non-NO_ERROR code
      final badPng = encodeG27Png(_w, _h, halfAlpha(), colorType: 6, corruptCrc: true);
      final wBad = await still(
        m.root,
        'g33-s8-bad',
        [m.seed],
        {0: _png(badPng)},
        beforeStills: (w) {
          final c = _trackClipIds(_videoTracks(w).first).first;
          w.edit(
            SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final badPc = await _codeOf(() => _preview(wBad, 1));
      final badEc = await _codeOf(() => _exportCaptures(wBad, m.root, 's8-bad', [1]));
      expect(badPc, isNot('NO_ERROR'));
      expect(badEc, badPc);
      // Transition window transparent still + effect -> stays out of G33, preview == export
      final seed2 = await _colorClip(m.root, 'seed2', 'blue');
      final wTr = await still(
        m.root,
        'g33-s8-tr',
        [m.seed, seed2],
        {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
        beforeStills: (w) {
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
          w.edit(
            SetDissolve(
              ids[0],
              ids[1],
              Q(BigInt.from(1), BigInt.from(6)),
              Q(BigInt.from(1), BigInt.from(6)),
            ),
            expectedRevision: w.current.revision,
          );
          w.edit(
            SetClipTransform(ids[0], {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final trPc = await _codeOf(() => _preview(wTr, 15));
      final trEc = await _codeOf(() => _exportCaptures(wTr, m.root, 's8-tr', [15]));
      expect(trEc, trPc);
      if (trPc == 'NO_ERROR') {
        await bothSides(wTr, m.root, 's8-tr-eq', 15);
      }
    });

    test('S9: program audio PCM byte-identical with/without transparent still + effect', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s9');
      final tone = await _toneClip(m.root, 'tone', 'green');
      final wBase = await still(
        m.root,
        'g33-s9-base',
        [tone, m.seed],
        {1: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
        beforeStills: _setupPiP,
      );
      final wWithStill = await still(
        m.root,
        'g33-s9-still',
        [tone, m.seed],
        {1: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6))},
        beforeStills: (w) {
          final upper = _setupPiP(w).upperClipId;
          w.edit(
            SetClipTransform(upper, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
            expectedRevision: w.current.revision,
          );
        },
      );
      final pcmBase = await captureExportProgramPcm(() async {
        await _exportCaptures(wBase, m.root, 's9-base', [1], includeAudio: true);
      });
      final pcmStill = await captureExportProgramPcm(() async {
        await _exportCaptures(wWithStill, m.root, 's9-still', [1], includeAudio: true);
      });
      expect(pcmBase.length, greaterThan(0));
      expect(_bytesEqual(pcmBase, pcmStill), isTrue);
    });
  });
}

