/// Pure-Dart read-only diagnostics aggregator for the four hardware codec
/// port contracts (I-016 Apple, I-017 Android, I-018 Windows, I-019 Linux).
///
/// This library does not import dart:io, does not spawn FFmpeg, and never
/// marks I-016–I-019 as [HwPortMaturity.realDeviceVerified].
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'linux_bridge.dart';
import 'policy.dart';
import 'port.dart';
import 'windows_bridge.dart';

/// Explicit maturity level separating contract specs from real-device proof.
enum HwPortMaturity {
  planned,
  contractVerifiedLinuxOnly,
  realDeviceVerified,
}

/// LGPL commercial-distribution verdict for a single platform bridge.
enum HwLgplPolicyVerdict {
  lgplHardware,
  lgplCpuFallback,
  gplForbidden,
  codecNotAvailable,
  notProbed,
}

/// Immutable read-only status snapshot for one platform hardware codec port.
final class HwPortPlatformStatus {
  const HwPortPlatformStatus({
    required this.platform,
    required this.maturity,
    required this.lgplPolicyVerdict,
    required this.activeHandles,
    this.doubleReleaseAttempts = 0,
    this.selectedEncoder,
    this.refusalCode,
    this.fallbackReason,
  });

  final HwPortPlatform platform;
  final HwPortMaturity maturity;
  final HwLgplPolicyVerdict lgplPolicyVerdict;
  final int activeHandles;
  final int doubleReleaseAttempts;
  final String? selectedEncoder;
  final String? refusalCode;
  final String? fallbackReason;

  bool get isRealDeviceVerified =>
      maturity == HwPortMaturity.realDeviceVerified;

  Map<String, Object?> toJson() => <String, Object?>{
    'platform': platform.name,
    'maturity': maturity.name,
    'lgplPolicyVerdict': lgplPolicyVerdict.name,
    'activeHandles': activeHandles,
    'doubleReleaseAttempts': doubleReleaseAttempts,
    'selectedEncoder': selectedEncoder,
    'refusalCode': refusalCode,
    'fallbackReason': fallbackReason,
  };
}

/// Read-only diagnostics snapshot aggregating platform bridges and
/// [FfmpegLgplPolicy] verdicts.
final class HwPortDiagnosticsReport {
  HwPortDiagnosticsReport({required List<HwPortPlatformStatus> platforms})
    : platforms = List<HwPortPlatformStatus>.unmodifiable(platforms);

  final List<HwPortPlatformStatus> platforms;

  int get totalActiveHandles =>
      platforms.fold(0, (sum, item) => sum + item.activeHandles);

  int get totalDoubleReleaseAttempts =>
      platforms.fold(0, (sum, item) => sum + item.doubleReleaseAttempts);

  bool get hasAnyRealDeviceVerification =>
      platforms.any((item) => item.isRealDeviceVerified);

  HwPortPlatformStatus? statusFor(HwPortPlatform platform) {
    for (final status in platforms) {
      if (status.platform == platform) return status;
    }
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'hasAnyRealDeviceVerification': hasAnyRealDeviceVerification,
    'totalActiveHandles': totalActiveHandles,
    'totalDoubleReleaseAttempts': totalDoubleReleaseAttempts,
    'platforms': [for (final item in platforms) item.toJson()],
  };

  /// Aggregates [bridges] without mutating any bridge session or handle ledger.
  ///
  /// Every platform status stays [HwPortMaturity.planned] in cloud/contract
  /// evaluation and never claims [HwPortMaturity.realDeviceVerified].
  factory HwPortDiagnosticsReport.fromBridges({
    required List<HwCodecPort> bridges,
    FfmpegBuildInventory? inventory,
    FfmpegLgplPolicy policy = const FfmpegLgplPolicy(),
    bool vaapiRenderNodePresent = false,
    Map<HwPortPlatform, String>? requestedEncoders,
  }) {
    final statuses = <HwPortPlatformStatus>[];
    for (final bridge in bridges) {
      final requested =
          requestedEncoders?[bridge.platform] ??
          _defaultEncoderFor(bridge.platform);
      final activeHandles = bridge.ledger.liveCount;
      final doubleReleases = bridge.ledger.doubleReleaseAttempts;

      if (inventory != null) {
        final effectiveVaapiRenderNode =
            bridge is LinuxVaapiPipeWireBridge
                ? (vaapiRenderNodePresent &&
                    bridge.renderNodePresent &&
                    bridge.modifierMatches)
                : vaapiRenderNodePresent;
        try {
          final selection = policy.select(
            inventory: inventory,
            requestedEncoder: requested,
            vaapiRenderNodePresent: effectiveVaapiRenderNode,
          );
          statuses.add(
            HwPortPlatformStatus(
              platform: bridge.platform,
              maturity: HwPortMaturity.planned,
              lgplPolicyVerdict: selection.isHardware
                  ? HwLgplPolicyVerdict.lgplHardware
                  : HwLgplPolicyVerdict.lgplCpuFallback,
              activeHandles: activeHandles,
              doubleReleaseAttempts: doubleReleases,
              selectedEncoder: selection.encoder,
              fallbackReason: selection.fallbackReason,
            ),
          );
        } on StudioException catch (e) {
          final verdict = e.code == hwCodecGplForbidden
              ? HwLgplPolicyVerdict.gplForbidden
              : HwLgplPolicyVerdict.codecNotAvailable;
          statuses.add(
            HwPortPlatformStatus(
              platform: bridge.platform,
              maturity: HwPortMaturity.planned,
              lgplPolicyVerdict: verdict,
              activeHandles: activeHandles,
              doubleReleaseAttempts: doubleReleases,
              refusalCode: e.code,
              fallbackReason: e.toString(),
            ),
          );
        }
        continue;
      }

      statuses.add(
        HwPortPlatformStatus(
          platform: bridge.platform,
          maturity: HwPortMaturity.planned,
          lgplPolicyVerdict: HwLgplPolicyVerdict.notProbed,
          activeHandles: activeHandles,
          doubleReleaseAttempts: doubleReleases,
          fallbackReason: _unprobedFallbackReason(bridge),
        ),
      );
    }
    return HwPortDiagnosticsReport(platforms: statuses);
  }

  static String _defaultEncoderFor(HwPortPlatform platform) {
    switch (platform) {
      case HwPortPlatform.apple:
        return 'h264_videotoolbox';
      case HwPortPlatform.android:
        return 'h264_mediacodec';
      case HwPortPlatform.windows:
        return 'h264_mf';
      case HwPortPlatform.linux:
        return 'h264_vaapi';
    }
  }

  static String _unprobedFallbackReason(HwCodecPort bridge) {
    if (bridge is LinuxVaapiPipeWireBridge) {
      if (bridge.reportsModifierMismatch) {
        return 'DMA-BUF modifier mismatch; explicit CPU copy required.';
      }
      if (!bridge.renderNodePresent) {
        return 'VAAPI render node absent (/dev/dri/renderD*); no FFmpeg inventory probed.';
      }
    }
    if (bridge is WindowsD3d11MfBridge && bridge.reportsCpuCopy) {
      return 'Explicit CPU copy path (NV12 hardware texture unavailable).';
    }
    return 'No FFmpeg build inventory probed; contract remains planned.';
  }
}
