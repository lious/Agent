import 'dart:io';
import 'dart:typed_data';

import 'package:studio_web_media/studio_web_media.dart';

Uint8List _loadNamed(String name) {
  final candidates = [
    'test/fixtures/$name',
    'packages/studio_web_media/test/fixtures/$name',
    '../packages/studio_web_media/test/fixtures/$name',
    '../../packages/studio_web_media/test/fixtures/$name',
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
  throw StateError('ADR fixture $name not found');
}

/// Prefer H.264+AAC spike fixture; fall back to video-only.
Uint8List loadWebRealEncodeFixture({bool requireAudio = true}) {
  try {
    final av = _loadNamed('tiny-avc-aac-webcodecs-mediabunny.mp4');
    if (requireAudio && !looksLikeMp4HasAudioTrack(av)) {
      throw StateError('A/V fixture missing audio track');
    }
    return av;
  } catch (_) {
    final v = _loadNamed('tiny-avc-webcodecs-mediabunny.mp4');
    if (requireAudio && !looksLikeMp4HasAudioTrack(v)) {
      throw StateError('default fixture missing audio; need ADR 0597 A/V fixture');
    }
    return v;
  }
}

WebEncodePipeline fixtureEncodePipeline({bool requireAudio = true}) =>
    FixtureWebEncodePipeline(
      loadWebRealEncodeFixture(requireAudio: requireAudio),
      requireAudioTrack: requireAudio,
      pipelineNote: 'webcodecs+mediabunny',
    );
