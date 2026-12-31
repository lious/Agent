import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show ClipColorGradeSpec, S1NativeCpuFrameSource;
import 'package:test/test.dart';

const _invertCube = '''
TITLE "invert"
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _inputRangeCube = '''
TITLE "range"
LUT_3D_INPUT_RANGE 0.0 1.0
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _mixed1d3dCube = '''
TITLE "mixed"
LUT_1D_SIZE 16
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _dupKeywordsCube = '''
TITLE "a"
TITLE "b"
LUT_3D_SIZE 4
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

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
  'effects': <dynamic>[],
  'extensions': <String, dynamic>{},
  'fontRefs': <dynamic>[],
  'generationRecords': <dynamic>[],
  'imageDocuments': <dynamic>[],
  'linkGroups': <dynamic>[],
  'markers': <dynamic>[],
  'minReaderVersion': '2.0.0',
  'modelRefs': <dynamic>[],
  'namespace': {'appId': 'test', 'tenantId': 'local', 'workspaceId': 'test'},
  'projectId': 'gb1-pec-fixture',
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
  'title': 'GB1 PEC Fixture',
  'transitions': <dynamic>[],
});

Map<String, dynamic> _trackJson(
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
  int canvasWidth = 4,
  int canvasHeight = 4,
  List<num> backgroundRgba = const [0, 0, 0, 1],
  bool withDissolve = false,
}) {
  final base = _buildDoc(
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    durationSec: withDissolve ? 2 : 1,
    backgroundRgba: backgroundRgba,
    tracks: [
      _trackJson(
        _v1Id,
        0,
        withDissolve
            ? [_clipJson('clip-a', _v1Id, 0, 1), _clipJson('clip-b', _v1Id, 1, 1)]
            : [_clipJson('clip-a', _v1Id, 0, 1)],
      ),
    ],
  );
  if (!withDissolve) return base;
  var serial = 1;
  return applyEdit(
    base,
    SetDissolve('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
    newId: () => 'tr-${serial++}',
    nextVersion: (_) => '${++serial}',
  );
}

ProjectDocument _dualTrackDoc({
  int canvasWidth = 4,
  int canvasHeight = 2,
  String? upperTransitionKind,
  bool bottomDissolve = false,
}) {
  final base = _buildDoc(
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    durationSec: 2,
    tracks: [
      _trackJson(
        _v1Id,
        0,
        bottomDissolve
            ? [
                _clipJson('clip-bot-a', _v1Id, 0, 1),
                _clipJson('clip-bot-b', _v1Id, 1, 1),
              ]
            : [_clipJson('clip-bot', _v1Id, 0, 2)],
      ),
      _trackJson(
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
  }
  return doc;
}

NormalizedTimelineSnapshot _snapshot(
  Map<String, Map<String, dynamic>>? clipColorGrades,
) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  clipColorGradesByClipId: clipColorGrades,
);

String _firstClipId(ProjectDocument doc) {
  final tracks = (doc.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
  final vt = tracks.firstWhere((t) => t['kind'] == 'video');
  return ((vt['items'] as List).first as Map)['id'] as String;
}

void main() {
  test('T1: S1ProgramCompositor.composePixels matches applyClipColorGradeToRgba8 for LUT+wheels+HSL+curves, warm, and contrast', () async {
    final doc = _singleTrackDoc(canvasWidth: 2, canvasHeight: 2);
    final srcRgba = Uint8List.fromList([40, 120, 210, 255, 180, 90, 30, 255, 64, 200, 110, 255, 220, 45, 160, 255]);
    final compositor = S1ProgramCompositor(
      canvasWidth: 2,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (_, _) async => _frame(2, 2, srcRgba),
      ).call,
    );

    final configs = <Map<String, dynamic>>[
      {
        'inputLutData': {'cubeText': _invertCube},
        'creativeLut': 'warm',
        'lift': 0.06,
        'gammaR': 0.15,
        'hue': 18.0,
        'saturation': 1.2,
        'lumaCurvePoints': [
          {'x': 0.0, 'y': 0.0},
          {'x': 0.5, 'y': 0.62},
          {'x': 1.0, 'y': 1.0},
        ],
      },
      {'rgbCurve': 'contrast'},
      {'outputLut': 'warm'},
    ];

    for (final cfg in configs) {
      final spec = ClipColorGradeSpec.fromProfessionalClipConfig(cfg);
      expect(spec.isIdentity, isFalse);
      final expected = applyClipColorGradeToRgba8(srcRgba, spec);
      final composed = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot({'clip-a': cfg}),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(composed.rgba, orderedEquals(expected));
    }
  });

  test('T4: letterbox black bars and G15 non-black background are not tinted by positive lift', () async {
    final smallSrc = _solidRgba(4, 2, 50, 60, 70, 255);
    final grade = {'clip-a': {'lift': 0.25}};

    final blackDoc = _singleTrackDoc(canvasWidth: 4, canvasHeight: 4);
    final blackCompositor = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 4,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => blackDoc,
        previewDocumentAt: (_, _) async => _frame(4, 2, smallSrc),
      ).call,
    );
    final blackOut = await blackCompositor.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grade),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(blackOut.rgba.sublist(0, 4), [0, 0, 0, 255]);
    expect(blackOut.rgba.sublist(3 * 4 * 4, 3 * 4 * 4 + 4), [0, 0, 0, 255]);
    expect(blackOut.rgba[4 * 4], greaterThan(50));

    final bgDoc = _singleTrackDoc(
      canvasWidth: 4,
      canvasHeight: 4,
      backgroundRgba: [16 / 255, 32 / 255, 48 / 255, 1],
    );
    final bgCompositor = S1ProgramCompositor(
      canvasWidth: 4,
      canvasHeight: 4,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => bgDoc,
        previewDocumentAt: (_, _) async => _frame(4, 2, smallSrc),
        previewLayerDocumentAt: (_, _) async => _frame(4, 2, smallSrc),
      ).call,
    );
    final bgOut = await bgCompositor.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(grade),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(bgOut.rgba.sublist(0, 4), [16, 32, 48, 255]);
    expect(bgOut.rgba.sublist(3 * 4 * 4, 3 * 4 * 4 + 4), [16, 32, 48, 255]);
    expect(bgOut.rgba[4 * 4], greaterThan(50));
  });

  test('T5: multi-track transparent layer preserves alpha and upper-track dissolve/wipe grades both legs independently', () async {
    final dualDoc = _dualTrackDoc(canvasWidth: 2, canvasHeight: 2);
    final botRgba = Uint8List.fromList([100, 100, 100, 255, 100, 100, 100, 255, 100, 100, 100, 255, 100, 100, 100, 255]);
    final topRgba = Uint8List.fromList([40, 80, 120, 255, 40, 80, 120, 0, 40, 80, 120, 255, 40, 80, 120, 0]);
    final dualComp = S1ProgramCompositor(
      canvasWidth: 2,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => dualDoc,
        previewDocumentAt: (d, _) async =>
            _frame(2, 2, _firstClipId(d) == 'clip-bot' ? botRgba : topRgba),
        previewLayerDocumentAt: (d, _) async =>
            _frame(2, 2, _firstClipId(d) == 'clip-bot' ? botRgba : topRgba),
      ).call,
    );

    final botGrade = {'liftR': 0.15};
    final topGrade = {'creativeLut': 'warm'};
    final out = await dualComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot({'clip-bot': botGrade, 'clip-top': topGrade}),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final expectedTop = applyClipColorGradeToRgba8(
      topRgba,
      ClipColorGradeSpec.fromProfessionalClipConfig(topGrade),
    );
    final expectedBot = applyClipColorGradeToRgba8(
      botRgba,
      ClipColorGradeSpec.fromProfessionalClipConfig(botGrade),
    );
    expect(out.rgba.sublist(0, 4), expectedTop.sublist(0, 4));
    expect(out.rgba.sublist(4, 8), expectedBot.sublist(4, 8));

    // Upper-track crossDissolve and wipe at mid-transition (fps=10, cut=1.0s, frame=10 -> t=1.0s).
    for (final kind in ['crossDissolve', 'wipe']) {
      final transDoc = _dualTrackDoc(
        canvasWidth: 4,
        canvasHeight: 2,
        upperTransitionKind: kind,
      );
      final legRgba = _solidRgba(4, 2, 100, 100, 100, 255);
      final comp = S1ProgramCompositor(
        canvasWidth: 4,
        canvasHeight: 2,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => transDoc,
          previewDocumentAt: (_, _) async => _frame(4, 2, legRgba),
          previewLayerDocumentAt: (_, _) async => _frame(4, 2, legRgba),
        ).call,
      );
      final ungraded = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(null),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final leftOnly = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot({'clip-top-a': {'liftR': 0.18}}),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final rightOnly = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot({'clip-top-b': {'liftB': 0.18}}),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final both = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot({
            'clip-top-a': {'liftR': 0.18},
            'clip-top-b': {'liftB': 0.18},
          }),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(leftOnly.rgba, isNot(orderedEquals(ungraded.rgba)));
      expect(rightOnly.rgba, isNot(orderedEquals(ungraded.rgba)));
      expect(both.rgba, isNot(orderedEquals(leftOnly.rgba)));
      expect(both.rgba, isNot(orderedEquals(rightOnly.rgba)));
    }
  });

  test('T6: single-track and bottom-track native transitions refuse S5_TRACK_STACK_ADAPTER_UNAVAILABLE without coverageSampler and compose per-leg grades with coverageSampler', () async {
    final singleTrans = _singleTrackDoc(
      canvasWidth: 2,
      canvasHeight: 2,
      withDissolve: true,
    );
    final compNoSampler = S1ProgramCompositor(
      canvasWidth: 2,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => singleTrans,
        previewDocumentAt: (_, _) async =>
            _frame(2, 2, _solidRgba(2, 2, 80, 80, 80, 255)),
      ).call,
    );

    final ok = await compNoSampler.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot({'clip-a': {'lift': 0.0}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(ok.rgba.length, 2 * 2 * 4);

    for (final cfg in [
      {'clip-a': {'lift': 0.1}},
      {'clip-b': {'creativeLut': 'warm'}},
    ]) {
      await expectLater(
        compNoSampler.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(cfg),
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

    final compWithSampler = S1ProgramCompositor(
      canvasWidth: 2,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => singleTrans,
        previewDocumentAt: (_, _) async =>
            _frame(2, 2, _solidRgba(2, 2, 80, 80, 80, 255)),
        previewIsolatedTransitionLegAt: (_, _) async =>
            _frame(2, 2, _solidRgba(2, 2, 80, 80, 80, 255)),
      ).call,
    );
    final gradedSingle = await compWithSampler.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot({'clip-a': {'lift': 0.15}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(gradedSingle.rgba, isNot(orderedEquals(ok.rgba)));

    final dualBottom = _dualTrackDoc(
      canvasWidth: 2,
      canvasHeight: 2,
      bottomDissolve: true,
    );
    final dualComp = S1ProgramCompositor(
      canvasWidth: 2,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => dualBottom,
        previewDocumentAt: (_, _) async =>
            _frame(2, 2, _solidRgba(2, 2, 80, 80, 80, 255)),
        previewLayerDocumentAt: (doc, _) async {
          final isTop = doc.toJson().toString().contains('clip-top');
          return _frame(2, 2, _solidRgba(2, 2, 80, 80, 80, isTop ? 128 : 255));
        },
      ).call,
    );
    final dualUngraded = await dualComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot(const {}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final dualGraded = await dualComp.composePixels(
      ProgramCompositorInput(
        snapshot: _snapshot({'clip-bot-b': {'rgbCurve': 'contrast'}}),
        deliveryFrameIndex: 10,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(dualGraded.rgba, isNot(orderedEquals(dualUngraded.rgba)));
  });

  test('T7: compositor throws CLIP_COLOR_GRADE_LUT_INVALID on bad cubeText and evaluates prefab-accepted cube variants', () async {
    final doc = _singleTrackDoc(canvasWidth: 2, canvasHeight: 2);
    final src = Uint8List.fromList([40, 120, 210, 255, 180, 90, 30, 255, 64, 200, 110, 255, 220, 45, 160, 255]);
    final comp = S1ProgramCompositor(
      canvasWidth: 2,
      canvasHeight: 2,
      nativeFrameSource: S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (_, _) async => _frame(2, 2, src),
      ).call,
    );

    await expectLater(
      comp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot({
            'clip-a': {
              'inputLutData': {'cubeText': 'corrupt cube'},
            },
          }),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'CLIP_COLOR_GRADE_LUT_INVALID',
        ),
      ),
    );

    final ref = applyClipColorGradeToRgba8(
      src,
      ClipColorGradeSpec.fromProfessionalClipConfig({
        'inputLutData': {'cubeText': _invertCube},
      }),
    );
    for (final variant in [_inputRangeCube, _mixed1d3dCube, _dupKeywordsCube]) {
      final out = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot({
            'clip-a': {
              'inputLutData': {'cubeText': variant},
            },
          }),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(out.rgba, orderedEquals(ref));
    }
  });
}
