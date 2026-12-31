import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

const _sdkProjectJson = r'''{"assets":[{"contentFingerprint":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-v1","kind":"video","name":"v1.mp4","originalBlobHash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":null,"channels":null,"codec":"h264","color":{"alpha":"none","bitDepth":8,"matrix":"bt709","primaries":"bt709","range":"limited","transfer":"bt709"},"duration":{"d":1,"n":"60"},"height":180,"id":"asset-v1:stream-0","nominalFrameRate":{"d":1,"n":30},"pixelFormat":"yuv420p","profile":null,"rotationDeg":0,"sampleRate":null,"startPTS":"0","timeBase":{"d":15360,"n":"1"},"type":"video","variableFrameRate":false,"width":320}],"version":"1"},{"contentFingerprint":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-a1","kind":"audio","name":"a1.wav","originalBlobHash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":"stereo","channels":2,"codec":"pcm_s16le","color":null,"duration":{"d":1,"n":"60"},"height":null,"id":"asset-a1:stream-0","nominalFrameRate":null,"pixelFormat":null,"profile":null,"rotationDeg":0,"sampleRate":48000,"startPTS":"0","timeBase":{"d":48000,"n":"1"},"type":"audio","variableFrameRate":false,"width":null}],"version":"1"}],"audioBuses":[{"effectIds":[],"gainDb":0,"id":"bus-master","inputBusIds":[],"muted":false,"name":"Master","outputBusId":null,"pan":0,"solo":false}],"blobs":[{"bytes":"91961","hash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"},{"bytes":"91961","hash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"}],"briefs":[],"captions":[],"characters":[],"defaultFontRef":null,"effects":[],"extensions":{},"fontRefs":[],"generationRecords":[],"imageDocuments":[],"linkGroups":[],"markers":[],"minReaderVersion":"2.0.0","modelRefs":[],"namespace":{"appId":"test","tenantId":"local","workspaceId":"test"},"projectId":"demo-project","requiredFeatures":[],"retainedSources":[],"revision":"0","rightsRecords":[{"allowedUses":[],"assetIds":["asset-v1","asset-a1"],"consentId":null,"evidenceBlobHash":null,"expiresAt":null,"holder":"unknown","id":"rights-1","kind":"license","providerTermsRef":null,"statement":"test","territories":[],"verified":false}],"rootSequenceId":"seq-root","scenes":[],"schemaVersion":"2.0.0","scripts":[],"selectionGroups":[],"sequences":[{"backgroundRGBA":[0,0,0,1],"canvas":{"height":180,"pixelAspect":{"d":1,"n":"1"},"width":320},"duration":{"d":1,"n":"4"},"frameRate":{"d":1,"n":30},"id":"seq-root","markerIds":[],"masterBusId":"bus-master","name":"Main","outputColor":"rec709","sampleRate":48000,"tracks":[{"busId":null,"id":"vt-root","items":[],"kind":"video","locked":false,"muted":false,"name":"Video 1","order":0,"sequenceId":"seq-root","solo":false,"syncLock":true,"targeted":true}],"version":"1","workingColor":"linear-rec709"}],"shots":[],"title":"SDK Step2 Test","transitions":[]}''';

Map<String, dynamic> _buildNestedVideoDoc({bool multiRootTrack = false}) {
  final d = jsonDecode(_sdkProjectJson) as Map<String, dynamic>;
  (d['sequences'] as List).add({
    'backgroundRGBA': [0, 0, 0, 1],
    'canvas': {
      'height': 180,
      'pixelAspect': {'d': 1, 'n': '1'},
      'width': 320,
    },
    'duration': Q.of(4).toJson(),
    'frameRate': {'d': 1, 'n': 30},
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
        'items': [
          {
            'candidateId': null,
            'effectIds': <String>[],
            'enabled': true,
            'id': 'leaf-v1',
            'linkGroupId': null,
            'lockedFields': <String>[],
            'name': 'leaf-v1',
            'provenanceId': null,
            'selectionGroupId': null,
            'shotId': null,
            'source': {
              'id': 'asset-v1',
              'kind': 'asset',
              'streamId': 'asset-v1:stream-0',
              'version': '1',
            },
            'sourceRange': {
              'start': Q.of(0).toJson(),
              'duration': Q.of(4).toJson(),
            },
            'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
            'timelineRange': {
              'start': Q.of(0).toJson(),
              'duration': Q.of(4).toJson(),
            },
            'trackId': 'vt-child',
            'version': '1',
          },
        ],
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
  ((d['sequences'][0]['tracks'] as List).first as Map)['items'] = [
    {
      'candidateId': null,
      'effectIds': <String>[],
      'enabled': true,
      'id': 'nest-1',
      'linkGroupId': null,
      'lockedFields': <String>[],
      'name': 'nest-1',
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
        'start': Q.of(0).toJson(),
        'duration': Q.of(4).toJson(),
      },
      'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
      'timelineRange': {
        'start': Q.of(0).toJson(),
        'duration': Q.of(4).toJson(),
      },
      'trackId': 'vt-root',
      'version': '1',
    },
  ];
  if (multiRootTrack) {
    (d['sequences'][0]['tracks'] as List).add({
      'busId': null,
      'id': 'vt-root-2',
      'items': [
        {
          'candidateId': null,
          'effectIds': <String>[],
          'enabled': true,
          'id': 'plain-top',
          'linkGroupId': null,
          'lockedFields': <String>[],
          'name': 'plain-top',
          'provenanceId': null,
          'selectionGroupId': null,
          'shotId': null,
          'source': {
            'id': 'asset-v1',
            'kind': 'asset',
            'streamId': 'asset-v1:stream-0',
            'version': '1',
          },
          'sourceRange': {
            'start': Q.of(0).toJson(),
            'duration': Q.of(4).toJson(),
          },
          'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
          'timelineRange': {
            'start': Q.of(0).toJson(),
            'duration': Q.of(4).toJson(),
          },
          'trackId': 'vt-root-2',
          'version': '1',
        },
      ],
      'kind': 'video',
      'locked': false,
      'muted': false,
      'name': 'Video 2',
      'order': 1,
      'sequenceId': 'seq-root',
      'solo': false,
      'syncLock': true,
      'targeted': true,
    });
  }
  return d;
}

SourcePreviewFrame _solidFrame(int w, int h, int r, int g, int b, int a) {
  final rgba = Uint8List(w * h * 4);
  for (var i = 0; i < rgba.length; i += 4) {
    rgba[i] = r;
    rgba[i + 1] = g;
    rgba[i + 2] = b;
    rgba[i + 3] = a;
  }
  return SourcePreviewFrame({
    'width': w,
    'height': h,
    'rgba': rgba,
    'pts': '0',
    'startPts': '0',
    'timeBase': Q.of(1).toJson(),
    'packetsRead': 0,
  });
}

void main() {
  group('S1NativeCpuFrameSource nested rendering & snapshot-effect guards', () {
    test('grades snapshot clipColorGrades on parent nest clip or child leaf clip with transparent inner background; renders default opaque [0,0,0,1] inner background via transparent sampling copy; rejects multi-leaf before sampling', () async {
      Map<String, dynamic> transparentInner() {
        final d = _buildNestedVideoDoc();
        (d['sequences'] as List)[1]['backgroundRGBA'] = [0, 0, 0, 0];
        return d;
      }

      NormalizedTimelineSnapshot gradeSnapshot(String targetId) =>
          NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            clipColorGradesByClipId: {
              targetId: const {'saturation': 1.25},
            },
          );

      final nestedReject = throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')
            .having((e) => e.path, 'path', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED'),
      );

      // Success: transparent inner background [0,0,0,0] + coverage sampling.
      final okDoc = ProjectDocument.fromJson(transparentInner());
      var okPreviewCalls = 0;
      var okLayerCalls = 0;
      final okSource = S1NativeCpuFrameSource(
        liveDocument: () => okDoc,
        previewDocumentAt: (d, t) async {
          okPreviewCalls++;
          return _solidFrame(320, 180, 100, 150, 200, 255);
        },
        previewLayerDocumentAt: (d, t) async {
          okLayerCalls++;
          return _solidFrame(320, 180, 100, 150, 200, 255);
        },
      );
      final expected = applyClipColorGradeToRgba8(
        _solidFrame(320, 180, 100, 150, 200, 255).rgba,
        ClipColorGradeSpec.fromProfessionalClipConfig(const {
          'saturation': 1.25,
        }),
      );
      for (final targetId in ['nest-1', 'leaf-v1']) {
        final out = await okSource(
          ProgramCompositorInput(
            snapshot: gradeSnapshot(targetId),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(out.rgba, orderedEquals(expected), reason: targetId);
        expect(out.rgba, isNot(orderedEquals(_solidFrame(320, 180, 100, 150, 200, 255).rgba)));
      }
      expect(okPreviewCalls, 0);
      expect(okLayerCalls, 2);

      // Success: original [0,0,0,1] opaque inner background fixture is sampled
      // through a copy whose child background is transparent, then the graded
      // leaf is composited over the opaque black inner background.
      final opaqueDoc = ProjectDocument.fromJson(_buildNestedVideoDoc());
      final opaqueBefore = jsonEncode(opaqueDoc.toJson());
      var opaquePreviewCalls = 0;
      var opaqueLayerCalls = 0;
      final sampledChildBackgrounds = <Object?>[];
      final source = S1NativeCpuFrameSource(
        liveDocument: () => opaqueDoc,
        previewDocumentAt: (d, t) async {
          opaquePreviewCalls++;
          return _solidFrame(320, 180, 100, 150, 200, 255);
        },
        previewLayerDocumentAt: (d, t) async {
          opaqueLayerCalls++;
          final child = (d.toJson()['sequences'] as List)
              .cast<Map>()
              .firstWhere((s) => s['id'] == 'seq-child');
          sampledChildBackgrounds.add(child['backgroundRGBA']);
          return _solidFrame(320, 180, 100, 150, 200, 255);
        },
      );
      for (final targetId in ['nest-1', 'leaf-v1']) {
        final out = await source(
          ProgramCompositorInput(
            snapshot: gradeSnapshot(targetId),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        );
        expect(out.width, 320, reason: targetId);
        expect(out.height, 180, reason: targetId);
        expect(out.rgba, orderedEquals(expected), reason: targetId);
        expect(
          out.rgba,
          isNot(orderedEquals(_solidFrame(320, 180, 100, 150, 200, 255).rgba)),
          reason: targetId,
        );
      }
      expect(opaquePreviewCalls, 0);
      expect(opaqueLayerCalls, 2);
      expect(sampledChildBackgrounds, hasLength(2));
      for (final bg in sampledChildBackgrounds) {
        expect(bg, [0, 0, 0, 0]);
      }
      expect(jsonEncode(opaqueDoc.toJson()), opaqueBefore);

      // Multi-leaf compound (two active inner leaves) is admitted under PEC 2-a.
      final multiJson = transparentInner();
      final childTrack =
          ((multiJson['sequences'] as List)[1]['tracks'] as List).first as Map;
      final leaf = Map<String, dynamic>.from((childTrack['items'] as List).first as Map);
      final leafA = Map<String, dynamic>.from(leaf)
        ..['id'] = 'leaf-v1'
        ..['timelineRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(4).toJson()};
      final secondTrack = Map<String, dynamic>.from(childTrack)
        ..['id'] = 'vt-child-2'
        ..['order'] = 1
        ..['items'] = [
          Map<String, dynamic>.from(leaf)
            ..['id'] = 'leaf-v2'
            ..['trackId'] = 'vt-child-2',
        ];
      childTrack['items'] = [leafA];
      ((multiJson['sequences'] as List)[1]['tracks'] as List).add(secondTrack);
      final multiDoc = ProjectDocument.fromJson(multiJson);
      final multiSource = S1NativeCpuFrameSource(
        liveDocument: () => multiDoc,
        previewDocumentAt: (d, t) async =>
            _solidFrame(320, 180, 100, 150, 200, 255),
        previewLayerDocumentAt: (d, t) async =>
            _solidFrame(320, 180, 100, 150, 200, 255),
      );
      final multiOut = await multiSource(
        ProgramCompositorInput(
          snapshot: gradeSnapshot('nest-1'),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(multiOut.width, 320);
      expect(multiOut.height, 180);

      // Success: recursive 3-level nest (pathClipIds.length == 3) is admitted under PEC 2-c1.
      final recJson = transparentInner();
      final recChildSeq = (recJson['sequences'] as List)[1] as Map;
      final recChildTrack = (recChildSeq['tracks'] as List).first as Map;
      final recInnerClip = Map<String, dynamic>.from(
        (recChildTrack['items'] as List).first as Map,
      )
        ..['id'] = 'nest-inner'
        ..['source'] = {
          'id': 'seq-grand',
          'kind': 'sequence',
          'streamId': null,
          'version': '1',
        };
      recChildTrack['items'] = [recInnerClip];
      final grandSeq = Map<String, dynamic>.from(recChildSeq)
        ..['id'] = 'seq-grand'
        ..['name'] = 'seq-grand'
        ..['tracks'] = [
          Map<String, dynamic>.from(recChildTrack)
            ..['id'] = 'vt-grand'
            ..['sequenceId'] = 'seq-grand'
            ..['items'] = [
              Map<String, dynamic>.from(leaf)
                ..['id'] = 'leaf-grand'
                ..['trackId'] = 'vt-grand',
            ],
        ];
      (recJson['sequences'] as List).add(grandSeq);
      final recDoc = ProjectDocument.fromJson(recJson);
      var previewCalls = 0;
      final recSource = S1NativeCpuFrameSource(
        liveDocument: () => recDoc,
        previewDocumentAt: (d, t) async {
          previewCalls++;
          return _solidFrame(320, 180, 100, 150, 200, 255);
        },
        previewLayerDocumentAt: (d, t) async {
          previewCalls++;
          return _solidFrame(320, 180, 100, 150, 200, 255);
        },
      );
      final recBefore = jsonEncode(recDoc.toJson());
      final recOut = await recSource(
        ProgramCompositorInput(
          snapshot: gradeSnapshot('nest-1'),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(recOut.width, 320);
      expect(recOut.height, 180);
      expect(recOut.rgba, orderedEquals(expected));
      expect(previewCalls, 1);
      final recExport = await recSource(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            clipColorGradesByClipId: const {
              'nest-1': {'saturation': 1.25},
            },
            fixedProjectJson: recDoc.toJson(),
          ),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(recExport.rgba, orderedEquals(expected));

      previewCalls = 0;
      await expectLater(
        recSource(
          ProgramCompositorInput(
            snapshot: NormalizedTimelineSnapshot(
              mediaVersionsByClipId: const {},
              captionEntries: const [],
              captionFonts: const [],
              clipGainsByClipId: const {},
              includeEmbeddedAudioInProgramAudio: false,
              clipColorGradesByClipId: const {
                'nest-1': {'saturation': 1.25},
              },
              clipMotionMasksByClipId: const {
                'nest-inner': {'mask': 'circle'},
              },
            ),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        nestedReject,
      );
      expect(previewCalls, 0);

      // Depth 9 remains refused before sampling.
      final deepJson = jsonDecode(recBefore) as Map<String, dynamic>;
      final deepSeqs = deepJson['sequences'] as List;
      final lastSeq = deepSeqs.last as Map;
      final chainTrack = (lastSeq['tracks'] as List).first as Map;
      (chainTrack['items'] as List)[0] = <String, dynamic>{
        ...recInnerClip,
        'id': 'nest-deep-4',
        'trackId': chainTrack['id'],
        'source': <String, dynamic>{
          'id': 'seq-deep-4',
          'kind': 'sequence',
          'streamId': null,
          'version': '1',
        },
      };
      for (var d = 4; d <= 9; d++) {
        final seq = jsonDecode(jsonEncode(lastSeq)) as Map<String, dynamic>;
        final track = (seq['tracks'] as List).first as Map;
        seq['id'] = 'seq-deep-$d';
        seq['name'] = 'seq-deep-$d';
        track['id'] = 'vt-deep-$d';
        track['sequenceId'] = seq['id'];
        final originalGrand = deepSeqs.cast<Map>().singleWhere(
          (s) => s['id'] == 'seq-grand',
        );
        track['items'] = d == 9
            ? [
                <String, dynamic>{
                  ...leaf,
                  'id': 'leaf-grand',
                  'trackId': track['id'],
                },
              ]
            : [
                <String, dynamic>{
                  ...Map<String, dynamic>.from(
                    ((originalGrand['tracks'] as List).first as Map)['items'][0]
                        as Map,
                  ),
                  'id': 'nest-deep-${d + 1}',
                  'trackId': track['id'],
                  'source': <String, dynamic>{
                    'id': 'seq-deep-${d + 1}',
                    'kind': 'sequence',
                    'streamId': null,
                    'version': '1',
                  },
                },
              ];
        deepSeqs.add(seq);
      }
      await expectLater(
        recSource(
          ProgramCompositorInput(
            snapshot: NormalizedTimelineSnapshot(
              mediaVersionsByClipId: const {},
              captionEntries: const [],
              captionFonts: const [],
              clipGainsByClipId: const {},
              includeEmbeddedAudioInProgramAudio: false,
              clipColorGradesByClipId: const {
                'nest-1': {'saturation': 1.25},
              },
              fixedProjectJson: deepJson,
            ),
            deliveryFrameIndex: 10,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'NEST_DEPTH')),
      );
      expect(previewCalls, 0);
      expect(jsonEncode(recDoc.toJson()), recBefore);
    });

    test('multi-track root with nested clip composes without DUPLICATE_ID and skips outer double-processing', () async {
      final doc = ProjectDocument.fromJson(
        _buildNestedVideoDoc(multiRootTrack: true),
      );
      var layerCalls = 0;
      final source = S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (d, t) async => _solidFrame(320, 180, 20, 40, 60, 255),
        previewLayerDocumentAt: (d, t) async {
          layerCalls++;
          return _solidFrame(320, 180, 80, 90, 100, 255);
        },
      );

      final result = await source(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
          ),
          deliveryFrameIndex: 5,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(result.width, 320);
      expect(result.height, 180);
      expect(layerCalls, 2);
    });
  });

  group('PEC audio segment field consistency across evaluator / playTimeline / exportVideo', () {
    test('nestedAudioSegmentFields produces identical PEC segment fields for nested audio', () {
      final d = jsonDecode(_sdkProjectJson) as Map<String, dynamic>;
      (d['sequences'] as List).add({
        'backgroundRGBA': [0, 0, 0, 1],
        'canvas': {
          'height': 180,
          'pixelAspect': {'d': 1, 'n': '1'},
          'width': 320,
        },
        'duration': Q.of(4).toJson(),
        'frameRate': {'d': 1, 'n': 30},
        'id': 'seq-child',
        'markerIds': <String>[],
        'masterBusId': 'bus-master',
        'name': 'Child',
        'outputColor': 'rec709',
        'sampleRate': 48000,
        'tracks': [
          {
            'busId': 'bus-master',
            'id': 'at-child',
            'items': [
              {
                'candidateId': null,
                'effectIds': ['fx-g-child'],
                'enabled': true,
                'id': 'leaf-a1',
                'linkGroupId': null,
                'lockedFields': <String>[],
                'name': 'leaf-a1',
                'provenanceId': null,
                'selectionGroupId': null,
                'shotId': null,
                'source': {
                  'id': 'asset-a1',
                  'kind': 'asset',
                  'streamId': 'asset-a1:stream-0',
                  'version': '1',
                },
                'sourceRange': {
                  'start': Q.of(0).toJson(),
                  'duration': Q.of(4).toJson(),
                },
                'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
                'timelineRange': {
                  'start': Q.of(0).toJson(),
                  'duration': Q.of(4).toJson(),
                },
                'trackId': 'at-child',
                'version': '1',
              },
            ],
            'kind': 'audio',
            'locked': false,
            'muted': false,
            'name': 'Child A1',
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
      (d['sequences'][0]['tracks'] as List).add({
        'busId': 'bus-master',
        'id': 'at-root',
        'items': [
          {
            'candidateId': null,
            'effectIds': ['fx-g-parent'],
            'enabled': true,
            'id': 'nest-a1',
            'linkGroupId': null,
            'lockedFields': <String>[],
            'name': 'nest-a1',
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
              'start': Q.of(0).toJson(),
              'duration': Q.of(4).toJson(),
            },
            'timeMap': {'kind': 'linear', 'rate': Q.of(2).toJson()},
            'timelineRange': {
              'start': Q.of(0).toJson(),
              'duration': Q.of(2).toJson(),
            },
            'trackId': 'at-root',
            'version': '1',
          },
        ],
        'kind': 'audio',
        'locked': false,
        'muted': false,
        'name': 'Audio 1',
        'order': 1,
        'sequenceId': 'seq-root',
        'solo': false,
        'syncLock': true,
        'targeted': true,
      });
      (d['effects'] as List).addAll([
        {
          'id': 'fx-g-parent',
          'version': '1',
          'owner': {'kind': 'clip', 'id': 'nest-a1'},
          'type': 'gain',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {'gainDb': -3.0},
          'keyframes': <Object?>[],
          'extensions': <String, dynamic>{},
        },
        {
          'id': 'fx-g-child',
          'version': '1',
          'owner': {'kind': 'clip', 'id': 'leaf-a1'},
          'type': 'gain',
          'pluginVersion': '1.0.0',
          'enabled': true,
          'parameters': {'gainDb': -6.0},
          'keyframes': <Object?>[],
          'extensions': <String, dynamic>{},
        },
      ]);

      final contributions = resolveNestedProgramAudioContributions(
        d,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(contributions.length, 1);
      final c = contributions.single;
      final segmentFields = nestedAudioSegmentFields(d, c);
      expect(c.rootTrackId, 'at-root');
      expect(c.busId, 'bus-master');
      expect(segmentFields['gainDb'], -9.0);
      expect(segmentFields['timeMap'], {'kind': 'linear', 'rate': Q.of(2).toJson()});
      expect(segmentFields['rate'], Q.of(2).toJson());
      expect(segmentFields['sourceAnchored'], isFalse);
    });
  });
}
