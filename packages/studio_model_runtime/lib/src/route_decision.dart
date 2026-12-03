/// Route decision and caller preference types.
/// Web-safe: this library does not import the dart IO library.
library;

import 'enums.dart';
import 'model_variant.dart';

/// Optional caller constraints for [PlatformModelRouter.route].
final class RoutePreference {
  const RoutePreference({
    this.requestedModelId,
    this.preferredTier,
    this.preferredQuantization,
    this.allowRemoteOffload = true,
  });

  final String? requestedModelId;
  final ModelQualityTier? preferredTier;
  final ModelQuantization? preferredQuantization;

  /// When true (default), a desktop peer may be selected if local
  /// inference is unavailable or gated.
  final bool allowRemoteOffload;
}

/// Deterministic routing result. Local and remote-offload outcomes
/// set [isAvailable] to true; a hard degrade sets it to false and
/// fills bilingual reasons plus a stable [degradeCode].
final class ModelRouteDecision {
  const ModelRouteDecision({
    required this.availability,
    required this.degradeCode,
    required this.reasonZh,
    required this.reasonEn,
    this.selectedBackend,
    this.selectedVariant,
    this.offloadToPeer = false,
    this.targetPeerId,
    this.peerBackend,
    this.additionalCodes = const [],
  });

  final RouteAvailability availability;
  final ModelBackend? selectedBackend;
  final ModelVariantSpec? selectedVariant;
  final bool offloadToPeer;
  final String? targetPeerId;

  /// Concrete backend the selected peer would use, when offloading.
  final ModelBackend? peerBackend;
  final RouteDegradeCode degradeCode;

  /// Extra stable codes (e.g. both no local backend and no peer).
  final List<RouteDegradeCode> additionalCodes;
  final String reasonZh;
  final String reasonEn;

  bool get isAvailable => availability != RouteAvailability.unavailable;

  List<RouteDegradeCode> get allCodes => [
        if (degradeCode != RouteDegradeCode.none) degradeCode,
        ...additionalCodes,
      ];

  factory ModelRouteDecision.local({
    required ModelBackend backend,
    required ModelVariantSpec variant,
    required String reasonZh,
    required String reasonEn,
  }) {
    return ModelRouteDecision(
      availability: RouteAvailability.local,
      selectedBackend: backend,
      selectedVariant: variant,
      offloadToPeer: false,
      degradeCode: RouteDegradeCode.none,
      reasonZh: reasonZh,
      reasonEn: reasonEn,
    );
  }

  factory ModelRouteDecision.offload({
    required ModelVariantSpec variant,
    required String targetPeerId,
    required ModelBackend peerBackend,
    required String reasonZh,
    required String reasonEn,
  }) {
    return ModelRouteDecision(
      availability: RouteAvailability.remoteOffload,
      selectedBackend: ModelBackend.remotePeerOffload,
      selectedVariant: variant,
      offloadToPeer: true,
      targetPeerId: targetPeerId,
      peerBackend: peerBackend,
      degradeCode: RouteDegradeCode.none,
      reasonZh: reasonZh,
      reasonEn: reasonEn,
    );
  }

  factory ModelRouteDecision.unavailable({
    required RouteDegradeCode code,
    required String reasonZh,
    required String reasonEn,
    List<RouteDegradeCode> additionalCodes = const [],
  }) {
    return ModelRouteDecision(
      availability: RouteAvailability.unavailable,
      degradeCode: code,
      additionalCodes: additionalCodes,
      reasonZh: reasonZh,
      reasonEn: reasonEn,
    );
  }

  Map<String, Object?> toJson() => {
        'additionalCodes': [
          for (final code in additionalCodes) code.wireCode,
        ],
        'availability': availability.name,
        'degradeCode': degradeCode.wireCode,
        'isAvailable': isAvailable,
        'offloadToPeer': offloadToPeer,
        'peerBackend': peerBackend?.name,
        'reasonEn': reasonEn,
        'reasonZh': reasonZh,
        'selectedBackend': selectedBackend?.name,
        'selectedVariantId': selectedVariant?.id,
        'targetPeerId': targetPeerId,
      };
}
