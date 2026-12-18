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

  /// Strictly deserializes a platform status snapshot from JSON.
  ///
  /// When [allowRealDeviceClaim] is `false` (default in cloud/contract mode),
  /// any claim of [HwPortMaturity.realDeviceVerified] is rejected with
  /// `FormatException('REAL_DEVICE_VERIFICATION_UNSUBSTANTIATED')`.
  factory HwPortPlatformStatus.fromJson(
    Map<String, Object?> json, {
    bool allowRealDeviceClaim = false,
  }) {
    final platform = _parseEnum(
      json['platform'],
      HwPortPlatform.values,
      'platform',
    );
    final maturity = _parseEnum(
      json['maturity'],
      HwPortMaturity.values,
      'maturity',
    );
    if (!allowRealDeviceClaim &&
        maturity == HwPortMaturity.realDeviceVerified) {
      throw const FormatException('REAL_DEVICE_VERIFICATION_UNSUBSTANTIATED');
    }
    final verdict = _parseEnum(
      json['lgplPolicyVerdict'],
      HwLgplPolicyVerdict.values,
      'lgplPolicyVerdict',
    );
    final activeHandles = _parseNonNegativeInt(
      json['activeHandles'],
      'activeHandles',
    );
    final doubleReleaseAttempts = _parseNonNegativeInt(
      json['doubleReleaseAttempts'],
      'doubleReleaseAttempts',
    );
    final selectedEncoder = _parseNullableString(
      json['selectedEncoder'],
      'selectedEncoder',
    );
    final refusalCode = _parseNullableString(
      json['refusalCode'],
      'refusalCode',
    );
    final fallbackReason = _parseNullableString(
      json['fallbackReason'],
      'fallbackReason',
    );
    return HwPortPlatformStatus(
      platform: platform,
      maturity: maturity,
      lgplPolicyVerdict: verdict,
      activeHandles: activeHandles,
      doubleReleaseAttempts: doubleReleaseAttempts,
      selectedEncoder: selectedEncoder,
      refusalCode: refusalCode,
      fallbackReason: fallbackReason,
    );
  }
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

  /// Strictly deserializes a diagnostics report and verifies that all top-level
  /// aggregate fields match the deserialized [platforms] list.
  ///
  /// Rejects tampered totals, forged `hasAnyRealDeviceVerification`, invalid
  /// enums, negative handle counts, and (by default) unsubstantiated
  /// [HwPortMaturity.realDeviceVerified] claims.
  factory HwPortDiagnosticsReport.fromJson(
    Map<String, Object?> json, {
    bool allowRealDeviceClaim = false,
  }) {
    final rawPlatforms = json['platforms'];
    if (rawPlatforms is! List) {
      throw const FormatException('platforms must be a JSON list');
    }
    final parsedPlatforms = <HwPortPlatformStatus>[];
    for (final entry in rawPlatforms) {
      if (entry is! Map) {
        throw const FormatException('each platform entry must be a JSON map');
      }
      final map = <String, Object?>{};
      for (final kv in entry.entries) {
        final key = kv.key;
        if (key is! String) {
          throw const FormatException('platform entry keys must be strings');
        }
        map[key] = kv.value;
      }
      parsedPlatforms.add(
        HwPortPlatformStatus.fromJson(
          map,
          allowRealDeviceClaim: allowRealDeviceClaim,
        ),
      );
    }

    final report = HwPortDiagnosticsReport(platforms: parsedPlatforms);

    final rawHasReal = json['hasAnyRealDeviceVerification'];
    if (rawHasReal is! bool ||
        rawHasReal != report.hasAnyRealDeviceVerification) {
      throw const FormatException(
        'hasAnyRealDeviceVerification does not match platform statuses',
      );
    }
    final rawTotalActive = json['totalActiveHandles'];
    if (rawTotalActive is! int || rawTotalActive != report.totalActiveHandles) {
      throw const FormatException(
        'totalActiveHandles does not match platform statuses',
      );
    }
    final rawTotalDouble = json['totalDoubleReleaseAttempts'];
    if (rawTotalDouble is! int ||
        rawTotalDouble != report.totalDoubleReleaseAttempts) {
      throw const FormatException(
        'totalDoubleReleaseAttempts does not match platform statuses',
      );
    }
    return report;
  }

  /// Projects a pure-Dart read-only XD10 capability advertisement summary.
  ///
  /// Keeps `directRtcAvailable == false` as an invariant and preserves honest
  /// `hasAnyRealDeviceVerification` without mutating any bridge state.
  Map<String, Object?> toPeerCapabilityAdvertisement({
    required String deviceId,
  }) {
    if (deviceId.trim().isEmpty) {
      throw ArgumentError.value(
        deviceId,
        'deviceId',
        'deviceId must not be empty',
      );
    }
    return <String, Object?>{
      'schema': 'studio.hwCodecCapability.v1',
      'deviceId': deviceId,
      'hasAnyRealDeviceVerification': hasAnyRealDeviceVerification,
      'directRtcAvailable': false,
      'platforms': [
        for (final item in platforms)
          <String, Object?>{
            'platform': item.platform.name,
            'maturity': item.maturity.name,
            'lgplPolicyVerdict': item.lgplPolicyVerdict.name,
            'selectedEncoder': item.selectedEncoder,
            'refusalCode': item.refusalCode,
          },
      ],
    };
  }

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

T _parseEnum<T extends Enum>(Object? raw, List<T> values, String fieldName) {
  if (raw is! String) {
    throw FormatException('$fieldName must be a string');
  }
  for (final value in values) {
    if (value.name == raw) return value;
  }
  throw FormatException('Unknown $fieldName value: $raw');
}

int _parseNonNegativeInt(Object? raw, String fieldName) {
  if (raw is! int || raw < 0) {
    throw FormatException('$fieldName must be a non-negative integer');
  }
  return raw;
}

String? _parseNullableString(Object? raw, String fieldName) {
  if (raw == null) return null;
  if (raw is! String) {
    throw FormatException('$fieldName must be a string or null');
  }
  return raw;
}
