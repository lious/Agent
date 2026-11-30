/// Display-only VoiceProfile / VoiceRights presentation.
/// Art-page component-interface binding for already-written s8e / s8s
/// constraints. Not an I-049 or I-050 runtime, not a weight download,
/// not a pixel widget tree, and not a FoundationApp four-zone rewrite.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'voice_codes.dart';

const voiceNetDurationUnmeasured = 'VOICE_NET_DURATION_UNMEASURED';
const voiceSampleExportRequiresOptIn = 'VOICE_SAMPLE_EXPORT_REQUIRES_OPT_IN';
const voiceSampleBytesNotInExport = 'VOICE_SAMPLE_BYTES_NOT_IN_EXPORT';
const descriptionIsNotCloned = 'DESCRIPTION_IS_NOT_CLONED';

/// Official s8s initial reference window, used only as a display hint
/// against already-declared net duration. This slice does not measure.
const referenceNetDurationMinMs = 3000;
const referenceNetDurationMaxMs = 15000;

final class VoiceSampleDuration {
  VoiceSampleDuration({
    required this.sampleHash,
    this.netDurationMs,
    this.originalTimecode,
  }) {
    if (!RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(sampleHash)) {
      throw const StudioException('INVALID_ID', 'sampleHash');
    }
    if (netDurationMs != null && netDurationMs! < 0) {
      throw const StudioException('INVALID_ID', 'netDurationMs');
    }
  }

  final String sampleHash;
  final int? netDurationMs;
  final String? originalTimecode;
  bool get measuredByThisDisplay => false;
  bool get netDurationUnknown => netDurationMs == null;
}

final class VoiceProfileView {
  VoiceProfileView({
    required this.profileId,
    required this.description,
    required List<String> languages,
    this.registerIntent,
    this.accentIntent,
    this.speedIntent,
    required this.cloningDisplayedAsAllowed,
    required this.rightsStatus,
    this.voiceRightsId,
    required List<String> sampleHashes,
    required List<VoiceSampleDuration> sampleDurations,
    required this.revoked,
    required this.expired,
  }) : languages = List.unmodifiable(languages),
       sampleHashes = List.unmodifiable(sampleHashes),
       sampleDurations = List.unmodifiable(sampleDurations);

  final String profileId, description, rightsStatus;
  final List<String> languages;
  final String? registerIntent, accentIntent, speedIntent, voiceRightsId;
  final bool cloningDisplayedAsAllowed, revoked, expired;
  final List<String> sampleHashes;
  final List<VoiceSampleDuration> sampleDurations;
  bool get presentedAsAlreadyCloned => false;
  bool get ttsRuntimeOpened => false;
  bool get cloneRuntimeOpened => false;
  bool get ttsPresentedAsSinging => false;
  bool get weightsDownloaded => false;
  bool get widgetTreeInvented => false;
  bool get semanticTreeWidgetInvented => false;
  bool get foundationAppRewritten => false;
  int get documentWrites => 0;
  int get userVersion => 9;
}

final class VoiceExportPreview {
  VoiceExportPreview({
    required this.profileId,
    required this.languages,
    required this.cloningDisplayedAsAllowed,
    required this.rightsStatus,
    required List<String> sampleHashReferences,
    required this.samplesOmittedByDefault,
  }) : sampleHashReferences = List.unmodifiable(sampleHashReferences);

  final String profileId, rightsStatus;
  final List<String> languages, sampleHashReferences;
  final bool cloningDisplayedAsAllowed, samplesOmittedByDefault;
  bool get sampleBytesIncluded => false;
  int get documentWrites => 0;
}

/// Display-only DEV binding for VoiceProfile and VoiceRights.
final class VoiceProfileDisplay {
  const VoiceProfileDisplay();

  VoiceProfileView present({
    required String profileId,
    required Map<String, Object?> profile,
    Map<String, Object?>? rights,
    List<VoiceSampleDuration> sampleDurations = const [],
  }) {
    requireId(profileId);
    final languages = [
      for (final item in profile['languages'] as List? ?? const [])
        item as String,
    ];
    final hashes = [
      for (final item in profile['sampleHashes'] as List? ?? const [])
        item as String,
    ];
    for (final duration in sampleDurations) {
      if (!hashes.contains(duration.sampleHash)) {
        throw StudioException('INVALID_ID', duration.sampleHash);
      }
    }
    final status = rights?['status'] as String? ?? 'asserted';
    final revoked = status == 'revoked';
    final expired = status == 'expired';
    final uses = [
      for (final item in rights?['allowedUses'] as List? ?? const [])
        item as String,
    ];
    final rightsId = profile['voiceRightsId'] as String?;
    final rightsMatch =
        rights != null && rightsId != null && rights['id'] == rightsId;
    final cloningDisplayedAsAllowed =
        profile['cloningAllowed'] == true &&
        rightsMatch &&
        uses.contains('voiceClone') &&
        !revoked &&
        !expired;
    return VoiceProfileView(
      profileId: profileId,
      description: (profile['description'] as String?) ?? '',
      languages: languages,
      registerIntent: profile['registerIntent'] as String?,
      accentIntent: profile['accentIntent'] as String?,
      speedIntent: profile['speedIntent'] as String?,
      cloningDisplayedAsAllowed: cloningDisplayedAsAllowed,
      rightsStatus: status,
      voiceRightsId: rightsId,
      sampleHashes: hashes,
      sampleDurations: sampleDurations,
      revoked: revoked,
      expired: expired,
    );
  }

  bool withinDeclaredReferenceWindow(VoiceSampleDuration sample) {
    final ms = sample.netDurationMs;
    if (ms == null) return false;
    return ms >= referenceNetDurationMinMs && ms <= referenceNetDurationMaxMs;
  }

  VoiceExportPreview exportWithoutSamples(VoiceProfileView view) =>
      VoiceExportPreview(
        profileId: view.profileId,
        languages: view.languages,
        cloningDisplayedAsAllowed: view.cloningDisplayedAsAllowed,
        rightsStatus: view.rightsStatus,
        sampleHashReferences: const [],
        samplesOmittedByDefault: true,
      );

  VoiceExportPreview exportWithSampleReferences({
    required VoiceProfileView view,
    required bool userOptIn,
  }) {
    if (!userOptIn) {
      throw const StudioException(voiceSampleExportRequiresOptIn, 'samples');
    }
    return VoiceExportPreview(
      profileId: view.profileId,
      languages: view.languages,
      cloningDisplayedAsAllowed: view.cloningDisplayedAsAllowed,
      rightsStatus: view.rightsStatus,
      sampleHashReferences: view.sampleHashes,
      samplesOmittedByDefault: true,
    );
  }

  void refuseMeasuredNetDuration() {
    throw const StudioException(voiceNetDurationUnmeasured, 'vad');
  }

  void refuseSampleBytesInExport() {
    throw const StudioException(voiceSampleBytesNotInExport, 'bytes');
  }

  void refuseDescriptionAsCloned() {
    throw const StudioException(descriptionIsNotCloned, 'description');
  }

  void refuseTtsAsSinging() {
    throw const StudioException(ttsIsNotSinging, 'tts');
  }

  void refuseStartTtsOrClone(VoiceProfileView view) {
    if (view.revoked) {
      throw StudioException(voicePinRevoked, view.profileId);
    }
    throw const StudioException(cloneInferenceUnavailable, 'runtime');
  }

  void refuseCloningAllowedClaim(VoiceProfileView view) {
    if (!view.cloningDisplayedAsAllowed) {
      throw const StudioException('RIGHTS_REQUIRED', 'cloningAllowed');
    }
  }
}
