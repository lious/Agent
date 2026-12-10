import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

import 'clone_job.dart';
import 'voice_codes.dart';
import 'voice_consent.dart';
import 'voice_store.dart';

/// Honest quality chip while V-015 is not passed.
const qualityNotMetChipText = '质量未达标';

/// Honest unavailable chip when the local runtime is missing.
const localRuntimeUnavailableHonestRejectText = '本地运行时不可用，已诚实拒绝';

/// Same machine code used by the workbench for a missing local runtime.
const localRuntimeUnavailableCode = 'LOCAL_RUNTIME_UNAVAILABLE';

/// Generate refused because no capture/upload sample is recorded.
const sampleRequired = 'SAMPLE_REQUIRED';

/// Read-only view of the voice-clone product surface.
final class VoiceCloneSurfaceView {
  const VoiceCloneSurfaceView({
    required this.consented,
    required this.revoked,
    required this.hasSample,
    required this.runtimeAvailable,
    required this.v015Passed,
    required this.qualityChipText,
    required this.unavailableChipText,
    required this.executionCount,
  });

  final bool consented;
  final bool revoked;
  final bool hasSample;
  final bool runtimeAvailable;
  final bool v015Passed;
  final String qualityChipText;
  final String? unavailableChipText;
  final int executionCount;
}

/// Outcome of a generate attempt. Multiple refusal codes may appear together
/// when more than one gate fails; the list is not a priority order.
final class VoiceCloneGenerateOutcome {
  const VoiceCloneGenerateOutcome({
    required this.ok,
    this.refusalCodes = const [],
    this.statusMessages = const [],
  });

  final bool ok;
  final List<String> refusalCodes;
  final List<String> statusMessages;
}

/// Product-surface controller for voice clone (consent → sample → generate →
/// revoke). Pure Dart: no Flutter, no dart io library, no HTTP client.
///
/// Does not create a clone-result cache. Does not claim V-015 passed.
final class VoiceCloneSurface {
  VoiceCloneSurface({
    required this.ledger,
    required this.voiceProfileId,
    required this.subjectPersonId,
    required this.consentId,
    required this.runtimeAvailable,
    this.v015Passed = false,
    this.modelInstall,
    this.modelLifecycle,
    CloneBackend? backend,
    VoiceStore? store,
  }) : backend = backend ?? FakeCloneBackend(),
       store = store ?? VoiceStore() {
    requireId(voiceProfileId);
    requireId(subjectPersonId);
    requireId(consentId);
  }

  final VoiceConsentLedger ledger;
  final String voiceProfileId;
  final String subjectPersonId;
  final String consentId;
  final bool runtimeAvailable;
  final bool v015Passed;
  final ModelPackInstaller? modelInstall;
  final ModelReadyGate? modelLifecycle;
  final CloneBackend backend;
  final VoiceStore store;

  List<int>? _samplePcm;

  /// Always false in this slice. There is no clone result cache.
  bool get cloneResultCacheImplemented => false;

  /// Always false: this controller does not keep a generated-result store.
  bool get hasStoredGeneratedResult => false;

  bool get paidCloudAutoPromoted => false;

  bool get ttsIsSinging => false;

  /// Consent may be recorded even when the local runtime is unavailable.
  bool get canGrantConsent => true;

  /// Revoke stays available regardless of runtime availability.
  bool get canRevokeConsent => true;

  /// Sample recording requires consent and not revoked. Runtime availability
  /// does not open or close this action (spec leaves that undecided).
  bool get canRecordSample => _consentAllowsClone;

  bool get _consentAllowsClone {
    try {
      ledger.require(voiceProfileId, 'voiceClone');
      return true;
    } on StudioException {
      return false;
    }
  }

  bool get _isRevokedOnLedger {
    try {
      ledger.require(voiceProfileId, 'voiceClone');
      return false;
    } on StudioException catch (e) {
      return e.code == consentRevoked;
    }
  }

  VoiceCloneSurfaceView get view {
    final revoked = _isRevokedOnLedger;
    final consented = _consentAllowsClone;
    return VoiceCloneSurfaceView(
      consented: consented,
      revoked: revoked,
      hasSample: _samplePcm != null && _samplePcm!.isNotEmpty,
      runtimeAvailable: runtimeAvailable,
      v015Passed: v015Passed,
      qualityChipText: v015Passed ? '' : qualityNotMetChipText,
      unavailableChipText: runtimeAvailable
          ? null
          : localRuntimeUnavailableHonestRejectText,
      executionCount: ledger.executionCount(voiceProfileId),
    );
  }

  /// Records consent. Does not require local runtime availability.
  void grantConsent({required DateTime at}) {
    ledger.grant(
      VoiceConsent(
        consentId: consentId,
        subjectPersonId: subjectPersonId,
        voiceProfileId: voiceProfileId,
        uses: {'voiceClone'},
        grantedAt: at.toUtc(),
      ),
    );
  }

  /// Revokes consent on the ledger. Later generates refuse.
  void revokeConsent({required DateTime at}) {
    ledger.revoke(voiceProfileId, at: at);
  }

  /// Consent switch: on → grant; off → revoke (not a UI-only bool).
  void setConsentEnabled(bool enabled, {required DateTime at}) {
    if (enabled) {
      grantConsent(at: at);
    } else {
      revokeConsent(at: at);
    }
  }

  /// Records that a sample exists. Requires consent and not revoked.
  /// Does not download models or upload to a paid service.
  /// Runtime availability does not gate this method.
  void recordSample(List<int> pcm) {
    if (!canRecordSample) {
      return;
    }
    if (pcm.isEmpty) {
      return;
    }
    _samplePcm = List<int>.unmodifiable(pcm);
  }

  /// Runs generate gates. Consent and runtime checks are not ordered: when
  /// both fail, both states are returned together.
  /// Model pack uses the existing install-then-ready checks; neither triggers
  /// a download. Only a real backend success calls [recordExecution].
  VoiceCloneGenerateOutcome generate({
    required String jobId,
    required String traceId,
  }) {
    requireId(jobId);
    requireId(traceId);

    final refusalCodes = <String>[];
    final statusMessages = <String>[];

    try {
      ledger.require(voiceProfileId, 'voiceClone');
    } on StudioException catch (e) {
      refusalCodes.add(e.code);
    }

    if (!runtimeAvailable) {
      refusalCodes.add(localRuntimeUnavailableCode);
      statusMessages.add(localRuntimeUnavailableHonestRejectText);
    }

    if (_samplePcm == null || _samplePcm!.isEmpty) {
      refusalCodes.add(sampleRequired);
    }

    try {
      requireInstalledPack(modelInstall, packCosyvoice20p5b);
      try {
        requireReadyPack(modelLifecycle, packCosyvoice20p5b);
      } on StudioException catch (e) {
        refusalCodes.add(e.code);
      }
    } on StudioException catch (e) {
      refusalCodes.add(e.code);
    }

    if (refusalCodes.isNotEmpty) {
      return VoiceCloneGenerateOutcome(
        ok: false,
        refusalCodes: List.unmodifiable(refusalCodes),
        statusMessages: List.unmodifiable(statusMessages),
      );
    }

    try {
      final embedding = backend.infer(
        voiceProfileId: voiceProfileId,
        traceId: traceId,
        referencePcm: _samplePcm!,
      );
      ledger.recordExecution(voiceProfileId);
      store.putEmbedding(embedding);
      return const VoiceCloneGenerateOutcome(ok: true);
    } on StudioException catch (e) {
      return VoiceCloneGenerateOutcome(
        ok: false,
        refusalCodes: List.unmodifiable([e.code]),
        statusMessages: const [],
      );
    }
  }
}
