import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_sdk/s5_mask_png_decoder.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G26: clip-owned 'mask' effect (8-bit grayscale non-interlaced PNG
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
        : 'assets/g26-mask.png',
    'role': role,
  });
  var n = 0;
  for (final cid in clipIds) {
    final eid = 'g26-mask-${n++}-${cid.substring(cid.length - 6)}';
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

Future<void> _setBackground(
  StudioWorkspace w,
  Directory root,
  String tag,
  List<File> originals,
  List<Object?> bg,
) async {
  final d = w.current.toJson();
  d['sequences'][0]['backgroundRGBA'] = bg;
  final file = File('${root.path}/$tag.json')..writeAsStringSync(jsonEncode(d));
  final session = await ResourcePreservationSession.openJson(
    LocalFileGrant.fromUserSelection(file),
  );
  for (final f in originals) {
    await session.attach(LocalFileGrant.fromUserSelection(f));
  }
  await w.adoptPreservedResources(
    session,
    expectedCollectionReviewHash: session.collectionReviewHash,
    expectedActiveHash: w.current.hash,
    confirmed: true,
  );
}

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File green, File blue})> media(
    String tag, {
    bool tone = false,
  }) async {
    final root = Directory.systemTemp.createTempSync('g26-$tag-');
    addTearDown(() => root.deleteSync(recursive: true));
    return (
      root: root,
      red: await _colorClip(root, 'red', 'red', withTone: tone),
      green: await _colorClip(root, 'green', 'green'),
      blue: await _colorClip(root, 'blue', 'blue'),
    );
  }

  group('PEC G26 clip mask preview == real encodeS1 export (S1-S8)', () {
    test('S1: single track black bg, left 0 / right 255 mask: preview == export; left black, right == unmasked', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      final ref = await _imported(m.root, lib, 'g26-s1-ref', [m.red]);
      addTearDown(ref.close);
      final refPre = await _preview(ref, 10);
      var w = await _imported(m.root, lib, 'g26-s1', [m.red]);
      final cid = _trackClipIds(_videoTracks(w).first).single;
      w = await _attachMask(w, m.root, lib, 'g26-s1', [cid],
          encodePng(_w, _h, halfMask()));
      addTearDown(w.close);
      final pre = await _preview(w, 10);
      final exp = (await _exportCaptures(w, m.root, 's1-out', [10]))[10]!;
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      for (var y = 0; y < _h; y += 7) {
        for (var x = 0; x < _w ~/ 2; x += 5) {
          expect(_rgbaAt(pre, _w, x, y).sublist(0, 3), [0, 0, 0],
              reason: 'left masked black at $x,$y');
        }
        for (var x = _w ~/ 2; x < _w; x += 5) {
          expect(_rgbaAt(pre, _w, x, y), _rgbaAt(refPre, _w, x, y),
              reason: 'right unmasked at $x,$y');
        }
      }
      expect(_rgbaAt(refPre, _w, 4, 4)[0], greaterThan(150));
    });

    test('S2: single track + G15 non-black background, gradient mask: preview == export; 0 -> bg, 255 -> unmasked, mid == hand calc', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      final ref = await _imported(m.root, lib, 'g26-s2-ref', [m.red]);
      addTearDown(ref.close);
      await _setBackground(ref, m.root, 'bg-ref', [m.red], [0, 0, 1, 1]);
      final refPre = await _preview(ref, 10);
      var w = await _imported(m.root, lib, 'g26-s2', [m.red]);
      await _setBackground(w, m.root, 'bg', [m.red], [0, 0, 1, 1]);
      final cid = _trackClipIds(_videoTracks(w).first).single;
      w = await _attachMask(w, m.root, lib, 'g26-s2', [cid],
          encodePng(_w, _h, gradientMask()));
      addTearDown(w.close);
      final pre = await _preview(w, 10);
      final exp = (await _exportCaptures(w, m.root, 's2-out', [10]))[10]!;
      expect(_bytesEqual(pre, exp), isTrue, reason: 'preview != export');
      final g = gradientMask();
      // mask 0 at x=0 -> background blue; mask 255 at x=w-1 -> unmasked.
      for (var y = 0; y < _h; y += 9) {
        final left = _rgbaAt(pre, _w, 0, y);
        expect(left[2], greaterThan(200), reason: 'bg blue at x=0 y=$y: $left');
        expect(left[0], lessThan(40), reason: 'bg blue at x=0 y=$y: $left');
        expect(_rgbaAt(pre, _w, _w - 1, y), _rgbaAt(refPre, _w, _w - 1, y));
      }
      // Mid value: over background, linear-light source-over with coverage m.
      var maxD = 0;
      for (var y = 0; y < _h; y += 3) {
        for (var x = 1; x < _w - 1; x++) {
          final mm = g[y * _w + x] / 255;
          final src = _rgbaAt(refPre, _w, x, y);
          final bg = _rgbaAt(pre, _w, 0, y);
          final got = _rgbaAt(pre, _w, x, y);
          for (var ch = 0; ch < 3; ch++) {
            final e = encodeBt709(
              decodeBt709(src[ch]) * mm + decodeBt709(bg[ch]) * (1 - mm),
            );
            final dd = (got[ch] - e).abs();
            if (dd > maxD) maxD = dd;
          }
        }
      }
      print('G26 S2 gradient mid maxDelta vs hand calc = $maxD');
      expect(maxD, lessThanOrEqualTo(3));
    });

    test('S3: invert complements S1; opacity 0.5 + mask preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final ref = await _imported(m.root, lib, 'g26-s3-ref', [m.red]);
      addTearDown(ref.close);
      final refPre = await _preview(ref, 10);
      var w = await _imported(m.root, lib, 'g26-s3-inv', [m.red]);
      final cid = _trackClipIds(_videoTracks(w).first).single;
      w = await _attachMask(w, m.root, lib, 'g26-s3-inv', [cid],
          encodePng(_w, _h, halfMask()), invert: true);
      addTearDown(w.close);
      final pre = await _preview(w, 10);
      final exp = (await _exportCaptures(w, m.root, 's3-inv-out', [10]))[10]!;
      expect(_bytesEqual(pre, exp), isTrue);
      for (var x = 0; x < _w; x += 5) {
        if (x < _w ~/ 2) {
          expect(_rgbaAt(pre, _w, x, 30), _rgbaAt(refPre, _w, x, 30));
        } else {
          expect(_rgbaAt(pre, _w, x, 30).sublist(0, 3), [0, 0, 0]);
        }
      }

      var wo = await _imported(m.root, lib, 'g26-s3-op', [m.red]);
      final co = _trackClipIds(_videoTracks(wo).first).single;
      wo.edit(SetClipOpacity(co, .5), expectedRevision: wo.current.revision);
      wo = await _attachMask(wo, m.root, lib, 'g26-s3-op', [co],
          encodePng(_w, _h, gradientMask()));
      addTearDown(wo.close);
      final po = await _preview(wo, 10);
      final eo = (await _exportCaptures(wo, m.root, 's3-op-out', [10]))[10]!;
      expect(_bytesEqual(po, eo), isTrue);
      expect(_bytesEqual(po, refPre), isFalse, reason: 'mask/opacity changed frame');
    });

    test('S4: PNG decode exact for all 5 row filters; unsupported variants -> MASK_MEDIA_UNSUPPORTED', () {
      final g = gradientMask();
      for (var f = 0; f < 5; f++) {
        final png = encodePng(_w, _h, g, filters: (_) => f);
        final img = decodeMaskGrayPng(png);
        expect(img.width, _w);
        expect(img.height, _h);
        expect(_bytesEqual(img.gray, g), isTrue, reason: 'filter $f');
      }
      final mixed = encodePng(_w, _h, g);
      expect(_bytesEqual(decodeMaskGrayPng(mixed).gray, g), isTrue);
      final gama = encodePng(_w, _h, g,
          extraChunkAfterIhdr: [0, 0, 0xb1, 0x8f], extraChunkType: 'gAMA');
      expect(_bytesEqual(decodeMaskGrayPng(gama).gray, g), isTrue);

      Matcher unsup = throwsA(isA<StudioException>()
          .having((e) => e.code, 'code', 'MASK_MEDIA_UNSUPPORTED'));
      expect(() => decodeMaskGrayPng(encodePng(_w, _h, g, extraChunkAfterIhdr: [0, 0])), unsup, reason: 'tRNS');
      expect(() => decodeMaskGrayPng(encodePng(_w, _h, g, colorType: 2)), unsup, reason: 'rgb');
      expect(() => decodeMaskGrayPng(encodePng(_w, _h, g, bitDepth: 16)), unsup, reason: '16-bit');
      expect(() => decodeMaskGrayPng(encodePng(_w, _h, g, interlace: 1)), unsup, reason: 'interlace');
      expect(() => decodeMaskGrayPng(encodePng(_w, _h, g, corruptCrc: true)), unsup, reason: 'crc');
      expect(() => decodeMaskGrayPng(Uint8List.fromList([1, 2, 3, 4])), unsup, reason: 'not png');
      final ok = encodePng(_w, _h, g);
      expect(() => decodeMaskGrayPng(ok.sublist(0, ok.length - 20)), unsup, reason: 'truncated');
    });

    test('S5: multi-track: upper PiP clip masked and bottom clip masked, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      // Upper masked.
      var w = await _imported(m.root, lib, 'g26-s5-up', [m.red, m.green]);
      final p = _setupPiP(w);
      // Upper clip keeps identity transform (no transform2d effect at all).
      final refUp = await _preview(w, 10);
      w = await _attachMask(w, m.root, lib, 'g26-s5-up', [p.upperClipId],
          encodePng(_w, _h, halfMask()));
      addTearDown(w.close);
      final pre = await _preview(w, 10);
      final exp = (await _exportCaptures(w, m.root, 's5-up-out', [10]))[10]!;
      expect(_bytesEqual(pre, exp), isTrue);
      // Left half of the mask is 0: the upper clip is masked away and the
      // bottom red shows; right half (mask 255) equals the unmasked frame.
      for (var y = 0; y < _h; y += 7) {
        for (var x = 0; x < _w ~/ 2; x += 5) {
          final px = _rgbaAt(pre, _w, x, y);
          expect(px[0], greaterThan(150), reason: 'bottom red at $x,$y: $px');
          expect(px[1], lessThan(60), reason: 'bottom red at $x,$y: $px');
        }
        for (var x = _w ~/ 2; x < _w; x += 5) {
          expect(_rgbaAt(pre, _w, x, y), _rgbaAt(refUp, _w, x, y),
              reason: 'unmasked upper at $x,$y');
        }
      }
      expect(_rgbaAt(refUp, _w, 4, 30)[1], greaterThan(80),
          reason: 'unmasked upper clip is green on the left');

      // Bottom masked.
      var wb = await _imported(m.root, lib, 'g26-s5-bot', [m.red, m.green]);
      final pb = _setupPiP(wb);
      wb.edit(
        SetClipTransform(pb.upperClipId, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
        expectedRevision: wb.current.revision,
      );
      wb = await _attachMask(wb, m.root, lib, 'g26-s5-bot', [pb.bottomClipId],
          encodePng(_w, _h, halfMask()));
      addTearDown(wb.close);
      final preB = await _preview(wb, 10);
      final expB = (await _exportCaptures(wb, m.root, 's5-bot-out', [10]))[10]!;
      expect(_bytesEqual(preB, expB), isTrue);
      expect(_rgbaAt(preB, _w, 4, 4).sublist(0, 3), [0, 0, 0],
          reason: 'bottom masked to black outside PiP');
      final rightB = _rgbaAt(preB, _w, _w - 5, 4);
      expect(rightB[0], greaterThan(150), reason: 'bottom unmasked red at right: $rightB');
      final centerB = _rgbaAt(preB, _w, _w ~/ 2, _h ~/ 2);
      expect(centerB[1], greaterThan(80), reason: 'upper green PiP centre: $centerB');
    });

    test('S6: refusals identical on preview and export sides', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      Future<void> check(String tag, Future<StudioWorkspace> Function(StudioWorkspace w, String id) build, String code) async {
        var w = await _imported(m.root, lib, 'g26-s6-$tag', [m.red, m.green]);
        w = await build(w, 'g26-s6-$tag');
        addTearDown(w.close);
        final pc = await _codeOf(() => _preview(w, 10));
        final ec = await _codeOf(() => _exportCaptures(w, m.root, 's6-$tag-out', [10]));
        print('G26 S6 $tag preview=$pc export=$ec');
        expect(pc, code, reason: '$tag preview');
        expect(ec, code, reason: '$tag export');
      }


      // PEC G36 (§3.8 #2 migration): non-identity mask transform
      // [1, 0, 0, 1, 4, 0] is admitted; both sides succeed, preview == export,
      // and the result equals G26 with halfMask shifted +4 px (outside -> 0).
      {
        var w = await _imported(m.root, lib, 'g26-s6-transform', [m.red, m.green]);
        final ids = _trackClipIds(_videoTracks(w).first);
        w.edit(DeleteClip(ids[1], ripple: true), expectedRevision: w.current.revision);
        w = await _attachMask(w, m.root, lib, 'g26-s6-transform', [ids[0]],
            encodePng(_w, _h, halfMask()), transform: [1, 0, 0, 1, 4, 0]);
        addTearDown(w.close);
        final pre = await _preview(w, 10);
        final exp = (await _exportCaptures(w, m.root, 's6-transform-out', [10]))[10]!;
        expect(_bytesEqual(pre, exp), isTrue, reason: 'transform preview != export');
        var ws = await _imported(m.root, lib, 'g26-s6-transform-shifted', [m.red, m.green]);
        final idsS = _trackClipIds(_videoTracks(ws).first);
        ws.edit(DeleteClip(idsS[1], ripple: true), expectedRevision: ws.current.revision);
        final shifted = encodePng(_w, _h, [
          for (var y = 0; y < _h; y++)
            for (var x = 0; x < _w; x++) (x - 4) < _w ~/ 2 ? 0 : 255,
        ]);
        ws = await _attachMask(ws, m.root, lib, 'g26-s6-transform-shifted', [idsS[0]], shifted);
        addTearDown(ws.close);
        final ps = await _preview(ws, 10);
        expect(_bytesEqual(pre, ps), isTrue,
            reason: 'transform +4 equals G26 shifted mask');
        print('G26 S6 transform preview=NO_ERROR export=NO_ERROR (G36 migrated)');
      }

      await check('non-gray', (w, id) async {
        final ids = _trackClipIds(_videoTracks(w).first);
        w.edit(DeleteClip(ids[1], ripple: true), expectedRevision: w.current.revision);
        return _attachMask(w, m.root, lib, id, [ids[0]], encodePng(_w, _h, halfMask(), colorType: 2));
      }, 'MASK_MEDIA_UNSUPPORTED');

      // PEC G53 migration: 64x36 mask on 128x72 video is admitted (scaled
      // alignment); preview == export byte-exact.
      {
        var w = await _imported(m.root, lib, 'g26-s6-size', [m.red, m.green]);
        final ids = _trackClipIds(_videoTracks(w).first);
        w.edit(DeleteClip(ids[1], ripple: true), expectedRevision: w.current.revision);
        w = await _attachMask(w, m.root, lib, 'g26-s6-size', [ids[0]], encodePng(64, 36, halfMask(64, 36)));
        addTearDown(w.close);
        final pre = await _preview(w, 10);
        final exp = (await _exportCaptures(w, m.root, 's6-size-out', [10]))[10]!;
        expect(_bytesEqual(pre, exp), isTrue, reason: 'size preview != export');
        print('G26 S6 size preview=NO_ERROR export=NO_ERROR (G53 migrated)');
      }

      await check('role-original', (w, id) async {
        final ids = _trackClipIds(_videoTracks(w).first);
        w.edit(DeleteClip(ids[1], ripple: true), expectedRevision: w.current.revision);
        return _attachMask(w, m.root, lib, id, [ids[0]], encodePng(_w, _h, halfMask()),
            role: 'original');
      }, 'RESOURCE_ROLE_MISMATCH');

      // Transition window: two sequential clips with a dissolve, left clip masked.
      // PEC G30 (§3.8 migration): from G30 the left-leg mask inside a dissolve
      // window takes effect; preview and export must succeed and be byte-exact.
      var wt = await _imported(m.root, lib, 'g26-s6-trans', [m.red, m.green]);
      final tids0 = _trackClipIds(_videoTracks(wt).first);
      // Create source handles like G17 so the dissolve is admissible.
      wt.edit(TrimClip(tids0[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: wt.current.revision);
      wt.edit(TrimClip(tids0[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: wt.current.revision);
      wt.edit(TrimClip(tids0[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: wt.current.revision);
      final tRight = buildClipboard(wt.current, [tids0[1]]);
      wt.edit(DeleteClip(tids0[1], ripple: false), expectedRevision: wt.current.revision);
      wt.edit(PasteClips(tRight, at: Q(BigInt.one, BigInt.two)), expectedRevision: wt.current.revision);
      final tids = _trackClipIds(_videoTracks(wt).first);
      wt.edit(SetDissolve(tids[0], tids[1], Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6))),
          expectedRevision: wt.current.revision);
      wt = await _attachMask(wt, m.root, lib, 'g26-s6-trans', [tids[0]], encodePng(_w, _h, halfMask()));
      addTearDown(wt.close);
      final pt = await _codeOf(() => _preview(wt, 15));
      final et = await _codeOf(() => _exportCaptures(wt, m.root, 's6-trans-out', [15]));
      print('G26 S6 transition preview=$pt export=$et');
      expect(pt, 'NO_ERROR');
      expect(et, 'NO_ERROR');
      // PEC G30 §3.8: frame 15 preview == export byte-exact; left half (left-leg
      // mask 0) clearly darker than the unmasked dissolve, right half equal.
      final tp = await _preview(wt, 15);
      final te = (await _exportCaptures(wt, m.root, 's6-trans-out2', [15]))[15]!;
      expect(_bytesEqual(tp, te), isTrue, reason: 'dissolve+mask frame 15 preview != export');
      final tref = await _imported(m.root, lib, 'g26-s6-trans-ref', [m.red, m.green]);
      final rids0 = _trackClipIds(_videoTracks(tref).first);
      tref.edit(TrimClip(rids0[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: tref.current.revision);
      tref.edit(TrimClip(rids0[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: tref.current.revision);
      tref.edit(TrimClip(rids0[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: tref.current.revision);
      final rRight = buildClipboard(tref.current, [rids0[1]]);
      tref.edit(DeleteClip(rids0[1], ripple: false), expectedRevision: tref.current.revision);
      tref.edit(PasteClips(rRight, at: Q(BigInt.one, BigInt.two)), expectedRevision: tref.current.revision);
      final rids = _trackClipIds(_videoTracks(tref).first);
      tref.edit(SetDissolve(rids[0], rids[1], Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6))),
          expectedRevision: tref.current.revision);
      addTearDown(tref.close);
      final tr = await _preview(tref, 15);
      final lumL = _rgbaAt(tp, _w, 8, 30);
      final lumR = _rgbaAt(tr, _w, 8, 30);
      print('G26 S6 migrated dissolve+mask f15 left=$lumL unmasked left=$lumR right=${_rgbaAt(tp, _w, 120, 30)}');
      expect(lumL[0] + lumL[1] + lumL[2], lessThan(lumR[0] + lumR[1] + lumR[2]),
          reason: 'left half must be darker than unmasked dissolve');
      // Right half equals the unmasked dissolve within 8-bit round-trip
      // tolerance (isolated legs are re-encoded to 8-bit before blending).
      var dRight = 0;
      for (var x = _w ~/ 2; x < _w; x++) {
        final a = _rgbaAt(tp, _w, x, 30);
        final b = _rgbaAt(tr, _w, x, 30);
        for (var ch = 0; ch < 4; ch++) {
          final dd = (a[ch] - b[ch]).abs();
          if (dd > dRight) dRight = dd;
        }
      }
      print('G26 S6 migrated right half maxDelta vs unmasked dissolve = $dRight');
      expect(dRight, lessThanOrEqualTo(2), reason: 'right half == unmasked dissolve');
      // Outside the transition window the masked clip renders on both sides
      // (PEC G30 §3.8: preview and export both succeed and are byte-exact).
      final outside = await _preview(wt, 2);
      expect(outside.length, _w * _h * 4);
      final outsideCode = await _codeOf(() => _exportCaptures(wt, m.root, 's6-trans-out3', [2]));
      print('G26 S6 migrated outside f2 export=$outsideCode');
      expect(outsideCode, 'NO_ERROR');
      final outsideExp = (await _exportCaptures(wt, m.root, 's6-trans-out4', [2]))[2]!;
      expect(_bytesEqual(outside, outsideExp), isTrue, reason: 'outside frame 2 preview != export');
    });

    test('S7: no-mask projects unchanged (single track, G15 background, multi-track PiP)', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final w = await _imported(m.root, lib, 'g26-s7', [m.red]);
      addTearDown(w.close);
      final pre = await _preview(w, 10);
      final exp = (await _exportCaptures(w, m.root, 's7-out', [10]))[10]!;
      expect(_bytesEqual(pre, exp), isTrue);
      await _setBackground(w, m.root, 's7-bg', [m.red], [0, 0, 1, 1]);
      final preB = await _preview(w, 10);
      final expB = (await _exportCaptures(w, m.root, 's7-bg-out', [10]))[10]!;
      expect(_bytesEqual(preB, expB), isTrue);
      final wp = await _imported(m.root, lib, 'g26-s7-pip', [m.red, m.green]);
      addTearDown(wp.close);
      final p = _setupPiP(wp);
      wp.edit(
        SetClipTransform(p.upperClipId, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
        expectedRevision: wp.current.revision,
      );
      final preP = await _preview(wp, 10);
      final expP = (await _exportCaptures(wp, m.root, 's7-pip-out', [10]))[10]!;
      expect(_bytesEqual(preP, expP), isTrue);
    });

    test('S8: program audio PCM unchanged with/without mask', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8', tone: true);
      var w = await _imported(m.root, lib, 'g26-s8', [m.red]);
      addTearDown(() => w.close());
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(w, m.root, 's8-no-mask', [10], includeAudio: true);
      });
      final cid = _trackClipIds(_videoTracks(w).first).single;
      w = await _attachMask(w, m.root, lib, 'g26-s8', [cid], encodePng(_w, _h, halfMask()));
      final pcmWith = await captureExportProgramPcm(() async {
        await _exportCaptures(w, m.root, 's8-with-mask', [10], includeAudio: true);
      });
      expect(pcmNo.length, greaterThan(0));
      expect(_bytesEqual(pcmNo, pcmWith), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
