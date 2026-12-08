import 'dart:io';
import 'dart:typed_data';

import 'package:studio_web_media/studio_web_media.dart';

/// Chrome-spike MP4 (ADR 0594). Real ftyp — not studweb1 padding.
Uint8List loadWebRealEncodeFixture() {
  final candidates = [
    'test/fixtures/tiny-avc-webcodecs-mediabunny.mp4',
    'packages/studio_web_media/test/fixtures/tiny-avc-webcodecs-mediabunny.mp4',
    '../packages/studio_web_media/test/fixtures/tiny-avc-webcodecs-mediabunny.mp4',
    '../../packages/studio_web_media/test/fixtures/tiny-avc-webcodecs-mediabunny.mp4',
  ];
  for (final path in candidates) {
    final f = File(path);
    if (f.existsSync()) {
      final bytes = f.readAsBytesSync();
      if (!looksLikeMp4Ftyp(bytes)) {
        throw StateError('fixture missing ftyp: $path');
      }
      if (looksLikeStudwebSynthetic(bytes)) {
        throw StateError('fixture is synthetic studweb1: $path');
      }
      return Uint8List.fromList(bytes);
    }
  }
  throw StateError('ADR 0594 fixture tiny-avc-webcodecs-mediabunny.mp4 not found');
}

WebEncodePipeline fixtureEncodePipeline() =>
    FixtureWebEncodePipeline(loadWebRealEncodeFixture());
