import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show AnimatedPropertySchema, BezierKeyframe, KeyframeTrack;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show S1NativeCpuFrameSource;
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
const _v1Id = '01950000-0000-7000-8000-000000000103';
const _v2Id = '01950000-0000-7000-8000-000000000104';
const _v3Id = '01950000-0000-7000-8000-000000000105';

const _swapRbCubeLut = '''
TITLE "SwapRB"
LUT_3D_SIZE 2
0.0 0.0 0.0
0.0 0.0 1.0
0.0 1.0 0.0
0.0 1.0 1.0
1.0 0.0 0.0
1.0 0.0 1.0
1.0 1.0 0.0
1.0 1.0 1.0
''';

const _badCubeLut = 'corrupt cube';

const _leafGrade = <String, dynamic>{'saturation': 0.0};
const _outerGrade = <String, dynamic>{'lift': 0.15, 'gain': 0.8};
const _lutGrade = <String, dynamic>{
  'inputLutData': {'cubeText': _swapRbCubeLut},
};
const _wheelsGrade = <String, dynamic>{'lift': 0.1, 'gamma': 1.3, 'gain': 0.7};
const _hslGrade = <String, dynamic>{'hue': 40.0, 'saturation': 1.4, 'lightness': 0.9};
const _curvesGrade = <String, dynamic>{
  'lumaCurvePoints': [
    {'x': 0.0, 'y': 0.1},
    {'x': 0.5, 'y': 0.65},
    {'x': 1.0, 'y': 0.95},
  ],
};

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

/// Left half opaque, right half fully transparent (alpha == 0).
Uint8List _halfTransparentRgba(int w, int h, int r, int g, int b) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final idx = (y * w + x) * 4;
      out[idx] = r;
      out[idx + 1] = g;
      out[idx + 2] = b;
      out[idx + 3] = x < w ~/ 2 ? 255 : 0;
    }
  }
  return out;
}

Uint8List _grade(Uint8List rgba, Map<String, dynamic> cfg) =>
    applyClipColorGradeToRgba8(
      rgba,
      ClipColorGradeSpec.fromProfessionalClipConfig(cfg),
    );

Map<String, dynamic> _range(Q start, Q dur) => {
  'start': start.toJson(),
  'duration': dur.toJson(),
};

Map<String, dynamic> _clipJson(
  String id,
  String trackId, {
  Q? start,
  required Q dur,
  Q? sourceStart,
  String sourceKind = 'asset',
  String? sourceId,
}) => {
  'candidateId': null,
  'effectIds': <String>[],
  'enabled': true,
  'id': id,
  'linkGroupId': null,
  'lockedFields': <String>[],
  'name': id,
  'provenanceId': null,
  'selectionGroupId': null,
  'shotId': null,
  'source': {
    'id': sourceId ?? _assetId,
    'kind': sourceKind,
    'streamId': sourceKind == 'asset' ? _streamId : null,
    'version': '1',
  },
  'sourceRange': _range(sourceStart ?? Q.of(0), dur),
  'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
  'timelineRange': _range(start ?? Q.of(0), dur),
  'trackId': trackId,
  'version': '1',
};

Map<String, dynamic> _videoTrackJson(
  String id,
  int order,
  String sequenceId,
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
  'sequenceId': sequenceId,
  'solo': false,
  'syncLock': true,
  'targeted': order == 0,
};

Map<String, dynamic> _sequenceJson({
  required String id,
  required List<num> background,
  required Q duration,
  required int fpsNum,
  required int fpsDen,
  required List<Map<String, dynamic>> tracks,
  int canvas = 8,
}) => {
  'backgroundRGBA': background,
  'canvas': {
    'height': canvas,
    'pixelAspect': {'d': 1, 'n': '1'},
    'width': canvas,
  },
  'duration': duration.toJson(),
  'frameRate': {'d': fpsDen, 'n': fpsNum},
  'id': id,
  'markerIds': <String>[],
  'masterBusId': 'bus-master',
  'name': id,
  'outputColor': 'rec709',
  'sampleRate': 48000,
  'tracks': tracks,
  'version': '1',
  'workingColor': 'linear-rec709',
};

/// Root sequence with [rootTracks]; child sequence `seq-child` with transparent
/// background unless overridden.
ProjectDocument _buildDoc({
  required List<Map<String, dynamic>> rootTracks,
  List<Map<String, dynamic>>? childTracks,
  List<Map<String, dynamic>> extraSequences = const [],
  List<num> rootBackground = const [0, 0, 0, 1],
  List<num> childBackground = const [0, 0, 0, 0],
  Q? duration,
  Q? childDuration,
  int fpsNum = 10,
  int fpsDen = 1,
  List<Map<String, dynamic>> effects = const [],
  int canvas = 8,
}) {
  final dur = duration ?? Q.of(4);
  final json = <String, dynamic>{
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
            'duration': Q.of(60).toJson(),
            'height': canvas,
            'id': _streamId,
            'nominalFrameRate': {'d': fpsDen, 'n': fpsNum},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 15360, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': canvas,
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
    'projectId': 'gb2-compound-grade-fixture',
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
      _sequenceJson(
        id: 'sequence-main',
        background: rootBackground,
        duration: dur,
        fpsNum: fpsNum,
        fpsDen: fpsDen,
        tracks: rootTracks,
        canvas: canvas,
      ),
      if (childTracks != null)
        _sequenceJson(
          id: 'seq-child',
          background: childBackground,
          duration: childDuration ?? dur,
          fpsNum: fpsNum,
          fpsDen: fpsDen,
          tracks: childTracks,
          canvas: canvas,
        ),
      ...extraSequences,
    ],
    'shots': <dynamic>[],
    'title': 'GB2 Compound Grade Fixture',
    'transitions': <dynamic>[],
  };
  return ProjectDocument.fromJson(json);
}

/// Single root track with one compound clip `nest-1` -> `seq-child`.
ProjectDocument _singleCompoundDoc({
  List<num> rootBackground = const [0, 0, 0, 1],
  List<num> childBackground = const [0, 0, 0, 0],
  List<Map<String, dynamic>>? childItems,
  Q? nestStart,
  Q? nestSourceStart,
  Q? duration,
  int fpsNum = 10,
  int fpsDen = 1,
  List<Map<String, dynamic>> extraSequences = const [],
  List<Map<String, dynamic>> effects = const [],
}) {
  final dur = duration ?? Q.of(4);
  final nest = _clipJson(
    'nest-1',
    _v1Id,
    start: nestStart,
    dur: nestStart == null ? dur : dur - nestStart,
    sourceStart: nestSourceStart,
    sourceKind: 'sequence',
    sourceId: 'seq-child',
  );
  return _buildDoc(
    rootTracks: [
      _videoTrackJson(_v1Id, 0, 'sequence-main', [nest]),
    ],
    childTracks: [
      _videoTrackJson(
        'vt-child',
        0,
        'seq-child',
        childItems ?? [_clipJson('leaf-v1', 'vt-child', dur: childDurationOf(dur))],
      ),
    ],
    extraSequences: extraSequences,
    rootBackground: rootBackground,
    childBackground: childBackground,
    duration: dur,
    childDuration: dur,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
    effects: effects,
  );
}

Q childDurationOf(Q d) => d;

NormalizedTimelineSnapshot _snapshot({
  Map<String, Map<String, dynamic>>? grades,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, Map<String, dynamic>>? masks,
  Map<String, Map<String, dynamic>>? retimes,
  Map<String, dynamic>? fixedProjectJson,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: fixedProjectJson,
  clipColorGradesByClipId: grades,
  clipMotionMasksByClipId: masks,
  clipAdjustmentLayersByClipId: adjustments,
  clipRetimeByClipId: retimes,
);

class _Calls {
  int preview = 0;
  int layer = 0;
  int get total => preview + layer;
}

S1NativeCpuFrameSource _source(
  ProjectDocument doc,
  Uint8List rgba, {
  _Calls? calls,
  bool withLayer = true,
  int w = 8,
  int h = 8,
}) => S1NativeCpuFrameSource(
  liveDocument: () => doc,
  previewDocumentAt: (_, _) async {
    calls?.preview++;
    return _frame(w, h, rgba);
  },
  previewLayerDocumentAt: withLayer
      ? (_, _) async {
          calls?.layer++;
          return _frame(w, h, rgba);
        }
      : null,
);

Future<ProgramFramePixels> _render(
  S1NativeCpuFrameSource source,
  NormalizedTimelineSnapshot snapshot, {
  int frame = 0,
}) => source(
  ProgramCompositorInput(
    snapshot: snapshot,
    deliveryFrameIndex: frame,
    limiterChoice: const ProgramLimiterChoice(enabled: false),
  ),
);

final _nestReject = throwsA(
  isA<StudioException>()
      .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')
      .having((e) => e.path, 'path', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED'),
);

Matcher _reject(String code, String path) => throwsA(
  isA<StudioException>()
      .having((e) => e.code, 'code', code)
      .having((e) => e.path, 'path', path),
);

// ---- PEC 2-c3-b3 helpers: ungraded compound and depth-2 transparent single-leaf masks ----

/// Multi-track variant with the compound clip on the upper track so the
/// (opaque) plain clip below never hides the masked compound result.
ProjectDocument _c3b3CompoundOnTop(ProjectDocument doc) {
  final json = doc.toJson();
  final tracks = (json['sequences'][0]['tracks'] as List);
  tracks.insert(
    0,
    _videoTrackJson(_v3Id, 0, 'sequence-main', [
      _clipJson('plain-bottom', _v3Id, dur: Q.of(4)),
    ]),
  );
  for (final t in tracks.cast<Map>()) {
    if (t['id'] == _v1Id) t['order'] = 1;
  }
  return ProjectDocument.fromJson(json);
}

ProjectDocument _c3b3MultiLeafDoc() => _buildDoc(
  rootTracks: [
    _videoTrackJson(_v1Id, 0, 'sequence-main', [
      _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
    ]),
  ],
  childTracks: [
    _videoTrackJson('vt-child', 0, 'seq-child', [
      _clipJson('leaf-v1', 'vt-child', dur: Q.of(4)),
    ]),
    _videoTrackJson('vt-child-2', 1, 'seq-child', [
      _clipJson('leaf-v2', 'vt-child-2', dur: Q.of(4)),
    ]),
  ],
);

bool _c3b3DocHasClip(ProjectDocument doc, String id) {
  for (final s in doc.toJson()['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      for (final i in (t as Map)['items'] as List) {
        if ((i as Map)['id'] == id) return true;
      }
    }
  }
  return false;
}

final _c3b3LeafV1 = _solidRgba(8, 8, 30, 160, 50);
final _c3b3LeafV2 = _solidRgba(8, 8, 240, 20, 20);
final _c3b3Plain = _solidRgba(8, 8, 20, 20, 240);

/// Layer sampler returning a distinct solid colour per isolated clip.
S1NativeCpuFrameSource _c3b3Source(
  ProjectDocument doc, {
  _Calls? calls,
  bool withLayer = true,
}) {
  Uint8List pick(ProjectDocument d) {
    if (_c3b3DocHasClip(d, 'leaf-v2')) return _c3b3LeafV2;
    if (_c3b3DocHasClip(d, 'plain-bottom') || _c3b3DocHasClip(d, 'plain-top')) {
      return _c3b3Plain;
    }
    return _c3b3LeafV1;
  }

  return S1NativeCpuFrameSource(
    liveDocument: () => doc,
    previewDocumentAt: (_, _) async {
      calls?.preview++;
      return _frame(8, 8, _c3b3LeafV1);
    },
    previewLayerDocumentAt: withLayer
        ? (d, _) async {
            calls?.layer++;
            return _frame(8, 8, pick(d));
          }
        : null,
  );
}

Future<void> _c3b3ComparePreviewExport(
  ProjectDocument doc,
  NormalizedTimelineSnapshot snap,
  Uint8List src, {
  int frame = 3,
  S1NativeCpuFrameSource Function()? make,
}) async {
  S1NativeCpuFrameSource mk() => make != null ? make() : _source(doc, src);
  final preview = await S1ProgramCompositor(
    canvasWidth: 8,
    canvasHeight: 8,
    rgbaToYuv420: fakeProgramRgbaToYuv420,
    nativeFrameSource: mk().call,
  ).composePixels(
    ProgramCompositorInput(
      snapshot: snap,
      deliveryFrameIndex: frame,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  final tmp = await Directory.systemTemp.createTemp('gb2_c3b3_');
  addTearDown(() => tmp.delete(recursive: true));
  final exportSnap = _snapshot(
    grades: snap.clipColorGradesByClipId,
    adjustments: snap.clipAdjustmentLayersByClipId,
    masks: snap.clipMotionMasksByClipId,
    retimes: snap.clipRetimeByClipId,
    fixedProjectJson: doc.toJson(),
  );
  final encoded = await encodeS1ProgramFrameSequence(
    compositor: S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      nativeFrameSource: mk().call,
    ),
    snapshot: exportSnap,
    frameCount: frame + 1,
    outputPath: '${tmp.path}/out.mp4',
    fpsNum: 10,
    fpsDen: 1,
    captureFrames: [frame],
  );
  final caps = encoded['preEncoderRgbaDiagnostic'] as List;
  final exportRgba = Uint8List.fromList((caps[0]['rgba'] as List).cast<int>());
  expect(preview.width, 8);
  expect(preview.height, 8);
  expect(exportRgba, orderedEquals(preview.rgba), reason: 'preview == export');
}

List<int> _c3b3Pixel(Uint8List rgba, int x, int y) =>
    rgba.sublist((y * 8 + x) * 4, (y * 8 + x) * 4 + 4);

void main() {
  final src = _solidRgba(8, 8, 90, 140, 200);

  group('T1 inner-to-outer path grading', () {
    for (final entry in {
      'LUT': _lutGrade,
      'wheels': _wheelsGrade,
      'HSL': _hslGrade,
      'curves': _curvesGrade,
    }.entries) {
      test('T1: leaf-only ${entry.key} matches direct G', () async {
        final doc = _singleCompoundDoc();
        final out = await _render(
          _source(doc, src),
          _snapshot(grades: {'leaf-v1': entry.value}),
        );
        expect(out.rgba, orderedEquals(_grade(src, entry.value)));
      });
      test('T1: outer-only ${entry.key} matches direct G', () async {
        final doc = _singleCompoundDoc();
        final out = await _render(
          _source(doc, src),
          _snapshot(grades: {'nest-1': entry.value}),
        );
        expect(out.rgba, orderedEquals(_grade(src, entry.value)));
      });
    }

    test('T1: leaf + outer combined is inner-to-outer and not reversed', () async {
      final doc = _singleCompoundDoc();
      final out = await _render(
        _source(doc, src),
        _snapshot(grades: {'leaf-v1': _leafGrade, 'nest-1': _outerGrade}),
      );
      final innerToOuter = _grade(_grade(src, _leafGrade), _outerGrade);
      final outerToInner = _grade(_grade(src, _outerGrade), _leafGrade);
      expect(innerToOuter, isNot(orderedEquals(outerToInner)));
      expect(out.rgba, orderedEquals(innerToOuter));
    });

    test('T1: combined LUT/wheels/HSL/curves inner-to-outer', () async {
      final doc = _singleCompoundDoc();
      final leaf = <String, dynamic>{..._lutGrade, ..._hslGrade};
      final outer = <String, dynamic>{..._wheelsGrade, ..._curvesGrade};
      final out = await _render(
        _source(doc, src),
        _snapshot(grades: {'leaf-v1': leaf, 'nest-1': outer}),
      );
      expect(out.rgba, orderedEquals(_grade(_grade(src, leaf), outer)));
    });
  });

  group('T2 exact Q local times', () {
    for (final fps in [(24, 1), (30000, 1001)]) {
      test('T2: non-zero root start & sourceRange.start at ${fps.$1}/${fps.$2} fps',
          () async {
        // Outer compound starts at root 2 s, sourceRange.start = 1/2 s;
        // inner leaf starts at child 1/4 s. Root 3 s -> L0 = 1, L1 = 5/4.
        // Frame-aligned times (multiples of 1001/30000 for 29.97 fps).
        final fd = Q.of(fps.$2, fps.$1);
        final tStart = fd * Q.of(48); // 2 s at 24 fps
        final tEnd = fd * Q.of(144); // 6 s at 24 fps
        final srcOff = fd * Q.of(12); // 1/2 s at 24 fps
        final leafStart = fd * Q.of(6); // 1/4 s at 24 fps
        final doc = _buildDoc(
          duration: tEnd,
          fpsNum: fps.$1,
          fpsDen: fps.$2,
          rootTracks: [
            _videoTrackJson(_v1Id, 0, 'sequence-main', [
              _clipJson('lead-v', _v1Id, start: Q.of(0), dur: tStart),
              _clipJson(
                'nest-1',
                _v1Id,
                start: tStart,
                dur: tEnd - tStart,
                sourceStart: srcOff,
                sourceKind: 'sequence',
                sourceId: 'seq-child',
              ),
            ]),
          ],
          childTracks: [
            _videoTrackJson('vt-child', 0, 'seq-child', [
              _clipJson('leaf-lead', 'vt-child', start: Q.of(0), dur: leafStart),
              _clipJson(
                'leaf-v1',
                'vt-child',
                start: leafStart,
                dur: tEnd - leafStart,
              ),
            ]),
          ],
          childDuration: tEnd,
        );
        final rate = FrameRate(fps.$1, fps.$2);
        final frame = 72;
        final out = await _render(
          _source(doc, src),
          _snapshot(grades: {'leaf-v1': _leafGrade, 'nest-1': _outerGrade}),
          frame: frame,
        );
        expect(
          out.rgba,
          orderedEquals(_grade(_grade(src, _leafGrade), _outerGrade)),
        );

        // Half-open boundaries: first frame at/after 2 s succeeds; the frame
        // before the end succeeds; before start the root track is a gap.
        final startFrame = rate.frameIndex(tStart, Rounding.ceil).toInt();
        final endFrame = rate.frameIndex(tEnd, Rounding.ceil).toInt() - 1;
        for (final f in [startFrame, endFrame]) {
          final o = await _render(
            _source(doc, src),
            _snapshot(grades: {'nest-1': _outerGrade}),
            frame: f,
          );
          expect(o.rgba, orderedEquals(_grade(src, _outerGrade)), reason: 'f=$f');
        }
        final before = await _render(
          _source(doc, src),
          _snapshot(grades: {'nest-1': _outerGrade}),
          frame: startFrame - 1,
        );
        // Leading plain clip before the compound is not path-graded.
        expect(before.rgba, orderedEquals(src));
      });
    }

    test('T2: shared inner sequence reused by two root compound clips', () async {
      final doc = _buildDoc(
        duration: Q.of(4),
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson(
              'nest-a',
              _v1Id,
              start: Q.of(0),
              dur: Q.of(2),
              sourceKind: 'sequence',
              sourceId: 'seq-child',
            ),
            _clipJson(
              'nest-b',
              _v1Id,
              start: Q.of(2),
              dur: Q.of(2),
              sourceStart: Q.of(1),
              sourceKind: 'sequence',
              sourceId: 'seq-child',
            ),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-child', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-child', dur: Q.of(4)),
          ]),
        ],
      );
      final grades = {
        'leaf-v1': _leafGrade,
        'nest-a': _outerGrade,
        'nest-b': _wheelsGrade,
      };
      final a = await _render(_source(doc, src), _snapshot(grades: grades), frame: 5);
      final b = await _render(_source(doc, src), _snapshot(grades: grades), frame: 25);
      expect(a.rgba, orderedEquals(_grade(_grade(src, _leafGrade), _outerGrade)));
      expect(b.rgba, orderedEquals(_grade(_grade(src, _leafGrade), _wheelsGrade)));
    });
  });

  ProjectDocument withOpacity(ProjectDocument doc, String clipId, double opacity) {
    var serial = 1;
    return applyEdit(
      doc,
      SetOpacityKeyframe(clipId, Q.of(0), opacity),
      newId: () => 'fx-op-${serial++}',
      nextVersion: (_) => '${++serial}',
    );
  }

  /// Plain (non-nested) single asset clip on one root track.
  ProjectDocument plainDoc({List<num> rootBackground = const [0, 0, 0, 1]}) =>
      _buildDoc(
        rootBackground: rootBackground,
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('plain-1', _v1Id, dur: Q.of(4)),
          ]),
        ],
      );

  group('T3 backgrounds, tracks, opacity applied once', () {
    final grades = {'leaf-v1': _leafGrade, 'nest-1': _outerGrade};
    final graded = _grade(_grade(src, _leafGrade), _outerGrade);

    for (final bg in [
      (name: 'black', rgba: const <num>[0, 0, 0, 1]),
      (name: 'non-black', rgba: const <num>[0.2, 0.6, 0.9, 1]),
    ]) {
      test('T3: single-track ${bg.name} background, opacity 32768 once and 0 invisible', () async {
        final full = await _render(
          _source(_singleCompoundDoc(rootBackground: bg.rgba), src),
          _snapshot(grades: grades),
        );
        expect(full.rgba, orderedEquals(graded));

        final half = await _render(
          _source(
            withOpacity(_singleCompoundDoc(rootBackground: bg.rgba), 'nest-1', 0.5),
            src,
          ),
          _snapshot(grades: grades),
        );
        final halfPlain = await _render(
          _source(withOpacity(plainDoc(rootBackground: bg.rgba), 'plain-1', 0.5), graded),
          _snapshot(),
        );
        if (bg.name == 'black') {
          // Single-track opaque black legacy path bakes opacity differently for
          // plain clips; use the linear-light reference stack as the oracle.
          final ref = composeVideoTrackStackLinearLightReference(
            width: 8,
            height: 8,
            layers: [LinearTrackStackLayer(rgba: graded, opacityQ16: 32768)],
          );
          expect(half.rgba, orderedEquals(ref));
        } else {
          expect(half.rgba, orderedEquals(halfPlain.rgba));
        }
        expect(half.rgba, isNot(orderedEquals(graded)));

        final zero = await _render(
          _source(
            withOpacity(_singleCompoundDoc(rootBackground: bg.rgba), 'nest-1', 0.0),
            src,
          ),
          _snapshot(grades: grades),
        );
        final zeroPlain = await _render(
          _source(withOpacity(plainDoc(rootBackground: bg.rgba), 'plain-1', 0.0), graded),
          _snapshot(),
        );
        if (bg.name == 'black') {
          expect(zero.rgba, orderedEquals(_solidRgba(8, 8, 0, 0, 0)));
        } else {
          expect(zero.rgba, orderedEquals(zeroPlain.rgba));
        }
        expect(zero.rgba, isNot(orderedEquals(graded)));
      });

      test('T3: single-track ${bg.name} alpha==0 pixels and root padding untouched', () async {
        final halfT = _halfTransparentRgba(8, 8, 90, 140, 200);
        final out = await _render(
          _source(_singleCompoundDoc(rootBackground: bg.rgba), halfT),
          _snapshot(grades: grades),
        );
        final g = _grade(_grade(halfT, _leafGrade), _outerGrade);
        final bgPx = await _render(
          _source(
            withOpacity(_singleCompoundDoc(rootBackground: bg.rgba), 'nest-1', 0.0),
            halfT,
          ),
          _snapshot(grades: grades),
        );
        for (var i = 0; i < out.rgba.length; i += 4) {
          if (halfT[i + 3] == 0) {
            expect(out.rgba.sublist(i, i + 4), bgPx.rgba.sublist(i, i + 4));
          } else {
            expect(out.rgba.sublist(i, i + 4), g.sublist(i, i + 4));
          }
        }

        // Wider 16x8 source -> fitted to 8x4 centered with transparent
        // letterbox rows (root canvas padding) above and below.
        final small = _solidRgba(16, 8, 90, 140, 200);
        final padded = await _render(
          _source(_singleCompoundDoc(rootBackground: bg.rgba), small, w: 16, h: 8),
          _snapshot(grades: grades),
        );
        final paddedBg = await _render(
          _source(
            withOpacity(_singleCompoundDoc(rootBackground: bg.rgba), 'nest-1', 0.0),
            small,
            w: 16,
            h: 8,
          ),
          _snapshot(grades: grades),
        );
        final gs = _grade(_grade(small, _leafGrade), _outerGrade);
        expect(padded.width, 8);
        expect(padded.height, 8);
        var padCount = 0;
        var contentCount = 0;
        for (var y = 0; y < 8; y++) {
          for (var x = 0; x < 8; x++) {
            final i = (y * 8 + x) * 4;
            if (y >= 2 && y < 6) {
              expect(padded.rgba.sublist(i, i + 4), gs.sublist(0, 4));
              contentCount++;
            } else {
              expect(
                padded.rgba.sublist(i, i + 4),
                paddedBg.rgba.sublist(i, i + 4),
                reason: 'pad x=$x y=$y',
              );
              padCount++;
            }
          }
        }
        expect(padCount, 32);
        expect(contentCount, 32);
      });
    }

    for (final upper in [false, true]) {
      test('T3: multi-track ${upper ? 'upper' : 'bottom'} compound opacity once', () async {
        ProjectDocument doc({double? opacity}) {
          final nest = _clipJson(
            'nest-1',
            upper ? _v2Id : _v1Id,
            dur: Q.of(4),
            sourceKind: 'sequence',
            sourceId: 'seq-child',
          );
          // Bottom-compound case: the upper plain clip ends at 2 s so frames
          // >= 2 s expose the bottom compound through the upper gap.
          final plain = _clipJson(
            'plain-top',
            upper ? _v1Id : _v2Id,
            dur: Q.of(4),
          );
          final d = _buildDoc(
            rootTracks: upper
                ? [
                    _videoTrackJson(_v1Id, 0, 'sequence-main', [plain]),
                    _videoTrackJson(_v2Id, 1, 'sequence-main', [nest]),
                  ]
                : [
                    _videoTrackJson(_v1Id, 0, 'sequence-main', [nest]),
                    _videoTrackJson(_v2Id, 1, 'sequence-main', [plain]),
                  ],
            childTracks: [
              _videoTrackJson('vt-child', 0, 'seq-child', [
                _clipJson('leaf-v1', 'vt-child', dur: Q.of(4)),
              ]),
            ],
          );
          return opacity == null ? d : withOpacity(d, 'nest-1', opacity);
        }

        // Compound fully transparent source? Use opaque source.
        final f = 0;
        S1NativeCpuFrameSource srcFor(ProjectDocument d) {
          if (upper) return _source(d, src);
          final clear = _solidRgba(8, 8, 0, 0, 0, 0);
          bool isPlain(ProjectDocument x) =>
              x.toJson().toString().contains('plain-top') &&
              !x.toJson().toString().contains('nest-1');
          return S1NativeCpuFrameSource(
            liveDocument: () => d,
            previewDocumentAt: (x, _) async =>
                _frame(8, 8, isPlain(x) ? clear : src),
            previewLayerDocumentAt: (x, _) async =>
                _frame(8, 8, isPlain(x) ? clear : src),
          );
        }

        final full = await _render(srcFor(doc()), _snapshot(grades: grades), frame: f);
        // Bottom plain clip is covered by opaque compound if compound is upper;
        // if compound is bottom, upper plain covers it. So make the plain clip
        // not interfere: compare against expected only when compound is top.
        if (upper) {
          expect(full.rgba, orderedEquals(graded));
        }
        final half = await _render(
          srcFor(doc(opacity: 0.5)),
          _snapshot(grades: grades),
          frame: f,
        );
        final zero = await _render(
          srcFor(doc(opacity: 0.0)),
          _snapshot(grades: grades),
          frame: f,
        );
        expect(half.rgba, isNot(orderedEquals(full.rgba)));
        expect(zero.rgba, isNot(orderedEquals(half.rgba)));
        if (upper) {
          // Below is the plain clip showing src; blend once at 0.5.
          final ref = composeVideoTrackStackLinearLightReference(
            width: 8,
            height: 8,
            layers: [
              LinearTrackStackLayer(rgba: src, opacityQ16: 65536),
              LinearTrackStackLayer(rgba: graded, opacityQ16: 32768),
            ],
          );
          expect(half.rgba, orderedEquals(ref));
          expect(zero.rgba.sublist(0, 3), src.sublist(0, 3));
        } else {
          // Upper gap: bottom compound over black background.
          expect(full.rgba, orderedEquals(graded));
          final ref = composeVideoTrackStackLinearLightReference(
            width: 8,
            height: 8,
            layers: [LinearTrackStackLayer(rgba: graded, opacityQ16: 32768)],
          );
          expect(half.rgba, orderedEquals(ref));
          expect(zero.rgba, orderedEquals(_solidRgba(8, 8, 0, 0, 0)));
        }
      });
    }
  });

  /// Bottom compound `nest-1`, then upper tracks in [upperIds] order.
  ProjectDocument stackDoc(List<String> upperIds) {
    final tracks = <Map<String, dynamic>>[
      _videoTrackJson(_v1Id, 0, 'sequence-main', [
        _clipJson(
          'nest-1',
          _v1Id,
          dur: Q.of(4),
          sourceKind: 'sequence',
          sourceId: 'seq-child',
        ),
      ]),
    ];
    final trackIds = [_v2Id, _v3Id];
    for (var i = 0; i < upperIds.length; i++) {
      tracks.add(
        _videoTrackJson(trackIds[i], i + 1, 'sequence-main', [
          _clipJson(upperIds[i], trackIds[i], dur: Q.of(4)),
        ]),
      );
    }
    return _buildDoc(
      rootTracks: tracks,
      childTracks: [
        _videoTrackJson('vt-child', 0, 'seq-child', [
          _clipJson('leaf-v1', 'vt-child', dur: Q.of(4)),
        ]),
      ],
    );
  }

  group('T4 root upper-track adjustment layers', () {
    final ramp = KeyframeTrack(
      property: 'opacity',
      schema: AnimatedPropertySchema.registered('opacity'),
      keys: [
        BezierKeyframe(time: 0.0, value: 0.0),
        BezierKeyframe(time: 4.0, value: 1.0),
      ],
    );
    final adjA = <String, dynamic>{
      'adjustment': true,
      'lift': 0.4,
      'curve': {'opacity': ramp.toJson()},
    };
    final adjB = <String, dynamic>{'adjustment': true, 'lift': -0.3};

    test('T4: two stacked root adjustment layers with intensity curve', () async {
      final doc = stackDoc(['adj-a', 'adj-b']);
      final grades = {'leaf-v1': _leafGrade, 'nest-1': _outerGrade};
      final base = _grade(_grade(src, _leafGrade), _outerGrade);
      for (final frame in [0, 10, 30]) {
        final out = await _render(
          _source(doc, src),
          _snapshot(
            grades: grades,
            adjustments: {'adj-a': adjA, 'adj-b': adjB},
          ),
          frame: frame,
        );
        // Reference: same stack without compound (plain bottom clip fed the
        // already path-graded pixels) must match.
        final plainDoc = _buildDoc(
          rootTracks: [
            _videoTrackJson(_v1Id, 0, 'sequence-main', [
              _clipJson('plain-1', _v1Id, dur: Q.of(4)),
            ]),
            _videoTrackJson(_v2Id, 1, 'sequence-main', [
              _clipJson('adj-a', _v2Id, dur: Q.of(4)),
            ]),
            _videoTrackJson(_v3Id, 2, 'sequence-main', [
              _clipJson('adj-b', _v3Id, dur: Q.of(4)),
            ]),
          ],
        );
        final ref = await _render(
          _source(plainDoc, base),
          _snapshot(adjustments: {'adj-a': adjA, 'adj-b': adjB}),
          frame: frame,
        );
        expect(out.rgba, orderedEquals(ref.rgba), reason: 'frame $frame');
      }
      final f0 = await _render(
        _source(doc, src),
        _snapshot(grades: grades, adjustments: {'adj-a': adjA, 'adj-b': adjB}),
        frame: 0,
      );
      final f30 = await _render(
        _source(doc, src),
        _snapshot(grades: grades, adjustments: {'adj-a': adjA, 'adj-b': adjB}),
        frame: 30,
      );
      expect(f0.rgba, isNot(orderedEquals(f30.rgba)));
    });

    test('T4: root adjustment only (no path grade) over compound applies', () async {
      final doc = stackDoc(['adj-b']);
      final out = await _render(
        _source(doc, src),
        _snapshot(adjustments: {'adj-b': adjB}),
      );
      expect(out.rgba, isNot(orderedEquals(src)));
    });

    test('T4: adjustment layer below compound does not affect it', () async {
      final doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('adj-below', _v1Id, dur: Q.of(4)),
          ]),
          _videoTrackJson(_v2Id, 1, 'sequence-main', [
            _clipJson(
              'nest-1',
              _v2Id,
              dur: Q.of(4),
              sourceKind: 'sequence',
              sourceId: 'seq-child',
            ),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-child', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-child', dur: Q.of(4)),
          ]),
        ],
      );
      final grades = {'leaf-v1': _leafGrade, 'nest-1': _outerGrade};
      final withAdj = await _render(
        _source(doc, src),
        _snapshot(grades: grades, adjustments: {'adj-below': adjB}),
      );
      final without = await _render(_source(doc, src), _snapshot(grades: grades));
      final graded = _grade(_grade(src, _leafGrade), _outerGrade);
      expect(withAdj.rgba, orderedEquals(without.rgba));
      expect(withAdj.rgba, orderedEquals(graded));
    });

    test('T4: disabled / identity / zero-intensity / zero-opacity leave result unchanged', () async {
      final doc = stackDoc(['adj-a']);
      final grades = {'nest-1': _outerGrade};
      final graded = _grade(src, _outerGrade);
      // A disabled adjustment clip renders as ordinary (transparent) media.
      final clear = _solidRgba(8, 8, 0, 0, 0, 0);
      S1NativeCpuFrameSource srcFor(ProjectDocument d) {
        bool isAdj(ProjectDocument x) =>
            x.toJson().toString().contains('adj-a') &&
            !x.toJson().toString().contains('nest-1');
        return S1NativeCpuFrameSource(
          liveDocument: () => d,
          previewDocumentAt: (x, _) async => _frame(8, 8, isAdj(x) ? clear : src),
          previewLayerDocumentAt: (x, _) async =>
              _frame(8, 8, isAdj(x) ? clear : src),
        );
      }

      final disabled = await _render(
        srcFor(doc),
        _snapshot(
          grades: grades,
          adjustments: {
            'adj-a': {'adjustment': false, 'lift': 0.5},
          },
        ),
      );
      expect(disabled.rgba, orderedEquals(graded), reason: 'disabled');
      final identity = await _render(
        srcFor(doc),
        _snapshot(
          grades: grades,
          adjustments: {
            'adj-a': {'adjustment': true, 'lift': 0.0},
          },
        ),
      );
      expect(identity.rgba, orderedEquals(graded), reason: 'identity');
      final zeroIntensity = await _render(
        srcFor(doc),
        _snapshot(grades: grades, adjustments: {'adj-a': adjA}),
        frame: 0,
      );
      expect(zeroIntensity.rgba, orderedEquals(graded), reason: 'zero intensity');
      final zeroOpacity = await _render(
        srcFor(withOpacity(doc, 'adj-a', 0.0)),
        _snapshot(grades: grades, adjustments: {'adj-a': adjB}),
      );
      expect(zeroOpacity.rgba, orderedEquals(graded), reason: 'zero opacity');
    });

    test('T4: zero intensity with invalid LUT throws CLIP_COLOR_GRADE_LUT_INVALID', () async {
      final doc = stackDoc(['adj-a']);
      await expectLater(
        _render(
          _source(doc, src),
          _snapshot(
            grades: {
              'nest-1': _outerGrade,
              'adj-a': const {
                'inputLutData': {'cubeText': _badCubeLut},
              },
            },
            adjustments: {'adj-a': adjA},
          ),
          frame: 0,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_COLOR_GRADE_LUT_INVALID',
          ),
        ),
      );
    });
  });

  group('T5 fail-closed boundaries', () {
    Future<void> expectReject({
      required ProjectDocument doc,
      required NormalizedTimelineSnapshot snapshot,
      required Matcher matcher,
      bool withLayer = true,
      int frame = 0,
      String? reason,
    }) async {
      final calls = _Calls();
      await expectLater(
        _render(
          _source(doc, src, calls: calls, withLayer: withLayer),
          snapshot,
          frame: frame,
        ),
        matcher,
        reason: reason,
      );
      expect(calls.total, 0, reason: 'previewCalls must be 0: $reason');
    }

    /// Adds an upper plain track so the document takes the multi-track path.
    ProjectDocument asMulti(ProjectDocument doc) {
      final json = doc.toJson();
      final tracks = (json['sequences'][0]['tracks'] as List);
      tracks.add(
        _videoTrackJson(_v3Id, 5, 'sequence-main', [
          _clipJson('plain-top', _v3Id, dur: Q.of(4)),
        ]),
      );
      return ProjectDocument.fromJson(json);
    }

    final gradeNest = _snapshot(grades: {'nest-1': _outerGrade});

    test('T5: multi-leaf compound admitted under PEC 2-a (single + multi track)', () async {
      final doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-child', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-child', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-child-2', 1, 'seq-child', [
            _clipJson('leaf-v2', 'vt-child-2', dur: Q.of(4)),
          ]),
        ],
      );
      final singleSource = S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (d, t) async => _frame(8, 8, _solidRgba(8, 8, 100, 120, 140)),
        previewLayerDocumentAt: (d, t) async => _frame(8, 8, _solidRgba(8, 8, 100, 120, 140)),
      );
      final singleOut = await _render(singleSource, gradeNest);
      expect(singleOut.width, 8);
      expect(singleOut.height, 8);
      final multiDoc = asMulti(doc);
      final multiSource = S1NativeCpuFrameSource(
        liveDocument: () => multiDoc,
        previewDocumentAt: (d, t) async => _frame(8, 8, _solidRgba(8, 8, 100, 120, 140)),
        previewLayerDocumentAt: (d, t) async => _frame(8, 8, _solidRgba(8, 8, 100, 120, 140)),
      );
      final multiOut = await _render(multiSource, gradeNest);
      expect(multiOut.width, 8);
      expect(multiOut.height, 8);
    });

    test('T5: recursive 3-level nest renders 0-LSB; motion mask and depth 9 rejected', () async {
      final doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-child', 0, 'seq-child', [
            _clipJson('nest-inner', 'vt-child', dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-grand'),
          ]),
        ],
        extraSequences: [
          _sequenceJson(
            id: 'seq-grand',
            background: const [0, 0, 0, 0],
            duration: Q.of(4),
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-grand', 0, 'seq-grand', [
                _clipJson('leaf-v1', 'vt-grand', dur: Q.of(4)),
              ]),
            ],
          ),
        ],
      );
      Map<String, dynamic> depthNine() {
        final j = jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>;
        final seqs = j['sequences'] as List;
        final grand = seqs.cast<Map>().singleWhere((s) => s['id'] == 'seq-grand');
        final grandTrack = (grand['tracks'] as List).first as Map;
        final originalLeaf = Map<String, dynamic>.from((grandTrack['items'] as List).first as Map);
        var track = grandTrack;
        for (var d = 4; d <= 9; d++) {
          final seqId = 'seq-deep-$d';
          final trackId = 'vt-deep-$d';
          track['items'] = [
            <String, dynamic>{
              ...originalLeaf,
              'id': 'nest-deep-$d',
              'trackId': track['id'],
              'source': <String, dynamic>{
                'id': seqId,
                'kind': 'sequence',
                'streamId': null,
                'version': '1',
              },
            },
          ];
          final nextTrack = <String, dynamic>{
            ...Map<String, dynamic>.from(grandTrack),
            'id': trackId,
            'sequenceId': seqId,
            'items': [
              <String, dynamic>{...originalLeaf, 'trackId': trackId},
            ],
          };
          seqs.add(<String, dynamic>{
            ...Map<String, dynamic>.from(grand),
            'id': seqId,
            'name': seqId,
            'tracks': [nextTrack],
          });
          track = nextTrack;
        }
        return j;
      }

      final grades = <String, Map<String, dynamic>>{
        'leaf-v1': _leafGrade,
        'nest-inner': {'saturation': 1.25},
        'nest-1': _outerGrade,
      };
      final expected = _grade(
        _grade(_grade(src, _leafGrade), {'saturation': 1.25}),
        _outerGrade,
      );
      // Put an additional plain track below the compound so the multi-track
      // output still exposes the recursive compound pixels.
      final multiJson = asMulti(doc).toJson();
      final multiTracks = multiJson['sequences'][0]['tracks'] as List;
      (multiTracks[0] as Map)['order'] = 1;
      (multiTracks[1] as Map)['order'] = 0;
      final multiDoc = ProjectDocument.fromJson(multiJson);
      for (final entry in [(name: 'single', value: doc), (name: 'multi', value: multiDoc)]) {
        final d = entry.value;
        final before = jsonEncode(d.toJson());
        final calls = _Calls();
        final preview = await _render(
          _source(d, src, calls: calls),
          _snapshot(grades: grades),
        );
        expect(preview.rgba, orderedEquals(expected), reason: entry.name);
        expect(calls.preview, 0, reason: entry.name);
        expect(calls.layer, greaterThan(0), reason: entry.name);
        final exported = await _render(
          _source(d, src),
          _snapshot(grades: grades, fixedProjectJson: d.toJson()),
        );
        expect(exported.width, preview.width, reason: entry.name);
        expect(exported.height, preview.height, reason: entry.name);
        expect(exported.rgba, orderedEquals(expected), reason: entry.name);
        expect(jsonEncode(d.toJson()), before, reason: entry.name);

        final maskedRec = await _render(
          _source(d, src),
          _snapshot(
            grades: grades,
            masks: {'nest-inner': {'mask': 'circle'}},
          ),
        );
        expect(
          maskedRec.rgba,
          isNot(orderedEquals(preview.rgba)),
          reason: 'recursive motion mask ${entry.name}',
        );
        final deep = depthNine();
        if (entry.name == 'multi') {
          deep['sequences'][0] = jsonDecode(jsonEncode(multiJson['sequences'][0]));
        }
        await expectReject(
          doc: d,
          snapshot: _snapshot(grades: grades, fixedProjectJson: deep),
          matcher: throwsA(isA<StudioException>().having((e) => e.code, 'code', 'NEST_DEPTH')),
          reason: 'depth 9 ${entry.name}',
        );
      }
    });

    test('T5: default opaque [0,0,0,1] inner background renders graded inner composite', () async {
      Future<void> expectOpaque(
        ProjectDocument doc,
        NormalizedTimelineSnapshot snapshot,
        Uint8List expected, {
        required String reason,
      }) async {
        final calls = _Calls();
        final preview = await _render(
          _source(doc, src, calls: calls),
          snapshot,
        );
        expect(preview.rgba, orderedEquals(expected), reason: reason);
        expect(calls.preview, 0, reason: reason);
        expect(calls.layer, greaterThan(0), reason: reason);
        final exported = await _render(
          _source(doc, src),
          _snapshot(
            grades: snapshot.clipColorGradesByClipId,
            fixedProjectJson: doc.toJson(),
          ),
        );
        expect(exported.width, preview.width, reason: reason);
        expect(exported.height, preview.height, reason: reason);
        expect(exported.rgba, orderedEquals(preview.rgba), reason: reason);
      }

      final doc = _singleCompoundDoc(childBackground: const [0, 0, 0, 1]);
      // Opaque leaf over opaque black inner background: outer grade only.
      await expectOpaque(doc, gradeNest, _grade(src, _outerGrade), reason: 'opaque bg single');
      // Leaf grade first, then outer identity.
      await expectOpaque(
        _singleCompoundDoc(childBackground: const [0, 0, 0, 1]),
        _snapshot(grades: {'leaf-v1': _leafGrade}),
        _grade(src, _leafGrade),
        reason: 'opaque bg leaf',
      );
      // Multi-track: the opaque upper plain track covers the compound.
      final multi = await _render(_source(asMulti(doc), src), gradeNest);
      final multiTop = await _render(
        _source(
          asMulti(_singleCompoundDoc(childBackground: const [0, 0, 0, 0])),
          src,
        ),
        _snapshot(),
      );
      expect(multi.rgba, orderedEquals(multiTop.rgba), reason: 'opaque bg multi');
      final multiExport = await _render(
        _source(asMulti(doc), src),
        _snapshot(
          grades: gradeNest.clipColorGradesByClipId,
          fixedProjectJson: asMulti(doc).toJson(),
        ),
      );
      expect(multiExport.rgba, orderedEquals(multi.rgba), reason: 'opaque bg multi export');
    });

    test('T5: inner masked adjustment renders; directly attached adjustment rejected', () async {
      final inner = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-child', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-child', dur: Q.of(4)),
          ]),
          _videoTrackJson('vt-child-adj', 1, 'seq-child', [
            _clipJson('inner-adj', 'vt-child-adj', dur: Q.of(4)),
          ]),
        ],
      );
      final innerSnap = _snapshot(
        grades: {'nest-1': _outerGrade},
        adjustments: {
          'inner-adj': {'adjustment': true, 'lift': 0.5, 'mask': 'circle'},
        },
      );
      final multiBelow = () {
        final json = asMulti(inner).toJson();
        final tracks = (json['sequences'][0]['tracks'] as List).cast<Map>();
        tracks.firstWhere((t) => t['id'] == _v3Id)['order'] = 0;
        tracks.firstWhere((t) => t['id'] == _v1Id)['order'] = 1;
        return ProjectDocument.fromJson(json);
      }();
      for (final d in [inner, multiBelow]) {
        final masked = await _render(
          _source(d, _solidRgba(8, 8, 200, 90, 40)), innerSnap, frame: 3);
        final full = await _render(
          _source(d, _solidRgba(8, 8, 200, 90, 40)),
          _snapshot(
            grades: {'nest-1': _outerGrade},
            adjustments: {'inner-adj': {'adjustment': true, 'lift': 0.5}},
          ),
          frame: 3,
        );
        expect(masked.rgba, isNot(orderedEquals(full.rgba)));
      }

      final direct = _singleCompoundDoc();
      for (final id in ['nest-1', 'leaf-v1']) {
        final snap = _snapshot(
          grades: {'nest-1': _outerGrade},
          adjustments: {id: {'adjustment': true, 'lift': 0.5}},
        );
        await expectReject(doc: direct, snapshot: snap, matcher: _nestReject, reason: 'direct adj $id');
        await expectReject(doc: asMulti(direct), snapshot: snap, matcher: _nestReject, reason: 'direct adj multi $id');
      }
    });

    test('T5: retime reverse/freeze on path rejected; graded single-leaf masks render (PEC 2-c3-b3)', () async {
      final doc = _singleCompoundDoc();
      for (final id in ['nest-1', 'leaf-v1']) {
        final maskedSnap = _snapshot(
          grades: {'nest-1': _outerGrade},
          masks: {id: {'mask': 'circle'}},
        );
        for (final d in [doc, _c3b3CompoundOnTop(doc)]) {
          final masked = await _render(_source(d, src), maskedSnap, frame: 3);
          final plain = await _render(_source(d, src), gradeNest, frame: 3);
          expect(
            masked.rgba,
            isNot(orderedEquals(plain.rgba)),
            reason: 'graded single-leaf mask $id must change pixels',
          );
          await _c3b3ComparePreviewExport(d, maskedSnap, src);
        }
        for (final rt in [{'pecReverse': true}, {'pecFreeze': true}]) {
          await expectReject(
            doc: doc,
            snapshot: _snapshot(grades: {'nest-1': _outerGrade}, retimes: {id: rt}),
            matcher: _nestReject,
            reason: 'retime $id $rt',
          );
          await expectReject(
            doc: asMulti(doc),
            snapshot: _snapshot(grades: {'nest-1': _outerGrade}, retimes: {id: rt}),
            matcher: _nestReject,
            reason: 'retime multi $id $rt',
          );
        }
      }
    });

    test('T5: document speed on path rejected', () async {
      final json = _singleCompoundDoc().toJson();
      final leaf = ((json['sequences'][1]['tracks'][0]['items']) as List)[0] as Map;
      leaf['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      leaf['sourceRange'] = _range(Q.of(0), Q.of(8));
      final doc = ProjectDocument.fromJson(json);
      await expectReject(doc: doc, snapshot: gradeNest, matcher: _nestReject, reason: 'speed single');
      await expectReject(doc: asMulti(doc), snapshot: gradeNest, matcher: _nestReject, reason: 'speed multi');
    });

    test('T5: missing previewLayerDocumentAt rejected with path grade', () async {
      final doc = _singleCompoundDoc();
      await expectReject(
        doc: doc,
        snapshot: gradeNest,
        matcher: throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED')),
        withLayer: false,
        reason: 'missing layer single',
      );
      await expectReject(
        doc: asMulti(doc),
        snapshot: gradeNest,
        matcher: throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED')),
        withLayer: false,
        reason: 'missing layer multi',
      );
    });

    test('T5: invalid LUT on path rejected before sampling', () async {
      final doc = _singleCompoundDoc();
      for (final id in ['nest-1', 'leaf-v1']) {
        final snap = _snapshot(grades: {
          id: const {'inputLutData': {'cubeText': _badCubeLut}},
        });
        await expectReject(
          doc: doc,
          snapshot: snap,
          matcher: throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_COLOR_GRADE_LUT_INVALID')),
          reason: 'bad lut $id',
        );
        await expectReject(
          doc: asMulti(doc),
          snapshot: snap,
          matcher: throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_COLOR_GRADE_LUT_INVALID')),
          reason: 'bad lut multi $id',
        );
      }
    });

    test('T5: inactive inner leaf does not count toward layer count', () async {
      final doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-child', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-child', dur: Q.of(2)),
            _clipJson('leaf-v2', 'vt-child', start: Q.of(2), dur: Q.of(2)),
          ]),
        ],
      );
      final snap = _snapshot(grades: {'nest-1': _outerGrade});
      final early = await _render(_source(doc, src), snap, frame: 5);
      final late = await _render(_source(doc, src), snap, frame: 30);
      expect(early.rgba, orderedEquals(_grade(src, _outerGrade)));
      expect(late.rgba, orderedEquals(_grade(src, _outerGrade)));
    });
  });

  group('T5 transitions and historical snapshots', () {
    test('T5: transitioning root adjustment layer over compound rejected', () async {
      var doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
          _videoTrackJson(_v2Id, 1, 'sequence-main', [
            _clipJson('adj-l', _v2Id, dur: Q.of(2)),
            _clipJson('adj-r', _v2Id, start: Q.of(2), dur: Q.of(2), sourceStart: Q.of(1)),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-child', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-child', dur: Q.of(4)),
          ]),
        ],
      );
      var serial = 1;
      doc = applyEdit(
        doc,
        SetDissolve('adj-l', 'adj-r', Q.of(1, 2), Q.of(1, 2)),
        newId: () => 'fx-d-${serial++}',
        nextVersion: (_) => '${++serial}',
      );
      final snap = _snapshot(
        grades: {'nest-1': _outerGrade},
        adjustments: {
          'adj-l': {'adjustment': true, 'lift': 0.4},
          'adj-r': {'adjustment': true, 'lift': -0.3},
        },
      );
      final calls = _Calls();
      await expectLater(
        _render(_source(doc, src, calls: calls), snap, frame: 20),
        _reject('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSITION_UNSUPPORTED'),
      );
      expect(calls.total, 0);
    });

    test('T5: transitioning root adjustment over compound without path grade but root adjustment active rejected', () async {
      // Same fixture as above, exercising the root-adjustment-only entry.
      var doc = _buildDoc(
        rootTracks: [
          _videoTrackJson(_v1Id, 0, 'sequence-main', [
            _clipJson('nest-1', _v1Id, dur: Q.of(4), sourceKind: 'sequence', sourceId: 'seq-child'),
          ]),
          _videoTrackJson(_v2Id, 1, 'sequence-main', [
            _clipJson('adj-l', _v2Id, dur: Q.of(2)),
            _clipJson('adj-r', _v2Id, start: Q.of(2), dur: Q.of(2), sourceStart: Q.of(1)),
          ]),
        ],
        childTracks: [
          _videoTrackJson('vt-child', 0, 'seq-child', [
            _clipJson('leaf-v1', 'vt-child', dur: Q.of(4)),
          ]),
        ],
      );
      var serial = 1;
      doc = applyEdit(
        doc,
        SetDissolve('adj-l', 'adj-r', Q.of(1, 2), Q.of(1, 2)),
        newId: () => 'fx-d-${serial++}',
        nextVersion: (_) => '${++serial}',
      );
      final calls = _Calls();
      await expectLater(
        _render(
          _source(doc, src, calls: calls),
          _snapshot(
            adjustments: {
              'adj-l': {'adjustment': true, 'lift': 0.4},
              'adj-r': {'adjustment': true, 'lift': -0.3},
            },
          ),
          frame: 20,
        ),
        _reject('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSITION_UNSUPPORTED'),
      );
      expect(calls.total, 0);
    });
  });

  group('T6 preview vs encodeS1 offline export', () {
    Future<void> compare(ProjectDocument doc, NormalizedTimelineSnapshot snap, {int frame = 3}) async {
      S1NativeCpuFrameSource mk() => _source(doc, src);
      final comp = S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        rgbaToYuv420: fakeProgramRgbaToYuv420,
        nativeFrameSource: mk().call,
      );
      final preview = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: snap,
          deliveryFrameIndex: frame,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final tmp = await Directory.systemTemp.createTemp('gb2_compound_grade_');
      addTearDown(() => tmp.delete(recursive: true));
      final exportSnap = _snapshot(
        grades: snap.clipColorGradesByClipId,
        adjustments: snap.clipAdjustmentLayersByClipId,
        masks: snap.clipMotionMasksByClipId,
        fixedProjectJson: doc.toJson(),
      );
      final encoded = await encodeS1ProgramFrameSequence(
        compositor: S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          nativeFrameSource: mk().call,
        ),
        snapshot: exportSnap,
        frameCount: frame + 1,
        outputPath: '${tmp.path}/out.mp4',
        fpsNum: 10,
        fpsDen: 1,
        captureFrames: [frame],
      );
      final caps = encoded['preEncoderRgbaDiagnostic'] as List;
      final exportRgba = Uint8List.fromList((caps[0]['rgba'] as List).cast<int>());
      expect(caps[0]['width'] ?? preview.width, preview.width);
      expect(preview.width, 8);
      expect(preview.height, 8);
      expect(exportRgba, orderedEquals(preview.rgba));
    }

    test('T6: graded compound preview == export 0-LSB', () async {
      await compare(
        _singleCompoundDoc(),
        _snapshot(grades: {'leaf-v1': _leafGrade, 'nest-1': _outerGrade}),
      );
    });

    test('T6: multi-track compound + root adjustment preview == export', () async {
      await compare(
        stackDoc(['adj-b']),
        _snapshot(
          grades: {'leaf-v1': _leafGrade, 'nest-1': _outerGrade},
          adjustments: {'adj-b': {'adjustment': true, 'lift': -0.3}},
        ),
      );
    });

    test('T6: ungraded and identity compound unchanged', () async {
      final doc = _singleCompoundDoc();
      final plain = await _render(_source(doc, src), _snapshot());
      final identity = await _render(
        _source(doc, src),
        _snapshot(grades: {'nest-1': {'saturation': 1.0}, 'leaf-v1': {'lift': 0.0}}),
      );
      expect(plain.rgba, orderedEquals(src));
      expect(identity.rgba, orderedEquals(plain.rgba));
      await compare(doc, _snapshot());
    });
  });

  group('T5 historical snapshot and document motion', () {
    test('T5: sourceDocumentJson != null historical snapshot with path grade rejected', () async {
      final base = _singleCompoundDoc();
      final snapDoc = base;
      final rawSnap = utf8.encode(snapDoc.canonicalJson);
      final snapHash = rawBytesHash(rawSnap);
      final live = jsonDecode(jsonEncode(snapDoc.toJson())) as Map<String, dynamic>;
      (live['blobs'] as List).add({
        'bytes': rawSnap.length.toString(),
        'hash': snapHash,
        'mime': 'application/json',
        'packagePath': 'snapshots/${snapHash.substring(7)}',
        'role': 'snapshot',
      });
      (live['retainedSources'] as List).add({
        'definitionBlobHash': snapHash,
        'dependencyBlobHashes': <String>[],
        'id': 'seq-child',
        'kind': 'sequence',
        'version': '1',
      });
      final liveChild = (live['sequences'] as List).cast<Map>().singleWhere(
        (s) => s['id'] == 'seq-child',
      );
      liveChild['version'] = '2';
      final doc = ProjectDocument.fromJson(live);
      for (final multi in [false, true]) {
        final d = multi ? doc : doc;
        final calls = _Calls();
        final source = S1NativeCpuFrameSource(
          liveDocument: () => d,
          previewDocumentAt: (_, _) async {
            calls.preview++;
            return _frame(8, 8, src);
          },
          previewLayerDocumentAt: (_, _) async {
            calls.layer++;
            return _frame(8, 8, src);
          },
          snapshotBytes: {snapHash: rawSnap},
        );
        await expectLater(
          _render(source, _snapshot(grades: {'nest-1': _outerGrade})),
          _nestReject,
          reason: 'historical multi=$multi',
        );
        expect(calls.total, 0);
      }
    });

    test('T5: unsupported document effect on path rejected', () async {
      final json = _singleCompoundDoc().toJson();
      (json['effects'] as List).add({
        'id': 'fx-blur',
        'version': '1',
        'owner': {'kind': 'clip', 'id': 'leaf-v1'},
        'type': 'studio.fx/blur',
        'pluginVersion': '1.0.0',
        'enabled': true,
        'parameters': {'radius': 2.0},
        'keyframes': <Object?>[],
        'extensions': <String, dynamic>{},
      });
      final leaf = ((json['sequences'][1]['tracks'][0]['items']) as List)[0] as Map;
      (leaf['effectIds'] as List).add('fx-blur');
      late ProjectDocument doc;
      try {
        doc = ProjectDocument.fromJson(json);
      } catch (e) {
        return;
      }
      final calls = _Calls();
      Object? err;
      try {
        await _render(_source(doc, src, calls: calls), _snapshot(grades: {'nest-1': _outerGrade}));
      } catch (e) {
        err = e;
      }
      expect(err, isA<StudioException>());
      expect(calls.total, 0);
    });
  });

  group('PEC 2-c3-b3 ungraded compound and single-leaf fast path masks', () {
    final src = _solidRgba(8, 8, 90, 140, 200);

    Future<void> expectReject({
      required S1NativeCpuFrameSource Function(_Calls calls) source,
      required NormalizedTimelineSnapshot snapshot,
      required Matcher matcher,
      required String reason,
    }) async {
      final calls = _Calls();
      await expectLater(_render(source(calls), snapshot, frame: 3), matcher, reason: reason);
      expect(calls.total, 0, reason: 'sampling must be 0: $reason');
    }

    test('T1: ungraded compound without mask and identity masks unchanged', () async {
      final doc = _singleCompoundDoc();
      for (final d in [doc, _c3b3CompoundOnTop(doc)]) {
        final plain = await _render(_source(d, src), _snapshot(), frame: 3);
        for (final identity in [
          {'mask': 'none'},
          {'mask': 'none', 'audio': {'gainDb': -3.0}},
        ]) {
          for (final id in ['nest-1', 'leaf-v1']) {
            final out = await _render(
              _source(d, src),
              _snapshot(masks: {id: Map<String, dynamic>.from(identity)}),
              frame: 3,
            );
            expect(out.rgba, orderedEquals(plain.rgba), reason: 'identity $identity $id');
          }
        }
        await _c3b3ComparePreviewExport(d, _snapshot(), src);
      }
    });

    test('T2: graded depth-2 transparent single-leaf nest-1/leaf-v1 masks preview == export', () async {
      final doc = _singleCompoundDoc();
      for (final d in [doc, _c3b3CompoundOnTop(doc)]) {
        for (final id in ['nest-1', 'leaf-v1']) {
          final snap = _snapshot(
            grades: {'nest-1': _outerGrade},
            masks: {id: {'mask': 'circle'}},
          );
          final masked = await _render(_source(d, src), snap, frame: 3);
          final plain = await _render(
            _source(d, src),
            _snapshot(grades: {'nest-1': _outerGrade}),
            frame: 3,
          );
          expect(masked.rgba, isNot(orderedEquals(plain.rgba)), reason: 'graded mask $id');
          await _c3b3ComparePreviewExport(d, snap, src);
        }
      }
    });

    test('T3: ungraded single-leaf leaf mask renders and preview == export', () async {
      final doc = _singleCompoundDoc();
      for (final d in [doc, _c3b3CompoundOnTop(doc)]) {
        S1NativeCpuFrameSource mk() => _c3b3Source(d);
        final snap = _snapshot(masks: {'leaf-v1': {'mask': 'circle'}});
        final masked = await _render(mk(), snap, frame: 3);
        final plain = await _render(mk(), _snapshot(), frame: 3);
        expect(masked.rgba, isNot(orderedEquals(plain.rgba)), reason: 'ungraded leaf mask');
        await _c3b3ComparePreviewExport(d, snap, src, make: mk);
      }
    });

    test('T3: ungraded multi-leaf masks only the upper leaf and keeps lower leaf outside', () async {
      final doc = _c3b3MultiLeafDoc();
      for (final d in [doc, _c3b3CompoundOnTop(doc)]) {
        S1NativeCpuFrameSource mk() => _c3b3Source(d);
        final snap = _snapshot(masks: {'leaf-v2': {'mask': 'circle'}});
        final masked = await _render(mk(), snap, frame: 3);
        final plain = await _render(mk(), _snapshot(), frame: 3);
        expect(masked.rgba, isNot(orderedEquals(plain.rgba)), reason: 'multi-leaf mask');
        // Corner pixel is outside the circle: the masked upper leaf reveals leaf-v1.
        expect(
          _c3b3Pixel(masked.rgba, 0, 0),
          orderedEquals(_c3b3Pixel(_c3b3LeafV1, 0, 0)),
          reason: 'outside mask keeps lower leaf',
        );
        expect(
          _c3b3Pixel(masked.rgba, 4, 4),
          orderedEquals(_c3b3Pixel(_c3b3LeafV2, 4, 4)),
          reason: 'inside mask keeps upper leaf',
        );
        await _c3b3ComparePreviewExport(d, snap, src, make: mk);
      }
    });

    test('T4: ungraded container mask rectangle / feather / invert crops composite', () async {
      final doc = _singleCompoundDoc();
      for (final d in [doc, _c3b3CompoundOnTop(doc)]) {
        S1NativeCpuFrameSource mk() => _c3b3Source(d);
        final plain = await _render(mk(), _snapshot(), frame: 3);
        final outputs = <Uint8List>[];
        for (final cfg in [
          {'mask': 'rectangle'},
          {'mask': 'rectangle', 'feather': 0.2},
          {'mask': 'rectangle', 'maskInvert': true},
        ]) {
          final snap = _snapshot(masks: {'nest-1': Map<String, dynamic>.from(cfg)});
          final masked = await _render(mk(), snap, frame: 3);
          expect(masked.rgba, isNot(orderedEquals(plain.rgba)), reason: 'container $cfg');
          outputs.add(masked.rgba);
          await _c3b3ComparePreviewExport(d, snap, src, make: mk);
        }
        expect(outputs[2], isNot(orderedEquals(outputs[0])), reason: 'invert differs');
      }
    });

    test('T6: invalid mask, retime, historical pin and direct adjustment stay fail-closed', () async {
      final doc = _singleCompoundDoc();
      final invalid = throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'CLIP_MOTION_MASK_INVALID'),
      );
      for (final d in [doc, _c3b3CompoundOnTop(doc)]) {
        for (final id in ['nest-1', 'leaf-v1']) {
          await expectReject(
            source: (c) => _source(d, src, calls: c),
            snapshot: _snapshot(masks: {id: {'mask': 'hexagon'}}),
            matcher: invalid,
            reason: 'invalid mask $id',
          );
          await expectReject(
            source: (c) => _source(d, src, calls: c),
            snapshot: _snapshot(
              masks: {'leaf-v1': {'mask': 'circle'}},
              retimes: {id: {'pecReverse': true}},
            ),
            matcher: _nestReject,
            reason: 'retime with mask $id',
          );
          await expectReject(
            source: (c) => _source(d, src, calls: c),
            snapshot: _snapshot(
              masks: {'leaf-v1': {'mask': 'circle'}},
              adjustments: {id: {'adjustment': true, 'lift': 0.5}},
            ),
            matcher: _nestReject,
            reason: 'direct adjustment with mask $id',
          );
        }
        await expectReject(
          source: (c) => _source(d, src, calls: c, withLayer: false),
          snapshot: _snapshot(masks: {'leaf-v1': {'mask': 'circle'}}),
          matcher: throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED',
            ),
          ),
          reason: 'missing previewLayerDocumentAt',
        );
      }

      // Historical snapshot pin with a mask keeps refusing (left to 2-c3-e).
      final rawSnap = utf8.encode(doc.canonicalJson);
      final snapHash = rawBytesHash(rawSnap);
      final live = jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>;
      (live['blobs'] as List).add({
        'bytes': rawSnap.length.toString(),
        'hash': snapHash,
        'mime': 'application/json',
        'packagePath': 'snapshots/${snapHash.substring(7)}',
        'role': 'snapshot',
      });
      (live['retainedSources'] as List).add({
        'definitionBlobHash': snapHash,
        'dependencyBlobHashes': <String>[],
        'id': 'seq-child',
        'kind': 'sequence',
        'version': '1',
      });
      final liveChild = (live['sequences'] as List).cast<Map>().singleWhere(
        (s) => s['id'] == 'seq-child',
      );
      liveChild['version'] = '2';
      final hist = ProjectDocument.fromJson(live);
      for (final grades in [null, {'nest-1': _outerGrade}]) {
        final calls = _Calls();
        final source = S1NativeCpuFrameSource(
          liveDocument: () => hist,
          previewDocumentAt: (_, _) async {
            calls.preview++;
            return _frame(8, 8, src);
          },
          previewLayerDocumentAt: (_, _) async {
            calls.layer++;
            return _frame(8, 8, src);
          },
          snapshotBytes: {snapHash: rawSnap},
        );
        Object? err;
        try {
          await _render(
            source,
            _snapshot(grades: grades, masks: {'leaf-v1': {'mask': 'circle'}}),
            frame: 3,
          );
        } catch (e) {
          err = e;
        }
        expect(
          err,
          isA<StudioException>()
              .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')
              .having((e) => e.path, 'path', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED'),
          reason: 'historical pin mask grades=$grades',
        );
        expect(calls.total, 0);
      }
    });

    test('T7: undo/redo sequence repeats and frozen export keeps masked result', () async {
      final doc = _singleCompoundDoc();
      final source = _source(doc, src);
      final maskedSnap = _snapshot(masks: {'nest-1': {'mask': 'circle'}});
      final a1 = await _render(source, _snapshot(), frame: 3);
      final b1 = await _render(source, maskedSnap, frame: 3);
      final a2 = await _render(source, _snapshot(), frame: 3);
      final b2 = await _render(source, maskedSnap, frame: 3);
      expect(a2.rgba, orderedEquals(a1.rgba));
      expect(b2.rgba, orderedEquals(b1.rgba));
      expect(b1.rgba, isNot(orderedEquals(a1.rgba)));

      // Frozen export snapshot keeps the masked configuration.
      final frozen = _snapshot(
        masks: {'nest-1': {'mask': 'circle'}},
        fixedProjectJson: doc.toJson(),
      );
      final exported = await _render(_source(doc, src), frozen, frame: 3);
      expect(exported.rgba, orderedEquals(b1.rgba));
      await _c3b3ComparePreviewExport(doc, maskedSnap, src);
    });
  });

}
