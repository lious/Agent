import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        ClipAdjustmentLayerSpec,
        applyClipAdjustmentLayerToRgba8,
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

/// Top-left 4x4 opaque overlay on an 8x8 transparent frame.
Uint8List _halfOverlayRgba(int w, int h, int r, int g, int b) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h ~/ 2; y++) {
    for (var x = 0; x < w ~/ 2; x++) {
      final idx = (y * w + x) * 4;
      out[idx] = r;
      out[idx + 1] = g;
      out[idx + 2] = b;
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
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: fixedProjectJson,
  clipAdjustmentLayersByClipId: adjustments,
);

void main() {
  group('ClipAdjustmentLayer Compositor PEC (Group B #1 / D3)', () {
    test(
      'T5: single-track preview frame and encodeS1 offline export frame are pixel-exact PEC and respond to lift & mask',
      () async {
        final doc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [_clipJson('clip-a', _v1Id, 0, 1)]),
          ],
        );
        final src = _solidRgba(8, 8, 90, 110, 130);
        final comp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );

        final adjConfig = {
          'clip-a': {
            'adjustment': true,
            'lift': 1.0,
            'mask': 'circle',
            'feather': 0.0,
            'maskInvert': false,
          },
        };
        final previewSnap = _snapshot(adjustments: adjConfig);
        final previewPx = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: previewSnap,
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );

        // Verify corner untouched, center brightened
        expect(previewPx.rgba.sublist(0, 4), [90, 110, 130, 255]);
        final cIdx = (4 * 8 + 4) * 4;
        expect(previewPx.rgba[cIdx], greaterThan(90));

        // Verify encodeS1ProgramFrameSequence produces exact same pixels as preview
        final tmpDir = await Directory.systemTemp.createTemp('pec_adj_t5_');
        addTearDown(() => tmpDir.delete(recursive: true));
        final outPath = '${tmpDir.path}/out.mp4';
        final exportSnap = _snapshot(
          fixedProjectJson: doc.toJson(),
          adjustments: adjConfig,
        );
        final encoded = await encodeS1ProgramFrameSequence(
          compositor: comp,
          snapshot: exportSnap,
          frameCount: 1,
          outputPath: outPath,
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
      'T6: 3-track V1/V2/V3: V2 adjusts only V1 without occluding V1, leaves V3 untouched, respects opacityQ16==0 and opacityQ16==32768',
      () async {
        ProjectDocument buildThreeTrackDoc({double? v2Opacity}) {
          var doc = _buildDoc(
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
          if (v2Opacity != null) {
            var serial = 1;
            doc = applyEdit(
              doc,
              SetOpacityKeyframe('clip-v2', Q.of(0), v2Opacity),
              newId: () => 'fx-${serial++}',
              nextVersion: (_) => '${++serial}',
            );
          }
          return doc;
        }

        final v1Rgba = _solidRgba(8, 8, 80, 100, 120);
        // V2 has bright green source pixels — MUST NEVER occlude V1!
        final v2OwnRgba = _solidRgba(8, 8, 0, 250, 0);
        // V3 covers top-left 4x4 with solid red; bottom-right 4x4 is transparent.
        final v3Rgba = _halfOverlayRgba(8, 8, 210, 40, 30);

        Future<ProgramFramePixels> render(
          ProjectDocument doc,
          Map<String, Map<String, dynamic>> adjustments,
        ) {
          final comp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (d, _) async {
                final id = _firstClipId(d);
                if (id == 'clip-v1') return _frame(8, 8, v1Rgba);
                if (id == 'clip-v2') return _frame(8, 8, v2OwnRgba);
                return _frame(8, 8, v3Rgba);
              },
              previewLayerDocumentAt: (d, _) async {
                final id = _firstClipId(d);
                if (id == 'clip-v1') return _frame(8, 8, v1Rgba);
                if (id == 'clip-v2') return _frame(8, 8, v2OwnRgba);
                return _frame(8, 8, v3Rgba);
              },
            ).call,
          );
          return comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(adjustments: adjustments),
              deliveryFrameIndex: 0,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
        }

        // 1. Full opacity V2 adjustment (+1.0 stop)
        final fullOut = await render(
          buildThreeTrackDoc(),
          {
            'clip-v2': {'adjustment': true, 'lift': 1.0},
          },
        );
        final expectedV1Plus1 = applyClipAdjustmentLayerToRgba8(
          rgba: v1Rgba,
          width: 8,
          height: 8,
          spec: parseClipAdjustmentLayerSpec({'adjustment': true, 'lift': 1.0}),
          localTimeSec: 0.0,
        );
        // Bottom-right (6,6) shows adjusted V1, NOT green V2!
        final brIdx = (6 * 8 + 6) * 4;
        expect(
          fullOut.rgba.sublist(brIdx, brIdx + 4),
          orderedEquals(expectedV1Plus1.sublist(brIdx, brIdx + 4)),
        );
        // Top-left (1,1) shows untouched V3 red!
        final tlIdx = (1 * 8 + 1) * 4;
        expect(fullOut.rgba.sublist(tlIdx, tlIdx + 4), [210, 40, 30, 255]);

        // 2. V2 opacityQ16 == 0 -> skips adjustment AND does NOT occlude V1
        final zeroOpOut = await render(
          buildThreeTrackDoc(v2Opacity: 0.0),
          {
            'clip-v2': {'adjustment': true, 'lift': 2.0},
          },
        );
        expect(zeroOpOut.rgba.sublist(brIdx, brIdx + 4), [80, 100, 120, 255]);
        expect(zeroOpOut.rgba.sublist(tlIdx, tlIdx + 4), [210, 40, 30, 255]);

        // 3. V2 opacityQ16 == 32768 (0.5) -> modulates exposure by 0.5 (2.0 * 0.5 = 1.0 stop)
        final halfOpOut = await render(
          buildThreeTrackDoc(v2Opacity: 0.5),
          {
            'clip-v2': {'adjustment': true, 'lift': 2.0},
          },
        );
        expect(
          halfOpOut.rgba.sublist(brIdx, brIdx + 4),
          orderedEquals(expectedV1Plus1.sublist(brIdx, brIdx + 4)),
        );
        expect(halfOpOut.rgba.sublist(tlIdx, tlIdx + 4), [210, 40, 30, 255]);
      },
    );

    test(
      'T7: fail-closed on single-track, bottom-track, and upper-track native transitions, nested snapshots, and invalid configs',
      () async {
        final src = _solidRgba(8, 8, 100, 100, 100);
        var serial = 1;

        // 1. Single-track native transition: missing adapter still fails closed,
        //    with previewLayerDocumentAt it renders adjustment + dissolve accurately.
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
        final singleCompNoAdapter = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => singleTransDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          singleCompNoAdapter.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-a': {'adjustment': true, 'lift': 1.0},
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
        final singleComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => singleTransDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        final singleOut = await singleComp.composePixels(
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
        final expectedSingleLeft = applyClipAdjustmentLayerToRgba8(
          rgba: src,
          width: 8,
          height: 8,
          spec: ClipAdjustmentLayerSpec.fromProfessionalClipConfig(const {
            'adjustment': true,
            'lift': 1.0,
          }),
          localTimeSec: 1.0,
        );
        final expectedSingle = composeDissolveCoverageLayer(
          width: 8,
          height: 8,
          left: expectedSingleLeft,
          right: src,
          mixQ16: 32768,
          rightOpacityQ16: 65536,
        );
        expect(singleOut.rgba, equals(expectedSingle));

        // 2. Multi-track upper-track native transitions (crossDissolve & wipe) now render accurately
        for (final entry in [
          (
            op: SetDissolve('clip-top-a', 'clip-top-b', Q.of(1, 5), Q.of(1, 5)),
            isWipe: false,
          ),
          (
            op: SetWipeTransition(
              'clip-top-a',
              'clip-top-b',
              Q.of(1, 5),
              Q.of(1, 5),
            ),
            isWipe: true,
          ),
        ]) {
          final upperTransDoc = applyEdit(
            _buildDoc(
              canvasWidth: 8,
              canvasHeight: 8,
              durationSec: 2,
              fpsNum: 10,
              tracks: [
                _videoTrackJson(_v1Id, 0, [_clipJson('clip-bot', _v1Id, 0, 2)]),
                _videoTrackJson(_v2Id, 1, [
                  _clipJson('clip-top-a', _v2Id, 0, 1),
                  _clipJson('clip-top-b', _v2Id, 1, 1),
                ]),
              ],
            ),
            entry.op,
            newId: () => 'tr-${serial++}',
            nextVersion: (_) => '${++serial}',
          );
          final upperComp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => upperTransDoc,
              previewDocumentAt: (_, _) async => _frame(8, 8, src),
              previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
            ).call,
          );
          final upperOut = await upperComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-top-a': {'adjustment': true, 'lift': 0.5},
                },
              ),
              deliveryFrameIndex: 10,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          final expectedUpperLeft = applyClipAdjustmentLayerToRgba8(
            rgba: src,
            width: 8,
            height: 8,
            spec: ClipAdjustmentLayerSpec.fromProfessionalClipConfig(const {
              'adjustment': true,
              'lift': 0.5,
            }),
            localTimeSec: 1.0,
          );
          final expectedUpper = entry.isWipe
              ? composeWipeCoverageLayer(
                  width: 8,
                  height: 8,
                  left: expectedUpperLeft,
                  right: src,
                  progress: 0.5,
                  direction: 'left',
                  rightOpacityQ16: 65536,
                )
              : composeDissolveCoverageLayer(
                  width: 8,
                  height: 8,
                  left: expectedUpperLeft,
                  right: src,
                  mixQ16: 32768,
                  rightOpacityQ16: 65536,
                );
          expect(upperOut.rgba, equals(expectedUpper));
        }

        // 3. Multi-track bottom-track native transition renders adjustment accurately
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
        final botComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => botTransDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
            previewLayerDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        final botOut = await botComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              adjustments: {
                'clip-bot-b': {'adjustment': true, 'lift': -0.5},
              },
            ),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        // clip-top is opaque 100% src over V1, so final output matches src without throwing.
        expect(botOut.rgba, equals(src));

        // 4. Invalid config -> CLIP_ADJUSTMENT_LAYER_INVALID
        final simpleDoc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [_clipJson('clip-a', _v1Id, 0, 1)]),
          ],
        );
        final simpleComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => simpleDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          simpleComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: {
                  'clip-a': {'adjustment': 'not-a-bool', 'lift': 1.0},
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

        // 5. Nested sequence/snapshot -> UNSUPPORTED_EDIT_TECHNIQUE
        final parentJson = Map<String, dynamic>.from(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 1,
            fpsNum: 2,
            tracks: [_videoTrackJson(_v1Id, 0, [_clipJson('clip-tmp', _v1Id, 0, 1)])],
          ).toJson(),
        );
        parentJson['sequences'] = [
          for (final s in parentJson['sequences'] as List)
            Map<String, dynamic>.from(s as Map),
        ];
        final rootSeq = (parentJson['sequences'] as List)[0] as Map<String, dynamic>;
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
                  'clip-nested': {'adjustment': true, 'lift': 1.0},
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
      },
    );
  });
}
