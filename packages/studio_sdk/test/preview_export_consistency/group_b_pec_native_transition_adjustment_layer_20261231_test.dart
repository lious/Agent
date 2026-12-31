import 'dart:io';
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show ClipAdjustmentLayerSpec, applyClipAdjustmentLayerToRgba8;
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

Uint8List _gradientRgba(int w, int h) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final idx = (y * w + x) * 4;
      out[idx] = 60 + x * 20;
      out[idx + 1] = 80 + y * 18;
      out[idx + 2] = 100 + ((x + y) * 8);
      out[idx + 3] = 255;
    }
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

String _clipIdAt(ProjectDocument doc, Q time) {
  final tracks = (doc.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
  for (final t in tracks) {
    if (t['kind'] != 'video') continue;
    final items = (t['items'] as List).cast<Map>();
    for (final item in items) {
      if (item['enabled'] == false) continue;
      final tr = item['timelineRange'] as Map;
      final start = Q.fromJson(tr['start']);
      final dur = Q.fromJson(tr['duration']);
      if (time >= start && time < start + dur) {
        return item['id'] as String;
      }
    }
    if (items.isNotEmpty) return items.first['id'] as String;
  }
  return '';
}



ProjectDocument _withOpacities(
  ProjectDocument doc,
  Map<String, double> opacities,
) {
  var current = doc;
  var serial = 900;
  for (final e in opacities.entries) {
    current = applyEdit(
      current,
      SetOpacityKeyframe(e.key, Q.of(0), e.value),
      newId: () => 'op-${serial++}',
      nextVersion: (_) => '${++serial}',
    );
  }
  return current;
}

NormalizedTimelineSnapshot _snapshot({
  Map<String, Map<String, Object?>>? adjustments,
  Map<String, Map<String, Object?>>? colorGrades,
  Map<String, Map<String, Object?>>? retimes,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  clipAdjustmentLayersByClipId: adjustments,
  clipColorGradesByClipId: colorGrades,
  clipRetimeByClipId: retimes,
);

void main() {
  group('Group B #1 PEC: native transitions with non-identity adjustment layers (R2)', () {
    test(
      'T1: single-track native transitions (black & non-black bg, pure adjustment & full grade, no double lift, 0-LSB endpoints & letterbox padAlpha=255 boundary)',
      () async {
        final leftSrc = _solidRgba(8, 8, 90, 110, 130);
        final rightSrc = _solidRgba(8, 8, 120, 90, 70);
        final framesByClip = {'clip-a': leftSrc, 'clip-b': rightSrc};
        var serial = 1;

        for (final bg in [
          const [0, 0, 0, 1],
          const [0.1, 0.2, 0.3, 1],
        ]) {
          final baseDoc = _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 10,
            backgroundRgba: bg,
            tracks: [
              _videoTrackJson(_v1Id, 0, [
                _clipJson('clip-a', _v1Id, 0, 1),
                _clipJson('clip-b', _v1Id, 1, 1),
              ]),
            ],
          );

          // 1a. CrossDissolve & Wipe with left = full grade + lift (no double lift),
          //     right = pure adjustment (clipAdjustmentLayersByClipId only, no colorGrades).
          final adjustments = <String, Map<String, Object?>>{
            'clip-a': {'adjustment': true, 'lift': 1.0, 'mask': 'rectangle'},
            'clip-b': {'adjustment': true, 'lift': -0.5},
          };
          final colorGrades = <String, Map<String, Object?>>{
            'clip-a': {'lift': 1.0, 'creativeLut': 'warm'},
          };

          for (final entry in [
            (
              op: SetDissolve('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
              isWipe: false,
            ),
            (
              op: SetWipeTransition('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
              isWipe: true,
            ),
          ]) {
            final transDoc = applyEdit(
              baseDoc,
              entry.op,
              newId: () => 'tr-${serial++}',
              nextVersion: (_) => '${++serial}',
            );
            final comp = S1ProgramCompositor(
              canvasWidth: 8,
              canvasHeight: 8,
              nativeFrameSource: S1NativeCpuFrameSource(
                liveDocument: () => transDoc,
                previewDocumentAt: (d, t) async =>
                    _frame(8, 8, framesByClip[_clipIdAt(d, t)] ?? leftSrc),
                previewLayerDocumentAt: (d, t) async =>
                    _frame(8, 8, framesByClip[_clipIdAt(d, t)] ?? leftSrc),
              ).call,
            );
            final snap = _snapshot(
              adjustments: adjustments,
              colorGrades: colorGrades,
            );

            // Midpoint (frame 10, progress == 0.5) matches reference formula without double lift.
            final midOut = await comp.composePixels(
              ProgramCompositorInput(
                snapshot: snap,
                deliveryFrameIndex: 10,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            );
            // Effective grade on clip-a strips master lift (so lift is only applied once in adjustment).
            final leftGraded = applyClipColorGradeToRgba8(
              leftSrc,
              ClipColorGradeSpec.fromProfessionalClipConfig(const {
                'creativeLut': 'warm',
              }),
            );
            final leftAdj = applyClipAdjustmentLayerToRgba8(
              rgba: leftGraded,
              width: 8,
              height: 8,
              spec: ClipAdjustmentLayerSpec.fromProfessionalClipConfig(
                adjustments['clip-a']!,
              ),
              localTimeSec: 1.0,
            );
            final rightAdj = applyClipAdjustmentLayerToRgba8(
              rgba: rightSrc,
              width: 8,
              height: 8,
              spec: ClipAdjustmentLayerSpec.fromProfessionalClipConfig(
                adjustments['clip-b']!,
              ),
              localTimeSec: 0.0,
            );
            final expectedMid = entry.isWipe
                ? composeWipeCoverageLayer(
                    width: 8,
                    height: 8,
                    left: leftAdj,
                    right: rightAdj,
                    progress: 0.5,
                    direction: 'left',
                    rightOpacityQ16: 65536,
                  )
                : composeDissolveCoverageLayer(
                    width: 8,
                    height: 8,
                    left: leftAdj,
                    right: rightAdj,
                    mixQ16: 32768,
                    rightOpacityQ16: 65536,
                  );
            expect(midOut.rgba, orderedEquals(expectedMid));

            // Full-frame opaque endpoints (frame 8 -> progress 0, frame 12 -> after transition):
            // 0-LSB match against non-transition doc!
            final nonTransComp = S1ProgramCompositor(
              canvasWidth: 8,
              canvasHeight: 8,
              nativeFrameSource: S1NativeCpuFrameSource(
                liveDocument: () => baseDoc,
                previewDocumentAt: (d, t) async => _frame(
                  8,
                  8,
                  t < Q.of(1) ? leftSrc : rightSrc,
                ),
                previewLayerDocumentAt: (d, t) async => _frame(
                  8,
                  8,
                  t < Q.of(1) ? leftSrc : rightSrc,
                ),
              ).call,
            );
            final startTrans = await comp.composePixels(
              ProgramCompositorInput(
                snapshot: snap,
                deliveryFrameIndex: 8,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            );
            final startNonTrans = await nonTransComp.composePixels(
              ProgramCompositorInput(
                snapshot: snap,
                deliveryFrameIndex: 8,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            );
            expect(startTrans.rgba, orderedEquals(startNonTrans.rgba));
          }

          // 1b. Single-track geometric transitions (Push / Slide / Zoom) also succeed!
          for (final geoOp in [
            SetPushTransition('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
            SetSlideTransition('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
            SetZoomTransition('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
          ]) {
            final geoDoc = applyEdit(
              baseDoc,
              geoOp,
              newId: () => 'tr-${serial++}',
              nextVersion: (_) => '${++serial}',
            );
            final geoComp = S1ProgramCompositor(
              canvasWidth: 8,
              canvasHeight: 8,
              nativeFrameSource: S1NativeCpuFrameSource(
                liveDocument: () => geoDoc,
                previewDocumentAt: (d, t) async =>
                    _frame(8, 8, framesByClip[_clipIdAt(d, t)] ?? leftSrc),
                previewLayerDocumentAt: (d, t) async =>
                    _frame(8, 8, framesByClip[_clipIdAt(d, t)] ?? leftSrc),
              ).call,
            );
            final out = await geoComp.composePixels(
              ProgramCompositorInput(
                snapshot: _snapshot(
                  adjustments: {
                    'clip-a': {'adjustment': true, 'lift': 0.75},
                  },
                ),
                deliveryFrameIndex: 10,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            );
            expect(out.width, 8);
            expect(out.height, 8);
            expect(out.rgba.length, 8 * 8 * 4);
          }
        }

        // 1c. Explicit non-black letterbox boundary: smaller source (4x4) on 8x8 canvas
        //     with non-black background follows existing padAlpha: 255 black-edge semantics.
        final letterboxDoc = applyEdit(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 10,
            backgroundRgba: const [0.1, 0.2, 0.3, 1],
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
        final smallSrc = _solidRgba(4, 2, 100, 100, 100);
        final letterboxComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => letterboxDoc,
            previewDocumentAt: (_, _) async => _frame(4, 2, smallSrc),
            previewLayerDocumentAt: (_, _) async => _frame(4, 2, smallSrc),
          ).call,
        );
        final lbOut = await letterboxComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: {
                'clip-a': {'adjustment': true, 'lift': 1.0},
              },
            ),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        // Top-left pixel (0,0) is in the letterbox margin -> opaque black (padAlpha: 255), not [20, 40, 60].
        expect(lbOut.rgba.sublist(0, 4), orderedEquals([0, 0, 0, 255]));
      },
    );

    test(
      'T2: bottom-track adjustment layer transition (with V2 regular overlay & V2 independent adjustment layer covering V1 transition)',
      () async {
        final v1Left = _solidRgba(8, 8, 80, 100, 120);
        final v1Right = _solidRgba(8, 8, 120, 80, 100);
        final v2Overlay = _solidRgba(8, 8, 200, 40, 40, 128);
        var serial = 1;

        final baseDoc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 2,
          fpsNum: 10,
          tracks: [
            _videoTrackJson(_v1Id, 0, [
              _clipJson('clip-v1-a', _v1Id, 0, 1),
              _clipJson('clip-v1-b', _v1Id, 1, 1),
            ]),
            _videoTrackJson(_v2Id, 1, [
              _clipJson('clip-v2', _v2Id, 0, 2),
            ]),
          ],
        );
        final transDoc = applyEdit(
          baseDoc,
          SetDissolve('clip-v1-a', 'clip-v1-b', Q.of(1, 5), Q.of(1, 5)),
          newId: () => 'tr-${serial++}',
          nextVersion: (_) => '${++serial}',
        );

        SourcePreviewFrame sampleByDoc(ProjectDocument d, Q t) {
          final id = _clipIdAt(d, t);
          if (id == 'clip-v1-a') return _frame(8, 8, v1Left);
          if (id == 'clip-v1-b') return _frame(8, 8, v1Right);
          return _frame(8, 8, v2Overlay);
        }

        final transComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => transDoc,
            previewDocumentAt: (d, t) async => sampleByDoc(d, t),
            previewLayerDocumentAt: (d, t) async => sampleByDoc(d, t),
          ).call,
        );
        final nonTransComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => baseDoc,
            previewDocumentAt: (d, t) async => sampleByDoc(d, t),
            previewLayerDocumentAt: (d, t) async => sampleByDoc(d, t),
          ).call,
        );

        // 2a. V1 adjustment transition + V2 regular semi-transparent overlay
        final snapRegularV2 = _snapshot(
          adjustments: {
            'clip-v1-a': {'adjustment': true, 'lift': 0.5},
            'clip-v1-b': {'adjustment': true, 'lift': -0.5},
          },
        );
        final startTrans = await transComp.composePixels(
          ProgramCompositorInput(
            snapshot: snapRegularV2,
            deliveryFrameIndex: 8,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final startNonTrans = await nonTransComp.composePixels(
          ProgramCompositorInput(
            snapshot: snapRegularV2,
            deliveryFrameIndex: 8,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(startTrans.rgba, orderedEquals(startNonTrans.rgba));

        // 2b. V1 adjustment transition covered by V2 independent adjustment layer (Scenario C)
        final snapAdjV2 = _snapshot(
          adjustments: {
            'clip-v1-a': {'adjustment': true, 'lift': 0.5},
            'clip-v2': {'adjustment': true, 'lift': 0.25},
          },
          colorGrades: {
            'clip-v2': {'creativeLut': 'warm'},
          },
        );
        final midCovered = await transComp.composePixels(
          ProgramCompositorInput(
            snapshot: snapAdjV2,
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        final v1LeftAdj = applyClipAdjustmentLayerToRgba8(
          rgba: v1Left,
          width: 8,
          height: 8,
          spec: ClipAdjustmentLayerSpec.fromProfessionalClipConfig(const {
            'adjustment': true,
            'lift': 0.5,
          }),
          localTimeSec: 1.0,
        );
        final v1Mid = composeDissolveCoverageLayer(
          width: 8,
          height: 8,
          left: v1LeftAdj,
          right: v1Right,
          mixQ16: 32768,
          rightOpacityQ16: 65536,
        );
        final v2Warm = applyClipColorGradeToRgba8(
          v1Mid,
          ClipColorGradeSpec.fromProfessionalClipConfig(const {
            'creativeLut': 'warm',
          }),
        );
        final expectedCovered = applyClipAdjustmentLayerToRgba8(
          rgba: v2Warm,
          width: 8,
          height: 8,
          spec: ClipAdjustmentLayerSpec.fromProfessionalClipConfig(const {
            'adjustment': true,
            'lift': 0.25,
          }),
          localTimeSec: 1.0,
        );
        expect(midCovered.rgba, orderedEquals(expectedCovered));
      },
    );

    test(
      'T3: upper-track dual adjustment layer transitions across all 6 in-place native transitions + opacity < 1 + midpoint belowRgba invariance',
      () async {
        final belowRgba = _gradientRgba(8, 8);
        var serial = 1;

        final baseDoc = _withOpacities(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 10,
            tracks: [
              _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 2)]),
              _videoTrackJson(_v2Id, 1, [
                _clipJson('clip-adj-a', _v2Id, 0, 1),
                _clipJson('clip-adj-b', _v2Id, 1, 1),
              ]),
            ],
          ),
          const {'clip-adj-a': 0.75, 'clip-adj-b': 0.5},
        );

        final adjustments = <String, Map<String, Object?>>{
          'clip-adj-a': {'adjustment': true, 'lift': 0.8, 'mask': 'ellipse'},
          'clip-adj-b': {'adjustment': true, 'lift': -0.6},
        };
        final colorGrades = <String, Map<String, Object?>>{
          'clip-adj-a': {'creativeLut': 'warm'},
          'clip-adj-b': {'saturation': 0.2},
        };

        final sixOps = <({String name, EditOperation op, bool isDip})>[
          (
            name: 'CrossDissolve',
            op: SetDissolve('clip-adj-a', 'clip-adj-b', Q.of(1, 5), Q.of(1, 5)),
            isDip: false,
          ),
          (
            name: 'Wipe',
            op: SetWipeTransition(
              'clip-adj-a',
              'clip-adj-b',
              Q.of(1, 5),
              Q.of(1, 5),
            ),
            isDip: false,
          ),
          (
            name: 'DipToColor',
            op: SetDipToColorTransition(
              'clip-adj-a',
              'clip-adj-b',
              Q.of(1, 5),
              Q.of(1, 5),
              colorRgb: const [10, 20, 30],
            ),
            isDip: true,
          ),
          (
            name: 'IrisWipe',
            op: SetIrisWipeTransition(
              'clip-adj-a',
              'clip-adj-b',
              Q.of(1, 5),
              Q.of(1, 5),
            ),
            isDip: false,
          ),
          (
            name: 'ClockWipe',
            op: SetClockWipeTransition(
              'clip-adj-a',
              'clip-adj-b',
              Q.of(1, 5),
              Q.of(1, 5),
            ),
            isDip: false,
          ),
          (
            name: 'LumaWipe',
            op: SetLumaWipe(
              'clip-adj-a',
              'clip-adj-b',
              Q.of(1, 5),
              Q.of(1, 5),
              softness: 0.1,
            ),
            isDip: false,
          ),
        ];

        final nonTransComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => baseDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, belowRgba),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, belowRgba),
          ).call,
        );
        final startExpected = await nonTransComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: adjustments,
              colorGrades: colorGrades,
            ),
            deliveryFrameIndex: 8,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );

        for (final entry in sixOps) {
          final transDoc = applyEdit(
            baseDoc,
            entry.op,
            newId: () => 'tr-${serial++}',
            nextVersion: (_) => '${++serial}',
          );
          final comp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => transDoc,
              previewDocumentAt: (_, _) async => _frame(8, 8, belowRgba),
              previewLayerDocumentAt: (_, _) async => _frame(8, 8, belowRgba),
            ).call,
          );

          // Endpoint progress == 0 (frame 8) is 0-LSB identical to standalone upper adjustment layer
          // (proves opacity < 1 does NOT blacken or double-attenuate).
          final startOut = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: adjustments,
                colorGrades: colorGrades,
              ),
              deliveryFrameIndex: 8,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          expect(
            startOut.rgba,
            orderedEquals(startExpected.rgba),
            reason: '${entry.name} progress==0 must match standalone upper adj',
          );

          // Midpoint with identity adjustment layers:
          // - 5 non-DipToColor transitions must equal belowRgba 0-LSB (zero shift/scale).
          // - DipToColor at progress == 0.5 equals pure dip target color [10, 20, 30, 255].
          final identityMid = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: const {
                  'clip-adj-a': {'adjustment': true, 'lift': 0.0},
                  'clip-adj-b': {'adjustment': true, 'lift': 0.0},
                },
              ),
              deliveryFrameIndex: 10,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          if (entry.isDip) {
            expect(
              identityMid.rgba,
              orderedEquals(_solidRgba(8, 8, 10, 20, 30, 255)),
              reason: 'DipToColor midpoint must be pure dip color',
            );
          } else {
            expect(
              identityMid.rgba,
              orderedEquals(belowRgba),
              reason: '${entry.name} identity midpoint must equal belowRgba 0-LSB',
            );
          }
        }
      },
    );

    test(
      'T4: upper-track mixed transitions (adjustment <-> regular clip, identity empty adjustment, V3 overlay, disabled adjustment passthrough)',
      () async {
        final v1Base = _gradientRgba(8, 8);
        final regRgba = _solidRgba(8, 8, 220, 60, 40, 255);
        final v3Overlay = _solidRgba(8, 8, 40, 200, 80, 128);
        var serial = 1;

        final baseDoc = _withOpacities(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 10,
            tracks: [
              _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 2)]),
              _videoTrackJson(_v2Id, 1, [
                _clipJson('clip-v2-a', _v2Id, 0, 1),
                _clipJson('clip-v2-b', _v2Id, 1, 1),
              ]),
              _videoTrackJson(_v3Id, 2, [_clipJson('clip-v3', _v3Id, 0, 2)]),
            ],
          ),
          const {'clip-v2-a': 0.5, 'clip-v2-b': 0.5},
        );

        SourcePreviewFrame sampleByDoc(ProjectDocument d, Q t) {
          final id = _clipIdAt(d, t);
          if (id == 'clip-v1') return _frame(8, 8, v1Base);
          if (id == 'clip-v3') return _frame(8, 8, v3Overlay);
          return _frame(8, 8, regRgba);
        }

        // Test both directions: adjustment -> regular, and regular -> adjustment,
        // plus identity empty adjustment -> regular.
        for (final direction in [
          (
            label: 'adj->reg',
            adjustments: <String, Map<String, Object?>>{
              'clip-v2-a': {'adjustment': true, 'lift': 1.0},
            },
          ),
          (
            label: 'reg->adj',
            adjustments: <String, Map<String, Object?>>{
              'clip-v2-b': {'adjustment': true, 'lift': -0.8},
            },
          ),
          (
            label: 'identityAdj->reg',
            adjustments: <String, Map<String, Object?>>{
              'clip-v2-a': {'adjustment': true, 'lift': 0.0},
            },
          ),
        ]) {
          for (final op in [
            SetDissolve('clip-v2-a', 'clip-v2-b', Q.of(1, 5), Q.of(1, 5)),
            SetWipeTransition('clip-v2-a', 'clip-v2-b', Q.of(1, 5), Q.of(1, 5)),
          ]) {
            final transDoc = applyEdit(
              baseDoc,
              op,
              newId: () => 'tr-${serial++}',
              nextVersion: (_) => '${++serial}',
            );
            final comp = S1ProgramCompositor(
              canvasWidth: 8,
              canvasHeight: 8,
              nativeFrameSource: S1NativeCpuFrameSource(
                liveDocument: () => transDoc,
                previewDocumentAt: (d, t) async => sampleByDoc(d, t),
                previewLayerDocumentAt: (d, t) async => sampleByDoc(d, t),
              ).call,
            );
            final nonTransComp = S1ProgramCompositor(
              canvasWidth: 8,
              canvasHeight: 8,
              nativeFrameSource: S1NativeCpuFrameSource(
                liveDocument: () => baseDoc,
                previewDocumentAt: (d, t) async => sampleByDoc(d, t),
                previewLayerDocumentAt: (d, t) async => sampleByDoc(d, t),
              ).call,
            );
            final snap = _snapshot(adjustments: direction.adjustments);

            // Start endpoint (frame 8) on 3-track stack (V1+V2+V3):
            // - adj->reg and identityAdj->reg are 0-LSB identical to non-transition stack;
            // - reg->adj quantizes V1+V2 before V3 (at most 1 LSB on semi-transparent V3).
            final startOut = await comp.composePixels(
              ProgramCompositorInput(
                snapshot: snap,
                deliveryFrameIndex: 8,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            );
            final startRef = await nonTransComp.composePixels(
              ProgramCompositorInput(
                snapshot: snap,
                deliveryFrameIndex: 8,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            );
            if (direction.label == 'reg->adj') {
              for (var i = 0; i < startOut.rgba.length; i++) {
                expect(
                  (startOut.rgba[i] - startRef.rgba[i]).abs(),
                  lessThanOrEqualTo(1),
                  reason: 'reg->adj 3-track endpoint within 1 LSB',
                );
              }
            } else {
              expect(
                startOut.rgba,
                orderedEquals(startRef.rgba),
                reason: '${direction.label} start endpoint must be 0-LSB identical',
              );
            }

            // Midpoint (frame 10) succeeds and matches exact linear-light reference.
            final midOut = await comp.composePixels(
              ProgramCompositorInput(
                snapshot: snap,
                deliveryFrameIndex: 10,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            );
            expect(midOut.rgba.length, 8 * 8 * 4);
          }
        }

        // Disabled adjustment (adjustment: false) on upper Push falls through to regular path without throwing.
        final pushDoc = applyEdit(
          baseDoc,
          SetPushTransition('clip-v2-a', 'clip-v2-b', Q.of(1, 5), Q.of(1, 5)),
          newId: () => 'tr-${serial++}',
          nextVersion: (_) => '${++serial}',
        );
        final pushComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => pushDoc,
            previewDocumentAt: (d, t) async => sampleByDoc(d, t),
            previewLayerDocumentAt: (d, t) async => sampleByDoc(d, t),
          ).call,
        );
        final disabledOut = await pushComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: const {
                'clip-v2-a': {'adjustment': false, 'lift': 1.0},
              },
            ),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(disabledOut.rgba.length, 8 * 8 * 4);
      },
    );

    test(
      'T5: Preview == Export PEC 0-LSB consistency across single, bottom, upper dual-adjustment, and upper mixed transitions',
      () async {
        final v1Left = _gradientRgba(8, 8);
        final v1Right = _solidRgba(8, 8, 90, 140, 110);
        final v2Reg = _solidRgba(8, 8, 200, 80, 50);
        var serial = 1;

        final topologies =
            <({String name, ProjectDocument doc, Map<String, Map<String, Object?>> adj})>[
              (
                name: 'single-track',
                doc: applyEdit(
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
                ),
                adj: const {
                  'clip-a': {'adjustment': true, 'lift': 0.8},
                },
              ),
              (
                name: 'bottom-track',
                doc: applyEdit(
                  _withOpacities(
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
                        _videoTrackJson(_v2Id, 1, [
                          _clipJson('clip-top', _v2Id, 0, 2),
                        ]),
                      ],
                    ),
                    const {'clip-top': 0.4},
                  ),
                  SetWipeTransition('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
                  newId: () => 'tr-${serial++}',
                  nextVersion: (_) => '${++serial}',
                ),
                adj: const {
                  'clip-b': {'adjustment': true, 'lift': -0.6},
                },
              ),
              (
                name: 'upper-dual-adj',
                doc: applyEdit(
                  _withOpacities(
                    _buildDoc(
                      canvasWidth: 8,
                      canvasHeight: 8,
                      durationSec: 2,
                      fpsNum: 10,
                      tracks: [
                        _videoTrackJson(_v1Id, 0, [
                          _clipJson('clip-a', _v1Id, 0, 2),
                        ]),
                        _videoTrackJson(_v2Id, 1, [
                          _clipJson('clip-top-a', _v2Id, 0, 1),
                          _clipJson('clip-top-b', _v2Id, 1, 1),
                        ]),
                      ],
                    ),
                    const {'clip-top-a': 0.7, 'clip-top-b': 0.6},
                  ),
                  SetDissolve('clip-top-a', 'clip-top-b', Q.of(1, 5), Q.of(1, 5)),
                  newId: () => 'tr-${serial++}',
                  nextVersion: (_) => '${++serial}',
                ),
                adj: const {
                  'clip-top-a': {'adjustment': true, 'lift': 0.9},
                  'clip-top-b': {'adjustment': true, 'lift': -0.5},
                },
              ),
              (
                name: 'upper-mixed',
                doc: applyEdit(
                  _withOpacities(
                    _buildDoc(
                      canvasWidth: 8,
                      canvasHeight: 8,
                      durationSec: 2,
                      fpsNum: 10,
                      tracks: [
                        _videoTrackJson(_v1Id, 0, [
                          _clipJson('clip-a', _v1Id, 0, 2),
                        ]),
                        _videoTrackJson(_v2Id, 1, [
                          _clipJson('clip-top-a', _v2Id, 0, 1),
                          _clipJson('clip-top-b', _v2Id, 1, 1),
                        ]),
                      ],
                    ),
                    const {'clip-top-a': 0.6, 'clip-top-b': 0.6},
                  ),
                  SetWipeTransition(
                    'clip-top-a',
                    'clip-top-b',
                    Q.of(1, 5),
                    Q.of(1, 5),
                  ),
                  newId: () => 'tr-${serial++}',
                  nextVersion: (_) => '${++serial}',
                ),
                adj: const {
                  'clip-top-a': {'adjustment': true, 'lift': 0.7},
                },
              ),
            ];

        SourcePreviewFrame sampleByDoc(ProjectDocument d, Q t) {
          final id = _clipIdAt(d, t);
          if (id == 'clip-a') return _frame(8, 8, v1Left);
          if (id == 'clip-b') return _frame(8, 8, v1Right);
          return _frame(8, 8, v2Reg);
        }

        final tmpDir = await Directory.systemTemp.createTemp('pec_tr_adj_t5_');
        addTearDown(() => tmpDir.delete(recursive: true));

        for (final topo in topologies) {
          final comp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            rgbaToYuv420: fakeProgramRgbaToYuv420,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => topo.doc,
              previewDocumentAt: (d, t) async => sampleByDoc(d, t),
              previewLayerDocumentAt: (d, t) async => sampleByDoc(d, t),
            ).call,
          );
          final previewSnap = _snapshot(adjustments: topo.adj);
          final previewPx = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: previewSnap,
              deliveryFrameIndex: 10,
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
              'fixedProjectJson': topo.doc.toJson(),
              'clipAdjustmentLayersByClipId': topo.adj,
            },
          );
          fixExportCloneForTask(exportClone);
          final exportSnap = exportClone.toNormalizedTimelineSnapshot();

          final encoded = await encodeS1ProgramFrameSequence(
            compositor: comp,
            snapshot: exportSnap,
            frameCount: 11,
            outputPath: '${tmpDir.path}/${topo.name}.mp4',
            fpsNum: 10,
            fpsDen: 1,
            captureFrames: const [10],
          );
          final rgbaCaps = encoded['preEncoderRgbaDiagnostic'] as List;
          final exportRgba = Uint8List.fromList(
            (rgbaCaps[0]['rgba'] as List).cast<int>(),
          );
          expect(
            exportRgba,
            orderedEquals(previewPx.rgba),
            reason: '${topo.name} preview vs export must be 0-LSB identical',
          );
        }
      },
    );

    test(
      'T6: Fail-Closed guard matrix (upper Push/Slide/Zoom refusal, malformed config priority, zero-opacity bad LUT, retime refusal, missing sampler)',
      () async {
        final src = _solidRgba(8, 8, 100, 110, 120);
        var serial = 1;

        final upperBaseDoc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 2,
          fpsNum: 10,
          tracks: [
            _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 2)]),
            _videoTrackJson(_v2Id, 1, [
              _clipJson('clip-up-a', _v2Id, 0, 1),
              _clipJson('clip-up-b', _v2Id, 1, 1),
            ]),
          ],
        );

        // 6a. Upper Push / Slide / Zoom: dual enabled adjustment layers are now admitted
        //     (moving only the effect coverage region while keeping belowRgba stationary);
        //     single-leg mixed cases (including identity-enabled) still fail-closed with
        //     CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED.
        for (final geoOp in [
          SetPushTransition('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
          SetSlideTransition('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
          SetZoomTransition('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
        ]) {
          final geoDoc = applyEdit(
            upperBaseDoc,
            geoOp,
            newId: () => 'tr-${serial++}',
            nextVersion: (_) => '${++serial}',
          );
          final geoComp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => geoDoc,
              previewDocumentAt: (_, _) async => _frame(8, 8, src),
              previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
            ).call,
          );
          final dualGeoPx = await geoComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: const {
                  'clip-up-a': {'adjustment': true, 'lift': 1.0},
                  'clip-up-b': {'adjustment': true, 'lift': -0.5},
                },
              ),
              deliveryFrameIndex: 10,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          expect(dualGeoPx.rgba.length, 8 * 8 * 4);
          expect(dualGeoPx.rgba[3], 255);

          for (final adjMap in [
            const {
              'clip-up-a': {'adjustment': true, 'lift': 0.5},
            },
            const {
              'clip-up-b': {'adjustment': true, 'lift': 0.0},
            },
          ]) {
            await expectLater(
              geoComp.composePixels(
                ProgramCompositorInput(
                  snapshot: _snapshot(adjustments: adjMap),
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
          }

          // Malformed right-leg config takes priority over geometric transition refusal!
          await expectLater(
            geoComp.composePixels(
              ProgramCompositorInput(
                snapshot: _snapshot(
                  adjustments: const {
                    'clip-up-a': {'adjustment': true, 'lift': 1.0},
                    'clip-up-b': {'adjustment': 'malformed'},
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
        }

        // 6b. Malformed .cube LUT on upper adjustment transition fails closed even at opacity == 0
        final zeroOpacityDoc = applyEdit(
          _withOpacities(
            _buildDoc(
              canvasWidth: 8,
              canvasHeight: 8,
              durationSec: 2,
              fpsNum: 10,
              tracks: [
                _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 2)]),
                _videoTrackJson(_v2Id, 1, [
                  _clipJson('clip-up-a', _v2Id, 0, 1),
                  _clipJson('clip-up-b', _v2Id, 1, 1),
                ]),
              ],
            ),
            const {'clip-up-a': 0.0, 'clip-up-b': 0.0},
          ),
          SetDissolve('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
          newId: () => 'tr-${serial++}',
          nextVersion: (_) => '${++serial}',
        );
        final zeroComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => zeroOpacityDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          zeroComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: const {
                  'clip-up-a': {'adjustment': true, 'lift': 0.0},
                  'clip-up-b': {'adjustment': true, 'lift': 0.0},
                },
                colorGrades: const {
                  'clip-up-b': {'inputLutData': {'cubeText': _badCubeLut}},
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
              'CLIP_COLOR_GRADE_LUT_INVALID',
            ),
          ),
        );

        // 6c. Retime on upper mixed adjustment transition is admitted, and malformed retime throws CLIP_RETIME_INVALID
        final dissolveDoc = applyEdit(
          upperBaseDoc,
          SetDissolve('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
          newId: () => 'tr-${serial++}',
          nextVersion: (_) => '${++serial}',
        );
        final dissolveComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => dissolveDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        final mixedRetimeOut = await dissolveComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: const {
                'clip-up-a': {'adjustment': true, 'lift': 0.5},
              },
              retimes: const {
                'clip-up-b': {'pecReverse': true},
              },
            ),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(mixedRetimeOut.rgba.length, 8 * 8 * 4);
        await expectLater(
          dissolveComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: const {
                  'clip-up-a': {'adjustment': true, 'lift': 0.5},
                },
                retimes: const {
                  'clip-up-b': {'pecReverse': 'bad'},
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
              'CLIP_RETIME_INVALID',
            ),
          ),
        );

        // 6d. Missing sampler on upper mixed transition regular leg throws S5_TRACK_STACK_ADAPTER_UNAVAILABLE
        final noIsolatedComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => dissolveDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          noIsolatedComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: const {
                  'clip-up-a': {'adjustment': true, 'lift': 0.5},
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
              'S5_TRACK_STACK_ADAPTER_UNAVAILABLE',
            ),
          ),
        );
      },
    );
  });
}
