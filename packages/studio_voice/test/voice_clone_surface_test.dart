import 'dart:io' as io show File;

import 'package:studio_model_install/studio_model_install.dart';
import 'package:studio_voice/clone_job.dart';
import 'package:studio_voice/voice_clone_surface.dart';
import 'package:studio_voice/voice_codes.dart';
import 'package:studio_voice/voice_consent.dart';
import 'package:test/test.dart';

void main() {
  const profileId = 'voice-ada';
  const subjectId = 'ada';
  const consentId = 'consent-1';

  VoiceCloneSurface surface({
    required VoiceConsentLedger ledger,
    bool runtimeAvailable = true,
    bool v015Passed = false,
    ModelPackInstaller? modelInstall,
    ModelReadyGate? modelLifecycle,
    CloneBackend? backend,
  }) {
    return VoiceCloneSurface(
      ledger: ledger,
      voiceProfileId: profileId,
      subjectPersonId: subjectId,
      consentId: consentId,
      runtimeAvailable: runtimeAvailable,
      v015Passed: v015Passed,
      modelInstall: modelInstall,
      modelLifecycle: modelLifecycle,
      backend: backend ?? FakeCloneBackend(),
    );
  }

  void grant(VoiceConsentLedger ledger) {
    ledger.grant(
      VoiceConsent(
        consentId: consentId,
        subjectPersonId: subjectId,
        voiceProfileId: profileId,
        uses: {'voiceClone'},
        grantedAt: DateTime.utc(2026, 12, 10),
      ),
    );
  }

  Future<({ModelPackInstaller installer, ModelReadyGate lifecycle})>
      readyPacks() async {
    final packs = await SyntheticModelPacks.installAndReady([
      packCosyvoice20p5b,
    ]);
    return (installer: packs.installer, lifecycle: packs.lifecycle);
  }

  test('1. no consent + runtime available → CONSENT_REQUIRED, count 0',
      () async {
    final ledger = VoiceConsentLedger();
    final packs = await readyPacks();
    final s = surface(
      ledger: ledger,
      runtimeAvailable: true,
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    s.recordSample(const [1, 2, 3]); // blocked without consent
    final outcome = s.generate(jobId: 'job-1', traceId: 'trace-1');
    expect(outcome.ok, isFalse);
    // Runtime available: assert CONSENT_REQUIRED. Sample may also be absent.
    expect(outcome.refusalCodes, contains(consentRequired));
    expect(outcome.refusalCodes, isNot(contains(localRuntimeUnavailableCode)));
    expect(ledger.executionCount(profileId), 0);
  });

  test('2. grant then revoke + runtime available → CONSENT_REVOKED, count 0',
      () async {
    final ledger = VoiceConsentLedger();
    grant(ledger);
    ledger.revoke(profileId, at: DateTime.utc(2026, 12, 10, 12));
    final packs = await readyPacks();
    final s = surface(
      ledger: ledger,
      runtimeAvailable: true,
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    final outcome = s.generate(jobId: 'job-2', traceId: 'trace-2');
    expect(outcome.ok, isFalse);
    expect(outcome.refusalCodes, contains(consentRevoked));
    expect(outcome.refusalCodes, isNot(contains(localRuntimeUnavailableCode)));
    expect(ledger.executionCount(profileId), 0);
  });

  test('3. no clone result cache; empty read is not verified cache-after-revoke',
      () {
    final ledger = VoiceConsentLedger();
    grant(ledger);
    ledger.revoke(profileId, at: DateTime.utc(2026, 12, 10, 12));
    final s = surface(ledger: ledger);
    expect(s.cloneResultCacheImplemented, isFalse);
    // No stored generated-result reader — do not treat "empty" as verified
    // cache-hit-after-revoke.
    expect(s.hasStoredGeneratedResult, isFalse);
  });

  test('4. consent switch on→off records revoke on the ledger', () {
    final ledger = VoiceConsentLedger();
    final s = surface(ledger: ledger);
    s.setConsentEnabled(true, at: DateTime.utc(2026, 12, 10, 10));
    expect(s.view.consented, isTrue);
    expect(s.view.revoked, isFalse);
    s.setConsentEnabled(false, at: DateTime.utc(2026, 12, 10, 11));
    expect(ledger.isRevoked(profileId), isTrue);
    expect(s.view.revoked, isTrue);
    expect(s.view.consented, isFalse);
  });

  test('5. record sample without consent is unavailable; sample unchanged', () {
    final ledger = VoiceConsentLedger();
    final s = surface(ledger: ledger);
    expect(s.view.hasSample, isFalse);
    expect(s.sampleAvailability, VoiceCloneSampleAvailability.unavailable);
    s.recordSample(const [9, 9, 9]);
    expect(s.view.hasSample, isFalse);
  });

  test('6. quality chip is 质量未达标 while V-015 not passed', () {
    final ledger = VoiceConsentLedger();
    final s = surface(ledger: ledger, v015Passed: false);
    expect(s.view.qualityChipText, qualityNotMetChipText);
    expect(s.view.qualityChipText, '质量未达标');
  });

  test(
      '7. runtime unavailable: honest reject; with no consent both states given',
      () {
    final ledger = VoiceConsentLedger();
    final s = surface(ledger: ledger, runtimeAvailable: false);
    final outcome = s.generate(jobId: 'job-7', traceId: 'trace-7');
    expect(outcome.ok, isFalse);
    expect(ledger.executionCount(profileId), 0);
    expect(
      outcome.statusMessages,
      contains(localRuntimeUnavailableHonestRejectText),
    );
    expect(outcome.statusMessages, contains('本地运行时不可用，已诚实拒绝'));
    // Both states: consent required AND runtime unavailable. Do not pick one.
    expect(outcome.refusalCodes, contains(consentRequired));
    expect(outcome.refusalCodes, contains(localRuntimeUnavailableCode));
    expect(outcome.refusalCodes.length, greaterThanOrEqualTo(2));
    expect(s.view.unavailableChipText, localRuntimeUnavailableHonestRejectText);
  });

  test(
      '7b. runtime unavailable + revoked: both states, no chosen single code',
      () {
    final ledger = VoiceConsentLedger();
    grant(ledger);
    ledger.revoke(profileId, at: DateTime.utc(2026, 12, 10, 12));
    final s = surface(ledger: ledger, runtimeAvailable: false);
    final outcome = s.generate(jobId: 'job-7b', traceId: 'trace-7b');
    expect(outcome.ok, isFalse);
    expect(ledger.executionCount(profileId), 0);
    expect(
      outcome.statusMessages,
      contains(localRuntimeUnavailableHonestRejectText),
    );
    expect(outcome.refusalCodes, contains(consentRevoked));
    expect(outcome.refusalCodes, contains(localRuntimeUnavailableCode));
  });

  test(
      '8. consent+runtime ok, pack missing → MODEL_NOT_INSTALLED, no download',
      () {
    final ledger = VoiceConsentLedger();
    grant(ledger);
    final s = surface(ledger: ledger, runtimeAvailable: true);
    expect(s.sampleAvailability, VoiceCloneSampleAvailability.available);
    s.recordSample(const [1, 2, 3]);
    final outcome = s.generate(jobId: 'job-8', traceId: 'trace-8');
    expect(outcome.ok, isFalse);
    expect(outcome.refusalCodes, [modelNotInstalled]);
    expect(ledger.executionCount(profileId), 0);
  });

  test(
      '8b. consent+runtime ok, pack installed not ready → MODEL_PACK_NOT_READY',
      () async {
    final ledger = VoiceConsentLedger();
    grant(ledger);
    final installer = await SyntheticModelPacks.install([packCosyvoice20p5b]);
    final s = surface(
      ledger: ledger,
      runtimeAvailable: true,
      modelInstall: installer,
    );
    s.recordSample(const [1, 2, 3]);
    final outcome = s.generate(jobId: 'job-8b', traceId: 'trace-8b');
    expect(outcome.ok, isFalse);
    expect(outcome.refusalCodes, [modelPackNotReady]);
    expect(ledger.executionCount(profileId), 0);
  });

  test('9. no paid cloud / no dart:io or HTTP in controller source', () {
    final ledger = VoiceConsentLedger();
    final s = surface(ledger: ledger);
    expect(s.paidCloudAutoPromoted, isFalse);
    final src = io.File('lib/voice_clone_surface.dart').readAsStringSync();
    expect(src.contains("import 'dart:io'"), isFalse);
    expect(src.contains('import "dart:io"'), isFalse);
    expect(RegExp(r"import\s+'dart:io'").hasMatch(src), isFalse);
    expect(src.contains('HttpClient'), isFalse);
    expect(src.contains('package:http'), isFalse);
    // Controller source must not reference the dart io library at all.
    expect(src.contains('dart:io'), isFalse);
  });

  test('10. ttsIsSinging is false', () {
    final ledger = VoiceConsentLedger();
    final s = surface(ledger: ledger);
    expect(s.ttsIsSinging, isFalse);
  });

  test('consent does not require runtime availability', () {
    final ledger = VoiceConsentLedger();
    final s = surface(ledger: ledger, runtimeAvailable: false);
    s.setConsentEnabled(true, at: DateTime.utc(2026, 12, 10));
    expect(s.view.consented, isTrue);
    expect(s.canGrantConsent, isTrue);
    expect(s.canRevokeConsent, isTrue);
    // Runtime unavailable while consented: capture/upload stays undecided.
    // Recording a submitted sample does not change that status.
    expect(s.sampleAvailability, VoiceCloneSampleAvailability.undecided);
    s.recordSample(const [4, 5, 6]);
    expect(s.view.hasSample, isTrue);
    expect(s.sampleAvailability, VoiceCloneSampleAvailability.undecided);
    final outcome = s.generate(jobId: 'job-consent-runtime', traceId: 'trace-consent-runtime');
    expect(outcome.ok, isFalse);
    expect(outcome.refusalCodes, contains(localRuntimeUnavailableCode));
    expect(ledger.executionCount(profileId), 0);
  });

  test('no ledger row: revoke is not available', () {
    final ledger = VoiceConsentLedger();
    final s = surface(ledger: ledger);
    expect(s.canRevokeConsent, isFalse);
  });

  test('missing sample fails generate without SAMPLE_REQUIRED', () async {
    final ledger = VoiceConsentLedger();
    grant(ledger);
    final packs = await readyPacks();
    final s = surface(
      ledger: ledger,
      runtimeAvailable: true,
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    final outcome = s.generate(jobId: 'job-sample', traceId: 'trace-sample');
    expect(outcome.ok, isFalse);
    expect(outcome.refusalCodes, isNot(contains('SAMPLE_REQUIRED')));
    expect(s.view.hasSample, isFalse);
    expect(ledger.executionCount(profileId), 0);
  });

  test(
      'all gates pass except inference → CLONE_INFERENCE_UNAVAILABLE, count 0',
      () async {
    final ledger = VoiceConsentLedger();
    grant(ledger);
    final packs = await readyPacks();
    final s = surface(
      ledger: ledger,
      runtimeAvailable: true,
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    s.recordSample(const [1, 2, 3]);
    final outcome = s.generate(jobId: 'job-inf', traceId: 'trace-inf');
    expect(outcome.ok, isFalse);
    expect(outcome.refusalCodes, [cloneInferenceUnavailable]);
    expect(ledger.executionCount(profileId), 0);
  });
}
