import 'dart:math' as math;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G35: transparent still-image self alpha + G26 clip mask with non-identity crop /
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

int _maxDiff(List<int> a, List<int> b) {
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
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
    final root = Directory.systemTemp.createTempSync('g35-$tag-');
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

  String firstClip(StudioWorkspace w) =>
      _trackClipIds(_videoTracks(w).first).first;

  void cropLeft(StudioWorkspace w, String c, [double left = 0.25]) => w.edit(
      SetClipCrop(c, {...identityCrop, 'left': left}),
      expectedRevision: w.current.revision);
  void exposure(StudioWorkspace w, String c, [double stops = 1.0]) => w.edit(
      SetClipColorBasic(c, {...identityColorBasic, 'exposureStops': stops}),
      expectedRevision: w.current.revision);
  void scaleHalf(StudioWorkspace w, String c) => w.edit(
      SetClipTransform(c, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
      expectedRevision: w.current.revision);

  /// Imports stills, then optionally attaches [mask] to the clip at [maskClip]
  /// (video-track clip index; default the edited still).
  Future<StudioWorkspace> still(
    Directory root,
    String id,
    List<File> seeds,
    Map<int, Still> stills, {
    void Function(StudioWorkspace w)? beforeStills,
    List<Object?>? background,
    Uint8List? mask,
    bool invert = false,
    int? maskClip,
    List<num>? maskTransform,
  }) async {
    var w = await _importedStills(root, lib!, id, seeds, stills,
        beforeStills: beforeStills, background: background);
    if (mask != null) {
      final clips = [
        for (final t in _videoTracks(w)) ..._trackClipIds(t),
      ];
      final cid = maskClip == null ? clips[stills.keys.first] : clips[maskClip];
      w = await _attachMask(w, root, lib, id, [cid], mask, invert: invert);
      if (maskTransform != null) {
        final d = w.current.toJson();
        final e = (d['effects'] as List).cast<Map>().firstWhere((e) => e['type'] == 'mask');
        e['parameters']['transform'] = maskTransform;
        final doc = ProjectDocument.fromJson(d);
        w.close();
        _rewriteStoredSnapshot('${root.path}/db', doc);
        w = _open(root, lib, id)..openDemo();
      }
    }
    addTearDown(w.close);
    return w;
  }

  Future<Uint8List> bothSides(StudioWorkspace w, Directory root, String tag, [int frame = 1]) async {
    final pre = await _preview(w, frame);
    final exp = (await _exportCaptures(w, root, tag, [frame]))[frame]!;
    expect(_bytesEqual(pre, exp), isTrue, reason: '$tag preview != export');
    return pre;
  }

  Future<(String, String)> bothCodes(StudioWorkspace w, Directory root, String tag, [int frame = 1]) async {
    final pc = await _codeOf(() => _preview(w, frame));
    final ec = await _codeOf(() => _exportCaptures(w, root, tag, [frame]));
    return (pc, ec);
  }

  final halfAlphaPng = encodeG27Png(_w, _h, halfAlpha(), colorType: 6);
  final leftHalfMaskPng = encodePng(_w, _h, halfMask());
  final fullMaskPng = encodePng(_w, _h, List<int>.filled(_w * _h, 255));
  const black = [0, 0, 0, 255];

  group('PEC G35 transparent still + clip mask + crop / colorBasic / transform2d', () {
    test('S1: single-track black bg, G27 RGBA transparent still + left 0 / right 255 mask + crop left 0.25', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final w = await still(m.root, 'g35-s1', [m.seed], {0: _png(halfAlphaPng)},
          mask: leftHalfMaskPng,
          beforeStills: (w) => cropLeft(w, firstClip(w)));
      final pre = await bothSides(w, m.root, 's1');
      final y = m.ch ~/ 2;
      // crop x < 32, still transparent / mask 0 for x < 64: black.
      for (final x in [4, 20, 36, 48, 60]) {
        expect(_rgbaAt(pre, m.cw, x, y), black, reason: 'black x=$x');
      }
      for (final x in [68, 96, 120]) {
        _expectCloseRgb(_rgbaAt(pre, m.cw, x, y), [230, 40, 60], tol: 1, reason: 'visible x=$x');
      }
    });

    test('S2: G29 palette + tRNS / 16-bit RGBA and G31 RGB + tRNS transparent stills + mask + exposure +1', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final variants = <String, Still>{
        'palette': _png(encodeG27Png(_w, _h, [
          for (var y = 0; y < _h; y++)
            for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 0 : 1,
        ], colorType: 3, palette: [230, 40, 60, 230, 40, 60], trns: [0, 255])),
        'png16': _png(encodeG27Png(_w, _h, [
          for (final v in halfAlpha()) ...[v, 0],
        ], colorType: 6, bitDepth: 16)),
        'rgbTrns': _png(encodeG27Png(_w, _h, [
          for (var y = 0; y < _h; y++)
            for (var x = 0; x < _w; x++) ...(x < _w ~/ 2 ? [0, 0, 255] : [230, 40, 60]),
        ], colorType: 2, trns: [0, 0, 0, 0, 0, 255])),
      };
      final graded = _colorBasicExpected([230, 40, 60], exposureStops: 1.0);
      for (final e in variants.entries) {
        final w = await still(m.root, 'g35-s2-${e.key}', [m.seed], {0: e.value},
            mask: leftHalfMaskPng,
            background: [0, 0, 1, 1],
            beforeStills: (w) => exposure(w, firstClip(w)));
        final pre = await bothSides(w, m.root, 's2-${e.key}');
        final y = m.ch ~/ 2;
        for (final x in [4, 32, 60]) {
          expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 255, 255], reason: '${e.key} bg x=$x');
        }
        for (final x in [68, 96, 120]) {
          _expectCloseRgb(_rgbaAt(pre, m.cw, x, y), graded, tol: 1, reason: '${e.key} graded x=$x');
        }
      }
    });

    test('S3: single-track blue bg + transform2d scale 0.5; mask boundary scales with content', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final w = await still(m.root, 'g35-s3', [m.seed], {0: _png(halfAlphaPng)},
          mask: leftHalfMaskPng,
          background: [0, 0, 1, 1],
          beforeStills: (w) => scaleHalf(w, firstClip(w)));
      final pre = await bothSides(w, m.root, 's3');
      final y = m.ch ~/ 2;
      // outside transform x < 32 / >= 96; scaled left half (transparent & mask 0) [32, 64)
      for (final x in [4, 28, 36, 48, 60, 100, 124]) {
        expect(_rgbaAt(pre, m.cw, x, y), [0, 0, 255, 255], reason: 'bg x=$x');
      }
      for (final x in [68, 80, 92]) {
        _expectCloseRgb(_rgbaAt(pre, m.cw, x, y), [230, 40, 60], tol: 1, reason: 'visible x=$x');
      }
    });

    test('S4: crop + colorBasic + transform2d (rotation / translation) + alpha 128 + partial gray mask', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      // Left quarter alpha 0, rest alpha 128.
      final semi = _rgbaOf(_w, _h, (x, y) => [230, 40, 60, x < _w ~/ 4 ? 0 : 128]);
      // Mask: left half 128, right half 255 (vertical split at x = 64).
      final partial = [for (var y = 0; y < _h; y++) for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 128 : 255];
      final w = await still(m.root, 'g35-s4', [m.seed],
          {0: _png(encodeG27Png(_w, _h, semi, colorType: 6))},
          mask: encodePng(_w, _h, partial),
          beforeStills: (w) {
            final c = firstClip(w);
            cropLeft(w, c);
            w.edit(
              SetClipColorBasic(c, {'exposureStops': 0.5, 'contrast': 1.1, 'saturation': 0.8}),
              expectedRevision: w.current.revision,
            );
            w.edit(
              SetClipTransform(c, {...identityTransform2d, 'rotationDeg': 10.0, 'translateY': 2.0}),
              expectedRevision: w.current.revision,
            );
          });
      final pre = await bothSides(w, m.root, 's4');
      final graded = _colorBasicExpected([230, 40, 60], exposureStops: 0.5, contrast: 1.1, saturation: 0.8);
      List<int> blackOf(double a) => [
            _enc(_dec(graded[0]) * a),
            _enc(_dec(graded[1]) * a),
            _enc(_dec(graded[2]) * a),
          ];
      final y = m.ch ~/ 2;
      // Interior pixels away from boundaries: source x in [32, 64) -> a = 128/255 * 128/255.
      _expectCloseRgb(_rgbaAt(pre, m.cw, 48, y), blackOf(128 / 255 * 128 / 255), tol: 1, reason: 'partial mask');
      // source x in [64, 128) -> a = 128/255.
      _expectCloseRgb(_rgbaAt(pre, m.cw, 90, y), blackOf(128 / 255), tol: 1, reason: 'full mask');
      // cropped / transparent source x < 32 -> black.
      expect(_rgbaAt(pre, m.cw, 20, y), black, reason: 'cropped');
    });

    test('S5: PiP upper transparent still + mask + scale 0.5 / crop shows lower video', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      final green = await _colorClip(m.root, 'green', 'green');
      final refW = await still(m.root, 'g35-s5-ref', [green], {});
      final refGreen = _rgbaAt(await _preview(refW, 1), m.cw, m.cw ~/ 4, m.ch ~/ 2);
      final y = m.ch ~/ 2;

      final wScale = await still(m.root, 'g35-s5-scale', [green, m.seed], {1: _png(halfAlphaPng)},
          mask: leftHalfMaskPng, maskClip: 1,
          beforeStills: (w) => scaleHalf(w, _setupPiP(w).upperClipId));
      final pScale = await bothSides(wScale, m.root, 's5-scale');
      for (final x in [8, 48]) {
        expect(_maxDiff(_rgbaAt(pScale, m.cw, x, y), refGreen), lessThanOrEqualTo(1), reason: 'lower x=$x');
      }
      _expectCloseRgb(_rgbaAt(pScale, m.cw, 80, y), [230, 40, 60], tol: 1);

      final wCrop = await still(m.root, 'g35-s5-crop', [green, m.seed], {1: _png(halfAlphaPng)},
          mask: leftHalfMaskPng, maskClip: 1,
          beforeStills: (w) => cropLeft(w, _setupPiP(w).upperClipId));
      final pCrop = await bothSides(wCrop, m.root, 's5-crop');
      for (final x in [8, 48]) {
        expect(_maxDiff(_rgbaAt(pCrop, m.cw, x, y), refGreen), lessThanOrEqualTo(1), reason: 'lower crop x=$x');
      }
      _expectCloseRgb(_rgbaAt(pCrop, m.cw, 96, y), [230, 40, 60], tol: 1);
    });

    test('S6: opacity 0.5 applied once; invert mask; all-255 mask + transparent still + effect == G33 no mask', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final y = m.ch ~/ 2;
      final wo = await still(m.root, 'g35-s6-op', [m.seed], {0: _png(halfAlphaPng)},
          mask: leftHalfMaskPng,
          beforeStills: (w) {
            final c = firstClip(w);
            w.edit(SetClipOpacity(c, 0.5), expectedRevision: w.current.revision);
            scaleHalf(w, c);
          });
      final po = await bothSides(wo, m.root, 's6-op');
      expect(_rgbaAt(po, m.cw, 48, y), black);
      _expectCloseRgb(_rgbaAt(po, m.cw, 80, y), [_enc(_dec(230) * 0.5), _enc(_dec(40) * 0.5), _enc(_dec(60) * 0.5)],
          tol: 1, reason: 'opacity once');

      // Alpha 254 everywhere (transparent-format PNG) so invert is visible.
      final a254 = _rgbaOf(_w, _h, (x, y) => [230, 40, 60, 254]);
      final wi = await still(m.root, 'g35-s6-inv', [m.seed],
          {0: _png(encodeG27Png(_w, _h, a254, colorType: 6))},
          mask: leftHalfMaskPng, invert: true,
          beforeStills: (w) => cropLeft(w, firstClip(w)));
      final pi = await bothSides(wi, m.root, 's6-inv');
      // inverted left-half mask: left visible (x >= 32 after crop), right masked.
      for (final x in [4, 20]) {
        expect(_rgbaAt(pi, m.cw, x, y), black, reason: 'invert cropped x=$x');
      }
      for (final x in [36, 48, 60]) {
        expect(_rgbaAt(pi, m.cw, x, y)[0], greaterThan(150), reason: 'invert visible x=$x');
      }
      for (final x in [68, 96, 120]) {
        expect(_rgbaAt(pi, m.cw, x, y), black, reason: 'invert masked x=$x');
      }

      for (final e in <String, void Function(StudioWorkspace, String)>{
        'crop': (w, c) => cropLeft(w, c),
        'exposure': (w, c) => exposure(w, c),
        'scale': (w, c) => scaleHalf(w, c),
        'rotate': (w, c) => w.edit(SetClipTransform(c, {...identityTransform2d, 'rotationDeg': 30.0}),
            expectedRevision: w.current.revision),
      }.entries) {
        final wm = await still(m.root, 'g35-s6-full-${e.key}', [m.seed], {0: _png(halfAlphaPng)},
            mask: fullMaskPng, beforeStills: (w) => e.value(w, firstClip(w)));
        final wn = await still(m.root, 'g35-s6-nomask-${e.key}', [m.seed], {0: _png(halfAlphaPng)},
            beforeStills: (w) => e.value(w, firstClip(w)));
        final pm = await bothSides(wm, m.root, 's6-full-${e.key}');
        final pn = await bothSides(wn, m.root, 's6-nomask-${e.key}');
        expect(_bytesEqual(pm, pn), isTrue, reason: '${e.key} full mask != G33');
      }
    });

    test('S7: boundaries fail closed; G28 / G33 / G34 regressions; migrated G28 S6 / G33 S8 / G34 S8 cases succeed', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');

      Future<void> sameCode(StudioWorkspace w, String tag, {bool mustFail = false, int frame = 1}) async {
        final c = await bothCodes(w, m.root, tag, frame);
        // ignore: avoid_print
        print('S7 $tag preview=${c.$1} export=${c.$2}');
        expect(c.$2, c.$1, reason: '$tag preview/export codes differ');
        if (mustFail) expect(c.$1, isNot('NO_ERROR'), reason: tag);
        if (c.$1 == 'NO_ERROR') await bothSides(w, m.root, '$tag-eq', frame);
      }

      // Out-of-subset transparent formats + mask + crop.
      await sameCode(
          await still(m.root, 'g35-s7-inter', [m.seed],
              {0: _png(encodeG27Png(_w, _h, halfAlpha(), colorType: 6, interlace: 1))},
              mask: leftHalfMaskPng, beforeStills: (w) => cropLeft(w, firstClip(w))),
          's7-inter');
      final webpFile = await _ffmpegStill(m.root, 's7-webp', 'color=c=red@0.5:s=${_w}x$_h,format=rgba', 'webp');
      await sameCode(
          await still(m.root, 'g35-s7-webp', [m.seed],
              {0: (bytes: webpFile.readAsBytesSync(), mime: 'image/webp')},
              mask: leftHalfMaskPng, beforeStills: (w) => cropLeft(w, firstClip(w))),
          's7-webp');
      // Odd-size still (65x37) + mask + crop.
      await sameCode(
          await still(m.root, 'g35-s7-odd', [m.seed],
              {0: _png(encodeG27Png(65, 37, halfAlpha(65, 37), colorType: 6))},
              mask: encodePng(65, 37, halfMask(65, 37)), beforeStills: (w) => cropLeft(w, firstClip(w))),
          's7-odd');
      // Still size != canvas (64x36) + mask + crop.
      await sameCode(
          await still(m.root, 'g35-s7-canvas', [m.seed],
              {0: _png(encodeG27Png(64, 36, halfAlpha(64, 36), colorType: 6))},
              mask: encodePng(64, 36, halfMask(64, 36)), beforeStills: (w) => cropLeft(w, firstClip(w))),
          's7-canvas');
      // Mask size mismatch.
      // PEC G53 migration: 64x36 mask on canvas-size transparent still admitted;
      // preview == export.
      final wsz = await still(m.root, 'g35-s7-masksize', [m.seed], {0: _png(halfAlphaPng)},
          mask: encodePng(64, 36, halfMask(64, 36)), beforeStills: (w) => cropLeft(w, firstClip(w)));
      final sz = await bothCodes(wsz, m.root, 's7-masksize');
      expect(sz.$1, 'NO_ERROR');
      expect(sz.$2, 'NO_ERROR');
      await bothSides(wsz, m.root, 's7-masksize-parity');
      // PEC G42 migration (plan §3.8 #3): transparent still + non-identity
      // mask transform + crop now succeeds on both sides with preview == export.
      {
        final wmt = await still(m.root, 'g35-s7-masktf', [m.seed], {0: _png(halfAlphaPng)},
            mask: leftHalfMaskPng, maskTransform: [1, 0, 0, 1, 4, 0],
            beforeStills: (w) => cropLeft(w, firstClip(w)));
        final p = await bothSides(wmt, m.root, 's7-masktf');
        final y = m.ch ~/ 2;
        // cropLeft 0.25 (x < 32), halfAlpha (x < 64), and leftHalfMask (0 for x < 64)
        // shifted right by +4 (0 for x < 68) are black; x = 100 is visible red.
        for (final x in [4, 40, 66]) {
          expect(_rgbaAt(p, m.cw, x, y).sublist(0, 3), [0, 0, 0],
              reason: 's7-masktf black x=$x');
        }
        expect(_rgbaAt(p, m.cw, 100, y)[0], greaterThan(150),
            reason: 's7-masktf visible x=100');
      }
      // Keyframed crop + mask on transparent still.
      var wk = await still(m.root, 'g35-s7-kf', [m.seed], {0: _png(halfAlphaPng)},
          beforeStills: (w) => cropLeft(w, firstClip(w)));
      {
        final d = wk.current.toJson();
        final e = (d['effects'] as List).cast<Map>().singleWhere((e) => e['type'] == 'crop');
        e['keyframes'] = [
          {
            'id': 'g35-kf1',
            'param': 'left',
            'localTime': {'n': '0', 'd': 1},
            'value': 0.1,
            'interpolation': 'linear',
            'easing': null,
          },
        ];
        final doc = ProjectDocument.fromJson(d);
        wk.close();
        _rewriteStoredSnapshot('${m.root.path}/db', doc);
        wk = _open(m.root, lib, 'g35-s7-kf')..openDemo();
        wk = await _attachMask(wk, m.root, lib, 'g35-s7-kf', [firstClip(wk)], leftHalfMaskPng);
        addTearDown(wk.close);
      }
      // PEC G46 migration (G46 plan §4 #3): static identity mask + keyframed
      // crop on decodable transparent still now succeeds with preview == export.
      final kf = await bothCodes(wk, m.root, 's7-kf');
      expect(kf.$1, 'NO_ERROR', reason: 'G46 migrated s7-kf preview');
      expect(kf.$2, 'NO_ERROR', reason: 'G46 migrated s7-kf export');
      await bothSides(wk, m.root, 's7-kf-eq');
      // Transition window: dissolve, left leg transparent still + mask + scale.
      final seed2 = await _colorClip(m.root, 'seed2', 'blue');
      var wt = await still(m.root, 'g35-s7-tr', [m.seed, seed2], {0: _png(halfAlphaPng)},
          beforeStills: (w) {
        final ids0 = _trackClipIds(_videoTracks(w).first);
        w.edit(TrimClip(ids0[0], 'out', Q(BigInt.from(-1), BigInt.from(2))), expectedRevision: w.current.revision);
        w.edit(TrimClip(ids0[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
        w.edit(TrimClip(ids0[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
        final right = buildClipboard(w.current, [ids0[1]]);
        w.edit(DeleteClip(ids0[1], ripple: false), expectedRevision: w.current.revision);
        w.edit(PasteClips(right, at: Q(BigInt.from(1), BigInt.from(2))), expectedRevision: w.current.revision);
        final ids = _trackClipIds(_videoTracks(w).first);
        w.edit(SetDissolve(ids[0], ids[1], Q(BigInt.from(1), BigInt.from(6)), Q(BigInt.from(1), BigInt.from(6))),
            expectedRevision: w.current.revision);
        scaleHalf(w, ids[0]);
      });
      wt = await _attachMask(wt, m.root, lib, 'g35-s7-tr', [_trackClipIds(_videoTracks(wt).first)[0]], leftHalfMaskPng);
      addTearDown(wt.close);
      final tr = await bothCodes(wt, m.root, 's7-tr', 15);
      // ignore: avoid_print
      print('S7 s7-tr preview=${tr.$1} export=${tr.$2}');
      expect(tr.$2, tr.$1);
      if (tr.$1 == 'NO_ERROR') await bothSides(wt, m.root, 's7-tr-eq', 15);

      // Corrupt in-subset transparent PNG + mask + crop: same non-NO_ERROR code.
      for (final variant in ['crc', 'idat']) {
        final bad = encodeG27Png(_w, _h, halfAlpha(), colorType: 6,
            corruptCrc: variant == 'crc', corruptIdat: variant == 'idat');
        await sameCode(
            await still(m.root, 'g35-s7-bad-$variant', [m.seed], {0: _png(bad)},
                mask: leftHalfMaskPng, beforeStills: (w) => cropLeft(w, firstClip(w))),
            's7-bad-$variant', mustFail: true);
      }
      // Corrupt mask + transparent still + crop.
      await sameCode(
          await still(m.root, 'g35-s7-badmask', [m.seed], {0: _png(halfAlphaPng)},
              mask: encodePng(_w, _h, halfMask(), corruptCrc: true),
              beforeStills: (w) => cropLeft(w, firstClip(w))),
          's7-badmask', mustFail: true);

      // G28 regression: transparent still + mask, no effect.
      final wg28 = await still(m.root, 'g35-s7-g28', [m.seed], {0: _png(halfAlphaPng)}, mask: leftHalfMaskPng);
      final pg28 = await bothSides(wg28, m.root, 's7-g28');
      expect(_rgbaAt(pg28, m.cw, 32, m.ch ~/ 2), black);
      expect(_rgbaAt(pg28, m.cw, 96, m.ch ~/ 2), [230, 40, 60, 255]);
      // G33 regression: transparent still + scale, no mask.
      final wg33 = await still(m.root, 'g35-s7-g33', [m.seed], {0: _png(halfAlphaPng)},
          beforeStills: (w) => scaleHalf(w, firstClip(w)));
      final pg33 = await bothSides(wg33, m.root, 's7-g33');
      _expectCloseRgb(_rgbaAt(pg33, m.cw, 80, m.ch ~/ 2), [230, 40, 60], tol: 1);
      // G34 regression: video + mask + crop, and opaque still + mask + crop.
      final wg34v = await still(m.root, 'g35-s7-g34v', [m.seed], {},
          mask: leftHalfMaskPng, maskClip: 0, beforeStills: (w) => cropLeft(w, firstClip(w)));
      await bothSides(wg34v, m.root, 's7-g34v');
      final wg34o = await still(m.root, 'g35-s7-g34o', [m.seed],
          {0: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
          mask: leftHalfMaskPng, beforeStills: (w) => cropLeft(w, firstClip(w)));
      await bothSides(wg34o, m.root, 's7-g34o');

      // Migrated G28 S6 / G33 S8 / G34 S8 combination: succeeds on both sides.
      final wm = await still(m.root, 'g35-s7-mig', [m.seed], {0: _png(halfAlphaPng)},
          mask: leftHalfMaskPng, beforeStills: (w) => cropLeft(w, firstClip(w), 0.1));
      final pm = await bothSides(wm, m.root, 's7-mig');
      for (final x in [4, 40, 60]) {
        expect(_rgbaAt(pm, m.cw, x, m.ch ~/ 2), black, reason: 'migrated black x=$x');
      }
      _expectCloseRgb(_rgbaAt(pm, m.cw, 96, m.ch ~/ 2), [230, 40, 60], tol: 1);
    });

    test('S8: program audio PCM byte-identical with/without transparent still + mask + effect', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8');
      final tone = await _toneClip(m.root, 'tone', 'green');
      final wBase = await still(m.root, 'g35-s8-base', [tone, m.seed],
          {1: _png(encodeG27Png(_w, _h, opaqueRgba(), colorType: 6))},
          beforeStills: _setupPiP);
      final wWith = await still(m.root, 'g35-s8-mask', [tone, m.seed], {1: _png(halfAlphaPng)},
          mask: leftHalfMaskPng, maskClip: 1,
          beforeStills: (w) {
            final upper = _setupPiP(w).upperClipId;
            scaleHalf(w, upper);
            cropLeft(w, upper);
          });
      final pcmBase = await captureExportProgramPcm(() async {
        await _exportCaptures(wBase, m.root, 's8-base', [1], includeAudio: true);
      });
      final pcmMask = await captureExportProgramPcm(() async {
        await _exportCaptures(wWith, m.root, 's8-mask', [1], includeAudio: true);
      });
      expect(pcmBase.length, greaterThan(0));
      expect(_bytesEqual(pcmBase, pcmMask), isTrue);
    });
  });
}
