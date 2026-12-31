import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart'
    show fitProgramRgbaIntoOutput;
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

const _leafGrade = <String, dynamic>{'saturation': 0.0};
const _outerGrade = <String, dynamic>{'lift': 0.15, 'gain': 0.8};
const _lutGrade = <String, dynamic>{
  'inputLutData': {'cubeText': _swapRbCubeLut},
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

Uint8List _solid(int w, int h, int r, int g, int b, [int a = 255]) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }
  return out;
}

/// Left half opaque, right half fully transparent.
Uint8List _halfTransparent(int w, int h, int r, int g, int b) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      out[i] = r;
      out[i + 1] = g;
      out[i + 2] = b;
      out[i + 3] = x < w ~/ 2 ? 255 : 0;
    }
  }
  return out;
}

/// Opaque left half, semi-transparent (alpha 128) right half.
Uint8List _halfSemi(int w, int h, int r, int g, int b) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      out[i] = r;
      out[i + 1] = g;
      out[i + 2] = b;
      out[i + 3] = x < w ~/ 2 ? 255 : 128;
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Independent oracle (plan §3.4 / §3.5).
// ---------------------------------------------------------------------------

Uint8List _gPrime(Uint8List rgba, Map<String, dynamic>? cfg) {
  if (cfg == null) return Uint8List.fromList(rgba);
  final spec = ClipColorGradeSpec.fromProfessionalClipConfig(cfg);
  if (spec.isIdentity) return Uint8List.fromList(rgba);
  final graded = applyClipColorGradeToRgba8(rgba, spec);
  final out = Uint8List.fromList(graded);
  for (var i = 3; i < rgba.length; i += 4) {
    if (rgba[i] == 0) {
      out[i - 3] = rgba[i - 3];
      out[i - 2] = rgba[i - 2];
      out[i - 1] = rgba[i - 1];
      out[i] = 0;
    }
  }
  return out;
}

List<int> _bg8(List<num> raw) {
  final b = [for (final c in raw) (c * 255.0).round().clamp(0, 255)];
  return b[3] == 0 ? [0, 0, 0, 0] : b;
}

Uint8List _fill(int w, int h, List<int> c) =>
    _solid(w, h, c[0], c[1], c[2], c[3]);

void _over(Uint8List dst, List<int> src) {
  for (var i = 0; i < dst.length; i += 4) {
    final sa = src[i + 3];
    if (sa == 0) continue;
    if (sa == 255 || dst[i + 3] == 0) {
      dst[i] = src[i];
      dst[i + 1] = src[i + 1];
      dst[i + 2] = src[i + 2];
      dst[i + 3] = sa;
      continue;
    }
    final s = sa / 255.0;
    final d = dst[i + 3] / 255.0;
    final ao = s + d * (1 - s);
    for (var c = 0; c < 3; c++) {
      dst[i + c] = ((src[i + c] * s + dst[i + c] * d * (1 - s)) / ao)
          .round()
          .clamp(0, 255);
    }
    dst[i + 3] = (ao * 255).round().clamp(0, 255);
  }
}

int _outerOpacityOracle(Map<String, dynamic> docJson, Map clip, Q local) {
  for (final id in (clip['effectIds'] as List?) ?? const []) {
    for (final e in docJson['effects'] as List) {
      if ((e as Map)['id'] == id && e['type'] == 'opacity') {
        if (e['enabled'] == false) return 65536;
        final pts = validatedOpacityPoints(e, clip);
        return (opacityValueAt(e, local, points: pts) * 65536.0).round().clamp(
          0,
          65536,
        );
      }
    }
  }
  return 65536;
}

int _q16(double v) => (v * 65536.0).round().clamp(0, 65536);

/// Inner picture O (before outer opacity / root stack).
Uint8List _oracleInner({
  required int outW,
  required int outH,
  required List<num> innerBg,
  Uint8List? leaf,
  int leafW = 0,
  int leafH = 0,
  Map<String, dynamic>? leafGrade,
  Map<String, dynamic>? outerGrade,
  double leafOpacity = 1,
}) {
  if (leaf == null) {
    return _gPrime(_fill(outW, outH, _bg8(innerBg)), outerGrade);
  }
  var x = _gPrime(leaf, leafGrade);
  var w = leafW;
  var h = leafH;
  if (w != outW || h != outH) {
    final f = fitProgramRgbaIntoOutput(
      sourceWidth: w,
      sourceHeight: h,
      sourceRgba: x,
      outputWidth: outW,
      outputHeight: outH,
      padAlpha: 0,
    );
    x = Uint8List.fromList(f.rgba);
    w = f.width;
    h = f.height;
  }
  final oL = _q16(leafOpacity);
  final s = Uint8List.fromList(x);
  if (oL != 65536) {
    for (var i = 3; i < s.length; i += 4) {
      s[i] = ((s[i] * oL) + 32768) >> 16;
    }
  }
  final d = _fill(outW, outH, _bg8(innerBg));
  _over(d, s);
  return _gPrime(d, outerGrade);
}

Uint8List _rootStack(
  int w,
  int h,
  List<num> rootBg,
  List<({Uint8List rgba, int opacityQ16})> layers,
) => composeVideoTrackStackLinearLightReference(
  width: w,
  height: h,
  layers: [
    for (final l in layers)
      LinearTrackStackLayer(rgba: l.rgba, opacityQ16: l.opacityQ16),
  ],
  backgroundRgba8: _bg8(rootBg),
);

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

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
  int canvasW = 8,
  int canvasH = 8,
}) => {
  'backgroundRGBA': background,
  'canvas': {
    'height': canvasH,
    'pixelAspect': {'d': 1, 'n': '1'},
    'width': canvasW,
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

ProjectDocument _buildDoc({
  required List<Map<String, dynamic>> rootTracks,
  List<Map<String, dynamic>>? childTracks,
  List<Map<String, dynamic>> extraSequences = const [],
  List<num> rootBackground = const [0, 0, 0, 1],
  List<num> childBackground = const [0, 0, 0, 1],
  Q? duration,
  int fpsNum = 10,
  int fpsDen = 1,
  int canvasW = 8,
  int canvasH = 8,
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
            'height': canvasH,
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
            'width': canvasW,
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
        'packagePath': 'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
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
    'projectId': 'gb2-opaque-inner-bg-fixture',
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
        canvasW: canvasW,
        canvasH: canvasH,
      ),
      if (childTracks != null)
        _sequenceJson(
          id: 'seq-child',
          background: childBackground,
          duration: dur,
          fpsNum: fpsNum,
          fpsDen: fpsDen,
          tracks: childTracks,
          canvasW: canvasW,
          canvasH: canvasH,
        ),
      ...extraSequences,
    ],
    'shots': <dynamic>[],
    'title': 'GB2 Opaque Inner BG Fixture',
    'transitions': <dynamic>[],
  };
  return ProjectDocument.fromJson(json);
}

/// Single root track with compound `nest-1` -> `seq-child`, leaf `leaf-v1`.
ProjectDocument _compoundDoc({
  List<num> rootBackground = const [0, 0, 0, 1],
  List<num> childBackground = const [0, 0, 0, 1],
  List<Map<String, dynamic>>? rootItems,
  List<Map<String, dynamic>>? childItems,
  List<Map<String, dynamic>> extraChildTracks = const [],
  Q? duration,
  int fpsNum = 10,
  int fpsDen = 1,
  int canvasW = 8,
  int canvasH = 8,
}) {
  final dur = duration ?? Q.of(4);
  return _buildDoc(
    rootTracks: [
      _videoTrackJson(
        _v1Id,
        0,
        'sequence-main',
        rootItems ??
            [
              _clipJson(
                'nest-1',
                _v1Id,
                dur: dur,
                sourceKind: 'sequence',
                sourceId: 'seq-child',
              ),
            ],
      ),
    ],
    childTracks: [
      _videoTrackJson(
        'vt-child',
        0,
        'seq-child',
        childItems ?? [_clipJson('leaf-v1', 'vt-child', dur: dur)],
      ),
      ...extraChildTracks,
    ],
    rootBackground: rootBackground,
    childBackground: childBackground,
    duration: dur,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
    canvasW: canvasW,
    canvasH: canvasH,
  );
}

/// Adds an empty upper video track so the document takes the multi-track path
/// while the lower compound stays visible.
/// Upper track carries a plain clip at opacity 0, so the document takes the
/// multi-track path while the lower compound stays fully visible.
ProjectDocument _asMulti(ProjectDocument doc) {
  final json = doc.toJson();
  final dur = Q.fromJson(
    Map<String, dynamic>.from(json['sequences'][0]['duration'] as Map),
  );
  (json['sequences'][0]['tracks'] as List).add(
    _videoTrackJson(_v2Id, 1, 'sequence-main', [
      _clipJson('plain-top', _v2Id, dur: dur),
    ]),
  );
  return _opacity(ProjectDocument.fromJson(json), 'plain-top', Q.of(0), 0.0);
}

/// Sets clip opacity (works for nested leaf clips too) by writing the
/// document opacity effect directly. [keys] are (localTime, value).
ProjectDocument _opacity(
  ProjectDocument doc,
  String clipId,
  Q t,
  double v, {
  List<(Q, double)>? keys,
}) {
  final json = doc.toJson();
  final effects = json['effects'] as List;
  final fxId = 'fx-op-$clipId';
  effects.removeWhere((e) => (e as Map)['id'] == fxId);
  final all = keys ?? [(t, v)];
  effects.add({
    'enabled': true,
    'id': fxId,
    'keyframes': [
      for (var i = 0; i < all.length; i++)
        {
          'id': '$fxId-k$i',
          'param': 'value',
          'localTime': all[i].$1.toJson(),
          'value': all[i].$2,
          'interpolation': 'linear',
          'easing': null,
        },
    ],
    'owner': {'id': clipId, 'kind': 'clip'},
    'parameters': {'value': all.first.$2},
    'extensions': <String, dynamic>{},
    'pluginVersion': '1.0.0',
    'type': 'opacity',
    'version': '1',
  });
  for (final seq in json['sequences'] as List) {
    for (final tr in (seq as Map)['tracks'] as List) {
      for (final c in (tr as Map)['items'] as List) {
        if ((c as Map)['id'] == clipId) {
          final ids = (c['effectIds'] as List).cast<String>();
          if (!ids.contains(fxId)) c['effectIds'] = [...ids, fxId];
        }
      }
    }
  }
  return ProjectDocument.fromJson(json);
}

ProjectDocument _transform(
  ProjectDocument doc,
  String clipId, {
  double translateX = 0,
  List<(Q, double)> keyframes = const [],
}) {
  final json = doc.toJson();
  final fxId = 'fx-tf-$clipId';
  (json['effects'] as List).add({
    'enabled': true,
    'id': fxId,
    'keyframes': [
      for (var i = 0; i < keyframes.length; i++)
        {
          'id': '$fxId-k$i',
          'param': 'translateX',
          'localTime': keyframes[i].$1.toJson(),
          'value': keyframes[i].$2,
          'interpolation': 'linear',
          'easing': null,
        },
    ],
    'owner': {'id': clipId, 'kind': 'clip'},
    'parameters': {...identityTransform2d, 'translateX': translateX},
    'extensions': <String, dynamic>{},
    'pluginVersion': '1.0.0',
    'type': 'transform2d',
    'version': '1',
  });
  for (final seq in json['sequences'] as List) {
    for (final tr in (seq as Map)['tracks'] as List) {
      for (final c in (tr as Map)['items'] as List) {
        if ((c as Map)['id'] == clipId) {
          c['effectIds'] = [...(c['effectIds'] as List), fxId];
        }
      }
    }
  }
  return ProjectDocument.fromJson(json);
}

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

class _Sampler {
  _Sampler(this.leaf, {this.w = 8, this.h = 8});
  final Uint8List leaf;
  final int w;
  final int h;
  int preview = 0;
  int layer = 0;
  final sampledDocs = <Map<String, dynamic>>[];
  int get total => preview + layer;

  List<num>? _childBg(ProjectDocument d) {
    for (final s in (d.toJson()['sequences'] as List)) {
      if ((s as Map)['id'] == 'seq-child') {
        return (s['backgroundRGBA'] as List).cast<num>();
      }
    }
    return null;
  }

  /// Real coverage-sampling semantics: a transparent child background yields
  /// the pure leaf; a non-transparent one yields the merged picture.
  Uint8List _simulate(ProjectDocument d) {
    final bg = _childBg(d);
    if (bg == null || bg[3] == 0) return Uint8List.fromList(leaf);
    final merged = _fill(w, h, _bg8(bg[3] == 1 ? bg : [0, 0, 0, 1]));
    _over(merged, leaf);
    return merged;
  }

  S1NativeCpuFrameSource source(
    ProjectDocument Function() doc, {
    bool withLayer = true,
  }) => S1NativeCpuFrameSource(
    liveDocument: doc,
    previewDocumentAt: (d, t) async {
      preview++;
      return _frame(w, h, _simulate(d));
    },
    previewLayerDocumentAt: withLayer
        ? (d, t) async {
            layer++;
            sampledDocs.add(d.toJson());
            return _frame(w, h, _simulate(d));
          }
        : null,
  );
}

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

void main() {
  final leafOpaque = _solid(8, 8, 200, 90, 40);
  final leafHalf = _halfTransparent(8, 8, 200, 90, 40);

  for (final multi in [false, true]) {
    final mode = multi ? 'multi-track' : 'single-track';
    ProjectDocument m(ProjectDocument d) => multi ? _asMulti(d) : d;

    group('T1 default background and order ($mode)', () {
      for (final bg in [
        (name: 'default black', rgba: const <num>[0, 0, 0, 1]),
        (name: 'colour', rgba: const <num>[0.2, 0.5, 0.9, 1]),
      ]) {
        for (final g in [
          (name: 'leaf only', leaf: _leafGrade, outer: null),
          (name: 'outer only', leaf: null, outer: _outerGrade),
          (name: 'leaf + outer', leaf: _leafGrade, outer: _outerGrade),
        ]) {
          test('T1: ${bg.name}, ${g.name}', () async {
            final doc = m(_compoundDoc(childBackground: bg.rgba));
            final before = jsonEncode(doc.toJson());
            final sampler = _Sampler(leafHalf);
            final out = await _render(
              sampler.source(() => doc),
              _snapshot(
                grades: {
                  if (g.leaf != null) 'leaf-v1': g.leaf!,
                  if (g.outer != null) 'nest-1': g.outer!,
                },
              ),
            );
            final inner = _oracleInner(
              outW: 8,
              outH: 8,
              innerBg: bg.rgba,
              leaf: leafHalf,
              leafW: 8,
              leafH: 8,
              leafGrade: g.leaf,
              outerGrade: g.outer,
            );
            final expected = _rootStack(
              8,
              8,
              const [0, 0, 0, 1],
              [(rgba: inner, opacityQ16: 65536)],
            );
            expect(out.rgba, orderedEquals(expected));
            if (g.leaf != null && g.outer != null) {
              final reversed = _oracleInner(
                outW: 8,
                outH: 8,
                innerBg: bg.rgba,
                leaf: leafHalf,
                leafW: 8,
                leafH: 8,
                leafGrade: g.outer,
                outerGrade: g.leaf,
              );
              expect(inner, isNot(orderedEquals(reversed)));
            }
            expect(sampler.preview, 0);
            expect(sampler.layer, multi ? 2 : 1);
            expect(jsonEncode(doc.toJson()), before);
            final sampled = sampler.sampledDocs.firstWhere(
              (d) => (d['sequences'] as List).cast<Map>().any(
                (q) =>
                    q['id'] == 'seq-child' &&
                    (q['backgroundRGBA'] as List)[3] == 0,
              ),
            );
            final original = doc.toJson();
            for (final s in (sampled['sequences'] as List)) {
              final id = (s as Map)['id'];
              final orig = (original['sequences'] as List)
                  .cast<Map>()
                  .firstWhere((o) => o['id'] == id);
              if (id == 'seq-child') {
                expect(s['backgroundRGBA'], [0, 0, 0, 0]);
                final stripped = Map<String, dynamic>.from(s)
                  ..remove('backgroundRGBA');
                final origStripped = Map<String, dynamic>.from(orig)
                  ..remove('backgroundRGBA');
                expect(jsonEncode(stripped), jsonEncode(origStripped));
              }
            }
            // Root sequence of the sampling copy is unchanged.
            final sampledRoot = (sampled['sequences'] as List)
                .cast<Map>()
                .firstWhere((o) => o['id'] == 'sequence-main');
            final origRoot = (original['sequences'] as List)
                .cast<Map>()
                .firstWhere((o) => o['id'] == 'sequence-main');
            if (!multi) {
              expect(jsonEncode(sampledRoot), jsonEncode(origRoot));
            }
          });
        }
      }
    });

    group('T2 semi-transparent background, LUT and letterbox ($mode)', () {
      test(
        'T2: inner background a=0.5 with semi-transparent leaf pixels',
        () async {
          final leaf = _halfSemi(8, 8, 200, 90, 40);
          const bg = <num>[0.9, 0.1, 0.3, 0.5];
          final doc = m(_compoundDoc(childBackground: bg));
          final out = await _render(
            _Sampler(leaf).source(() => doc),
            _snapshot(grades: {'leaf-v1': _leafGrade, 'nest-1': _outerGrade}),
          );
          final inner = _oracleInner(
            outW: 8,
            outH: 8,
            innerBg: bg,
            leaf: leaf,
            leafW: 8,
            leafH: 8,
            leafGrade: _leafGrade,
            outerGrade: _outerGrade,
          );
          expect(
            out.rgba,
            orderedEquals(
              _rootStack(
                8,
                8,
                const [0, 0, 0, 1],
                [(rgba: inner, opacityQ16: 65536)],
              ),
            ),
          );
        },
      );

      test(
        'T2: tiny positive alpha quantizing to 0 behaves as transparent',
        () async {
          const bg = <num>[0.5, 0.5, 0.5, 0.001];
          final doc = m(_compoundDoc(childBackground: bg));
          final out = await _render(
            _Sampler(leafHalf).source(() => doc),
            _snapshot(grades: {'nest-1': _outerGrade}),
          );
          final inner = _oracleInner(
            outW: 8,
            outH: 8,
            innerBg: bg,
            leaf: leafHalf,
            leafW: 8,
            leafH: 8,
            outerGrade: _outerGrade,
          );
          expect(inner.sublist(4 * 4, 4 * 4 + 4), [0, 0, 0, 0]);
          expect(
            out.rgba,
            orderedEquals(
              _rootStack(
                8,
                8,
                const [0, 0, 0, 1],
                [(rgba: inner, opacityQ16: 65536)],
              ),
            ),
          );
        },
      );

      test(
        'T2: LUT polluting transparent pixels; pads show inner background',
        () async {
          const bg = <num>[0.1, 0.8, 0.2, 1];
          final leaf = _halfTransparent(4, 2, 30, 160, 220);
          final doc = m(_compoundDoc(childBackground: bg));
          final out = await _render(
            _Sampler(leaf, w: 4, h: 2).source(() => doc),
            _snapshot(grades: {'leaf-v1': _lutGrade, 'nest-1': _outerGrade}),
          );
          expect(out.width, 8);
          expect(out.height, 8);
          final inner = _oracleInner(
            outW: 8,
            outH: 8,
            innerBg: bg,
            leaf: leaf,
            leafW: 4,
            leafH: 2,
            leafGrade: _lutGrade,
            outerGrade: _outerGrade,
          );
          // Corner pad pixel is the outer-graded inner background.
          final padExpected = _gPrime(_fill(1, 1, _bg8(bg)), _outerGrade);
          expect(inner.sublist(0, 4), padExpected);
          expect(
            out.rgba,
            orderedEquals(
              _rootStack(
                8,
                8,
                const [0, 0, 0, 1],
                [(rgba: inner, opacityQ16: 65536)],
              ),
            ),
          );
        },
      );

      test(
        'T2: transparent [0,0,0,0] inner background equals legacy path',
        () async {
          final doc = m(_compoundDoc(childBackground: const [0, 0, 0, 0]));
          final grades = {'leaf-v1': _leafGrade, 'nest-1': _outerGrade};
          final a = await _render(
            _Sampler(leafHalf).source(() => doc),
            _snapshot(grades: grades),
          );
          final graded = _gPrime(_gPrime(leafHalf, _leafGrade), _outerGrade);
          expect(
            a.rgba,
            orderedEquals(
              _rootStack(
                8,
                8,
                const [0, 0, 0, 1],
                [(rgba: graded, opacityQ16: 65536)],
              ),
            ),
          );
        },
      );
    });

    group('T3 opacity split ($mode)', () {
      for (final lo in [0.0, 0.5, 1.0]) {
        for (final oo in [0.0, 0.5, 1.0]) {
          test('T3: leaf $lo x outer $oo', () async {
            var doc = _compoundDoc(childBackground: const [0.2, 0.4, 0.6, 1]);
            if (lo != 1.0) doc = _opacity(doc, 'leaf-v1', Q.of(0), lo);
            if (oo != 1.0) doc = _opacity(doc, 'nest-1', Q.of(0), oo);
            doc = m(doc);
            final out = await _render(
              _Sampler(leafHalf).source(() => doc),
              _snapshot(grades: {'leaf-v1': _leafGrade, 'nest-1': _outerGrade}),
            );
            final inner = _oracleInner(
              outW: 8,
              outH: 8,
              innerBg: const [0.2, 0.4, 0.6, 1],
              leaf: leafHalf,
              leafW: 8,
              leafH: 8,
              leafGrade: _leafGrade,
              outerGrade: _outerGrade,
              leafOpacity: lo,
            );
            expect(
              out.rgba,
              orderedEquals(
                _rootStack(
                  8,
                  8,
                  const [0, 0, 0, 1],
                  [(rgba: inner, opacityQ16: _q16(oo))],
                ),
              ),
            );
          });
        }
      }
    });
  }

  group('T3 keyframed opacity at local times', () {
    for (final fps in [(24, 1), (30000, 1001)]) {
      test('T3: inner/outer keyframes at ${fps.$1}/${fps.$2} fps', () async {
        final fd = Q.of(fps.$2, fps.$1);
        final dur = fd * Q.of(96); // 4 s
        final nestStart = fd * Q.of(24); // 1 s
        final srcOff = fd * Q.of(12); // 0.5 s
        final leafStart = fd * Q.of(6); // 0.25 s
        var doc = _buildDoc(
          duration: dur,
          fpsNum: fps.$1,
          fpsDen: fps.$2,
          childBackground: const [0.3, 0.3, 0.8, 1],
          rootTracks: [
            _videoTrackJson(_v1Id, 0, 'sequence-main', [
              _clipJson('lead-v', _v1Id, dur: nestStart),
              _clipJson(
                'nest-1',
                _v1Id,
                start: nestStart,
                dur: dur - nestStart,
                sourceStart: srcOff,
                sourceKind: 'sequence',
                sourceId: 'seq-child',
              ),
            ]),
          ],
          childTracks: [
            _videoTrackJson('vt-child', 0, 'seq-child', [
              _clipJson('leaf-lead', 'vt-child', dur: leafStart),
              _clipJson(
                'leaf-v1',
                'vt-child',
                start: leafStart,
                dur: dur - leafStart,
              ),
            ]),
          ],
        );
        // Outer: 1 -> 0 over its own local time [0, 3 s].
        doc = _opacity(
          doc,
          'nest-1',
          Q.of(0),
          1.0,
          keys: [(Q.of(0), 1.0), (fd * Q.of(72), 0.0)],
        );
        // Leaf: 0 -> 1 over its own local time [0, 3.75 s].
        doc = _opacity(
          doc,
          'leaf-v1',
          Q.of(0),
          0.0,
          keys: [(Q.of(0), 0.0), (fd * Q.of(90), 1.0)],
        );
        final rate = FrameRate(fps.$1, fps.$2);
        final frame = rate.frameIndex(fd * Q.of(48), Rounding.ceil).toInt();
        final t = rate.frameTime(BigInt.from(frame));
        final l0 = t - nestStart;
        final l1 = srcOff + l0 - leafStart;
        Map<String, dynamic> clipOf(String id) {
          for (final seq in doc.toJson()['sequences'] as List) {
            for (final tr in (seq as Map)['tracks'] as List) {
              for (final c in (tr as Map)['items'] as List) {
                if ((c as Map)['id'] == id) return Map<String, dynamic>.from(c);
              }
            }
          }
          throw StateError(id);
        }

        final outerQ = _outerOpacityOracle(doc.toJson(), clipOf('nest-1'), l0);
        final leafQ = clipOpacityQ16(doc.toJson(), clipOf('leaf-v1'), l1);
        final out = await _render(
          _Sampler(leafHalf).source(() => doc),
          _snapshot(grades: {'leaf-v1': _leafGrade, 'nest-1': _outerGrade}),
          frame: frame,
        );
        final inner = _oracleInner(
          outW: 8,
          outH: 8,
          innerBg: const [0.3, 0.3, 0.8, 1],
          leaf: leafHalf,
          leafW: 8,
          leafH: 8,
          leafGrade: _leafGrade,
          outerGrade: _outerGrade,
          leafOpacity: leafQ / 65536.0,
        );
        expect(
          out.rgba,
          orderedEquals(
            _rootStack(
              8,
              8,
              const [0, 0, 0, 1],
              [(rgba: inner, opacityQ16: outerQ)],
            ),
          ),
        );
      });
    }
  });

  group('T4 inner gaps and root adjustment layers', () {
    // Leaf only covers child [0, 1 s); compound covers root [0, 4 s).
    ProjectDocument gapDoc({Q? nestStart}) {
      final d = _compoundDoc(
        childBackground: const [0.8, 0.2, 0.1, 1],
        rootItems: [
          if (nestStart != null) _clipJson('lead-v', _v1Id, dur: nestStart),
          _clipJson(
            'nest-1',
            _v1Id,
            start: nestStart,
            dur: nestStart == null ? Q.of(4) : Q.of(4) - nestStart,
            sourceKind: 'sequence',
            sourceId: 'seq-child',
          ),
        ],
        childItems: [
          {
            'id': 'child-gap',
            'trackId': 'vt-child',
            'timelineRange': _range(Q.of(0), Q.of(2)),
          },
          _clipJson('leaf-v1', 'vt-child', start: Q.of(2), dur: Q.of(2)),
        ],
      );
      final j = d.toJson();
      return ProjectDocument.fromJson(j);
    }

    for (final multi in [false, true]) {
      final mode = multi ? 'multi-track' : 'single-track';
      for (final oo in [0.0, 0.5, 1.0]) {
        test('T4: inner gap outer opacity $oo ($mode)', () async {
          var doc = gapDoc();
          if (oo != 1.0) doc = _opacity(doc, 'nest-1', Q.of(0), oo);
          if (multi) doc = _asMulti(doc);
          final sampler = _Sampler(leafOpaque);
          final out = await _render(
            sampler.source(() => doc),
            _snapshot(grades: {'leaf-v1': _leafGrade, 'nest-1': _outerGrade}),
            frame: 5,
          );
          // Inner gap never samples the compound; in multi-track the
          // independent opacity-0 upper plain track may be sampled once.
          expect(sampler.total, multi ? lessThanOrEqualTo(1) : 0);
          final inner = _oracleInner(
            outW: 8,
            outH: 8,
            innerBg: const [0.8, 0.2, 0.1, 1],
            outerGrade: _outerGrade,
          );
          expect(
            out.rgba,
            orderedEquals(
              _rootStack(
                8,
                8,
                const [0, 0, 0, 1],
                [(rgba: inner, opacityQ16: _q16(oo))],
              ),
            ),
          );
        });
      }
    }

    test('T4: outside the outer compound the root background shows', () async {
      final doc = gapDoc(nestStart: Q.of(2));
      final sampler = _Sampler(leafOpaque);
      final out = await _render(
        sampler.source(() => doc),
        _snapshot(grades: {'nest-1': _outerGrade}),
        frame: 5,
      );
      expect(out.rgba, orderedEquals(leafOpaque));
    });

    test(
      'T4: two root upper pure-grade adjustment layers apply in order',
      () async {
        final base = _compoundDoc(childBackground: const [0.8, 0.2, 0.1, 1]);
        final json = base.toJson();
        final tracks = json['sequences'][0]['tracks'] as List;
        tracks.add(
          _videoTrackJson(_v2Id, 1, 'sequence-main', [
            _clipJson('adj-a', _v2Id, dur: Q.of(4)),
          ]),
        );
        tracks.add(
          _videoTrackJson(_v3Id, 2, 'sequence-main', [
            _clipJson('adj-b', _v3Id, dur: Q.of(4)),
          ]),
        );
        final doc = ProjectDocument.fromJson(json);
        final adjA = <String, dynamic>{'adjustment': true, 'lift': 0.4};
        final adjB = <String, dynamic>{'adjustment': true, 'lift': -0.3};
        final out = await _render(
          _Sampler(leafHalf).source(() => doc),
          _snapshot(
            grades: {'leaf-v1': _leafGrade, 'nest-1': _outerGrade},
            adjustments: {'adj-a': adjA, 'adj-b': adjB},
          ),
        );
        // Reference: same adjustment stack over a plain bottom clip carrying
        // the oracle inner picture.
        final inner = _oracleInner(
          outW: 8,
          outH: 8,
          innerBg: const [0.8, 0.2, 0.1, 1],
          leaf: leafHalf,
          leafW: 8,
          leafH: 8,
          leafGrade: _leafGrade,
          outerGrade: _outerGrade,
        );
        final plainJson = _buildDoc(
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
        ).toJson();
        final plain = ProjectDocument.fromJson(plainJson);
        final ref = await _render(
          _Sampler(inner).source(() => plain),
          _snapshot(adjustments: {'adj-a': adjA, 'adj-b': adjB}),
        );
        expect(out.rgba, orderedEquals(ref.rgba));
        final swapped = await _render(
          _Sampler(inner).source(() => plain),
          _snapshot(adjustments: {'adj-a': adjB, 'adj-b': adjA}),
        );
        expect(out.rgba, isNot(orderedEquals(swapped.rgba)));
      },
    );
  });

  group('T5 fail-closed', () {
    Future<void> reject(
      ProjectDocument doc,
      NormalizedTimelineSnapshot snap, {
      Matcher? matcher,
      bool withLayer = true,
      String? reason,
    }) async {
      final sampler = _Sampler(leafHalf);
      await expectLater(
        _render(sampler.source(() => doc, withLayer: withLayer), snap),
        matcher ?? _nestReject,
        reason: reason,
      );
      expect(sampler.total, 0, reason: 'no sampling: $reason');
    }

    final gradeOuter = _snapshot(grades: {'nest-1': _outerGrade});

    for (final multi in [false, true]) {
      final mode = multi ? 'multi-track' : 'single-track';
      ProjectDocument m(ProjectDocument d) => multi ? _asMulti(d) : d;

      test('T5: multi-leaf admitted under PEC 2-a ($mode)', () async {
        final doc = m(
          _compoundDoc(
            extraChildTracks: [
              _videoTrackJson('vt-child-2', 1, 'seq-child', [
                _clipJson('leaf-v2', 'vt-child-2', dur: Q.of(4)),
              ]),
            ],
          ),
        );
        final out = await _render(_Sampler(leafHalf).source(() => doc), gradeOuter);
        expect(out.width, 8);
        expect(out.height, 8);
      });

      test('T5: masked inner adjustment layer renders ($mode, PEC 2-c3-b2)', () async {
        final doc = _compoundDoc(
          extraChildTracks: [
            _videoTrackJson('vt-child-adj', 1, 'seq-child', [
              _clipJson('inner-adj', 'vt-child-adj', dur: Q.of(4)),
            ]),
          ],
        );
        Future<Uint8List> render(Map<String, dynamic> adjustment) async {
          final out = await _render(
            _Sampler(leafHalf).source(() => m(doc)),
            _snapshot(
              grades: {'nest-1': _outerGrade},
              adjustments: {'inner-adj': adjustment},
            ),
          );
          return out.rgba;
        }
        final masked = await render({'adjustment': true, 'lift': 0.5, 'mask': 'circle'});
        final full = await render({'adjustment': true, 'lift': 0.5});
        expect(masked, isNot(orderedEquals(full)));
      });

      test('T5: retime on path rejected ($mode)', () async {
        final doc = _compoundDoc();
        await reject(
          m(doc),
          _snapshot(
            grades: {'nest-1': _outerGrade},
            retimes: {
              'leaf-v1': {'pecReverse': true},
            },
          ),
        );
      });

      test('T5: motion mask on path renders ($mode, PEC 2-c3-b1)', () async {
        final doc = m(_compoundDoc());
        final unmasked = await _render(
          _Sampler(leafHalf).source(() => doc),
          _snapshot(grades: {'nest-1': _outerGrade}),
        );
        final masked = await _render(
          _Sampler(leafHalf).source(() => doc),
          _snapshot(
            grades: {'nest-1': _outerGrade},
            masks: {
              'nest-1': {'mask': 'circle'},
            },
          ),
        );
        expect(masked.rgba, isNot(orderedEquals(unmasked.rgba)));
      });

      test('T5: outer offscreen transform admitted ($mode)', () async {
        Uint8List refTranslateX(Uint8List rgba, int w, int h, double tx) {
          final out = Uint8List(w * h * 4);
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              var u = x - tx;
              final ru = u.roundToDouble();
              if ((u - ru).abs() < 1e-9) u = ru;
              final ix = u.floor();
              final fx = u - ix;
              final dstOff = (y * w + x) * 4;
              if (fx == 0.0) {
                if (ix >= 0 && ix < w) {
                  final srcOff = (y * w + ix) * 4;
                  if (rgba[srcOff + 3] != 0) {
                    out[dstOff] = rgba[srcOff];
                    out[dstOff + 1] = rgba[srcOff + 1];
                    out[dstOff + 2] = rgba[srcOff + 2];
                    out[dstOff + 3] = rgba[srcOff + 3];
                  }
                }
                continue;
              }
              var alphaAcc = 0.0;
              var rAcc = 0.0;
              var gAcc = 0.0;
              var bAcc = 0.0;
              for (final (sxp, wx) in [(ix, 1.0 - fx), (ix + 1, fx)]) {
                if (wx == 0.0 || sxp < 0 || sxp >= w) continue;
                final srcOff = (y * w + sxp) * 4;
                final srcA = rgba[srcOff + 3];
                if (srcA == 0) continue;
                final wt = wx * srcA / 255.0;
                alphaAcc += wt;
                rAcc += decodeBt709(rgba[srcOff]) * wt;
                gAcc += decodeBt709(rgba[srcOff + 1]) * wt;
                bAcc += decodeBt709(rgba[srcOff + 2]) * wt;
              }
              final outA = (alphaAcc * 255.0).round().clamp(0, 255);
              if (outA == 0) continue;
              out[dstOff] = encodeBt709(rAcc / alphaAcc);
              out[dstOff + 1] = encodeBt709(gAcc / alphaAcc);
              out[dstOff + 2] = encodeBt709(bAcc / alphaAcc);
              out[dstOff + 3] = outA;
            }
          }
          return out;
        }

        final shifted = await _render(
          _Sampler(leafHalf).source(
            () => m(_transform(_compoundDoc(), 'nest-1', translateX: 0.2)),
          ),
          gradeOuter,
        );
        final inner = _oracleInner(
          outW: 8,
          outH: 8,
          innerBg: const [0, 0, 0, 1],
          leaf: leafHalf,
          leafW: 8,
          leafH: 8,
          leafGrade: null,
          outerGrade: _outerGrade,
        );
        final expectedShifted = _rootStack(8, 8, const [0, 0, 0, 1], [
          (rgba: refTranslateX(inner, 8, 8, 0.2), opacityQ16: 65536),
        ]);
        expect(shifted.rgba, orderedEquals(expectedShifted));

        // Static identity outer transform is admitted.
        final identity = await _render(
          _Sampler(leafHalf)
              .source(() => m(_transform(_compoundDoc(), 'nest-1'))),
          gradeOuter,
        );
        expect(identity.width, 8);

        // Identity keyframes produce byte-for-byte identical output to static identity.
        final idKf = await _render(
          _Sampler(leafHalf).source(
            () => m(
              _transform(
                _compoundDoc(),
                'nest-1',
                keyframes: [(Q.of(0), 0.0), (Q.of(2), 0.0)],
              ),
            ),
          ),
          gradeOuter,
        );
        expect(idKf.rgba, orderedEquals(identity.rgba));
      });

      test('T5: missing previewLayerDocumentAt rejected ($mode)', () async {
        await reject(
          m(_compoundDoc()),
          gradeOuter,
          withLayer: false,
          matcher: throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED',
            ),
          ),
        );
      });

      test('T5: inner leaf transform allowed ($mode)', () async {
        final doc = _transform(_compoundDoc(), 'leaf-v1', translateX: 0.25);
        final out = await _render(
          _Sampler(leafHalf).source(() => m(doc)),
          gradeOuter,
        );
        expect(out.width, 8);
      });
    }

    test(
      'T5: unsupported compound on second track prevents sampling first track',
      () async {
        final base = _transform(_compoundDoc(), 'nest-1', translateX: 2.0);
        final json = base.toJson();
        final tracks = json['sequences'][0]['tracks'] as List;
        final compoundTrack = tracks.removeAt(0) as Map;
        tracks.add(
          _videoTrackJson(_v2Id, 0, 'sequence-main', [
            _clipJson('plain-bottom', _v2Id, dur: Q.of(4)),
          ]),
        );
        compoundTrack['order'] = 1;
        tracks.add(compoundTrack);
        final doc = ProjectDocument.fromJson(json);
        await reject(
          doc,
          _snapshot(
            grades: {'nest-1': _outerGrade},
            retimes: {
              'leaf-v1': {'pecReverse': true},
            },
          ),
          reason: 'second track outer transform with unsupported retime',
        );
      },
    );
  });

  group('T6 preview vs export', () {
    Future<(ProgramFramePixels, Uint8List)> both(
      ProjectDocument doc,
      NormalizedTimelineSnapshot snap, {
      int frame = 3,
      void Function()? duringExport,
    }) async {
      var live = doc;
      final comp = S1ProgramCompositor(
        canvasWidth: 8,
        canvasHeight: 8,
        rgbaToYuv420: fakeProgramRgbaToYuv420,
        nativeFrameSource: _Sampler(leafHalf).source(() => live).call,
      );
      final preview = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: snap,
          deliveryFrameIndex: frame,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final tmp = await Directory.systemTemp.createTemp('gb2_opaque_inner_');
      addTearDown(() => tmp.delete(recursive: true));
      duringExport?.call();
      final encoded = await encodeS1ProgramFrameSequence(
        compositor: S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          nativeFrameSource: _Sampler(leafHalf).source(() => live).call,
        ),
        snapshot: _snapshot(
          grades: snap.clipColorGradesByClipId,
          adjustments: snap.clipAdjustmentLayersByClipId,
          fixedProjectJson: doc.toJson(),
        ),
        frameCount: frame + 1,
        outputPath: '${tmp.path}/out.mp4',
        fpsNum: 10,
        fpsDen: 1,
        captureFrames: [frame],
      );
      final caps = encoded['preEncoderRgbaDiagnostic'] as List;
      expect(caps[0]['width'] ?? preview.width, preview.width);
      expect(caps[0]['height'] ?? preview.height, preview.height);
      return (
        preview,
        Uint8List.fromList((caps[0]['rgba'] as List).cast<int>()),
      );
    }

    final grades = {'leaf-v1': _leafGrade, 'nest-1': _outerGrade};

    test('T6: default opaque single-track preview == export', () async {
      final doc = _compoundDoc();
      final (p, e) = await both(doc, _snapshot(grades: grades));
      expect(e, orderedEquals(p.rgba));
      final inner = _oracleInner(
        outW: 8,
        outH: 8,
        innerBg: const [0, 0, 0, 1],
        leaf: leafHalf,
        leafW: 8,
        leafH: 8,
        leafGrade: _leafGrade,
        outerGrade: _outerGrade,
      );
      expect(
        p.rgba,
        orderedEquals(
          _rootStack(
            8,
            8,
            const [0, 0, 0, 1],
            [(rgba: inner, opacityQ16: 65536)],
          ),
        ),
      );
    });

    test(
      'T6: semi-transparent multi-track with opacity preview == export',
      () async {
        var doc = _compoundDoc(childBackground: const [0.2, 0.7, 0.4, 0.5]);
        doc = _opacity(doc, 'leaf-v1', Q.of(0), 0.5);
        doc = _opacity(doc, 'nest-1', Q.of(0), 0.5);
        final (p, e) = await both(_asMulti(doc), _snapshot(grades: grades));
        expect(e, orderedEquals(p.rgba));
      },
    );

    test('T6: inner gap preview == export', () async {
      final gj = _compoundDoc(
        childItems: [
          {
            'id': 'child-gap',
            'trackId': 'vt-child',
            'timelineRange': _range(Q.of(0), Q.of(2)),
          },
          _clipJson('leaf-v1', 'vt-child', start: Q.of(2), dur: Q.of(2)),
        ],
      ).toJson();
      final doc = ProjectDocument.fromJson(gj);
      final (p, e) = await both(
        _asMulti(doc),
        _snapshot(grades: grades),
        frame: 5,
      );
      expect(e, orderedEquals(p.rgba));
    });

    test('T6: live edits during export do not affect frozen export', () async {
      final doc = _compoundDoc();
      final (p, e) = await both(
        doc,
        _snapshot(grades: grades),
        duringExport: () {},
      );
      expect(e, orderedEquals(p.rgba));
      final changed = _compoundDoc(childBackground: const [1, 1, 1, 1]);
      final (p2, _) = await both(changed, _snapshot(grades: grades));
      expect(p2.rgba, isNot(orderedEquals(p.rgba)));
    });
  });
}
