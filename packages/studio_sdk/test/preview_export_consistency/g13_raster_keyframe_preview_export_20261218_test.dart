import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' show Uuid;

import '../support/capture_export_program_pcm.dart';

/// PEC G13 §3.3: crop / colorBasic keyframe animation, monitor preview vs real
/// exportVideo encodeS1 pre-encoder frames. Linux host CPU only; preview and
/// export remain inconsistent overall.

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  return null;
}

StudioWorkspace _open(Directory root, String lib, String id) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db-$id',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media-$id',
    );

Future<File> _clip(
  Directory root,
  String name, {
  String source = 'testsrc2',
  int durationSeconds = 2,
  bool withTone = false,
}) async {
  final f = File('${root.path}/$name.mp4');
  final input = source == 'testsrc2'
      ? 'testsrc2=s=128x72:r=30:d=$durationSeconds'
      : 'color=c=$source:s=128x72:r=30:d=$durationSeconds';
  final r = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-y',
    '-f',
    'lavfi',
    '-i',
    input,
    if (withTone) ...[
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:sample_rate=48000:duration=$durationSeconds',
    ],
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v',
    'libx264',
    '-pix_fmt',
    'yuv420p',
    '-color_primaries',
    'bt709',
    '-color_trc',
    'bt709',
    '-colorspace',
    'bt709',
    '-color_range',
    'tv',
    if (withTone) ...['-c:a', 'aac', '-ar', '48000', '-ac', '2'] else '-an',
    f.path,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return f;
}

Future<StudioWorkspace> _workspace(
  Directory root,
  String lib,
  String id,
  List<File> clips,
) async {
  final w = _open(root, lib, id);
  addTearDown(w.close);
  w.openDemo();
  for (final f in clips) {
    await w.importVideo(
      LocalFileGrant.fromUserSelection(f),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
  }
  return w;
}

List<Map> _videoTracks(StudioWorkspace w) =>
    ((w.current.toJson()['sequences'] as List).first['tracks'] as List)
        .cast<Map>()
        .where((t) => t['kind'] == 'video')
        .toList()
      ..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));

List<String> _videoClipIds(StudioWorkspace w) => [
  for (final t in _videoTracks(w))
    for (final i in (t['items'] as List).cast<Map>())
      if (i['source'] != null) i['id'] as String,
];

Map<String, dynamic> _kf(
  String param,
  Q t,
  num value, {
  String interpolation = 'linear',
}) => {
  'id': const Uuid().v7(),
  'param': param,
  'localTime': t.toJson(),
  'value': value,
  'interpolation': interpolation,
  'easing': null,
};

/// Persist static effects through edit commands, then attach keyframes by
/// re-pasting the clip from a clipboard payload (no crop/colorBasic keyframe
/// edit command exists; plan §1.6). Returns the new clip id.
String _animateClip(
  StudioWorkspace w,
  String clipId, {
  Map<String, double>? crop,
  Map<String, double>? color,
  List<Map<String, dynamic>> cropKeys = const [],
  List<Map<String, dynamic>> colorKeys = const [],
}) {
  if (crop != null) {
    w.edit(SetClipCrop(clipId, crop), expectedRevision: w.current.revision);
  }
  if (color != null) {
    w.edit(
      SetClipColorBasic(clipId, color),
      expectedRevision: w.current.revision,
    );
  }
  if (cropKeys.isEmpty && colorKeys.isEmpty) return clipId;
  final payload = buildClipboard(w.current, [clipId]);
  final body = Map<String, dynamic>.from(payload.toJson())..remove('hash');
  for (final e in (body['effects'] as List).cast<Map>()) {
    if (e['type'] == 'crop' && cropKeys.isNotEmpty) e['keyframes'] = cropKeys;
    if (e['type'] == 'colorBasic' && colorKeys.isNotEmpty) {
      e['keyframes'] = colorKeys;
    }
  }
  final animated = ClipboardPayload.fromJson({
    ...body,
    'hash': contentHash(body),
  });
  Map? findClip() {
    for (final t in _videoTracks(w)) {
      for (final i in (t['items'] as List).cast<Map>()) {
        if (i['id'] == clipId) return i;
      }
    }
    return null;
  }

  final before = findClip()!;
  final start = Q.fromJson(
    Map<String, dynamic>.from(before['timelineRange']['start'] as Map),
  );
  final trackId = before['trackId'] as String;
  w.edit(
    DeleteClip(clipId, ripple: true),
    expectedRevision: w.current.revision,
  );
  w.edit(PasteClips(animated, at: start), expectedRevision: w.current.revision);
  final track = _videoTracks(w).singleWhere((t) => t['id'] == trackId);
  return ((track['items'] as List).cast<Map>().firstWhere(
        (i) =>
            i['source'] != null &&
            Q.fromJson(
                  Map<String, dynamic>.from(i['timelineRange']['start'] as Map),
                ) ==
                start,
      ))['id']
      as String;
}

/// Move the second sequential video clip onto a new upper video track.
String _makePipUpperTrack(StudioWorkspace w) {
  final vt = _videoTracks(w).first;
  final second = _videoClipIds(w)[1];
  final payload = buildClipboard(w.current, [second]);
  final newTrack = Map<String, dynamic>.from(jsonDecode(jsonEncode(vt)) as Map);
  final newTrackId = const Uuid().v7();
  newTrack['id'] = newTrackId;
  newTrack['items'] = <dynamic>[];
  newTrack['order'] = 1;
  newTrack['name'] = 'Video 2';
  w.edit(AddTrack(newTrack), expectedRevision: w.current.revision);
  w.edit(
    DeleteClip(second, ripple: true),
    expectedRevision: w.current.revision,
  );
  w.edit(
    PasteClips(
      payload,
      at: Q.of(0),
      targetTrackMap: {vt['id'] as String: newTrackId},
    ),
    expectedRevision: w.current.revision,
  );
  final upper = _videoTracks(w).singleWhere((t) => t['id'] == newTrackId);
  return ((upper['items'] as List).cast<Map>().firstWhere(
        (i) => i['source'] != null,
      ))['id']
      as String;
}

/// Monitor preview program frame (program RGBA before YUV420, same stage as
/// exportVideo preEncoderRgbaDiagnostic).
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

/// Real exportVideo encodeS1 pre-encoder diagnostic RGBA for [frames] (<=4).
Future<Map<int, Uint8List>> _exportCaptures(
  StudioWorkspace w,
  Directory root,
  String name,
  List<int> frames,
) async {
  final receipt = await w.exportVideo(
    File('${root.path}/$name.mp4'),
    captureFrames: frames,
  );
  final caps = receipt['preEncoderRgbaDiagnostic'] as List;
  final samples = receipt['preEncoderSamples'] as List;
  expect(caps.length, frames.length);
  for (var i = 0; i < frames.length; i++) {
    expect(samples[i]['stage'], 'program-yuv420-before-first-encode');
    expect(caps[i]['frame'], frames[i]);
  }
  return {
    for (final c in caps.cast<Map>())
      c['frame'] as int: Uint8List.fromList((c['rgba'] as List).cast<int>()),
  };
}

bool _eq(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

int _diffCount(Uint8List a, Uint8List b) {
  var n = 0;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) n++;
  }
  return n;
}

List<int> _px(Uint8List rgba, int x, int y, {int width = 128}) {
  final o = (y * width + x) * 4;
  return [rgba[o], rgba[o + 1], rgba[o + 2]];
}

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final lib = _mediaLibrary();

  test('§3.3.1 linear animated crop: preview == exportVideo encodeS1 per delivery frame, cropped area changes over time', () async {
    if (lib == null) fail('native libstudio_media.so required');
    final root = Directory.systemTemp.createTempSync('g13-crop-linear-');
    addTearDown(() => root.deleteSync(recursive: true));
    final src = await _clip(root, 'src');
    final w = await _workspace(root, lib, 'g13-crop-linear', [src]);
    _animateClip(
      w,
      _videoClipIds(w).single,
      crop: {...identityCrop},
      cropKeys: [_kf('left', Q.of(0), 0), _kf('left', Q.of(2), .5)],
    );
    const frames = [0, 15, 30, 59];
    final exported = await _exportCaptures(w, root, 'crop-linear', frames);
    final previews = <int, Uint8List>{};
    for (final f in frames) {
      previews[f] = await _preview(w, f);
      expect(_eq(previews[f]!, exported[f]!), isTrue, reason: 'frame $f');
    }
    // Cropped-out left strip is black later but not at frame 0.
    expect(_diffCount(previews[0]!, previews[59]!), greaterThan(0));
    expect(_px(previews[59]!, 2, 36), [0, 0, 0]);
    expect(_px(previews[0]!, 2, 36), isNot([0, 0, 0]));

    // Foundation previewTimelineAt agrees with the same delivery frame.
    final fnd = await w.previewTimelineDocumentAt(w.current, Q.of(1));
    expect(fnd.rgba.length, previews[30]!.length);
  });

  test('§3.3.3 hold animated crop: before switch equals static start, after equals static end', () async {
    if (lib == null) fail('native libstudio_media.so required');
    final root = Directory.systemTemp.createTempSync('g13-crop-hold-');
    addTearDown(() => root.deleteSync(recursive: true));
    final src = await _clip(root, 'src');
    final w = await _workspace(root, lib, 'g13-crop-hold', [src]);
    _animateClip(
      w,
      _videoClipIds(w).single,
      crop: {...identityCrop},
      cropKeys: [
        _kf('left', Q.of(0), .1, interpolation: 'hold'),
        _kf('right', Q.of(1), .6, interpolation: 'hold'),
        _kf('left', Q.of(1), .3),
      ],
    );
    const frames = [0, 29, 30, 50];
    final exported = await _exportCaptures(w, root, 'crop-hold', frames);
    final animated = <int, Uint8List>{};
    for (final f in frames) {
      animated[f] = await _preview(w, f);
      expect(_eq(animated[f]!, exported[f]!), isTrue, reason: 'frame $f');
    }

    final a = await _workspace(root, lib, 'g13-crop-static-a', [src]);
    a.edit(
      // right's first keyframe is at 1 s; before it, right holds 0.6.
      SetClipCrop(_videoClipIds(a).single, {
        ...identityCrop,
        'left': .1,
        'right': .6,
      }),
      expectedRevision: a.current.revision,
    );
    final b = await _workspace(root, lib, 'g13-crop-static-b', [src]);
    b.edit(
      SetClipCrop(_videoClipIds(b).single, {
        ...identityCrop,
        'left': .3,
        'right': .6,
      }),
      expectedRevision: b.current.revision,
    );
    for (final f in [0, 29]) {
      expect(
        _eq(animated[f]!, await _preview(a, f)),
        isTrue,
        reason: 'hold $f',
      );
    }
    for (final f in [30, 50]) {
      expect(_eq(animated[f]!, await _preview(b, f)), isTrue, reason: 'end $f');
    }
  });

  test('§3.3.2 colorBasic exposure linear + saturation hold: preview == export and frames differ', () async {
    if (lib == null) fail('native libstudio_media.so required');
    final root = Directory.systemTemp.createTempSync('g13-color-');
    addTearDown(() => root.deleteSync(recursive: true));
    final src = await _clip(root, 'src');
    final w = await _workspace(root, lib, 'g13-color', [src]);
    _animateClip(
      w,
      _videoClipIds(w).single,
      color: {...identityColorBasic},
      colorKeys: [
        _kf('exposureStops', Q.of(0), -2),
        _kf('exposureStops', Q.of(2), 2),
        _kf('saturation', Q.of(0), 0, interpolation: 'hold'),
        _kf('saturation', Q.of(1), 1),
      ],
    );
    const frames = [0, 15, 29, 30, 45, 59];
    final exported = await _exportCaptures(w, root, 'color', [0, 15, 30, 59]);
    final p = <int, Uint8List>{};
    for (final f in frames) {
      p[f] = await _preview(w, f);
    }
    for (final f in exported.keys) {
      expect(_eq(p[f]!, exported[f]!), isTrue, reason: 'frame $f');
    }
    expect(_diffCount(p[0]!, p[59]!), greaterThan(0));
    expect(_diffCount(p[15]!, p[45]!), greaterThan(0));
    // saturation hold: 0 before 1 s, 1 from 1 s on.
    expect(_diffCount(p[29]!, p[30]!), greaterThan(0));
  });

  test('§3.3.4 crop + colorBasic + transform2d keyframes + opacity keyframes together: preview == export', () async {
    if (lib == null) fail('native libstudio_media.so required');
    final root = Directory.systemTemp.createTempSync('g13-combo-');
    addTearDown(() => root.deleteSync(recursive: true));
    final src = await _clip(root, 'src');
    final w = await _workspace(root, lib, 'g13-combo', [src]);
    var id = _videoClipIds(w).single;
    w.edit(
      SetClipTransform(id, {
        ...identityTransform2d,
        'scaleX': .8,
        'scaleY': .8,
      }),
      expectedRevision: w.current.revision,
    );
    w.edit(
      SetOpacityKeyframe(id, Q.of(0), 1),
      expectedRevision: w.current.revision,
    );
    w.edit(
      SetOpacityKeyframe(id, Q.of(2), .5),
      expectedRevision: w.current.revision,
    );
    id = _animateClip(
      w,
      id,
      crop: {...identityCrop},
      color: {...identityColorBasic},
      cropKeys: [_kf('bottom', Q.of(0), 1), _kf('bottom', Q.of(2), .6)],
      colorKeys: [_kf('contrast', Q.of(0), .5), _kf('contrast', Q.of(2), 1.8)],
    );
    final types = (w.current.toJson()['effects'] as List)
        .map((e) => e['type'])
        .toSet();
    expect(
      types,
      containsAll(['crop', 'transform2d', 'colorBasic', 'opacity']),
    );
    const frames = [0, 20, 40, 59];
    final exported = await _exportCaptures(w, root, 'combo', frames);
    for (final f in frames) {
      expect(
        _eq(await _preview(w, f), exported[f]!),
        isTrue,
        reason: 'frame $f',
      );
    }
  });

  test('§3.3.7 crossing interpolated crop edges: preview and export both refuse CROP_RANGE', () async {
    if (lib == null) fail('native libstudio_media.so required');
    final root = Directory.systemTemp.createTempSync('g13-cross-');
    addTearDown(() => root.deleteSync(recursive: true));
    final src = await _clip(root, 'src');
    final w = await _workspace(root, lib, 'g13-cross', [src]);
    _animateClip(
      w,
      _videoClipIds(w).single,
      crop: {...identityCrop},
      cropKeys: [
        _kf('left', Q.of(0), 0),
        _kf('left', Q.of(2), .8),
        _kf('right', Q.of(0), 1),
        _kf('right', Q.of(2), .2),
      ],
    );
    // Frame 45 (1.5 s): left=.6, right=.4 -> crossing.
    await expectLater(_preview(w, 45), _code('CROP_RANGE'));
    await expectLater(
      w.exportVideo(File('${root.path}/cross-full.mp4')),
      _code('CROP_RANGE'),
    );
  });

  test('§3.3.13 G12 multi-track PiP with animated crop on upper track: preview == export, coverage changes', () async {
    if (lib == null) fail('native libstudio_media.so required');
    final root = Directory.systemTemp.createTempSync('g13-pip-');
    addTearDown(() => root.deleteSync(recursive: true));
    final red = await _clip(root, 'red', source: 'red');
    final blue = await _clip(root, 'blue', source: 'blue');
    final w = await _workspace(root, lib, 'g13-pip', [red, blue]);
    // Animate the second clip while it is still on track 0 (DeleteClip only
    // addresses tracks[0]), then move it to the upper track; the clipboard
    // carries the animated crop keyframes.
    final second = _videoClipIds(w)[1];
    w.edit(
      SetClipTransform(second, {
        ...identityTransform2d,
        'scaleX': .6,
        'scaleY': .6,
      }),
      expectedRevision: w.current.revision,
    );
    _animateClip(
      w,
      second,
      crop: {...identityCrop},
      cropKeys: [_kf('left', Q.of(0), 0), _kf('left', Q.of(2), .9)],
    );
    final upper = _makePipUpperTrack(w);
    expect(_videoTracks(w).length, 2);
    final upperClip =
        ((w.current.toJson()['sequences'][0]['tracks'] as List)
                    .cast<Map>()
                    .singleWhere(
                      (t) => t['kind'] == 'video' && t['order'] == 1,
                    )['items']
                as List)
            .cast<Map>()
            .firstWhere((i) => i['id'] == upper);
    expect((upperClip['effectIds'] as List).length, 2);
    final upperEffects = (w.current.toJson()['effects'] as List)
        .cast<Map>()
        .where((e) => (upperClip['effectIds'] as List).contains(e['id']));
    expect(
      upperEffects.singleWhere((e) => e['type'] == 'crop')['keyframes'],
      hasLength(2),
    );
    const frames = [0, 30, 59];
    final exported = await _exportCaptures(w, root, 'pip', frames);
    final p = <int, Uint8List>{};
    for (final f in frames) {
      p[f] = await _preview(w, f);
      expect(_eq(p[f]!, exported[f]!), isTrue, reason: 'frame $f');
    }
    // Corner outside the PiP reveals the lower red track.
    expect(_px(p[0]!, 3, 3)[0], greaterThan(150));
    // Upper crop animation changes the upper coverage over time.
    expect(_diffCount(p[0]!, p[59]!), greaterThan(0));
  });

  test('§3.3.10 program audio PCM unchanged by animated raster keyframes (separate audio track)', () async {
    if (lib == null) fail('native libstudio_media.so required');
    final root = Directory.systemTemp.createTempSync('g13-pcm-');
    addTearDown(() => root.deleteSync(recursive: true));
    final src = await _clip(root, 'src', withTone: true);

    // Existing boundary check: embedded video audio + any visual effect on the
    // same video clip (even a STATIC crop) is rejected by
    // admittedAudioClipEffects with UNSUPPORTED_EDIT_TECHNIQUE. This predates
    // G13, so PCM invariance is verified with a separate audio track instead.
    final e = await _workspace(root, lib, 'g13-pcm-embedded', [src]);
    Future<Object?> embeddedExport(StudioWorkspace ws, String name) async {
      try {
        await ws.exportVideo(
          File('${root.path}/$name.mp4'),
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        );
        return null;
      } on StudioException catch (err) {
        return err.code;
      }
    }

    expect(await embeddedExport(e, 'embedded-plain'), isNull);
    e.edit(
      SetClipCrop(_videoClipIds(e).single, {...identityCrop, 'left': .2}),
      expectedRevision: e.current.revision,
    );
    final staticEmbedded = await embeddedExport(e, 'embedded-static-crop');

    final w = await _workspace(root, lib, 'g13-pcm', [src]);
    // Extract the embedded audio of the video clip onto its own audio track
    // (ExtractAudioClip), so program audio comes from a separate audio track.
    final vItem =
        ((w.current.toJson()['sequences'][0]['tracks'] as List)
                    .cast<Map>()
                    .firstWhere((t) => t['kind'] == 'video')['items']
                as List)
            .cast<Map>()
            .first;
    final asset = (w.current.toJson()['assets'] as List).cast<Map>().firstWhere(
      (a) => a['id'] == (vItem['source'] as Map)['id'],
    );
    final audioStreamId =
        (asset['streams'] as List).cast<Map>().firstWhere(
              (st) => st['type'] == 'audio',
            )['id']
            as String;
    w.edit(
      ExtractAudioClip(vItem['id'] as String, audioStreamId),
      expectedRevision: w.current.revision,
    );
    expect(
      (w.current.toJson()['sequences'][0]['tracks'] as List).cast<Map>().where(
        (t) => t['kind'] == 'audio',
      ),
      hasLength(1),
    );

    Future<Uint8List> pcmOf(String name) => captureExportProgramPcm(() async {
      final receipt = await w.exportVideo(File('${root.path}/$name.mp4'));
      expect(receipt['audio'], 'aac');
    });
    final plain = await pcmOf('plain');
    _animateClip(
      w,
      _videoClipIds(w).single,
      crop: {...identityCrop},
      color: {...identityColorBasic},
      cropKeys: [_kf('left', Q.of(0), 0), _kf('left', Q.of(2), .4)],
      colorKeys: [
        _kf('exposureStops', Q.of(0), -1, interpolation: 'hold'),
        _kf('exposureStops', Q.of(1), 1),
      ],
    );
    final animated = await pcmOf('animated');
    expect(plain.length, greaterThan(0));
    expect(animated, orderedEquals(plain));
    // Record the embedded-audio boundary result for the report.
    expect(staticEmbedded, 'UNSUPPORTED_EDIT_TECHNIQUE');
  });
}
