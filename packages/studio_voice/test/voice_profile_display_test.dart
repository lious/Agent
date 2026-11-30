import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_voice/voice_codes.dart';
import 'package:studio_voice/voice_profile_display.dart';
import 'package:test/test.dart';

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

const _hashA =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB =
    'sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

Map<String, Object?> profile({
  bool cloningAllowed = true,
  String? voiceRightsId = 'voice-rights-1',
  List<String>? sampleHashes,
}) => {
  'description': 'A calm mid register, not a cloned identity',
  'languages': const ['zh-Hans', 'en'],
  'registerIntent': 'mid',
  'accentIntent': 'standard',
  'speedIntent': 'moderate',
  'sampleHashes': sampleHashes ?? const [_hashA],
  'cloningAllowed': cloningAllowed,
  'voiceRightsId': voiceRightsId,
  'providerSpeakerIdRef': null,
};

Map<String, Object?> rights({
  String status = 'verified',
  List<String> uses = const ['voiceClone'],
  String id = 'voice-rights-1',
}) => {
  'id': id,
  'status': status,
  'allowedUses': uses,
  'subjectKind': 'realPerson',
  'holderRef': 'holder-1',
};

void expectClosed(VoiceProfileView view) {
  expect(view.presentedAsAlreadyCloned, isFalse);
  expect(view.ttsRuntimeOpened, isFalse);
  expect(view.cloneRuntimeOpened, isFalse);
  expect(view.ttsPresentedAsSinging, isFalse);
  expect(view.weightsDownloaded, isFalse);
  expect(view.widgetTreeInvented, isFalse);
  expect(view.semanticTreeWidgetInvented, isFalse);
  expect(view.foundationAppRewritten, isFalse);
  expect(view.documentWrites, 0);
  expect(view.userVersion, 9);
}

void main() {
  const display = VoiceProfileDisplay();

  test('presents languages, declared net duration, and cloning flag', () {
    final view = display.present(
      profileId: 'voice-lan',
      profile: profile(),
      rights: rights(),
      sampleDurations: [
        VoiceSampleDuration(
          sampleHash: _hashA,
          netDurationMs: 8000,
          originalTimecode: '00:00:01:00',
        ),
      ],
    );
    expect(view.languages, ['zh-Hans', 'en']);
    expect(view.cloningDisplayedAsAllowed, isTrue);
    expect(view.sampleDurations.single.netDurationMs, 8000);
    expect(view.sampleDurations.single.originalTimecode, '00:00:01:00');
    expect(view.sampleDurations.single.measuredByThisDisplay, isFalse);
    expect(view.sampleDurations.single.netDurationUnknown, isFalse);
    expect(
      display.withinDeclaredReferenceWindow(view.sampleDurations.single),
      isTrue,
    );
    expectClosed(view);

    final unknown = display.present(
      profileId: 'voice-lan',
      profile: profile(),
      rights: rights(),
    );
    expect(unknown.sampleDurations, isEmpty);
    expect(
      display.refuseMeasuredNetDuration,
      failsCode(voiceNetDurationUnmeasured),
    );
  });

  test(
    'cloning is not displayed as allowed without a live voiceClone right',
    () {
      expect(
        display
            .present(
              profileId: 'voice-lan',
              profile: profile(cloningAllowed: false),
              rights: rights(),
            )
            .cloningDisplayedAsAllowed,
        isFalse,
      );
      expect(
        display
            .present(
              profileId: 'voice-lan',
              profile: profile(),
              rights: rights(uses: const ['exportOutput']),
            )
            .cloningDisplayedAsAllowed,
        isFalse,
      );
      final revoked = display.present(
        profileId: 'voice-lan',
        profile: profile(),
        rights: rights(status: 'revoked'),
      );
      expect(revoked.cloningDisplayedAsAllowed, isFalse);
      expect(revoked.revoked, isTrue);
      final expired = display.present(
        profileId: 'voice-lan',
        profile: profile(),
        rights: rights(status: 'expired'),
      );
      expect(expired.cloningDisplayedAsAllowed, isFalse);
      expect(expired.expired, isTrue);
      expect(
        () => display.refuseCloningAllowedClaim(revoked),
        failsCode('RIGHTS_REQUIRED'),
      );
    },
  );

  test('description is not presented as already cloned', () {
    final view = display.present(
      profileId: 'voice-lan',
      profile: profile(),
      rights: rights(),
    );
    expect(view.presentedAsAlreadyCloned, isFalse);
    expect(
      display.refuseDescriptionAsCloned,
      failsCode(descriptionIsNotCloned),
    );
    expectClosed(view);
  });

  test('default export omits samples; raw bytes stay refused; revoked rights block new tasks', () {
    final view = display.present(
      profileId: 'voice-lan',
      profile: profile(sampleHashes: const [_hashA, _hashB]),
      rights: rights(),
    );
    final exported = display.exportWithoutSamples(view);
    expect(exported.samplesOmittedByDefault, isTrue);
    expect(exported.sampleHashReferences, isEmpty);
    expect(exported.sampleBytesIncluded, isFalse);
    expect(exported.documentWrites, 0);
    expect(
      () => display.exportWithSampleReferences(view: view, userOptIn: false),
      failsCode(voiceSampleExportRequiresOptIn),
    );
    final opted = display.exportWithSampleReferences(
      view: view,
      userOptIn: true,
    );
    expect(opted.sampleHashReferences, [_hashA, _hashB]);
    expect(opted.sampleBytesIncluded, isFalse);
    expect(
      display.refuseSampleBytesInExport,
      failsCode(voiceSampleBytesNotInExport),
    );

    final revoked = display.present(
      profileId: 'voice-lan',
      profile: profile(),
      rights: rights(status: 'revoked'),
    );
    expect(
      () => display.refuseStartTtsOrClone(revoked),
      failsCode(voicePinRevoked),
    );
  });

  test('TTS is not singing and I-049 / I-050 runtimes are not opened', () {
    final view = display.present(
      profileId: 'voice-lan',
      profile: profile(),
      rights: rights(),
    );
    expect(display.refuseTtsAsSinging, failsCode(ttsIsNotSinging));
    expect(
      () => display.refuseStartTtsOrClone(view),
      failsCode(cloneInferenceUnavailable),
    );
    expect(view.ttsRuntimeOpened, isFalse);
    expect(view.cloneRuntimeOpened, isFalse);
    expect(view.weightsDownloaded, isFalse);
    expectClosed(view);
  });
}
