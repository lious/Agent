import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

Uint8List _solidRgba(int w, int h, int r, int g, int b, int a) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }
  return out;
}

SourcePreviewFrame _solidFrame(int w, int h, int r, int g, int b, int a) {
  return SourcePreviewFrame({
    'width': w,
    'height': h,
    'rgba': _solidRgba(w, h, r, g, b, a),
    'pts': '0',
    'startPts': '0',
    'timeBase': Q.of(1).toJson(),
    'packetsRead': 0,
  });
}

const _sdkBaseJson =
    r'''{"assets":[{"contentFingerprint":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-v1","kind":"video","name":"v1.mp4","originalBlobHash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":null,"channels":null,"codec":"h264","color":{"alpha":"none","bitDepth":8,"matrix":"bt709","primaries":"bt709","range":"limited","transfer":"bt709"},"duration":{"d":1,"n":"60"},"height":180,"id":"asset-v1:stream-0","nominalFrameRate":{"d":1,"n":30},"pixelFormat":"yuv420p","profile":null,"rotationDeg":0,"sampleRate":null,"startPTS":"0","timeBase":{"d":15360,"n":"1"},"type":"video","variableFrameRate":false,"width":320}],"version":"1"},{"contentFingerprint":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"asset-a1","kind":"audio","name":"a1.wav","originalBlobHash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"rights-1","status":"ready","streams":[{"channelLayout":"stereo","channels":2,"codec":"pcm_s16le","color":null,"duration":{"d":1,"n":"60"},"height":null,"id":"asset-a1:stream-0","nominalFrameRate":null,"pixelFormat":null,"profile":null,"rotationDeg":0,"sampleRate":48000,"startPTS":"0","timeBase":{"d":48000,"n":"1"},"type":"audio","variableFrameRate":false,"width":null}],"version":"1"}],"audioBuses":[{"effectIds":[],"gainDb":0,"id":"bus-master","inputBusIds":[],"muted":false,"name":"Master","outputBusId":null,"pan":0,"solo":false}],"blobs":[{"bytes":"91961","hash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"},{"bytes":"91961","hash":"sha256:51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/51a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"}],"briefs":[],"captions":[],"characters":[],"defaultFontRef":null,"effects":[],"extensions":{},"fontRefs":[],"generationRecords":[],"imageDocuments":[],"linkGroups":[],"markers":[],"minReaderVersion":"2.0.0","modelRefs":[],"namespace":{"appId":"test","tenantId":"local","workspaceId":"test"},"projectId":"demo-project","requiredFeatures":[],"retainedSources":[],"revision":"0","rightsRecords":[{"allowedUses":[],"assetIds":["asset-v1","asset-a1"],"consentId":null,"evidenceBlobHash":null,"expiresAt":null,"holder":"unknown","id":"rights-1","kind":"license","providerTermsRef":null,"statement":"test","territories":[],"verified":false}],"rootSequenceId":"seq-root","scenes":[],"schemaVersion":"2.0.0","scripts":[],"selectionGroups":[],"sequences":[{"backgroundRGBA":[0,0,0,1],"canvas":{"height":180,"pixelAspect":{"d":1,"n":"1"},"width":320},"duration":{"d":1,"n":"4"},"frameRate":{"d":1,"n":30},"id":"seq-root","markerIds":[],"masterBusId":"bus-master","name":"Main","outputColor":"rec709","sampleRate":48000,"tracks":[{"busId":null,"id":"vt-root","items":[],"kind":"video","locked":false,"muted":false,"name":"Video 1","order":0,"sequenceId":"seq-root","solo":false,"syncLock":true,"targeted":true},{"busId":"bus-master","id":"at-root","items":[],"kind":"audio","locked":false,"muted":false,"name":"Audio 1","order":1,"sequenceId":"seq-root","solo":false,"syncLock":true,"targeted":true}],"version":"1","workingColor":"linear-rec709"}],"shots":[],"title":"SDK Step3 Test","transitions":[]}''';

({
  ProjectDocument project,
  Map<String, List<int>> snapshotBytes,
  String snapshotHash,
})
_buildSdkHistoricalPinDoc({
  required bool transparentChildBg,
  required bool deleteLiveOldAssets,
  double parentOpacity = 1.0,
}) {
  final d = jsonDecode(_sdkBaseJson) as Map<String, dynamic>;
  (d['assets'] as List).addAll([
    {
      'contentFingerprint':
          'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'externalLocator': null,
      'id': 'asset-v-hist',
      'kind': 'video',
      'name': 'v-hist.mp4',
      'originalBlobHash':
          'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'proxyRefs': <Object>[],
      'rightsId': 'rights-1',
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
          'duration': {'d': 1, 'n': '60'},
          'height': 180,
          'id': 'asset-v-hist:stream-0',
          'nominalFrameRate': {'d': 1, 'n': 30},
          'pixelFormat': 'yuv420p',
          'profile': null,
          'rotationDeg': 0,
          'sampleRate': null,
          'startPTS': '0',
          'timeBase': {'d': 15360, 'n': '1'},
          'type': 'video',
          'variableFrameRate': false,
          'width': 320,
        },
      ],
      'version': '1',
    },
    {
      'contentFingerprint':
          'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'externalLocator': null,
      'id': 'asset-a-hist',
      'kind': 'audio',
      'name': 'a-hist.wav',
      'originalBlobHash':
          'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'proxyRefs': <Object>[],
      'rightsId': 'rights-1',
      'status': 'ready',
      'streams': [
        {
          'channelLayout': 'stereo',
          'channels': 2,
          'codec': 'pcm_s16le',
          'color': null,
          'duration': {'d': 1, 'n': '60'},
          'height': null,
          'id': 'asset-a-hist:stream-0',
          'nominalFrameRate': null,
          'pixelFormat': null,
          'profile': null,
          'rotationDeg': 0,
          'sampleRate': 48000,
          'startPTS': '0',
          'timeBase': {'d': 48000, 'n': '1'},
          'type': 'audio',
          'variableFrameRate': false,
          'width': null,
        },
      ],
      'version': '1',
    },
  ]);
  (d['blobs'] as List).addAll([
    {
      'bytes': '91961',
      'hash':
          'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'mime': 'application/octet-stream',
      'packagePath':
          'originals/61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'role': 'original',
    },
    {
      'bytes': '91961',
      'hash':
          'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'mime': 'application/octet-stream',
      'packagePath':
          'originals/71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'role': 'original',
    },
  ]);
  ((d['rightsRecords'] as List).first['assetIds'] as List).addAll([
    'asset-v-hist',
    'asset-a-hist',
  ]);
  (d['sequences'] as List).add({
    'backgroundRGBA': transparentChildBg ? [0, 0, 0, 0] : [1, 0, 0, 1],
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
            'id': 'leaf-v-hist',
            'linkGroupId': null,
            'lockedFields': <String>[],
            'name': 'leaf-v-hist',
            'provenanceId': null,
            'selectionGroupId': null,
            'shotId': null,
            'source': {
              'id': 'asset-v-hist',
              'kind': 'asset',
              'streamId': 'asset-v-hist:stream-0',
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
      {
        'busId': 'bus-master',
        'id': 'at-child',
        'items': [
          {
            'candidateId': null,
            'effectIds': <String>[],
            'enabled': true,
            'id': 'leaf-a-hist',
            'linkGroupId': null,
            'lockedFields': <String>[],
            'name': 'leaf-a-hist',
            'provenanceId': null,
            'selectionGroupId': null,
            'shotId': null,
            'source': {
              'id': 'asset-a-hist',
              'kind': 'asset',
              'streamId': 'asset-a-hist:stream-0',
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
        'order': 1,
        'sequenceId': 'seq-child',
        'solo': false,
        'syncLock': true,
        'targeted': true,
      },
    ],
    'version': '1',
    'workingColor': 'linear-rec709',
  });

  final parentEffects = <String>[];
  if (parentOpacity < 1.0) {
    parentEffects.add('fx-op-parent');
    (d['effects'] as List).add({
      'enabled': true,
      'id': 'fx-op-parent',
      'keyframes': <Map<String, dynamic>>[],
      'owner': {'id': 'nest-v', 'kind': 'clip'},
      'parameters': {'value': parentOpacity},
      'extensions': <String, dynamic>{},
      'pluginVersion': '1.0.0',
      'type': 'opacity',
      'version': '1',
    });
  }

  ((d['sequences'][0]['tracks'] as List)[0]['items'] as List).add({
    'candidateId': null,
    'effectIds': parentEffects,
    'enabled': true,
    'id': 'nest-v',
    'linkGroupId': null,
    'lockedFields': <String>[],
    'name': 'nest-v',
    'provenanceId': null,
    'selectionGroupId': null,
    'shotId': null,
    'source': {
      'id': 'seq-child',
      'kind': 'sequence',
      'streamId': null,
      'version': '1',
    },
    'sourceRange': {'start': Q.of(0).toJson(), 'duration': Q.of(4).toJson()},
    'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    'timelineRange': {'start': Q.of(0).toJson(), 'duration': Q.of(4).toJson()},
    'trackId': 'vt-root',
    'version': '1',
  });
  ((d['sequences'][0]['tracks'] as List)[1]['items'] as List).add({
    'candidateId': null,
    'effectIds': <String>[],
    'enabled': true,
    'id': 'nest-a',
    'linkGroupId': null,
    'lockedFields': <String>[],
    'name': 'nest-a',
    'provenanceId': null,
    'selectionGroupId': null,
    'shotId': null,
    'source': {
      'id': 'seq-child',
      'kind': 'sequence',
      'streamId': null,
      'version': '1',
    },
    'sourceRange': {'start': Q.of(0).toJson(), 'duration': Q.of(4).toJson()},
    'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    'timelineRange': {'start': Q.of(0).toJson(), 'duration': Q.of(4).toJson()},
    'trackId': 'at-root',
    'version': '1',
  });

  final snapDoc = ProjectDocument.fromJson(d);
  final rawSnap = utf8.encode(snapDoc.canonicalJson);
  final snapHash = rawBytesHash(rawSnap);

  final live = jsonDecode(jsonEncode(snapDoc.toJson())) as Map<String, dynamic>;
  (live['blobs'] as List).add({
    'bytes': rawSnap.length.toString(),
    'hash': snapHash,
    'mime': 'application/json',
    'packagePath': 'snapshots/${snapHash.substring(7)}',
    'role': 'snapshot',
  });
  (live['retainedSources'] as List).add({
    'definitionBlobHash': snapHash,
    'dependencyBlobHashes': [
      'sha256:61a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'sha256:71a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
    ],
    'id': 'seq-child',
    'kind': 'sequence',
    'version': '1',
  });
  final liveChild = (live['sequences'] as List).cast<Map>().singleWhere(
    (s) => s['id'] == 'seq-child',
  );
  liveChild['version'] = '2';
  ((liveChild['tracks'] as List)[0]['items'] as List).first['source']['id'] =
      'asset-v1';
  ((liveChild['tracks'] as List)[0]['items'] as List)
      .first['source']['streamId'] = 'asset-v1:stream-0';
  ((liveChild['tracks'] as List)[1]['items'] as List).first['source']['id'] =
      'asset-a1';
  ((liveChild['tracks'] as List)[1]['items'] as List)
      .first['source']['streamId'] = 'asset-a1:stream-0';

  if (deleteLiveOldAssets) {
    (live['assets'] as List).removeWhere(
      (a) => a['id'] == 'asset-v-hist' || a['id'] == 'asset-a-hist',
    );
    ((live['rightsRecords'] as List).first['assetIds'] as List).removeWhere(
      (id) => id == 'asset-v-hist' || id == 'asset-a-hist',
    );
  }

  return (
    project: ProjectDocument.fromJson(live),
    snapshotBytes: {snapHash: rawSnap},
    snapshotHash: snapHash,
  );
}

void main() {
  group('T6: Pure Dart offscreen group opacity compositor (composeNestedRgbaLayerStack)', () {
    test('red bg + blue leaf in 50% group over opaque black -> [0, 0, 128, 255]', () {
      const group = NestedOpacityGroup(
        groupKey: 'nest-1',
        clipId: 'nest-1',
        opacityQ16: 32768,
      );
      final out = composeNestedRgbaLayerStack(
        width: 2,
        height: 2,
        layerCoverage: false,
        layers: [
          NestedRenderedRgbaLayer(
            rgba: _solidRgba(2, 2, 255, 0, 0, 255),
            groupStack: const [group],
          ),
          NestedRenderedRgbaLayer(
            rgba: _solidRgba(2, 2, 0, 0, 255, 255),
            groupStack: const [group],
          ),
        ],
      );
      expect(out.sublist(0, 4), [0, 0, 128, 255]);
    });

    test('layerCoverage=true preserves straight color and 50% alpha -> [0, 0, 255, 128]', () {
      const group = NestedOpacityGroup(
        groupKey: 'nest-1',
        clipId: 'nest-1',
        opacityQ16: 32768,
      );
      final out = composeNestedRgbaLayerStack(
        width: 2,
        height: 2,
        layerCoverage: true,
        layers: [
          NestedRenderedRgbaLayer(
            rgba: _solidRgba(2, 2, 255, 0, 0, 255),
            groupStack: const [group],
          ),
          NestedRenderedRgbaLayer(
            rgba: _solidRgba(2, 2, 0, 0, 255, 255),
            groupStack: const [group],
          ),
        ],
      );
      expect(out.sublist(0, 4), [0, 0, 255, 128]);
    });

    test('2-level nested 50% x 50% group -> exact 25% [0, 0, 64, 255]', () {
      const outer = NestedOpacityGroup(
        groupKey: 'outer',
        clipId: 'outer',
        opacityQ16: 32768,
      );
      const inner = NestedOpacityGroup(
        groupKey: 'outer/inner',
        clipId: 'inner',
        opacityQ16: 32768,
      );
      final out = composeNestedRgbaLayerStack(
        width: 2,
        height: 2,
        layerCoverage: false,
        layers: [
          NestedRenderedRgbaLayer(
            rgba: _solidRgba(2, 2, 255, 0, 0, 255),
            groupStack: const [outer, inner],
          ),
          NestedRenderedRgbaLayer(
            rgba: _solidRgba(2, 2, 0, 0, 255, 255),
            groupStack: const [outer, inner],
          ),
        ],
      );
      expect(out.sublist(0, 4), [0, 0, 64, 255]);
    });

    test('shared sub-sequence instances N1/N_inner (50%) and N2/N_inner (50%) close independently -> ~75% (not 50%)', () {
      const g1 = NestedOpacityGroup(
        groupKey: 'N1/N_inner',
        clipId: 'N_inner',
        opacityQ16: 32768,
      );
      const g2 = NestedOpacityGroup(
        groupKey: 'N2/N_inner',
        clipId: 'N_inner',
        opacityQ16: 32768,
      );
      final out = composeNestedRgbaLayerStack(
        width: 2,
        height: 2,
        layerCoverage: false,
        layers: [
          NestedRenderedRgbaLayer(
            rgba: _solidRgba(2, 2, 0, 0, 255, 255),
            groupStack: const [g1],
          ),
          NestedRenderedRgbaLayer(
            rgba: _solidRgba(2, 2, 0, 0, 255, 255),
            groupStack: const [g2],
          ),
        ],
      );
      // 128/255 over 128/255 -> 128 + 128 * 127/255 = 191.749 -> 192 (never 128)
      expect(out[0], 0);
      expect(out[1], 0);
      expect(out[2], inInclusiveRange(191, 192));
      expect(out[2], isNot(128));
      expect(out[3], 255);
    });
  });

  group('T7: SDK historical pin single-leaf, audio evaluator resolveBlobFile & S1NativeCpuFrameSource', () {
    test('single-leaf historical pin (layers.length == 1, !isBackground) carries sourceDocumentJson and passes S1NativeCpuFrameSource', () async {
      final fx = _buildSdkHistoricalPinDoc(
        transparentChildBg: true,
        deleteLiveOldAssets: true,
      );
      final graph = TimelineVideoGraph(
        fx.project,
        allowSourceCanvasMismatch: true,
        snapshotBytes: fx.snapshotBytes,
        allowOffscreenGroupOpacity: true,
      );
      final layers = graph.sampleLayersAt(Q.of(1));
      expect(layers.length, 1);
      expect(layers.single.isBackground, isFalse);
      expect(layers.single.assetId, 'asset-v-hist');
      expect(layers.single.sourceDocumentJson, isNotNull);

      var previewCalls = 0;
      final source = S1NativeCpuFrameSource(
        liveDocument: () => fx.project,
        previewDocumentAt: (doc, t) async {
          previewCalls++;
          return _solidFrame(320, 180, 10, 20, 30, 255);
        },
        snapshotBytes: fx.snapshotBytes,
      );
      final frame = await source(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
          ),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(previewCalls, 1);
      expect(frame.width, 320);
      expect(frame.height, 180);
    });

    test('S1NativeCpuFrameSource allows multi-layer parent opacity with allowOffscreenGroupOpacity=true', () async {
      final fx = _buildSdkHistoricalPinDoc(
        transparentChildBg: false,
        deleteLiveOldAssets: true,
        parentOpacity: 0.5,
      );
      var previewCalls = 0;
      final source = S1NativeCpuFrameSource(
        liveDocument: () => fx.project,
        previewDocumentAt: (doc, t) async {
          previewCalls++;
          return _solidFrame(320, 180, 0, 0, 128, 255);
        },
        snapshotBytes: fx.snapshotBytes,
      );
      final frame = await source(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
          ),
          deliveryFrameIndex: 10,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(previewCalls, 1);
      expect(frame.rgba.sublist(0, 4), [0, 0, 128, 255]);
    });

    test('audio evaluator snapshot loading via resolveBlobFile & explicit snapshotBytes resolves deleted live audio asset', () async {
      final fx = _buildSdkHistoricalPinDoc(
        transparentChildBg: true,
        deleteLiveOldAssets: true,
      );
      final d = fx.project.toJson();
      final tmpDir = await Directory.systemTemp.createTemp('step3-snap-eval-');
      try {
        final snapFile = File('${tmpDir.path}/snap.json');
        await snapFile.writeAsBytes(fx.snapshotBytes[fx.snapshotHash]!);

        // Path 1: auto-load via resolveBlobFile
        final viaBlob = await loadProgramAudioSnapshotBytes(
          projectDocument: d,
          resolveBlobFile: (hash) async =>
              hash == fx.snapshotHash ? snapFile : File('${tmpDir.path}/missing'),
        );
        expect(viaBlob, isNotNull);
        expect(viaBlob![fx.snapshotHash], fx.snapshotBytes[fx.snapshotHash]);

        // Path 2: explicit snapshotBytes
        final viaExplicit = await loadProgramAudioSnapshotBytes(
          projectDocument: d,
          snapshotBytes: fx.snapshotBytes,
        );
        expect(viaExplicit, same(fx.snapshotBytes));

        final liveAssetsById = {
          for (final a in (d['assets'] as List))
            a['id'] as String: Map<String, dynamic>.from(a as Map),
        };
        expect(liveAssetsById.containsKey('asset-a-hist'), isFalse);

        for (final loaded in [viaBlob, viaExplicit]) {
          final contributions = resolveNestedProgramAudioContributions(
            d,
            includeEmbeddedAudioInProgramAudio: false,
            snapshotBytes: loaded,
          );
          expect(contributions.length, 1);
          final resolvedAsset = findProgramAudioLeafAsset(
            contribution: contributions.single,
            liveAssetsById: liveAssetsById,
          );
          expect(resolvedAsset, isNotNull);
          expect(resolvedAsset!['id'], 'asset-a-hist');
          expect(resolvedAsset['name'], 'a-hist.wav');
        }
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });
  });
}
