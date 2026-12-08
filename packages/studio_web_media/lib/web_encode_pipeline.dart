import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_interchange/studio_interchange.dart';

import 'web_media_port.dart';

/// ADR 0594 — encode/mux pipeline behind [WebMediaRenderExecutor].
/// Browser host uses WebCodecs + mediabunny; VM tests inject fixture bytes
/// produced by the Chrome spike (real `ftyp` MP4), never `studweb1` padding.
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
  final bool Function()? isCancelled;
  final void Function(double progress)? onProgress;
}

abstract interface class WebEncodePipeline {
  /// Human label for encoderNote (e.g. WebCodecs.VideoEncoder+mediabunny).
  String get pipelineNote;

  Future<Uint8List> encode(WebEncodeRequest request);
}

/// True when [bytes] look like an ISO BMFF MP4 (`….ftyp…` at offset 4).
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

/// VM / test pipeline: returns Chrome-spike fixture bytes (real MP4).
final class FixtureWebEncodePipeline implements WebEncodePipeline {
  FixtureWebEncodePipeline(this.bytes, {this.pipelineNote = 'webcodecs+mediabunny'});

  final Uint8List bytes;

  @override
  final String pipelineNote;

  @override
  Future<Uint8List> encode(WebEncodeRequest request) async {
    if (request.isCancelled?.call() == true) {
      throw const RenderExecutionException('RENDER_CANCELLED');
    }
    if (request.container != 'mp4' || !request.codec.startsWith('avc1')) {
      throw RenderExecutionException(
        codecUnsupported,
        '${request.codec}/${request.container}',
      );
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
    request.onProgress?.call(0.5);
    if (request.isCancelled?.call() == true) {
      throw const RenderExecutionException('RENDER_CANCELLED');
    }
    request.onProgress?.call(1);
    return Uint8List.fromList(bytes);
  }
}
