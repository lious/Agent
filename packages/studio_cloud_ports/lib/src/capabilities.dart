import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';

enum CloudCapabilityKind {
  videoGeneration,
  imageGeneration,
  audioTts,
  audioAsr,
  visualLanguageParse,
}

/// A provider/capability descriptor. [liveProviderConnected] and
/// [paidApiCalled] stay false in this increment: these are catalog
/// entries, not a live vendor session.
final class CloudCapabilityDescriptor {
  CloudCapabilityDescriptor({
    required this.capabilityId,
    required this.kind,
    required this.displayName,
    required this.officialVersion,
    required Set<String> supportedModes,
    required this.listCreditCost,
    required this.listMicroUsd,
    this.providerId = 'studio-cloud-simulator',
    this.liveProviderConnected = false,
    this.paidApiCalled = false,
  }) : supportedModes = Set.unmodifiable(supportedModes) {
    requireId(capabilityId);
    requireId(providerId);
    if (liveProviderConnected || paidApiCalled) {
      throw const StudioException(cloudLiveProviderDisabled, 'descriptor');
    }
  }

  final String capabilityId, displayName, officialVersion, providerId;
  final CloudCapabilityKind kind;
  final Set<String> supportedModes;
  final int listCreditCost, listMicroUsd;
  final bool liveProviderConnected, paidApiCalled;

  bool supports(String mode) => supportedModes.contains(mode);

  Map<String, Object?> toJson() => {
    'capabilityId': capabilityId,
    'kind': kind.name,
    'displayName': displayName,
    'officialVersion': officialVersion,
    'providerId': providerId,
    'supportedModes': (supportedModes.toList()..sort()),
    'listCreditCost': listCreditCost,
    'listMicroUsd': listMicroUsd,
    'liveProviderConnected': liveProviderConnected,
    'paidApiCalled': paidApiCalled,
  };
}

final class CloudCapabilityCatalog {
  const CloudCapabilityCatalog();

  static final video = CloudCapabilityDescriptor(
    capabilityId: 'cloud-video-gen',
    kind: CloudCapabilityKind.videoGeneration,
    displayName: 'Cloud video generation',
    officialVersion: 'catalog-v1',
    supportedModes: const {'text-to-video', 'image-to-video'},
    listCreditCost: 20,
    listMicroUsd: 200000,
  );

  static final image = CloudCapabilityDescriptor(
    capabilityId: 'cloud-image-gen',
    kind: CloudCapabilityKind.imageGeneration,
    displayName: 'Cloud image generation',
    officialVersion: 'catalog-v1',
    supportedModes: const {'text-to-image', 'image-edit'},
    listCreditCost: 5,
    listMicroUsd: 50000,
  );

  static final tts = CloudCapabilityDescriptor(
    capabilityId: 'cloud-audio-tts',
    kind: CloudCapabilityKind.audioTts,
    displayName: 'Cloud text-to-speech',
    officialVersion: 'catalog-v1',
    supportedModes: const {'tts'},
    listCreditCost: 3,
    listMicroUsd: 30000,
  );

  static final asr = CloudCapabilityDescriptor(
    capabilityId: 'cloud-audio-asr',
    kind: CloudCapabilityKind.audioAsr,
    displayName: 'Cloud speech recognition',
    officialVersion: 'catalog-v1',
    supportedModes: const {'asr'},
    listCreditCost: 4,
    listMicroUsd: 40000,
  );

  static final vl = CloudCapabilityDescriptor(
    capabilityId: 'cloud-vl-parse',
    kind: CloudCapabilityKind.visualLanguageParse,
    displayName: 'Cloud visual-language parse',
    officialVersion: 'catalog-v1',
    supportedModes: const {'vl-parse'},
    listCreditCost: 8,
    listMicroUsd: 80000,
  );

  static final List<CloudCapabilityDescriptor> all = List.unmodifiable([
    video,
    image,
    tts,
    asr,
    vl,
  ]);

  CloudCapabilityDescriptor byId(String capabilityId) {
    requireId(capabilityId);
    return all.firstWhere(
      (item) => item.capabilityId == capabilityId,
      orElse: () =>
          throw const StudioException(cloudCapabilityUnknown, 'catalog'),
    );
  }
}
