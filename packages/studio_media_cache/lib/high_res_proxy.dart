/// High-resolution proxy grading policy and seamless proxy/master switch.
/// Web-safe: this library does not import dart:io.
library;

import 'dart:async';

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'proxy_relink.dart';

/// Proxy quality tiers used for high-res auto grading.
enum HighResProxyTier { half, quarter, lightweight540p, proxy720p }

/// Classification of a source media asset for proxy recommendations.
enum HighResMediaClass {
  sdOrHd,
  uhd4k,
  uhd8k,
  highFrameRate,
  highBitrate,
}

/// Deterministic output geometry and cache key for one proxy grade.
final class HighResProxyPlan {
  HighResProxyPlan({
    required this.tier,
    required this.mediaClass,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.targetBitrateKbps,
    required this.cacheKey,
    required this.reasonZh,
    required this.reasonEn,
    this.frameRate,
    this.bitrateBps,
  });

  final HighResProxyTier tier;
  final HighResMediaClass mediaClass;
  final int sourceWidth, sourceHeight, outputWidth, outputHeight;
  final int targetBitrateKbps;
  final String cacheKey;
  final String reasonZh, reasonEn;
  final double? frameRate;
  final int? bitrateBps;

  /// Maps half/quarter to the existing [ProxyMode]; 540p/720p stay distinct.
  ProxyMode? get legacyProxyMode => switch (tier) {
    HighResProxyTier.half => ProxyMode.half,
    HighResProxyTier.quarter => ProxyMode.quarter,
    HighResProxyTier.lightweight540p => null,
    HighResProxyTier.proxy720p => null,
  };

  Map<String, Object?> toJson() => {
    'bitrateBps': bitrateBps,
    'cacheKey': cacheKey,
    'frameRate': frameRate,
    'mediaClass': mediaClass.name,
    'outputHeight': outputHeight,
    'outputWidth': outputWidth,
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'targetBitrateKbps': targetBitrateKbps,
    'tier': tier.name,
  };
}

/// Pure Dart policy: grade 4K/8K/high-fps/high-bitrate media into even-aligned
/// proxy dimensions with a stable cache key. Never opens files.
final class HighResProxyPolicy {
  const HighResProxyPolicy({
    this.highBitrateThresholdBps = 40000000,
    this.highFrameRateThreshold = 48,
  });

  final int highBitrateThresholdBps;
  final double highFrameRateThreshold;

  static int evenAlign(int value) {
    if (value < 2) return 2;
    return value.isEven ? value : value - 1;
  }

  /// Smallest even integer >= [value] (min 2). Used by proxy720p long edge.
  /// Unlike [evenAlign], this rounds up so a single proportional scale fits.
  static int evenAlignUp(int value) {
    if (value < 2) return 2;
    return value.isEven ? value : value + 1;
  }

  /// Design 3.10: generate proxy 720P only when source short side is > 720.
  static bool shouldGenerateProxy720p({
    required int sourceWidth,
    required int sourceHeight,
  }) {
    if (sourceWidth < 1 || sourceHeight < 1) {
      throw ArgumentError('source dimensions must be >= 1');
    }
    final shortSide =
        sourceWidth < sourceHeight ? sourceWidth : sourceHeight;
    return shortSide > 720;
  }

  HighResMediaClass classify({
    required int width,
    required int height,
    double? frameRate,
    int? bitrateBps,
  }) {
    final longEdge = width > height ? width : height;
    if (longEdge >= 7680) return HighResMediaClass.uhd8k;
    if (longEdge >= 3840) return HighResMediaClass.uhd4k;
    if (frameRate != null && frameRate >= highFrameRateThreshold) {
      return HighResMediaClass.highFrameRate;
    }
    if (bitrateBps != null && bitrateBps >= highBitrateThresholdBps) {
      return HighResMediaClass.highBitrate;
    }
    return HighResMediaClass.sdOrHd;
  }

  HighResProxyTier recommendTier(HighResMediaClass mediaClass) =>
      switch (mediaClass) {
        HighResMediaClass.uhd8k => HighResProxyTier.lightweight540p,
        HighResMediaClass.uhd4k => HighResProxyTier.quarter,
        HighResMediaClass.highFrameRate => HighResProxyTier.quarter,
        HighResMediaClass.highBitrate => HighResProxyTier.half,
        HighResMediaClass.sdOrHd => HighResProxyTier.half,
      };

  (int, int) outputSize({
    required int sourceWidth,
    required int sourceHeight,
    required HighResProxyTier tier,
  }) {
    if (sourceWidth < 2 || sourceHeight < 2) {
      throw ArgumentError('source dimensions must be >= 2');
    }
    switch (tier) {
      case HighResProxyTier.half:
        return (
          evenAlign(sourceWidth ~/ 2),
          evenAlign(sourceHeight ~/ 2),
        );
      case HighResProxyTier.quarter:
        return (
          evenAlign(sourceWidth ~/ 4),
          evenAlign(sourceHeight ~/ 4),
        );
      case HighResProxyTier.lightweight540p:
        const targetH = 540;
        final scaledW = (sourceWidth * targetH / sourceHeight).round();
        return (evenAlign(scaledW), evenAlign(targetH));
      case HighResProxyTier.proxy720p:
        if (!shouldGenerateProxy720p(
          sourceWidth: sourceWidth,
          sourceHeight: sourceHeight,
        )) {
          throw ArgumentError(
            'proxy720p is not generated when source short side is <= 720',
          );
        }
        const short = 720;
        // Landscape (width >= height): fix height 720; portrait: fix width 720.
        if (sourceWidth >= sourceHeight) {
          final computedCeil =
              (sourceWidth * short + sourceHeight - 1) ~/ sourceHeight;
          return (evenAlignUp(computedCeil), short);
        }
        final computedCeil =
            (sourceHeight * short + sourceWidth - 1) ~/ sourceWidth;
        return (short, evenAlignUp(computedCeil));
    }
  }

  int targetBitrateKbps({
    required HighResProxyTier tier,
    required HighResMediaClass mediaClass,
  }) =>
      switch (tier) {
        HighResProxyTier.half => mediaClass == HighResMediaClass.uhd8k ? 12000 : 8000,
        HighResProxyTier.quarter => 4000,
        HighResProxyTier.lightweight540p => 2500,
        // Provisional proxy bitrate; design 3.10 did not fix a kbps number.
        HighResProxyTier.proxy720p => 5000,
      };

  String cacheKey({
    required String sourceHash,
    required HighResProxyTier tier,
    required int outputWidth,
    required int outputHeight,
    required int targetBitrateKbps,
  }) {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sourceHash)) {
      throw ArgumentError('sourceHash must be a 64-char lowercase hex SHA-256');
    }
    final payload = jsonEncode({
      'bitrate': targetBitrateKbps,
      'h': outputHeight,
      'schema': 'studio.highResProxy.v1',
      'sourceHash': sourceHash,
      'tier': tier.name,
      'w': outputWidth,
    });
    return sha256.convert(utf8.encode(payload)).toString();
  }

  /// Returns null when [preferredTier] is proxy720p and the source short side
  /// is <= 720: the caller skips explicitly and no proxy file is generated
  /// (no same-size copy, no upscale). Other tiers always return a plan.
  HighResProxyPlan? plan({
    required String sourceHash,
    required int width,
    required int height,
    double? frameRate,
    int? bitrateBps,
    HighResProxyTier? preferredTier,
  }) {
    final mediaClass = classify(
      width: width,
      height: height,
      frameRate: frameRate,
      bitrateBps: bitrateBps,
    );
    final tier = preferredTier ?? recommendTier(mediaClass);
    if (tier == HighResProxyTier.proxy720p &&
        !shouldGenerateProxy720p(sourceWidth: width, sourceHeight: height)) {
      return null;
    }
    final size = outputSize(
      sourceWidth: width,
      sourceHeight: height,
      tier: tier,
    );
    final bitrate = targetBitrateKbps(tier: tier, mediaClass: mediaClass);
    final key = cacheKey(
      sourceHash: sourceHash,
      tier: tier,
      outputWidth: size.$1,
      outputHeight: size.$2,
      targetBitrateKbps: bitrate,
    );
    return HighResProxyPlan(
      tier: tier,
      mediaClass: mediaClass,
      sourceWidth: width,
      sourceHeight: height,
      outputWidth: size.$1,
      outputHeight: size.$2,
      targetBitrateKbps: bitrate,
      cacheKey: key,
      frameRate: frameRate,
      bitrateBps: bitrateBps,
      reasonZh:
          '将 ${width}x$height（$mediaClass）分级为 ${tier.name} '
          '→ ${size.$1}x${size.$2} @ ${bitrate}kbps。',
      reasonEn:
          'Graded ${width}x$height ($mediaClass) to ${tier.name} '
          '→ ${size.$1}x${size.$2} @ ${bitrate}kbps.',
    );
  }
}

/// Playback vs export path resolution. Export always uses the master.
final class ProxyPlaybackDecision {
  const ProxyPlaybackDecision({
    required this.uri,
    required this.usingProxy,
    required this.fellBackToMaster,
    required this.exportAlwaysMaster,
    required this.noteZh,
    required this.noteEn,
  });

  final String uri;
  final bool usingProxy;
  final bool fellBackToMaster;
  final bool exportAlwaysMaster;
  final String noteZh, noteEn;
}

/// Seamless proxy/master switch for edit playback; export path is always master.
final class ProxyPlaybackSwitchController {
  ProxyPlaybackSwitchController({
    this.preferProxyForEdit = true,
  });

  bool preferProxyForEdit;

  ProxyPlaybackDecision resolvePathForPlayback({
    required String masterUri,
    String? proxyUri,
    bool proxyReady = false,
  }) {
    if (preferProxyForEdit && proxyReady && proxyUri != null && proxyUri.isNotEmpty) {
      return ProxyPlaybackDecision(
        uri: proxyUri,
        usingProxy: true,
        fellBackToMaster: false,
        exportAlwaysMaster: true,
        noteZh: '编辑预览使用已就绪代理；导出仍强制使用高分母版。',
        noteEn:
            'Edit playback uses the ready proxy; export still forces the '
            'high-res master.',
      );
    }
    return ProxyPlaybackDecision(
      uri: masterUri,
      usingProxy: false,
      fellBackToMaster: preferProxyForEdit,
      exportAlwaysMaster: true,
      noteZh: preferProxyForEdit
          ? '代理尚未就绪，编辑预览诚实回退母版；导出仍使用高分母版。'
          : '编辑预览使用高分母版；导出始终使用高分母版。',
      noteEn: preferProxyForEdit
          ? 'Proxy is not ready; edit playback honestly falls back to the '
              'master. Export still uses the high-res master.'
          : 'Edit playback uses the high-res master; export always uses the '
              'high-res master.',
    );
  }

  /// Export must never accidentally pick a proxy path.
  String resolvePathForExport({required String masterUri, String? proxyUri}) {
    if (masterUri.isEmpty) {
      throw ArgumentError('masterUri must not be empty for export');
    }
    // Intentionally ignore proxyUri.
    return masterUri;
  }
}


/// Result of a proxy transcode attempt (shared Web/desktop contract).
final class ProxyTranscodeResult {
  const ProxyTranscodeResult({
    required this.outputPath,
    required this.cacheHit,
    required this.cancelled,
    required this.outputWidth,
    required this.outputHeight,
    required this.sizeBytes,
  });

  final String outputPath;
  final bool cacheHit;
  final bool cancelled;
  final int outputWidth, outputHeight, sizeBytes;
}

/// Port for generating high-res proxies.
abstract class ProxyTranscoderPort {
  Future<ProxyTranscodeResult> transcode({
    required String sourcePath,
    required String outputPath,
    required HighResProxyPlan plan,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  });
}

/// Honest Web / unsupported-platform stub (no dart:io).
final class UnavailableProxyTranscoder implements ProxyTranscoderPort {
  const UnavailableProxyTranscoder({
    this.reasonZh = '当前平台不可用真实 FFmpeg 代理转码。',
    this.reasonEn =
        'Real FFmpeg proxy transcoding is unavailable on this platform.',
  });

  final String reasonZh, reasonEn;

  @override
  Future<ProxyTranscodeResult> transcode({
    required String sourcePath,
    required String outputPath,
    required HighResProxyPlan plan,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  }) async {
    throw UnsupportedError('$reasonZh / $reasonEn');
  }
}

/// FFmpeg `-vf` chain for one proxy grade.
///
/// proxy720p (design 3.10): scale once proportionally so the whole picture
/// fits inside the output (short side 720), then pad the <2 px left on the
/// long edge with opaque black. Not `scale=outW:outH`, which would stretch.
/// `setsar=1` keeps square pixels so the pad does not change display aspect.
/// half, quarter, lightweight540p keep the existing scale filter unchanged.
String proxyVideoFilter(HighResProxyPlan plan) {
  final w = plan.outputWidth, h = plan.outputHeight;
  if (plan.tier == HighResProxyTier.proxy720p) {
    // Scale in 4:4:4 so an odd scaled long edge (e.g. 1279) is not rounded by
    // 4:2:0 chroma; the encoder converts the padded even output afterwards.
    return 'format=yuv444p,scale=$w:$h:force_original_aspect_ratio=decrease,'
        'pad=$w:$h:(ow-iw)/2:(oh-ih)/2:black,setsar=1';
  }
  return 'scale=$w:$h:flags=fast_bilinear';
}
