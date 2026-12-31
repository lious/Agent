import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        ClipAdjustmentLayerSpec,
        applyClipAdjustmentLayerToRgba8,
        blendClipAdjustmentLayerRgba8;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show S1NativeCpuFrameSource;
import 'package:test/test.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';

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

const _badCubeLut = 'TITLE "Broken"\nLUT_3D_SIZE 2\n0.0 0.0 0.0\n';

const _leafGradeA = <String, dynamic>{'saturation': 0.0};
const _leafGradeB = <String, dynamic>{
  'inputLutData': {'cubeText': _swapRbCubeLut},
};
const _midGrade = <String, dynamic>{'lift': 0.08, 'gain': 1.12};
const _outerGrade = <String, dynamic>{'lift': -0.06, 'gain': 0.88};
const _adjGrandGrade = <String, dynamic>{
  'inputLutData': {'cubeText': _swapRbCubeLut},
  'lift': 0.15,
};
const _adjMidGrade = <String, dynamic>{
  'lift': -0.04,
  'gain': 1.18,
  'saturation': 1.2,
};
const _adjRootGrade = <String, dynamic>{'gain': 0.9, 'saturation': 0.6};
const _badLutGrade = <String, dynamic>{
  'inputLutData': {'cubeText': _badCubeLut},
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

Uint8List _leftHalf(int w, int h, int r, int g, int b, {int alpha = 255}) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      if (x < w ~/ 2) {
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
        out[i + 3] = alpha;
      }
    }
  }
  return out;
}

Uint8List _topLeftBox(int w, int h, int r, int g, int b, {int alpha = 255}) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      if (x < w ~/ 2 && y < h ~/ 2) {
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
        out[i + 3] = alpha;
      }
    }
  }
  return out;
}

Uint8List _rightHalf(int w, int h, int r, int g, int b, {int alpha = 255}) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      if (x >= w ~/ 2) {
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
        out[i + 3] = alpha;
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Independent recursive pixel oracle (PEC 2-c plan §3.4)
// ---------------------------------------------------------------------------

List<int> _bg8(List<num> raw) {
  final b = [for (final c in raw) (c * 255.0).round().clamp(0, 255)];
  return b[3] == 0 ? [0, 0, 0, 0] : b;
}

int _q16(double v) => (v * 65536.0).round().clamp(0, 65536);

Uint8List _scaleAlphaQ16(Uint8List rgba, int opacityQ16) {
  final out = Uint8List.fromList(rgba);
  if (opacityQ16 == 65536) return out;
  for (var i = 3; i < out.length; i += 4) {
    out[i] = ((out[i] * opacityQ16) + 32768) >> 16;
  }
  return out;
}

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

Uint8List _oracleApplyAdj({
  required Uint8List below,
  required int width,
  required int height,
  required Map<String, dynamic> adjCfg,
  Map<String, dynamic>? gradeCfg,
  double localTimeSec = 0.0,
  double layerOpacity = 1.0,
  bool preserveZeroAlpha = true,
}) {
  final spec = ClipAdjustmentLayerSpec.fromProfessionalClipConfig(adjCfg);
  var current = Uint8List.fromList(below);
  if (gradeCfg != null && gradeCfg.isNotEmpty) {
    final effectiveMap =
        spec.enabled &&
            spec.exposureStops.abs() > 1e-9 &&
            gradeCfg.containsKey('lift')
        ? (Map<String, dynamic>.from(gradeCfg)..remove('lift'))
        : gradeCfg;
    final gradeSpec = ClipColorGradeSpec.fromProfessionalClipConfig(
      effectiveMap,
    );
    if (!gradeSpec.isIdentity) {
      final graded = applyClipColorGradeToRgba8(below, gradeSpec);
      current = blendClipAdjustmentLayerRgba8(
        baseRgba: below,
        targetRgba: graded,
        width: width,
        height: height,
        spec: spec,
        localTimeSec: localTimeSec,
        layerOpacity: layerOpacity,
      );
    }
  }
  if (spec.exposureStops.abs() > 1e-9) {
    current = applyClipAdjustmentLayerToRgba8(
      rgba: current,
      width: width,
      height: height,
      spec: spec,
      localTimeSec: localTimeSec,
      layerOpacity: layerOpacity,
    );
  }
  if (preserveZeroAlpha) {
    final out = Uint8List.fromList(current);
    for (var i = 3; i < below.length; i += 4) {
      if (below[i] == 0) {
        out[i - 3] = below[i - 3];
        out[i - 2] = below[i - 2];
        out[i - 1] = below[i - 1];
        out[i] = 0;
      }
    }
    return out;
  }
  return current;
}

sealed class _OracleStep {
  const _OracleStep();
}

final class _OracleLeafStep extends _OracleStep {
  const _OracleLeafStep({required this.rgba, this.grade});
  final Uint8List rgba;
  final Map<String, dynamic>? grade;
}

final class _OracleAdjStep extends _OracleStep {
  const _OracleAdjStep({
    required this.adjCfg,
    this.gradeCfg,
    this.localTimeSec = 0.0,
  });
  final Map<String, dynamic> adjCfg;
  final Map<String, dynamic>? gradeCfg;
  final double localTimeSec;
}

final class _OracleNestedStep extends _OracleStep {
  const _OracleNestedStep({
    required this.innerBg,
    required this.steps,
    this.grade,
    this.opacity = 1.0,
  });
  final List<num> innerBg;
  final List<_OracleStep> steps;
  final Map<String, dynamic>? grade;
  final double opacity;
}

Uint8List _referenceCompound({
  required int outW,
  required int outH,
  required List<num> innerBg,
  required List<_OracleStep> steps,
  Map<String, dynamic>? outerGrade,
}) {
  final bg = _bg8(innerBg);
  var inner = _solid(outW, outH, bg[0], bg[1], bg[2], bg[3]);
  for (final step in steps) {
    switch (step) {
      case _OracleLeafStep leaf:
        final y = _gPrime(leaf.rgba, leaf.grade);
        _over(inner, y);
      case _OracleAdjStep adj:
        inner = _oracleApplyAdj(
          below: inner,
          width: outW,
          height: outH,
          adjCfg: adj.adjCfg,
          gradeCfg: adj.gradeCfg,
          localTimeSec: adj.localTimeSec,
          layerOpacity: _q16(1.0) / 65536.0,
          preserveZeroAlpha: true,
        );
      case _OracleNestedStep nested:
        var childRgba = _referenceCompound(
          outW: outW,
          outH: outH,
          innerBg: nested.innerBg,
          steps: nested.steps,
          outerGrade: nested.grade,
        );
        childRgba = _scaleAlphaQ16(childRgba, _q16(nested.opacity));
        _over(inner, childRgba);
    }
  }
  return _gPrime(inner, outerGrade);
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
// Document fixtures
// ---------------------------------------------------------------------------

Map<String, dynamic> _range(Q start, Q dur) => {
  'start': start.toJson(),
  'duration': dur.toJson(),
};

Map<String, dynamic> _gapJson(String id, String trackId, Q start, Q dur) => {
  'id': id,
  'trackId': trackId,
  'timelineRange': _range(start, dur),
};

Map<String, dynamic> _clipJson(
  String id,
  String trackId, {
  Q? start,
  required Q dur,
  Q? sourceStart,
  String sourceKind = 'asset',
  String? sourceId,
  bool enabled = true,
  Q? linearRate,
}) => {
  'candidateId': null,
  'effectIds': <String>[],
  'enabled': enabled,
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
  'sourceRange': _range(sourceStart ?? Q.of(0), dur * (linearRate ?? Q.of(1))),
  'timeMap': {'kind': 'linear', 'rate': (linearRate ?? Q.of(1)).toJson()},
  'timelineRange': _range(start ?? Q.of(0), dur),
  'trackId': trackId,
  'version': '1',
};

Map<String, dynamic> _videoTrackJson(
  String id,
  int order,
  String sequenceId,
  List<Map<String, dynamic>> items, {
  bool muted = false,
}) => {
  'busId': null,
  'id': id,
  'items': items,
  'kind': 'video',
  'locked': false,
  'muted': muted,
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

Map<String, dynamic> _buildMultiSeqJson({
  required List<Map<String, dynamic>> sequences,
  String rootSequenceId = 'sequence-main',
  int fpsNum = 10,
  int fpsDen = 1,
  int canvasW = 8,
  int canvasH = 8,
}) => <String, dynamic>{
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
  'projectId': 'gb1-pec-recursive-compound-fixture',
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
  'rootSequenceId': rootSequenceId,
  'scenes': <dynamic>[],
  'schemaVersion': '2.0.0',
  'scripts': <dynamic>[],
  'selectionGroups': <dynamic>[],
  'sequences': sequences,
  'shots': <dynamic>[],
  'title': 'GB1 PEC Recursive Compound Fixture',
  'transitions': <dynamic>[],
};

ProjectDocument _buildMultiSeqDoc({
  required List<Map<String, dynamic>> sequences,
  String rootSequenceId = 'sequence-main',
  int fpsNum = 10,
  int fpsDen = 1,
  int canvasW = 8,
  int canvasH = 8,
}) => ProjectDocument.fromJson(
  _buildMultiSeqJson(
    sequences: sequences,
    rootSequenceId: rootSequenceId,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
    canvasW: canvasW,
    canvasH: canvasH,
  ),
);

ProjectDocument _opacity(
  ProjectDocument doc,
  String clipId,
  Q at,
  double value,
) {
  final json = doc.toJson();
  final fxId = 'fx-op-$clipId';
  (json['effects'] as List).add({
    'enabled': true,
    'id': fxId,
    'keyframes': [
      {
        'id': '$fxId-k0',
        'param': 'value',
        'localTime': at.toJson(),
        'value': value,
        'interpolation': 'linear',
        'easing': null,
      },
    ],
    'owner': {'id': clipId, 'kind': 'clip'},
    'parameters': {'value': value},
    'extensions': <String, dynamic>{},
    'pluginVersion': '1.0.0',
    'type': 'opacity',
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

ProjectDocument _transform(
  ProjectDocument doc,
  String clipId, {
  double translateX = 0,
  double scaleX = 1,
  double scaleY = 1,
}) {
  final json = doc.toJson();
  final fxId = 'fx-tf-$clipId';
  (json['effects'] as List).add({
    'enabled': true,
    'id': fxId,
    'keyframes': <dynamic>[],
    'owner': {'id': clipId, 'kind': 'clip'},
    'parameters': {
      ...identityTransform2d,
      'translateX': translateX,
      'scaleX': scaleX,
      'scaleY': scaleY,
    },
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

/// Recursive isolated-leaf sampler: walks from rootSequenceId down the single
/// retained sequence chain to find the isolated asset leaf clip.
class _RecursiveSampler {
  _RecursiveSampler(this.leafFrames);

  final Map<String, ({int w, int h, Uint8List rgba})> leafFrames;
  static const int fallbackW = 8;
  static const int fallbackH = 8;
  int previewCalls = 0;
  int layerCalls = 0;
  final sampledLeafIds = <String>[];

  int get totalCalls => previewCalls + layerCalls;

  String? _findLeafClipId(Map<String, dynamic> docJson) {
    final seqById = <String, Map<String, dynamic>>{};
    for (final s in (docJson['sequences'] as List)) {
      final m = Map<String, dynamic>.from(s as Map);
      seqById[m['id'] as String] = m;
    }
    var curSeqId = docJson['rootSequenceId'] as String;
    final visited = <String>{};
    while (visited.add(curSeqId)) {
      final seq = seqById[curSeqId];
      if (seq == null) return null;
      Map<String, dynamic>? foundClip;
      for (final tr in (seq['tracks'] as List)) {
        final tm = tr as Map;
        if (tm['kind'] != 'video') continue;
        for (final it in (tm['items'] as List)) {
          final cm = it as Map;
          if (cm['source'] != null) {
            foundClip = Map<String, dynamic>.from(cm);
            break;
          }
        }
        if (foundClip != null) break;
      }
      if (foundClip == null) return null;
      final src = foundClip['source'] as Map;
      if (src['kind'] == 'sequence') {
        curSeqId = src['id'] as String;
        continue;
      }
      return foundClip['id'] as String;
    }
    return null;
  }

  Future<SourcePreviewFrame> preview(ProjectDocument doc, Q time) async {
    previewCalls++;
    return _frame(
      fallbackW,
      fallbackH,
      _solid(fallbackW, fallbackH, 10, 20, 30),
    );
  }

  Future<SourcePreviewFrame> layer(ProjectDocument doc, Q time) async {
    layerCalls++;
    final clipId = _findLeafClipId(doc.toJson());
    if (clipId != null) sampledLeafIds.add(clipId);
    final entry = clipId != null ? leafFrames[clipId] : null;
    if (entry != null) {
      return _frame(entry.w, entry.h, Uint8List.fromList(entry.rgba));
    }
    return _frame(
      fallbackW,
      fallbackH,
      _solid(fallbackW, fallbackH, 0, 0, 0, 0),
    );
  }
}

Future<({Uint8List preview, Uint8List export})> _renderPair({
  required ProjectDocument doc,
  required _RecursiveSampler sampler,
  required int frameIndex,
  Map<String, Map<String, dynamic>>? grades,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, Map<String, dynamic>>? masks,
  Map<String, Map<String, dynamic>>? retimes,
}) async {
  final beforeJson = jsonEncode(doc.toJson());
  final src = S1NativeCpuFrameSource(
    liveDocument: () => doc,
    previewDocumentAt: sampler.preview,
    previewLayerDocumentAt: sampler.layer,
  );
  final previewOut = await src(
    ProgramCompositorInput(
      snapshot: _snapshot(
        grades: grades,
        adjustments: adjustments,
        masks: masks,
        retimes: retimes,
      ),
      deliveryFrameIndex: frameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  final exportOut = await src(
    ProgramCompositorInput(
      snapshot: _snapshot(
        grades: grades,
        adjustments: adjustments,
        masks: masks,
        retimes: retimes,
        fixedProjectJson: doc.toJson(),
      ),
      deliveryFrameIndex: frameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  expect(
    jsonEncode(doc.toJson()),
    beforeJson,
    reason: 'doc must stay immutable',
  );
  expect(exportOut.width, previewOut.width);
  expect(exportOut.height, previewOut.height);
  expect(
    exportOut.rgba,
    orderedEquals(previewOut.rgba),
    reason: 'preview/export 0-LSB',
  );
  return (preview: previewOut.rgba, export: exportOut.rgba);
}

void main() {
  group(
    'GB1 PEC 2-c1: recursive nested compound clip grade & inner adjustments',
    () {
      test('T1: 3-level recursive nest composition order & grades (single-track & multi-track, 0-LSB)', () async {
        const w = 8;
        const h = 8;
        final leafV1 = _solid(w, h, 180, 60, 40, 255);
        final leafV2 = _topLeftBox(w, h, 40, 200, 90, alpha: 180);
        final leafMidSib = _rightHalf(w, h, 50, 90, 210, alpha: 200);
        final rootBase = _solid(w, h, 30, 50, 70, 255);

        ProjectDocument makeDoc({required bool multiTrack}) {
          final dur = Q.of(4);
          final grandSeq = _sequenceJson(
            id: 'seq-grand',
            background: const [0.1, 0.2, 0.3, 0.5],
            duration: dur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-grand-0', 0, 'seq-grand', [
                _clipJson('leaf-v1', 'vt-grand-0', dur: dur),
              ]),
              _videoTrackJson('vt-grand-1', 1, 'seq-grand', [
                _clipJson('leaf-v2', 'vt-grand-1', dur: dur),
              ]),
            ],
          );
          final midSeq = _sequenceJson(
            id: 'seq-mid',
            background: const [0.2, 0.1, 0.4, 0.4],
            duration: dur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-mid-0', 0, 'seq-mid', [
                _clipJson('leaf-mid-sib', 'vt-mid-0', dur: dur),
              ]),
              _videoTrackJson('vt-mid-1', 1, 'seq-mid', [
                _clipJson(
                  'nest-inner',
                  'vt-mid-1',
                  dur: dur,
                  sourceKind: 'sequence',
                  sourceId: 'seq-grand',
                ),
              ]),
            ],
          );
          final rootTracks = <Map<String, dynamic>>[
            if (multiTrack)
              _videoTrackJson('vt-root-0', 0, 'sequence-main', [
                _clipJson('root-base', 'vt-root-0', dur: dur),
              ]),
            _videoTrackJson(
              multiTrack ? 'vt-root-1' : 'vt-root-0',
              multiTrack ? 1 : 0,
              'sequence-main',
              [
                _clipJson(
                  'nest-outer',
                  multiTrack ? 'vt-root-1' : 'vt-root-0',
                  dur: dur,
                  sourceKind: 'sequence',
                  sourceId: 'seq-mid',
                ),
              ],
            ),
          ];
          final rootSeq = _sequenceJson(
            id: 'sequence-main',
            background: const [0, 0, 0, 1],
            duration: dur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: rootTracks,
          );
          return _buildMultiSeqDoc(sequences: [rootSeq, midSeq, grandSeq]);
        }

        final grades = <String, Map<String, dynamic>>{
          'leaf-v1': _leafGradeA,
          'leaf-v2': _leafGradeB,
          'nest-inner': _midGrade,
          'nest-outer': _outerGrade,
        };
        final leafMap = {
          'leaf-v1': (w: w, h: h, rgba: leafV1),
          'leaf-v2': (w: w, h: h, rgba: leafV2),
          'leaf-mid-sib': (w: w, h: h, rgba: leafMidSib),
          'root-base': (w: w, h: h, rgba: rootBase),
        };

        final expectedCompound = _referenceCompound(
          outW: w,
          outH: h,
          innerBg: const [0.2, 0.1, 0.4, 0.4],
          steps: [
            _OracleLeafStep(rgba: leafMidSib),
            _OracleNestedStep(
              innerBg: const [0.1, 0.2, 0.3, 0.5],
              steps: [
                _OracleLeafStep(rgba: leafV1, grade: _leafGradeA),
                _OracleLeafStep(rgba: leafV2, grade: _leafGradeB),
              ],
              grade: _midGrade,
            ),
          ],
          outerGrade: _outerGrade,
        );

        // Single-track
        final singleSampler = _RecursiveSampler(leafMap);
        final singlePair = await _renderPair(
          doc: makeDoc(multiTrack: false),
          sampler: singleSampler,
          frameIndex: 5,
          grades: grades,
        );
        final expectedSingle = _rootStack(
          w,
          h,
          const [0, 0, 0, 1],
          [(rgba: expectedCompound, opacityQ16: 65536)],
        );
        expect(singlePair.preview, orderedEquals(expectedSingle));

        // Multi-track
        final multiSampler = _RecursiveSampler(leafMap);
        final multiPair = await _renderPair(
          doc: makeDoc(multiTrack: true),
          sampler: multiSampler,
          frameIndex: 5,
          grades: grades,
        );
        final expectedMulti = _rootStack(
          w,
          h,
          const [0, 0, 0, 1],
          [
            (rgba: rootBase, opacityQ16: 65536),
            (rgba: expectedCompound, opacityQ16: 65536),
          ],
        );
        expect(multiPair.preview, orderedEquals(expectedMulti));
      });

      test('T2: per-layer time offsets, multi-level inner adjustment scope isolation & disabled skipping', () async {
        const w = 8;
        const h = 8;
        final leafGrand = _leftHalf(w, h, 200, 100, 50, alpha: 255);
        final leafMidBg = _rightHalf(w, h, 60, 140, 210, alpha: 255);
        final rootLow = _solid(w, h, 40, 60, 80, 255);

        // Root frameIndex=15 at 10fps -> t0 = 1.5s.
        // nest-outer: timelineRange [0.5, 3.0), sourceRange.start = 0.5 -> l0 = 1.0, u1 = 1.5s.
        // nest-inner in seq-mid: timelineRange [0.5, 2.5), sourceRange.start = 1.0 -> l1 = 1.0, u2 = 2.0s.
        // adj-grand in seq-grand: timelineRange [1.0, 2.5) -> l2 = 1.0s.
        // adj-mid in seq-mid: timelineRange [1.0, 2.5) -> l_mid = 0.5s.
        // adj-root in root: timelineRange [1.0, 3.0) -> l_root = 0.5s.
        ProjectDocument buildDoc({
          bool grandAdjEnabled = true,
          bool nestInnerEnabled = true,
        }) {
          final dur = Q.of(4);
          final grandDur = Q.of(5);
          final grandSeq = _sequenceJson(
            id: 'seq-grand',
            background: const [0, 0, 0, 0],
            duration: grandDur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-grand-0', 0, 'seq-grand', [
                _clipJson('leaf-grand', 'vt-grand-0', dur: grandDur),
              ]),
              _videoTrackJson('vt-grand-1', 1, 'seq-grand', [
                _gapJson('gap-grand-adj', 'vt-grand-1', Q.of(0), Q.of(1)),
                _clipJson(
                  'adj-grand',
                  'vt-grand-1',
                  start: Q.of(1),
                  dur: Q.of(4),
                  enabled: grandAdjEnabled,
                ),
              ]),
            ],
          );
          final midSeq = _sequenceJson(
            id: 'seq-mid',
            background: const [0, 0, 0, 0],
            duration: dur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-mid-0', 0, 'seq-mid', [
                _clipJson('leaf-mid-bg', 'vt-mid-0', dur: dur),
              ]),
              _videoTrackJson('vt-mid-1', 1, 'seq-mid', [
                _gapJson('gap-mid-inner', 'vt-mid-1', Q.of(0), Q.of(1, 2)),
                _clipJson(
                  'nest-inner',
                  'vt-mid-1',
                  start: Q.of(1, 2),
                  dur: Q.of(7, 2),
                  sourceStart: Q.of(1),
                  sourceKind: 'sequence',
                  sourceId: 'seq-grand',
                  enabled: nestInnerEnabled,
                ),
              ]),
              _videoTrackJson('vt-mid-2', 2, 'seq-mid', [
                _gapJson('gap-mid-adj', 'vt-mid-2', Q.of(0), Q.of(1)),
                _clipJson('adj-mid', 'vt-mid-2', start: Q.of(1), dur: Q.of(3)),
              ]),
            ],
          );
          final rootSeq = _sequenceJson(
            id: 'sequence-main',
            background: const [0, 0, 0, 1],
            duration: dur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-root-0', 0, 'sequence-main', [
                _clipJson('root-low', 'vt-root-0', dur: dur),
              ]),
              _videoTrackJson('vt-root-1', 1, 'sequence-main', [
                _gapJson('gap-root-outer', 'vt-root-1', Q.of(0), Q.of(1, 2)),
                _clipJson(
                  'nest-outer',
                  'vt-root-1',
                  start: Q.of(1, 2),
                  dur: Q.of(7, 2),
                  sourceStart: Q.of(1, 2),
                  sourceKind: 'sequence',
                  sourceId: 'seq-mid',
                ),
              ]),
              _videoTrackJson('vt-root-2', 2, 'sequence-main', [
                _gapJson('gap-root-adj', 'vt-root-2', Q.of(0), Q.of(1)),
                _clipJson(
                  'adj-root',
                  'vt-root-2',
                  start: Q.of(1),
                  dur: Q.of(3),
                ),
              ]),
            ],
          );
          return _buildMultiSeqDoc(sequences: [rootSeq, midSeq, grandSeq]);
        }

        const adjGrandCfg = <String, dynamic>{
          'adjustment': true,
          'lift': 0.5,
          'curve': {
            'property': 'intensity',
            'keys': [
              {'time': 0.0, 'value': 0.2},
              {'time': 2.0, 'value': 1.0},
            ],
          },
        };
        const adjMidCfg = <String, dynamic>{
          'adjustment': true,
          'lift': -0.25,
          'curve': {
            'property': 'intensity',
            'keys': [
              {'time': 0.0, 'value': 0.4},
              {'time': 1.0, 'value': 0.9},
            ],
          },
        };
        const adjRootCfg = <String, dynamic>{'adjustment': true, 'lift': 0.0};
        final grades = <String, Map<String, dynamic>>{
          'adj-grand': _adjGrandGrade,
          'adj-mid': _adjMidGrade,
          'adj-root': _adjRootGrade,
        };
        final adjustments = <String, Map<String, dynamic>>{
          'adj-grand': adjGrandCfg,
          'adj-mid': adjMidCfg,
          'adj-root': adjRootCfg,
        };
        final leafMap = {
          'leaf-grand': (w: w, h: h, rgba: leafGrand),
          'leaf-mid-bg': (w: w, h: h, rgba: leafMidBg),
          'root-low': (w: w, h: h, rgba: rootLow),
        };

        // Active full multi-level adjustments
        final sampler1 = _RecursiveSampler(leafMap);
        final pair1 = await _renderPair(
          doc: buildDoc(),
          sampler: sampler1,
          frameIndex: 15,
          grades: grades,
          adjustments: adjustments,
        );
        final expectedCompound1 = _referenceCompound(
          outW: w,
          outH: h,
          innerBg: const [0, 0, 0, 0],
          steps: [
            _OracleLeafStep(rgba: leafMidBg),
            _OracleNestedStep(
              innerBg: const [0, 0, 0, 0],
              steps: [
                _OracleLeafStep(rgba: leafGrand),
                const _OracleAdjStep(
                  adjCfg: adjGrandCfg,
                  gradeCfg: _adjGrandGrade,
                  localTimeSec: 1.0,
                ),
              ],
            ),
            const _OracleAdjStep(
              adjCfg: adjMidCfg,
              gradeCfg: _adjMidGrade,
              localTimeSec: 0.5,
            ),
          ],
        );
        final belowRootAdj1 = _rootStack(
          w,
          h,
          const [0, 0, 0, 1],
          [
            (rgba: rootLow, opacityQ16: 65536),
            (rgba: expectedCompound1, opacityQ16: 65536),
          ],
        );
        final expected1 = _oracleApplyAdj(
          below: belowRootAdj1,
          width: w,
          height: h,
          adjCfg: adjRootCfg,
          gradeCfg: _adjRootGrade,
          localTimeSec: 0.5,
          preserveZeroAlpha: false,
        );
        expect(pair1.preview, orderedEquals(expected1));

        // Disabled intermediate compound skips leaf-grand sampling completely
        final samplerDisabled = _RecursiveSampler(leafMap);
        final pairDisabled = await _renderPair(
          doc: buildDoc(nestInnerEnabled: false),
          sampler: samplerDisabled,
          frameIndex: 15,
          grades: grades,
          adjustments: adjustments,
        );
        expect(samplerDisabled.sampledLeafIds, isNot(contains('leaf-grand')));
        final expectedCompoundDisabled = _referenceCompound(
          outW: w,
          outH: h,
          innerBg: const [0, 0, 0, 0],
          steps: [
            _OracleLeafStep(rgba: leafMidBg),
            const _OracleAdjStep(
              adjCfg: adjMidCfg,
              gradeCfg: _adjMidGrade,
              localTimeSec: 0.5,
            ),
          ],
        );
        final belowRootDisabled = _rootStack(
          w,
          h,
          const [0, 0, 0, 1],
          [
            (rgba: rootLow, opacityQ16: 65536),
            (rgba: expectedCompoundDisabled, opacityQ16: 65536),
          ],
        );
        final expectedDisabled = _oracleApplyAdj(
          below: belowRootDisabled,
          width: w,
          height: h,
          adjCfg: adjRootCfg,
          gradeCfg: _adjRootGrade,
          localTimeSec: 0.5,
          preserveZeroAlpha: false,
        );
        expect(pairDisabled.preview, orderedEquals(expectedDisabled));
      });

      test('T3: multi-layer group opacity & semi-transparent/opaque inner backgrounds (single application)', () async {
        const w = 8;
        const h = 8;
        final leafGrand = _topLeftBox(w, h, 220, 80, 40, alpha: 200);
        final dur = Q.of(4);
        final grandSeq = _sequenceJson(
          id: 'seq-grand',
          background: const [0.1, 0.5, 0.2, 0.5],
          duration: dur,
          fpsNum: 10,
          fpsDen: 1,
          tracks: [
            _videoTrackJson('vt-grand-0', 0, 'seq-grand', [
              _clipJson('leaf-grand', 'vt-grand-0', dur: dur),
            ]),
          ],
        );
        final midSeq = _sequenceJson(
          id: 'seq-mid',
          background: const [0.2, 0.2, 0.6, 0.6],
          duration: dur,
          fpsNum: 10,
          fpsDen: 1,
          tracks: [
            _videoTrackJson('vt-mid-0', 0, 'seq-mid', [
              _clipJson(
                'nest-inner',
                'vt-mid-0',
                dur: dur,
                sourceKind: 'sequence',
                sourceId: 'seq-grand',
              ),
            ]),
          ],
        );
        final rootSeq = _sequenceJson(
          id: 'sequence-main',
          background: const [0.05, 0.05, 0.1, 1.0],
          duration: dur,
          fpsNum: 10,
          fpsDen: 1,
          tracks: [
            _videoTrackJson('vt-root-0', 0, 'sequence-main', [
              _clipJson(
                'nest-outer',
                'vt-root-0',
                dur: dur,
                sourceKind: 'sequence',
                sourceId: 'seq-mid',
              ),
            ]),
          ],
        );
        var doc = _buildMultiSeqDoc(sequences: [rootSeq, midSeq, grandSeq]);
        doc = _opacity(doc, 'nest-inner', Q.of(0), 0.5);
        doc = _opacity(doc, 'nest-outer', Q.of(0), 0.5);

        final grades = <String, Map<String, dynamic>>{
          'leaf-grand': _leafGradeA,
          'nest-inner': _midGrade,
          'nest-outer': _outerGrade,
        };
        final sampler = _RecursiveSampler({
          'leaf-grand': (w: w, h: h, rgba: leafGrand),
        });
        final pair = await _renderPair(
          doc: doc,
          sampler: sampler,
          frameIndex: 2,
          grades: grades,
        );
        final expectedCompound = _referenceCompound(
          outW: w,
          outH: h,
          innerBg: const [0.2, 0.2, 0.6, 0.6],
          steps: [
            _OracleNestedStep(
              innerBg: const [0.1, 0.5, 0.2, 0.5],
              steps: [_OracleLeafStep(rgba: leafGrand, grade: _leafGradeA)],
              grade: _midGrade,
              opacity: 0.5,
            ),
          ],
          outerGrade: _outerGrade,
        );
        final expected = _rootStack(
          w,
          h,
          const [0.05, 0.05, 0.1, 1.0],
          [(rgba: expectedCompound, opacityQ16: _q16(0.5))],
        );
        expect(pair.preview, orderedEquals(expected));
      });

      test('T4: max depth boundary (depth 8 = NestResolver.maxDepth) & valid DAG reuse', () async {
        const w = 8;
        const h = 8;
        final dur = Q.of(4);
        final leafRgba = _leftHalf(w, h, 210, 90, 60, alpha: 255);

        // Build depth 8 chain: seq-0 (root) -> c0 -> seq-1 -> c1 -> ... -> c6 -> seq-7 -> leaf-d8
        // pathClipIds = [c0, c1, c2, c3, c4, c5, c6, leaf-d8], length == 8 == NestResolver.maxDepth.
        final seqs = <Map<String, dynamic>>[];
        for (var d = 0; d < 7; d++) {
          final seqId = d == 0 ? 'sequence-main' : 'seq-$d';
          final nextSeqId = 'seq-${d + 1}';
          seqs.add(
            _sequenceJson(
              id: seqId,
              background: d == 0 ? const [0, 0, 0, 1] : const [0, 0, 0, 0],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-$d-0', 0, seqId, [
                  _clipJson(
                    'nest-$d',
                    'vt-$d-0',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: nextSeqId,
                  ),
                ]),
              ],
            ),
          );
        }
        seqs.add(
          _sequenceJson(
            id: 'seq-7',
            background: const [0, 0, 0, 0],
            duration: dur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-7-0', 0, 'seq-7', [
                _clipJson('leaf-d8', 'vt-7-0', dur: dur),
              ]),
              _videoTrackJson('vt-7-1', 1, 'seq-7', [
                _clipJson('adj-d8', 'vt-7-1', dur: dur),
              ]),
            ],
          ),
        );
        final doc8 = _buildMultiSeqDoc(sequences: seqs);
        const adjD8Cfg = <String, dynamic>{'adjustment': true, 'lift': 0.25};
        final grades8 = <String, Map<String, dynamic>>{
          'leaf-d8': _leafGradeA,
          'adj-d8': _adjGrandGrade,
          'nest-3': _midGrade,
          'nest-0': _outerGrade,
        };
        final adjustments8 = <String, Map<String, dynamic>>{'adj-d8': adjD8Cfg};

        final sampler8 = _RecursiveSampler({
          'leaf-d8': (w: w, h: h, rgba: leafRgba),
        });
        final pair8 = await _renderPair(
          doc: doc8,
          sampler: sampler8,
          frameIndex: 3,
          grades: grades8,
          adjustments: adjustments8,
        );

        // Build expected oracle bottom-up for depth 8
        _OracleStep cur = _OracleNestedStep(
          innerBg: const [0, 0, 0, 0],
          steps: [
            _OracleLeafStep(rgba: leafRgba, grade: _leafGradeA),
            const _OracleAdjStep(
              adjCfg: adjD8Cfg,
              gradeCfg: _adjGrandGrade,
              localTimeSec: 0.3,
            ),
          ],
        );
        for (var d = 5; d >= 1; d--) {
          cur = _OracleNestedStep(
            innerBg: const [0, 0, 0, 0],
            steps: [cur],
            grade: d == 3 ? _midGrade : null,
          );
        }
        final expectedCompound8 = _referenceCompound(
          outW: w,
          outH: h,
          innerBg: const [0, 0, 0, 0],
          steps: [cur],
          outerGrade: _outerGrade,
        );
        final expected8 = _rootStack(
          w,
          h,
          const [0, 0, 0, 1],
          [(rgba: expectedCompound8, opacityQ16: 65536)],
        );
        expect(pair8.preview, orderedEquals(expected8));

        // Valid DAG reuse: same seq-shared referenced by two tracks in seq-mid
        final sharedLeaf = _topLeftBox(w, h, 180, 120, 60, alpha: 180);
        final sharedSeq = _sequenceJson(
          id: 'seq-shared',
          background: const [0, 0, 0, 0],
          duration: dur,
          fpsNum: 10,
          fpsDen: 1,
          tracks: [
            _videoTrackJson('vt-sh-0', 0, 'seq-shared', [
              _clipJson('leaf-shared', 'vt-sh-0', dur: dur),
            ]),
          ],
        );
        final dagMid = _sequenceJson(
          id: 'seq-mid',
          background: const [0, 0, 0, 0],
          duration: dur,
          fpsNum: 10,
          fpsDen: 1,
          tracks: [
            _videoTrackJson('vt-dm-0', 0, 'seq-mid', [
              _clipJson(
                'nest-a',
                'vt-dm-0',
                dur: dur,
                sourceKind: 'sequence',
                sourceId: 'seq-shared',
              ),
            ]),
            _videoTrackJson('vt-dm-1', 1, 'seq-mid', [
              _clipJson(
                'nest-b',
                'vt-dm-1',
                dur: dur,
                sourceKind: 'sequence',
                sourceId: 'seq-shared',
              ),
            ]),
          ],
        );
        final dagRoot = _sequenceJson(
          id: 'sequence-main',
          background: const [0, 0, 0, 1],
          duration: dur,
          fpsNum: 10,
          fpsDen: 1,
          tracks: [
            _videoTrackJson('vt-dr-0', 0, 'sequence-main', [
              _clipJson(
                'nest-outer',
                'vt-dr-0',
                dur: dur,
                sourceKind: 'sequence',
                sourceId: 'seq-mid',
              ),
            ]),
          ],
        );
        final dagDoc = _buildMultiSeqDoc(
          sequences: [dagRoot, dagMid, sharedSeq],
        );
        final dagSampler = _RecursiveSampler({
          'leaf-shared': (w: w, h: h, rgba: sharedLeaf),
        });
        final dagPair = await _renderPair(
          doc: dagDoc,
          sampler: dagSampler,
          frameIndex: 1,
          grades: const {'nest-a': _leafGradeA, 'nest-b': _leafGradeB},
        );
        final expectedDagCompound = _referenceCompound(
          outW: w,
          outH: h,
          innerBg: const [0, 0, 0, 0],
          steps: [
            _OracleNestedStep(
              innerBg: const [0, 0, 0, 0],
              steps: [_OracleLeafStep(rgba: sharedLeaf)],
              grade: _leafGradeA,
            ),
            _OracleNestedStep(
              innerBg: const [0, 0, 0, 0],
              steps: [_OracleLeafStep(rgba: sharedLeaf)],
              grade: _leafGradeB,
            ),
          ],
        );
        expect(
          dagPair.preview,
          orderedEquals(
            _rootStack(
              w,
              h,
              const [0, 0, 0, 1],
              [(rgba: expectedDagCompound, opacityQ16: 65536)],
            ),
          ),
        );
      });

      test('T5: cycle, over-depth (>8) & pre-sample Fail-Closed (strictly 0 samples)', () async {
        const w = 8;
        const h = 8;
        final dur = Q.of(4);
        final leafRgba = _solid(w, h, 100, 150, 200);

        Future<void> expectFailClosed({
          required ProjectDocument doc,
          required Object expectedCode,
          Map<String, dynamic>? fixedProjectJson,
          Map<String, Map<String, dynamic>>? grades,
          Map<String, Map<String, dynamic>>? adjustments,
          Map<String, Map<String, dynamic>>? masks,
          Map<String, Map<String, dynamic>>? retimes,
          bool omitLayerSampler = false,
        }) async {
          final sampler = _RecursiveSampler({
            'leaf-grand': (w: w, h: h, rgba: leafRgba),
            'leaf-d9': (w: w, h: h, rgba: leafRgba),
          });
          final src = S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: sampler.preview,
            previewLayerDocumentAt: omitLayerSampler ? null : sampler.layer,
          );
          await expectLater(
            () => src(
              ProgramCompositorInput(
                snapshot: _snapshot(
                  grades: grades,
                  adjustments: adjustments,
                  masks: masks,
                  retimes: retimes,
                  fixedProjectJson: fixedProjectJson,
                ),
                deliveryFrameIndex: 2,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                expectedCode,
              ),
            ),
          );
          expect(
            sampler.totalCalls,
            0,
            reason: 'must fail closed with 0 samples for $expectedCode',
          );
        }

        // 1. Over-depth (depth 9 > NestResolver.maxDepth = 8) -> NEST_DEPTH
        final seqs9 = <Map<String, dynamic>>[];
        for (var d = 0; d < 8; d++) {
          final seqId = d == 0 ? 'sequence-main' : 'seq-$d';
          seqs9.add(
            _sequenceJson(
              id: seqId,
              background: d == 0 ? const [0, 0, 0, 1] : const [0, 0, 0, 0],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-$d-0', 0, seqId, [
                  _clipJson(
                    'nest-$d',
                    'vt-$d-0',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-${d + 1}',
                  ),
                ]),
              ],
            ),
          );
        }
        seqs9.add(
          _sequenceJson(
            id: 'seq-8',
            background: const [0, 0, 0, 0],
            duration: dur,
            fpsNum: 10,
            fpsDen: 1,
            tracks: [
              _videoTrackJson('vt-8-0', 0, 'seq-8', [
                _clipJson('leaf-d9', 'vt-8-0', dur: dur),
              ]),
            ],
          ),
        );
        final dummyLiveDoc = _buildMultiSeqDoc(
          sequences: [
            _sequenceJson(
              id: 'sequence-main',
              background: const [0, 0, 0, 1],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-dummy-0', 0, 'sequence-main', [
                  _clipJson('leaf-dummy', 'vt-dummy-0', dur: dur),
                ]),
              ],
            ),
          ],
        );
        await expectFailClosed(
          doc: dummyLiveDoc,
          fixedProjectJson: _buildMultiSeqJson(sequences: seqs9),
          expectedCode: 'NEST_DEPTH',
          grades: const {'nest-0': _outerGrade},
        );

        // 2. Cycle (seq-mid -> seq-grand -> seq-mid) -> NEST_CYCLE
        final cycJson = _buildMultiSeqJson(
          sequences: [
            _sequenceJson(
              id: 'sequence-main',
              background: const [0, 0, 0, 1],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-r-0', 0, 'sequence-main', [
                  _clipJson(
                    'nest-outer',
                    'vt-r-0',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-mid',
                  ),
                ]),
              ],
            ),
            _sequenceJson(
              id: 'seq-mid',
              background: const [0, 0, 0, 0],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-m-0', 0, 'seq-mid', [
                  _clipJson(
                    'nest-inner',
                    'vt-m-0',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-grand',
                  ),
                ]),
              ],
            ),
            _sequenceJson(
              id: 'seq-grand',
              background: const [0, 0, 0, 0],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-g-0', 0, 'seq-grand', [
                  _clipJson(
                    'nest-back',
                    'vt-g-0',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-mid',
                  ),
                ]),
              ],
            ),
          ],
        );
        await expectFailClosed(
          doc: dummyLiveDoc,
          fixedProjectJson: cycJson,
          expectedCode: anyOf('NEST_CYCLE', 'REFERENCE_CYCLE'),
          grades: const {'nest-outer': _outerGrade},
        );

        // Base 3-level doc helper for remaining pre-sample Fail-Closed checks
        ProjectDocument base3({
          Q? innerRate,
          bool addTrack0Adj = false,
          bool addGrandTransition = false,
          bool pinSnapshot = false,
        }) {
          final gDur = innerRate != null ? dur * innerRate : dur;
          final grandTracks = <Map<String, dynamic>>[
            _videoTrackJson('vt-g-0', 0, 'seq-grand', [
              _clipJson('leaf-grand', 'vt-g-0', dur: gDur),
            ]),
            if (!addTrack0Adj)
              _videoTrackJson('vt-g-1', 1, 'seq-grand', [
                _clipJson('adj-grand', 'vt-g-1', dur: gDur),
              ]),
          ];
          final midClip = _clipJson(
            'nest-inner',
            'vt-m-0',
            dur: dur,
            sourceKind: 'sequence',
            sourceId: 'seq-grand',
            linearRate: innerRate,
          );
          if (pinSnapshot) {
            (midClip['source'] as Map)['version'] = '0';
          }
          final j = _buildMultiSeqJson(
            sequences: [
              _sequenceJson(
                id: 'sequence-main',
                background: const [0, 0, 0, 1],
                duration: dur,
                fpsNum: 10,
                fpsDen: 1,
                tracks: [
                  _videoTrackJson('vt-r-0', 0, 'sequence-main', [
                    _clipJson(
                      'nest-outer',
                      'vt-r-0',
                      dur: dur,
                      sourceKind: 'sequence',
                      sourceId: 'seq-mid',
                    ),
                  ]),
                ],
              ),
              _sequenceJson(
                id: 'seq-mid',
                background: const [0, 0, 0, 0],
                duration: dur,
                fpsNum: 10,
                fpsDen: 1,
                tracks: [
                  _videoTrackJson('vt-m-0', 0, 'seq-mid', [midClip]),
                ],
              ),
              _sequenceJson(
                id: 'seq-grand',
                background: const [0, 0, 0, 0],
                duration: gDur,
                fpsNum: 10,
                fpsDen: 1,
                tracks: grandTracks,
              ),
            ],
          );
          if (pinSnapshot) {
            (j['retainedSources'] as List).add({
              'kind': 'sequence',
              'id': 'seq-grand',
              'version': '0',
              'definitionBlobHash': _hash,
              'dependencyBlobHashes': <String>[],
            });
            return ProjectDocument.fromJson(j);
          }
          if (!addGrandTransition) return ProjectDocument.fromJson(j);
          final grandSeq = (j['sequences'] as List)[2] as Map;
          final tr0 = (grandSeq['tracks'] as List)[0] as Map;
          tr0['items'] = [
            _clipJson('leaf-grand', 'vt-g-0', start: Q.of(0), dur: Q.of(2)),
            _clipJson(
              'leaf-grand-b',
              'vt-g-0',
              start: Q.of(2),
              dur: Q.of(2),
              sourceStart: Q.of(2),
            ),
          ];
          (j['transitions'] as List).add({
            'id': 'tr-grand-0',
            'version': '1',
            'sequenceId': 'seq-grand',
            'trackId': 'vt-g-0',
            'leftClipId': 'leaf-grand',
            'rightClipId': 'leaf-grand-b',
            'cut': Q.of(2).toJson(),
            'before': Q.of(1, 2).toJson(),
            'after': Q.of(1, 2).toJson(),
            'kind': 'dissolve',
            'curve': 'linear',
            'missingHandlePolicy': 'reject',
            'enabled': true,
          });
          return ProjectDocument.fromJson(j);
        }

        // 3. Intermediate non-identity transform2d (now admitted offscreen by PEC 2-c3-a)
        {
          final grandLeafRgba = _leftHalf(8, 8, 220, 90, 40);
          final offCanvasDoc = _transform(base3(), 'nest-inner', translateX: 12);
          final offSampler = _RecursiveSampler({
            'leaf-grand': (w: 8, h: 8, rgba: grandLeafRgba),
          });
          final offPair = await _renderPair(
            doc: offCanvasDoc,
            sampler: offSampler,
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
          );
          expect(
            offPair.preview,
            orderedEquals(_rootStack(8, 8, const [0, 0, 0, 1], const [])),
          );

          final visDoc = _transform(base3(), 'nest-inner', translateX: 2);
          final visSampler = _RecursiveSampler({
            'leaf-grand': (w: 8, h: 8, rgba: grandLeafRgba),
          });
          final visPair = await _renderPair(
            doc: visDoc,
            sampler: visSampler,
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
          );
          final shiftedLeaf = Uint8List(8 * 8 * 4);
          for (var y = 0; y < 8; y++) {
            for (var x = 2; x < 8; x++) {
              final srcOff = (y * 8 + (x - 2)) * 4;
              final dstOff = (y * 8 + x) * 4;
              shiftedLeaf[dstOff] = grandLeafRgba[srcOff];
              shiftedLeaf[dstOff + 1] = grandLeafRgba[srcOff + 1];
              shiftedLeaf[dstOff + 2] = grandLeafRgba[srcOff + 2];
              shiftedLeaf[dstOff + 3] = grandLeafRgba[srcOff + 3];
            }
          }
          final expectedVis = _rootStack(8, 8, const [0, 0, 0, 1], [
            (rgba: _gPrime(shiftedLeaf, _outerGrade), opacityQ16: 65536),
          ]);
          expect(visPair.preview, orderedEquals(expectedVis));

          // Valid transform combined with a masked adjustment layer renders (PEC 2-c3-b2).
          {
          final comparisonDoc = _transform(base3(), 'nest-inner', translateX: 2);
          final masked = await _renderPair(
            doc: comparisonDoc,
            sampler: _RecursiveSampler({'leaf-grand': (w: 8, h: 8, rgba: _solid(8, 8, 210, 60, 40))}),
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
            adjustments: const {'adj-grand': {'adjustment': true, 'lift': 0.5, 'mask': 'circle'}},
          );
          final full = await _renderPair(
            doc: comparisonDoc,
            sampler: _RecursiveSampler({'leaf-grand': (w: 8, h: 8, rgba: _solid(8, 8, 210, 60, 40))}),
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
            adjustments: const {'adj-grand': {'adjustment': true, 'lift': 0.5}},
          );
          expect(masked.preview, isNot(orderedEquals(full.preview)));
        }
        }

        // 4. Deep track-0 adjustment layer
        await expectFailClosed(
          doc: base3(addTrack0Adj: true),
          expectedCode: 'UNSUPPORTED_EDIT_TECHNIQUE',
          adjustments: const {
            'leaf-grand': {'adjustment': true, 'lift': 0.5},
          },
        );

        // 5. Deep masked adjustment layer
        {
          final comparisonDoc = base3();
          final masked = await _renderPair(
            doc: comparisonDoc,
            sampler: _RecursiveSampler({'leaf-grand': (w: 8, h: 8, rgba: _solid(8, 8, 210, 60, 40))}),
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
            adjustments: const {'adj-grand': {'adjustment': true, 'lift': 0.5, 'mask': 'circle'}},
          );
          final full = await _renderPair(
            doc: comparisonDoc,
            sampler: _RecursiveSampler({'leaf-grand': (w: 8, h: 8, rgba: _solid(8, 8, 210, 60, 40))}),
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
            adjustments: const {'adj-grand': {'adjustment': true, 'lift': 0.5}},
          );
          expect(masked.preview, isNot(orderedEquals(full.preview)));
        }

        // 6. Deep motionMask now renders (PEC 2-c3-b1)
        {
          final maskDoc = base3();
          final leafRgba = _solid(8, 8, 210, 60, 40);
          final unmasked = await _renderPair(
            doc: maskDoc,
            sampler: _RecursiveSampler({'leaf-grand': (w: 8, h: 8, rgba: leafRgba)}),
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
          );
          final masked = await _renderPair(
            doc: maskDoc,
            sampler: _RecursiveSampler({'leaf-grand': (w: 8, h: 8, rgba: leafRgba)}),
            frameIndex: 2,
            grades: const {'nest-outer': _outerGrade},
            masks: const {'leaf-grand': {'mask': 'circle'}},
          );
          expect(masked.preview, isNot(orderedEquals(unmasked.preview)));
        }

        // 7. Intermediate non-1x speed (I-007 still refused)
        await expectFailClosed(
          doc: base3(innerRate: Q.of(2)),
          expectedCode: 'UNSUPPORTED_EDIT_TECHNIQUE',
          grades: const {'nest-outer': _outerGrade},
        );

        // 8. Intermediate retime
        await expectFailClosed(
          doc: base3(),
          expectedCode: 'UNSUPPORTED_EDIT_TECHNIQUE',
          grades: const {'nest-outer': _outerGrade},
          retimes: const {
            'nest-inner': {'pecReverse': true},
          },
        );

        // 9. Deep transition -> NEST_TRANSITION_UNSUPPORTED (or UNSUPPORTED_EDIT_TECHNIQUE)
        final trSampler = _RecursiveSampler({
          'leaf-grand': (w: w, h: h, rgba: leafRgba),
        });
        final trSrc = S1NativeCpuFrameSource(
          liveDocument: () => base3(addGrandTransition: true),
          previewDocumentAt: trSampler.preview,
          previewLayerDocumentAt: trSampler.layer,
        );
        await expectLater(
          () => trSrc(
            ProgramCompositorInput(
              snapshot: _snapshot(grades: const {'nest-outer': _outerGrade}),
              deliveryFrameIndex: 20,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.toString(),
              'code:detail',
              anyOf(
                contains('NEST_TRANSITION_UNSUPPORTED'),
                contains('TRANSITION_PROFILE_UNSUPPORTED'),
              ),
            ),
          ),
        );
        expect(trSampler.totalCalls, 0);

        // 10. Historical snapshot pin with grade -> refused with 0 samples
        await expectFailClosed(
          doc: base3(pinSnapshot: true),
          expectedCode: anyOf(
            'UNSUPPORTED_EDIT_TECHNIQUE',
            'NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED',
          ),
          grades: const {'nest-outer': _outerGrade},
        );

        // 11. Zero-opacity invalid 3D LUT -> CLIP_COLOR_GRADE_LUT_INVALID
        await expectFailClosed(
          doc: _opacity(base3(), 'nest-inner', Q.of(0), 0.0),
          expectedCode: 'CLIP_COLOR_GRADE_LUT_INVALID',
          grades: const {'nest-inner': _badLutGrade},
        );

        // 12. Invalid adjustment layer spec -> CLIP_ADJUSTMENT_LAYER_INVALID
        await expectFailClosed(
          doc: base3(),
          expectedCode: 'CLIP_ADJUSTMENT_LAYER_INVALID',
          adjustments: const {
            'adj-grand': {'adjustment': 'not-a-bool'},
          },
        );

        // 13. Missing previewLayerDocumentAt -> CANVAS_RENDER_POLICY_NOT_IMPLEMENTED
        await expectFailClosed(
          doc: base3(),
          expectedCode: 'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED',
          grades: const {'nest-outer': _outerGrade},
          omitLayerSampler: true,
        );
      });

      test('T6: lossless Undo/Redo state round-trip & multi-frame determinism on single instance', () async {
        const w = 8;
        const h = 8;
        final dur = Q.of(4);
        final leafGrand = _leftHalf(w, h, 190, 110, 70, alpha: 255);

        final doc = _buildMultiSeqDoc(
          sequences: [
            _sequenceJson(
              id: 'sequence-main',
              background: const [0, 0, 0, 1],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-r-0', 0, 'sequence-main', [
                  _clipJson(
                    'nest-outer',
                    'vt-r-0',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-mid',
                  ),
                ]),
              ],
            ),
            _sequenceJson(
              id: 'seq-mid',
              background: const [0, 0, 0, 0],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-m-0', 0, 'seq-mid', [
                  _clipJson(
                    'nest-inner',
                    'vt-m-0',
                    dur: dur,
                    sourceKind: 'sequence',
                    sourceId: 'seq-grand',
                  ),
                ]),
                _videoTrackJson('vt-m-1', 1, 'seq-mid', [
                  _clipJson('adj-mid', 'vt-m-1', dur: dur),
                ]),
              ],
            ),
            _sequenceJson(
              id: 'seq-grand',
              background: const [0, 0, 0, 0],
              duration: dur,
              fpsNum: 10,
              fpsDen: 1,
              tracks: [
                _videoTrackJson('vt-g-0', 0, 'seq-grand', [
                  _clipJson('leaf-grand', 'vt-g-0', dur: dur),
                ]),
              ],
            ),
          ],
        );

        final sampler = _RecursiveSampler({
          'leaf-grand': (w: w, h: h, rgba: leafGrand),
        });
        final src = S1NativeCpuFrameSource(
          liveDocument: () => doc,
          previewDocumentAt: sampler.preview,
          previewLayerDocumentAt: sampler.layer,
        );

        final snapA = _snapshot(grades: const {'leaf-grand': _leafGradeA});
        final snapB = _snapshot(
          grades: const {
            'leaf-grand': _leafGradeA,
            'adj-mid': _adjMidGrade,
            'nest-outer': _outerGrade,
          },
          adjustments: const {
            'adj-mid': {'adjustment': true, 'lift': 0.25},
          },
        );

        Future<Uint8List> run(NormalizedTimelineSnapshot s, int f) async =>
            (await src(
              ProgramCompositorInput(
                snapshot: s,
                deliveryFrameIndex: f,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            )).rgba;

        final a1 = await run(snapA, 4);
        final b1 = await run(snapB, 4);
        final a2 = await run(snapA, 4); // Undo
        final b2 = await run(snapB, 4); // Redo

        expect(a2, orderedEquals(a1));
        expect(b2, orderedEquals(b1));
        expect(b1, isNot(orderedEquals(a1)));
      });
    },
  );
}
