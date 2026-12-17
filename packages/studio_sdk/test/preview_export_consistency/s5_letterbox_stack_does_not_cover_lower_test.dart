import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/preview_cache.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:test/test.dart';

SourcePreviewFrame solid({
  required int width,
  required int height,
  required int r,
  required int g,
  required int b,
  int a = 255,
}) {
  final rgba = List<int>.filled(width * height * 4, 0);
  for (var i = 0; i < width * height; i++) {
    final o = i * 4;
    rgba[o] = r;
    rgba[o + 1] = g;
    rgba[o + 2] = b;
    rgba[o + 3] = a;
  }
  return SourcePreviewFrame({
    'width': width,
    'height': height,
    'rgba': rgba,
    'pts': '0',
    'startPts': '0',
    'timeBase': {'n': '1', 'd': 1},
    'packetsRead': 1,
  });
}

/// Lower full-canvas red video + upper small still image (different aspect).
/// Design §4.7: letterbox pads on the upper track must not cover lower red.
Map<String, dynamic> twoTrackLowerVideoUpperImage() {
  final base =
      jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
          as Map<String, dynamic>;
  final videoAssetId = base['assets'][0]['id'] as String;
  const imageAssetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c4';
  const upperTrackId = '01a21091-0de2-72f8-9c5e-ce09aa53f051';
  const upperClipId = '01a21091-0dd8-7f7c-8f4a-51eef9fa5cce';
  final lowerTrack = base['sequences'][0]['tracks'][0] as Map;
  final lowerClip = (lowerTrack['items'] as List).first as Map;

  const imageHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a29';
  base['assets'] = [
    base['assets'][0],
    {
      'contentFingerprint': imageHash,
      'externalLocator': null,
      'id': imageAssetId,
      'kind': 'image',
      'name': 'still.png',
      'originalBlobHash': imageHash,
      'proxyRefs': [],
      'rightsId': base['assets'][0]['rightsId'],
      'status': 'ready',
      'streams': [],
      'version': '1',
    },
  ];
  final blobs = List<dynamic>.from(base['blobs'] as List);
  blobs.add({
    'bytes': '16',
    'hash': imageHash,
    'mime': 'image/png',
    'packagePath': 'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a29',
    'role': 'original',
  });
  base['blobs'] = blobs;
  // Rights already covers videoAssetId; image reuses same rightsId — schema
  // allows multiple assets on one rights record via assetIds list.
  (base['rightsRecords'][0]['assetIds'] as List).add(imageAssetId);

  lowerTrack['order'] = 0;
  final upperClip = Map<String, dynamic>.from(lowerClip);
  upperClip['id'] = upperClipId;
  upperClip['trackId'] = upperTrackId;
  upperClip['name'] = 'still.png';
  upperClip['source'] = {
    'id': imageAssetId,
    'kind': 'asset',
    'streamId': null,
    'version': '1',
  };
  final upperTrack = Map<String, dynamic>.from(lowerTrack);
  upperTrack['id'] = upperTrackId;
  upperTrack['name'] = 'Video 2';
  upperTrack['order'] = 1;
  upperTrack['items'] = [upperClip];
  upperTrack['targeted'] = false;
  base['sequences'][0]['tracks'] = [lowerTrack, upperTrack];
  // Touch videoAssetId so the lower track asset stays intentional.
  assert(videoAssetId.isNotEmpty);
  return base;
}

void main() {
  test(
    'S5 multi-track: upper image letterbox pads must leave lower red visible',
    () async {
      final json = twoTrackLowerVideoUpperImage();
      final doc = ProjectDocument.fromJson(json);
      final canvasW = json['sequences'][0]['canvas']['width'] as int;
      final canvasH = json['sequences'][0]['canvas']['height'] as int;

      final source = S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (d, t) async {
          final tracks = (d.toJson()['sequences'][0]['tracks'] as List)
              .where((t) => t['kind'] == 'video')
              .toList();
          expect(tracks.length, 1,
              reason: 'stack path samples one track at a time');
          final item = (tracks.first['items'] as List).first as Map;
          final assetId = item['source']['id'] as String;
          final asset = (d.toJson()['assets'] as List)
              .cast<Map>()
              .singleWhere((a) => a['id'] == assetId);
          if (asset['kind'] == 'image') {
            // Intrinsic still ≠ canvas → triggers letterbox fit in stack path.
            return solid(width: 40, height: 40, r: 255, g: 255, b: 255);
          }
          // Lower video fills the program canvas with opaque red.
          return solid(
            width: canvasW,
            height: canvasH,
            r: 200,
            g: 0,
            b: 0,
          );
        },
      );

      final pixels = await source(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: doc.toJson(),
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );

      expect(pixels.width, canvasW);
      expect(pixels.height, canvasH);
      // Corner must remain lower-track red, not letterbox black covering it.
      expect(
        [pixels.rgba[0], pixels.rgba[1], pixels.rgba[2], pixels.rgba[3]],
        [200, 0, 0, 255],
        reason:
            'upper still letterbox pad must not cover lower red (design §4.7)',
      );
      // Center is upper white still.
      final mid = ((canvasH ~/ 2) * canvasW + (canvasW ~/ 2)) * 4;
      expect(pixels.rgba[mid], 255);
      expect(pixels.rgba[mid + 1], 255);
      expect(pixels.rgba[mid + 2], 255);
      expect(pixels.rgba[mid + 3], 255);
      // Final program frame stays opaque.
      for (var i = 3; i < pixels.rgba.length; i += 4) {
        expect(pixels.rgba[i], 255);
      }
    },
  );
}
