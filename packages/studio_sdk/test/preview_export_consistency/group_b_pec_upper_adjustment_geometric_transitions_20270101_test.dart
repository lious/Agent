import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show ClipAdjustmentLayerSpec;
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
const _v1Id = '01950000-0000-7000-8000-000000000201';
const _v2Id = '01950000-0000-7000-8000-000000000202';
const _v3Id = '01950000-0000-7000-8000-000000000203';

const _badCubeLut = '''
TITLE "Broken"
LUT_3D_SIZE 2
0.0 0.0 0.0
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

/// Spatially distinct RGBA pattern so any unintended movement of belowRgba
/// immediately causes a pixel mismatch.
Uint8List _distinctPatternRgba(int w, int h) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final idx = (y * w + x) * 4;
      out[idx] = (40 + x * 11).clamp(0, 255);
      out[idx + 1] = (50 + y * 10).clamp(0, 255);
      out[idx + 2] = (70 + ((x * 5 + y * 7) % 120)).clamp(0, 255);
      out[idx + 3] = 255;
    }
  }
  return out;
}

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
  Q start,
  Q dur, {
  List<String> effectIds = const [],
}) => {
  'candidateId': null,
  'effectIds': List<String>.from(effectIds),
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
    'duration': dur.toJson(),
    'start': start.toJson(),
  },
  'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
  'timelineRange': {
    'duration': dur.toJson(),
    'start': start.toJson(),
  },
  'trackId': trackId,
  'version': '1',
};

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

ProjectDocument _buildDoc({
  required int canvasWidth,
  required int canvasHeight,
  required Q duration,
  int fpsNum = 24,
  int fpsDen = 1,
  Q? assetDuration,
  required List<Map<String, dynamic>> tracks,
  List<Map<String, dynamic>> effects = const [],
}) {
  final aDur = assetDuration ?? (duration + Q.of(2));
  return ProjectDocument.fromJson({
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
            'duration': aDur.toJson(),
            'height': canvasHeight,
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
    'projectId': 'gb1-upper-adj-geo-20270101',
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
        'backgroundRGBA': [0, 0, 0, 1],
        'canvas': {
          'height': canvasHeight,
          'pixelAspect': {'d': 1, 'n': '1'},
          'width': canvasWidth,
        },
        'duration': duration.toJson(),
        'frameRate': {'d': fpsDen, 'n': fpsNum},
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
    'title': 'GB1 Upper Adjustment Geometric Transitions',
    'transitions': <dynamic>[],
  });
}

NormalizedTimelineSnapshot _snapshot({
  Map<String, Map<String, Object?>>? adjustments,
  Map<String, Map<String, Object?>>? retimes,
  Map<String, Map<String, Object?>>? grades,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  clipAdjustmentLayersByClipId: adjustments,
  clipRetimeByClipId: retimes,
  clipColorGradesByClipId: grades,
);

/// Builds a two-track doc (V1 full-length video, V2 two adjacent clips at cut)
/// and applies [geoOp] on V2.
ProjectDocument _buildUpperGeoDoc({
  required int width,
  required int height,
  required int fpsNum,
  required int fpsDen,
  required int halfFrames,
  required EditOperation geoOp,
  List<Map<String, dynamic>> extraTracks = const [],
  List<Map<String, dynamic>> effects = const [],
  List<String> leftEffectIds = const [],
  List<String> rightEffectIds = const [],
}) {
  final fps = FrameRate(fpsNum, fpsDen);
  final halfDur = fps.frameTime(BigInt.from(halfFrames));
  final fullDur = fps.frameTime(BigInt.from(halfFrames * 2));
  final base = _buildDoc(
    canvasWidth: width,
    canvasHeight: height,
    duration: fullDur,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
    tracks: [
      _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, Q.of(0), fullDur)]),
      _videoTrackJson(_v2Id, 1, [
        _clipJson('clip-up-a', _v2Id, Q.of(0), halfDur, effectIds: leftEffectIds),
        _clipJson('clip-up-b', _v2Id, halfDur, halfDur, effectIds: rightEffectIds),
      ]),
      ...extraTracks,
    ],
    effects: effects,
  );
  var serial = 1;
  return applyEdit(
    base,
    geoOp,
    newId: () => 'tr-${serial++}',
    nextVersion: (_) => '${++serial}',
  );
}

/// Evaluates the non-transition upper adjustment result for a single clip config
/// on top of [belowRgba] (used as exact oracle for EA and EB).
Future<Uint8List> _evalSingleUpperAdjustment({
  required int width,
  required int height,
  required Uint8List belowRgba,
  required Map<String, dynamic> adjConfig,
  int fpsNum = 24,
  int fpsDen = 1,
}) async {
  final fps = FrameRate(fpsNum, fpsDen);
  final dur = fps.frameTime(BigInt.from(4));
  final doc = _buildDoc(
    canvasWidth: width,
    canvasHeight: height,
    duration: dur,
    fpsNum: fpsNum,
    fpsDen: fpsDen,
    tracks: [
      _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, Q.of(0), dur)]),
      _videoTrackJson(_v2Id, 1, [_clipJson('clip-solo', _v2Id, Q.of(0), dur)]),
    ],
  );
  final comp = S1ProgramCompositor(
    canvasWidth: width,
    canvasHeight: height,
    nativeFrameSource: S1NativeCpuFrameSource(
      liveDocument: () => doc,
      previewDocumentAt: (_, _) async => _frame(width, height, belowRgba),
      previewLayerDocumentAt: (_, _) async => _frame(width, height, belowRgba),
    ).call,
  );
  final px = await comp.composePixels(
    ProgramCompositorInput(
      snapshot: _snapshot(adjustments: {'clip-solo': adjConfig}),
      deliveryFrameIndex: 0,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  return px.rgba;
}

void main() {
  const adjA = <String, dynamic>{'adjustment': true, 'lift': 0.55};
  const adjB = <String, dynamic>{'adjustment': true, 'lift': -0.45};
  const dualAdj = <String, Map<String, dynamic>>{
    'clip-up-a': adjA,
    'clip-up-b': adjB,
  };

  group('Group B #1 PEC: Upper-track dual adjustment layer Push / Slide / Zoom', () {
    test('T1 Push: all 4 directions at progress 0 / 0.5 / 1 keep belowRgba stationary with no seam or double-grade', () async {
      const w = 16;
      const h = 16;
      const halfFrames = 24; // cut at frame 24
      final fps = FrameRate(24, 1);
      final before = fps.frameTime(BigInt.from(4)); // frames 20..28 => p=0 at 20, p=0.5 at 24, p=1 at 28
      final after = fps.frameTime(BigInt.from(4));
      final below = _distinctPatternRgba(w, h);
      final ea = await _evalSingleUpperAdjustment(
        width: w,
        height: h,
        belowRgba: below,
        adjConfig: adjA,
      );
      final eb = await _evalSingleUpperAdjustment(
        width: w,
        height: h,
        belowRgba: below,
        adjConfig: adjB,
      );

      for (final direction in const ['left', 'right', 'up', 'down']) {
        final doc = _buildUpperGeoDoc(
          width: w,
          height: h,
          fpsNum: 24,
          fpsDen: 1,
          halfFrames: halfFrames,
          geoOp: SetPushTransition(
            'clip-up-a',
            'clip-up-b',
            before,
            after,
            direction: direction,
          ),
        );
        final comp = S1ProgramCompositor(
          canvasWidth: w,
          canvasHeight: h,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (_, _) async => _frame(w, h, below),
            previewLayerDocumentAt: (_, _) async => _frame(w, h, below),
          ).call,
        );

        // progress == 0 (frame 20) -> byte-exact EA
        final px0 = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(adjustments: dualAdj),
            deliveryFrameIndex: 20,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(px0.rgba, orderedEquals(ea), reason: 'Push $direction p=0');

        // progress == 1 (frame 28) -> byte-exact EB
        final px1 = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(adjustments: dualAdj),
            deliveryFrameIndex: 28,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(px1.rgba, orderedEquals(eb), reason: 'Push $direction p=1');

        // progress == 0.5 (frame 24) -> per-pixel selection of stationary EA(x,y) or EB(x,y)
        final pxMid = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(adjustments: dualAdj),
            deliveryFrameIndex: 24,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final horizontal = direction == 'left' || direction == 'right';
        var s = pushEvenDisplacement(p: 0.5, extent: horizontal ? w : h);
        if (direction == 'right' || direction == 'down') s = -s;
        final expectedMid = Uint8List(w * h * 4);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final src = pushSourceForPixel(
              x: x,
              y: y,
              width: w,
              height: h,
              s: s,
              direction: direction,
            )!;
            final off = (y * w + x) * 4;
            final chosen = src.fromRight ? eb : ea;
            expectedMid[off] = chosen[off];
            expectedMid[off + 1] = chosen[off + 1];
            expectedMid[off + 2] = chosen[off + 2];
            expectedMid[off + 3] = below[off + 3];
          }
        }
        expect(
          pxMid.rgba,
          orderedEquals(expectedMid),
          reason: 'Push $direction p=0.5 must keep belowRgba stationary',
        );
      }
    });

    test('T2 Slide: all 4 directions at progress 0 / 0.5 / 1 replace effect without double-grading or moving belowRgba', () async {
      const w = 16;
      const h = 16;
      const halfFrames = 24;
      final fps = FrameRate(24, 1);
      final before = fps.frameTime(BigInt.from(4));
      final after = fps.frameTime(BigInt.from(4));
      final below = _distinctPatternRgba(w, h);
      final ea = await _evalSingleUpperAdjustment(
        width: w,
        height: h,
        belowRgba: below,
        adjConfig: adjA,
      );
      final eb = await _evalSingleUpperAdjustment(
        width: w,
        height: h,
        belowRgba: below,
        adjConfig: adjB,
      );
      // Double-graded oracle: applying B on top of EA must NOT match covered pixels.
      final doubleGraded = await _evalSingleUpperAdjustment(
        width: w,
        height: h,
        belowRgba: ea,
        adjConfig: adjB,
      );
      expect(doubleGraded, isNot(orderedEquals(eb)));

      for (final direction in const ['left', 'right', 'up', 'down']) {
        final doc = _buildUpperGeoDoc(
          width: w,
          height: h,
          fpsNum: 24,
          fpsDen: 1,
          halfFrames: halfFrames,
          geoOp: SetSlideTransition(
            'clip-up-a',
            'clip-up-b',
            before,
            after,
            direction: direction,
          ),
        );
        final comp = S1ProgramCompositor(
          canvasWidth: w,
          canvasHeight: h,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (_, _) async => _frame(w, h, below),
            previewLayerDocumentAt: (_, _) async => _frame(w, h, below),
          ).call,
        );

        final px0 = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(adjustments: dualAdj),
            deliveryFrameIndex: 20,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(px0.rgba, orderedEquals(ea), reason: 'Slide $direction p=0');

        final px1 = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(adjustments: dualAdj),
            deliveryFrameIndex: 28,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(px1.rgba, orderedEquals(eb), reason: 'Slide $direction p=1');

        final pxMid = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(adjustments: dualAdj),
            deliveryFrameIndex: 24,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final horizontal = direction == 'left' || direction == 'right';
        final s = slideEvenDisplacement(p: 0.5, extent: horizontal ? w : h);
        final expectedMid = Uint8List(w * h * 4);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final src = slideSourceForPixel(
              x: x,
              y: y,
              width: w,
              height: h,
              s: s,
              direction: direction,
            );
            final off = (y * w + x) * 4;
            final chosen = src == null ? ea : eb;
            expectedMid[off] = chosen[off];
            expectedMid[off + 1] = chosen[off + 1];
            expectedMid[off + 2] = chosen[off + 2];
            expectedMid[off + 3] = below[off + 3];
          }
        }
        expect(
          pxMid.rgba,
          orderedEquals(expectedMid),
          reason: 'Slide $direction p=0.5 must use stationary EA/EB with no double-grade',
        );
      }
    });

    test('T3 Zoom: zoomIn and zoomOut at progress 0 / 0.5 / 1 fall back to unadjusted belowRgba outside shrunk bounds (no black fill)', () async {
      const w = 16;
      const h = 16;
      const halfFrames = 24;
      final fps = FrameRate(24, 1);
      final before = fps.frameTime(BigInt.from(4));
      final after = fps.frameTime(BigInt.from(4));
      final below = _distinctPatternRgba(w, h);
      final ea = await _evalSingleUpperAdjustment(
        width: w,
        height: h,
        belowRgba: below,
        adjConfig: adjA,
      );
      final eb = await _evalSingleUpperAdjustment(
        width: w,
        height: h,
        belowRgba: below,
        adjConfig: adjB,
      );

      for (final mode in const ['zoomIn', 'zoomOut']) {
        final doc = _buildUpperGeoDoc(
          width: w,
          height: h,
          fpsNum: 24,
          fpsDen: 1,
          halfFrames: halfFrames,
          geoOp: SetZoomTransition(
            'clip-up-a',
            'clip-up-b',
            before,
            after,
            mode: mode,
          ),
        );
        final comp = S1ProgramCompositor(
          canvasWidth: w,
          canvasHeight: h,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (_, _) async => _frame(w, h, below),
            previewLayerDocumentAt: (_, _) async => _frame(w, h, below),
          ).call,
        );

        final px0 = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(adjustments: dualAdj),
            deliveryFrameIndex: 20,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(px0.rgba, orderedEquals(ea), reason: 'Zoom $mode p=0');

        final px1 = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(adjustments: dualAdj),
            deliveryFrameIndex: 28,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(px1.rgba, orderedEquals(eb), reason: 'Zoom $mode p=1');

        final pxMid = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(adjustments: dualAdj),
            deliveryFrameIndex: 24,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final scales = zoomTransitionScales(0.5, mode);
        var outsideCount = 0;
        var overlapCount = 0;
        final expectedMid = Uint8List(w * h * 4);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final off = (y * w + x) * 4;
            final coordA = zoomTransitionSampleCoords(x, y, w, h, scales.scaleA);
            final coordB = zoomTransitionSampleCoords(x, y, w, h, scales.scaleB);
            final inA =
                coordA.u > -1.0 && coordA.v > -1.0 && coordA.u < w && coordA.v < h;
            final inB =
                coordB.u > -1.0 && coordB.v > -1.0 && coordB.u < w && coordB.v < h;
            if (!inA && !inB) {
              outsideCount++;
              expectedMid[off] = below[off];
              expectedMid[off + 1] = below[off + 1];
              expectedMid[off + 2] = below[off + 2];
              expectedMid[off + 3] = below[off + 3];
            } else {
              overlapCount++;
              final colA = inA ? ea : below;
              final colB = inB ? eb : below;
              expectedMid[off] = ((0.5 * colA[off]) + (0.5 * colB[off]))
                  .round()
                  .clamp(0, 255);
              expectedMid[off + 1] =
                  ((0.5 * colA[off + 1]) + (0.5 * colB[off + 1]))
                      .round()
                      .clamp(0, 255);
              expectedMid[off + 2] =
                  ((0.5 * colA[off + 2]) + (0.5 * colB[off + 2]))
                      .round()
                      .clamp(0, 255);
              expectedMid[off + 3] = below[off + 3];
            }
          }
        }
        if (mode == 'zoomOut') {
          expect(outsideCount, greaterThan(0), reason: 'zoomOut 16x16 must expose out-of-bounds corners');
          // Verify corner (0,0) is unadjusted belowRgba, strictly NOT black.
          expect(pxMid.rgba.sublist(0, 4), orderedEquals(below.sublist(0, 4)));
          expect(pxMid.rgba.sublist(0, 3), isNot(orderedEquals(const [0, 0, 0])));
        }
        expect(overlapCount, greaterThan(0));
        expect(pxMid.rgba, orderedEquals(expectedMid), reason: 'Zoom $mode p=0.5');
      }
    });

    test('T4 Preview == Export (0-LSB RGBA) across Push / Slide / Zoom at 24 fps and 30000/1001 fps', () async {
      const w = 16;
      const h = 16;
      final below = _distinctPatternRgba(w, h);
      final tmpDir = await Directory.systemTemp.createTemp('pec_upper_adj_geo_');
      addTearDown(() => tmpDir.delete(recursive: true));

      final fpsCases = const [
        (name: '24fps', num: 24, den: 1, halfFrames: 12, transHalf: 4, captureFrame: 12),
        (name: '2997fps', num: 30000, den: 1001, halfFrames: 12, transHalf: 4, captureFrame: 12),
      ];

      for (final fc in fpsCases) {
        final fps = FrameRate(fc.num, fc.den);
        final halfT = fps.frameTime(BigInt.from(fc.transHalf));
        final ops = <(String, EditOperation)>[
          ('push_left', SetPushTransition('clip-up-a', 'clip-up-b', halfT, halfT, direction: 'left')),
          ('slide_down', SetSlideTransition('clip-up-a', 'clip-up-b', halfT, halfT, direction: 'down')),
          ('zoom_out', SetZoomTransition('clip-up-a', 'clip-up-b', halfT, halfT, mode: 'zoomOut')),
        ];
        for (final (opName, op) in ops) {
          final doc = _buildUpperGeoDoc(
            width: w,
            height: h,
            fpsNum: fc.num,
            fpsDen: fc.den,
            halfFrames: fc.halfFrames,
            geoOp: op,
          );
          final comp = S1ProgramCompositor(
            canvasWidth: w,
            canvasHeight: h,
            rgbaToYuv420: fakeProgramRgbaToYuv420,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (_, _) async => _frame(w, h, below),
              previewLayerDocumentAt: (_, _) async => _frame(w, h, below),
            ).call,
          );
          final previewPx = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(adjustments: dualAdj),
              deliveryFrameIndex: fc.captureFrame,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          final exportClone = createExportTimelineClone(
            projectTimeline: {
              'mediaVersionsByClipId': const <String, dynamic>{},
              'captions': const <dynamic>[],
              'captionFonts': const <dynamic>[],
              'clipGainsByClipId': const <String, dynamic>{},
              'includeEmbeddedAudioInProgramAudio': false,
              'fixedProjectJson': doc.toJson(),
              'clipAdjustmentLayersByClipId': dualAdj,
            },
          );
          fixExportCloneForTask(exportClone);
          final exportSnap = exportClone.toNormalizedTimelineSnapshot();
          final encoded = await encodeS1ProgramFrameSequence(
            compositor: comp,
            snapshot: exportSnap,
            frameCount: fc.captureFrame + 1,
            outputPath: '${tmpDir.path}/${fc.name}_$opName.mp4',
            fpsNum: fc.num,
            fpsDen: fc.den,
            captureFrames: [fc.captureFrame],
          );
          final rgbaCaps = encoded['preEncoderRgbaDiagnostic'] as List;
          final exportRgba = Uint8List.fromList(
            (rgbaCaps[0]['rgba'] as List).cast<int>(),
          );
          expect(
            exportRgba,
            orderedEquals(previewPx.rgba),
            reason: '0-LSB preview==export mismatch for ${fc.name} $opName',
          );
        }
      }
    });

    test('T5 Composite tracks (V1 + V2 dual adj Push + V3 overlay / V3 adjustment) and spatial mask shifting with Push', () async {
      const w = 16;
      const h = 16;
      const halfFrames = 12;
      final fps = FrameRate(24, 1);
      final halfT = fps.frameTime(BigInt.from(4));
      final fullDur = fps.frameTime(BigInt.from(halfFrames * 2));
      final below = _distinctPatternRgba(w, h);
      final v3Overlay = _solidRgba(w, h, 220, 40, 200, 128);

      // 5a. V1 + V2 dual adj Push + V3 regular semi-transparent overlay
      final docWithV3Overlay = _buildUpperGeoDoc(
        width: w,
        height: h,
        fpsNum: 24,
        fpsDen: 1,
        halfFrames: halfFrames,
        geoOp: SetPushTransition('clip-up-a', 'clip-up-b', halfT, halfT, direction: 'left'),
        extraTracks: [
          _videoTrackJson(_v3Id, 2, [_clipJson('clip-v3', _v3Id, Q.of(0), fullDur)]),
        ],
      );
      final docV1V2Only = _buildUpperGeoDoc(
        width: w,
        height: h,
        fpsNum: 24,
        fpsDen: 1,
        halfFrames: halfFrames,
        geoOp: SetPushTransition('clip-up-a', 'clip-up-b', halfT, halfT, direction: 'left'),
      );
      final compV1V2 = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => docV1V2Only,
          previewDocumentAt: (_, _) async => _frame(w, h, below),
          previewLayerDocumentAt: (_, _) async => _frame(w, h, below),
        ).call,
      );
      final v1v2Px = await compV1V2.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(adjustments: dualAdj),
          deliveryFrameIndex: 12,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      final compWithV3 = S1ProgramCompositor(
        canvasWidth: w,
        canvasHeight: h,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => docWithV3Overlay,
          previewDocumentAt: (_, _) async => _frame(w, h, below),
          previewLayerDocumentAt: (layerDoc, _) async {
            final tracks = (layerDoc.toJson()['sequences'] as List)[0]['tracks'] as List;
            final trackId = (tracks.first as Map)['id'] as String;
            return _frame(w, h, trackId == _v3Id ? v3Overlay : below);
          },
        ).call,
      );
      final v123OverlayPx = await compWithV3.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(adjustments: dualAdj),
          deliveryFrameIndex: 12,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final expectedOverlayStack = composeVideoTrackStackLinearLightReference(
        width: w,
        height: h,
        layers: [
          LinearTrackStackLayer(rgba: v1v2Px.rgba, opacityQ16: 65536),
          LinearTrackStackLayer(rgba: v3Overlay, opacityQ16: 65536),
        ],
      );
      expect(v123OverlayPx.rgba, orderedEquals(expectedOverlayStack));

      // 5b. V1 + V2 dual adj Push + V3 non-transition adjustment layer
      const v3Adj = <String, dynamic>{'adjustment': true, 'exposureStops': 0.5};
      final v123AdjPx = await compWithV3.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(
            adjustments: {...dualAdj, 'clip-v3': v3Adj},
          ),
          deliveryFrameIndex: 12,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      final expectedV3Adj = await _evalSingleUpperAdjustment(
        width: w,
        height: h,
        belowRgba: v1v2Px.rgba,
        adjConfig: v3Adj,
      );
      expect(v123AdjPx.rgba, orderedEquals(expectedV3Adj));

      // 5c. Spatial mask on left adjustment leg shifts with Push left (s = 8) while V1 stays stationary
      const maskedAdjA = <String, dynamic>{
        'adjustment': true,
        'lift': 0.6,
        'mask': 'rectangle', // covers nx in [0.25, 0.75], ny in [0.25, 0.75] => x,y in [4..11]
      };
      const identityAdjB = <String, dynamic>{'adjustment': true, 'lift': 0.0};
      final unmaskedA = await _evalSingleUpperAdjustment(
        width: w,
        height: h,
        belowRgba: below,
        adjConfig: const {'adjustment': true, 'lift': 0.6},
      );
      final maskedPushPx = await compV1V2.composePixels(
        ProgramCompositorInput(
          snapshot: _snapshot(
            adjustments: const {
              'clip-up-a': maskedAdjA,
              'clip-up-b': identityAdjB,
            },
          ),
          deliveryFrameIndex: 12,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      // With Push left at p=0.5 on w=16, s=8:
      // Output pixel (x=1, y=8) samples left leg mask at sx = 1 + 8 = 9 (inside rectangle [4..11]!),
      // so it MUST be graded using V1's pixel at (1, 8) (NOT unadjusted below(1,8) and NOT below(9,8)!).
      final off18 = (8 * w + 1) * 4;
      expect(
        maskedPushPx.rgba.sublist(off18, off18 + 4),
        orderedEquals(unmaskedA.sublist(off18, off18 + 4)),
        reason: 'Mask must shift with Push into x=1 while grading stationary belowRgba(1,8)',
      );
      // Output pixel (x=5, y=8) samples left leg mask at sx = 5 + 8 = 13 (outside rectangle [4..11]!),
      // so it MUST be unadjusted belowRgba(5, 8).
      final off58 = (8 * w + 5) * 4;
      expect(
        maskedPushPx.rgba.sublist(off58, off58 + 4),
        orderedEquals(below.sublist(off58, off58 + 4)),
        reason: 'Shifted mask leaves x=5 unmasked, returning stationary unadjusted belowRgba(5,8)',
      );
      // Ensure ClipAdjustmentLayerSpec import is used cleanly
      expect(ClipAdjustmentLayerSpec.fromProfessionalClipConfig(maskedAdjA).masks, isNotNull);
    });

    test('T6 Fail-Closed & zero sampling (previewCalls == 0) for mixed legs, malformed configs, transform2d, odd canvas, and valid retime pass-through', () async {
      const w = 16;
      const h = 16;
      const halfFrames = 12;
      final fps = FrameRate(24, 1);
      final halfT = fps.frameTime(BigInt.from(4));
      final below = _distinctPatternRgba(w, h);

      for (final geoOp in [
        SetPushTransition('clip-up-a', 'clip-up-b', halfT, halfT),
        SetSlideTransition('clip-up-a', 'clip-up-b', halfT, halfT),
        SetZoomTransition('clip-up-a', 'clip-up-b', halfT, halfT),
      ]) {
        final doc = _buildUpperGeoDoc(
          width: w,
          height: h,
          fpsNum: 24,
          fpsDen: 1,
          halfFrames: halfFrames,
          geoOp: geoOp,
        );

        // 6a. Mixed single-leg enabled adjustment -> CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED with previewCalls == 0
        for (final mixedAdj in const [
          {'clip-up-a': adjA},
          {'clip-up-b': {'adjustment': true, 'lift': 0.0}},
        ]) {
          var previewCalls = 0;
          final comp = S1ProgramCompositor(
            canvasWidth: w,
            canvasHeight: h,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (_, _) async {
                previewCalls++;
                return _frame(w, h, below);
              },
              previewLayerDocumentAt: (_, _) async {
                previewCalls++;
                return _frame(w, h, below);
              },
            ).call,
          );
          await expectLater(
            comp.composePixels(
              ProgramCompositorInput(
                snapshot: _snapshot(adjustments: mixedAdj),
                deliveryFrameIndex: 12,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED',
              ),
            ),
          );
          expect(previewCalls, 0, reason: 'Mixed leg refusal must happen before sampling');
        }

        // 6b. Malformed right-leg adjustment -> CLIP_ADJUSTMENT_LAYER_INVALID with previewCalls == 0
        {
          var previewCalls = 0;
          final comp = S1ProgramCompositor(
            canvasWidth: w,
            canvasHeight: h,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (_, _) async {
                previewCalls++;
                return _frame(w, h, below);
              },
              previewLayerDocumentAt: (_, _) async {
                previewCalls++;
                return _frame(w, h, below);
              },
            ).call,
          );
          await expectLater(
            comp.composePixels(
              ProgramCompositorInput(
                snapshot: _snapshot(
                  adjustments: const {
                    'clip-up-a': adjA,
                    'clip-up-b': {'adjustment': true, 'lift': 'bad'},
                  },
                ),
                deliveryFrameIndex: 12,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'CLIP_ADJUSTMENT_LAYER_INVALID',
              ),
            ),
          );
          expect(previewCalls, 0);
        }

        // 6c. Malformed right-leg retime -> CLIP_RETIME_INVALID with previewCalls == 0
        {
          var previewCalls = 0;
          final comp = S1ProgramCompositor(
            canvasWidth: w,
            canvasHeight: h,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (_, _) async {
                previewCalls++;
                return _frame(w, h, below);
              },
              previewLayerDocumentAt: (_, _) async {
                previewCalls++;
                return _frame(w, h, below);
              },
            ).call,
          );
          await expectLater(
            comp.composePixels(
              ProgramCompositorInput(
                snapshot: _snapshot(
                  adjustments: dualAdj,
                  retimes: const {'clip-up-b': {'pecReverse': 'bad'}},
                ),
                deliveryFrameIndex: 12,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'CLIP_RETIME_INVALID',
              ),
            ),
          );
          expect(previewCalls, 0);
        }

        // 6d. Valid retime on dual enabled adjustment legs -> admitted and does not move belowRgba
        {
          final comp = S1ProgramCompositor(
            canvasWidth: w,
            canvasHeight: h,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (_, _) async => _frame(w, h, below),
              previewLayerDocumentAt: (_, _) async => _frame(w, h, below),
            ).call,
          );
          final normalPx = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(adjustments: dualAdj),
              deliveryFrameIndex: 12,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          final retimedPx = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: dualAdj,
                retimes: const {'clip-up-b': {'pecReverse': true}},
              ),
              deliveryFrameIndex: 12,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          expect(retimedPx.rgba, orderedEquals(normalPx.rgba));
        }
      }

      // 6e. Enabled static non-identity transform2d on an adjustment leg -> refused before sampling
      {
        final tfEffect = {
          'enabled': true,
          'extensions': <String, dynamic>{},
          'id': 'fx-tf-static',
          'keyframes': <dynamic>[],
          'owner': {'id': 'clip-up-a', 'kind': 'clip'},
          'parameters': {...identityTransform2d, 'translateX': 12.0},
          'pluginVersion': '1.0.0',
          'type': 'transform2d',
          'version': '1',
        };
        final doc = _buildUpperGeoDoc(
          width: w,
          height: h,
          fpsNum: 24,
          fpsDen: 1,
          halfFrames: halfFrames,
          geoOp: SetPushTransition('clip-up-a', 'clip-up-b', halfT, halfT),
          effects: [tfEffect],
          leftEffectIds: const ['fx-tf-static'],
        );
        var previewCalls = 0;
        final comp = S1ProgramCompositor(
          canvasWidth: w,
          canvasHeight: h,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (_, _) async {
              previewCalls++;
              return _frame(w, h, below);
            },
            previewLayerDocumentAt: (_, _) async {
              previewCalls++;
              return _frame(w, h, below);
            },
          ).call,
        );
        await expectLater(
          comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(adjustments: dualAdj),
              deliveryFrameIndex: 12,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED',
            ),
          ),
        );
        expect(previewCalls, 0);
      }

      // 6f. Enabled keyframed transform2d (even identity value at current frame) -> refused before sampling
      {
        final tfKfEffect = {
          'enabled': true,
          'extensions': <String, dynamic>{},
          'id': 'fx-tf-kf',
          'keyframes': [
            {
              'id': 'kf-tf-0',
              'easing': null,
              'interpolation': 'linear',
              'localTime': Q.of(0).toJson(),
              'param': 'translateX',
              'value': 0.0,
            },
          ],
          'owner': {'id': 'clip-up-b', 'kind': 'clip'},
          'parameters': {...identityTransform2d},
          'pluginVersion': '1.0.0',
          'type': 'transform2d',
          'version': '1',
        };
        final doc = _buildUpperGeoDoc(
          width: w,
          height: h,
          fpsNum: 24,
          fpsDen: 1,
          halfFrames: halfFrames,
          geoOp: SetZoomTransition('clip-up-a', 'clip-up-b', halfT, halfT),
          effects: [tfKfEffect],
          rightEffectIds: const ['fx-tf-kf'],
        );
        var previewCalls = 0;
        final comp = S1ProgramCompositor(
          canvasWidth: w,
          canvasHeight: h,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (_, _) async {
              previewCalls++;
              return _frame(w, h, below);
            },
            previewLayerDocumentAt: (_, _) async {
              previewCalls++;
              return _frame(w, h, below);
            },
          ).call,
        );
        await expectLater(
          comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(adjustments: dualAdj),
              deliveryFrameIndex: 12,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED',
            ),
          ),
        );
        expect(previewCalls, 0);
      }

      // 6g. Malformed .cube LUT on dual enabled adjustment geometric transition -> CLIP_COLOR_GRADE_LUT_INVALID
      {
        final doc = _buildUpperGeoDoc(
          width: w,
          height: h,
          fpsNum: 24,
          fpsDen: 1,
          halfFrames: halfFrames,
          geoOp: SetSlideTransition('clip-up-a', 'clip-up-b', halfT, halfT),
        );
        final comp = S1ProgramCompositor(
          canvasWidth: w,
          canvasHeight: h,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (_, _) async => _frame(w, h, below),
            previewLayerDocumentAt: (_, _) async => _frame(w, h, below),
          ).call,
        );
        await expectLater(
          comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: const {
                  'clip-up-a': {'adjustment': true, 'lift': 0.0, 'intensity': 0.0},
                  'clip-up-b': {'adjustment': true, 'lift': 0.0, 'intensity': 0.0},
                },
                grades: const {
                  'clip-up-b': {'inputLutData': {'cubeText': _badCubeLut}},
                },
              ),
              deliveryFrameIndex: 12,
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
      }

      // 6h. Odd extent for Push / Slide -> UNSUPPORTED_EDIT_TECHNIQUE
      expect(
        () => pushEvenDisplacement(p: 0.5, extent: 9),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'UNSUPPORTED_EDIT_TECHNIQUE',
          ),
        ),
      );
      expect(
        () => slideEvenDisplacement(p: 0.5, extent: 9),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'UNSUPPORTED_EDIT_TECHNIQUE',
          ),
        ),
      );
    });
  });
}
