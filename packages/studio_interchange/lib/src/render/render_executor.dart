/// Platform-agnostic render execution contracts. Web-safe: no dart:io.
library;

import 'export_preset.dart';
import '../model/time.dart';

/// One ordered media contribution on the export timeline.
final class RenderInputClip {
  const RenderInputClip({
    required this.path,
    required this.timelineStartUs,
    required this.durationUs,
    this.sourceInUs = 0,
    this.rate = 1,
    this.hasVideo = true,
    this.hasAudio = true,
  });

  final String path;
  final int timelineStartUs;
  final int durationUs;
  final int sourceInUs;
  final double rate;
  final bool hasVideo;
  final bool hasAudio;

  Map<String, Object?> toJson() => {
    'path': path,
    'timelineStartUs': timelineStartUs,
    'durationUs': durationUs,
    'sourceInUs': sourceInUs,
    'rate': rate,
    'hasVideo': hasVideo,
    'hasAudio': hasAudio,
  };
}

/// Deterministic request handed to a [RenderJobExecutor].
final class RenderExecutionRequest {
  const RenderExecutionRequest({
    required this.jobId,
    required this.preset,
    required this.outputPath,
    required this.inputs,
    required this.fingerprint,
    required this.range,
    this.onProgress,
    this.isCancelled,
    this.videoFilterComplex = '',
    this.audioFilterComplex = '',
  });

  final String jobId;
  final ExportPreset preset;
  final String outputPath;
  final List<RenderInputClip> inputs;
  final String fingerprint;
  final InterchangeRange range;
  final void Function(double progress)? onProgress;
  final bool Function()? isCancelled;

  /// Optional Phase 36 baked video `filter_complex` for export apply.
  /// Empty (default) means do not hang `-filter_complex` for video.
  final String videoFilterComplex;

  /// Optional Phase 36 baked audio `filter_complex` for export apply.
  /// Empty (default) means do not hang `-filter_complex` for audio.
  final String audioFilterComplex;
}

/// Successful local or cache-hit render. Never invent this for Web.
final class RenderExecutionResult {
  const RenderExecutionResult({
    required this.outputPath,
    required this.cacheHit,
    required this.durationUs,
    this.encoderNote,
    this.bytes = 0,
  });

  final String outputPath;
  final bool cacheHit;
  final int durationUs;
  final String? encoderNote;
  final int bytes;
}

/// Thrown for honest capability / tool failures (never silent success).
final class RenderExecutionException implements Exception {
  const RenderExecutionException(this.code, [this.detail]);
  final String code;
  final String? detail;
  @override
  String toString() => detail == null ? code : '$code: $detail';
}

/// Platform-agnostic encode/cancel surface.
abstract interface class RenderJobExecutor {
  /// Human-readable capability note for UI banners.
  String get capabilityNote;

  /// Whether this executor can produce local encoded files.
  bool get supportsLocalEncode;

  Future<RenderExecutionResult> execute(RenderExecutionRequest request);

  /// Best-effort cancel of an in-flight [jobId]. Idempotent.
  Future<void> cancel(String jobId);
}

/// Web / test fallback: never fabricates output files.
final class UnavailableRenderExecutor implements RenderJobExecutor {
  const UnavailableRenderExecutor({
    this.reason = 'Web 端暂不支持本地 FFmpeg 编码，请在桌面端运行队列导出',
  });

  final String reason;

  @override
  String get capabilityNote => reason;

  @override
  bool get supportsLocalEncode => false;

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    throw RenderExecutionException('RENDER_EXECUTOR_UNAVAILABLE', reason);
  }

  @override
  Future<void> cancel(String jobId) async {}
}

/// Optional opaque existence probe used before claiming a cache hit.
typedef RenderPayloadExists = Future<bool> Function(String payloadRef);
