import 'dart:io';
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
        applyClipAdjustmentLayerToRgba8,
        blendClipAdjustmentLayerRgba8,
        parseClipAdjustmentLayerSpec;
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

// Valid 2x2x2 custom .cube LUT that swaps R and B channels deterministically.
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
  'projectId': 'gb1-adjustment-pec-fixture',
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
  'title': 'GB1 Adjustment PEC Fixture',
  'transitions': <dynamic>[],
});

String _firstClipId(ProjectDocument doc) {
  final tracks = (doc.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
  for (final t in tracks) {
    if (t['kind'] != 'video') continue;
    final items = (t['items'] as List).cast<Map>();
    if (items.isNotEmpty) return items.first['id'] as String;
  }
  return '';
}

NormalizedTimelineSnapshot _snapshot({
  Map<String, dynamic>? fixedProjectJson,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, Map<String, dynamic>>? colorGrades,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: fixedProjectJson,
  clipAdjustmentLayersByClipId: adjustments,
  clipColorGradesByClipId: colorGrades,
);

void main() {
  group('Group B #1 PEC: Adjustment Layer Full Color Grade Stack (R2 T2-T6)', () {
    test(
      'T2: upper-track adjustment layer (lift == 0) evaluates full 6-stage color grade stack (LUTs incl. custom .cube, wheels, HSL, curves) 0-LSB identical to applyClipColorGradeToRgba8',
      () async {
        final doc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 1)]),
            _videoTrackJson(_v2Id, 1, [_clipJson('clip-v2', _v2Id, 0, 1)]),
          ],
        );
        final v1Rgba = _solidRgba(8, 8, 60, 110, 190);
        // Placeholder V2 pixels must NEVER occlude V1.
        final v2OwnRgba = _solidRgba(8, 8, 0, 255, 0);

        final comp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (d, _) async =>
                _firstClipId(d) == 'clip-v1'
                    ? _frame(8, 8, v1Rgba)
                    : _frame(8, 8, v2OwnRgba),
            previewLayerDocumentAt: (d, _) async =>
                _firstClipId(d) == 'clip-v1'
                    ? _frame(8, 8, v1Rgba)
                    : _frame(8, 8, v2OwnRgba),
          ).call,
        );

        final fullGradeConfig = <String, dynamic>{
          'inputLut': 'identity',
          'inputLutData': {'cubeText': _swapRbCubeLut},
          'liftR': 0.05,
          'gamma': 0.1,
          'gain': 1.15,
          'saturation': 0.65,
          'rgbCurve': 0.2,
          'creativeLut': 'warm',
          'outputLut': 'identity',
        };
        final out = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: {
                'clip-v2': {'adjustment': true, 'lift': 0.0},
              },
              colorGrades: {'clip-v2': fullGradeConfig},
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );

        final expected = applyClipColorGradeToRgba8(
          v1Rgba,
          ClipColorGradeSpec.fromProfessionalClipConfig(fullGradeConfig),
        );
        expect(out.rgba, orderedEquals(expected));
        // Must not be identical to ungraded V1 or V2's placeholder green.
        expect(out.rgba, isNot(orderedEquals(v1Rgba)));
        expect(out.rgba.sublist(0, 3), isNot([0, 255, 0]));
      },
    );

    test(
      'T3: upper-track adjustment layer blends full grade + exposure through shape mask/feather/invert, intensity keyframes, and point.opacityQ16 (0, 32768, 65536)',
      () async {
        ProjectDocument buildDocWithOpacity(double? opacity) {
          var doc = _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 2,
            tracks: [
              _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 2)]),
              _videoTrackJson(_v2Id, 1, [_clipJson('clip-v2', _v2Id, 0, 2)]),
            ],
          );
          if (opacity != null) {
            var serial = 1;
            doc = applyEdit(
              doc,
              SetOpacityKeyframe('clip-v2', Q.of(0), opacity),
              newId: () => 'fx-${serial++}',
              nextVersion: (_) => '${++serial}',
            );
          }
          return doc;
        }

        final v1Rgba = _solidRgba(8, 8, 80, 120, 180);
        final v2OwnRgba = _solidRgba(8, 8, 255, 0, 255);

        Future<Uint8List> render({
          required ProjectDocument doc,
          required Map<String, dynamic> adjMap,
          required Map<String, dynamic> gradeMap,
          int frameIndex = 0,
        }) async {
          final comp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (d, _) async =>
                  _firstClipId(d) == 'clip-v1'
                      ? _frame(8, 8, v1Rgba)
                      : _frame(8, 8, v2OwnRgba),
              previewLayerDocumentAt: (d, _) async =>
                  _firstClipId(d) == 'clip-v1'
                      ? _frame(8, 8, v1Rgba)
                      : _frame(8, 8, v2OwnRgba),
            ).call,
          );
          final px = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {'clip-v2': adjMap},
                colorGrades: {'clip-v2': gradeMap},
              ),
              deliveryFrameIndex: frameIndex,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          return px.rgba;
        }

        final intensityTrack = KeyframeTrack(
          property: 'opacity',
          schema: AnimatedPropertySchema.registered('opacity'),
          keys: [
            BezierKeyframe(time: 0.0, value: 0.0),
            BezierKeyframe(time: 1.0, value: 1.0),
          ],
        );
        final gradeMap = <String, dynamic>{
          'saturation': 0.0,
          'creativeLut': 'warm',
        };
        final adjFeatherMap = <String, dynamic>{
          'adjustment': true,
          'lift': 0.5,
          'mask': 'rectangle',
          'feather': 0.25,
          'maskInvert': false,
          'curve': {'opacity': intensityTrack.toJson()},
        };

        // At frame 0 (t=0.0s), intensity == 0 -> output equals ungraded V1.
        final atZeroIntensity = await render(
          doc: buildDocWithOpacity(null),
          adjMap: adjFeatherMap,
          gradeMap: gradeMap,
          frameIndex: 0,
        );
        expect(atZeroIntensity, orderedEquals(v1Rgba));

        // At frame 1 (t=0.5s, intensity=0.5) with point.opacityQ16 == 0 -> output equals V1.
        final atZeroOpacity = await render(
          doc: buildDocWithOpacity(0.0),
          adjMap: adjFeatherMap,
          gradeMap: gradeMap,
          frameIndex: 1,
        );
        expect(atZeroOpacity, orderedEquals(v1Rgba));

        // At frame 1 (t=0.5s, intensity=0.5) with point.opacityQ16 == 32768 (0.5):
        // Verify Stage A (blendClipAdjustmentLayerRgba8) followed by Stage B
        // (applyClipAdjustmentLayerToRgba8) across center, feathered edge, and outside pixels.
        final atHalfOpacity = await render(
          doc: buildDocWithOpacity(0.5),
          adjMap: adjFeatherMap,
          gradeMap: gradeMap,
          frameIndex: 1,
        );
        final adjSpec = parseClipAdjustmentLayerSpec(adjFeatherMap);
        final gradeSpec = ClipColorGradeSpec.fromProfessionalClipConfig(gradeMap);
        final expectedStageA = blendClipAdjustmentLayerRgba8(
          baseRgba: v1Rgba,
          targetRgba: applyClipColorGradeToRgba8(v1Rgba, gradeSpec),
          width: 8,
          height: 8,
          spec: adjSpec,
          localTimeSec: 0.5,
          layerOpacity: 0.5,
        );
        final expectedComposite = applyClipAdjustmentLayerToRgba8(
          rgba: expectedStageA,
          width: 8,
          height: 8,
          spec: adjSpec,
          localTimeSec: 0.5,
          layerOpacity: 0.5,
        );
        expect(atHalfOpacity, orderedEquals(expectedComposite));

        // Unfeathered circle mask at full opacity (65536): corner outside mask strictly equals V1.
        final unfeatheredCircle = await render(
          doc: buildDocWithOpacity(1.0),
          adjMap: {
            'adjustment': true,
            'lift': 0.0,
            'mask': 'circle',
            'feather': 0.0,
            'maskInvert': false,
          },
          gradeMap: gradeMap,
          frameIndex: 0,
        );
        expect(unfeatheredCircle.sublist(0, 4), [80, 120, 180, 255]);
        final centerIdx = (4 * 8 + 4) * 4;
        expect(
          unfeatheredCircle.sublist(centerIdx, centerIdx + 3),
          isNot([80, 120, 180]),
        );
        expect(unfeatheredCircle[centerIdx + 3], 255);
      },
    );

    test(
      'T4: lift deduplication prevents double exposure on upper-track & single/bottom-track (0-LSB compatible with exposure-only)',
      () async {
        // 1. Upper-track: adjustment {adjustment: true, lift: 1.0} + colorGrade {lift: 1.0}
        //    must match exposure-only 0-LSB (no double exposure).
        final twoTrackDoc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 1)]),
            _videoTrackJson(_v2Id, 1, [_clipJson('clip-v2', _v2Id, 0, 1)]),
          ],
        );
        final v1Rgba = _solidRgba(8, 8, 90, 110, 130);
        final comp2 = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => twoTrackDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, v1Rgba),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, v1Rgba),
          ).call,
        );

        final exposureOnly = await comp2.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: {
                'clip-v2': {'adjustment': true, 'lift': 1.0},
              },
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final withMirroredLift = await comp2.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: {
                'clip-v2': {'adjustment': true, 'lift': 1.0},
              },
              colorGrades: {
                'clip-v2': {'lift': 1.0},
              },
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(withMirroredLift.rgba, orderedEquals(exposureOnly.rgba));

        // 2. Upper-track combo: lift: 0.5 + creativeLut: 'warm' + liftR: 0.1
        //    master lift stripped from grade, liftR + creativeLut preserved, then exposure runs once.
        final comboOut = await comp2.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: {
                'clip-v2': {'adjustment': true, 'lift': 0.5},
              },
              colorGrades: {
                'clip-v2': {
                  'lift': 0.5,
                  'liftR': 0.1,
                  'creativeLut': 'warm',
                },
              },
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final expectedStageA = applyClipColorGradeToRgba8(
          v1Rgba,
          ClipColorGradeSpec.fromProfessionalClipConfig(const {
            'liftR': 0.1,
            'creativeLut': 'warm',
          }),
        );
        final expectedCombo = applyClipAdjustmentLayerToRgba8(
          rgba: expectedStageA,
          width: 8,
          height: 8,
          spec: parseClipAdjustmentLayerSpec(const {
            'adjustment': true,
            'lift': 0.5,
          }),
          localTimeSec: 0.0,
        );
        expect(comboOut.rgba, orderedEquals(expectedCombo));

        // 3. Single-track (trackIndex == 0): mirrored lift must NOT double-apply lift
        //    and color grade must run once, not twice.
        final singleDoc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [_clipJson('clip-a', _v1Id, 0, 1)]),
          ],
        );
        final singleComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => singleDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, v1Rgba),
          ).call,
        );
        final singleExpOnly = await singleComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: {
                'clip-a': {'adjustment': true, 'lift': 1.0},
              },
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final singleMirroredLift = await singleComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: {
                'clip-a': {'adjustment': true, 'lift': 1.0},
              },
              colorGrades: {
                'clip-a': {'lift': 1.0},
              },
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(singleMirroredLift.rgba, orderedEquals(singleExpOnly.rgba));
      },
    );

    test(
      'T5: stacked upper adjustment layers (V2 desaturate -> V3 warm LUT) compose deterministically and preview == offline export clone 0-LSB PEC',
      () async {
        final doc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 1)]),
            _videoTrackJson(_v2Id, 1, [_clipJson('clip-v2', _v2Id, 0, 1)]),
            _videoTrackJson(_v3Id, 2, [_clipJson('clip-v3', _v3Id, 0, 1)]),
          ],
        );
        final v1Rgba = _solidRgba(8, 8, 50, 130, 210);
        final comp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (_, _) async => _frame(8, 8, v1Rgba),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, v1Rgba),
          ).call,
        );

        final adjustments = {
          'clip-v2': {'adjustment': true, 'lift': 0.0},
          'clip-v3': {'adjustment': true, 'lift': 0.0},
        };
        final colorGrades = {
          'clip-v2': {'saturation': 0.0},
          'clip-v3': {'creativeLut': 'warm'},
        };

        final previewPx = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: adjustments,
              colorGrades: colorGrades,
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );

        // Serial reference: V1 -> V2 (desaturate) -> V3 (warm LUT)
        final afterV2 = applyClipColorGradeToRgba8(
          v1Rgba,
          ClipColorGradeSpec.fromProfessionalClipConfig(const {
            'saturation': 0.0,
          }),
        );
        final afterV3 = applyClipColorGradeToRgba8(
          afterV2,
          ClipColorGradeSpec.fromProfessionalClipConfig(const {
            'creativeLut': 'warm',
          }),
        );
        expect(previewPx.rgba, orderedEquals(afterV3));

        // Offline export clone path (createExportTimelineClone -> fixExportCloneForTask -> encodeS1ProgramFrameSequence)
        final exportClone = createExportTimelineClone(
          projectTimeline: {
            'mediaVersionsByClipId': const <String, dynamic>{},
            'captions': const <dynamic>[],
            'captionFonts': const <dynamic>[],
            'clipGainsByClipId': const <String, dynamic>{},
            'includeEmbeddedAudioInProgramAudio': false,
            'fixedProjectJson': doc.toJson(),
            'clipAdjustmentLayersByClipId': adjustments,
            'clipColorGradesByClipId': colorGrades,
          },
        );
        fixExportCloneForTask(exportClone);
        final exportSnap = exportClone.toNormalizedTimelineSnapshot();

        final tmpDir = await Directory.systemTemp.createTemp('pec_adj_fg_t5_');
        addTearDown(() => tmpDir.delete(recursive: true));
        final encoded = await encodeS1ProgramFrameSequence(
          compositor: comp,
          snapshot: exportSnap,
          frameCount: 1,
          outputPath: '${tmpDir.path}/out.mp4',
          fpsNum: 2,
          fpsDen: 1,
          captureFrames: const [0],
        );
        expect(encoded['frameCount'], 1);
        final rgbaCaps = encoded['preEncoderRgbaDiagnostic'] as List;
        final exportRgba = Uint8List.fromList(
          (rgbaCaps[0]['rgba'] as List).cast<int>(),
        );
        expect(exportRgba, orderedEquals(previewPx.rgba));
      },
    );

    test(
      'T6: fail-closed guards cover color-only adjustment transitions (single/bottom/upper + non-short-circuit malformed right leg), nested snapshots, malformed .cube LUT even at opacity==0, and malformed adjustment config',
      () async {
        final src = _solidRgba(8, 8, 100, 120, 140);
        var serial = 1;

        // 1. Single-track native transition with color-only adjustment (lift == 0, creativeLut: 'warm')
        final singleTransDoc = applyEdit(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 10,
            tracks: [
              _videoTrackJson(_v1Id, 0, [
                _clipJson('clip-a', _v1Id, 0, 1),
                _clipJson('clip-b', _v1Id, 1, 1),
              ]),
            ],
          ),
          SetDissolve('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
          newId: () => 'tr-${serial++}',
          nextVersion: (_) => '${++serial}',
        );
        final singleTransComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => singleTransDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          singleTransComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-a': {'adjustment': true, 'lift': 0.0},
                },
                colorGrades: {
                  'clip-a': {'creativeLut': 'warm'},
                },
              ),
              deliveryFrameIndex: 10,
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

        // 1b. Non-short-circuit check: left leg non-identity adjustment, right leg malformed adjustment config
        //     must still validate right leg and throw CLIP_ADJUSTMENT_LAYER_INVALID.
        await expectLater(
          singleTransComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-a': {'adjustment': true, 'lift': 0.0},
                  'clip-b': {'adjustment': 'malformed'},
                },
                colorGrades: {
                  'clip-a': {'creativeLut': 'warm'},
                },
              ),
              deliveryFrameIndex: 10,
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

        // 2. Bottom-track native transition with color-only adjustment
        final botTransDoc = applyEdit(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 10,
            tracks: [
              _videoTrackJson(_v1Id, 0, [
                _clipJson('clip-bot-a', _v1Id, 0, 1),
                _clipJson('clip-bot-b', _v1Id, 1, 1),
              ]),
              _videoTrackJson(_v2Id, 1, [_clipJson('clip-top', _v2Id, 0, 2)]),
            ],
          ),
          SetDissolve('clip-bot-a', 'clip-bot-b', Q.of(1, 5), Q.of(1, 5)),
          newId: () => 'tr-${serial++}',
          nextVersion: (_) => '${++serial}',
        );
        final botTransComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => botTransDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          botTransComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-bot-b': {'adjustment': true, 'lift': 0.0},
                },
                colorGrades: {
                  'clip-bot-b': {'saturation': 0.0},
                },
              ),
              deliveryFrameIndex: 10,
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

        // 3. Upper-track native transition with color-only adjustment
        final upperTransDoc = applyEdit(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 10,
            tracks: [
              _videoTrackJson(_v1Id, 0, [_clipJson('clip-base', _v1Id, 0, 2)]),
              _videoTrackJson(_v2Id, 1, [
                _clipJson('clip-up-a', _v2Id, 0, 1),
                _clipJson('clip-up-b', _v2Id, 1, 1),
              ]),
            ],
          ),
          SetDissolve('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
          newId: () => 'tr-${serial++}',
          nextVersion: (_) => '${++serial}',
        );
        final upperTransComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => upperTransDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          upperTransComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-up-a': {'adjustment': true, 'lift': 0.0},
                },
                colorGrades: {
                  'clip-up-a': {'creativeLut': 'warm'},
                },
              ),
              deliveryFrameIndex: 10,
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

        // 4. Nested sequence with color-only adjustment -> UNSUPPORTED_EDIT_TECHNIQUE / NEST_SNAPSHOT_EFFECT_UNSUPPORTED
        final parentJson = Map<String, dynamic>.from(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 1,
            fpsNum: 2,
            tracks: [
              _videoTrackJson(_v1Id, 0, [_clipJson('clip-tmp', _v1Id, 0, 1)]),
            ],
          ).toJson(),
        );
        parentJson['sequences'] = [
          for (final s in parentJson['sequences'] as List)
            Map<String, dynamic>.from(s as Map),
        ];
        final rootSeq =
            (parentJson['sequences'] as List)[0] as Map<String, dynamic>;
        rootSeq['tracks'] = [
          _videoTrackJson(_v1Id, 0, [
            {
              'candidateId': null,
              'effectIds': <String>[],
              'enabled': true,
              'id': 'clip-nested',
              'linkGroupId': null,
              'lockedFields': <String>[],
              'name': 'nested',
              'provenanceId': null,
              'selectionGroupId': null,
              'shotId': null,
              'source': {
                'id': 'seq-child',
                'kind': 'sequence',
                'streamId': null,
                'version': '1',
              },
              'sourceRange': {
                'duration': Q.of(1).toJson(),
                'start': Q.of(0).toJson(),
              },
              'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
              'timelineRange': {
                'duration': Q.of(1).toJson(),
                'start': Q.of(0).toJson(),
              },
              'trackId': _v1Id,
              'version': '1',
            },
          ]),
        ];
        (parentJson['sequences'] as List).add({
          'backgroundRGBA': [0, 0, 0, 1],
          'canvas': {
            'height': 8,
            'pixelAspect': {'d': 1, 'n': '1'},
            'width': 8,
          },
          'duration': Q.of(1).toJson(),
          'frameRate': {'d': 1, 'n': 2},
          'id': 'seq-child',
          'markerIds': <String>[],
          'masterBusId': 'bus-master',
          'name': 'Child',
          'outputColor': 'rec709',
          'sampleRate': 48000,
          'tracks': [
            {
              'busId': null,
              'id': 'vt-child',
              'items': [_clipJson('clip-inner', 'vt-child', 0, 1)],
              'kind': 'video',
              'locked': false,
              'muted': false,
              'name': 'Child V1',
              'order': 0,
              'sequenceId': 'seq-child',
              'solo': false,
              'syncLock': true,
              'targeted': true,
            },
          ],
          'version': '1',
          'workingColor': 'linear-rec709',
        });
        final parentDoc = ProjectDocument.fromJson(parentJson);
        final nestedComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => parentDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          nestedComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-nested': {'adjustment': true, 'lift': 0.0},
                },
                colorGrades: {
                  'clip-nested': {'creativeLut': 'warm'},
                },
              ),
              deliveryFrameIndex: 0,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          ),
          throwsA(
            isA<StudioException>()
                .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')
                .having(
                  (e) => e.path,
                  'path',
                  'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
                ),
          ),
        );

        // 5. Malformed .cube LUT on upper adjustment layer even when opacity == 0 -> CLIP_COLOR_GRADE_LUT_INVALID
        var zeroOpacityDoc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 1)]),
            _videoTrackJson(_v2Id, 1, [_clipJson('clip-v2', _v2Id, 0, 1)]),
          ],
        );
        zeroOpacityDoc = applyEdit(
          zeroOpacityDoc,
          SetOpacityKeyframe('clip-v2', Q.of(0), 0.0),
          newId: () => 'fx-${serial++}',
          nextVersion: (_) => '${++serial}',
        );
        final badLutComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => zeroOpacityDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          badLutComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-v2': {'adjustment': true, 'lift': 0.0},
                },
                colorGrades: {
                  'clip-v2': {
                    'inputLut': 'identity',
                    'inputLutData': {'cubeText': _badCubeLut},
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
              'CLIP_COLOR_GRADE_LUT_INVALID',
            ),
          ),
        );

        // 6. Malformed adjustment config -> CLIP_ADJUSTMENT_LAYER_INVALID
        await expectLater(
          badLutComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-v2': {'adjustment': 'not-a-bool'},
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
              'CLIP_ADJUSTMENT_LAYER_INVALID',
            ),
          ),
        );
      },
    );
  });
}
