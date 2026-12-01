/// FFmpeg LGPL commercial-distribution policy and build-probe parser.
/// This library does not import dart:io and does not invent official
/// V-017 digests. I-016–I-019 stay planned until real-device verification.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';

/// Official hardware encoder names accepted by the unified port layer.
const officialHardwareEncoders = <String>{
  'h264_videotoolbox',
  'hevc_videotoolbox',
  'h264_mediacodec',
  'hevc_mediacodec',
  'h264_mf',
  'hevc_mf',
  'h264_vaapi',
  'hevc_vaapi',
};

/// Official LGPL-safe software fallback encoders.
const officialLgplSoftwareFallbacks = <String>{
  'libopenh264',
  'libvpx',
  'libvpx-vp9',
  'mpeg4',
};

/// GPL-only encoders that must never ship in a commercial LGPL-only build.
const officialGplEncoders = <String>{
  'libx264',
  'libx264rgb',
  'libx265',
  'libxvid',
};

/// Build flags that taint a binary for LGPL-only commercial distribution.
const officialGplBuildFlags = <String>{
  '--enable-gpl',
  '--enable-libx264',
  '--enable-libx265',
  '--enable-libxvid',
};

enum HwExecutionPath { hardware, cpuFallback }

final class FfmpegBuildInventory {
  const FfmpegBuildInventory({
    required this.configurationFlags,
    required this.hwaccels,
    required this.encoders,
  });

  final Set<String> configurationFlags;
  final Set<String> hwaccels;
  final Set<String> encoders;

  bool get gplEnabled =>
      configurationFlags.contains('--enable-gpl') ||
      officialGplBuildFlags.intersection(configurationFlags).isNotEmpty ||
      officialGplEncoders.intersection(encoders).isNotEmpty;

  Set<String> get gplFlagsFound => {
    for (final flag in officialGplBuildFlags)
      if (configurationFlags.contains(flag)) flag,
  };

  Set<String> get gplEncodersFound =>
      officialGplEncoders.intersection(encoders);

  Set<String> get hardwareEncodersFound =>
      officialHardwareEncoders.intersection(encoders);

  Set<String> get lgplFallbacksFound =>
      officialLgplSoftwareFallbacks.intersection(encoders);
}

/// Parses already-captured `ffmpeg -buildconf`, `ffmpeg -hwaccels`, and
/// `ffmpeg -encoders` stdout. This parser does not spawn a process.
final class FfmpegBuildProbeParser {
  const FfmpegBuildProbeParser();

  FfmpegBuildInventory parse({
    required String buildconf,
    required String hwaccels,
    required String encoders,
  }) {
    return FfmpegBuildInventory(
      configurationFlags: _flags(buildconf),
      hwaccels: _hwaccels(hwaccels),
      encoders: _encoders(encoders),
    );
  }

  Set<String> _flags(String text) {
    final flags = <String>{};
    final token = RegExp(r'--[A-Za-z0-9][A-Za-z0-9_.-]*');
    for (final match in token.allMatches(text)) {
      flags.add(match.group(0)!);
    }
    return flags;
  }

  Set<String> _hwaccels(String text) {
    final items = <String>{};
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.toLowerCase().startsWith('hardware acceleration')) continue;
      if (line.toLowerCase().startsWith('ffmpeg version')) continue;
      if (line.startsWith('-') || line.startsWith('[')) continue;
      if (RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]*$').hasMatch(line)) {
        items.add(line);
      }
    }
    return items;
  }

  Set<String> _encoders(String text) {
    final items = <String>{};
    final row = RegExp(r'^\s*[A-Z.S]{6}\s+(\S+)');
    for (final raw in text.split('\n')) {
      final match = row.firstMatch(raw);
      if (match != null) items.add(match.group(1)!);
    }
    return items;
  }
}

final class HwCodecSelection {
  const HwCodecSelection({
    required this.encoder,
    required this.executionPath,
    this.fallbackReason,
  });

  final String encoder;
  final HwExecutionPath executionPath;
  final String? fallbackReason;

  bool get isHardware => executionPath == HwExecutionPath.hardware;
}

/// Commercial LGPL distribution guard. [requireLgplOnly] defaults to true
/// so a GPL-tainted FFmpeg is never silently selected for shipping.
final class FfmpegLgplPolicy {
  const FfmpegLgplPolicy({this.requireLgplOnly = true});

  final bool requireLgplOnly;

  void assessBinary(FfmpegBuildInventory inventory) {
    if (!requireLgplOnly) return;
    if (inventory.gplEnabled) {
      throw StudioException(
        hwCodecGplForbidden,
        'gpl=${[...inventory.gplFlagsFound, ...inventory.gplEncodersFound].join(',')}',
      );
    }
  }

  /// Picks an official hardware encoder or an explicit LGPL CPU fallback.
  /// Never reports [HwExecutionPath.hardware] when a CPU copy/fallback
  /// actually happened. GPL encoders are refused with
  /// [hwCodecGplForbidden].
  HwCodecSelection select({
    required FfmpegBuildInventory inventory,
    required String requestedEncoder,
    bool hardwarePreferred = true,
    bool vaapiRenderNodePresent = true,
  }) {
    assessBinary(inventory);
    if (officialGplEncoders.contains(requestedEncoder)) {
      throw StudioException(hwCodecGplForbidden, requestedEncoder);
    }

    final hardwareKnown = officialHardwareEncoders.contains(requestedEncoder);
    final fallbackKnown = officialLgplSoftwareFallbacks.contains(
      requestedEncoder,
    );
    if (!hardwareKnown && !fallbackKnown) {
      throw StudioException(hwCodecNotAvailable, requestedEncoder);
    }

    if (hardwareKnown && hardwarePreferred) {
      final listed = inventory.encoders.contains(requestedEncoder);
      final vaapi = requestedEncoder.endsWith('_vaapi');
      if (listed && (!vaapi || vaapiRenderNodePresent)) {
        final accel = _accelFor(requestedEncoder);
        if (accel == null || inventory.hwaccels.contains(accel) || !vaapi) {
          if (!vaapi ||
              (inventory.hwaccels.contains('vaapi') &&
                  vaapiRenderNodePresent)) {
            return HwCodecSelection(
              encoder: requestedEncoder,
              executionPath: HwExecutionPath.hardware,
            );
          }
        }
      }
      final fallback = _fallbackFor(requestedEncoder, inventory);
      if (fallback != null) {
        return HwCodecSelection(
          encoder: fallback,
          executionPath: HwExecutionPath.cpuFallback,
          fallbackReason: _hardwareFallbackReason(
            requestedEncoder,
            listed: listed,
            vaapiRenderNodePresent: vaapiRenderNodePresent,
            hwaccels: inventory.hwaccels,
          ),
        );
      }
      throw StudioException(hwCodecNotAvailable, requestedEncoder);
    }

    if (fallbackKnown) {
      if (!inventory.encoders.contains(requestedEncoder)) {
        throw StudioException(hwCodecNotAvailable, requestedEncoder);
      }
      return HwCodecSelection(
        encoder: requestedEncoder,
        executionPath: HwExecutionPath.cpuFallback,
        fallbackReason: 'Requested official LGPL software encoder.',
      );
    }

    throw StudioException(hwCodecNotAvailable, requestedEncoder);
  }

  String? _accelFor(String encoder) {
    if (encoder.endsWith('_vaapi')) return 'vaapi';
    if (encoder.endsWith('_videotoolbox')) return 'videotoolbox';
    if (encoder.endsWith('_mediacodec')) return 'mediacodec';
    if (encoder.endsWith('_mf')) return 'd3d11va';
    return null;
  }

  String? _fallbackFor(String hardware, FfmpegBuildInventory inventory) {
    final preferred = hardware.startsWith('hevc')
        ? const ['libopenh264', 'libvpx-vp9', 'libvpx', 'mpeg4']
        : const ['libopenh264', 'libvpx', 'libvpx-vp9', 'mpeg4'];
    for (final name in preferred) {
      if (inventory.encoders.contains(name)) return name;
    }
    return null;
  }

  String _hardwareFallbackReason(
    String requested, {
    required bool listed,
    required bool vaapiRenderNodePresent,
    required Set<String> hwaccels,
  }) {
    if (requested.endsWith('_vaapi') && !vaapiRenderNodePresent) {
      return 'VAAPI render node absent (/dev/dri/renderD*).';
    }
    if (requested.endsWith('_vaapi') && !hwaccels.contains('vaapi')) {
      return 'ffmpeg -hwaccels does not list vaapi.';
    }
    if (!listed) {
      return 'Requested hardware encoder $requested is not in ffmpeg -encoders.';
    }
    return 'Hardware path unavailable; explicit CPU fallback selected.';
  }
}
