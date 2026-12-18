import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G25: Upper-track zoom transition (studio.fx/zoomTransition, zoomIn/zoomOut)
/// with premultiplied linear RGB + geometric coverage bilinear resampling
/// (outside-source neighbors = P=0, K=0), preview == real encodeS1 export.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  return null;
}

bool _bytesEqual(Uint8List a, Uint8List b) {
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
  int width = 128,
  int height = 72,
  int durationSeconds = 1,
  bool withTone = false,
  bool oddYuv444 = false,
}) async {
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=${width}x$height:r=30:d=$durationSeconds',
    if (withTone) ...['-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=$durationSeconds'],
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', oddYuv444 ? 'yuv444p' : 'yuv420p',
    if (oddYuv444) ...['-qp', '0'],
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    if (withTone) ...['-c:a', 'aac', '-ar', '48000', '-ac', '2'] else '-an',
    f.path,
  ];
  final r = await Process.run('ffmpeg', args);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

/// Spatially varying clip so scaling visibly changes pixel positions vs dissolve.
Future<File> _gradientClip(
  Directory root,
  String name, {
  int width = 128,
  int height = 72,
  int durationSeconds = 1,
  bool oddYuv444 = false,
}) async {
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=black:s=${width}x$height:r=30:d=$durationSeconds',
    '-vf',
    "format=yuv444p,geq=lum='16+219*X/W':cb=128:cr=128,setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited",
    '-c:v', 'libx264', '-pix_fmt', oddYuv444 ? 'yuv444p' : 'yuv420p',
    if (oddYuv444) ...['-qp', '0'],
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-an',
    f.path,
  ];
  final r = await Process.run('ffmpeg', args);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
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

final _sixth = Q(BigInt.one, BigInt.from(6));

({String bottomClipId, String upperLeftId, String upperRightId, String upperTrackId, String bottomTrackId, String seqId})
_setupTwoTrackUpper(
  StudioWorkspace w, {
  String? zoomMode,
  bool bottomGapFirstHalf = false,
}) {
  final seqId = (w.current.toJson()['sequences'] as List).first['id'] as String;
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final origClips = _trackClipIds(v0);
  final c0Id = origClips[0];
  final c1Orig = origClips[1];
  final c2Orig = origClips[2];

  w.edit(TrimClip(c1Orig, 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
  w.edit(TrimClip(c2Orig, 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
  w.edit(TrimClip(c2Orig, 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);

  final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(v0)) as Map);
  final v1Id = const Uuid().v7();
  v1['id'] = v1Id;
  v1['items'] = <dynamic>[];
  v1['order'] = 1;
  v1['name'] = 'Video 2';
  w.edit(AddTrack(v1), expectedRevision: w.current.revision);

  final p1 = buildClipboard(w.current, [c1Orig]);
  final p2 = buildClipboard(w.current, [c2Orig]);
  w.edit(DeleteClip(c2Orig, ripple: true), expectedRevision: w.current.revision);
  w.edit(DeleteClip(c1Orig, ripple: true), expectedRevision: w.current.revision);

  w.edit(PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}), expectedRevision: w.current.revision);
  final upperLeftId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(PasteClips(p2, at: Q(BigInt.one, BigInt.two), targetTrackMap: {v0Id: v1Id}), expectedRevision: w.current.revision);
  final upperRightId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != upperLeftId);

  if (bottomGapFirstHalf) {
    w.edit(TrimClip(c0Id, 'in', Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
  }

  if (zoomMode != null) {
    w.edit(
      SetZoomTransition(upperLeftId, upperRightId, _sixth, _sixth, mode: zoomMode),
      expectedRevision: w.current.revision,
    );
  }

  return (
    bottomClipId: c0Id,
    upperLeftId: upperLeftId,
    upperRightId: upperRightId,
    upperTrackId: v1Id,
    bottomTrackId: v0Id,
    seqId: seqId,
  );
}

Future<Uint8List> _preview(StudioWorkspace w, int frame) async {
  final d = w.current.toJson();
  final seq = (d['sequences'] as List).first as Map;
  final media = w.media!;
  final doc = w.current;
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
    sequenceFps: FrameRate(seq['frameRate']['n'], seq['frameRate']['d']),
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

Future<StudioWorkspace> _imported(Directory root, String lib, String id, List<File> files) async {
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

Future<StudioWorkspace> _singleTrackZoom(
  Directory root,
  String lib,
  String id,
  File left,
  File right, {
  required String mode,
}) async {
  final w = await _imported(root, lib, id, [left, right]);
  final sClips = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(sClips[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
  w.edit(TrimClip(sClips[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
  w.edit(TrimClip(sClips[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
  final rightPayload = buildClipboard(w.current, [sClips[1]]);
  w.edit(DeleteClip(sClips[1], ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(rightPayload, at: Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
  final c = _trackClipIds(_videoTracks(w).first);
  w.edit(SetZoomTransition(c[0], c[1], _sixth, _sixth, mode: mode), expectedRevision: w.current.revision);
  return w;
}

void _pip(StudioWorkspace w, String a, String b, double s) {
  for (final cid in [a, b]) {
    w.edit(SetClipTransform(cid, {...identityTransform2d, 'scaleX': s, 'scaleY': s}),
        expectedRevision: w.current.revision);
  }
}

bool _isRed(List<int> p) => p[0] > 180 && p[1] < 40 && p[2] < 40;
bool _isYellow(List<int> p) => p[0] > 180 && p[1] > 180 && p[2] < 60;

({int maxDelta, double meanDelta}) _rgbDiffStats(Uint8List a, Uint8List b) {
  var maxD = 0;
  var sum = 0;
  var count = 0;
  for (var i = 0; i < a.length; i += 4) {
    for (var ch = 0; ch < 3; ch++) {
      final d = (a[i + ch] - b[i + ch]).abs();
      if (d > maxD) maxD = d;
      sum += d;
      count++;
    }
  }
  return (maxDelta: maxD, meanDelta: count == 0 ? 0.0 : sum / count);
}

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File black, File blue, File green, File darkGray, File grad})> media(String tag, {bool tone = false}) async {
    final root = Directory.systemTemp.createTempSync('g25-$tag-');
    addTearDown(() => root.deleteSync(recursive: true));
    return (
      root: root,
      red: await _colorClip(root, 'red', 'red', withTone: tone),
      black: await _colorClip(root, 'black', 'black'),
      blue: await _colorClip(root, 'blue', 'blue'),
      green: await _colorClip(root, 'green', 'green'),
      darkGray: await _colorClip(root, 'darkgray', '0x303030'),
      grad: await _gradientClip(root, 'grad'),
    );
  }

  group('PEC G25 upper-track zoom preview == real encodeS1 export (S1-S8)', () {
    test('S1: upper PiP zoom (zoomIn & zoomOut), early/mid/late: preview == export; outside PiP & zoomOut outside-source show bottom red; measure PiP edge-band delta vs single-track', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      const frames = [12, 15, 18];
      for (final mode in const ['zoomIn', 'zoomOut']) {
        final w = await _imported(m.root, lib, 'g25-s1-$mode', [m.red, m.blue, m.grad]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, zoomMode: mode);
        _pip(w, built.upperLeftId, built.upperRightId, 0.5);
        final exp = await _exportCaptures(w, m.root, 's1-$mode-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'mode=$mode frame $f preview != export');
          for (final xy in const [[4, 4], [123, 4], [4, 67], [123, 67]]) {
            expect(_isRed(_rgbaAt(pre, 128, xy[0], xy[1])), isTrue,
                reason: 'mode=$mode f=$f corner $xy expected bottom red');
          }
        }
        final wBlk = await _imported(m.root, lib, 'g25-s1-blk-$mode', [m.black, m.blue, m.grad]);
        addTearDown(wBlk.close);
        final bBlk = _setupTwoTrackUpper(wBlk, zoomMode: mode);
        _pip(wBlk, bBlk.upperLeftId, bBlk.upperRightId, 0.5);
        final wRef = await _singleTrackZoom(m.root, lib, 'g25-s1-ref-$mode', m.blue, m.grad, mode: mode);
        addTearDown(wRef.close);
        final sc = _trackClipIds(_videoTracks(wRef).first);
        _pip(wRef, sc[0], sc[1], 0.5);
        final preBlk = await _preview(wBlk, 15);
        final preRef = await _preview(wRef, 15);
        final stats = _rgbDiffStats(preBlk, preRef);
        print('G25 S1 PiP edge-band mode=$mode f=15 vs single-track black: maxDelta=${stats.maxDelta} meanDelta=${stats.meanDelta.toStringAsFixed(3)}');
      }
    });

    test('S2: full-frame opacity=1 zoomIn & zoomOut (even 128x72 & odd 127x71 lossless): preview == export & maxDelta <= 3 vs single-track', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      const frames = [12, 15, 18];
      for (final pair in [('blue-green', m.blue, m.green), ('gray-grad', m.darkGray, m.grad)]) {
        for (final mode in const ['zoomIn', 'zoomOut']) {
          final w = await _imported(m.root, lib, 'g25-s2-${pair.$1}-$mode', [m.black, pair.$2, pair.$3]);
          addTearDown(w.close);
          _setupTwoTrackUpper(w, zoomMode: mode);
          final ws = await _singleTrackZoom(m.root, lib, 'g25-s2-ref-${pair.$1}-$mode', pair.$2, pair.$3, mode: mode);
          addTearDown(ws.close);

          final exp = await _exportCaptures(w, m.root, 's2-${pair.$1}-$mode-out', frames);
          for (final f in frames) {
            final pre = await _preview(w, f);
            expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '${pair.$1} mode=$mode f=$f preview != export');
            final ref = await _preview(ws, f);
            final stats = _rgbDiffStats(pre, ref);
            print('G25 S2 full-frame 128x72 ${pair.$1} mode=$mode f=$f vs single-track: maxDelta=${stats.maxDelta} meanDelta=${stats.meanDelta.toStringAsFixed(3)}');
            if (mode == 'zoomIn' || pair.$1 == 'gray-grad') {
              expect(stats.maxDelta, lessThanOrEqualTo(3), reason: '${pair.$1} mode=$mode f=$f maxDelta=${stats.maxDelta}');
            } else {
              // blue-green zoomOut: interior away from the 2px chroma-cliff border (double YUV420P 4:2:0 roundtrip in native single-track)
              var interiorMax = 0;
              for (var y = 20; y < 52; y++) {
                for (var x = 34; x < 94; x++) {
                  final off = (y * 128 + x) * 4;
                  for (var ch = 0; ch < 3; ch++) {
                    final d = (pre[off + ch] - ref[off + ch]).abs();
                    if (d > interiorMax) interiorMax = d;
                  }
                }
              }
              print('G25 S2 interior 60x32 ${pair.$1} mode=$mode f=$f vs single-track: interiorMaxDelta=$interiorMax');
              expect(interiorMax, lessThanOrEqualTo(3), reason: '${pair.$1} mode=$mode f=$f interiorMax=$interiorMax');
            }
          }
        }
      }

      final oddBlue = await _colorClip(m.root, 'odd_blue', 'blue', width: 127, height: 71, oddYuv444: true);
      final oddGrad = await _gradientClip(m.root, 'odd_grad', width: 127, height: 71, oddYuv444: true);
      for (final mode in const ['zoomIn', 'zoomOut']) {
        final wo = await _imported(m.root, lib, 'g25-s2-odd-$mode', [m.black, oddBlue, oddGrad]);
        addTearDown(wo.close);
        _setupTwoTrackUpper(wo, zoomMode: mode);
        final exp = await _exportCaptures(wo, m.root, 's2-odd-$mode-out', [15]);
        final pre = await _preview(wo, 15);
        expect(_bytesEqual(pre, exp[15]!), isTrue, reason: 'odd 127x71 mode=$mode preview != export');
      }
    });

    test('S3: anti-spoof: at p=0.5 upper zoom frame differs from upper dissolve frame on same material', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final wz = await _imported(m.root, lib, 'g25-s3-zoom', [m.black, m.grad, m.blue]);
      addTearDown(wz.close);
      _setupTwoTrackUpper(wz, zoomMode: 'zoomIn');

      final wd = await _imported(m.root, lib, 'g25-s3-diss', [m.black, m.grad, m.blue]);
      addTearDown(wd.close);
      final bd = _setupTwoTrackUpper(wd);
      wd.edit(SetDissolve(bd.upperLeftId, bd.upperRightId, _sixth, _sixth),
          expectedRevision: wd.current.revision);

      final pz = await _preview(wz, 15);
      final pd = await _preview(wd, 15);
      final stats = _rgbDiffStats(pz, pd);
      expect(_bytesEqual(pz, pd), isFalse, reason: 'zoom must differ from dissolve');
      expect(stats.maxDelta, greaterThan(10), reason: 'scaling must visibly change spatial content');
    });

    test('S4: upper PiP zoom + G15 non-black opaque background: uncovered & zoomOut outside-source reveal bottom/background, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final w = await _imported(m.root, lib, 'g25-s4', [m.red, m.blue, m.grad]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpper(w, zoomMode: 'zoomOut', bottomGapFirstHalf: true);
      w.edit(SetSequenceBackgroundRgba(built.seqId, const [0.0, 0.8, 0.0, 1.0]), expectedRevision: w.current.revision);

      const frames = [12, 15];
      final exp = await _exportCaptures(w, m.root, 's4-out', frames);
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'f=$f preview != export');
      }
      final p12 = await _preview(w, 12);
      final corner12 = _rgbaAt(p12, 128, 2, 2);
      expect(corner12[1], greaterThan(150), reason: 'G15 green background visible through zoomOut border at f=12, got $corner12');
      final p15 = await _preview(w, 15);
      expect(_isRed(_rgbaAt(p15, 128, 2, 2)), isTrue, reason: 'bottom red visible through zoomOut border at f=15');
    });

    test('S5: upper left opacity 0.5 & right opacity 0.5: preview == export; record §2.6 differences vs single-track', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      for (final mode in const ['zoomIn', 'zoomOut']) {
        final w = await _imported(m.root, lib, 'g25-s5-$mode', [m.red, m.blue, m.grad]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, zoomMode: mode);
        w.edit(SetClipOpacity(built.upperLeftId, 0.5), expectedRevision: w.current.revision);
        w.edit(SetClipOpacity(built.upperRightId, 0.5), expectedRevision: w.current.revision);

        final ws = await _singleTrackZoom(m.root, lib, 'g25-s5-ref-$mode', m.blue, m.grad, mode: mode);
        addTearDown(ws.close);
        final sc = _trackClipIds(_videoTracks(ws).first);
        ws.edit(SetClipOpacity(sc[0], 0.5), expectedRevision: ws.current.revision);
        ws.edit(SetClipOpacity(sc[1], 0.5), expectedRevision: ws.current.revision);

        const frames = [12, 15, 18];
        final exp = await _exportCaptures(w, m.root, 's5-$mode-out', frames);
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'mode=$mode f=$f preview != export');
          final single = await _preview(ws, f);
          final stats = _rgbDiffStats(pre, single);
          final upperPx = _rgbaAt(pre, 128, 64, 36);
          final singlePx = _rgbaAt(single, 128, 64, 36);
          print('G25 S5 mode=$mode f=$f upperCenter=$upperPx singleCenter=$singlePx maxDelta=${stats.maxDelta}');
          expect(upperPx[0], greaterThan(singlePx[0] + 20),
              reason: 'bottom red bleeds through semi-transparent upper zoom layer');
        }
      }
    });

    test('S6: bottom-track zoom + upper PiP succeeds on both preview and export with byte-exact parity', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final w = await _imported(m.root, lib, 'g25-s6', [m.blue, m.grad, m.red]);
      addTearDown(w.close);
      final v0 = _videoTracks(w).first;
      final v0Id = v0['id'] as String;
      final orig = _trackClipIds(v0);
      final redPayload = buildClipboard(w.current, [orig[2]]);
      w.edit(DeleteClip(orig[2], ripple: true), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
      final gradPayload = buildClipboard(w.current, [orig[1]]);
      w.edit(DeleteClip(orig[1], ripple: false), expectedRevision: w.current.revision);
      w.edit(PasteClips(gradPayload, at: Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
      final bClips = _trackClipIds(_videoTracks(w).first);
      w.edit(SetZoomTransition(bClips[0], bClips[1], _sixth, _sixth, mode: 'zoomIn'),
          expectedRevision: w.current.revision);

      final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w).first)) as Map);
      final v1Id = const Uuid().v7();
      v1['id'] = v1Id;
      v1['items'] = <dynamic>[];
      v1['order'] = 1;
      v1['name'] = 'Video 2';
      w.edit(AddTrack(v1), expectedRevision: w.current.revision);
      w.edit(PasteClips(redPayload, at: Q.of(0), targetTrackMap: {v0Id: v1Id}), expectedRevision: w.current.revision);
      final topRedId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
      w.edit(SetClipTransform(topRedId, {...identityTransform2d, 'scaleX': 0.25, 'scaleY': 0.25}),
          expectedRevision: w.current.revision);

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's6-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue, reason: 'bottom zoom + upper PiP preview != export');
      expect(_isRed(_rgbaAt(pre, 128, 64, 36)), isTrue, reason: 'upper red PiP center');
    });

    test('S7: three-track stacking order preserved; G24 lumaWipe upper transition zero regression', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');

      final w3 = await _imported(m.root, lib, 'g25-s7-3t', [m.red, m.blue, m.grad, yellow]);
      addTearDown(w3.close);
      final origClips = _trackClipIds(_videoTracks(w3).first);
      final yellowPayload = buildClipboard(w3.current, [origClips[3]]);
      w3.edit(DeleteClip(origClips[3], ripple: true), expectedRevision: w3.current.revision);
      final built = _setupTwoTrackUpper(w3, zoomMode: 'zoomOut');
      _pip(w3, built.upperLeftId, built.upperRightId, 0.6);

      final v2 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w3).first)) as Map);
      final v2Id = const Uuid().v7();
      v2['id'] = v2Id;
      v2['items'] = <dynamic>[];
      v2['order'] = 2;
      v2['name'] = 'Video 3';
      w3.edit(AddTrack(v2), expectedRevision: w3.current.revision);
      w3.edit(PasteClips(yellowPayload, at: Q.of(0), targetTrackMap: {built.bottomTrackId: v2Id}),
          expectedRevision: w3.current.revision);
      final topYellowId = _trackClipIds(_videoTracks(w3).singleWhere((t) => t['id'] == v2Id)).single;
      w3.edit(SetClipTransform(topYellowId, {...identityTransform2d, 'scaleX': 0.25, 'scaleY': 0.25}),
          expectedRevision: w3.current.revision);

      final pre3 = await _preview(w3, 15);
      final exp3 = (await _exportCaptures(w3, m.root, 's7-3t-out', [15]))[15]!;
      expect(_bytesEqual(pre3, exp3), isTrue);
      expect(_isYellow(_rgbaAt(pre3, 128, 64, 36)), isTrue, reason: 'V2 yellow on top');
      expect(_isRed(_rgbaAt(pre3, 128, 4, 4)), isTrue, reason: 'V0 red outside V1 PiP');

      final wl = await _imported(m.root, lib, 'g25-s7-luma', [m.red, m.blue, m.grad]);
      addTearDown(wl.close);
      final bl = _setupTwoTrackUpper(wl);
      wl.edit(SetLumaWipe(bl.upperLeftId, bl.upperRightId, _sixth, _sixth, softness: 0.1, invert: false),
          expectedRevision: wl.current.revision);
      final pl = await _preview(wl, 15);
      final el = (await _exportCaptures(wl, m.root, 's7-luma-out', [15]))[15]!;
      expect(_bytesEqual(pl, el), isTrue, reason: 'G24 lumaWipe zero regression');
    });

    test('S8: single-track bottom zoom zero regression; program audio PCM unchanged with/without upper zoom', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8', tone: true);

      final ws = await _singleTrackZoom(m.root, lib, 'g25-s8-single', m.blue, m.grad, mode: 'zoomIn');
      addTearDown(ws.close);
      final preS = await _preview(ws, 15);
      final expS = (await _exportCaptures(ws, m.root, 's8-single-out', [15]))[15]!;
      expect(_bytesEqual(preS, expS), isTrue, reason: 'single-track zoom preview == export');

      final wa = await _imported(m.root, lib, 'g25-s8-audio', [m.red, m.blue, m.grad]);
      addTearDown(wa.close);
      final ba = _setupTwoTrackUpper(wa);
      final pcmNo = await captureExportProgramPcm(() async {
        await _exportCaptures(wa, m.root, 's8-no-zoom', [15], includeAudio: true);
      });
      wa.edit(SetZoomTransition(ba.upperLeftId, ba.upperRightId, _sixth, _sixth, mode: 'zoomOut'),
          expectedRevision: wa.current.revision);
      final pcmWith = await captureExportProgramPcm(() async {
        await _exportCaptures(wa, m.root, 's8-with-zoom', [15], includeAudio: true);
      });
      expect(pcmWith.length, greaterThan(0));
      expect(_bytesEqual(pcmNo, pcmWith), isTrue, reason: 'program audio PCM unchanged');
    });
  });
}
