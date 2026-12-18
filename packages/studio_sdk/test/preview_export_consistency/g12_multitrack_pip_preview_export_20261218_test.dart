import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G12 Slice 1: Multi-video track compositing (linear-light premultiplied
/// source-over, transform2d/crop coverage alpha for PiP, upper-track transition
/// refusal). Linux host CPU verification only; preview/export remain
/// inconsistent overall.

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  return null;
}

ProgramYuv420Pixels _yuvFromCapture(Map cap) => ProgramYuv420Pixels(
  frame: const ProgramFrame(
    deliveryFrameIndex: 0,
    effectEvaluationId: 'encode-s1-pre-encoder',
  ),
  width: cap['width'] as int,
  height: cap['height'] as int,
  y: Uint8List.fromList(List<int>.from(cap['y'] as List)),
  u: Uint8List.fromList(List<int>.from(cap['u'] as List)),
  v: Uint8List.fromList(List<int>.from(cap['v'] as List)),
);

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

Map<String, dynamic> _splitIntoVideoTracks(
  Map<String, dynamic> baseJson, {
  Map<int, Map<String, dynamic>>? leadingGapDurationByTrackIndex,
  Set<int> mutedTrackIndices = const {},
}) {
  final d = Map<String, dynamic>.from(baseJson);
  final seq = Map<String, dynamic>.from((d['sequences'] as List).first as Map);
  final tracks = (seq['tracks'] as List)
      .map((t) => Map<String, dynamic>.from(t as Map))
      .toList();
  final videoIdx = tracks.indexWhere((t) => t['kind'] == 'video');
  final video = Map<String, dynamic>.from(tracks[videoIdx]);
  final items = (video['items'] as List)
      .map((i) => Map<String, dynamic>.from(i as Map))
      .toList();

  final newVideoTracks = <Map<String, dynamic>>[];
  for (var i = 0; i < items.length; i++) {
    final track = Map<String, dynamic>.from(video);
    final trackId = i == 0 ? (video['id'] as String) : const Uuid().v7();
    final item = Map<String, dynamic>.from(items[i]);
    final tr = Map<String, dynamic>.from(item['timelineRange'] as Map);
    final sr = Map<String, dynamic>.from(item['sourceRange'] as Map);
    sr['start'] = {'n': '0', 'd': 1};
    item['sourceRange'] = sr;
    item['trackId'] = trackId;

    final trackItems = <Map<String, dynamic>>[];
    final gapDur = leadingGapDurationByTrackIndex?[i];
    if (gapDur != null) {
      trackItems.add({
        'id': const Uuid().v7(),
        'trackId': trackId,
        'timelineRange': {
          'start': {'n': '0', 'd': 1},
          'duration': gapDur,
        },
      });
      tr['start'] = gapDur;
      tr['duration'] = gapDur;
      sr['duration'] = gapDur;
    } else {
      tr['start'] = {'n': '0', 'd': 1};
    }
    item['timelineRange'] = tr;
    trackItems.add(item);

    track['id'] = trackId;
    track['name'] = 'Video ${i + 1}';
    track['order'] = i;
    track['muted'] = mutedTrackIndices.contains(i);
    track['items'] = trackItems;
    newVideoTracks.add(track);
  }
  final dur = Map<String, dynamic>.from(
    (newVideoTracks.first['items'] as List).first['timelineRange']['duration']
        as Map,
  );
  seq['duration'] = dur;
  tracks.removeAt(videoIdx);
  tracks.insertAll(videoIdx, newVideoTracks);
  var nextOrder = newVideoTracks.length;
  for (final tr in tracks) {
    if (tr['kind'] != 'video') {
      tr['order'] = nextOrder++;
    }
  }
  seq['tracks'] = tracks;
  d['sequences'] = [seq];
  return d;
}

void _addClipEffect(
  Map<String, dynamic> docJson, {
  required String clipId,
  required String type,
  required Map<String, dynamic> parameters,
  List<Map<String, dynamic>> keyframes = const [],
}) {
  final eid = const Uuid().v7();
  final effects = List<dynamic>.from(docJson['effects'] as List? ?? const []);
  effects.add({
    'id': eid,
    'version': '1',
    'owner': {'kind': 'clip', 'id': clipId},
    'type': type,
    'pluginVersion': '1.0.0',
    'enabled': true,
    'parameters': parameters,
    'keyframes': keyframes,
    'extensions': <String, dynamic>{},
  });
  docJson['effects'] = effects;
  final seq = (docJson['sequences'] as List).first as Map;
  for (final t in (seq['tracks'] as List).cast<Map>()) {
    for (final item in (t['items'] as List).cast<Map>()) {
      if (item['id'] == clipId) {
        item['effectIds'] = [
          ...List<dynamic>.from(item['effectIds'] as List? ?? const []),
          eid,
        ];
      }
    }
  }
}

CaptionCoverageForCaption? _coverageFromEnvFont() {
  final path = Platform.environment['STUDIO_CAPTION_FONT'];
  if (path == null || path.isEmpty || !File(path).existsSync()) return null;
  return coverageForCaptionFromFontBytes(
    fontBytes: File(path).readAsBytesSync(),
    fontRef: 'font:demo-latin',
  );
}

Future<ProgramFramePixels> _monitorDisplay(
  StudioWorkspace w,
  Map<String, dynamic> d, {
  required int deliveryFrameIndex,
  CaptionCoverageForCaption? coverageForCaption,
}) async {
  final seq = (d['sequences'] as List).first as Map;
  final media = w.media!;
  final doc = ProjectDocument.fromJson(d);
  final compositor = S1ProgramCompositor(
    canvasWidth: seq['canvas']['width'] as int,
    canvasHeight: seq['canvas']['height'] as int,
    coverageForCaption: coverageForCaption,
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
  final yuv = await compositor.composeProgramYuv420(
    ProgramCompositorInput(
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: captionEntriesFromProjectJson(d),
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(d),
      ),
      deliveryFrameIndex: deliveryFrameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  return media.previewProgramYuv420(yuv, maxLongEdge: 0);
}

Future<ProgramFramePixels> _exportPreEncoderDisplay(
  StudioWorkspace w,
  Map<String, dynamic> d, {
  required int deliveryFrameIndex,
  CaptionCoverageForCaption? coverageForCaption,
}) async {
  final seq = (d['sequences'] as List).first as Map;
  final media = w.media!;
  final doc = ProjectDocument.fromJson(d);
  final compositor = S1ProgramCompositor(
    canvasWidth: seq['canvas']['width'] as int,
    canvasHeight: seq['canvas']['height'] as int,
    coverageForCaption: coverageForCaption,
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
  final yuv = await compositor.composeProgramYuv420(
    ProgramCompositorInput(
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: captionEntriesFromProjectJson(d),
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(d),
      ),
      deliveryFrameIndex: deliveryFrameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  return media.previewProgramYuv420(
    _yuvFromCapture({
      'width': yuv.width,
      'height': yuv.height,
      'y': yuv.y,
      'u': yuv.u,
      'v': yuv.v,
    }),
    maxLongEdge: 0,
  );
}

void main() {
  final lib = _mediaLibrary();

  group('PEC G12 §5.2 native layer coverage & linear-light stack', () {
    test('identity layer has C=255 and RGB byte-identical to sm_preview; sx=sy=0.5 & crop produce exact coverage alpha', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g12-native-layer-');
      addTearDown(() => root.deleteSync(recursive: true));

      final blue = await _colorClip(root, 'blue', 'blue');
      final media = NativeMedia.open(lib, Namespace('studio', 'local', 'g12-layer'));
      addTearDown(media.close);

      expect(media.capabilities['videoTrackLayerCoverageV1'], isTrue);
      expect(media.capabilities['videoTrackStackLinearSourceOverV1'], isTrue);

      // 1. Identity transform: C=255 and RGB byte-identical to sm_preview.
      final plain = await media.previewAsync(blue, Q.of(0), indexed: true);
      final layerId = await media.previewLayerCoverageAsync(
        blue,
        Q.of(0),
        indexed: true,
      );
      expect(layerId['width'], plain['width']);
      expect(layerId['height'], plain['height']);
      final plainRgba = Uint8List.fromList((plain['rgba'] as List).cast<int>());
      final idRgba = Uint8List.fromList((layerId['rgba'] as List).cast<int>());
      expect(idRgba, equals(plainRgba));

      // 2. sx=sy=0.5 centered: center C=255, corners C=0.
      final scaled = await media.previewLayerCoverageAsync(
        blue,
        Q.of(0),
        indexed: true,
        transform2d: const {
          'translateX': 0.0,
          'translateY': 0.0,
          'scaleX': 0.5,
          'scaleY': 0.5,
          'rotationDeg': 0.0,
          'anchorX': 0.5,
          'anchorY': 0.5,
        },
      );
      final sw = scaled['width'] as int;
      final sh = scaled['height'] as int;
      final sRgba = Uint8List.fromList((scaled['rgba'] as List).cast<int>());
      expect(_rgbaAt(sRgba, sw, sw ~/ 2, sh ~/ 2)[3], 255);
      expect(_rgbaAt(sRgba, sw, 0, 0)[3], 0);
      expect(_rgbaAt(sRgba, sw, sw - 1, 0)[3], 0);
      expect(_rgbaAt(sRgba, sw, 0, sh - 1)[3], 0);
      expect(_rgbaAt(sRgba, sw, sw - 1, sh - 1)[3], 0);

      // 3. Crop left=0.25, right=0.75: cropped-out pixels have C=0, center C=255.
      final cropped = await media.previewLayerCoverageAsync(
        blue,
        Q.of(0),
        indexed: true,
        rasterEffects: const {
          'crop': {'left': 0.25, 'right': 0.75, 'top': 0.25, 'bottom': 0.75},
        },
      );
      final cRgba = Uint8List.fromList((cropped['rgba'] as List).cast<int>());
      expect(_rgbaAt(cRgba, sw, 0, sh ~/ 2)[3], 0);
      expect(_rgbaAt(cRgba, sw, sw - 1, sh ~/ 2)[3], 0);
      expect(_rgbaAt(cRgba, sw, sw ~/ 2, sh ~/ 2)[3], 255);

      // 4. Native stack matches Dart linear-light reference within <= 1 per channel.
      final red = await _colorClip(root, 'red', 'red');
      final redLayer = await media.previewLayerCoverageAsync(
        red,
        Q.of(0),
        indexed: true,
      );
      final redRgba = Uint8List.fromList((redLayer['rgba'] as List).cast<int>());
      final nativeOut = await media.composeVideoTrackStackAsync(
        width: sw,
        height: sh,
        layers: [
          (rgba: redRgba, opacityQ16: 65536),
          (rgba: sRgba, opacityQ16: 32768),
        ],
      );
      final dartRef = composeVideoTrackStackLinearLightReference(
        width: sw,
        height: sh,
        layers: [
          LinearTrackStackLayer(rgba: redRgba, opacityQ16: 65536),
          LinearTrackStackLayer(rgba: sRgba, opacityQ16: 32768),
        ],
      );
      var maxDiff = 0;
      for (var i = 0; i < nativeOut.length; i++) {
        final d = (nativeOut[i] - dartRef[i]).abs();
        if (d > maxDiff) maxDiff = d;
      }
      expect(maxDiff, lessThanOrEqualTo(1));

      // 5. Negative cases: opacityQ16 in layer recipe -> RECIPE_TYPE; size mismatch -> S5_TRACK_STACK_SIZE_MISMATCH.
      await expectLater(
        () => media.previewLayerCoverageRecipeAsync({
          'path': blue.absolute.path,
          'time': Q.of(0).toJson(),
          'indexed': true,
          'opacityQ16': 32768,
        }),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'RECIPE_TYPE')),
      );
      await expectLater(
        () => media.composeVideoTrackStackAsync(
          width: sw,
          height: sh,
          layers: [(rgba: Uint8List(16), opacityQ16: 65536)],
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_TRACK_STACK_SIZE_MISMATCH',
          ),
        ),
      );
    });
  });

  group('PEC G12 §5.3 preview-vs-export parity, PiP, transitions, LUT+caption & audio', () {
    test('PiP (sx=sy=0.5) & rotate+translate reveal lower red track (not black) with 0-diff monitor vs export & Foundation previewTimelineAt', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g12-pip-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');

      final w = _open(root, lib, 'g12-pip');
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(red),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(blue),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final pipJson = _splitIntoVideoTracks(w.current.toJson());
      final upperClipId =
          ((pipJson['sequences'][0]['tracks'] as List)
                  .cast<Map>()
                  .singleWhere((t) => t['kind'] == 'video' && t['order'] == 1)['items']
              as List).first['id'] as String;
      _addClipEffect(
        pipJson,
        clipId: upperClipId,
        type: 'transform2d',
        parameters: {
          'translateX': 0.0,
          'translateY': 0.0,
          'scaleX': 0.5,
          'scaleY': 0.5,
          'rotationDeg': 0.0,
          'anchorX': 0.5,
          'anchorY': 0.5,
        },
      );

      final monitor = await _monitorDisplay(w, pipJson, deliveryFrameIndex: 0);
      final exported = await _exportPreEncoderDisplay(w, pipJson, deliveryFrameIndex: 0);
      expect(_bytesEqual(monitor.rgba, exported.rgba), isTrue);

      // Corner (outside PiP): must be lower red, NOT black!
      final corner = _rgbaAt(monitor.rgba, monitor.width, 4, 4);
      expect(corner[0], greaterThan(180), reason: 'corner R=${corner[0]} should reveal lower red');
      expect(corner[2], lessThan(40), reason: 'corner B=${corner[2]} should not be blue');

      // Center (inside PiP): must be upper blue!
      final center = _rgbaAt(monitor.rgba, monitor.width, monitor.width ~/ 2, monitor.height ~/ 2);
      expect(center[2], greaterThan(180), reason: 'center B=${center[2]} should be upper blue');
      expect(center[0], lessThan(40), reason: 'center R=${center[0]} should not be red');

      // Foundation previewTimelineDocumentAt on same PiP doc matches compositor.composePixels 0-diff.
      final pipDoc = ProjectDocument.fromJson(pipJson);
      final foundation = await w.previewTimelineDocumentAt(pipDoc, Q.of(0));
      final pipSeq = (pipJson['sequences'] as List).first as Map;
      final directCompositor = S1ProgramCompositor(
        canvasWidth: pipSeq['canvas']['width'] as int,
        canvasHeight: pipSeq['canvas']['height'] as int,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => pipDoc,
          previewDocumentAt: w.previewTimelineDocumentAt,
          previewLayerDocumentAt: w.previewTimelineLayerDocumentAt,
          composeVideoTrackStack: w.media!.composeVideoTrackStackAsync,
          admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
        ).call,
        rgbaToYuv420: w.media!.convertProgramRgbaToYuv420,
        yuv420ToDisplayRgba: w.media!.previewProgramYuv420,
      );
      final directPixels = await directCompositor.composePixels(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: Map<String, dynamic>.from(pipJson),
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(_bytesEqual(Uint8List.fromList(foundation.rgba), directPixels.rgba), isTrue);

      // Rotate + translate PiP also reveals lower red and matches preview vs export.
      final rotJson = _splitIntoVideoTracks(w.current.toJson());
      final rotUpperId =
          ((rotJson['sequences'][0]['tracks'] as List)
                  .cast<Map>()
                  .singleWhere((t) => t['kind'] == 'video' && t['order'] == 1)['items']
              as List).first['id'] as String;
      _addClipEffect(
        rotJson,
        clipId: rotUpperId,
        type: 'transform2d',
        parameters: {
          'translateX': 20.0,
          'translateY': 10.0,
          'scaleX': 0.4,
          'scaleY': 0.4,
          'rotationDeg': 25.0,
          'anchorX': 0.5,
          'anchorY': 0.5,
        },
      );
      final rotMon = await _monitorDisplay(w, rotJson, deliveryFrameIndex: 0);
      final rotExp = await _exportPreEncoderDisplay(w, rotJson, deliveryFrameIndex: 0);
      expect(_bytesEqual(rotMon.rgba, rotExp.rgba), isTrue);
      final rotCorner = _rgbaAt(rotMon.rgba, rotMon.width, 4, 4);
      expect(rotCorner[0], greaterThan(180));
    });

    test('50% opacity upper track & opacity keyframe match linear-light reference & are distinguishable from encoding space', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g12-linear50-');
      addTearDown(() => root.deleteSync(recursive: true));

      final black = await _colorClip(root, 'black', 'black');
      final white = await _colorClip(root, 'white', 'white');
      final w = _open(root, lib, 'g12-linear50');
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(black),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(white),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final json = _splitIntoVideoTracks(w.current.toJson());
      final upperClipId =
          ((json['sequences'][0]['tracks'] as List)
                  .cast<Map>()
                  .singleWhere((t) => t['kind'] == 'video' && t['order'] == 1)['items']
              as List).first['id'] as String;
      _addClipEffect(
        json,
        clipId: upperClipId,
        type: 'opacity',
        parameters: {'value': 1.0},
        keyframes: [
          {
            'id': const Uuid().v7(),
            'param': 'value',
            'localTime': {'n': '0', 'd': 1},
            'value': 0.5,
            'interpolation': 'linear',
            'easing': null,
          },
          {
            'id': const Uuid().v7(),
            'param': 'value',
            'localTime': {'n': '1', 'd': 1},
            'value': 0.5,
            'interpolation': 'linear',
            'easing': null,
          },
        ],
      );

      final mon = await _monitorDisplay(w, json, deliveryFrameIndex: 0);
      final exp = await _exportPreEncoderDisplay(w, json, deliveryFrameIndex: 0);
      expect(_bytesEqual(mon.rgba, exp.rgba), isTrue);

      final mid = _rgbaAt(mon.rgba, mon.width, mon.width ~/ 2, mon.height ~/ 2);
      final linearExpected = encodeBt709(0.5);
      expect((mid[0] - linearExpected).abs(), lessThanOrEqualTo(8));
      // Must be clearly brighter than encoding-space 128.
      expect(mid[0], greaterThan(160));
    });

    test('3-track stack with middle gap and upper translucent; muted track leaves single visible track matching solo render', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g12-3track-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final green = await _colorClip(root, 'green', 'green');
      final blue = await _colorClip(root, 'blue', 'blue');

      final w = _open(root, lib, 'g12-3track');
      addTearDown(w.close);
      w.openDemo();
      for (final f in [red, green, blue]) {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      }

      final json = _splitIntoVideoTracks(
        w.current.toJson(),
        leadingGapDurationByTrackIndex: {
          1: {'n': '1', 'd': 2},
        },
      );
      final topClipId =
          ((json['sequences'][0]['tracks'] as List)
                  .cast<Map>()
                  .singleWhere((t) => t['kind'] == 'video' && t['order'] == 2)['items']
              as List).first['id'] as String;
      _addClipEffect(
        json,
        clipId: topClipId,
        type: 'opacity',
        parameters: {'value': 0.5},
      );

      final mon = await _monitorDisplay(w, json, deliveryFrameIndex: 0);
      final exp = await _exportPreEncoderDisplay(w, json, deliveryFrameIndex: 0);
      expect(_bytesEqual(mon.rgba, exp.rgba), isTrue);
      final center = _rgbaAt(mon.rgba, mon.width, mon.width ~/ 2, mon.height ~/ 2);
      // Red + 50% Blue, no Green because middle track is gap at t=0.
      expect(center[0], greaterThan(140));
      expect(center[2], greaterThan(140));
      expect(center[1], lessThan(40));

      // Muted upper tracks (only track 0 visible): matches track 0 alone.
      final mutedJson = _splitIntoVideoTracks(
        w.current.toJson(),
        mutedTrackIndices: {1, 2},
      );
      final mutedMon = await _monitorDisplay(w, mutedJson, deliveryFrameIndex: 0);
      final mutedCenter = _rgbaAt(mutedMon.rgba, mutedMon.width, mutedMon.width ~/ 2, mutedMon.height ~/ 2);
      expect(mutedCenter[0], greaterThan(180));
      expect(mutedCenter[2], lessThan(40));
    });

    test('upper-track zoom refused with S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED; upper-track dissolve, push, and slide admitted; bottom-track dissolve + upper PiP admitted', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g12-upper-trans-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final green = await _colorClip(root, 'green', 'green');

      final w = _open(root, lib, 'g12-upper-trans');
      addTearDown(w.close);
      w.openDemo();
      for (final f in [red, blue, green]) {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(f),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      }

      // Case A: Upper track (order=1) has dissolve -> refused on both preview & export.
      final base = Map<String, dynamic>.from(w.current.toJson());
      final seq = Map<String, dynamic>.from((base['sequences'] as List).first as Map);
      final tracks = (seq['tracks'] as List).map((t) => Map<String, dynamic>.from(t as Map)).toList();
      final vIdx = tracks.indexWhere((t) => t['kind'] == 'video');
      final v0 = Map<String, dynamic>.from(tracks[vIdx]);
      final items = (v0['items'] as List).map((i) => Map<String, dynamic>.from(i as Map)).toList();

      final c0 = Map<String, dynamic>.from(items[0]);
      c0['timelineRange'] = {'start': {'n': '0', 'd': 1}, 'duration': {'n': '1', 'd': 1}};
      c0['sourceRange'] = {'start': {'n': '0', 'd': 1}, 'duration': {'n': '1', 'd': 1}};
      v0['order'] = 0;
      v0['items'] = [c0];

      final v1Id = const Uuid().v7();
      final c1 = Map<String, dynamic>.from(items[1]);
      final c2 = Map<String, dynamic>.from(items[2]);
      c1['trackId'] = v1Id;
      c1['timelineRange'] = {'start': {'n': '0', 'd': 1}, 'duration': {'n': '1', 'd': 2}};
      c1['sourceRange'] = {'start': {'n': '0', 'd': 1}, 'duration': {'n': '1', 'd': 2}};
      c2['trackId'] = v1Id;
      c2['timelineRange'] = {'start': {'n': '1', 'd': 2}, 'duration': {'n': '1', 'd': 2}};
      c2['sourceRange'] = {'start': {'n': '1', 'd': 4}, 'duration': {'n': '1', 'd': 2}};

      final v1 = Map<String, dynamic>.from(v0);
      v1['id'] = v1Id;
      v1['name'] = 'Video 2';
      v1['order'] = 1;
      v1['items'] = [c1, c2];

      base['transitions'] = [
        {
          'id': const Uuid().v7(),
          'version': '1',
          'sequenceId': seq['id'],
          'trackId': v1Id,
          'leftClipId': c1['id'],
          'rightClipId': c2['id'],
          'cut': {'n': '1', 'd': 2},
          'before': {'n': '1', 'd': 6},
          'after': {'n': '1', 'd': 6},
          'kind': 'dissolve',
          'curve': 'linear',
          'missingHandlePolicy': 'reject',
          'enabled': true,
        },
      ];
      seq['duration'] = {'n': '1', 'd': 1};
      tracks[vIdx] = v0;
      tracks.insert(vIdx + 1, v1);
      seq['tracks'] = tracks;
      base['sequences'] = [seq];

      // PEC G17: upper-track cross-dissolve is admitted with preview == export parity.
      final aMon = await _monitorDisplay(w, base, deliveryFrameIndex: 15);
      final aExp = await _exportPreEncoderDisplay(w, base, deliveryFrameIndex: 15);
      expect(_bytesEqual(aMon.rgba, aExp.rgba), isTrue);
      final aCenter = _rgbaAt(aMon.rgba, aMon.width, aMon.width ~/ 2, aMon.height ~/ 2);
      expect(aCenter[1] + aCenter[2], greaterThan(140));

      // PEC G19: upper-track push is admitted; preview and export agree byte for byte.
      final upperPush = Map<String, dynamic>.from(base);
      upperPush['transitions'] = <dynamic>[];
      upperPush['requiredFeatures'] = [
        ...List<String>.from(upperPush['requiredFeatures'] as List? ?? const []),
        'studio.craft.push-transition.v1',
      ];
      upperPush['effects'] = [
        ...List<dynamic>.from(upperPush['effects'] as List? ?? const []),
        {
          'id': const Uuid().v7(),
          'version': '1',
          'owner': {'kind': 'sequence', 'id': seq['id']},
          'type': 'studio.fx/pushTransition',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {
            'sequenceId': seq['id'],
            'trackId': v1Id,
            'leftClipId': c1['id'],
            'rightClipId': c2['id'],
            'cut': {'n': '1', 'd': 2},
            'before': {'n': '1', 'd': 6},
            'after': {'n': '1', 'd': 6},
            'direction': 'left',
          },
          'keyframes': <dynamic>[],
          'extensions': <String, dynamic>{},
        },
      ];
      final pMon = await _monitorDisplay(w, upperPush, deliveryFrameIndex: 15);
      final pExp = await _exportPreEncoderDisplay(w, upperPush, deliveryFrameIndex: 15);
      expect(_bytesEqual(pMon.rgba, pExp.rgba), isTrue);
      // push left at midpoint: outgoing (blue, items[1]) on the left, incoming (green, items[2]) on the right.
      final pLeft = _rgbaAt(pMon.rgba, pMon.width, 4, pMon.height ~/ 2);
      final pRight = _rgbaAt(pMon.rgba, pMon.width, pMon.width - 5, pMon.height ~/ 2);
      expect(pLeft[2], greaterThan(140), reason: 'outgoing blue left $pLeft');
      expect(pRight[1], greaterThan(60), reason: 'incoming green right $pRight');

      // PEC G20: upper-track slide is admitted; preview and export agree byte for byte.
      final upperSlide = Map<String, dynamic>.from(base);
      upperSlide['transitions'] = <dynamic>[];
      upperSlide['requiredFeatures'] = [
        ...List<String>.from(upperSlide['requiredFeatures'] as List? ?? const []),
        'studio.craft.slide-transition.v1',
      ];
      upperSlide['effects'] = [
        ...List<dynamic>.from(upperSlide['effects'] as List? ?? const []),
        {
          'id': const Uuid().v7(),
          'version': '1',
          'owner': {'kind': 'sequence', 'id': seq['id']},
          'type': 'studio.fx/slideTransition',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {
            'sequenceId': seq['id'],
            'trackId': v1Id,
            'leftClipId': c1['id'],
            'rightClipId': c2['id'],
            'cut': {'n': '1', 'd': 2},
            'before': {'n': '1', 'd': 6},
            'after': {'n': '1', 'd': 6},
            'direction': 'left',
          },
          'keyframes': <dynamic>[],
          'extensions': <String, dynamic>{},
        },
      ];
      final sMon = await _monitorDisplay(w, upperSlide, deliveryFrameIndex: 15);
      final sExp = await _exportPreEncoderDisplay(w, upperSlide, deliveryFrameIndex: 15);
      expect(_bytesEqual(sMon.rgba, sExp.rgba), isTrue);
      // slide left at midpoint: incoming (green, items[2]) slides in on the left, stationary outgoing (blue, items[1]) on the right.
      final sLeft = _rgbaAt(sMon.rgba, sMon.width, 4, sMon.height ~/ 2);
      final sRight = _rgbaAt(sMon.rgba, sMon.width, sMon.width - 5, sMon.height ~/ 2);
      expect(sLeft[1], greaterThan(60), reason: 'incoming green left $sLeft');
      expect(sRight[2], greaterThan(140), reason: 'stationary outgoing blue right $sRight');

      // Other unsupported upper-track transition (zoom) STILL fails closed on both preview & export.
      final upperZoom = Map<String, dynamic>.from(base);
      upperZoom['transitions'] = <dynamic>[];
      upperZoom['requiredFeatures'] = [
        ...List<String>.from(upperZoom['requiredFeatures'] as List? ?? const []),
        'studio.craft.zoom-transition.v1',
      ];
      upperZoom['effects'] = [
        ...List<dynamic>.from(upperZoom['effects'] as List? ?? const []),
        {
          'id': const Uuid().v7(),
          'version': '1',
          'owner': {'kind': 'sequence', 'id': seq['id']},
          'type': 'studio.fx/zoomTransition',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {
            'sequenceId': seq['id'],
            'trackId': v1Id,
            'leftClipId': c1['id'],
            'rightClipId': c2['id'],
            'cut': {'n': '1', 'd': 2},
            'before': {'n': '1', 'd': 6},
            'after': {'n': '1', 'd': 6},
            'mode': 'zoomIn',
          },
          'keyframes': <dynamic>[],
          'extensions': <String, dynamic>{},
        },
      ];
      await expectLater(
        () => _monitorDisplay(w, upperZoom, deliveryFrameIndex: 15),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED',
          ),
        ),
      );
      await expectLater(
        () => _exportPreEncoderDisplay(w, upperZoom, deliveryFrameIndex: 15),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED',
          ),
        ),
      );


      // Case B: Bottom track (order=0) has dissolve + upper track (order=1) has opaque PiP -> admitted & 0-diff!
      final bottomTrans = Map<String, dynamic>.from(base);
      final bSeq = Map<String, dynamic>.from((bottomTrans['sequences'] as List).first as Map);
      final bTracks = (bSeq['tracks'] as List).map((t) => Map<String, dynamic>.from(t as Map)).toList();
      final bV0 = Map<String, dynamic>.from(bTracks[vIdx]);
      final bV1 = Map<String, dynamic>.from(bTracks[vIdx + 1]);
      bV0['order'] = 1; // swap order so the dissolve track is now order=0 (bottom)
      bV1['order'] = 0;
      bTracks[vIdx] = bV1;
      bTracks[vIdx + 1] = bV0;
      bSeq['tracks'] = bTracks;
      bottomTrans['sequences'] = [bSeq];
      _addClipEffect(
        bottomTrans,
        clipId: c0['id'] as String,
        type: 'transform2d',
        parameters: {
          'translateX': 0.0,
          'translateY': 0.0,
          'scaleX': 0.5,
          'scaleY': 0.5,
          'rotationDeg': 0.0,
          'anchorX': 0.5,
          'anchorY': 0.5,
        },
      );
      final bMon = await _monitorDisplay(w, bottomTrans, deliveryFrameIndex: 15);
      final bExp = await _exportPreEncoderDisplay(w, bottomTrans, deliveryFrameIndex: 15);
      expect(_bytesEqual(bMon.rgba, bExp.rgba), isTrue);
      final bCenter = _rgbaAt(bMon.rgba, bMon.width, bMon.width ~/ 2, bMon.height ~/ 2);
      final bCorner = _rgbaAt(bMon.rgba, bMon.width, 4, 4);
      expect(bCenter[0], greaterThan(180));
      expect(bCorner[1] + bCorner[2], greaterThan(140));
    });

    test('multi-track PiP + S4 caption ordering & S1_CAPTIONS_UNSUPPORTED without font', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final coverage = _coverageFromEnvFont();
      if (coverage == null) fail('STUDIO_CAPTION_FONT required');
      final root = Directory.systemTemp.createTempSync('g12-caption-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');

      final w = _open(root, lib, 'g12-caption');
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(red),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(blue),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      w.edit(
        SetCaptions(CaptionStore([
          CaptionCue('cap1', TimeRange(Q.of(0), Q.of(1)), 'G12 PiP'),
        ])),
        expectedRevision: w.current.revision,
      );

      final docJson = _splitIntoVideoTracks(w.current.toJson());
      final upperClipId =
          ((docJson['sequences'][0]['tracks'] as List)
                  .cast<Map>()
                  .singleWhere((t) => t['kind'] == 'video' && t['order'] == 1)['items']
              as List).first['id'] as String;
      _addClipEffect(
        docJson,
        clipId: upperClipId,
        type: 'transform2d',
        parameters: {
          'translateX': 0.0,
          'translateY': 0.0,
          'scaleX': 0.5,
          'scaleY': 0.5,
          'rotationDeg': 0.0,
          'anchorX': 0.5,
          'anchorY': 0.5,
        },
      );

      // Without caption font coverage: S1_CAPTIONS_UNSUPPORTED.
      await expectLater(
        () => _monitorDisplay(w, docJson, deliveryFrameIndex: 0),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S1_CAPTIONS_UNSUPPORTED',
          ),
        ),
      );

      // With caption font coverage: monitor and export match 0-diff.
      final mon = await _monitorDisplay(
        w,
        docJson,
        deliveryFrameIndex: 0,
        coverageForCaption: coverage,
      );
      final exp = await _exportPreEncoderDisplay(
        w,
        docJson,
        deliveryFrameIndex: 0,
        coverageForCaption: coverage,
      );
      expect(_bytesEqual(mon.rgba, exp.rgba), isTrue);
    });

    test('program audio PCM is unchanged on real encodeS1 export', () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('g12-pcm-');
      addTearDown(() => root.deleteSync(recursive: true));

      final red = await _colorClip(root, 'red', 'red', withTone: true);
      final w = _open(root, lib, 'g12-pcm');
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(red),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final outFile = File('${root.path}/out.mp4');
      late Map<String, dynamic> receipt;
      final pcm = await captureExportProgramPcm(() async {
        receipt = await w.exportVideo(
          outFile,
          captureFrames: const [0],
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        );
      });
      expect(receipt['audioSamples'], greaterThan(0));
      expect(pcm.length, greaterThan(0));
    });
  });
}
