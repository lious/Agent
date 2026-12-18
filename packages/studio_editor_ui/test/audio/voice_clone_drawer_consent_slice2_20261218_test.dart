import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';
import 'package:studio_voice/voice_codes.dart';
import 'package:studio_voice/voice_consent.dart';

final class _RecordingRunner implements EditorAiActionRunner {
  int calls = 0;

  @override
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  }) async {
    calls++;
    return EditorAiActionOutcome(
      capabilityId: request.capabilityId,
      status: EditorAiActionStatus.succeeded,
      summary: 'ok',
    );
  }
}

EditorModelCatalogController _readyVoiceCloneCatalog() =>
    EditorModelCatalogController(
      packStatuses: const {packCosyvoice20p5b: ModelPackUiStatus.ready},
    );

void main() {
  group('VoiceClone Slice 2 drawer consent gate', () {
    test(
      'fails closed with CONSENT_REQUIRED when no ledger is configured',
      () async {
        final runner = _RecordingRunner();
        final actions = EditorAiActionController(
          catalog: _readyVoiceCloneCatalog(),
          runner: runner,
        );
        addTearDown(actions.dispose);

        await actions.run('voiceClone');

        expect(actions.status, EditorAiActionStatus.failed);
        expect(actions.outcome?.refusalCode, consentRequired);
        expect(actions.outcome?.runnerInvoked, isFalse);
        expect(actions.runnerInvocationCount, 0);
        expect(runner.calls, 0);
      },
    );

    test(
      'enforces grant -> run -> revoke on shared VoiceConsentLedger',
      () async {
        final ledger = VoiceConsentLedger();
        final runner = _RecordingRunner();
        final actions = EditorAiActionController(
          catalog: _readyVoiceCloneCatalog(),
          runner: runner,
          voiceConsentLedger: ledger,
          voiceProfileId: 'profile-local-user',
        );
        addTearDown(actions.dispose);

        // Before grant: CONSENT_REQUIRED.
        await actions.run('voiceClone');
        expect(actions.outcome?.refusalCode, consentRequired);
        expect(actions.outcome?.runnerInvoked, isFalse);
        expect(runner.calls, 0);

        // Grant clone consent -> runner executes.
        ledger.grant(
          VoiceConsent(
            consentId: 'consent-1',
            subjectPersonId: 'subject-1',
            voiceProfileId: 'profile-local-user',
            uses: const {'voiceClone'},
            grantedAt: DateTime.utc(2026, 12, 18),
          ),
        );
        await actions.run('voiceClone');
        expect(actions.status, EditorAiActionStatus.succeeded);
        expect(actions.outcome?.runnerInvoked, isTrue);
        expect(runner.calls, 1);

        // Revoke consent -> immediately refused with CONSENT_REVOKED, runner not invoked.
        ledger.revoke('profile-local-user', at: DateTime.utc(2026, 12, 18, 1));
        await actions.run('voiceClone');
        expect(actions.status, EditorAiActionStatus.failed);
        expect(actions.outcome?.refusalCode, consentRevoked);
        expect(actions.outcome?.runnerInvoked, isFalse);
        expect(runner.calls, 1);
      },
    );

    test('refuses CONSENT_REQUIRED when consent excludes clone use', () async {
      final ledger = VoiceConsentLedger()
        ..grant(
          VoiceConsent(
            consentId: 'consent-2',
            subjectPersonId: 'subject-2',
            voiceProfileId: 'profile-local-user',
            uses: const {'tts'},
            grantedAt: DateTime.utc(2026, 12, 18),
          ),
        );
      final runner = _RecordingRunner();
      final actions = EditorAiActionController(
        catalog: _readyVoiceCloneCatalog(),
        runner: runner,
        voiceConsentLedger: ledger,
      );
      addTearDown(actions.dispose);

      await actions.run('voiceClone');
      expect(actions.outcome?.refusalCode, consentRequired);
      expect(actions.outcome?.runnerInvoked, isFalse);
      expect(runner.calls, 0);
    });

    test(
      'non-voiceClone capabilities do not require voice consent ledger',
      () async {
        final catalog = EditorModelCatalogController(
          packStatuses: const {packKokoro82m: ModelPackUiStatus.ready},
        );
        final runner = _RecordingRunner();
        final actions = EditorAiActionController(
          catalog: catalog,
          runner: runner,
        );
        addTearDown(actions.dispose);

        await actions.run('tts');
        expect(actions.status, EditorAiActionStatus.succeeded);
        expect(runner.calls, 1);
      },
    );

    testWidgets(
      'StudioDesktopShellApp shares one VoiceConsentLedger between CharactersPage and drawer aiActions',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final appKey = GlobalKey<StudioDesktopShellAppState>();
        await tester.pumpWidget(StudioDesktopShellApp(key: appKey));
        await tester.pumpAndSettle();

        final state = appKey.currentState!;
        expect(
          identical(
            state.controllers.aiActions.voiceConsentLedger,
            state.voiceCloneSurface.ledger,
          ),
          isTrue,
        );

        // Before CharactersPage consent: drawer voiceClone fails closed with CONSENT_REQUIRED.
        await state.controllers.aiActions.run('voiceClone');
        expect(
          state.controllers.aiActions.outcome?.refusalCode,
          consentRequired,
        );
        expect(state.controllers.aiActions.outcome?.runnerInvoked, isFalse);

        // Open CharactersPage from Creation Hub and grant consent via UI switch.
        await tester.tap(find.byKey(const Key('creation-hub-tool-characters')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('characters-open-voice-clone')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('voice-consent-switch')));
        await tester.pump();

        // After consent: drawer passes consent gate and honestly hits MODEL_NOT_INSTALLED preflight.
        await state.controllers.aiActions.run('voiceClone');
        expect(
          state.controllers.aiActions.outcome?.refusalCode,
          isNot(consentRequired),
        );
        expect(
          state.controllers.aiActions.outcome?.refusalCode,
          isNot(consentRevoked),
        );
        expect(state.controllers.aiActions.outcome?.runnerInvoked, isFalse);

        // Revoke in CharactersPage -> drawer immediately refuses CONSENT_REVOKED (no bypass).
        await tester.tap(find.byKey(const Key('voice-revoke')));
        await tester.pump();
        await state.controllers.aiActions.run('voiceClone');
        expect(
          state.controllers.aiActions.outcome?.refusalCode,
          consentRevoked,
        );
        expect(state.controllers.aiActions.outcome?.runnerInvoked, isFalse);
      },
    );
  });
}
