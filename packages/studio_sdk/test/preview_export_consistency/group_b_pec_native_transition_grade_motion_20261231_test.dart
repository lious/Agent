import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show AnimatedPropertySchema, BezierKeyframe, KeyframeTrack;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show ClipColorGradeSpec, S1NativeCpuFrameSource;
import 'package:test/test.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _maskHashA =
    'sha256:1111111111111111111111111111111111111111111111111111111111111111';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _audioStreamId = '$_assetId:stream-1';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
const _v1Id = '01950000-0000-7000-8000-000000000103';
const _v2Id = '01950000-0000-7000-8000-000000000104';
const _a1Id = '01950000-0000-7000-8000-000000000105';
const _c1Id = '01950000-0000-7000-8000-000000000106';
const _seqId = '01950000-0000-7000-8000-000000000102';

// A 2x2x2 3D LUT that lifts pure black (0,0,0) to (0.5, 0.5, 0.5)
const _liftBlackCube = '''
TITLE "lift-black"
LUT_3D_SIZE 2
0.5 0.5 0.5
1.0 0.5 0.5
0.5 1.0 0.5
1.0 1.0 0.5
0.5 0.5 1.0
1.0 0.5 1.0
0.5 1.0 1.0
1.0 1.0 1.0
''';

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

/// Border-transparent frame simulating static transform2d/crop coverage:
/// inner rectangle [margin, w-margin) x [margin, h-margin) has alpha 255,
/// outer border pixels have alpha 0.
Uint8List _framedCoverageRgba(int w, int h, int margin, int r, int g, int b) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final inside = x >= margin && x < w - margin && y >= margin && y < h - margin;
      final idx = (y * w + x) * 4;
      out[idx] = inside ? r : 0;
      out[idx + 1] = inside ? g : 0;
      out[idx + 2] = inside ? b : 0;
      out[idx + 3] = inside ? 255 : 0;
    }
  }
  return out;
}

Uint8List _attenuateAlpha(Uint8List rgba, double factor) {
  final out = Uint8List.fromList(rgba);
  for (var i = 3; i < out.length; i += 4) {
    out[i] = (out[i] * factor).round().clamp(0, 255);
  }
  return out;
}

Map<String, dynamic> _clipJson(
  String id,
  String trackId,
  int startSec,
  int durSec, {
  int srcStartSec = 0,
  String? streamId,
  List<String> effectIds = const [],
  String? linkGroupId,
  String? selectionGroupId,
}) => {
  'candidateId': null,
  'effectIds': effectIds,
  'enabled': true,
  'id': id,
  'linkGroupId': linkGroupId,
  'lockedFields': <String>[],
  'name': 'input.mp4',
  'provenanceId': null,
  'selectionGroupId': selectionGroupId,
  'shotId': null,
  'source': {
    'id': _assetId,
    'kind': 'asset',
    'streamId': streamId ?? _streamId,
    'version': '1',
  },
  'sourceRange': {
    'duration': Q.of(durSec).toJson(),
    'start': Q.of(srcStartSec).toJson(),
  },
  'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
  'timelineRange': {
    'duration': Q.of(durSec).toJson(),
    'start': Q.of(startSec).toJson(),
  },
  'trackId': trackId,
  'version': '1',
};

Map<String, dynamic> _trackJson(
  String id,
  int order,
  List<Map<String, dynamic>> items, {
  String kind = 'video',
  String? busId,
}) => {
  'busId': busId,
  'id': id,
  'items': items,
  'kind': kind,
  'locked': false,
  'muted': false,
  'name': kind == 'video' ? 'V${order + 1}' : (kind == 'audio' ? 'A1' : 'C1'),
  'order': order,
  'sequenceId': _seqId,
  'solo': false,
  'syncLock': false,
  'targeted': false,
};

Map<String, dynamic> _constOpacityCurveCfg(double value) => {
  'curve': {
    'opacity': KeyframeTrack(
      property: 'opacity',
      schema: AnimatedPropertySchema.registered('opacity'),
      keys: [BezierKeyframe(time: 0.0, value: value)],
    ).toJson(),
  },
};

Map<String, dynamic> _docMaskEffect(
  String id,
  String clipId, {
  bool enabled = true,
}) => {
  'id': id,
  'version': '1',
  'owner': {'kind': 'clip', 'id': clipId},
  'type': 'mask',
  'pluginVersion': '1.0.0',
  'enabled': enabled,
  'parameters': {
    'blobHash': _maskHashA,
    'transform': [1, 0, 0, 1, 0, 0],
    'invert': false,
  },
  'keyframes': <dynamic>[],
  'extensions': <String, dynamic>{},
};

Map<String, dynamic> _baseDocJson({
  required int canvasWidth,
  required int canvasHeight,
  required int durationSec,
  int fpsNum = 10,
  List<num> backgroundRgba = const [0, 0, 0, 1],
  required List<Map<String, dynamic>> tracks,
  List<Map<String, dynamic>> effects = const [],
  List<Map<String, dynamic>> captions = const [],
  List<Map<String, dynamic>> linkGroups = const [],
  List<Map<String, dynamic>> selectionGroups = const [],
  bool includeMaskBlob = false,
  bool includeAudioStream = false,
}) => {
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
          'duration': Q.of(10).toJson(),
          'height': canvasHeight,
          'id': _streamId,
          'nominalFrameRate': {'d': 1, 'n': fpsNum},
          'pixelFormat': 'yuv420p',
          'profile': null,
          'rotationDeg': 0,
          'sampleRate': null,
          'startPTS': '0',
          'timeBase': {'d': 1000, 'n': '1'},
          'type': 'video',
          'variableFrameRate': false,
          'width': canvasWidth,
        },
        if (includeAudioStream)
          {
            'channelLayout': 'stereo',
            'channels': 2,
            'codec': 'aac',
            'color': null,
            'duration': Q.of(10).toJson(),
            'height': null,
            'id': _audioStreamId,
            'nominalFrameRate': null,
            'pixelFormat': null,
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': 48000,
            'startPTS': '0',
            'timeBase': {'d': 48000, 'n': '1'},
            'type': 'audio',
            'variableFrameRate': false,
            'width': null,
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
      'bytes': '1024',
      'hash': _hash,
      'mime': 'application/octet-stream',
      'packagePath': 'originals/${_hash.substring(7)}',
      'role': 'original',
    },
    if (includeMaskBlob)
      {
        'bytes': '16',
        'hash': _maskHashA,
        'mime': 'image/png',
        'packagePath': 'originals/${_maskHashA.substring(7)}',
        'role': 'mask',
      },
  ],
  'briefs': <dynamic>[],
  'captions': captions,
  'characters': <dynamic>[],
  'defaultFontRef': null,
  'effects': effects,
  'extensions': <String, dynamic>{},
  'fontRefs': <dynamic>[],
  'generationRecords': <dynamic>[],
  'imageDocuments': <dynamic>[],
  'linkGroups': linkGroups,
  'markers': <dynamic>[],
  'minReaderVersion': '2.0.0',
  'modelRefs': <dynamic>[],
  'namespace': {'appId': 'test', 'tenantId': 'local', 'workspaceId': 'test'},
  'projectId': 'gb1-pec-native-trans',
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
  'rootSequenceId': _seqId,
  'scenes': <dynamic>[],
  'schemaVersion': '2.0.0',
  'scripts': <dynamic>[],
  'selectionGroups': selectionGroups,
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
      'id': _seqId,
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
  'title': 'PEC Native Transition Grade Motion',
  'transitions': <dynamic>[],
};

ProjectDocument _applyNamedTransition(
  ProjectDocument base,
  String kind,
  String leftClipId,
  String rightClipId,
) {
  final half = Q.of(1, 2);
  EditOperation op;
  switch (kind) {
    case 'dissolve':
      op = SetDissolve(leftClipId, rightClipId, half, half);
      break;
    case 'wipe':
      op = SetWipeTransition(leftClipId, rightClipId, half, half);
      break;
    case 'push':
      op = SetPushTransition(leftClipId, rightClipId, half, half);
      break;
    case 'slide':
      op = SetSlideTransition(leftClipId, rightClipId, half, half);
      break;
    case 'dipToColor':
      op = SetDipToColorTransition(leftClipId, rightClipId, half, half);
      break;
    case 'irisWipe':
      op = SetIrisWipeTransition(leftClipId, rightClipId, half, half);
      break;
    case 'clockWipe':
      op = SetClockWipeTransition(leftClipId, rightClipId, half, half);
      break;
    case 'lumaWipe':
      op = SetLumaWipe(leftClipId, rightClipId, half, half, softness: 0.1);
      break;
    case 'zoom':
      op = SetZoomTransition(leftClipId, rightClipId, half, half);
      break;
    default:
      throw ArgumentError('Unknown transition: $kind');
  }
  return applyEdit(base, op, newId: () => 'tr-$kind', nextVersion: (_) => '2');
}

ProjectDocument _singleTrackTransitionDoc({
  int w = 8,
  int h = 8,
  String kind = 'dissolve',
  List<num> bg = const [0, 0, 0, 1],
  double? leftOpacity,
  double? rightOpacity,
  bool leftDocMask = false,
  bool leftDocMaskEnabled = true,
}) {
  final leftEffectIds = <String>[];
  final rightEffectIds = <String>[];
  final effects = <Map<String, dynamic>>[];

  if (leftDocMask) {
    leftEffectIds.add('dm-a');
    effects.add(_docMaskEffect('dm-a', 'clip-a', enabled: leftDocMaskEnabled));
  }
  final base = ProjectDocument.fromJson(
    _baseDocJson(
      canvasWidth: w,
      canvasHeight: h,
      durationSec: 2,
      backgroundRgba: bg,
      effects: effects,
      includeMaskBlob: leftDocMask,
      tracks: [
        _trackJson(_v1Id, 0, [
          _clipJson('clip-a', _v1Id, 0, 1, srcStartSec: 1, effectIds: leftEffectIds),
          _clipJson('clip-b', _v1Id, 1, 1, srcStartSec: 2, effectIds: rightEffectIds),
        ]),
      ],
    ),
  );
  var doc = base;
  if (leftOpacity != null) {
    doc = applyEdit(doc, SetClipOpacity('clip-a', leftOpacity), newId: () => 'op-a', nextVersion: (_) => '2');
  }
  if (rightOpacity != null) {
    doc = applyEdit(doc, SetClipOpacity('clip-b', rightOpacity), newId: () => 'op-b', nextVersion: (_) => '2');
  }
  return _applyNamedTransition(doc, kind, 'clip-a', 'clip-b');
}

ProjectDocument _dualTrackBottomTransitionDoc({
  int w = 8,
  int h = 8,
  String kind = 'dissolve',
  List<num> bg = const [0, 0, 0, 1],
  double? leftOpacity,
  bool leftDocMask = false,
  bool leftDocMaskEnabled = true,
}) {
  final leftEffectIds = <String>[];
  final effects = <Map<String, dynamic>>[];

  if (leftDocMask) {
    leftEffectIds.add('dm-bot-a');
    effects.add(_docMaskEffect('dm-bot-a', 'clip-bot-a', enabled: leftDocMaskEnabled));
  }
  final base = ProjectDocument.fromJson(
    _baseDocJson(
      canvasWidth: w,
      canvasHeight: h,
      durationSec: 2,
      backgroundRgba: bg,
      effects: effects,
      includeMaskBlob: leftDocMask,
      tracks: [
        _trackJson(_v1Id, 0, [
          _clipJson('clip-bot-a', _v1Id, 0, 1, srcStartSec: 1, effectIds: leftEffectIds),
          _clipJson('clip-bot-b', _v1Id, 1, 1, srcStartSec: 2),
        ]),
        _trackJson(_v2Id, 1, [
          _clipJson('clip-top', _v2Id, 0, 2, srcStartSec: 0),
        ]),
      ],
    ),
  );
  var doc = base;
  if (leftOpacity != null) {
    doc = applyEdit(doc, SetClipOpacity('clip-bot-a', leftOpacity), newId: () => 'op-bot-a', nextVersion: (_) => '2');
  }
  return _applyNamedTransition(doc, kind, 'clip-bot-a', 'clip-bot-b');
}

NormalizedTimelineSnapshot _snapshot({
  Map<String, Map<String, dynamic>>? grades,
  Map<String, Map<String, dynamic>>? motionMasks,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, Map<String, dynamic>>? retimes,
  Map<String, dynamic>? fixedProjectJson,
  List<Map<String, dynamic>> captionEntries = const [],
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: captionEntries,
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  clipColorGradesByClipId: grades,
  clipMotionMasksByClipId: motionMasks,
  clipAdjustmentLayersByClipId: adjustments,
  clipRetimeByClipId: retimes,
  fixedProjectJson: fixedProjectJson,
);

String _activeClipId(ProjectDocument doc) {
  final seq = (doc.toJson()['sequences'] as List).first as Map;
  for (final t in (seq['tracks'] as List).cast<Map>()) {
    if (t['kind'] != 'video') continue;
    for (final item in (t['items'] as List).cast<Map>()) {
      if (item['source'] != null) return item['id'] as String;
    }
  }
  return '';
}

void main() {
  test('T1: single-track CrossDissolve per-leg color grading exact pixel parity + pure-black left opacityQ16 != 65536 does not darken right leg', () async {
    final doc = _singleTrackTransitionDoc(w: 4, h: 4, kind: 'dissolve');
    final leftRaw = _solidRgba(4, 4, 180, 60, 40, 255);
    final rightRaw = _solidRgba(4, 4, 40, 90, 200, 255);

    S1ProgramCompositor makeComp(ProjectDocument d) => S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 4,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => d,
        previewDocumentAt: (_, _) async => _frame(4, 4, _solidRgba(4, 4, 110, 75, 120, 255)),
        previewIsolatedTransitionLegAt: (legDoc, _) async {
          final id = _activeClipId(legDoc);
          return _frame(4, 4, id == 'clip-a' ? leftRaw : rightRaw);
        },
      ).call,
    );

    final comp = makeComp(doc);
    final graph = TimelineVideoGraph(doc, allowSourceCanvasMismatch: true);
    final midTime = Q.of(1); // frame 10 at 10fps -> mixQ16 == 32768
    final midPt = graph.sampleFrame(midTime);

    final leftGradeCfg = {'lift': 0.15, 'gain': 1.2};
    final rightGradeCfg = {'creativeLut': 'warm'};
    final leftGraded = applyClipColorGradeToRgba8(
      leftRaw,
      ClipColorGradeSpec.fromProfessionalClipConfig(leftGradeCfg),
    );
    final rightGraded = applyClipColorGradeToRgba8(
      rightRaw,
      ClipColorGradeSpec.fromProfessionalClipConfig(rightGradeCfg),
    );

    Uint8List expectedOverBlack(Uint8List l, Uint8List r, int mixQ16) {
      final dissolved = composeDissolveCoverageLayer(
        width: 4,
        height: 4,
        left: l,
        right: r,
        mixQ16: mixQ16,
        rightOpacityQ16: 65536,
      );
      return composeVideoTrackStackLinearLightReference(
        width: 4,
        height: 4,
        layers: [LinearTrackStackLayer(rgba: dissolved, opacityQ16: 65536)],
        backgroundRgba8: const [0, 0, 0, 255],
      );
    }

    // 1) Left-only graded
    final leftOnly = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-a': leftGradeCfg}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(leftOnly.rgba, orderedEquals(expectedOverBlack(leftGraded, rightRaw, midPt.mixQ16)));

    // 2) Right-only graded
    final rightOnly = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-b': rightGradeCfg}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(rightOnly.rgba, orderedEquals(expectedOverBlack(leftRaw, rightGraded, midPt.mixQ16)));

    // 3) Both legs differently graded
    final bothGraded = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-a': leftGradeCfg, 'clip-b': rightGradeCfg}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(bothGraded.rgba, orderedEquals(expectedOverBlack(leftGraded, rightGraded, midPt.mixQ16)));

    // 4) Both identity -> fast path (uses previewDocumentAt)
    final bothId = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-a': const {}, 'clip-b': const {}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(bothId.rgba, orderedEquals(_solidRgba(4, 4, 110, 75, 120, 255)));

    // 5) Pure-black single track with left opacityQ16 == 32768 (0.5):
    // Left pre-attenuated by 0.5, right NOT darkened!
    final docHalfOp = _singleTrackTransitionDoc(
      w: 4,
      h: 4,
      kind: 'dissolve',
      leftOpacity: 0.5,
    );
    final compHalfOp = makeComp(docHalfOp);
    final graphHalf = TimelineVideoGraph(docHalfOp, allowSourceCanvasMismatch: true);
    for (final frameIdx in [6, 10, 14]) {
      final pt = graphHalf.sampleFrame(Q.of(frameIdx, 10));
      final actual = await compHalfOp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(grades: {'clip-a': leftGradeCfg}),
          deliveryFrameIndex: frameIdx,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final leftPreAtten = _attenuateAlpha(leftGraded, pt.opacityQ16 / 65536.0);
      final expected = expectedOverBlack(leftPreAtten, rightRaw, pt.mixQ16);
      expect(actual.rgba, orderedEquals(expected), reason: 'frame $frameIdx');
    }

    // 6) Wipe with left opacity 0.5 and opacity 0.0: right-exclusive pixels keep full brightness
    for (final leftOp in [0.5, 0.0]) {
      final docWipe = _singleTrackTransitionDoc(w: 4, h: 4, kind: 'wipe', leftOpacity: leftOp);
      final compWipe = makeComp(docWipe);
      final actual = await compWipe.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(grades: {'clip-a': leftGradeCfg}),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      // Left-to-right wipe at progress 0.5: x=0,1 is incoming (rightRaw), x=2,3 is outgoing (left)
      expect(actual.rgba[0], rightRaw[0], reason: 'right-exclusive pixel R at leftOp=$leftOp');
      expect(actual.rgba[1], rightRaw[1], reason: 'right-exclusive pixel G at leftOp=$leftOp');
      expect(actual.rgba[2], rightRaw[2], reason: 'right-exclusive pixel B at leftOp=$leftOp');
      if (leftOp == 0.0) {
        // Outgoing pixel x=3 should be black since leftOp == 0.0
        expect(actual.rgba[3 * 4], 0);
        expect(actual.rgba[3 * 4 + 1], 0);
        expect(actual.rgba[3 * 4 + 2], 0);
      }
    }
  });

  test('T2: single-track motion/mask per-leg independence + pure-black vs non-black left doc opacity × pro opacityFactor', () async {
    final leftRaw = _solidRgba(8, 8, 220, 40, 40, 255);
    final rightRaw = _solidRgba(8, 8, 40, 40, 220, 255);

    S1ProgramCompositor makeComp(ProjectDocument d) => S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => d,
        previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 128, 128, 128, 255)),
        previewIsolatedTransitionLegAt: (legDoc, _) async {
          final id = _activeClipId(legDoc);
          return _frame(8, 8, id == 'clip-a' ? leftRaw : rightRaw);
        },
      ).call,
    );

    final doc = _singleTrackTransitionDoc(w: 8, h: 8, kind: 'dissolve');
    final comp = makeComp(doc);

    // Left-only circular mask: corner (0,0) has left masked out (only right visible), center (4,4) has both
    final leftMask = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: {'clip-a': {'mask': 'circle'}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final centerIdx = (4 * 8 + 4) * 4;
    expect(leftMask.rgba[0], lessThan(leftMask.rgba[centerIdx])); // corner has less red than center
    expect(leftMask.rgba[2], greaterThan(100)); // corner still has blue from right leg

    // Right-only opacity curve (0.2) + translate
    final rightOpCfg = _constOpacityCurveCfg(0.2);
    final rightCurve = await comp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: {'clip-b': rightOpCfg}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Blue channel should be much lower than full-opacity right leg
    expect(rightCurve.rgba[centerIdx + 2], lessThan(leftMask.rgba[centerIdx + 2]));

    // Pure-black single track: left doc opacity 0.5 + pro opacity 0.5 -> left effective 0.25, right stays full!
    final leftProHalf = _constOpacityCurveCfg(0.5);
    final docBlackHalf = _singleTrackTransitionDoc(w: 8, h: 8, kind: 'wipe', leftOpacity: 0.5);
    final resBlack = await makeComp(docBlackHalf).composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: {'clip-a': leftProHalf}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // On wipe right-exclusive pixel (x=0), right leg is unattenuated (blue == 220)
    expect(resBlack.rgba[2], 220);

    // Non-black single track (deep blue bg) with same leftOpacity 0.5: whole layer gets point.opacityQ16 (0.5)!
    final docBlueHalf = _singleTrackTransitionDoc(
      w: 8,
      h: 8,
      kind: 'wipe',
      bg: const [10 / 255, 30 / 255, 120 / 255, 1],
      leftOpacity: 0.5,
    );
    final resBlue = await makeComp(docBlueHalf).composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: {'clip-a': leftProHalf}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // On non-black, whole layer opacity 0.5 blends right leg (40,40,220) with bg (10,30,120) -> B < 220
    expect(resBlue.rgba[2], lessThan(200));
  });

  test('T3: all 9 native transition types on single track support grade and motion/mask and differ from baseline', () async {
    const kinds = [
      'dissolve',
      'wipe',
      'push',
      'slide',
      'dipToColor',
      'irisWipe',
      'clockWipe',
      'lumaWipe',
      'zoom',
    ];
    final leftRaw = _solidRgba(8, 8, 200, 60, 40, 255);
    final rightRaw = _solidRgba(8, 8, 40, 180, 90, 255);

    for (final kind in kinds) {
      final doc = _singleTrackTransitionDoc(w: 8, h: 8, kind: kind);
      final comp = S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => doc,
          previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 120, 120, 120, 255)),
          previewIsolatedTransitionLegAt: (legDoc, _) async {
            final id = _activeClipId(legDoc);
            return _frame(8, 8, id == 'clip-a' ? leftRaw : rightRaw);
          },
        ).call,
      );

      // Use frame 8 (progress 0.3) so dipToColor (mid=0.5 is solid dip color) also shows active leg difference
      final frameIdx = kind == 'dipToColor' ? 8 : 10;
      final baseRes = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(),
          deliveryFrameIndex: frameIdx,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final gradedRes = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(grades: {'clip-a': {'lift': 0.2}, 'clip-b': {'creativeLut': 'warm'}}),
          deliveryFrameIndex: frameIdx,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final maskedRes = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(motionMasks: {'clip-a': {'mask': 'circle'}}),
          deliveryFrameIndex: frameIdx,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(gradedRes.rgba.length, 8 * 8 * 4, reason: kind);
      expect(gradedRes.rgba, isNot(orderedEquals(baseRes.rgba)), reason: 'grade $kind');
      expect(maskedRes.rgba, isNot(orderedEquals(baseRes.rgba)), reason: 'mask $kind');
    }
  });

  test('T4: multi-track bottom-track transition + upper overlay, non-black edge parity (letterbox/transform/crop), pro mask, doc mask, and upper-track transparency regression', () async {
    const deepBlue = [10 / 255, 30 / 255, 120 / 255, 1.0];

    // 1) Bottom track dissolve with grade + shape mask, upper track semi-transparent green
    final docDual = _dualTrackBottomTransitionDoc(w: 8, h: 8, kind: 'dissolve', bg: deepBlue);
    final compDual = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => docDual,
        previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
        previewLayerDocumentAt: (layerDoc, _) async {
          final id = _activeClipId(layerDoc);
          if (id == 'clip-top') return _frame(8, 8, _solidRgba(8, 8, 0, 200, 0, 128));
          if (id == 'clip-bot-a') return _frame(8, 8, _framedCoverageRgba(8, 8, 2, 200, 40, 40));
          return _frame(8, 8, _framedCoverageRgba(8, 8, 2, 40, 40, 200));
        },
      ).call,
    );

    // Grade-only (no pro mask, no doc mask) with transparent outer border (simulating static transform/crop)
    // AND letterbox (4x8 source into 8x8 canvas): outer border MUST become opaque black before upper layer!
    final compEdges = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => docDual,
        previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
        previewLayerDocumentAt: (layerDoc, _) async {
          final id = _activeClipId(layerDoc);
          // Transparent upper layer so bottom track is directly observable
          if (id == 'clip-top') return _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 0));
          // 4x8 source (letterbox pads x=0,1 and x=6,7) with 1px inner border alpha=0 (static crop/transform)
          if (id == 'clip-bot-a') return _frame(4, 8, _framedCoverageRgba(4, 8, 1, 200, 40, 40));
          return _frame(4, 8, _framedCoverageRgba(4, 8, 1, 40, 40, 200));
        },
      ).call,
    );

    final gradeOnlyEdges = await compEdges.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-bot-a': {'inputLutData': {'cubeText': _liftBlackCube}}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Corner pixel (0,0) is in letterbox region -> MUST be opaque black [0,0,0,255] (NOT lifted, NOT deepBlue!)
    expect(gradeOnlyEdges.rgba.sublist(0, 4), [0, 0, 0, 255]);
    // Top-center pixel (4,0) is inside source frame but in static crop/transform transparent border -> opaque black!
    final topMid = (0 * 8 + 4) * 4;
    expect(gradeOnlyEdges.rgba.sublist(topMid, topMid + 4), [0, 0, 0, 255]);

    // Adding pro circular shape mask on both legs: outside circle reveals deepBlue, inside circle keeps static border black
    final proMasked = await compEdges.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(
          grades: {'clip-bot-a': {'lift': 0.1}},
          motionMasks: {
            'clip-bot-a': {'mask': 'circle'},
            'clip-bot-b': {'mask': 'circle'},
          },
        ),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Corner (0,0) is letterbox (padAlpha 255 happens AFTER pro mask -> opaque black),
    // while pixel (2,0) is inside letterboxed source (x=0 of 4x8) and outside circle -> reveals deepBlue!
    // Check a pixel inside source [x in 2..5] near top-left of circle (2,0):
    final p20 = (0 * 8 + 2) * 4;
    expect(proMasked.rgba[p20 + 2], greaterThan(100), reason: 'pro shape mask outside reveals deepBlue');

    // Bottom track left opacityQ16 != 65536 applies whole-layer opacity over deepBlue
    final docDualHalf = _dualTrackBottomTransitionDoc(w: 8, h: 8, kind: 'dissolve', bg: deepBlue, leftOpacity: 0.5);
    final compDualHalf = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => docDualHalf,
        previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
        previewLayerDocumentAt: (layerDoc, _) async {
          final id = _activeClipId(layerDoc);
          if (id == 'clip-top') return _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 0));
          return _frame(8, 8, _solidRgba(8, 8, 200, 0, 0, 255));
        },
      ).call,
    );
    final halfRes = await compDualHalf.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-bot-a': {'lift': 0.05}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Blue channel must pick up deepBlue background through 0.5 layer opacity
    expect(halfRes.rgba[2], greaterThan(60));

    // Doc mask parity: left leg has active doc mask (reveals deepBlue outside mask), right has none (opaque black edge)
    final docWithMask = _dualTrackBottomTransitionDoc(w: 8, h: 8, kind: 'wipe', bg: deepBlue, leftDocMask: true, leftDocMaskEnabled: true);
    final docWithDisabledMask = _dualTrackBottomTransitionDoc(w: 8, h: 8, kind: 'wipe', bg: deepBlue, leftDocMask: true, leftDocMaskEnabled: false);

    Future<ProgramFramePixels> evalMaskDoc(ProjectDocument d) => S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => d,
        previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
        previewLayerDocumentAt: (layerDoc, _) async {
          final id = _activeClipId(layerDoc);
          if (id == 'clip-top') return _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 0));
          // Both legs have alpha=0 outer border
          return _frame(8, 8, _framedCoverageRgba(8, 8, 2, 200, 40, 40));
        },
      ).call,
    ).composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-bot-a': {'lift': 0.1}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );

    final activeMaskRes = await evalMaskDoc(docWithMask);
    // On wipe leftToRight at progress 0.5: x=7 is outgoing (left leg with active doc mask) -> reveals deepBlue!
    final rightEdge = (0 * 8 + 7) * 4;
    expect(activeMaskRes.rgba[rightEdge + 2], closeTo(120, 2));
    // x=0 is incoming (right leg with NO doc mask) -> opaque black!
    expect(activeMaskRes.rgba.sublist(0, 4), [0, 0, 0, 255]);

    // When left doc mask is disabled, left leg is treated as NO doc mask -> x=7 becomes opaque black!
    final disabledMaskRes = await evalMaskDoc(docWithDisabledMask);
    expect(disabledMaskRes.rgba.sublist(rightEdge, rightEdge + 4), [0, 0, 0, 255]);

    // Verify dual-track with non-empty semi-transparent upper track blends over bottom track
    final dualVisibleTop = await compDual.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-bot-a': {'lift': 0.1}}, motionMasks: {'clip-bot-b': {'mask': 'circle'}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(dualVisibleTop.rgba[1], greaterThan(100)); // green from semi-transparent upper track
  });

  test('T5: single-track non-black background edge parity, pro shape mask transparency, active doc mask, and black-lifting LUT keeps edges pure black', () async {
    const deepBlue = [10 / 255, 30 / 255, 120 / 255, 1.0];
    final doc = _singleTrackTransitionDoc(w: 8, h: 8, kind: 'dissolve', bg: deepBlue);

    // 1) Letterbox (4x8 -> 8x8) + static border alpha=0 + black-lifting LUT, no pro mask, no doc mask -> edges pure black!
    final compEdges = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
        previewIsolatedTransitionLegAt: (legDoc, _) async {
          final id = _activeClipId(legDoc);
          return _frame(4, 8, _framedCoverageRgba(4, 8, 1, id == 'clip-a' ? 180 : 60, 80, 100));
        },
      ).call,
    );
    final resLift = await compEdges.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-a': {'inputLutData': {'cubeText': _liftBlackCube}}, 'clip-b': {'inputLutData': {'cubeText': _liftBlackCube}}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    // Letterbox pixel (0,0) and static border pixel (4,0) MUST stay pure black [0,0,0,255]
    expect(resLift.rgba.sublist(0, 4), [0, 0, 0, 255]);
    final topMid = (0 * 8 + 4) * 4;
    expect(resLift.rgba.sublist(topMid, topMid + 4), [0, 0, 0, 255]);

    // 2) Pro circular shape mask on both legs (8x8 source) -> outside circle reveals deepBlue, inside static border stays black
    final comp8 = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
        previewIsolatedTransitionLegAt: (_, _) async => _frame(8, 8, _framedCoverageRgba(8, 8, 1, 200, 60, 60)),
      ).call,
    );
    final resMask = await comp8.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(motionMasks: {'clip-a': {'mask': 'circle'}, 'clip-b': {'mask': 'circle'}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(resMask.rgba[0], closeTo(10, 2));
    expect(resMask.rgba[1], closeTo(30, 2));
    expect(resMask.rgba[2], closeTo(120, 2));

    // 3) Active doc mask + grade on non-black single track -> outside doc mask reveals deepBlue
    final docMasked = _singleTrackTransitionDoc(w: 8, h: 8, kind: 'wipe', bg: deepBlue, leftDocMask: true);
    final compDocMasked = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => docMasked,
        previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
        previewIsolatedTransitionLegAt: (_, _) async => _frame(8, 8, _framedCoverageRgba(8, 8, 2, 200, 60, 60)),
      ).call,
    );
    final resDocMasked = await compDocMasked.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grades: {'clip-a': {'lift': 0.1}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final rightEdge = (0 * 8 + 7) * 4;
    expect(resDocMasked.rgba[rightEdge + 2], closeTo(120, 2));
  });

  test('T6: desktop live preview vs frozen fixedProjectJson offline export are byte-for-byte identical', () async {
    for (final doc in [
      _singleTrackTransitionDoc(w: 8, h: 8, kind: 'dissolve'),
      _dualTrackBottomTransitionDoc(w: 8, h: 8, kind: 'wipe'),
    ]) {
      final frozenJson = doc.toJson();
      Future<SourcePreviewFrame> sampleLeg(ProjectDocument legDoc, Q _) async {
        final id = _activeClipId(legDoc);
        if (id == 'clip-top') return _frame(8, 8, _solidRgba(8, 8, 0, 180, 0, 128));
        final isLeft = id.endsWith('-a');
        return _frame(8, 8, _solidRgba(8, 8, isLeft ? 210 : 40, 70, isLeft ? 50 : 200, 255));
      }

      final liveComp = S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => doc,
          previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
          previewIsolatedTransitionLegAt: sampleLeg,
          previewLayerDocumentAt: sampleLeg,
        ).call,
      );
      final exportComp = S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => throw StateError('must use fixedProjectJson'),
          previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
          previewIsolatedTransitionLegAt: sampleLeg,
          previewLayerDocumentAt: sampleLeg,
        ).call,
      );

      final isDual = (frozenJson['sequences'][0]['tracks'] as List).length > 1;
      final leftId = isDual ? 'clip-bot-a' : 'clip-a';
      final rightId = isDual ? 'clip-bot-b' : 'clip-b';
      final grades = {leftId: {'lift': 0.12}, rightId: {'creativeLut': 'warm'}};
      final masks = {leftId: {'mask': 'circle'}};

      final liveRes = await liveComp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(grades: grades, motionMasks: masks),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final exportRes = await exportComp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(grades: grades, motionMasks: masks, fixedProjectJson: frozenJson),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(exportRes.rgba, orderedEquals(liveRes.rgba));
    }
  });

  test('T7: fail-closed guards (missing coverageSampler, non-short-circuiting right-leg invalid LUT/mask, adjustment layer, retime)', () async {
    final singleDoc = _singleTrackTransitionDoc(w: 4, h: 4, kind: 'dissolve');
    final dualDoc = _dualTrackBottomTransitionDoc(w: 4, h: 4, kind: 'dissolve');

    // 1) Missing coverageSampler -> S5_TRACK_STACK_ADAPTER_UNAVAILABLE on single & bottom, grade & motion
    for (final entry in [
      (doc: singleDoc, clipId: 'clip-a'),
      (doc: dualDoc, clipId: 'clip-bot-a'),
    ]) {
      final compNoSampler = S1ProgramCompositor(
        canvasWidth: 4,
        canvasHeight: 4,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => entry.doc,
          previewDocumentAt: (_, _) async => _frame(4, 4, _solidRgba(4, 4, 80, 80, 80, 255)),
        ).call,
      );
      await expectLater(
        compNoSampler.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(grades: {entry.clipId: {'lift': 0.1}}),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'S5_TRACK_STACK_ADAPTER_UNAVAILABLE')),
      );
      await expectLater(
        compNoSampler.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(motionMasks: {entry.clipId: {'mask': 'circle'}}),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'S5_TRACK_STACK_ADAPTER_UNAVAILABLE')),
      );
    }

    // 2) Non-short-circuiting right-leg invalid LUT & invalid mask when left leg is non-identity
    final compWithSampler = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 4,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => singleDoc,
        previewDocumentAt: (_, _) async => _frame(4, 4, _solidRgba(4, 4, 80, 80, 80, 255)),
        previewIsolatedTransitionLegAt: (_, _) async => _frame(4, 4, _solidRgba(4, 4, 80, 80, 80, 255)),
      ).call,
    );
    await expectLater(
      compWithSampler.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(grades: {'clip-a': {'lift': 0.1}, 'clip-b': {'inputLutData': {'cubeText': 'NOT A CUBE'}}}),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_COLOR_GRADE_LUT_INVALID')),
    );
    await expectLater(
      compWithSampler.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(motionMasks: {'clip-a': {'mask': 'circle'}, 'clip-b': {'mask': 'invalid-shape'}}),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_MOTION_MASK_INVALID')),
    );

    // 3) Adjustment layer and reverse/freeze still fail-closed on single & bottom transitions
    for (final entry in [
      (doc: singleDoc, clipId: 'clip-a'),
      (doc: dualDoc, clipId: 'clip-bot-a'),
    ]) {
      final comp = S1ProgramCompositor(
        canvasWidth: 4,
        canvasHeight: 4,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => entry.doc,
          previewDocumentAt: (_, _) async => _frame(4, 4, _solidRgba(4, 4, 80, 80, 80, 255)),
          previewIsolatedTransitionLegAt: (_, _) async => _frame(4, 4, _solidRgba(4, 4, 80, 80, 80, 255)),
          previewLayerDocumentAt: (_, _) async => _frame(4, 4, _solidRgba(4, 4, 80, 80, 80, 255)),
        ).call,
      );
      await expectLater(
        comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: {
                entry.clipId: {'adjustment': true, 'lift': 1.0},
              },
            ),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED')),
      );
      await expectLater(
        comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(retimes: {entry.clipId: {'pecReverse': true}}),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_TRANSITION_UNSUPPORTED')),
      );
    }
  });

  test('T11 integration: single-track and bottom-track graded/masked transitions with linkGroups, selectionGroups, clipLocal & absolute captions succeed in both halves and burn captions ungraded', () async {
    ProjectDocument buildDoc({required bool multiTrack}) {
      final base = ProjectDocument.fromJson(
        _baseDocJson(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 2,
          includeAudioStream: true,
          tracks: [
            _trackJson(_v1Id, 0, [
              _clipJson('clip-a', _v1Id, 0, 1, srcStartSec: 1, linkGroupId: 'lg-a', selectionGroupId: 'sg-1'),
              _clipJson('clip-b', _v1Id, 1, 1, srcStartSec: 2, linkGroupId: 'lg-b', selectionGroupId: 'sg-1'),
            ]),
            if (multiTrack)
              _trackJson(_v2Id, 1, [
                _clipJson('clip-top', _v2Id, 0, 2, srcStartSec: 0),
              ]),
            _trackJson(
              _a1Id,
              multiTrack ? 2 : 1,
              [
                _clipJson('aud-a', _a1Id, 0, 1, srcStartSec: 1, streamId: _audioStreamId, linkGroupId: 'lg-a'),
                _clipJson('aud-b', _a1Id, 1, 1, srcStartSec: 2, streamId: _audioStreamId, linkGroupId: 'lg-b'),
              ],
              kind: 'audio',
              busId: 'bus-master',
            ),
            _trackJson(_c1Id, multiTrack ? 3 : 2, const [], kind: 'caption'),
          ],
          linkGroups: [
            {
              'id': 'lg-a',
              'anchorClipId': 'clip-a',
              'syncPolicy': 'preserve',
              'members': [
                {'clipId': 'clip-a', 'offset': Q.of(0).toJson()},
                {'clipId': 'aud-a', 'offset': Q.of(0).toJson()},
              ],
            },
            {
              'id': 'lg-b',
              'anchorClipId': 'clip-b',
              'syncPolicy': 'preserve',
              'members': [
                {'clipId': 'clip-b', 'offset': Q.of(0).toJson()},
                {'clipId': 'aud-b', 'offset': Q.of(0).toJson()},
              ],
            },
          ],
          selectionGroups: [
            {
              'id': 'sg-1',
              'memberClipIds': ['clip-a', 'clip-b'],
            },
          ],
          captions: [
            {
              'id': 'cap-left',
              'version': '1',
              'trackId': _c1Id,
              'timelineRange': {'start': Q.of(1, 2).toJson(), 'duration': Q.of(1, 2).toJson()},
              'language': 'en',
              'text': 'Left',
              'speakerId': null,
              'styleEffectId': null,
              'anchor': {
                'kind': 'clipLocal',
                'clipId': 'clip-a',
                'range': {'start': Q.of(1, 2).toJson(), 'duration': Q.of(1, 2).toJson()},
              },
              'words': <dynamic>[],
              'manualFields': <String>[],
            },
            {
              'id': 'cap-right',
              'version': '1',
              'trackId': _c1Id,
              'timelineRange': {'start': Q.of(1).toJson(), 'duration': Q.of(1, 2).toJson()},
              'language': 'en',
              'text': 'Right',
              'speakerId': null,
              'styleEffectId': null,
              'anchor': {
                'kind': 'clipLocal',
                'clipId': 'clip-b',
                'range': {'start': Q.of(0).toJson(), 'duration': Q.of(1, 2).toJson()},
              },
              'words': <dynamic>[],
              'manualFields': <String>[],
            },
            {
              'id': 'cap-abs',
              'version': '1',
              'trackId': _c1Id,
              'timelineRange': {'start': Q.of(3, 2).toJson(), 'duration': Q.of(1, 2).toJson()},
              'language': 'en',
              'text': 'Abs',
              'speakerId': null,
              'styleEffectId': null,
              'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
              'words': <dynamic>[],
              'manualFields': <String>[],
            },
          ],
        ),
      );
      return _applyNamedTransition(base, 'dissolve', 'clip-a', 'clip-b');
    }

    for (final multiTrack in [false, true]) {
      final doc = buildDoc(multiTrack: multiTrack);
      final beforeJson = jsonEncode(doc.toJson());

      Future<SourcePreviewFrame> sampleLeg(ProjectDocument legDoc, Q _) async {
        final id = _activeClipId(legDoc);
        if (id == 'clip-top') return _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 0));
        return _frame(8, 8, _solidRgba(8, 8, id == 'clip-a' ? 180 : 60, 80, 100, 255));
      }

      // Coverage mask that paints pixel (0,0) full opaque caption white
      CaptionGlyphCoverage capCov({
        required CaptionCanvas canvas,
        required String captionId,
        required CaptionMotionFrame motion,
        required String text,
      }) {
        final cov = Uint8List(canvas.widthPx * canvas.heightPx);
        cov[0] = 255;
        return CaptionGlyphCoverage(
          width: canvas.widthPx,
          height: canvas.heightPx,
          coverage: cov,
          originX: 0,
          originY: 0,
          fillR: 255,
          fillG: 255,
          fillB: 255,
        );
      }

      final liveComp = S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => doc,
          previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
          previewIsolatedTransitionLegAt: sampleLeg,
          previewLayerDocumentAt: sampleLeg,
        ).call,
        sequenceFps: FrameRate(10, 1),
        coverageForCaption: capCov,
      );

      final noCapJson = jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>;
      noCapJson['captions'] = <dynamic>[];
      final noCapDoc = ProjectDocument.fromJson(noCapJson);
      final liveCompNoBurn = S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => noCapDoc,
          previewDocumentAt: (_, _) async => _frame(8, 8, _solidRgba(8, 8, 0, 0, 0, 255)),
          previewIsolatedTransitionLegAt: sampleLeg,
          previewLayerDocumentAt: sampleLeg,
        ).call,
        coverageForCaption: null,
      );
      final docCaptionEntries = (doc.toJson()['captions'] as List)
          .cast<Map>()
          .map((c) => Map<String, dynamic>.from(c))
          .toList();

      // Evaluate BOTH first half (frame 8, time=0.8 < right.tlStart=1.0) and second half (frame 12, time=1.2 >= 1.0)
      for (final frameIdx in [8, 12]) {
        final gradedNoCap = await liveCompNoBurn.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              grades: {'clip-a': {'lift': 0.15}},
              motionMasks: {'clip-b': {'mask': 'circle'}},
            ),
            deliveryFrameIndex: frameIdx,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final gradedWithCap = await liveComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              grades: {'clip-a': {'lift': 0.15}},
              motionMasks: {'clip-b': {'mask': 'circle'}},
              captionEntries: docCaptionEntries,
            ),
            deliveryFrameIndex: frameIdx,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        // Pixel (0,0) has caption burned over ungraded (white 255,255,255)
        expect(gradedWithCap.rgba[0], 255, reason: 'multi=$multiTrack f=$frameIdx');
        expect(gradedWithCap.rgba[1], 255, reason: 'multi=$multiTrack f=$frameIdx');
        expect(gradedWithCap.rgba[2], 255, reason: 'multi=$multiTrack f=$frameIdx');
        // Pixel (4,4) untouched by caption matches no-burn output
        final mid = (4 * 8 + 4) * 4;
        expect(gradedWithCap.rgba.sublist(mid, mid + 4), orderedEquals(gradedNoCap.rgba.sublist(mid, mid + 4)));

        // Frozen export matches live preview byte-for-byte
        final exportRes = await liveComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              grades: {'clip-a': {'lift': 0.15}},
              motionMasks: {'clip-b': {'mask': 'circle'}},
              captionEntries: docCaptionEntries,
              fixedProjectJson: doc.toJson(),
            ),
            deliveryFrameIndex: frameIdx,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(exportRes.rgba, orderedEquals(gradedWithCap.rgba));
      }

      // Original project JSON completely untouched
      expect(jsonEncode(doc.toJson()), beforeJson);
    }
  });
}
