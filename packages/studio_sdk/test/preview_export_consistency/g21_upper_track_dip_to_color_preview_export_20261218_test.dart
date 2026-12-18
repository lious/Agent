import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G21: Upper-track dipToColor (studio.fx/dipToColorTransition) with
/// geometric coverage preserved, two-phase premultiplied BT.709 linear-light
/// blend toward opaque colorRgb,
/// preview == real encodeS1 export.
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
}) async {
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=${width}x$height:r=30:d=$durationSeconds',
    if (withTone) ...['-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=$durationSeconds'],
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

({String bottomClipId, String upperLeftId, String upperRightId, String upperTrackId, String bottomTrackId, String seqId})
_setupTwoTrackUpper(
  StudioWorkspace w, {
  List<int>? dipColor,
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

  if (dipColor != null) {
    w.edit(
      SetDipToColorTransition(
        upperLeftId,
        upperRightId,
        Q(BigInt.one, BigInt.from(6)),
        Q(BigInt.one, BigInt.from(6)),
        colorRgb: dipColor,
      ),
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

Future<StudioWorkspace> _singleTrackDip(
  Directory root,
  String lib,
  String id,
  File left,
  File right,
  List<int> color,
) async {
  final w = await _imported(root, lib, id, [left, right]);
  final sClips = _trackClipIds(_videoTracks(w).first);
  w.edit(TrimClip(sClips[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
  w.edit(TrimClip(sClips[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
  w.edit(TrimClip(sClips[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
  final rightPayload = buildClipboard(w.current, [sClips[1]]);
  w.edit(DeleteClip(sClips[1], ripple: false), expectedRevision: w.current.revision);
  w.edit(PasteClips(rightPayload, at: Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
  final c = _trackClipIds(_videoTracks(w).first);
  w.edit(
    SetDipToColorTransition(c[0], c[1], Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6)), colorRgb: color),
    expectedRevision: w.current.revision,
  );
  return w;
}

void _pip(StudioWorkspace w, String a, String b, double s) {
  for (final cid in [a, b]) {
    w.edit(SetClipTransform(cid, {...identityTransform2d, 'scaleX': s, 'scaleY': s}),
        expectedRevision: w.current.revision);
  }
}

double _dec(int v) {
  final e = v / 255.0;
  return e < 0.081 ? e / 4.5 : math.pow((e + 0.099) / 1.099, 1.0 / 0.45).toDouble();
}

int _enc(double linear) {
  final l = linear < 0.0 ? 0.0 : (linear > 1.0 ? 1.0 : linear);
  final v = l < 0.018 ? 4.5 * l : 1.099 * math.pow(l, 0.45).toDouble() - 0.099;
  return (v * 255.0).round().clamp(0, 255);
}

bool _isRed(List<int> p) => p[0] > 180 && p[1] < 40 && p[2] < 40;
bool _isBlack(List<int> p) => p[0] < 24 && p[1] < 24 && p[2] < 24;
bool _isWhite(List<int> p) => p[0] > 230 && p[1] > 230 && p[2] > 230;

int _maxDelta(Uint8List a, Uint8List b) {
  var m = 0;
  for (var i = 0; i < a.length; i++) {
    final d = (a[i] - b[i]).abs();
    if (d > m) m = d;
  }
  return m;
}

final _unsupported = throwsA(
  isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED'),
);

final _sixth = Q(BigInt.one, BigInt.from(6));

void main() {
  final lib = _mediaLibrary();

  Future<({Directory root, File red, File blue, File green})> media(String tag, {bool tone = false}) async {
    final root = Directory.systemTemp.createTempSync('g21-$tag-');
    addTearDown(() => root.deleteSync(recursive: true));
    return (
      root: root,
      red: await _colorClip(root, 'red', 'red', withTone: tone),
      blue: await _colorClip(root, 'blue', 'blue'),
      green: await _colorClip(root, 'green', 'green'),
    );
  }

  group('PEC G21 upper-track dipToColor preview == real encodeS1 export (S1-S8)', () {
    test('S1: upper PiP dipToColor black & white, early/mid/late: preview == export; midpoint whole frame dip color; early outside PiP shows bottom red', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s1');
      const frames = [11, 12, 15, 18];
      for (final entry in {'black': const [0, 0, 0], 'white': const [255, 255, 255]}.entries) {
        final w = await _imported(m.root, lib, 'g21-s1-${entry.key}', [m.red, m.blue, m.green]);
        addTearDown(w.close);
        final built = _setupTwoTrackUpper(w, dipColor: entry.value);
        _pip(w, built.upperLeftId, built.upperRightId, 0.5);
        final isDip = entry.key == 'black' ? _isBlack : _isWhite;

        final exp = await _exportCaptures(w, m.root, 's1-${entry.key}-out', frames);
        final p0exp = (await _exportCaptures(w, m.root, 's1-${entry.key}-p0-out', [10]))[10]!;
        final p0pre = await _preview(w, 10);
        expect(_bytesEqual(p0pre, p0exp), isTrue, reason: '${entry.key} frame 10 preview != export');
        for (final f in frames) {
          final pre = await _preview(w, f);
          expect(_bytesEqual(pre, exp[f]!), isTrue, reason: '${entry.key} frame $f preview != export');
          print('G21 S1 ${entry.key} frame $f corner=${_rgbaAt(pre, 128, 4, 4)} center=${_rgbaAt(pre, 128, 64, 36)}');
        }
        // Frame 10 = window start (p = 0): uncovered corner is pure bottom red.
        final p0 = _rgbaAt(p0exp, 128, 4, 4);
        expect(p0[0], greaterThan(180), reason: '${entry.key} p=0 corner $p0');
        expect(p0[1], lessThan(40), reason: '${entry.key} p=0 corner $p0');
        expect(p0[2], lessThan(40), reason: '${entry.key} p=0 corner $p0');
        // Frame 11: p = (11/30 - 1/3) / (1/3) = 0.1, phase 1 uColor = 0.2.
        // Option A: uncovered PiP pixel has cOut = 0.2 filled with the dip color,
        // stacked over bottom red.
        final corner = _rgbaAt(exp[11]!, 128, 4, 4);
        final dip = entry.value;
        final expected = [
          for (var c = 0; c < 3; c++)
            _enc(_dec(dip[c]) * 0.2 + _dec(p0[c]) * 0.8),
        ];
        print('G21 S1 ${entry.key} frame 11 corner=$corner expected=$expected');
        for (var c = 0; c < 3; c++) {
          expect(corner[c], inInclusiveRange(expected[c] - 4, expected[c] + 4),
              reason: '${entry.key} early corner $corner vs Option A $expected');
        }
        if (entry.key == 'black') {
          expect(_isRed(corner), isTrue, reason: 'black early corner $corner');
        } else {
          expect(corner[1], greaterThan(60), reason: 'white dip tints red toward white $corner');
        }
        // Midpoint: entire frame is the opaque dip color, including outside the PiP.
        for (final xy in [[4, 4], [64, 36], [123, 68], [120, 6]]) {
          expect(isDip(_rgbaAt(exp[15]!, 128, xy[0], xy[1])), isTrue,
              reason: '${entry.key} midpoint $xy = ${_rgbaAt(exp[15]!, 128, xy[0], xy[1])}');
        }
      }
    });

    test('S2: upper full-frame, opacity 1, custom dip color, early/mid/late: preview == export; record delta vs single-track dipToColor', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s2');
      const custom = [200, 30, 90];
      final w = await _imported(m.root, lib, 'g21-s2', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      _setupTwoTrackUpper(w, dipColor: custom);
      final ws = await _singleTrackDip(m.root, lib, 'g21-s2-single', m.blue, m.green, custom);
      addTearDown(ws.close);

      const frames = [12, 15, 18];
      final exp = await _exportCaptures(w, m.root, 's2-out', frames);
      var worst = 0;
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'frame $f preview != export');
        final single = await _preview(ws, f);
        final d = _maxDelta(pre, single);
        if (d > worst) worst = d;
        print('G21 S2 frame $f upper=${_rgbaAt(pre, 128, 64, 36)} single=${_rgbaAt(single, 128, 64, 36)} maxDelta=$d');
        if (f == 15) {
          for (final xy in [[4, 4], [64, 36]]) {
            final p = _rgbaAt(pre, 128, xy[0], xy[1]);
            for (var c = 0; c < 3; c++) {
              expect(p[c], inInclusiveRange(custom[c] - 3, custom[c] + 3), reason: 'midpoint $xy $p');
            }
          }
        }
      }
      print('G21 S2 full-frame upper dipToColor max channel delta vs single-track dipToColor: $worst');
      expect(worst, lessThanOrEqualTo(3), reason: 'full-frame opacity-1 upper should match single-track dip');
    });

    test('S3: phase isolation: p<0.5 changing right clip leaves result unchanged; p>0.5 changing left clip leaves result unchanged; preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s3');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');
      final magenta = await _colorClip(m.root, 'magenta', 'magenta');
      const custom = [200, 30, 90];

      Future<Uint8List> run(String id, File left, File right, int frame) async {
        final w = await _imported(m.root, lib, id, [m.red, left, right]);
        addTearDown(w.close);
        _setupTwoTrackUpper(w, dipColor: custom);
        final pre = await _preview(w, frame);
        final exp = (await _exportCaptures(w, m.root, '$id-out', [frame]))[frame]!;
        expect(_bytesEqual(pre, exp), isTrue, reason: '$id preview != export');
        return pre;
      }

      final base12 = await run('g21-s3-base-12', m.blue, m.green, 12);
      final altRight12 = await run('g21-s3-altright-12', m.blue, yellow, 12);
      expect(_bytesEqual(base12, altRight12), isTrue, reason: 'phase 1 must ignore right clip');

      final base18 = await run('g21-s3-base-18', m.blue, m.green, 18);
      final altLeft18 = await run('g21-s3-altleft-18', magenta, m.green, 18);
      expect(_bytesEqual(base18, altLeft18), isTrue, reason: 'phase 2 must ignore left clip');
      expect(_bytesEqual(base12, base18), isFalse, reason: 'early and late frames differ');
    });

    test('S4: upper PiP dipToColor + G15 non-black opaque background: outside PiP shows background early, midpoint dip color, late carries bottom red; preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s4');
      final w = await _imported(m.root, lib, 'g21-s4', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpper(w, dipColor: const [0, 0, 0], bottomGapFirstHalf: true);
      _pip(w, built.upperLeftId, built.upperRightId, 0.5);
      w.edit(SetSequenceBackgroundRgba(built.seqId, const [0.2, 0.6, 0.8, 1.0]), expectedRevision: w.current.revision);

      const frames = [11, 15, 16];
      final exp = await _exportCaptures(w, m.root, 's4-out', frames);
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'frame $f preview != export');
      }
      final bg = _rgbaAt(exp[11]!, 128, 4, 4);
      print('G21 S4 frame 11 corner=$bg mid=${_rgbaAt(exp[15]!, 128, 4, 4)} late=${_rgbaAt(exp[16]!, 128, 4, 4)}');
      expect(bg[2], greaterThan(bg[0]), reason: 'background bluish $bg');
      expect(bg[1], greaterThan(bg[0]), reason: 'background greenish $bg');
      expect(_isBlack(bg), isFalse, reason: 'early outside PiP not yet dip black $bg');
      expect(_isBlack(_rgbaAt(exp[15]!, 128, 4, 4)), isTrue, reason: 'midpoint black');
      final late = _rgbaAt(exp[16]!, 128, 4, 4);
      expect(late[0], greaterThan(late[2]), reason: 'late outside PiP carries bottom red $late');
    });

    test('S5: upper left opacity 0.5 and right opacity 0.5: preview == export; record §2.5 differences vs single-track reference', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s5');
      const custom = [200, 30, 90];
      final w = await _imported(m.root, lib, 'g21-s5', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpper(w, dipColor: custom);
      w.edit(SetClipOpacity(built.upperLeftId, 0.5), expectedRevision: w.current.revision);
      w.edit(SetClipOpacity(built.upperRightId, 0.5), expectedRevision: w.current.revision);

      final ws = await _singleTrackDip(m.root, lib, 'g21-s5-single', m.blue, m.green, custom);
      addTearDown(ws.close);
      final sc = _trackClipIds(_videoTracks(ws).first);
      ws.edit(SetClipOpacity(sc[0], 0.5), expectedRevision: ws.current.revision);
      ws.edit(SetClipOpacity(sc[1], 0.5), expectedRevision: ws.current.revision);

      const frames = [12, 15, 18];
      final exp = await _exportCaptures(w, m.root, 's5-out', frames);
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'frame $f preview != export');
        final single = await _preview(ws, f);
        print('G21 S5 frame $f upper=${_rgbaAt(pre, 128, 64, 36)} single=${_rgbaAt(single, 128, 64, 36)} maxDelta=${_maxDelta(pre, single)}');
      }
      // §2.5 #2: midpoint dip color is attenuated by left opacity 0.5 over the bottom red,
      // whereas the single-track midpoint is the pure dip color.
      final midUpper = _rgbaAt(exp[15]!, 128, 64, 36);
      final midSingle = _rgbaAt(await _preview(ws, 15), 128, 64, 36);
      expect(midUpper, isNot(equals(midSingle)), reason: 'left opacity 0.5 midpoint differs from single-track pure dip');
      expect(midUpper[0], greaterThan(custom[0] - 3), reason: 'bottom red bleeds through attenuated dip $midUpper');
    });

    test('S6: three-track stacking order preserved; G17 dissolve, G18 wipe, G19 push, G20 slide zero regression', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s6');
      final yellow = await _colorClip(m.root, 'yellow', 'yellow');
      final w = await _imported(m.root, lib, 'g21-s6', [m.red, m.blue, m.green, yellow]);
      addTearDown(w.close);
      final origClips = _trackClipIds(_videoTracks(w).first);
      final yellowPayload = buildClipboard(w.current, [origClips[3]]);
      w.edit(DeleteClip(origClips[3], ripple: true), expectedRevision: w.current.revision);

      final built = _setupTwoTrackUpper(w, dipColor: const [255, 255, 255]);
      _pip(w, built.upperLeftId, built.upperRightId, 0.6);

      final v2 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w).first)) as Map);
      final v2Id = const Uuid().v7();
      v2['id'] = v2Id;
      v2['items'] = <dynamic>[];
      v2['order'] = 2;
      v2['name'] = 'Video 3';
      w.edit(AddTrack(v2), expectedRevision: w.current.revision);
      w.edit(PasteClips(yellowPayload, at: Q.of(0), targetTrackMap: {built.bottomTrackId: v2Id}),
          expectedRevision: w.current.revision);
      final topClipId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v2Id)).single;
      w.edit(SetClipTransform(topClipId, {...identityTransform2d, 'scaleX': 0.25, 'scaleY': 0.25}),
          expectedRevision: w.current.revision);

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's6-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue);
      final center = _rgbaAt(pre, 128, 64, 36);
      expect(center[0] > 180 && center[1] > 180 && center[2] < 60, isTrue, reason: 'top yellow stays above white dip $center');
      expect(_isWhite(_rgbaAt(pre, 128, 4, 4)), isTrue, reason: 'midpoint white dip beneath top ${_rgbaAt(pre, 128, 4, 4)}');

      for (final kind in ['dissolve', 'wipe', 'push', 'slide']) {
        final wr = await _imported(m.root, lib, 'g21-s6-$kind', [m.red, m.blue, m.green]);
        addTearDown(wr.close);
        final br = _setupTwoTrackUpper(wr);
        final EditOperation op = switch (kind) {
          'dissolve' => SetDissolve(br.upperLeftId, br.upperRightId, _sixth, _sixth),
          'wipe' => SetWipeTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, direction: 'left'),
          'push' => SetPushTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, direction: 'left'),
          _ => SetSlideTransition(br.upperLeftId, br.upperRightId, _sixth, _sixth, direction: 'left'),
        };
        wr.edit(op, expectedRevision: wr.current.revision);
        final pr = await _preview(wr, 15);
        final ex = (await _exportCaptures(wr, m.root, 's6-$kind-out', [15]))[15]!;
        expect(_bytesEqual(pr, ex), isTrue, reason: '$kind regression preview != export');
      }
    });

    test('S7: upper zoom still fails closed on preview & export; upper dipToColor admitted with preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s7');
      final w = await _imported(m.root, lib, 'g21-s7-zoom', [m.red, m.blue, m.green]);
      addTearDown(w.close);
      final built = _setupTwoTrackUpper(w);
      w.edit(SetZoomTransition(built.upperLeftId, built.upperRightId, _sixth, _sixth, mode: 'zoomIn'),
          expectedRevision: w.current.revision);
      await expectLater(() => _preview(w, 15), _unsupported);
      await expectLater(() => _exportCaptures(w, m.root, 's7-zoom-out', [15]), _unsupported);

      final wd = await _imported(m.root, lib, 'g21-s7-dip', [m.red, m.blue, m.green]);
      addTearDown(wd.close);
      _setupTwoTrackUpper(wd, dipColor: const [0, 0, 0]);
      final pd = await _preview(wd, 12);
      final ed = (await _exportCaptures(wd, m.root, 's7-dip-out', [12]))[12]!;
      expect(_bytesEqual(pd, ed), isTrue);
    });

    test('S8: bottom-track dipToColor + upper PiP zero regression; program audio PCM unchanged with upper-track dipToColor', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final m = await media('s8', tone: true);

      final blueTone = await _colorClip(m.root, 'blue-tone', 'blue', withTone: true);
      final w = await _imported(m.root, lib, 'g21-s8', [blueTone, m.green, m.red]);
      addTearDown(w.close);
      final v0 = _videoTracks(w).first;
      final v0Id = v0['id'] as String;
      final orig = _trackClipIds(v0);
      final redPayload = buildClipboard(w.current, [orig[2]]);
      w.edit(DeleteClip(orig[2], ripple: true), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
      final greenPayload = buildClipboard(w.current, [orig[1]]);
      w.edit(DeleteClip(orig[1], ripple: false), expectedRevision: w.current.revision);
      w.edit(PasteClips(greenPayload, at: Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
      final bClips = _trackClipIds(_videoTracks(w).first);
      w.edit(SetDipToColorTransition(bClips[0], bClips[1], _sixth, _sixth, colorRgb: const [255, 255, 255]),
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
      w.edit(SetClipTransform(topRedId, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}), expectedRevision: w.current.revision);

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, m.root, 's8-bottom-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue);
      expect(_isRed(_rgbaAt(pre, 128, 64, 36)), isTrue, reason: 'upper red PiP center');
      expect(_isWhite(_rgbaAt(pre, 128, 4, 36)), isTrue, reason: 'bottom white dip outside PiP');

      final wa = await _imported(m.root, lib, 'g21-s8-audio', [m.red, m.blue, m.green]);
      addTearDown(wa.close);
      final ba = _setupTwoTrackUpper(wa);
      final pcmNo = await captureExportProgramPcm(() async { await _exportCaptures(wa, m.root, 's8-no-dip', [15], includeAudio: true); });
      wa.edit(SetDipToColorTransition(ba.upperLeftId, ba.upperRightId, _sixth, _sixth, colorRgb: const [0, 0, 0]),
          expectedRevision: wa.current.revision);
      final pcmWith = await captureExportProgramPcm(() async { await _exportCaptures(wa, m.root, 's8-with-dip', [15], includeAudio: true); });
      expect(pcmWith.length, greaterThan(0));
      expect(_bytesEqual(pcmNo, pcmWith), isTrue);
    });
  });
}
