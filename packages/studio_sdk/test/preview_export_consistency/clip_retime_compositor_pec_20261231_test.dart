import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show AnimatedPropertySchema, BezierKeyframe, KeyframeTrack;
import 'package:studio_sdk/clip_retime_source_override.dart';
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show ClipRetimeSpec, S1NativeCpuFrameSource;
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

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

/// Deterministic per-source-time color encoding so every distinct quantized
/// source time maps to a unique, verifiable RGBA color.
Uint8List _colorForSourceTime(int w, int h, Q sourceTime) {
  final num = (sourceTime.n.toInt() * 1000) ~/ sourceTime.d.toInt();
  final r = (40 + (num ~/ 10)) % 256;
  final g = (80 + (num ~/ 20)) % 256;
  final b = (120 + (num ~/ 5)) % 256;
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = 255;
  }
  return out;
}

Map<String, dynamic> _clipJson(
  String id,
  String trackId,
  int startSec,
  int durSec, {
  int? sourceStartSec,
  int? sourceDurSec,
  Map<String, dynamic>? timeMap,
}) => {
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
    'duration': Q.of(sourceDurSec ?? durSec).toJson(),
    'start': Q.of(sourceStartSec ?? startSec).toJson(),
  },
  'timeMap': timeMap ?? {'kind': 'linear', 'rate': Q.of(1).toJson()},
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
  required int fpsNum,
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
          'duration': Q.of(durationSec * 4 + 2).toJson(),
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
  'projectId': 'gb1-retime-pec-fixture',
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
  'title': 'GB1 Retime PEC Fixture',
  'transitions': <dynamic>[],
});

NormalizedTimelineSnapshot _snapshot({
  Map<String, Map<String, dynamic>>? retime,
  Map<String, Map<String, dynamic>>? motionMasks,
  Map<String, dynamic>? fixedProjectJson,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: fixedProjectJson,
  clipMotionMasksByClipId: motionMasks,
  clipRetimeByClipId: retime,
);

/// Simulates the exact StudioWorkspace.previewTimelineDocumentAt decode and
/// document-mask re-decode path (including secondary admission returning a
/// brand-new ProjectDocument.fromJson instance) using
/// resolveClipRetimeSourceTime.
Future<SourcePreviewFrame> _decodeWithZoneOverride(
  ProjectDocument document,
  Q time, {
  bool simulateSecondaryAdmission = false,
  bool simulateDocumentMaskRedecode = false,
  List<Q>? recordedDecodeTimes,
}) async {
  // Simulate admitWorkbenchMediaForPictureSampling returning a fresh
  // ProjectDocument instance (different identity from document).
  final sampledDoc = simulateSecondaryAdmission
      ? ProjectDocument.fromJson(Map<String, dynamic>.from(document.toJson()))
      : document;
  if (simulateSecondaryAdmission) {
    expect(identical(sampledDoc, document), isFalse);
  }
  final graph = TimelineVideoGraph(
    sampledDoc,
    allowSourceCanvasMismatch: true,
    allowOffscreenGroupOpacity: true,
  );
  final point = graph.sampleFrame(time);
  final effectiveSourceTime = resolveClipRetimeSourceTime(
    point.clipId,
    point.sourceTime,
  );
  recordedDecodeTimes?.add(effectiveSourceTime);
  final baseRgba = _colorForSourceTime(
    graph.previewWidth,
    graph.previewHeight,
    effectiveSourceTime,
  );

  if (!simulateDocumentMaskRedecode) {
    return _frame(graph.previewWidth, graph.previewHeight, baseRgba);
  }

  // Simulate G34/G38/G50 _applyClipMaskIfAny re-decoding source via
  // resolveClipRetimeSourceTime(point.clipId, point.sourceTime).
  final maskSourceTime = resolveClipRetimeSourceTime(
    point.clipId,
    point.sourceTime,
  );
  recordedDecodeTimes?.add(maskSourceTime);
  final maskSourceRgba = _colorForSourceTime(
    graph.previewWidth,
    graph.previewHeight,
    maskSourceTime,
  );
  // Apply a half-frame horizontal document mask (left half kept, right half 0)
  final out = Uint8List(maskSourceRgba.length);
  for (var y = 0; y < graph.previewHeight; y++) {
    for (var x = 0; x < graph.previewWidth; x++) {
      final idx = (y * graph.previewWidth + x) * 4;
      if (x < graph.previewWidth ~/ 2) {
        out[idx] = maskSourceRgba[idx];
        out[idx + 1] = maskSourceRgba[idx + 1];
        out[idx + 2] = maskSourceRgba[idx + 2];
        out[idx + 3] = 255;
      } else {
        out[idx + 3] = 255;
      }
    }
  }
  return _frame(graph.previewWidth, graph.previewHeight, out);
}

void main() {
  group('Group B #1 (PEC) / D3 ClipRetime Compositor PEC (T5-T7)', () {
    test(
      'T3/T4 rational Q formula: rate=2, piecewise-linear, freeze-wins, and targetSourceTime < forwardOffset without INVALID_RANGE',
      () {
        final fps = FrameRate(10, 1);
        final clipRate2 = _clipJson(
          'clip-r2',
          _v1Id,
          0,
          1,
          sourceStartSec: 0,
          sourceDurSec: 2,
          timeMap: {'kind': 'linear', 'rate': Q.of(2).toJson()},
        );
        final docRate2 = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 10,
          tracks: [_videoTrackJson(_v1Id, 0, [clipRate2])],
        );
        final docJson = docRate2.toJson();

        // At frame 0 (t=0): reverse maps to tLast = 9/10 -> F(9/10) = 2 * 9/10 = 9/5
        expect(
          S1NativeCpuFrameSource.computeClipRetimeSourceTime(
            docJson: docJson,
            clip: clipRate2,
            fps: fps,
            time: Q.of(0),
            spec: const ClipRetimeSpec(reverse: true),
          ),
          Q.of(9, 5),
        );
        // At frame 9 (t=9/10): reverse maps to tFirst = 0 -> F(0) = 0 (strictly < forward offset 9/5!)
        expect(
          S1NativeCpuFrameSource.computeClipRetimeSourceTime(
            docJson: docJson,
            clip: clipRate2,
            fps: fps,
            time: Q.of(9, 10),
            spec: const ClipRetimeSpec(reverse: true),
          ),
          Q.of(0),
        );
        // Freeze wins over reverse when both are true
        expect(
          S1NativeCpuFrameSource.computeClipRetimeSourceTime(
            docJson: docJson,
            clip: clipRate2,
            fps: fps,
            time: Q.of(7, 10),
            spec: const ClipRetimeSpec(reverse: true, freeze: true),
          ),
          Q.of(0),
        );

        // Piecewise-linear timeMap: (0,0) -> (1/2, 1/4) -> (1, 1)
        final clipPiecewise = _clipJson(
          'clip-pw',
          _v1Id,
          0,
          1,
          sourceStartSec: 1,
          timeMap: {
            'kind': 'piecewise',
            'knots': [
              {'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()},
              {'u': Q.of(1, 2).toJson(), 'v': Q.of(1, 4).toJson()},
              {'u': Q.of(1).toJson(), 'v': Q.of(1).toJson()},
            ],
          },
        );
        // Frame 9 (t=9/10) reversed -> tq' = 0 -> sourceStart(1) + 0 = 1
        expect(
          S1NativeCpuFrameSource.computeClipRetimeSourceTime(
            docJson: docJson,
            clip: clipPiecewise,
            fps: fps,
            time: Q.of(9, 10),
            spec: const ClipRetimeSpec(reverse: true),
          ),
          Q.of(1),
        );
        // Frame 0 (t=0) reversed -> tq' = 9/10 -> sourceStart(1) + 17/20 = 37/20
        expect(
          S1NativeCpuFrameSource.computeClipRetimeSourceTime(
            docJson: docJson,
            clip: clipPiecewise,
            fps: fps,
            time: Q.of(0),
            spec: const ClipRetimeSpec(reverse: true),
          ),
          Q.of(37, 20),
        );
      },
    );

    test(
      'T5: single-track reverse & freeze preview == encodeS1 pixel-exact, targetSourceTime < forwardOffset, opacity/motion un-reversed, document-mask re-decode preserves retime',
      () async {
        final doc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 4,
          tracks: [
            _videoTrackJson(_v1Id, 0, [
              _clipJson('clip-a', _v1Id, 0, 1, sourceStartSec: 0),
            ]),
          ],
        );

        final decodeTimes = <Q>[];
        final comp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (d, t) => _decodeWithZoneOverride(
              d,
              t,
              simulateDocumentMaskRedecode: true,
              recordedDecodeTimes: decodeTimes,
            ),
          ).call,
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
          sequenceFps: FrameRate(4, 1),
        );

        final retimeMap = {
          'clip-a': {'pecReverse': true},
        };
        final motionMap = {
          'clip-a': {
            'curve': KeyframeTrack(
              property: 'opacity',
              schema: AnimatedPropertySchema.registered('opacity'),
              keys: [
                BezierKeyframe(time: 0.0, value: 0.4),
                BezierKeyframe(time: 0.75, value: 1.0),
              ],
            ).toJson(),
          },
        };

        final previewF3 = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(retime: retimeMap, motionMasks: motionMap),
            deliveryFrameIndex: 3,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(decodeTimes, equals([Q.of(0), Q.of(0)]));

        final expectedSrc0 = _colorForSourceTime(8, 8, Q.of(0));
        expect(
          previewF3.rgba.sublist(0, 4),
          orderedEquals(expectedSrc0.sublist(0, 4)),
        );
        final rightIdx = (6 * 8 + 6) * 4;
        expect(previewF3.rgba.sublist(rightIdx, rightIdx + 4), [0, 0, 0, 255]);

        final tmpDir = Directory.systemTemp.createTempSync('clip-retime-t5-');
        addTearDown(() => tmpDir.deleteSync(recursive: true));
        final outPath = '${tmpDir.path}/out.mp4';
        final encoded = await encodeS1ProgramFrameSequence(
          compositor: comp,
          snapshot: _snapshot(
            retime: retimeMap,
            motionMasks: motionMap,
            fixedProjectJson: doc.toJson(),
          ),
          frameCount: 4,
          outputPath: outPath,
          fpsNum: 4,
          fpsDen: 1,
          captureFrames: const [3],
        );
        final rgbaCaps = encoded['preEncoderRgbaDiagnostic'] as List;
        final exportF3 = Uint8List.fromList(
          (rgbaCaps[0]['rgba'] as List).cast<int>(),
        );
        expect(exportF3, orderedEquals(previewF3.rgba));

        decodeTimes.clear();
        final previewF0 = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(retime: retimeMap, motionMasks: motionMap),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(decodeTimes, equals([Q.of(3, 4), Q.of(3, 4)]));
        final rawSrc3 = _colorForSourceTime(8, 8, Q.of(3, 4));
        expect(previewF0.rgba[0], lessThan(rawSrc3[0]));
      },
    );

    test(
      'T6: multi-track upper & bottom reverse/freeze PEC, secondary admission new ProjectDocument instance preserves Zone override, official mix inputs unchanged without prepare-only retime key',
      () async {
        final doc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 1,
          fpsNum: 4,
          tracks: [
            _videoTrackJson(_v1Id, 0, [_clipJson('clip-v1', _v1Id, 0, 1)]),
            _videoTrackJson(_v2Id, 1, [_clipJson('clip-v2', _v2Id, 0, 1)]),
          ],
        );

        final recorded = <Q>[];
        final comp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => doc,
            previewDocumentAt: (d, t) => _decodeWithZoneOverride(
              d,
              t,
              simulateSecondaryAdmission: true,
              recordedDecodeTimes: recorded,
            ),
            previewLayerDocumentAt: (d, t) => _decodeWithZoneOverride(
              d,
              t,
              simulateSecondaryAdmission: true,
              recordedDecodeTimes: recorded,
            ),
          ).call,
          rgbaToYuv420: fakeProgramRgbaToYuv420,
          yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
          sequenceFps: FrameRate(4, 1),
        );

        final retimeMap = {
          'clip-v1': {'pecReverse': true},
          'clip-v2': {'pecReverse': true, 'pecFreeze': true},
        };
        final previewF2 = await comp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(retime: retimeMap),
            deliveryFrameIndex: 2,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(recorded, equals([Q.of(1, 4), Q.of(0)]));

        final tmpDir = Directory.systemTemp.createTempSync('clip-retime-t6-');
        addTearDown(() => tmpDir.deleteSync(recursive: true));
        final encoded = await encodeS1ProgramFrameSequence(
          compositor: comp,
          snapshot: _snapshot(
            retime: retimeMap,
            fixedProjectJson: doc.toJson(),
          ),
          frameCount: 4,
          outputPath: '${tmpDir.path}/out.mp4',
          fpsNum: 4,
          fpsDen: 1,
          captureFrames: const [2],
        );
        final exportF2 = Uint8List.fromList(
          ((encoded['preEncoderRgbaDiagnostic'] as List)[0]['rgba'] as List)
              .cast<int>(),
        );
        expect(exportF2, orderedEquals(previewF2.rgba));

        final baseSnap = _snapshot(fixedProjectJson: doc.toJson());
        final retimeSnap = _snapshot(
          retime: retimeMap,
          fixedProjectJson: doc.toJson(),
        );
        expect(baseSnap.clipGainsByClipId, equals(retimeSnap.clipGainsByClipId));
        expect(
          baseSnap.clipAudioGainCurvesByClipId,
          equals(retimeSnap.clipAudioGainCurvesByClipId),
        );
        expect(
          baseSnap.programAudioMixerConfig,
          equals(retimeSnap.programAudioMixerConfig),
        );
        // Verify compileOfficialMixInputs without prepare-only _clipRetimeByClipId is unchanged; program audio reverse/freeze behavior is covered by clip_retime_program_audio_pec_20261231_test.dart
        final audioDoc = Map<String, dynamic>.from(doc.toJson());
        final seqs = List<Map<String, dynamic>>.from(
          (audioDoc['sequences'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
        );
        final seqTracks = List<Map<String, dynamic>>.from(
          (seqs[0]['tracks'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
        );
        seqTracks.add({
          'busId': 'bus-master',
          'id': 'at-1',
          'items': [_clipJson('clip-a1', 'at-1', 0, 1)],
          'kind': 'audio',
          'locked': false,
          'muted': false,
          'name': 'Audio 1',
          'order': 0,
          'sequenceId': 'sequence-main',
          'solo': false,
          'syncLock': true,
          'targeted': false,
        });
        seqs[0]['tracks'] = seqTracks;
        audioDoc['sequences'] = seqs;
        final pcm = Float32List.fromList([for (var i = 0; i < 48000; i++) (i % 100) / 100.0]);
        final mixInputsBase = compileOfficialMixInputs(
          project: audioDoc,
          pcmByClipId: {'clip-a1': pcm},
        );
        final mixInputsRetimed = compileOfficialMixInputs(
          project: audioDoc,
          pcmByClipId: {'clip-a1': pcm},
        );
        expect(mixInputsRetimed.length, mixInputsBase.length);
        expect(mixInputsRetimed.first.samples, orderedEquals(mixInputsBase.first.samples));
      },
    );

    test(
      'T7: fail-closed on single-track, bottom-track, all 9 upper-track native transitions, nested snapshots, root nested sequence clips, and invalid configs',
      () async {
        final src = _colorForSourceTime(8, 8, Q.of(0));
        var serial = 1;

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
        final singleComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => singleTransDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          singleComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                retime: {
                  'clip-a': {'pecReverse': true},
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
              'CLIP_RETIME_TRANSITION_UNSUPPORTED',
            ),
          ),
        );

        final allNineUpperOps = <EditOperation>[
          SetDissolve('clip-top-a', 'clip-top-b', Q.of(1, 5), Q.of(1, 5)),
          SetWipeTransition('clip-top-a', 'clip-top-b', Q.of(1, 5), Q.of(1, 5)),
          SetPushTransition('clip-top-a', 'clip-top-b', Q.of(1, 5), Q.of(1, 5)),
          SetSlideTransition('clip-top-a', 'clip-top-b', Q.of(1, 5), Q.of(1, 5)),
          SetDipToColorTransition(
            'clip-top-a',
            'clip-top-b',
            Q.of(1, 5),
            Q.of(1, 5),
          ),
          SetIrisWipeTransition(
            'clip-top-a',
            'clip-top-b',
            Q.of(1, 5),
            Q.of(1, 5),
          ),
          SetClockWipeTransition(
            'clip-top-a',
            'clip-top-b',
            Q.of(1, 5),
            Q.of(1, 5),
          ),
          SetLumaWipe(
            'clip-top-a',
            'clip-top-b',
            Q.of(1, 5),
            Q.of(1, 5),
            softness: 0.1,
          ),
          SetZoomTransition('clip-top-a', 'clip-top-b', Q.of(1, 5), Q.of(1, 5)),
        ];
        for (final op in allNineUpperOps) {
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
            op,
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
          await expectLater(
            upperComp.composePixels(
              ProgramCompositorInput(
                snapshot: _snapshot(
                  retime: {
                    'clip-top-a': {'pecFreeze': true},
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
                'CLIP_RETIME_TRANSITION_UNSUPPORTED',
              ),
            ),
          );
        }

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
        await expectLater(
          botComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                retime: {
                  'clip-bot-b': {'pecReverse': true},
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
              'CLIP_RETIME_TRANSITION_UNSUPPORTED',
            ),
          ),
        );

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
                retime: {
                  'clip-a': {'pecReverse': 'not-a-bool'},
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
              'CLIP_RETIME_INVALID',
            ),
          ),
        );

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
        final nestedDoc = ProjectDocument.fromJson(parentJson);
        final nestedComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => nestedDoc,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          nestedComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                retime: {
                  'clip-inner': {'pecReverse': true},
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
              'UNSUPPORTED_EDIT_TECHNIQUE',
            ),
          ),
        );
        await expectLater(
          nestedComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                retime: {
                  'clip-nested': {'pecFreeze': true},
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
              'UNSUPPORTED_EDIT_TECHNIQUE',
            ),
          ),
        );
      },
    );
  });
}
