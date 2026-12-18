import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G17: Upper-track cross-dissolve with geometric coverage preserved in
/// pure-Dart linear-light stack, preview == real encodeS1 export.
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

/// Using real StudioWorkspace edits, move clips[1] and clips[2] onto a new
/// upper video track (order=1) trimmed to [0..0.5s) and [0.5s..1s) with
/// 0.5s handles on both sides, keeping clips[0] on bottom track (order=0).
({String bottomClipId, String upperLeftId, String upperRightId, String upperTrackId, String bottomTrackId, String seqId})
_setupTwoTrackUpperDissolve(
  StudioWorkspace w, {
  bool withDissolve = true,
  bool bottomGapFirstHalf = false,
}) {
  final seqId = (w.current.toJson()['sequences'] as List).first['id'] as String;
  final v0 = _videoTracks(w).first;
  final v0Id = v0['id'] as String;
  final origClips = _trackClipIds(v0);
  final c0Id = origClips[0];
  final c1Orig = origClips[1];
  final c2Orig = origClips[2];

  // Trim c1Orig and c2Orig while they are on v0 (tracks[0]) so both have 0.25s+ handles
  // and 0.5s duration, then copy them onto v1 and remove them from v0.
  w.edit(
    TrimClip(c1Orig, 'out', Q(BigInt.from(-1), BigInt.two)),
    expectedRevision: w.current.revision,
  );
  w.edit(
    TrimClip(c2Orig, 'in', Q(BigInt.from(3), BigInt.from(10))),
    expectedRevision: w.current.revision,
  );
  w.edit(
    TrimClip(c2Orig, 'out', Q(BigInt.from(-1), BigInt.from(5))),
    expectedRevision: w.current.revision,
  );

  // Add upper video track (order = 1).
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

  w.edit(
    PasteClips(p1, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final upperLeftId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
  w.edit(
    PasteClips(p2, at: Q(BigInt.one, BigInt.two), targetTrackMap: {v0Id: v1Id}),
    expectedRevision: w.current.revision,
  );
  final upperRightId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id))
      .firstWhere((id) => id != upperLeftId);

  if (bottomGapFirstHalf) {
    // Trim bottom clip 'in' by +0.5s so [0..0.5s) is a gap on v0 and [0.5..1s) is red.
    w.edit(
      TrimClip(c0Id, 'in', Q(BigInt.one, BigInt.two)),
      expectedRevision: w.current.revision,
    );
  }

  if (withDissolve) {
    w.edit(
      SetDissolve(
        upperLeftId,
        upperRightId,
        Q(BigInt.one, BigInt.from(6)),
        Q(BigInt.one, BigInt.from(6)),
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

void main() {
  final lib = _mediaLibrary();

  group('PEC G17 upper-track cross-dissolve preview == real encodeS1 export (S1-S8)', () {
    test('S1: upper-track PiP (sx=sy=0.5) blue->green dissolve over red reveals red outside PiP, preview == export byte-exact', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g17-s1-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final green = await _colorClip(root, 'green', 'green');

      final w = _open(root, lib, 'g17-s1');
      addTearDown(w.close);
      w.openDemo();
      for (final f in [red, blue, green]) {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      }

      final built = _setupTwoTrackUpperDissolve(w);
      for (final cid in [built.upperLeftId, built.upperRightId]) {
        w.edit(
          SetClipTransform(cid, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
          expectedRevision: w.current.revision,
        );
      }

      const frames = [12, 15, 18];
      final exp = await _exportCaptures(w, root, 's1-out', frames);
      for (final f in frames) {
        final pre = await _preview(w, f);
        expect(_bytesEqual(pre, exp[f]!), isTrue, reason: 'frame $f preview != export');
        // Outside PiP (corner): bottom red shows through (not black!).
        final corner = _rgbaAt(pre, 128, 4, 4);
        expect(corner[0], greaterThan(180), reason: 'frame $f corner R');
        expect(corner[1], lessThan(40), reason: 'frame $f corner G');
        expect(corner[2], lessThan(40), reason: 'frame $f corner B');
      }
      // At midpoint (frame 15): center blends blue + green, not red.
      final midCenter = _rgbaAt(exp[15]!, 128, 64, 36);
      expect(midCenter[0], lessThan(40));
      expect(midCenter[1], greaterThan(60));
      expect(midCenter[2], greaterThan(80));
    });

    test('S2: full-frame upper dissolve matches single-track dissolve within delta <= 1, preview == export byte-exact', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g17-s2-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final green = await _colorClip(root, 'green', 'green');

      final w = _open(root, lib, 'g17-s2');
      addTearDown(w.close);
      w.openDemo();
      for (final f in [red, blue, green]) {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      }

      final built = _setupTwoTrackUpperDissolve(w);
      final multiPre = await _preview(w, 15);
      final multiExp = (await _exportCaptures(w, root, 's2-multi-out', [15]))[15]!;
      expect(_bytesEqual(multiPre, multiExp), isTrue);

      // Compare against single-track dissolve (delete bottom clip so only upper dissolve renders,
      // or compare in a second single-track workspace with identical blue->green dissolve).
      final wSingle = _open(root, lib, 'g17-s2-single');
      addTearDown(wSingle.close);
      wSingle.openDemo();
      for (final f in [blue, green]) {
        await wSingle.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: wSingle.current.revision,
          acknowledgeVideoOnly: true,
        );
      }
      final sv0 = _videoTracks(wSingle).first;
      final sClips = _trackClipIds(sv0);
      wSingle.edit(
        TrimClip(sClips[0], 'out', Q(BigInt.from(-1), BigInt.two)),
        expectedRevision: wSingle.current.revision,
      );
      wSingle.edit(
        TrimClip(sClips[1], 'in', Q(BigInt.from(3), BigInt.from(10))),
        expectedRevision: wSingle.current.revision,
      );
      wSingle.edit(
        TrimClip(sClips[1], 'out', Q(BigInt.from(-1), BigInt.from(5))),
        expectedRevision: wSingle.current.revision,
      );
      final sRightPayload = buildClipboard(wSingle.current, [sClips[1]]);
      wSingle.edit(DeleteClip(sClips[1], ripple: false), expectedRevision: wSingle.current.revision);
      wSingle.edit(
        PasteClips(sRightPayload, at: Q(BigInt.one, BigInt.two)),
        expectedRevision: wSingle.current.revision,
      );
      final sClips2 = _trackClipIds(_videoTracks(wSingle).first);
      wSingle.edit(
        SetDissolve(sClips2[0], sClips2[1], Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6))),
        expectedRevision: wSingle.current.revision,
      );
      final singlePre = await _preview(wSingle, 15);

      var maxDelta = 0;
      for (var i = 0; i < multiPre.length; i++) {
        final d = (multiPre[i] - singlePre[i]).abs();
        if (d > maxDelta) maxDelta = d;
      }
      expect(maxDelta, lessThanOrEqualTo(1), reason: 'maxDelta=$maxDelta (built=${built.upperTrackId})');
    });

    test('S3: upper dissolve + G15 non-black opaque backgroundRGBA reveals lower track and background in bottom gap, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g17-s3-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final green = await _colorClip(root, 'green', 'green');

      final w = _open(root, lib, 'g17-s3');
      addTearDown(w.close);
      w.openDemo();
      for (final f in [red, blue, green]) {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      }

      final built = _setupTwoTrackUpperDissolve(w, bottomGapFirstHalf: true);
      w.edit(
        SetSequenceBackgroundRgba(built.seqId, const [0.2, 0.6, 0.9, 1]),
        expectedRevision: w.current.revision,
      );
      for (final cid in [built.upperLeftId, built.upperRightId]) {
        w.edit(
          SetClipTransform(cid, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
          expectedRevision: w.current.revision,
        );
      }

      // Frame 12 (0.4s): bottom gap -> corner reveals G15 background [51, 153, 230].
      // Frame 16 (0.533s): bottom red -> corner reveals red.
      final exp = await _exportCaptures(w, root, 's3-out', [12, 16]);
      final pre12 = await _preview(w, 12);
      final pre16 = await _preview(w, 16);
      expect(_bytesEqual(pre12, exp[12]!), isTrue);
      expect(_bytesEqual(pre16, exp[16]!), isTrue);

      final corner12 = _rgbaAt(pre12, 128, 4, 4);
      expect((corner12[0] - 51).abs(), lessThanOrEqualTo(2));
      expect((corner12[1] - 153).abs(), lessThanOrEqualTo(2));
      expect((corner12[2] - 230).abs(), lessThanOrEqualTo(2));

      final corner16 = _rgbaAt(pre16, 128, 4, 4);
      expect(corner16[0], greaterThan(180));
      expect(corner16[2], lessThan(40));
    });

    test('S4: upper-track right clip opacity 0.5 attenuates right coverage so bottom red shows through, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g17-s4-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final green = await _colorClip(root, 'green', 'green');

      final w = _open(root, lib, 'g17-s4');
      addTearDown(w.close);
      w.openDemo();
      for (final f in [red, blue, green]) {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      }

      final built = _setupTwoTrackUpperDissolve(w);
      w.edit(SetClipOpacity(built.upperRightId, 0.5), expectedRevision: w.current.revision);

      // Frame 18 (deep into dissolve toward right clip): bottom red must show through!
      final pre = await _preview(w, 18);
      final exp = (await _exportCaptures(w, root, 's4-out', [18]))[18]!;
      expect(_bytesEqual(pre, exp), isTrue);
      final center = _rgbaAt(pre, 128, 64, 36);
      expect(center[0], greaterThan(60), reason: 'bottom red should show through right opacity 0.5');
      expect(center[1], greaterThan(55), reason: 'green right clip should contribute');
    });

    test('S5: 3-track stack (bottom red, middle blue->green PiP dissolve, top yellow small PiP) preserves order, preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g17-s5-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final green = await _colorClip(root, 'green', 'green');
      final yellow = await _colorClip(root, 'yellow', 'yellow');

      final w = _open(root, lib, 'g17-s5');
      addTearDown(w.close);
      w.openDemo();
      for (final f in [red, blue, green, yellow]) {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      }

      final v0Before = _videoTracks(w).first;
      final yellowOrigId = _trackClipIds(v0Before)[3];
      final yellowPayload = buildClipboard(w.current, [yellowOrigId]);
      w.edit(DeleteClip(yellowOrigId, ripple: true), expectedRevision: w.current.revision);

      final built = _setupTwoTrackUpperDissolve(w);
      for (final cid in [built.upperLeftId, built.upperRightId]) {
        w.edit(
          SetClipTransform(cid, {...identityTransform2d, 'scaleX': 0.6, 'scaleY': 0.6}),
          expectedRevision: w.current.revision,
        );
      }

      // Add track 2 (order=2) with small yellow PiP (sx=sy=0.25) in the center.
      final v2 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w).first)) as Map);
      final v2Id = const Uuid().v7();
      v2['id'] = v2Id;
      v2['items'] = <dynamic>[];
      v2['order'] = 2;
      v2['name'] = 'Video 3';
      w.edit(AddTrack(v2), expectedRevision: w.current.revision);
      w.edit(
        PasteClips(yellowPayload, at: Q.of(0), targetTrackMap: {built.bottomTrackId: v2Id}),
        expectedRevision: w.current.revision,
      );
      final topClipId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v2Id)).single;
      w.edit(
        SetClipTransform(topClipId, {...identityTransform2d, 'scaleX': 0.25, 'scaleY': 0.25}),
        expectedRevision: w.current.revision,
      );

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, root, 's5-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue);

      // Center (64, 36): top yellow (R high, G high, B low).
      final center = _rgbaAt(pre, 128, 64, 36);
      expect(center[0], greaterThan(180));
      expect(center[1], greaterThan(180));
      expect(center[2], lessThan(60));
      // Middle ring (40, 36): middle blue->green dissolve (R low, G+B high).
      final midRing = _rgbaAt(pre, 128, 40, 36);
      expect(midRing[0], lessThan(40));
      expect(midRing[1], greaterThan(60));
      expect(midRing[2], greaterThan(80));
      // Outer corner (4, 4): bottom red (R high, G low, B low).
      final corner = _rgbaAt(pre, 128, 4, 4);
      expect(corner[0], greaterThan(180));
      expect(corner[1], lessThan(40));
      expect(corner[2], lessThan(40));
    });

    test('S6: upper-track push admitted (PEC G19); upper-track zoom STILL fail closed on preview & export with S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g17-s6-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final green = await _colorClip(root, 'green', 'green');

      for (final kind in ['push', 'zoom']) {
        final w = _open(root, lib, 'g17-s6-$kind');
        addTearDown(w.close);
        w.openDemo();
        for (final f in [red, blue, green]) {
          await w.importVideo(
            LocalFileGrant.fromUserSelection(f),
            expectedRevision: w.current.revision,
            acknowledgeVideoOnly: true,
          );
        }

        final built = _setupTwoTrackUpperDissolve(w, withDissolve: false);
        if (kind == 'push') {
          w.edit(
            SetPushTransition(
              built.upperLeftId,
              built.upperRightId,
              Q(BigInt.one, BigInt.from(6)),
              Q(BigInt.one, BigInt.from(6)),
              direction: 'left',
            ),
            expectedRevision: w.current.revision,
          );
        } else {
          w.edit(
            SetZoomTransition(
              built.upperLeftId,
              built.upperRightId,
              Q(BigInt.one, BigInt.from(6)),
              Q(BigInt.one, BigInt.from(6)),
              mode: 'zoomIn',
            ),
            expectedRevision: w.current.revision,
          );
        }

        if (kind == 'push') {
          // PEC G19: upper-track push is admitted with preview == export.
          final pre = await _preview(w, 15);
          final exp = (await _exportCaptures(w, root, 's6-$kind-out', [15]))[15]!;
          expect(_bytesEqual(pre, exp), isTrue);
          continue;
        }
        await expectLater(
          () => _preview(w, 15),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED'),
          ),
        );
        await expectLater(
          () => _exportCaptures(w, root, 's6-$kind-out', [15]),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED'),
          ),
        );
      }
    });

    test('S7: bottom visible track dissolve + upper PiP (G12 Case B) has zero regression and preview == export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g17-s7-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final green = await _colorClip(root, 'green', 'green');

      final w = _open(root, lib, 'g17-s7');
      addTearDown(w.close);
      w.openDemo();
      for (final f in [blue, green, red]) {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      }

      // Put red on upper track (order=1) as 0.5x PiP; keep blue->green dissolve on bottom track (order=0).
      final v0 = _videoTracks(w).first;
      final v0Id = v0['id'] as String;
      final orig = _trackClipIds(v0);
      final redPayload = buildClipboard(w.current, [orig[2]]);
      w.edit(DeleteClip(orig[2], ripple: true), expectedRevision: w.current.revision);

      // Trim blue & green on bottom track for dissolve.
      w.edit(TrimClip(orig[0], 'out', Q(BigInt.from(-1), BigInt.two)), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'in', Q(BigInt.from(3), BigInt.from(10))), expectedRevision: w.current.revision);
      w.edit(TrimClip(orig[1], 'out', Q(BigInt.from(-1), BigInt.from(5))), expectedRevision: w.current.revision);
      final greenPayload = buildClipboard(w.current, [orig[1]]);
      w.edit(DeleteClip(orig[1], ripple: false), expectedRevision: w.current.revision);
      w.edit(PasteClips(greenPayload, at: Q(BigInt.one, BigInt.two)), expectedRevision: w.current.revision);
      final bClips = _trackClipIds(_videoTracks(w).first);
      w.edit(
        SetDissolve(bClips[0], bClips[1], Q(BigInt.one, BigInt.from(6)), Q(BigInt.one, BigInt.from(6))),
        expectedRevision: w.current.revision,
      );

      final v1 = Map<String, dynamic>.from(jsonDecode(jsonEncode(_videoTracks(w).first)) as Map);
      final v1Id = const Uuid().v7();
      v1['id'] = v1Id;
      v1['items'] = <dynamic>[];
      v1['order'] = 1;
      v1['name'] = 'Video 2';
      w.edit(AddTrack(v1), expectedRevision: w.current.revision);
      w.edit(
        PasteClips(redPayload, at: Q.of(0), targetTrackMap: {v0Id: v1Id}),
        expectedRevision: w.current.revision,
      );
      final upperRedId = _trackClipIds(_videoTracks(w).singleWhere((t) => t['id'] == v1Id)).single;
      w.edit(
        SetClipTransform(upperRedId, {...identityTransform2d, 'scaleX': 0.5, 'scaleY': 0.5}),
        expectedRevision: w.current.revision,
      );

      final pre = await _preview(w, 15);
      final exp = (await _exportCaptures(w, root, 's7-out', [15]))[15]!;
      expect(_bytesEqual(pre, exp), isTrue);
      final center = _rgbaAt(pre, 128, 64, 36);
      final corner = _rgbaAt(pre, 128, 4, 4);
      expect(center[0], greaterThan(180));
      expect(corner[1] + corner[2], greaterThan(140));
    });

    test('S8: program audio PCM is unchanged on real encodeS1 export with upper-track dissolve', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g17-s8-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red', withTone: true);
      final blue = await _colorClip(root, 'blue', 'blue');
      final green = await _colorClip(root, 'green', 'green');

      final w = _open(root, lib, 'g17-s8');
      addTearDown(w.close);
      w.openDemo();
      for (final f in [red, blue, green]) {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      }

      final built = _setupTwoTrackUpperDissolve(w, withDissolve: false);
      final basePcm = await captureExportProgramPcm(() async {
        await w.exportVideo(
          File('${root.path}/s8-base.mp4'),
          captureFrames: const [15],
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        );
      });

      w.edit(
        SetDissolve(
          built.upperLeftId,
          built.upperRightId,
          Q(BigInt.one, BigInt.from(6)),
          Q(BigInt.one, BigInt.from(6)),
        ),
        expectedRevision: w.current.revision,
      );
      late Map<String, dynamic> receipt;
      final dissolvePcm = await captureExportProgramPcm(() async {
        receipt = await w.exportVideo(
          File('${root.path}/s8-dissolve.mp4'),
          captureFrames: const [15],
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        );
      });

      expect(receipt['audioSamples'], greaterThan(0));
      expect(dissolvePcm.length, basePcm.length);
      expect(_bytesEqual(dissolvePcm, basePcm), isTrue);
    });
  });
}
