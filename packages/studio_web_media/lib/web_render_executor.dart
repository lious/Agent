import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_interchange/studio_interchange.dart';

import 'web_library.dart';
import 'web_encode_pipeline.dart';
import 'web_media_port.dart';

/// ADR 0593/0594 — Web-safe [RenderJobExecutor] over WebCodecs + mediabunny
/// mux (mp4box demux admit). Not ffmpeg.wasm / native FFmpeg. ADR 0594
/// retires synthetic studweb1 receipts. 60s formal still open unless measured.
final class WebOutputVault {
  final Map<String, Uint8List> _bytes = {};

  void put(String path, Uint8List data) {
    if (path.isEmpty || data.isEmpty) {
      throw const StudioException('INVALID_ID', 'output');
    }
    _bytes[path] = Uint8List.fromList(data);
  }

  Uint8List? bytesFor(String path) => _bytes[path];

  bool hasNonEmpty(String path) {
    final b = _bytes[path];
    return b != null && b.isNotEmpty;
  }

  int get entries => _bytes.length;
}

/// Maps [ExportPreset] video/audio codecs to WebCodecs-style ids.
String? webVideoCodecId(ExportPreset preset) {
  switch (preset.id) {
    case ExportPresetId.h264:
      return 'avc1.42001e';
    case ExportPresetId.webm:
      return 'vp09.00.10.08';
    case ExportPresetId.prores:
      return null; // WebCodecs path does not admit ProRes encode
    case ExportPresetId.audioOnly:
      return null;
  }
}

String webAudioCodecId(ExportPreset preset) {
  switch (preset.id) {
    case ExportPresetId.h264:
    case ExportPresetId.audioOnly:
      return 'mp4a.40.2';
    case ExportPresetId.webm:
      return 'opus';
    case ExportPresetId.prores:
      return 'pcm_s24le';
  }
}

int _durationUs(InterchangeTime t) =>
    ((t.numerator * 1000000) / t.denominator).round();

final class WebMediaRenderExecutor implements RenderJobExecutor {
  WebMediaRenderExecutor({
    required this.codecHost,
    required this.storage,
    required this.encodePipeline,
    this.browser = WebBrowser.chrome,
    WebOutputVault? vault,
    this.demuxLibraryId = 'mp4box',
    this.muxLibraryId = 'mediabunny',
    this.webCodecsApiPresent = true,
  }) : vault = vault ?? WebOutputVault();

  final WebCodecHost codecHost;
  final FakeOpfsStorage storage;
  final WebEncodePipeline encodePipeline;
  final WebBrowser browser;
  final WebOutputVault vault;
  final String demuxLibraryId;
  final String muxLibraryId;

  /// Whether the host reported a VideoEncoder / WebCodecs API surface.
  final bool webCodecsApiPresent;

  final Set<String> _cancelled = {};
  final Set<String> _inflight = {};

  @override
  String get capabilityNote {
    if (!supportsLocalEncode) {
      if (!webCodecsApiPresent) {
        return 'WebCodecs API 未检测到；本地编码不可用（非 ffmpeg.wasm / 非原生 FFmpeg）';
      }
      if (browser == WebBrowser.safari || browser == WebBrowser.firefox) {
        return '当前浏览器 Web 编码路径未资格化（$browserFeatureUnverified）';
      }
      if (!storage.probe().durable) {
        return '浏览器持久存储未授予或可能被回收：$webStorageEvictionHint';
      }
      return 'Web 本地编码能力未就绪';
    }
    return 'Web 本地编码：WebCodecs + $demuxLibraryId demux / $muxLibraryId mux'
        '（非 ffmpeg.wasm；非原生 FFmpeg；60s 正式矩阵未宣称）';
  }

  @override
  bool get supportsLocalEncode {
    if (!webCodecsApiPresent) return false;
    if (browser == WebBrowser.safari || browser == WebBrowser.firefox) {
      return false;
    }
    if (!storage.probe().durable) return false;
    // At least one first-batch video or audio-only path must be supported.
    final h264 = WebCodecConfig(
      codec: 'avc1.42001e',
      container: 'mp4',
      width: 1280,
      height: 720,
    );
    final aac = WebCodecConfig(codec: 'mp4a.40.2', container: 'mp4');
    return codecHost.isConfigSupported(h264) ||
        codecHost.isConfigSupported(aac);
  }

  @override
  Future<void> cancel(String jobId) async {
    _cancelled.add(jobId);
  }

  bool _isCancelled(RenderExecutionRequest request) {
    if (_cancelled.contains(request.jobId)) return true;
    final probe = request.isCancelled;
    return probe != null && probe();
  }

  void _progress(RenderExecutionRequest request, double value) {
    request.onProgress?.call(value.clamp(0, 1));
  }

  WebCodecConfig _configFor(ExportPreset preset) {
    final video = webVideoCodecId(preset);
    final audio = webAudioCodecId(preset);
    if (preset.isAudioOnly) {
      return WebCodecConfig(codec: audio, container: preset.container);
    }
    if (video == null) {
      throw RenderExecutionException(
        codecUnsupported,
        '${preset.videoCodec ?? preset.id.name} not admitted on WebCodecs path',
      );
    }
    return WebCodecConfig(
      codec: video,
      container: preset.container,
      width: 1280,
      height: 720,
    );
  }

  void _admitLibraries() {
    final compiler = WebLibraryCompiler();
    compiler.admit(
      WebLibraryAdmissionRequest(
        libraryId: demuxLibraryId,
        browser: browser,
        feature: 'mp4-h264-aac',
        codecSupported: true,
        persistentGranted: storage.probe().durable,
        evicted: storage.evicted,
      ),
    );
    compiler.admit(
      WebLibraryAdmissionRequest(
        libraryId: muxLibraryId,
        browser: browser,
        feature: 'mp4-h264-aac',
        codecSupported: true,
        persistentGranted: storage.probe().durable,
        evicted: storage.evicted,
      ),
    );
  }


  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    if (_isCancelled(request)) {
      throw const RenderExecutionException('RENDER_CANCELLED');
    }
    if (!webCodecsApiPresent) {
      throw const RenderExecutionException(
        browserFeatureUnverified,
        'VideoEncoder/WebCodecs API missing',
      );
    }
    if (browser == WebBrowser.safari || browser == WebBrowser.firefox) {
      throw RenderExecutionException(browserFeatureUnverified, browser.name);
    }
    final probe = storage.probe();
    if (!probe.durable) {
      throw RenderExecutionException(
        webStorageNotDurable,
        probe.hint ?? webStorageEvictionHint,
      );
    }
    if (request.inputs.isEmpty) {
      throw const RenderExecutionException(
        'RENDER_INPUT_EMPTY',
        'Web encode requires at least one input clip',
      );
    }
    if (request.outputPath.isEmpty) {
      throw const RenderExecutionException('INVALID_ID', 'outputPath');
    }

    late final WebCodecConfig config;
    try {
      config = _configFor(request.preset);
    } on RenderExecutionException {
      rethrow;
    }

    if (!codecHost.isConfigSupported(config)) {
      throw RenderExecutionException(codecUnsupported, config.codec);
    }

    try {
      _admitLibraries();
    } on StudioException catch (e) {
      throw RenderExecutionException(e.code, e.path);
    }

    _inflight.add(request.jobId);
    try {
      _progress(request, 0.05);
      if (_isCancelled(request)) {
        throw const RenderExecutionException('RENDER_CANCELLED');
      }

      final durationUs = _durationUs(request.range.duration);
      final frameCount = (durationUs ~/ 100000).clamp(2, 30);
      _progress(request, 0.15);
      if (_isCancelled(request)) {
        throw const RenderExecutionException('RENDER_CANCELLED');
      }

      // Protocol commit still closes VideoFrame-style buffers (I-020).
      final port = WebMediaPort(codecHost: codecHost, storage: storage);
      final scratch = port.adopt(
        WebMediaBuffer(id: '${request.jobId}-scratch', bytes: 16),
      );
      final commit = port.commit(config, [scratch]);

      _progress(request, 0.35);
      if (_isCancelled(request)) {
        throw const RenderExecutionException('RENDER_CANCELLED');
      }

      // Multi-input demux/compose not wired — refuse rather than silent drop.
      if (request.inputs.length > 1) {
        throw RenderExecutionException(
          'WEB_ENCODE_MULTI_INPUT_DEMUX_UNSUPPORTED',
          'inputCount=${request.inputs.length}',
        );
      }

      final includeAudio = !request.preset.isAudioOnly &&
          webAudioCodecId(request.preset) == 'mp4a.40.2' &&
          (webVideoCodecId(request.preset)?.startsWith('avc1') ?? false);
      final payload = await encodePipeline.encode(
        WebEncodeRequest(
          jobId: request.jobId,
          codec: config.codec,
          container: request.preset.container,
          width: config.width == 0 ? 320 : config.width,
          height: config.height == 0 ? 240 : config.height,
          durationUs: durationUs,
          frameCount: frameCount,
          audioCodec: includeAudio ? 'mp4a.40.2' : null,
          includeAudio: includeAudio,
          inputCount: request.inputs.length,
          isCancelled: () => _isCancelled(request),
          onProgress: (p) => _progress(request, 0.35 + 0.55 * p),
        ),
      );
      if (payload.isEmpty || looksLikeStudwebSynthetic(payload)) {
        throw const RenderExecutionException(
          'WEB_ENCODE_SYNTHETIC_FORBIDDEN',
          'synthetic studweb1 receipt is not real encode',
        );
      }
      if (request.preset.container == 'mp4' && !looksLikeMp4Ftyp(payload)) {
        throw const RenderExecutionException(
          'WEB_ENCODE_NOT_MP4',
          'mux output missing ftyp',
        );
      }
      if (includeAudio && !looksLikeMp4HasAudioTrack(payload)) {
        throw const RenderExecutionException(
          'WEB_ENCODE_AUDIO_MISSING',
          'mux output missing mp4a/soun',
        );
      }

      final saved = storage.saveProject(bytes: payload.length);
      if (!saved.saved || saved.receiptId == null) {
        throw RenderExecutionException(
          webStorageNotDurable,
          saved.hint ?? webStorageEvictionHint,
        );
      }
      vault.put(request.outputPath, payload);
      _progress(request, 1);

      return RenderExecutionResult(
        outputPath: request.outputPath,
        cacheHit: false,
        durationUs: durationUs,
        bytes: payload.length,
        encoderNote:
            '${encodePipeline.pipelineNote}; commit=${commit.id}; '
            'save=${saved.receiptId}; mux=$muxLibraryId; '
            'inputs=${request.inputs.length}; '
            'audio=${includeAudio ? 'mp4a.40.2' : 'none'}; '
            'multiInputDemux=false',
      );
    } on StudioException catch (e) {
      throw RenderExecutionException(e.code, e.path);
    } finally {
      _inflight.remove(request.jobId);
    }
  }
}
