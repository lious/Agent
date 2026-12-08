import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_web_media/studio_web_media.dart';

/// ADR 0594/0597 — JS bridge to `window.studioWebEncode`
/// (WebCodecs VideoEncoder + AAC mux via mediabunny). Not ffmpeg.wasm.
final class BrowserJsWebEncodePipeline implements WebEncodePipeline {
  const BrowserJsWebEncodePipeline();

  @override
  String get pipelineNote => 'WebCodecs.VideoEncoder+AAC+mediabunny@1.66.5';

  @override
  Future<Uint8List> encode(WebEncodeRequest request) async {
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
    if (!globalContext.has('studioWebEncode')) {
      throw const RenderExecutionException(
        'WEB_ENCODE_BRIDGE_UNAVAILABLE',
        'window.studioWebEncode missing — load studio_web_encode.mjs',
      );
    }
    if (request.isCancelled?.call() == true) {
      throw const RenderExecutionException('RENDER_CANCELLED');
    }

    final jsReq = JSObject();
    jsReq.setProperty('codec'.toJS, request.codec.toJS);
    jsReq.setProperty('width'.toJS, request.width.toJS);
    jsReq.setProperty('height'.toJS, request.height.toJS);
    jsReq.setProperty('frameCount'.toJS, request.frameCount.toJS);
    jsReq.setProperty('fps'.toJS, request.fps.toJS);
    jsReq.setProperty('bitrate'.toJS, request.bitrate.toJS);
    jsReq.setProperty('jobId'.toJS, request.jobId.toJS);
    jsReq.setProperty('includeAudio'.toJS, request.includeAudio.toJS);
    jsReq.setProperty('inputCount'.toJS, request.inputCount.toJS);
    if (request.audioCodec != null) {
      jsReq.setProperty('audioCodec'.toJS, request.audioCodec!.toJS);
    }
    jsReq.setProperty(
      'isCancelled'.toJS,
      (() => request.isCancelled?.call() == true).toJS,
    );
    if (request.onProgress != null) {
      jsReq.setProperty(
        'onProgress'.toJS,
        ((JSAny? p) {
          final n = p == null ? 0.0 : (p as JSNumber).toDartDouble;
          request.onProgress?.call(n);
        }).toJS,
      );
    }

    final fn = globalContext.getProperty('studioWebEncode'.toJS) as JSFunction;
    final maybePromise = fn.callAsFunction(globalContext, jsReq);
    if (maybePromise == null) {
      throw const RenderExecutionException(
        'WEB_ENCODE_BRIDGE_BAD_RESULT',
        'studioWebEncode returned null',
      );
    }
    final settled = await (maybePromise as JSPromise<JSAny?>).toDart;
    final raw = settled?.dartify();
    if (raw is! Map) {
      throw const RenderExecutionException(
        'WEB_ENCODE_BRIDGE_BAD_RESULT',
        'studioWebEncode returned non-object',
      );
    }
    final map = Map<Object?, Object?>.from(raw);
    if (map['ok'] != true) {
      throw RenderExecutionException(
        '${map['code'] ?? 'WEB_ENCODE_FAILED'}',
        '${map['detail'] ?? ''}',
      );
    }
    final b64 = map['bytesBase64'];
    if (b64 is! String || b64.isEmpty) {
      throw const RenderExecutionException(
        'WEB_ENCODE_EMPTY',
        'missing bytesBase64',
      );
    }
    final bytes = base64Decode(b64);
    if (!looksLikeMp4Ftyp(bytes)) {
      throw const RenderExecutionException(
        'WEB_ENCODE_NOT_MP4',
        'bridge output missing ftyp',
      );
    }
    if (looksLikeStudwebSynthetic(bytes)) {
      throw const RenderExecutionException(
        'WEB_ENCODE_SYNTHETIC_FORBIDDEN',
        'studweb1 padding is not real encode',
      );
    }
    if (request.includeAudio && !looksLikeMp4HasAudioTrack(bytes)) {
      throw const RenderExecutionException(
        'WEB_ENCODE_AUDIO_MISSING',
        'bridge output missing mp4a/soun',
      );
    }
    return Uint8List.fromList(bytes);
  }
}
