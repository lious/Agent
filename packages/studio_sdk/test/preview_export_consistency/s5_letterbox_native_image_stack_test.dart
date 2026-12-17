import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/preview_cache.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:test/test.dart';

/// Task / design §4.7: real native still preview (not a solid stub) under
/// multi-track stack must leave lower-track red visible in letterbox pads.
///
/// Uses 40×40 still (intrinsic ≠ canvas). Earlier comment claimed sm_preview
/// heap-corrupts on 40×40; that was reproduced (`corrupted size vs. prev_size`)
/// and fixed in native preview_pixels (aligned padded sws stride). Kept as a
/// regression size rather than only 80×80.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

Map<String, dynamic> twoTrackLowerVideoUpperImage() {
  final base =
      jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
          as Map<String, dynamic>;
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
    'packagePath':
        'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a29',
    'role': 'original',
  });
  base['blobs'] = blobs;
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
  base['sequences'][0]['duration'] = {'n': '1', 'd': 10};
  for (final clip in [lowerClip, upperClip]) {
    clip['timelineRange'] = {
      'start': {'n': '0', 'd': 1},
      'duration': {'n': '1', 'd': 10},
    };
    clip['sourceRange'] = {
      'start': {'n': '0', 'd': 1},
      'duration': {'n': '1', 'd': 10},
    };
  }
  return base;
}

void main() {
  final lib = _mediaLibrary();

  test(
    'S5 multi-track: real native still preview letterbox pads leave lower red',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-lb-native-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      // 40×40 white PNG — intrinsic ≠ fixture canvas (320×180).
      final png = File('${root.path}/still.png');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=white:s=40x40:d=1',
        '-frames:v',
        '1',
        '-y',
        png.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      final media = NativeMedia.open(
        lib,
        Namespace('studio', 'local', 's5-lb-native'),
      );
      addTearDown(media.close);

      final raw = await media.previewAsync(png, Q.of(0));
      expect(raw['width'], 40, reason: 'sm_preview must return intrinsic width');
      expect(raw['height'], 40, reason: 'sm_preview must return intrinsic height');
      final rawRgba = (raw['rgba'] as List).cast<int>();
      expect(rawRgba[3], 255, reason: 'still pixels themselves are opaque');
      // Corners of the INTRINSIC still are white, not canvas letterbox black.
      expect(rawRgba[0], greaterThan(200));

      final json = twoTrackLowerVideoUpperImage();
      final doc = ProjectDocument.fromJson(json);
      final canvasW = json['sequences'][0]['canvas']['width'] as int;
      final canvasH = json['sequences'][0]['canvas']['height'] as int;
      expect(canvasW, isNot(40));
      expect(canvasH, isNot(40));

      var sawNativeImage = false;
      final source = S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (d, t) async {
          final tracks = (d.toJson()['sequences'][0]['tracks'] as List)
              .where((t) => t['kind'] == 'video')
              .toList();
          expect(tracks.length, 1);
          final item = (tracks.first['items'] as List).first as Map;
          final assetId = item['source']['id'] as String;
          final asset = (d.toJson()['assets'] as List)
              .cast<Map>()
              .singleWhere((a) => a['id'] == assetId);
          if (asset['kind'] == 'image') {
            final p = await media.previewAsync(png, t);
            final frame = SourcePreviewFrame(p);
            sawNativeImage = true;
            // If this were already canvas-sized with opaque black pads,
            // Dart padAlpha:0 fit would not run and corners would go black.
            expect(frame.width, 40);
            expect(frame.height, 40);
            expect(frame.rgba[3], 255);
            return frame;
          }
          final rgba = List<int>.filled(canvasW * canvasH * 4, 0);
          for (var i = 0; i < canvasW * canvasH; i++) {
            rgba[i * 4] = 200;
            rgba[i * 4 + 3] = 255;
          }
          return SourcePreviewFrame({
            'width': canvasW,
            'height': canvasH,
            'rgba': rgba,
            'pts': '0',
            'startPts': '0',
            'timeBase': {'n': '1', 'd': 1},
            'packetsRead': 1,
          });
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

      expect(sawNativeImage, isTrue);
      expect(pixels.width, canvasW);
      expect(pixels.height, canvasH);
      expect(
        [pixels.rgba[0], pixels.rgba[1], pixels.rgba[2], pixels.rgba[3]],
        [200, 0, 0, 255],
        reason:
            'real native still letterbox pad must not cover lower red (design §4.7)',
      );
      final mid = ((canvasH ~/ 2) * canvasW + (canvasW ~/ 2)) * 4;
      expect(pixels.rgba[mid], greaterThan(200));
      expect(pixels.rgba[mid + 1], greaterThan(200));
      expect(pixels.rgba[mid + 2], greaterThan(200));
      expect(pixels.rgba[mid + 3], 255);
      for (var i = 3; i < pixels.rgba.length; i += 4) {
        expect(pixels.rgba[i], 255);
      }
    },
  );
}
