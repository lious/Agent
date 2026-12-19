import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';

import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G30 helpers copied from G26 SDK test.
/// coverage, identity mask transform) preview == real encodeS1 export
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

List<int> gradientMask([int w = _w, int h = _h]) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) (x * 255) ~/ (w - 1),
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

Future<StudioWorkspace> _imported(
  Directory root,
  String lib,
  String id,
  List<File> files,
) async {
  final w = _open(root, lib, id);
  w.openDemo();
  for (final f in files) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  return w;
}

typedef MaskEdit = void Function(Map<String, dynamic> effect, Map<String, dynamic> blob);

/// Attaches a clip mask (blob bytes in CAS + project JSON) to [clipIds].
Future<StudioWorkspace> _attachMask(
  StudioWorkspace w,
  Directory root,
  String lib,
  String id,
  List<String> clipIds,
  Uint8List png, {
  bool invert = false,
  String role = 'mask',
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  void Function(Map<String, dynamic> d)? mutate,
}) async {
  final hash = rawBytesHash(png);
  await w.putVerifiedBlob(hash, png);
  final d = w.current.toJson();
  (d['blobs'] as List).add({
    'hash': hash,
    'bytes': '${png.length}',
    'mime': 'image/png',
    'packagePath': role == 'original'
        ? 'originals/${hash.substring(7)}'
        : 'assets/g30-mask.png',
    'role': role,
  });
  var n = 0;
  for (final cid in clipIds) {
    final eid = 'g30-mask-${n++}-${cid.substring(cid.length - 6)}';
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
        'transform': transform,
        'invert': invert,
      },
    });
    (_clipById(d, cid)['effectIds'] as List).add(eid);
  }
  mutate?.call(d);
  final doc = ProjectDocument.fromJson(d);
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', doc);
  // openDemo restores the persisted selected project (resource adoption, e.g.
  // G15 background, moves the workspace onto a new project id).
  return _open(root, lib, id)..openDemo();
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

// ---- G30 helpers ------------------------------------------------------------

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

/// Single-track red [0..0.5s) -> green [0.5s..1s) with a dissolve
/// (before = after = 1/6 s), same layout as the G26 S6 transition case.
Future<StudioWorkspace> _singleTrackTransition(
  Directory root,
  String lib,
  String id,
  File a,
  File b, {
  bool wipe = false,
}) async {
  final w = await _imported(root, lib, id, [a, b]);
  final ids0 = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(ids0[0], 'out', _q(-1, 2)), expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'in', _q(3, 10)), expectedRevision: w.current.revision);
  w.edit(TrimClip(ids0[1], 'out', _q(-1, 5)), expectedRevision: w.current.revision);
  final right = buildClipboard(w.current, [ids0[1]]);
  w.edit(DeleteClip(ids0[1], ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(right, at: _q(1, 2)), expectedRevision: w.current.revision);
  final ids = _trackClipIds(_videoTracks(w).first);
  if (wipe) {
    w.edit(SetWipeTransition(ids[0], ids[1], _q(1, 6), _q(1, 6), direction: 'left'),
        expectedRevision: w.current.revision);
  } else {
    w.edit(SetDissolve(ids[0], ids[1], _q(1, 6), _q(1, 6)),
        expectedRevision: w.current.revision);
  }
  return w;
}

/// Bottom red on v0; blue [0..0.5s) -> green [0.5s..1s) dissolve on upper v1
/// (same layout as G17 _setupTwoTrackUpperDissolve).
({String bottomClipId, String upperLeftId, String upperRightId})
_setupUpperDissolve(StudioWorkspace w) {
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
  w.edit(SetDissolve(ul, ur, _q(1, 6), _q(1, 6)), expectedRevision: w.current.revision);
  return (bottomClipId: c0, upperLeftId: ul, upperRightId: ur);
}

/// Bottom red [0..0.5s) -> blue [0.5s..1s) dissolve on v0; green PiP on upper v1.
({String bottomLeftId, String bottomRightId, String upperClipId})
_setupBottomDissolve(StudioWorkspace w) {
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
  w.edit(SetDissolve(bl, br, _q(1, 6), _q(1, 6)), expectedRevision: w.current.revision);
  final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(v0)) as Map);
  final v1Id = const Uuid().v7();
  v1['id'] = v1Id;
  v1['items'] = <dynamic>[];
  v1['order'] = 1;
  v1['name'] = 'Video 2';
  w.edit(AddTrack(v1), expectedRevision: w.current.revision);
  w.edit(PasteClips(p2, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
      expectedRevision: w.current.revision);
  final up = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(SetClipTransform(up, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
      expectedRevision: w.current.revision);
  return (bottomLeftId: bl, bottomRightId: br, upperClipId: up);
}

int _hand(int l, int r, double x) =>
    encodeBt709((1 - x) * decodeBt709(l) + x * decodeBt709(r));

/// mix x of the dissolve window at [frame] (30 fps, cut 0.5 s, +-1/6 s).
double _mixAt(int frame) {
  final t = frame / 30.0;
  final start = 0.5 - 1 / 6, end = 0.5 + 1 / 6;
  return ((t - start) / (end - start)).clamp(0.0, 1.0);
}

/// Max per-channel delta between two frames over sampled pixels.
int _maxDelta(Uint8List a, Uint8List b, Iterable<int> xs, Iterable<int> ys) {
  var mx = 0;
  for (final y in ys) {
    for (final x in xs) {
      final pa = _rgbaAt(a, _w, x, y);
      final pb = _rgbaAt(b, _w, x, y);
      for (var ch = 0; ch < 4; ch++) {
        final d = (pa[ch] - pb[ch]).abs();
        if (d > mx) mx = d;
      }
    }
  }
  return mx;
}

final _rightXs = [for (var x = _w ~/ 2; x < _w; x += 2) x];
final _leftXs = [for (var x = 0; x < _w ~/ 2; x += 2) x];
final _ys = [for (var y = 0; y < _h; y += 3) y];

String _px(Uint8List f, int x, int y) => _rgbaAt(f, _w, x, y).toString();

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File green, File blue})> media(
    String tag, {
    bool tone = false,
  }) async {
    final root = Directory.systemTemp.createTempSync('g30-$tag-');
    addTearDown(() => root.deleteSync(recursive: true));
    return (
      root: root,
      red: await _colorClip(root, 'red', 'red', withTone: tone),
      green: await _colorClip(root, 'green', 'green'),
      blue: await _colorClip(root, 'blue', 'blue'),
    );
  }

  final half = encodePng(_w, _h, halfMask());
  final rightHalf = encodePng(_w, _h, [
    for (var y = 0; y < _h; y++)
      for (var x = 0; x < _w; x++) x < _w ~/ 2 ? 255 : 0,
  ]);

  group('PEC G30 clip mask inside dissolve windows preview == real encodeS1 export (S1-S8)', () {
    test('S1: single-track black-bg dissolve + left leg mask: frames 13/15/17 preview == export; left half == dissolve(black, right); right half == unmasked dissolve', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final ref = await _singleTrackTransition(m.root, lib, 'g30-s1-ref', m.red, m.green);
      addTearDown(ref.close);
      var w = await _singleTrackTransition(m.root, lib, 'g30-s1', m.red, m.green);
      final ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMask(w, m.root, lib, 'g30-s1', [ids[0]], half);
      addTearDown(w.close);
      final frames = [13, 15, 17];
      final exp = await _exportCaptures(w, m.root, 's1-out', frames);
      final refOut = await _preview(ref, 28); // right leg alone (outside window)
      for (final f in frames) {
        final pre = await _preview(w, f);
        final refPre = await _preview(ref, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'frame $f preview != export');
        final x = _mixAt(f);
        var maxD = 0;
        for (var y = 0; y < _h; y += 3) {
          for (var xx = 0; xx < _w ~/ 2; xx += 2) {
            final got = _rgbaAt(pre, _w, xx, y);
            final r = _rgbaAt(refOut, _w, xx, y);
            for (var ch = 0; ch < 3; ch++) {
              final e = _hand(0, r[ch], x);
              final dd = (got[ch] - e).abs();
              if (dd > maxD) maxD = dd;
            }
          }
        }
        // Right half (left-leg mask 255): equals the unmasked dissolve within
        // 8-bit round-trip tolerance. Isolated legs are re-encoded to 8-bit
        // before the Dart blend, native blends float linear buffers.
        final dRight = _maxDelta(pre, refPre, _rightXs, _ys);
        print('G30 S1 frame $f right half maxDelta vs unmasked dissolve = $dRight');
        expect(dRight, lessThanOrEqualTo(2), reason: 'frame $f right half');
        print('G30 S1 frame $f mix~${x.toStringAsFixed(3)} left masked px=${_px(pre, 8, 30)} right px=${_px(pre, 120, 30)} unmasked=${_px(refPre, 8, 30)} maxDelta vs hand=$maxD');
        expect(maxD, lessThanOrEqualTo(2), reason: 'frame $f left half hand calc');
        expect(_bytesEqual(pre, refPre), isFalse, reason: 'mask must change frame $f');
      }
    });

    test('S2: single-track black-bg dissolve + right leg mask only: preview == export, differs from unmasked; invert complements', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final ref = await _singleTrackTransition(m.root, lib, 'g30-s2-ref', m.red, m.green);
      addTearDown(ref.close);
      final refPre = await _preview(ref, 15);
      final leftOut = await _preview(ref, 2); // left leg alone

      var w = await _singleTrackTransition(m.root, lib, 'g30-s2', m.red, m.green);
      final ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMask(w, m.root, lib, 'g30-s2', [ids[1]], half);
      addTearDown(w.close);
      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's2-out', [15]))[15]!;
      print('G30 S2 right-leg mask f15 left=${_px(pre, 8, 30)} right=${_px(pre, 120, 30)} unmasked=${_px(refPre, 8, 30)} leftLeg=${_px(leftOut, 8, 30)}');
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      expect(_bytesEqual(pre, refPre), isFalse, reason: 'right leg mask must not be ignored');
      final x = _mixAt(15);
      var maxD = 0;
      for (var y = 0; y < _h; y += 3) {
        for (var xx = 0; xx < _w ~/ 2; xx += 2) {
          final got = _rgbaAt(pre, _w, xx, y);
          final l = _rgbaAt(leftOut, _w, xx, y);
          for (var ch = 0; ch < 3; ch++) {
            final dd = (got[ch] - _hand(l[ch], 0, x)).abs();
            if (dd > maxD) maxD = dd;
          }
        }
      }
      final dRight2 = _maxDelta(pre, refPre, _rightXs, _ys);
      print('G30 S2 right half maxDelta vs unmasked dissolve = $dRight2');
      expect(dRight2, lessThanOrEqualTo(2));
      print('G30 S2 left half maxDelta vs dissolve(left, black) = $maxD');
      expect(maxD, lessThanOrEqualTo(2));

      var wi = await _singleTrackTransition(m.root, lib, 'g30-s2-inv', m.red, m.green);
      final idsi = _trackClipIds(_videoTracks(wi).first);
      wi = await _attachMask(wi, m.root, lib, 'g30-s2-inv', [idsi[1]], half, invert: true);
      addTearDown(wi.close);
      final pi = await _preview(wi, 15);
      final ei = (await _exportCaptures(wi, m.root, 's2-inv-out', [15]))[15]!;
      expect(_bytesEqual(pi, ei), isTrue);
      for (var xx = 0; xx < _w; xx += 4) {
        if (xx >= _w ~/ 2) {
          expect(_rgbaAt(pi, _w, xx, 30), _rgbaAt(pre, _w, 8, 30), reason: 'invert masks right half like S2 masked left half x=$xx');
        }
      }
      final dInv = _maxDelta(pi, refPre, _leftXs, const [30]);
      print('G30 S2 invert left half maxDelta vs unmasked dissolve = $dInv');
      expect(dInv, lessThanOrEqualTo(2), reason: 'invert keeps left half');
      // invert masks the right half: equals dissolve(left, black) there.
      final l = _rgbaAt(leftOut, _w, 120, 30);
      for (var ch = 0; ch < 3; ch++) {
        expect((_rgbaAt(pi, _w, 120, 30)[ch] - _hand(l[ch], 0, x)).abs(), lessThanOrEqualTo(2));
      }
    });

    test('S2b: single-track black-bg dissolve, right leg opacity 0.5 + mask: record opacity semantics vs unmasked', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2b');
      final ref = await _singleTrackTransition(m.root, lib, 'g30-s2b-ref', m.red, m.green);
      addTearDown(ref.close);
      final refIds = _trackClipIds(_videoTracks(ref).first);
      ref.edit(SetClipOpacity(refIds[1], 0.5), expectedRevision: ref.current.revision);
      final refFull = await _singleTrackTransition(m.root, lib, 'g30-s2b-full', m.red, m.green);
      addTearDown(refFull.close);

      var w = await _singleTrackTransition(m.root, lib, 'g30-s2b', m.red, m.green);
      final ids = _trackClipIds(_videoTracks(w).first);
      w.edit(SetClipOpacity(ids[1], 0.5), expectedRevision: w.current.revision);
      w = await _attachMask(w, m.root, lib, 'g30-s2b', [ids[0]], half);
      addTearDown(w.close);
      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's2b-out', [15]))[15]!;
      final refPre = await _preview(ref, 15);
      final refExp = (await _exportCaptures(ref, m.root, 's2b-ref-out', [15]))[15]!;
      print('G30 S2b right opacity 0.5: unmasked f15=${_px(refPre, 8, 30)} full-opacity unmasked=${_px(await _preview(refFull, 15), 8, 30)} masked left=${_px(pre, 8, 30)} masked right=${_px(pre, 120, 30)}');
      expect(_bytesEqual(refPre, refExp), isTrue);
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      // Right half (left mask 255) must equal the unmasked opacity-0.5 dissolve.
      final dRightB = _maxDelta(pre, refPre, _rightXs, _ys);
      print('G30 S2b right half maxDelta vs unmasked opacity-0.5 dissolve = $dRightB');
      expect(dRightB, lessThanOrEqualTo(2));
    });

    test('S3: single-track black-bg dissolve + two different leg masks: preview == export; equals per-leg-masked hand calc', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final ref = await _singleTrackTransition(m.root, lib, 'g30-s3-ref', m.red, m.green);
      addTearDown(ref.close);
      final leftOut = await _preview(ref, 2);
      final rightOut = await _preview(ref, 28);
      var w = await _singleTrackTransition(m.root, lib, 'g30-s3', m.red, m.green);
      final ids = _trackClipIds(_videoTracks(w).first);
      // Left leg: left half 0. Right leg: right half 0.
      w = await _attachMask(w, m.root, lib, 'g30-s3', [ids[0]], half);
      w = await _attachMask(w, m.root, lib, 'g30-s3', [ids[1]], rightHalf);
      addTearDown(w.close);
      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's3-out', [15]))[15]!;
      print('G30 S3 f15 left=${_px(pre, 8, 30)} right=${_px(pre, 120, 30)}');
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      final x = _mixAt(15);
      var maxD = 0;
      for (var y = 0; y < _h; y += 3) {
        for (var xx = 0; xx < _w; xx += 2) {
          final l = xx < _w ~/ 2 ? [0, 0, 0] : _rgbaAt(leftOut, _w, xx, y);
          final r = xx < _w ~/ 2 ? _rgbaAt(rightOut, _w, xx, y) : [0, 0, 0];
          final got = _rgbaAt(pre, _w, xx, y);
          for (var ch = 0; ch < 3; ch++) {
            final dd = (got[ch] - _hand(l[ch], r[ch], x)).abs();
            if (dd > maxD) maxD = dd;
          }
        }
      }
      print('G30 S3 maxDelta vs hand calc = $maxD');
      expect(maxD, lessThanOrEqualTo(2));
    });

    test('S4: outside the dissolve window, left leg mask: frames 2 and 28 preview and export succeed and match; public previewTimelineAt succeeds', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      var w = await _singleTrackTransition(m.root, lib, 'g30-s4', m.red, m.green);
      final ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMask(w, m.root, lib, 'g30-s4', [ids[0]], half);
      addTearDown(w.close);
      final ec = await _codeOf(() => _exportCaptures(w, m.root, 's4-out', [2, 15, 28]));
      print('G30 S4 export frames [2,15,28] = $ec');
      expect(ec, 'NO_ERROR');
      final exp = await _exportCaptures(w, m.root, 's4-out2', [2, 28]);
      for (final f in [2, 28]) {
        final pc = await _codeOf(() => _preview(w, f));
        expect(pc, 'NO_ERROR');
        expect(_bytesEqual(await _preview(w, f), exp[f]!), isTrue, reason: 'frame $f');
        final tc = await _codeOf(() => w.previewTimelineAt(_q(f, 30)));
        print('G30 S4 frame $f previewTimelineAt=$tc');
        expect(tc, 'NO_ERROR');
      }
      // Frame 2 is the masked left leg: left half black.
      expect(_rgbaAt(exp[2]!, _w, 8, 30).sublist(0, 3), [0, 0, 0]);
    });

    test('S5: upper-track dissolve: left-only / right-only / two different masks succeed, preview == export; shared mask unchanged vs baseline', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      Future<StudioWorkspace> build(String id, String mode) async {
        var w = await _imported(m.root, lib, id, [m.red, m.blue, m.green]);
        final b = _setupUpperDissolve(w);
        if (mode == 'left') {
          w = await _attachMask(w, m.root, lib, id, [b.upperLeftId], half);
        } else if (mode == 'right') {
          w = await _attachMask(w, m.root, lib, id, [b.upperRightId], half);
        } else if (mode == 'different') {
          w = await _attachMask(w, m.root, lib, id, [b.upperLeftId], half);
          w = await _attachMask(w, m.root, lib, id, [b.upperRightId], rightHalf);
        } else if (mode == 'shared') {
          w = await _attachMask(w, m.root, lib, id, [b.upperLeftId, b.upperRightId], half);
        }
        return w;
      }

      final none = await build('g30-s5-none', 'none');
      addTearDown(none.close);
      final nonePre = await _preview(none, 15);
      for (final mode in ['left', 'right', 'different', 'shared']) {
        final w = await build('g30-s5-$mode', mode);
        addTearDown(w.close);
        final pc = await _codeOf(() => _preview(w, 15));
        final ec = await _codeOf(() => _exportCaptures(w, m.root, 's5-$mode-out', [15]));
        print('G30 S5 upper $mode preview=$pc export=$ec');
        expect(pc, 'NO_ERROR', reason: mode);
        expect(ec, 'NO_ERROR', reason: mode);
        final pre = await _preview(w, 15);
        final exp = (await _exportCaptures(w, m.root, 's5-$mode-out2', [15]))[15]!;
        expect(_bytesEqual(pre, exp), isTrue, reason: '$mode preview != export');
        print('G30 S5 upper $mode f15 left=${_px(pre, 8, 30)} right=${_px(pre, 120, 30)} none left=${_px(nonePre, 8, 30)} right=${_px(nonePre, 120, 30)}');
        if (mode == 'left' || mode == 'shared') {
          // Left half: upper left leg masked away -> bottom red shows.
          final p = _rgbaAt(pre, _w, 8, 30);
          expect(p[0], greaterThan(150), reason: '$mode bottom red at left: $p');
          expect(_rgbaAt(pre, _w, 120, 30), _rgbaAt(nonePre, _w, 120, 30), reason: '$mode right half');
        }
        if (mode == 'right' || mode == 'different') {
          expect(_bytesEqual(pre, nonePre), isFalse, reason: '$mode mask must change frame');
        }
        if (mode == 'shared') {
          // Baseline for the shared-blob case: same as today's shared output
          // (already worked before G30).
          expect(_rgbaAt(pre, _w, 8, 30)[0], greaterThan(150));
        }
      }
    });

    test('S6: bottom-track dissolve with upper PiP and sequence background, and single-track G15 background dissolve: left/right leg mask preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      for (final leg in ['left', 'right']) {
        var w = await _imported(m.root, lib, 'g30-s6-bottom-$leg', [m.red, m.blue, m.green]);
        final b = _setupBottomDissolve(w);
        final seqId = (w.current.toJson()['sequences'] as List).first['id'] as String;
        w.edit(SetSequenceBackgroundRgba(seqId, const [0, 0, 1, 1]), expectedRevision: w.current.revision);
        w = await _attachMask(w, m.root, lib, 'g30-s6-bottom-$leg',
            [leg == 'left' ? b.bottomLeftId : b.bottomRightId], half);
        addTearDown(w.close);
        final pc = await _codeOf(() => _preview(w, 15));
        final ec = await _codeOf(() => _exportCaptures(w, m.root, 's6-bottom-$leg-out', [15]));
        print('G30 S6 bottom-track $leg mask preview=$pc export=$ec');
        expect(pc, 'NO_ERROR');
        expect(ec, 'NO_ERROR');
        final pre = await _preview(w, 15);
        final exp = (await _exportCaptures(w, m.root, 's6-bottom-$leg-out2', [15]))[15]!;
        expect(_bytesEqual(pre, exp), isTrue);
        print('G30 S6 bottom $leg f15 corner(4,4)=${_px(pre, 4, 4)} right(124,4)=${_px(pre, 124, 4)} centre=${_px(pre, 64, 36)}');
      }

      for (final leg in ['left', 'right']) {
        var w = await _singleTrackTransition(m.root, lib, 'g30-s6-g15-$leg', m.red, m.green);
        final seqId = (w.current.toJson()['sequences'] as List).first['id'] as String;
        w.edit(SetSequenceBackgroundRgba(seqId, const [0, 0, 1, 1]), expectedRevision: w.current.revision);
        final ids = _trackClipIds(_videoTracks(w).first);
        w = await _attachMask(w, m.root, lib, 'g30-s6-g15-$leg',
            [leg == 'left' ? ids[0] : ids[1]], half);
        addTearDown(w.close);
        final pc = await _codeOf(() => _preview(w, 15));
        final ec = await _codeOf(() => _exportCaptures(w, m.root, 's6-g15-$leg-out', [15]));
        print('G30 S6 G15 $leg mask preview=$pc export=$ec');
        expect(pc, 'NO_ERROR');
        expect(ec, 'NO_ERROR');
        final pre = await _preview(w, 15);
        final exp = (await _exportCaptures(w, m.root, 's6-g15-$leg-out2', [15]))[15]!;
        expect(_bytesEqual(pre, exp), isTrue);
        print('G30 S6 G15 $leg f15 left=${_px(pre, 8, 30)} right=${_px(pre, 120, 30)}');
        if (leg == 'left') {
          // Left leg masked to 0 on the left half: background blue shows.
          final p = _rgbaAt(pre, _w, 8, 30);
          expect(p[2], greaterThan(150), reason: 'background blue: $p');
        }
      }
    });

    // Migrated in PEC G32 (§3.8, 4/4 peer-confirmed): wipe + any leg mask now
    // succeeds with preview == export byte-for-byte (both in-window f15 and
    // out-of-window f2).
    test('S7: since G32 wipe + any leg mask succeeds with preview == export (f15 & outside f2); no-mask baselines unchanged', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final wpBase = await _singleTrackTransition(m.root, lib, 'g30-s7-wipe-base', m.red, m.green, wipe: true);
      addTearDown(wpBase.close);
      for (final mode in ['left', 'right', 'both']) {
        var w = await _singleTrackTransition(m.root, lib, 'g30-s7-wipe-$mode', m.red, m.green, wipe: true);
        final ids = _trackClipIds(_videoTracks(w).first);
        final targets = mode == 'left' ? [ids[0]] : mode == 'right' ? [ids[1]] : [ids[0], ids[1]];
        w = await _attachMask(w, m.root, lib, 'g30-s7-wipe-$mode', targets, half);
        addTearDown(w.close);
        final pc = await _codeOf(() => _preview(w, 15));
        final ec = await _codeOf(() => _exportCaptures(w, m.root, 's7-wipe-$mode-out', [15]));
        final pc2 = await _codeOf(() => _preview(w, 2));
        final ec2 = await _codeOf(() => _exportCaptures(w, m.root, 's7-wipe-$mode-out2', [2]));
        print('G30 S7 wipe+$mode f15 preview=$pc export=$ec; outside f2 preview=$pc2 export=$ec2');
        expect(pc, 'NO_ERROR', reason: 'wipe+$mode preview');
        expect(ec, 'NO_ERROR', reason: 'wipe+$mode export');
        expect(pc2, 'NO_ERROR', reason: 'wipe+$mode f2 preview');
        expect(ec2, 'NO_ERROR', reason: 'wipe+$mode f2 export');
        final exps = await _exportCaptures(w, m.root, 's7-wipe-$mode-eq', [2, 15]);
        final pre15 = await _preview(w, 15);
        final pre2 = await _preview(w, 2);
        expect(_bytesEqual(pre15, exps[15]!), isTrue, reason: 'wipe+$mode f15 preview==export');
        expect(_bytesEqual(pre2, exps[2]!), isTrue, reason: 'wipe+$mode f2 preview==export');
        if (mode == 'left') {
          // For wipe direction='left', at f13 (boundary=38) x=48 selects left leg where half-mask is 0.
          final pre13 = await _preview(w, 13);
          final base13 = await _preview(wpBase, 13);
          expect(_rgbaAt(pre13, _w, 48, 30).sublist(0, 3), [0, 0, 0]);
          expect(_rgbaAt(pre13, _w, 48, 30), isNot(equals(_rgbaAt(base13, _w, 48, 30))));
        }
      }

      // No-mask baselines: dissolve and wipe preview == export.
      final d = await _singleTrackTransition(m.root, lib, 'g30-s7-nomask-d', m.red, m.green);
      addTearDown(d.close);
      expect(_bytesEqual(await _preview(d, 15), (await _exportCaptures(d, m.root, 's7-nd', [15]))[15]!), isTrue);
      final wp = await _singleTrackTransition(m.root, lib, 'g30-s7-nomask-w', m.red, m.green, wipe: true);
      addTearDown(wp.close);
      expect(_bytesEqual(await _preview(wp, 15), (await _exportCaptures(wp, m.root, 's7-nw', [15]))[15]!), isTrue);

      // G26 non-transition mask unchanged: left black, right == unmasked.
      final plain = await _imported(m.root, lib, 'g30-s7-plain', [m.red]);
      addTearDown(plain.close);
      final plainPre = await _preview(plain, 10);
      var pm = await _imported(m.root, lib, 'g30-s7-plain-mask', [m.red]);
      final pc = _trackClipIds(_videoTracks(pm).first).single;
      pm = await _attachMask(pm, m.root, lib, 'g30-s7-plain-mask', [pc], half);
      addTearDown(pm.close);
      final pmPre = await _preview(pm, 10);
      expect(_bytesEqual(pmPre, (await _exportCaptures(pm, m.root, 's7-pm', [10]))[10]!), isTrue);
      expect(_rgbaAt(pmPre, _w, 8, 30).sublist(0, 3), [0, 0, 0]);
      expect(_rgbaAt(pmPre, _w, 120, 30), _rgbaAt(plainPre, _w, 120, 30));
    });

    test('S8: program audio PCM unchanged between dissolve+mask and dissolve without mask', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8', tone: true);
      final ref = await _singleTrackTransition(m.root, lib, 'g30-s8-ref', m.red, m.green);
      addTearDown(ref.close);
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(ref, m.root, 's8-no-mask', [15], includeAudio: true);
      });
      var w = await _singleTrackTransition(m.root, lib, 'g30-s8', m.red, m.green);
      final ids = _trackClipIds(_videoTracks(w).first);
      w = await _attachMask(w, m.root, lib, 'g30-s8', [ids[0]], half);
      addTearDown(w.close);
      final pcmWith = await captureExportProgramPcm(() async {
        await _exportCaptures(w, m.root, 's8-with-mask', [15], includeAudio: true);
      });
      print('G30 S8 PCM bytes noMask=${pcmNo.length} withMask=${pcmWith.length}');
      expect(pcmNo.length, greaterThan(0));
      expect(_bytesEqual(pcmNo, pcmWith), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
