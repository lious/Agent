import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_interchange/studio_interchange.dart';

import 'web_media_port.dart';

/// ADR 0594/0597 — encode/mux pipeline behind [WebMediaRenderExecutor].
/// Browser: WebCodecs + mediabunny (H.264, optional AAC). VM: Chrome-spike
/// fixtures with real `ftyp` (and audio when requested). Never `studweb1`.
final class WebEncodeRequest {
  const WebEncodeRequest({
    required this.jobId,
    required this.codec,
    required this.container,
    required this.width,
    required this.height,
    required this.durationUs,
    required this.frameCount,
    this.fps = 10,
    this.bitrate = 400000,
    this.audioCodec,
    this.includeAudio = false,
    this.inputCount = 1,
    this.isCancelled,
    this.onProgress,
  });

  final String jobId;
  final String codec;
  final String container;
  final int width;
  final int height;
  final int durationUs;
  final int frameCount;
  final int fps;
  final int bitrate;
  final String? audioCodec;
  final bool includeAudio;
  final int inputCount;
  final bool Function()? isCancelled;
  final void Function(double progress)? onProgress;
}

abstract interface class WebEncodePipeline {
  String get pipelineNote;

  Future<Uint8List> encode(WebEncodeRequest request);
}

bool looksLikeMp4Ftyp(Uint8List bytes) {
  if (bytes.length < 8) return false;
  return bytes[4] == 0x66 &&
      bytes[5] == 0x74 &&
      bytes[6] == 0x79 &&
      bytes[7] == 0x70; // ftyp
}

bool looksLikeStudwebSynthetic(Uint8List bytes) {
  const prefix = 'studweb1|';
  if (bytes.length < prefix.length) return false;
  return utf8.decode(bytes.sublist(0, prefix.length), allowMalformed: true) ==
      prefix;
}

/// Scans for ISO-BMFF audio sample-entry / handler hints (`mp4a` or `soun`).
bool looksLikeMp4HasAudioTrack(Uint8List bytes) {
  for (var i = 0; i < bytes.length - 3; i++) {
    final a = bytes[i], b = bytes[i + 1], c = bytes[i + 2], d = bytes[i + 3];
    if (a == 0x6d && b == 0x70 && c == 0x34 && d == 0x61) return true; // mp4a
    if (a == 0x73 && b == 0x6f && c == 0x75 && d == 0x6e) return true; // soun
  }
  return false;
}

/// VM / test pipeline: returns Chrome-spike fixture bytes (real MP4).
final class FixtureWebEncodePipeline implements WebEncodePipeline {
  FixtureWebEncodePipeline(
    this.bytes, {
    this.pipelineNote = 'webcodecs+mediabunny',
    this.requireAudioTrack = false,
  });

  final Uint8List bytes;
  final bool requireAudioTrack;

  @override
  final String pipelineNote;

  @override
  Future<Uint8List> encode(WebEncodeRequest request) async {
    if (request.isCancelled?.call() == true) {
      throw const RenderExecutionException('RENDER_CANCELLED');
    }
    if (request.inputCount > 1) {
      throw RenderExecutionException(
        'WEB_ENCODE_MULTI_INPUT_DEMUX_UNSUPPORTED',
        'inputCount=${request.inputCount}',
      );
    }
    if (request.container != 'mp4' || !request.codec.startsWith('avc1')) {
      throw RenderExecutionException(
        codecUnsupported,
        '${request.codec}/${request.container}',
      );
    }
    if (request.includeAudio &&
        request.audioCodec != null &&
        request.audioCodec != 'mp4a.40.2') {
      throw RenderExecutionException(codecUnsupported, request.audioCodec!);
    }
    if (bytes.isEmpty || !looksLikeMp4Ftyp(bytes)) {
      throw const RenderExecutionException(
        'WEB_ENCODE_FIXTURE_INVALID',
        'fixture missing ftyp',
      );
    }
    if (looksLikeStudwebSynthetic(bytes)) {
      throw const RenderExecutionException(
        'WEB_ENCODE_SYNTHETIC_FORBIDDEN',
        'studweb1 padding is not real encode',
      );
    }
    final needAudio = request.includeAudio || requireAudioTrack;
    if (needAudio && !looksLikeMp4HasAudioTrack(bytes)) {
      throw const RenderExecutionException(
        'WEB_ENCODE_AUDIO_MISSING',
        'fixture missing mp4a/soun',
      );
    }
    request.onProgress?.call(0.5);
    if (request.isCancelled?.call() == true) {
      throw const RenderExecutionException('RENDER_CANCELLED');
    }
    request.onProgress?.call(1);
    return Uint8List.fromList(bytes);
  }
}
