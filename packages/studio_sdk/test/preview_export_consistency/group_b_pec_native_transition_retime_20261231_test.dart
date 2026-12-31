import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/clip_retime_source_override.dart';
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show S1NativeCpuFrameSource;
import 'package:test/test.dart';

import '../support/fake_program_yuv420.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _maskHash =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
const _v1Id = '01950000-0000-7000-8000-000000000103';
const _v2Id = '01950000-0000-7000-8000-000000000104';

Map<String, dynamic> _q(int n, [int d = 1]) => {'n': '$n', 'd': d};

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

/// Deterministic color uniquely encoding clip tag and quantized source frame index.
Uint8List _colorForSourceTime(
  int w,
  int h,
  Q sourceTime, {
  required int fpsNum,
  int channelBias = 0,
}) {
  final frameIdx = (sourceTime.n.toInt() * fpsNum) ~/ sourceTime.d.toInt();
  final r = (20 + frameIdx * 7 + channelBias * 40).clamp(0, 255).toInt();
  final g = (40 + frameIdx * 5 + channelBias * 20).clamp(0, 255).toInt();
  final b = (60 + frameIdx * 3 + channelBias * 10).clamp(0, 255).toInt();
  return _solidRgba(w, h, r, g, b, 255);
}

Map<String, dynamic> _clipJson(
  String id,
  String trackId,
  int startSec,
  int durSec, {
  int? sourceStartSec,
  List<String> effectIds = const [],
}) => {
  'candidateId': null,
  'effectIds': effectIds,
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
    'start': Q.of(sourceStartSec ?? startSec).toJson(),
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
  required int fpsNum,
  required List<Map<String, dynamic>> tracks,
  int assetDurationSec = 10,
  List<num> backgroundRgba = const [0, 0, 0, 1],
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
          'duration': Q.of(assetDurationSec).toJson(),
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
    if (effects.isNotEmpty)
      {
        'bytes': '64',
        'hash': _maskHash,
        'mime': 'image/png',
        'packagePath':
            'originals/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        'role': 'mask',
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
  'projectId': 'gb1-tr-retime-pec-fixture',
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
  'title': 'GB1 Native Transition Retime PEC Fixture',
  'transitions': <dynamic>[],
});

NormalizedTimelineSnapshot _snapshot({
  Map<String, Map<String, dynamic>>? retimes,
  Map<String, Map<String, dynamic>>? grades,
  Map<String, Map<String, dynamic>>? motionMasks,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, dynamic>? fixedProjectJson,
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: const [],
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  clipRetimeByClipId: retimes,
  clipColorGradesByClipId: grades,
  clipMotionMasksByClipId: motionMasks,
  clipAdjustmentLayersByClipId: adjustments,
  fixedProjectJson: fixedProjectJson,
);

List<EditOperation> _allNineTransitionOps(String left, String right) => [
  SetDissolve(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetWipeTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetPushTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetSlideTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetDipToColorTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetIrisWipeTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetClockWipeTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetLumaWipe(left, right, Q.of(1, 5), Q.of(1, 5), softness: 0.1),
  SetZoomTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
];

List<EditOperation> _sixInPlaceTransitionOps(String left, String right) => [
  SetDissolve(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetWipeTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetDipToColorTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetIrisWipeTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetClockWipeTransition(left, right, Q.of(1, 5), Q.of(1, 5)),
  SetLumaWipe(left, right, Q.of(1, 5), Q.of(1, 5), softness: 0.1),
];

/// Samples a single-track or isolated-leg document while honoring Zone retime overrides
/// and strictly asserting bounds [0, maxDuration).
SourcePreviewFrame _retimeAwareSample(
  ProjectDocument doc,
  Q time, {
  required int width,
  required int height,
  required int fpsNum,
  required Q maxSourceDuration,
  List<({String clipId, Q sourceTime})>? log,
  Map<String, int> biasByClipId = const {},
}) {
  final graph = TimelineVideoGraph(
    doc,
    allowSourceCanvasMismatch: true,
    allowOffscreenGroupOpacity: true,
  );
  final pt = graph.sampleFrame(time);
  final effectiveSourceTime = resolveClipRetimeSourceTime(
    pt.clipId,
    pt.sourceTime,
  );
  if (effectiveSourceTime < Q.of(0)) {
    throw StateError(
      'Negative source time $effectiveSourceTime for ${pt.clipId} at $time',
    );
  }
  if (effectiveSourceTime >= maxSourceDuration) {
    throw StateError(
      'EOF overshoot $effectiveSourceTime >= $maxSourceDuration for ${pt.clipId} at $time',
    );
  }
  log?.add((clipId: pt.clipId, sourceTime: effectiveSourceTime));
  return _frame(
    width,
    height,
    _colorForSourceTime(
      width,
      height,
      effectiveSourceTime,
      fpsNum: fpsNum,
      channelBias: biasByClipId[pt.clipId] ?? 0,
    ),
  );
}

// ---------- Program audio helpers for T5 ----------

Float32List _rampStereo(int frames, {double start = 0.1, double end = 0.9}) {
  final out = Float32List(frames * 2);
  for (var i = 0; i < frames; i++) {
    final t = frames <= 1 ? 0.0 : i / (frames - 1);
    final v = start + (end - start) * t;
    out[i * 2] = v;
    out[i * 2 + 1] = -v * 0.5;
  }
  return out;
}

Map<String, dynamic> _audioClip({
  required String id,
  required String trackId,
  required String assetId,
  int startNum = 0,
  int startDen = 1,
  int durNum = 1,
  int durDen = 10,
  int rateNum = 1,
  int rateDen = 1,
  Map<String, dynamic>? timeMap,
  List<String> effectIds = const [],
}) => {
  'id': id,
  'trackId': trackId,
  'enabled': true,
  'muted': false,
  'effectIds': effectIds,
  'source': {'kind': 'asset', 'id': assetId, 'version': '1'},
  'timeMap': timeMap ?? {'kind': 'linear', 'rate': _q(rateNum, rateDen)},
  'timelineRange': {
    'start': Q.of(startNum, startDen).toJson(),
    'duration': Q.of(durNum, durDen).toJson(),
  },
  'sourceRange': {
    'start': Q.of(0).toJson(),
    'duration': Q.of(durNum * rateNum, durDen * rateDen).toJson(),
  },
};

Map<String, dynamic> _audioProjectDoc({
  required List<Map<String, dynamic>> sequences,
  List<Map<String, dynamic>> transitions = const [],
  List<Map<String, dynamic>> effects = const [],
  List<Map<String, dynamic>> linkGroups = const [],
}) => {
  'id': 'proj-audio-tr-retime',
  'schemaVersion': '1.0',
  'rootSequenceId': sequences.first['id'],
  'audioBuses': const [
    {
      'id': 'bus-master',
      'name': 'Master',
      'gainDb': 0.0,
      'pan': 0.0,
      'muted': false,
      'solo': false,
      'outputBusId': null,
    },
  ],
  'assets': const [],
  'sequences': sequences,
  'transitions': transitions,
  'effects': effects,
  'linkGroups': linkGroups,
  'metadata': <String, dynamic>{},
};

void main() {
  group('Group B #1 PEC: Native transition video & program audio retime (R1)', () {
    test(
      'T1: single-track all 9 transitions x reverse/freeze + handle clamp (s0==0 left & EOF right) + boundary 0-LSB & non-black padAlpha',
      () async {
        var serial = 1;
        // Asset duration = 2s (20 frames at 10 fps).
        // clip-a: timeline [0, 1), source [0, 1) -> s0_A == 0 (tests negative source time prevention in after-handle!)
        // clip-b: timeline [1, 2), source [1, 2) -> s0_B + D_B == 2s == assetDuration (tests EOF prevention in before-handle!)
        final baseSingleDoc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 2,
          fpsNum: 10,
          assetDurationSec: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [
              _clipJson('clip-a', _v1Id, 0, 1, sourceStartSec: 0),
              _clipJson('clip-b', _v1Id, 1, 1, sourceStartSec: 1),
            ]),
          ],
        );

        // 1a. Verify handle clamp values on Dissolve at f=8 (before-handle), f=10 (cut), f=11 (after-handle)
        final dissolveDoc = applyEdit(
          baseSingleDoc,
          SetDissolve('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
          newId: () => 'tr-${serial++}',
          nextVersion: (_) => '${++serial}',
        );
        final log = <({String clipId, Q sourceTime})>[];
        final dissolveComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => dissolveDoc,
            previewDocumentAt: (d, t) async => _retimeAwareSample(
              d,
              t,
              width: 8,
              height: 8,
              fpsNum: 10,
              maxSourceDuration: Q.of(2),
              log: log,
            ),
            previewIsolatedTransitionLegAt: (d, t) async => _retimeAwareSample(
              d,
              t,
              width: 8,
              height: 8,
              fpsNum: 10,
              maxSourceDuration: Q.of(2),
              log: log,
            ),
          ).call,
        );

        // Both legs reversed:
        // clip-a: tFirst=0, tLast=9/10, s0=0
        //   f=8 (t=8/10): reversed -> 0 + 9/10 - 8/10 = 1/10
        //   f=11 (t=11/10 > tLast): clamped to tLast -> reversed -> 0 + 9/10 - 9/10 = 0 (F(tFirst) == s0, NO negative!)
        // clip-b: tFirst=1, tLast=19/10, s0=1
        //   f=8 (t=8/10 < tFirst): clamped to tFirst -> reversed -> 1 + (1 + 19/10 - 1 - 1) = 19/10 (F(tLast), NO EOF!)
        //   f=11 (t=11/10): reversed -> 1 + (1 + 19/10 - 11/10 - 1) = 18/10
        final bothRevSnap = _snapshot(
          retimes: const {
            'clip-a': {'pecReverse': true},
            'clip-b': {'pecReverse': true},
          },
        );
        log.clear();
        await dissolveComp.composePixels(
          ProgramCompositorInput(
            snapshot: bothRevSnap,
            deliveryFrameIndex: 8,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(log, equals([
          (clipId: 'clip-a', sourceTime: Q.of(1, 10)),
          (clipId: 'clip-b', sourceTime: Q.of(19, 10)),
        ]));

        log.clear();
        await dissolveComp.composePixels(
          ProgramCompositorInput(
            snapshot: bothRevSnap,
            deliveryFrameIndex: 11,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(log, equals([
          (clipId: 'clip-a', sourceTime: Q.of(0)),
          (clipId: 'clip-b', sourceTime: Q.of(18, 10)),
        ]));

        // Freeze takes precedence over reverse (both true -> locks to F(tFirst))
        log.clear();
        await dissolveComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(
              retimes: const {
                'clip-a': {'pecReverse': true, 'pecFreeze': true},
                'clip-b': {'pecFreeze': true},
              },
            ),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(log, equals([
          (clipId: 'clip-a', sourceTime: Q.of(0)),
          (clipId: 'clip-b', sourceTime: Q.of(1)),
        ]));

        // 1b. Full-frame opaque coverage boundary 0-LSB continuity:
        // At f=7 (just before transition) and f=12 (just after transition), matches non-transition baseSingleDoc.
        final nonTrComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => baseSingleDoc,
            previewDocumentAt: (d, t) async => _retimeAwareSample(
              d,
              t,
              width: 8,
              height: 8,
              fpsNum: 10,
              maxSourceDuration: Q.of(2),
            ),
          ).call,
        );
        for (final f in [7, 12]) {
          final trPx = await dissolveComp.composePixels(
            ProgramCompositorInput(
              snapshot: bothRevSnap,
              deliveryFrameIndex: f,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          final refPx = await nonTrComp.composePixels(
            ProgramCompositorInput(
              snapshot: bothRevSnap,
              deliveryFrameIndex: f,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          expect(trPx.rgba, orderedEquals(refPx.rgba));
        }

        // 1c. All 9 native transition types succeed with left/right/both reverse & freeze
        for (final op in _allNineTransitionOps('clip-a', 'clip-b')) {
          final doc = applyEdit(
            baseSingleDoc,
            op,
            newId: () => 'tr-${serial++}',
            nextVersion: (_) => '${++serial}',
          );
          final comp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
              ),
              previewIsolatedTransitionLegAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
              ),
            ).call,
          );
          for (final retimeMap in [
            const {'clip-a': {'pecReverse': true}},
            const {'clip-b': {'pecFreeze': true}},
            const {
              'clip-a': {'pecReverse': true},
              'clip-b': {'pecReverse': true},
            },
          ]) {
            final out = await comp.composePixels(
              ProgramCompositorInput(
                snapshot: _snapshot(retimes: retimeMap),
                deliveryFrameIndex: 10,
                limiterChoice: const ProgramLimiterChoice(enabled: false),
              ),
            );
            expect(out.rgba.length, 8 * 8 * 4);
          }
        }

        // 1d. Non-black background letterbox retains existing padAlpha: 255 black-edge semantics
        final nonBlackDoc = applyEdit(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 10,
            assetDurationSec: 2,
            backgroundRgba: const [0.1, 0.2, 0.3, 1.0],
            tracks: [
              _videoTrackJson(_v1Id, 0, [
                _clipJson('clip-a', _v1Id, 0, 1, sourceStartSec: 0),
                _clipJson('clip-b', _v1Id, 1, 1, sourceStartSec: 1),
              ]),
            ],
          ),
          SetDissolve('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
          newId: () => 'tr-${serial++}',
          nextVersion: (_) => '${++serial}',
        );
        final letterboxComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => nonBlackDoc,
            previewDocumentAt: (d, t) async => _retimeAwareSample(
              d,
              t,
              width: 8,
              height: 4,
              fpsNum: 10,
              maxSourceDuration: Q.of(2),
            ),
            previewIsolatedTransitionLegAt: (d, t) async => _retimeAwareSample(
              d,
              t,
              width: 8,
              height: 4,
              fpsNum: 10,
              maxSourceDuration: Q.of(2),
            ),
          ).call,
        );
        final lbOut = await letterboxComp.composePixels(
          ProgramCompositorInput(
            snapshot: _snapshot(retimes: const {'clip-a': {'pecReverse': true}}),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        // Top-left corner (0,0) is in letterbox region -> black (0,0,0,255) due to padAlpha: 255
        expect(lbOut.rgba.sublist(0, 4), equals([0, 0, 0, 255]));
      },
    );

    test(
      'T2: bottom-track all 9 transitions x reverse/freeze + stacking (colorGrade, motionMask, adjustmentLayer, document mask)',
      () async {
        var serial = 1;
        final docMaskEffect = <String, dynamic>{
          'id': 'fx-doc-mask',
          'version': '1',
          'owner': {'kind': 'clip', 'id': 'clip-bot-a'},
          'type': 'mask',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {
            'blobHash': _maskHash,
            'transform': [1, 0, 0, 1, 0, 0],
            'invert': false,
          },
          'keyframes': <dynamic>[],
          'extensions': <String, dynamic>{},
        };
        final baseDualDoc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 2,
          fpsNum: 10,
          assetDurationSec: 2,
          effects: [docMaskEffect],
          tracks: [
            _videoTrackJson(_v1Id, 0, [
              _clipJson(
                'clip-bot-a',
                _v1Id,
                0,
                1,
                sourceStartSec: 0,
                effectIds: const ['fx-doc-mask'],
              ),
              _clipJson('clip-bot-b', _v1Id, 1, 1, sourceStartSec: 1),
            ]),
            _videoTrackJson(_v2Id, 1, [
              _clipJson('clip-top', _v2Id, 0, 2, sourceStartSec: 0),
            ]),
          ],
        );

        for (final op in _allNineTransitionOps('clip-bot-a', 'clip-bot-b')) {
          final doc = applyEdit(
            baseDualDoc,
            op,
            newId: () => 'tr-${serial++}',
            nextVersion: (_) => '${++serial}',
          );
          final comp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
              ),
              previewLayerDocumentAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
                biasByClipId: const {'clip-top': 2},
              ),
            ).call,
          );
          final out = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                retimes: const {
                  'clip-bot-a': {'pecReverse': true},
                  'clip-bot-b': {'pecFreeze': true},
                },
                grades: const {
                  'clip-bot-a': {'exposure': 0.4},
                },
                motionMasks: const {
                  'clip-top': {'opacity': 0.5},
                },
                adjustments: const {
                  'clip-bot-b': {'adjustment': true, 'lift': 0.2},
                },
              ),
              deliveryFrameIndex: 10,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          expect(out.rgba.length, 8 * 8 * 4);
        }
      },
    );

    test(
      'T3: upper-track all 9 regular transitions + 6 in-place mixed adjustment+retime transitions (belowRgba stationary)',
      () async {
        var serial = 1;
        final baseUpperDoc = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 2,
          fpsNum: 10,
          assetDurationSec: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [
              _clipJson('clip-bot', _v1Id, 0, 2, sourceStartSec: 0),
            ]),
            _videoTrackJson(_v2Id, 1, [
              _clipJson('clip-up-a', _v2Id, 0, 1, sourceStartSec: 0),
              _clipJson('clip-up-b', _v2Id, 1, 1, sourceStartSec: 1),
            ]),
          ],
        );

        // 3a. Upper regular all 9 transitions with reverse/freeze
        for (final op in _allNineTransitionOps('clip-up-a', 'clip-up-b')) {
          final doc = applyEdit(
            baseUpperDoc,
            op,
            newId: () => 'tr-${serial++}',
            nextVersion: (_) => '${++serial}',
          );
          final log = <({String clipId, Q sourceTime})>[];
          final comp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
                log: log,
              ),
              previewLayerDocumentAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
                log: log,
                biasByClipId: const {'clip-up-a': 1, 'clip-up-b': 2},
              ),
            ).call,
          );
          final out = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                retimes: const {
                  'clip-up-a': {'pecReverse': true},
                  'clip-up-b': {'pecFreeze': true},
                },
              ),
              deliveryFrameIndex: 10,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          expect(out.rgba.length, 8 * 8 * 4);
          // clip-up-a reversed at f=10 (after-handle) clamps to 0; clip-up-b frozen locks to 1
          expect(
            log.any((e) => e.clipId == 'clip-up-a' && e.sourceTime == Q.of(0)),
            isTrue,
          );
          expect(
            log.any((e) => e.clipId == 'clip-up-b' && e.sourceTime == Q.of(1)),
            isTrue,
          );
        }

        // 3b. Upper mixed (left=adjustment layer, right=reversed regular video leg) across 6 in-place transitions
        for (final op in _sixInPlaceTransitionOps('clip-up-a', 'clip-up-b')) {
          final doc = applyEdit(
            baseUpperDoc,
            op,
            newId: () => 'tr-${serial++}',
            nextVersion: (_) => '${++serial}',
          );
          final log = <({String clipId, Q sourceTime})>[];
          final comp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => doc,
              previewDocumentAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
                log: log,
              ),
              previewLayerDocumentAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
                log: log,
                biasByClipId: const {'clip-up-b': 2},
              ),
            ).call,
          );
          final out = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                adjustments: const {
                  'clip-up-a': {'adjustment': true, 'lift': 0.4},
                },
                retimes: const {
                  'clip-up-b': {'pecReverse': true},
                },
              ),
              deliveryFrameIndex: 8,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );
          expect(out.rgba.length, 8 * 8 * 4);
          // clip-up-b reversed at f=8 (before-handle) must clamp to F(tLast) = 19/10
          expect(
            log.any(
              (e) => e.clipId == 'clip-up-b' && e.sourceTime == Q.of(19, 10),
            ),
            isTrue,
          );
        }
      },
    );

    test(
      'T4: Preview == Export 0-LSB identical across single, bottom, upper-regular, and upper-mixed retime transitions',
      () async {
        var serial = 1;
        final topologies = <
          ({
            String name,
            ProjectDocument doc,
            Map<String, Map<String, dynamic>> retimes,
            Map<String, Map<String, dynamic>>? adjustments,
          })
        >[
          (
            name: 'single-reverse',
            doc: applyEdit(
              _buildDoc(
                canvasWidth: 8,
                canvasHeight: 8,
                durationSec: 2,
                fpsNum: 10,
                assetDurationSec: 2,
                tracks: [
                  _videoTrackJson(_v1Id, 0, [
                    _clipJson('clip-a', _v1Id, 0, 1, sourceStartSec: 0),
                    _clipJson('clip-b', _v1Id, 1, 1, sourceStartSec: 1),
                  ]),
                ],
              ),
              SetDissolve('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
              newId: () => 'tr-${serial++}',
              nextVersion: (_) => '${++serial}',
            ),
            retimes: const {
              'clip-a': {'pecReverse': true},
              'clip-b': {'pecReverse': true},
            },
            adjustments: null,
          ),
          (
            name: 'bottom-freeze-reverse',
            doc: applyEdit(
              _buildDoc(
                canvasWidth: 8,
                canvasHeight: 8,
                durationSec: 2,
                fpsNum: 10,
                assetDurationSec: 2,
                tracks: [
                  _videoTrackJson(_v1Id, 0, [
                    _clipJson('clip-a', _v1Id, 0, 1, sourceStartSec: 0),
                    _clipJson('clip-b', _v1Id, 1, 1, sourceStartSec: 1),
                  ]),
                  _videoTrackJson(_v2Id, 1, [
                    _clipJson('clip-top', _v2Id, 0, 2, sourceStartSec: 0),
                  ]),
                ],
              ),
              SetWipeTransition('clip-a', 'clip-b', Q.of(1, 5), Q.of(1, 5)),
              newId: () => 'tr-${serial++}',
              nextVersion: (_) => '${++serial}',
            ),
            retimes: const {
              'clip-a': {'pecFreeze': true},
              'clip-b': {'pecReverse': true},
            },
            adjustments: null,
          ),
          (
            name: 'upper-mixed-adj-reverse',
            doc: applyEdit(
              _buildDoc(
                canvasWidth: 8,
                canvasHeight: 8,
                durationSec: 2,
                fpsNum: 10,
                assetDurationSec: 2,
                tracks: [
                  _videoTrackJson(_v1Id, 0, [
                    _clipJson('clip-bot', _v1Id, 0, 2, sourceStartSec: 0),
                  ]),
                  _videoTrackJson(_v2Id, 1, [
                    _clipJson('clip-up-a', _v2Id, 0, 1, sourceStartSec: 0),
                    _clipJson('clip-up-b', _v2Id, 1, 1, sourceStartSec: 1),
                  ]),
                ],
              ),
              SetDissolve('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
              newId: () => 'tr-${serial++}',
              nextVersion: (_) => '${++serial}',
            ),
            retimes: const {
              'clip-up-b': {'pecReverse': true},
            },
            adjustments: const {
              'clip-up-a': {'adjustment': true, 'lift': 0.5},
            },
          ),
        ];

        final tmpDir = await Directory.systemTemp.createTemp('pec_tr_retime_t4_');
        addTearDown(() => tmpDir.delete(recursive: true));

        for (final topo in topologies) {
          final comp = S1ProgramCompositor(
            canvasWidth: 8,
            canvasHeight: 8,
            rgbaToYuv420: fakeProgramRgbaToYuv420,
            nativeFrameSource: S1NativeCpuFrameSource(
              liveDocument: () => topo.doc,
              previewDocumentAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
              ),
              previewLayerDocumentAt: (d, t) async => _retimeAwareSample(
                d,
                t,
                width: 8,
                height: 8,
                fpsNum: 10,
                maxSourceDuration: Q.of(2),
                biasByClipId: const {'clip-top': 1, 'clip-up-b': 2},
              ),
            ).call,
          );
          final previewPx = await comp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                retimes: topo.retimes,
                adjustments: topo.adjustments,
              ),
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
              'clipRetimeByClipId': topo.retimes,
              if (topo.adjustments != null)
                'clipAdjustmentLayersByClipId': topo.adjustments,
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
      'T5: program audio transition endpoints (transitions & effects, direct & linkGroups) admit reverse, freeze, and preservePitch (constant/piecewise/speedCurve)',
      () {
        const frames = 2400; // 0.05s at 48kHz
        final ramp = _rampStereo(frames);

        // 5a. transitions[] direct reverse + linkGroups inherited freeze (freeze wins over reverse)
        final docTr = _audioProjectDoc(
          sequences: [
            {
              'id': 'seq-root',
              'duration': _q(1, 10),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a', durNum: 1, durDen: 20),
                    _audioClip(id: 'clip-a2', trackId: 'A1', assetId: 'asset-a', startNum: 1, startDen: 20, durNum: 1, durDen: 20),
                  ],
                },
              ],
            },
          ],
          transitions: const [
            {'id': 'tr-1', 'enabled': true, 'leftClipId': 'clip-a1', 'rightClipId': 'clip-a2'},
          ],
          linkGroups: [
            {
              'id': 'lg-2',
              'anchorClipId': 'clip-v2',
              'members': [
                {'clipId': 'clip-v2', 'offset': _q(0)},
                {'clipId': 'clip-a2', 'offset': _q(0)},
              ],
              'syncPolicy': 'preserve',
            },
          ],
        );
        patchProductShellClipRetime(
          docTr,
          clipRetimeByClipId: const {
            'clip-a1': {'pecReverse': true},
            'clip-v2': {'pecReverse': true, 'pecFreeze': true},
          },
        );
        final planTr = planProductShellProgramAudioRetime(
          projectDocument: docTr,
          includeEmbeddedAudioInProgramAudio: false,
        );
        final pA1 = planTr.singleWhere((p) => p.contribution.leafClipId == 'clip-a1');
        final pA2 = planTr.singleWhere((p) => p.contribution.leafClipId == 'clip-a2');
        expect(pA1.pecAudioRetime, 'reverse');
        expect(pA2.pecAudioRetime, 'silence');

        // Verify deterministic audio_pipeline PCM output (reversed frames for clip-a1, exact 0.0 for clip-a2)
        final revPcm = applyPecAudioRetimeStereoPcm(
          Float32List.fromList(ramp),
          destFrames: frames,
          mode: pA1.pecAudioRetime,
        );
        expect(revPcm[0], closeTo(ramp[(frames - 1) * 2], 1e-6));
        expect(revPcm[(frames - 1) * 2], closeTo(ramp[0], 1e-6));

        final silPcm = applyPecAudioRetimeStereoPcm(
          Float32List.fromList(ramp),
          destFrames: frames,
          mode: pA2.pecAudioRetime,
        );
        expect(silPcm.every((s) => s == 0.0), isTrue);

        // 5b. effects[] transition with constant-rate, piecewise timeMap, and studio.fx/speedCurve preservePitch
        final docPreserve = _audioProjectDoc(
          sequences: [
            {
              'id': 'seq-root',
              'duration': _q(3, 10),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(id: 'clip-const', trackId: 'A1', assetId: 'asset-a', rateNum: 2),
                    _audioClip(
                      id: 'clip-pw',
                      trackId: 'A1',
                      assetId: 'asset-a',
                      startNum: 1,
                      startDen: 10,
                      timeMap: {
                        'kind': 'piecewise',
                        'interpolation': 'linear',
                        'knots': [
                          {'u': _q(0), 'v': _q(0)},
                          {'u': _q(1, 20), 'v': _q(1, 40)},
                          {'u': _q(1, 10), 'v': _q(1, 10)},
                        ],
                      },
                    ),
                    _audioClip(
                      id: 'clip-sc',
                      trackId: 'A1',
                      assetId: 'asset-a',
                      startNum: 2,
                      startDen: 10,
                      effectIds: const ['fx-sc'],
                    ),
                  ],
                },
              ],
            },
          ],
          effects: [
            {
              'id': 'fx-tr',
              'kind': 'lumaWipe',
              'enabled': true,
              'parameters': {'leftClipId': 'clip-const', 'rightClipId': 'clip-pw'},
            },
            {
              'id': 'fx-sc',
              'kind': 'studio.fx/speedCurve',
              'enabled': true,
              'owner': {'kind': 'clip', 'id': 'clip-sc'},
              'parameters': {
                'points': [
                  {'u': 0.0, 'speed': 1.0},
                  {'u': 0.5, 'speed': 2.0},
                  {'u': 1.0, 'speed': 1.0},
                ],
              },
            },
          ],
          transitions: const [
            {'id': 'tr-sc', 'enabled': true, 'leftClipId': 'clip-pw', 'rightClipId': 'clip-sc'},
          ],
        );
        patchProductShellClipRetime(
          docPreserve,
          clipRetimeByClipId: const {
            'clip-const': {'preservePitch': true},
            'clip-pw': {'preservePitch': true},
            'clip-sc': {'preservePitch': true},
          },
        );
        final planPreserve = planProductShellProgramAudioRetime(
          projectDocument: docPreserve,
          includeEmbeddedAudioInProgramAudio: false,
        );
        for (final id in ['clip-const', 'clip-pw', 'clip-sc']) {
          expect(
            planPreserve.singleWhere((p) => p.contribution.leafClipId == id).pecPreservePitch,
            isTrue,
          );
        }
      },
    );

    test(
      'T6: Fail-Closed guard matrix (non-short-circuit right-leg CLIP_RETIME_INVALID, linkGroup conflict, upper Push/Slide/Zoom adjustment refusal, nested refusal, missing sampler)',
      () async {
        var serial = 1;
        final src = _solidRgba(8, 8, 90, 100, 110);

        // 6a. Non-short-circuit malformed right leg throws CLIP_RETIME_INVALID even when left leg is valid
        final singleDissolve = applyEdit(
          _buildDoc(
            canvasWidth: 8,
            canvasHeight: 8,
            durationSec: 2,
            fpsNum: 10,
            assetDurationSec: 2,
            tracks: [
              _videoTrackJson(_v1Id, 0, [
                _clipJson('clip-a', _v1Id, 0, 1, sourceStartSec: 0),
                _clipJson('clip-b', _v1Id, 1, 1, sourceStartSec: 1),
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
            liveDocument: () => singleDissolve,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
            previewIsolatedTransitionLegAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          singleComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(
                retimes: const {
                  'clip-a': {'pecReverse': true},
                  'clip-b': {'pecFreeze': 'not-a-bool'},
                },
              ),
              deliveryFrameIndex: 10,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          ),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_INVALID'),
          ),
        );

        // 6b. Upper adjustment Push/Slide/Zoom still throws CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED
        // AND malformed retime on right leg still throws CLIP_RETIME_INVALID BEFORE geometric refusal
        final upperBase = _buildDoc(
          canvasWidth: 8,
          canvasHeight: 8,
          durationSec: 2,
          fpsNum: 10,
          assetDurationSec: 2,
          tracks: [
            _videoTrackJson(_v1Id, 0, [
              _clipJson('clip-bot', _v1Id, 0, 2, sourceStartSec: 0),
            ]),
            _videoTrackJson(_v2Id, 1, [
              _clipJson('clip-up-a', _v2Id, 0, 1, sourceStartSec: 0),
              _clipJson('clip-up-b', _v2Id, 1, 1, sourceStartSec: 1),
            ]),
          ],
        );
        for (final geoOp in [
          SetPushTransition('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
          SetSlideTransition('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
          SetZoomTransition('clip-up-a', 'clip-up-b', Q.of(1, 5), Q.of(1, 5)),
        ]) {
          final geoDoc = applyEdit(
            upperBase,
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
          await expectLater(
            geoComp.composePixels(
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
            ),
            throwsA(
              isA<StudioException>().having(
                (e) => e.code,
                'code',
                'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED',
              ),
            ),
          );
          await expectLater(
            geoComp.composePixels(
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
        }

        // 6c. Missing off-track sampler still throws S5_TRACK_STACK_ADAPTER_UNAVAILABLE
        final noSamplerComp = S1ProgramCompositor(
          canvasWidth: 8,
          canvasHeight: 8,
          nativeFrameSource: S1NativeCpuFrameSource(
            liveDocument: () => singleDissolve,
            previewDocumentAt: (_, _) async => _frame(8, 8, src),
          ).call,
        );
        await expectLater(
          noSamplerComp.composePixels(
            ProgramCompositorInput(
              snapshot: _snapshot(retimes: const {'clip-a': {'pecReverse': true}}),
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

        // 6d. Same linkGroup conflict in program audio throws CLIP_RETIME_INVALID
        final conflictDoc = _audioProjectDoc(
          sequences: [
            {
              'id': 'seq-root',
              'duration': _q(1, 10),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a', durNum: 1, durDen: 20),
                    _audioClip(id: 'clip-a2', trackId: 'A1', assetId: 'asset-a', startNum: 1, startDen: 20, durNum: 1, durDen: 20),
                  ],
                },
              ],
            },
          ],
          transitions: const [
            {'id': 'tr-1', 'enabled': true, 'leftClipId': 'clip-a1', 'rightClipId': 'clip-a2'},
          ],
          linkGroups: [
            {
              'id': 'lg-conflict',
              'anchorClipId': 'clip-v1',
              'members': [
                {'clipId': 'clip-v1', 'offset': _q(0)},
                {'clipId': 'clip-v2', 'offset': _q(0)},
                {'clipId': 'clip-a1', 'offset': _q(0)},
              ],
              'syncPolicy': 'preserve',
            },
          ],
        );
        patchProductShellClipRetime(
          conflictDoc,
          clipRetimeByClipId: const {
            'clip-v1': {'pecReverse': true},
            'clip-v2': {'pecFreeze': true},
          },
        );
        expect(
          () => planProductShellProgramAudioRetime(
            projectDocument: jsonDecode(jsonEncode(conflictDoc)) as Map<String, dynamic>,
            includeEmbeddedAudioInProgramAudio: false,
          ),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_INVALID'),
          ),
        );

        // 6e. Nested sequence clip with retime still throws NEST_SNAPSHOT_EFFECT_UNSUPPORTED
        final nestedDoc = _audioProjectDoc(
          sequences: [
            {
              'id': 'seq-root',
              'duration': _q(1, 10),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    {
                      'id': 'clip-nest',
                      'trackId': 'A1',
                      'enabled': true,
                      'muted': false,
                      'source': {'kind': 'sequence', 'id': 'seq-child', 'version': '1'},
                      'timeMap': {'kind': 'linear', 'rate': _q(1)},
                      'timelineRange': {'start': _q(0), 'duration': _q(1, 10)},
                      'sourceRange': {'start': _q(0), 'duration': _q(1, 10)},
                    },
                  ],
                },
              ],
            },
            {
              'id': 'seq-child',
              'version': '1',
              'duration': _q(1, 10),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'A1-c',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(id: 'clip-leaf', trackId: 'A1-c', assetId: 'asset-a'),
                  ],
                },
              ],
            },
          ],
        );
        patchProductShellClipRetime(
          nestedDoc,
          clipRetimeByClipId: const {
            'clip-nest': {'pecReverse': true},
          },
        );
        expect(
          () => planProductShellProgramAudioRetime(
            projectDocument: nestedDoc,
            includeEmbeddedAudioInProgramAudio: false,
          ),
          throwsA(
            isA<StudioException>()
                .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')
                .having((e) => e.path, 'path', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED'),
          ),
        );
      },
    );
  });
}
