import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        AnimatedPropertySchema,
        BezierKeyframe,
        KeyframeTrack,
        applyClipMotionMaskToRgba8;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show
        ClipMotionMaskException,
        ClipMotionMaskSpec,
        S1NativeCpuFrameSource;
import 'package:test/test.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
const _v1Id = '01950000-0000-7000-8000-000000000103';
const _v2Id = '01950000-0000-7000-8000-000000000104';

SourcePreviewFrame _frame(int w, int h, Uint8List rgba) => SourcePreviewFrame({
  'width': w,
  'height': h,
  'rgba': rgba,
  'pts': '0',
  'startPts': '0',
  'timeBase': Q.of(1).toJson(),
  'packetsRead': 1,
});

Uint8List _solidRgba(int w, int h, int r, int g, int b, [int a = 255]) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }
  return out;
}

Map<String, dynamic> _trackJson(
  String property,
  double v0,
  double v1, {
  double t0 = 0.0,
  double t1 = 1.0,
}) => KeyframeTrack(
  property: property,
  schema: AnimatedPropertySchema.registered(property),
  keys: [
    BezierKeyframe(time: t0, value: v0),
    BezierKeyframe(time: t1, value: v1),
  ],
).toJson();

Map<String, dynamic> _clipJson(
  String id,
  String trackId,
  int startSec,
  int durSec,
) => {
  'candidateId': null,
  'effectIds': <String>[],
  'enabled': true,
  'id': id,
  'linkGroupId': null,
  'lockedFields': <String>[],
  'name': 'input.mp4',
  'provenanceId': null,
  'selectionGroupId': null,
  'shotId': null,
  'source': {
    'id': _assetId,
    'kind': 'asset',
    'streamId': _streamId,
    'version': '1',
  },
  'sourceRange': {
    'duration': Q.of(durSec).toJson(),
    'start': Q.of(startSec).toJson(),
  },
  'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
  'timelineRange': {
    'duration': Q.of(durSec).toJson(),
    'start': Q.of(startSec).toJson(),
  },
  'trackId': trackId,
  'version': '1',
};

ProjectDocument _buildDoc({
  required int canvasWidth,
  required int canvasHeight,
  required int durationSec,
  int fpsNum = 10,
  List<num> backgroundRgba = const [0, 0, 0, 1],
  required List<Map<String, dynamic>> tracks,
  List<Map<String, dynamic>> effects = const [],
}) => ProjectDocument.fromJson({
  'assets': [
    {
      'contentFingerprint': _hash,
      'externalLocator': null,
      'id': _assetId,
      'kind': 'video',
      'name': 'input.mp4',
      'originalBlobHash': _hash,
      'proxyRefs': <dynamic>[],
      'rightsId': _rightsId,
      'status': 'ready',
      'streams': [
        {
          'channelLayout': null,
          'channels': null,
          'codec': 'h264',
          'color': {
            'alpha': 'none',
            'bitDepth': 8,
            'matrix': 'bt709',
            'primaries': 'bt709',
            'range': 'limited',
            'transfer': 'bt709',
          },
          'duration': Q.of(durationSec + 2).toJson(),
          'height': canvasHeight,
          'id': _streamId,
          'nominalFrameRate': {'d': 1, 'n': fpsNum},
          'pixelFormat': 'yuv420p',
          'profile': null,
          'rotationDeg': 0,
          'sampleRate': null,
          'startPTS': '0',
          'timeBase': {'d': 15360, 'n': '1'},
          'type': 'video',
          'variableFrameRate': false,
          'width': canvasWidth,
        },
      ],
      'version': '1',
    },
  ],
  'audioBuses': [
    {
      'effectIds': <String>[],
      'gainDb': 0,
      'id': 'bus-master',
      'inputBusIds': <String>[],
      'muted': false,
      'name': 'Master',
      'outputBusId': null,
      'pan': 0,
      'solo': false,
    },
  ],
  'blobs': [
    {
      'bytes': '91961',
      'hash': _hash,
      'mime': 'application/octet-stream',
      'packagePath':
          'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'role': 'original',
    },
  ],
  'briefs': <dynamic>[],
  'captions': <dynamic>[],
  'characters': <dynamic>[],
  'defaultFontRef': null,
  'effects': effects,
  'extensions': <String, dynamic>{},
  'fontRefs': <dynamic>[],
  'generationRecords': <dynamic>[],
  'imageDocuments': <dynamic>[],
  'linkGroups': <dynamic>[],
  'markers': <dynamic>[],
  'minReaderVersion': '2.0.0',
  'modelRefs': <dynamic>[],
  'namespace': {'appId': 'test', 'tenantId': 'local', 'workspaceId': 'test'},
  'projectId': 'gb1-motion-pec-fixture',
  'requiredFeatures': <String>[],
  'retainedSources': <dynamic>[],
  'revision': '0',
  'rightsRecords': [
    {
      'allowedUses': <String>[],
      'assetIds': [_assetId],
      'consentId': null,
      'evidenceBlobHash': null,
      'expiresAt': null,
      'holder': 'unknown',
      'id': _rightsId,
      'kind': 'license',
      'providerTermsRef': null,
      'statement': 'Test fixture.',
      'territories': <String>[],
      'verified': false,
    },
  ],
  'rootSequenceId': 'sequence-main',
  'scenes': <dynamic>[],
  'schemaVersion': '2.0.0',
  'scripts': <dynamic>[],
  'selectionGroups': <dynamic>[],
  'sequences': [
    {
      'backgroundRGBA': backgroundRgba,
      'canvas': {
        'height': canvasHeight,
        'pixelAspect': {'d': 1, 'n': '1'},
        'width': canvasWidth,
      },
      'duration': Q.of(durationSec).toJson(),
      'frameRate': {'d': 1, 'n': fpsNum},
      'id': 'sequence-main',
      'markerIds': <String>[],
      'masterBusId': 'bus-master',
      'name': 'Main',
      'outputColor': 'rec709',
      'sampleRate': 48000,
      'tracks': tracks,
      'version': '1',
      'workingColor': 'linear-rec709',
    },
  ],
  'shots': <dynamic>[],
  'title': 'GB1 Motion PEC Fixture',
  'transitions': <dynamic>[],
});

Map<String, dynamic> _videoTrackJson(
  String id,
  int order,
  List<Map<String, dynamic>> items,
) => {
  'busId': null,
  'id': id,
  'items': items,
  'kind': 'video',
  'locked': false,
  'muted': false,
  'name': 'Video ${order + 1}',
  'order': order,
  'sequenceId': 'sequence-main',
  'solo': false,
  'syncLock': true,
  'targeted': order == 0,
};

ProjectDocument _singleTrackDoc({
  int canvasWidth = 8,
  int canvasHeight = 8,
  List<num> backgroundRgba = const [0, 0, 0, 1],
  bool withDissolve = false,
  double? clipOpacity,
}) {
  final clipA = _clipJson('clip-a', _v1Id, 0, 1);
  var doc = _buildDoc(
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    durationSec: withDissolve ? 2 : 1,
    backgroundRgba: backgroundRgba,
    tracks: [
      _videoTrackJson(
        _v1Id,
        0,
        withDissolve ? [clipA, _clipJson('clip-b', _v1Id, 1, 1)] : [clipA],
      ),
    ],
  );
  var serial = 1;
  if (clipOpacity != null) {
    doc = applyEdit(
      doc,
      SetOpacityKeyframe('clip-a', Q.of(0), clipOpacity),
      newId: () => 'fx-${serial++}',
      nextVersion: (_) => '${++serial}',
    );
  }
  if (!withDissolve) return doc;
  return applyEdit(
    doc,
    SetDissolve('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
    newId: () => 'tr-${serial++}',
    nextVersion: (_) => '${++serial}',
  );
}

ProjectDocument _dualTrackDoc({
  int canvasWidth = 8,
  int canvasHeight = 8,
  String? upperTransitionKind,
  bool bottomDissolve = false,
}) {
  final base = _buildDoc(
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    durationSec: 2,
    tracks: [
      _videoTrackJson(
        _v1Id,
        0,
        bottomDissolve
            ? [
                _clipJson('clip-bot-a', _v1Id, 0, 1),
                _clipJson('clip-bot-b', _v1Id, 1, 1),
              ]
            : [_clipJson('clip-bot', _v1Id, 0, 2)],
      ),
      _videoTrackJson(
        _v2Id,
        1,
        upperTransitionKind != null
            ? [
                _clipJson('clip-top-a', _v2Id, 0, 1),
                _clipJson('clip-top-b', _v2Id, 1, 1),
              ]
            : [_clipJson('clip-top', _v2Id, 0, 2)],
      ),
    ],
  );
  var doc = base;
  var serial = 1;
  if (bottomDissolve) {
    doc = applyEdit(
      doc,
      SetDissolve('clip-bot-a', 'clip-bot-b', Q.of(1, 5), Q.of(1, 5)),
      newId: () => 'tr-${serial++}',
      nextVersion: (_) => '${++serial}',
    );
  }
  if (upperTransitionKind == 'crossDissolve') {
    doc = applyEdit(
      doc,
      SetDissolve('clip-top-a', 'clip-top-b', Q.of(1, 5), Q.of(1, 5)),
      newId: () => 'tr-${serial++}',
      nextVersion: (_) => '${++serial}',
    );
  } else if (upperTransitionKind == 'wipe') {
    doc = applyEdit(
      doc,
      SetWipeTransition(
        'clip-top-a',
        'clip-top-b',
        Q.of(1, 5),
        Q.of(1, 5),
        direction: 'left',
      ),
      newId: () => 'tr-${serial++}',
      nextVersion: (_) => '${++serial}',
    );
  } else if (upperTransitionKind == 'dipToColor') {
    doc = applyEdit(
      doc,
      SetDipToColorTransition(
        'clip-top-a',
        'clip-top-b',
        Q.of(1, 5),
        Q.of(1, 5),
        colorRgb: const [240, 200, 40],
      ),
      newId: () => 'tr-${serial++}',
      nextVersion: (_) => '${++serial}',
    );
  }
  return doc;
}

String _firstClipId(ProjectDocument doc) {
  final tracks = (doc.toJson()['sequences'] as List).first['tracks'] as List;
  for (final t in tracks) {
    if ((t as Map)['kind'] == 'video') {
      final items = t['items'] as List;
      if (items.isNotEmpty) return (items.first as Map)['id'] as String;
    }
  }
  return '';
}

NormalizedTimelineSnapshot _snapshot({
  Map<String, Map<String, dynamic>>? motionMasks,
  Map<String, Map<String, dynamic>>? colorGrades,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {'clip-a': _assetId},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  clipColorGradesByClipId: colorGrades,
  clipMotionMasksByClipId: motionMasks,
);

void main() {
  test('T1: applyClipMotionMaskToRgba8 matches S1ProgramCompositor.composePixels and audio.gainDb is visual identity', () async {
    final doc = _singleTrackDoc(canvasWidth: 8, canvasHeight: 8);
    final src = _solidRgba(8, 8, 180, 90, 60);
    final comp = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (_, _) async => _frame(8, 8, src),
      ).call,
    );

    // audio.gainDb only -> visual identity fast path
    final gainOnlyOut = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(
          motionMasks: {
            'clip-a': {
              'curve': {'audio.gainDb': _trackJson('audio.gainDb', -6.0, 3.0)},
            },
          },
        ),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(gainOnlyOut.rgba, orderedEquals(src));

    // Circle mask + opacity curve matches direct evaluator + linear-light stack over black
    final config = {
      'mask': 'circle',
      'feather': 0.1,
      'curve': {'opacity': _trackJson('opacity', 0.4, 0.8)},
    };
    final out = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: {'clip-a': config}),
        deliveryFrameIndex: 5, // t = 0.5s -> opacity = 0.6
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final direct = applyClipMotionMaskToRgba8(
      rgba: src,
      width: 8,
      height: 8,
      spec: ClipMotionMaskSpec.fromProfessionalClipConfig(config),
      localTimeSec: 0.5,
    );
    final expected = composeVideoTrackStackLinearLightReference(
      width: 8,
      height: 8,
      layers: [
        LinearTrackStackLayer(
          rgba: direct.rgba,
          opacityQ16: (65536 * direct.opacityFactor).round(),
        ),
      ],
      backgroundRgba8: const [0, 0, 0, 255],
    );
    expect(out.rgba, orderedEquals(expected));
  });

  test('Single-track opaque black with document opacity != 1 resamples full opacity through previewDocumentAt (no double opacity, no previewLayerDocumentAt needed)', () async {
    final doc = _singleTrackDoc(
      canvasWidth: 4,
      canvasHeight: 4,
      clipOpacity: 0.5,
    );
    final fullSrc = _solidRgba(4, 4, 200, 100, 50, 255);
    var previewDocCalls = 0;
    final comp = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 4,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => doc,
        // Note: previewLayerDocumentAt intentionally null (Web monitor contract).
        previewDocumentAt: (sampledDoc, _) async {
          previewDocCalls++;
          // Verify document opacity was raised to full (no opacity effect < 1)
          final g = TimelineVideoGraph(sampledDoc, allowSourceCanvasMismatch: true);
          final p = g.sampleFrame(Q.of(0));
          expect(p.opacityQ16, 65536);
          return _frame(4, 4, fullSrc);
        },
      ).call,
    );

    final out = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(
          motionMasks: {
            'clip-a': {
              'curve': {'opacity': _trackJson('opacity', 0.5, 0.5)},
            },
          },
        ),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(previewDocCalls, 1);
    // Effective opacity is 0.5 * 0.5 = 0.25 applied ONCE over black.
    final expected = composeVideoTrackStackLinearLightReference(
      width: 4,
      height: 4,
      layers: [
        LinearTrackStackLayer(
          rgba: fullSrc,
          opacityQ16: (32768 * 0.5).round(),
        ),
      ],
      backgroundRgba8: const [0, 0, 0, 255],
    );
    expect(out.rgba, orderedEquals(expected));
  });

  test('T2: clip color grade runs BEFORE shape mask / crop / scale / letterbox so outside regions are never tinted by Lift', () async {
    final blackDoc = _singleTrackDoc(canvasWidth: 8, canvasHeight: 8);
    final src = _solidRgba(8, 8, 60, 60, 60);
    final comp = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => blackDoc,
        previewDocumentAt: (_, _) async => _frame(8, 8, src),
      ).call,
    );

    final grade = {'clip-a': {'lift': 0.25}};
    final motion = {
      'clip-a': {
        'mask': 'circle',
        'curve': {'crop.left': _trackJson('crop.left', 0.25, 0.25)},
      },
    };
    final out = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(colorGrades: grade, motionMasks: motion),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Corner (0,0) is outside circle & crop -> stays pure black [0,0,0,255], NOT lifted!
    expect(out.rgba.sublist(0, 4), [0, 0, 0, 255]);
    // Center (4,4) is inside circle & crop -> brightened by +0.25 lift!
    final gradedCenter = applyClipColorGradeToRgba8(
      Uint8List.fromList([60, 60, 60, 255]),
      ClipColorGradeSpec.fromProfessionalClipConfig({'lift': 0.25}),
    );
    final cIdx = (4 * 8 + 4) * 4;
    expect(out.rgba[cIdx], greaterThan(90));
    expect(out.rgba[cIdx], closeTo(gradedCenter[0], 2));

    // Non-black G15 background + scale.x = 0.5 + lift +0.25 -> outside stays pure G15 bg!
    final g15Doc = _singleTrackDoc(
      canvasWidth: 8,
      canvasHeight: 8,
      backgroundRgba: const [16 / 255, 32 / 255, 48 / 255, 1],
    );
    final g15Comp = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => g15Doc,
        previewDocumentAt: (_, _) async => _frame(8, 8, src),
        previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
      ).call,
    );
    final g15Out = await g15Comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(
          colorGrades: grade,
          motionMasks: {
            'clip-a': {
              'curve': {'scale.x': _trackJson('scale.x', 0.5, 0.5)},
            },
          },
        ),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Left edge (0,4) outside 0.5x scaled clip -> pure G15 background [16, 32, 48, 255].
    final leftIdx = (4 * 8 + 0) * 4;
    expect(g15Out.rgba.sublist(leftIdx, leftIdx + 4), [16, 32, 48, 255]);
    // Center (4,4) -> lifted!
    expect(g15Out.rgba[cIdx], greaterThan(90));
  });

  test('T5: compositor repairs pre-fix saved schema mismatch (position.x with schema.id=opacity) identically to valid schema', () async {
    final doc = _singleTrackDoc(canvasWidth: 8, canvasHeight: 8);
    final src = _solidRgba(8, 8, 120, 160, 200);
    final comp = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (_, _) async => _frame(8, 8, src),
      ).call,
    );

    final mismatched = {
      'clip-a': {
        'curve': {
          'position.x': {
            'version': 1,
            'property': 'position.x',
            'schema': {
              'id': 'opacity',
              'unit': 'scalar',
              'minimum': 0.0,
              'maximum': 1.0,
            },
            'keys': [
              {'time': 0.0, 'value': 0.25, 'interpolation': 'linear', 'preset': 'linear'},
              {'time': 1.0, 'value': 0.25, 'interpolation': 'linear', 'preset': 'linear'},
            ],
          },
        },
      },
    };
    final valid = {
      'clip-a': {
        'curve': {'position.x': _trackJson('position.x', 0.25, 0.25)},
      },
    };
    final outRepaired = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: mismatched),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final outValid = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: valid),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(outRepaired.rgba, orderedEquals(outValid.rgba));
    // Left column shifted away -> black
    expect(outRepaired.rgba.sublist(0, 4), [0, 0, 0, 255]);
  });

  test('T6: multi-track transparent mask/scale reveals lower track; upper-track dissolve/wipe/dipToColor isolate left and right leg opacity', () async {
    // 1. Multi-track circle mask reveals lower track
    final dualDoc = _dualTrackDoc(canvasWidth: 8, canvasHeight: 8);
    final botRgba = _solidRgba(8, 8, 20, 180, 40);
    final topRgba = _solidRgba(8, 8, 200, 30, 30);
    final dualComp = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => dualDoc,
        previewDocumentAt: (d, _) async =>
            _frame(8, 8, _firstClipId(d) == 'clip-bot' ? botRgba : topRgba),
        previewLayerDocumentAt: (d, _) async =>
            _frame(8, 8, _firstClipId(d) == 'clip-bot' ? botRgba : topRgba),
      ).call,
    );
    final stacked = await dualComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(
          motionMasks: {
            'clip-top': {'mask': 'circle'},
          },
        ),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Corner (0,0) outside upper circle -> reveals green lower track!
    expect(stacked.rgba.sublist(0, 4), [20, 180, 40, 255]);
    // Center (4,4) inside upper circle -> red upper track!
    final cIdx = (4 * 8 + 4) * 4;
    expect(stacked.rgba.sublist(cIdx, cIdx + 4), [200, 30, 30, 255]);

    // 2. Upper-track wipe: left leg opacity curve MUST NOT attenuate right leg!
    final wipeDoc = _dualTrackDoc(
      canvasWidth: 8,
      canvasHeight: 2,
      upperTransitionKind: 'wipe',
    );
    final botBlack = _solidRgba(8, 2, 0, 0, 0);
    final leftRed = _solidRgba(8, 2, 220, 0, 0);
    final rightBlue = _solidRgba(8, 2, 0, 0, 220);
    final wipeComp = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => wipeDoc,
        previewDocumentAt: (d, _) async {
          final id = _firstClipId(d);
          if (id == 'clip-bot') return _frame(8, 2, botBlack);
          if (id == 'clip-top-a') return _frame(8, 2, leftRed);
          return _frame(8, 2, rightBlue);
        },
        previewLayerDocumentAt: (d, _) async {
          final id = _firstClipId(d);
          if (id == 'clip-bot') return _frame(8, 2, botBlack);
          if (id == 'clip-top-a') return _frame(8, 2, leftRed);
          return _frame(8, 2, rightBlue);
        },
      ).call,
    );
    // At frame 10 (t=1.0s, mid-wipe): one side shows leftRed, other shows rightBlue.
    final wipeBase = await wipeComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final wipeLeftDim = await wipeComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(
          motionMasks: {
            'clip-top-a': {
              'curve': {'opacity': _trackJson('opacity', 0.2, 0.2)},
            },
          },
        ),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final wipeRightDim = await wipeComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(
          motionMasks: {
            'clip-top-b': {
              'curve': {'opacity': _trackJson('opacity', 0.2, 0.2)},
            },
          },
        ),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Find a pure-right pixel (blue > 180 in base) and a pure-left pixel (red > 180 in base).
    int? leftPx;
    int? rightPx;
    for (var x = 0; x < 8; x++) {
      final i = x * 4;
      if (wipeBase.rgba[i] > 180 && wipeBase.rgba[i + 2] < 20) leftPx = i;
      if (wipeBase.rgba[i + 2] > 180 && wipeBase.rgba[i] < 20) rightPx = i;
    }
    expect(leftPx, isNotNull);
    expect(rightPx, isNotNull);
    // Left opacity dim changes left pixel, leaves right pixel UNCHANGED!
    expect(wipeLeftDim.rgba[leftPx!], lessThan(wipeBase.rgba[leftPx]));
    expect(
      wipeLeftDim.rgba.sublist(rightPx!, rightPx + 4),
      orderedEquals(wipeBase.rgba.sublist(rightPx, rightPx + 4)),
    );
    // Right opacity dim changes right pixel, leaves left pixel UNCHANGED!
    expect(wipeRightDim.rgba[rightPx + 2], lessThan(wipeBase.rgba[rightPx + 2]));
    expect(
      wipeRightDim.rgba.sublist(leftPx, leftPx + 4),
      orderedEquals(wipeBase.rgba.sublist(leftPx, leftPx + 4)),
    );

    // 3. Upper-track dipToColor: at midpoint (frame 10, t=1.0s, pure solid dip color),
    // left leg opacity=0 MUST NOT darken the solid dip color frame!
    final dipDoc = _dualTrackDoc(
      canvasWidth: 4,
      canvasHeight: 2,
      upperTransitionKind: 'dipToColor',
    );
    final dipComp = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => dipDoc,
        previewDocumentAt: (d, _) async {
          final id = _firstClipId(d);
          if (id == 'clip-bot') return _frame(4, 2, _solidRgba(4, 2, 0, 0, 0));
          return _frame(4, 2, _solidRgba(4, 2, 100, 100, 100));
        },
        previewLayerDocumentAt: (d, _) async {
          final id = _firstClipId(d);
          if (id == 'clip-bot') return _frame(4, 2, _solidRgba(4, 2, 0, 0, 0));
          return _frame(4, 2, _solidRgba(4, 2, 100, 100, 100));
        },
      ).call,
    );
    final dipBase = await dipComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final dipLeftZero = await dipComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(
          motionMasks: {
            'clip-top-a': {
              'curve': {'opacity': _trackJson('opacity', 0.0, 0.0)},
            },
          },
        ),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Solid dip frame [240, 200, 40, 255] must be completely unaffected by left leg opacity=0!
    expect(dipLeftZero.rgba, orderedEquals(dipBase.rgba));
    expect(dipLeftZero.rgba[0], greaterThan(200));

    // 4. Upper-track crossDissolve: left leg opacity=0 still shows right leg cleanly
    final dissDoc = _dualTrackDoc(
      canvasWidth: 4,
      canvasHeight: 2,
      upperTransitionKind: 'crossDissolve',
    );
    final dissComp = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => dissDoc,
        previewDocumentAt: (d, _) async {
          final id = _firstClipId(d);
          if (id == 'clip-bot') return _frame(4, 2, _solidRgba(4, 2, 0, 0, 0));
          if (id == 'clip-top-a') return _frame(4, 2, _solidRgba(4, 2, 220, 0, 0));
          return _frame(4, 2, _solidRgba(4, 2, 0, 0, 220));
        },
        previewLayerDocumentAt: (d, _) async {
          final id = _firstClipId(d);
          if (id == 'clip-bot') return _frame(4, 2, _solidRgba(4, 2, 0, 0, 0));
          if (id == 'clip-top-a') return _frame(4, 2, _solidRgba(4, 2, 220, 0, 0));
          return _frame(4, 2, _solidRgba(4, 2, 0, 0, 220));
        },
      ).call,
    );
    final dissLeftZero = await dissComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(
          motionMasks: {
            'clip-top-a': {
              'curve': {'opacity': _trackJson('opacity', 0.0, 0.0)},
            },
          },
        ),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Red (left) is 0, Blue (right) remains visible!
    expect(dissLeftZero.rgba[0], 0);
    expect(dissLeftZero.rgba[2], greaterThan(100));
  });

  test('T7 & T9: native transitions refuse S5_TRACK_STACK_ADAPTER_UNAVAILABLE without coverageSampler and compose per-leg motion/mask with coverageSampler; invalid configs map to StudioException; Web export gate parity', () async {
    final singleTrans = _singleTrackDoc(
      canvasWidth: 4,
      canvasHeight: 4,
      withDissolve: true,
    );
    final comp = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 4,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => singleTrans,
        previewDocumentAt: (_, _) async =>
            _frame(4, 4, _solidRgba(4, 4, 80, 80, 80)),
      ).call,
    );

    // Identity passes
    final ok = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: {'clip-a': {'mask': 'none'}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(ok.rgba.length, 4 * 4 * 4);

    // Non-identity on either leg without coverageSampler refuses fail-closed
    for (final clipId in ['clip-a', 'clip-b']) {
      await expectLater(
        comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(motionMasks: {clipId: {'mask': 'circle'}}),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_TRACK_STACK_ADAPTER_UNAVAILABLE',
          ),
        ),
      );
    }

    // With coverageSampler, single-track per-leg motion/mask composes cleanly
    final compWithSampler = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 4,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => singleTrans,
        previewDocumentAt: (_, _) async =>
            _frame(4, 4, _solidRgba(4, 4, 80, 80, 80)),
        previewIsolatedTransitionLegAt: (_, _) async =>
            _frame(4, 4, _solidRgba(4, 4, 80, 80, 80)),
      ).call,
    );
    final maskedSingle = await compWithSampler.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: {'clip-a': {'mask': 'circle'}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(maskedSingle.rgba, isNot(orderedEquals(ok.rgba)));

    // Invalid mask -> StudioException('CLIP_MOTION_MASK_INVALID')
    final singleDoc = _singleTrackDoc(canvasWidth: 4, canvasHeight: 4);
    final singleComp = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 4,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => singleDoc,
        previewDocumentAt: (_, _) async =>
            _frame(4, 4, _solidRgba(4, 4, 80, 80, 80)),
      ).call,
    );
    await expectLater(
      singleComp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(motionMasks: {'clip-a': {'mask': 'triangle'}}),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'CLIP_MOTION_MASK_INVALID',
        ),
      ),
    );

    // Damaged curve -> StudioException('CLIP_MOTION_CURVE_INVALID')
    await expectLater(
      singleComp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(
            motionMasks: {
              'clip-a': {
                'curve': {
                  'position.x': _trackJson('opacity', 0.2, 0.8),
                },
              },
            },
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'CLIP_MOTION_CURVE_INVALID',
        ),
      ),
    );

    // T9 / T7 Web export gate parity using exports from s1_native_cpu_frame_source.dart
    void checkWebGate(Map<String, dynamic> raw) {
      final ClipMotionMaskSpec spec;
      try {
        spec = ClipMotionMaskSpec.fromProfessionalClipConfig(raw);
      } on ClipMotionMaskException catch (error) {
        throw StudioException(error.code);
      }
      if (!spec.isIdentity) {
        throw const StudioException('CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED');
      }
    }

    expect(() => checkWebGate(const {}), returnsNormally);
    expect(() => checkWebGate({'mask': 'none'}), returnsNormally);
    expect(
      () => checkWebGate({
        'curve': {'audio.gainDb': _trackJson('audio.gainDb', -3.0, 2.0)},
      }),
      returnsNormally,
    );
    expect(
      () => checkWebGate({'mask': 'ellipse'}),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED',
        ),
      ),
    );
    expect(
      () => checkWebGate({'mask': 'unknown-shape'}),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'CLIP_MOTION_MASK_INVALID',
        ),
      ),
    );
    expect(
      () => checkWebGate({
        'curve': {'opacity': {'version': 1, 'property': 'opacity', 'keys': []}},
      }),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'CLIP_MOTION_CURVE_INVALID',
        ),
      ),
    );
  });
}
