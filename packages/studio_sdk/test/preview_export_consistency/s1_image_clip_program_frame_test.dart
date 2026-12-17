import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/preview_cache.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:test/test.dart';

ProjectDocument imageAssetTimeline() {
  final document =
      jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
          as Map<String, dynamic>;
  document['assets'][0]['kind'] = 'image';
  document['assets'][0]['streams'] = [];
  document['assets'][0]['name'] = 'still.png';
  document['sequences'][0]['tracks'][0]['items'][0]['source']['streamId'] =
      null;
  return ProjectDocument.fromJson(document);
}

SourcePreviewFrame solid({
  required int width,
  required int height,
  required int r,
  required int g,
  required int b,
}) {
  final rgba = List<int>.filled(width * height * 4, 0);
  for (var i = 0; i < width * height; i++) {
    final o = i * 4;
    rgba[o] = r;
    rgba[o + 1] = g;
    rgba[o + 2] = b;
    rgba[o + 3] = 255;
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

void main() {
  test(
    'S1NativeCpuFrameSource places a still image Asset onto the opaque-black '
    'program canvas (proportional fit, centered)',
    () async {
      final doc = imageAssetTimeline();
      final canvasW =
          doc.toJson()['sequences'][0]['canvas']['width'] as int; // 320
      final canvasH =
          doc.toJson()['sequences'][0]['canvas']['height'] as int; // 180
      final source = S1NativeCpuFrameSource(
        liveDocument: () => doc,
        // Still decode returns intrinsic size ≠ canvas; compositor must fit.
        previewDocumentAt: (d, t) async => solid(
          width: 40,
          height: 40,
          r: 255,
          g: 255,
          b: 255,
        ),
      );
      final pixels = await source(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {'clip': '1'},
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
      // Corners stay opaque black (letterbox); center is white from the still.
      expect(pixels.rgba[0], 0);
      expect(pixels.rgba[1], 0);
      expect(pixels.rgba[2], 0);
      expect(pixels.rgba[3], 255);
      final mid = ((canvasH ~/ 2) * canvasW + (canvasW ~/ 2)) * 4;
      expect(pixels.rgba[mid], 255);
      expect(pixels.rgba[mid + 1], 255);
      expect(pixels.rgba[mid + 2], 255);
      expect(pixels.rgba[mid + 3], 255);
    },
  );
}
