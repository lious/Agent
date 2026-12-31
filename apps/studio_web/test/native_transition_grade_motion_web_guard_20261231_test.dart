@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_web/wasm_program_compositor.dart';
import 'package:test/test.dart';

const _hash =
    'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
const _assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
const _streamId = '$_assetId:stream-0';
const _rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
const _v1Id = '01950000-0000-7000-8000-000000000103';
const _seqId = '01950000-0000-7000-8000-000000000102';

ProjectDocument _singleTrackDissolveDoc() {
  Map<String, dynamic> clip(String id, int startSec, int srcStartSec) => {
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
      'duration': Q.of(1).toJson(),
      'start': Q.of(srcStartSec).toJson(),
    },
    'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    'timelineRange': {
      'duration': Q.of(1).toJson(),
      'start': Q.of(startSec).toJson(),
    },
    'trackId': _v1Id,
    'version': '1',
  };

  final base = ProjectDocument.fromJson({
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
            'duration': Q.of(10).toJson(),
            'height': 8,
            'id': _streamId,
            'nominalFrameRate': {'d': 1, 'n': 10},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 1000, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': 8,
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
        'bytes': '1024',
        'hash': _hash,
        'mime': 'application/octet-stream',
        'packagePath': 'originals/${_hash.substring(7)}',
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
    'namespace': {'appId': 'studio_web', 'tenantId': 'local', 'workspaceId': 'test'},
    'projectId': 'p-web-native-trans',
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
    'rootSequenceId': _seqId,
    'scenes': <dynamic>[],
    'schemaVersion': '2.0.0',
    'scripts': <dynamic>[],
    'selectionGroups': <dynamic>[],
    'sequences': [
      {
        'backgroundRGBA': [0, 0, 0, 1],
        'canvas': {
          'height': 8,
          'pixelAspect': {'d': 1, 'n': '1'},
          'width': 8,
        },
        'duration': Q.of(2).toJson(),
        'frameRate': {'d': 1, 'n': 10},
        'id': _seqId,
        'markerIds': <String>[],
        'masterBusId': 'bus-master',
        'name': 'Main',
        'outputColor': 'rec709',
        'sampleRate': 48000,
        'tracks': [
          {
            'busId': null,
            'id': _v1Id,
            'items': [clip('clip-a', 0, 1), clip('clip-b', 1, 2)],
            'kind': 'video',
            'locked': false,
            'muted': false,
            'name': 'V1',
            'order': 0,
            'sequenceId': _seqId,
            'solo': false,
            'syncLock': false,
            'targeted': false,
          },
        ],
        'version': '1',
        'workingColor': 'linear-rec709',
      },
    ],
    'shots': <dynamic>[],
    'title': 'Web Native Transition Guard',
    'transitions': <dynamic>[],
  });
  return applyEdit(
    base,
    SetDissolve('clip-a', 'clip-b', Q.of(1, 2), Q.of(1, 2)),
    newId: () => 'tr-web-dissolve',
    nextVersion: (_) => '2',
  );
}

NormalizedTimelineSnapshot _snapshot({
  required Map<String, dynamic> fixedProjectJson,
  Map<String, Map<String, dynamic>>? grades,
  Map<String, Map<String, dynamic>>? motionMasks,
  Map<String, Map<String, dynamic>>? adjustments,
  Map<String, Map<String, dynamic>>? retime,
  List<Map<String, dynamic>> captionEntries = const [],
}) => NormalizedTimelineSnapshot(
  mediaVersionsByClipId: const {},
  captionEntries: captionEntries,
  captionFonts: const [],
  clipGainsByClipId: const {},
  includeEmbeddedAudioInProgramAudio: false,
  fixedProjectJson: fixedProjectJson,
  clipColorGradesByClipId: grades,
  clipMotionMasksByClipId: motionMasks,
  clipAdjustmentLayersByClipId: adjustments,
  clipRetimeByClipId: retime,
);

void main() {
  setUp(() {
    globalContext.setProperty('studioMediaWasmHost'.toJS, JSObject());
  });

  tearDown(() {
    encodeS1ProgramFrameSequenceOverride = null;
    globalContext.delete('studioMediaWasmHost'.toJS);
  });

  test('T9 & T11 Web: export returns exact refusal codes and Web preview throws S5_TRACK_STACK_ADAPTER_UNAVAILABLE on graded/masked single-track transitions', () async {
    final doc = _singleTrackDissolveDoc();
    final compositor = tryCreateWasmProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 8,
      liveDocument: () => doc,
      resolveAssetUri: (_) => null,
    );
    expect(compositor, isNotNull);

    registerWasmEncodeS1Override(resolveAssetUri: (_) => null);

    // 1. Web export refusal codes (exact R2 §5 / T9 matrix)
    final exportCases = <({String code, NormalizedTimelineSnapshot snap})>[
      (
        code: 'CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED',
        snap: _snapshot(fixedProjectJson: doc.toJson(), grades: {'clip-a': {'lift': 0.1}}),
      ),
      (
        code: 'CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED',
        snap: _snapshot(fixedProjectJson: doc.toJson(), motionMasks: {'clip-a': {'mask': 'circle'}}),
      ),
      (
        code: 'CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED',
        snap: _snapshot(fixedProjectJson: doc.toJson(), adjustments: {'clip-a': {'adjustment': true, 'lift': 1.0}}),
      ),
      (
        code: 'CLIP_RETIME_WEB_EXPORT_UNSUPPORTED',
        snap: _snapshot(fixedProjectJson: doc.toJson(), retime: {'clip-a': {'pecReverse': true}}),
      ),
      (
        code: 'CAPTION_BURN_WEB_EXPORT_UNSUPPORTED',
        snap: _snapshot(
          fixedProjectJson: doc.toJson(),
          captionEntries: [
            {
              'id': 'cap-1',
              'text': 'Hello',
              'timelineRange': {'start': Q.of(0).toJson(), 'duration': Q.of(1).toJson()},
            },
          ],
        ),
      ),
    ];

    for (final c in exportCases) {
      await expectLater(
        encodeS1ProgramFrameSequence(
          compositor: compositor!,
          snapshot: c.snap,
          frameCount: 1,
          outputPath: 'web-export:/out.mp4',
          fpsNum: 10,
          fpsDen: 1,
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', c.code)),
        reason: c.code,
      );
    }

    // 2. Web preview via tryCreateWasmProgramCompositor (no coverageSampler injected)
    //    refuses fail-closed with S5_TRACK_STACK_ADAPTER_UNAVAILABLE on graded/masked transition.
    for (final snap in [
      _snapshot(fixedProjectJson: doc.toJson(), grades: {'clip-a': {'lift': 0.1}}),
      _snapshot(fixedProjectJson: doc.toJson(), motionMasks: {'clip-b': {'mask': 'circle'}}),
    ]) {
      await expectLater(
        compositor!.composePixels(
          ProgramCompositorInput(
            snapshot: snap,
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
  });
}
