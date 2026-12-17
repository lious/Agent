import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:studio_voice/clone_job.dart';
import 'package:studio_voice/voice_clone_surface.dart';
import 'package:studio_voice/voice_codes.dart';
import 'package:studio_voice/voice_consent.dart';
import 'package:studio_voice/voice_store.dart';

final class _TestCloneBackend implements CloneBackend {
  @override
  VoiceEmbedding infer({
    required String voiceProfileId,
    required String traceId,
    required List<int> referencePcm,
  }) => VoiceEmbedding(
    embeddingId: 'emb-$traceId',
    voiceProfileId: voiceProfileId,
    traceId: traceId,
    bytes: referencePcm,
  );
}

void main() {
  testWidgets(
    'runtime unavailable still allows consent + revoke and refuses generate honestly with all codes',
    (tester) async {
      final ledger = VoiceConsentLedger();
      final surface = VoiceCloneSurface(
        ledger: ledger,
        voiceProfileId: 'voice-user-1',
        subjectPersonId: 'subject-user-1',
        consentId: 'consent-user-1',
        runtimeAvailable: false,
        v015Passed: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: CharactersPage(
            onBack: () {},
            voiceCloneSurface: surface,
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('characters-open-voice-clone')));
      await tester.pump();

      expect(find.byKey(const Key('voice-quality-chip')), findsOneWidget);
      expect(find.byKey(const Key('voice-unavailable-chip')), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const Key('voice-revoke')))
            .onPressed,
        isNull,
      );

      // Consent switch works even when local runtime is unavailable.
      await tester.tap(find.byKey(const Key('voice-consent-switch')));
      await tester.pump();
      expect(surface.view.consented, isTrue);
      expect(surface.canRevokeConsent, isTrue);
      expect(
        surface.sampleAvailability,
        VoiceCloneSampleAvailability.undecided,
      );

      // Record sample and attempt generate: honest refusal with both runtime + pack codes.
      await tester.tap(find.byKey(const Key('voice-capture')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('voice-generate')));
      await tester.pump();

      final statusText = tester
          .widget<Text>(find.byKey(const Key('voice-status')))
          .data!;
      expect(statusText, contains(localRuntimeUnavailableCode));
      expect(statusText, contains(modelNotInstalled));
      expect(statusText, contains(localRuntimeUnavailableHonestRejectText));
      expect(statusText, isNot(contains('已生成占位结果')));
      expect(surface.view.executionCount, 0);

      // Revoke remains enabled even when runtime is unavailable.
      await tester.tap(find.byKey(const Key('voice-revoke')));
      await tester.pump();
      expect(surface.view.consented, isFalse);
      expect(surface.view.revoked, isTrue);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('voice-generate')))
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'default FakeCloneBackend fails closed with CLONE_INFERENCE_UNAVAILABLE even when ready',
    (tester) async {
      final ledger = VoiceConsentLedger();
      final packs = await SyntheticModelPacks.installAndReady([
        packCosyvoice20p5b,
      ]);
      final surface = VoiceCloneSurface(
        ledger: ledger,
        voiceProfileId: 'voice-fail-closed',
        subjectPersonId: 'subject-fail-closed',
        consentId: 'consent-fail-closed',
        runtimeAvailable: true,
        v015Passed: false,
        modelInstall: packs.installer,
        modelLifecycle: packs.lifecycle,
        backend: FakeCloneBackend(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: CharactersPage(
            onBack: () {},
            voiceCloneSurface: surface,
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('characters-open-voice-clone')));
      await tester.pump();

      await tester.tap(find.byKey(const Key('voice-consent-switch')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('voice-capture')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('voice-generate')));
      await tester.pump();

      expect(surface.view.executionCount, 0);
      final statusText = tester
          .widget<Text>(find.byKey(const Key('voice-status')))
          .data!;
      expect(statusText, contains(cloneInferenceUnavailable));
    },
  );

  testWidgets(
    'injected ready VoiceCloneSurface executes via test backend and enforces revoke',
    (tester) async {
      final ledger = VoiceConsentLedger();
      final packs = await SyntheticModelPacks.installAndReady([
        packCosyvoice20p5b,
      ]);
      final surface = VoiceCloneSurface(
        ledger: ledger,
        voiceProfileId: 'voice-user-2',
        subjectPersonId: 'subject-user-2',
        consentId: 'consent-user-2',
        runtimeAvailable: true,
        v015Passed: false,
        modelInstall: packs.installer,
        modelLifecycle: packs.lifecycle,
        backend: _TestCloneBackend(),
      );

      expect(surface.cloneResultCacheImplemented, isFalse);
      expect(surface.hasStoredGeneratedResult, isFalse);
      expect(surface.paidCloudAutoPromoted, isFalse);
      expect(surface.ttsIsSinging, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: CharactersPage(
            onBack: () {},
            voiceCloneSurface: surface,
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('characters-open-voice-clone')));
      await tester.pump();

      expect(find.byKey(const Key('voice-quality-chip')), findsOneWidget);
      expect(find.byKey(const Key('voice-unavailable-chip')), findsNothing);

      await tester.tap(find.byKey(const Key('voice-consent-switch')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('voice-capture')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('voice-generate')));
      await tester.pump();

      expect(surface.view.executionCount, 1);
      final statusText = tester
          .widget<Text>(find.byKey(const Key('voice-status')))
          .data!;
      expect(statusText, contains('第 1 次'));
      expect(find.textContaining('V-015 未通过'), findsOneWidget);

      await tester.tap(find.byKey(const Key('voice-revoke')));
      await tester.pump();
      expect(surface.view.consented, isFalse);
      expect(surface.view.revoked, isTrue);

      final afterRevoke = surface.generate(
        jobId: 'job-after-revoke',
        traceId: 'trace-after-revoke',
      );
      expect(afterRevoke.ok, isFalse);
      expect(afterRevoke.refusalCodes, contains(consentRevoked));
    },
  );

  testWidgets(
    'StudioDesktopShellApp defaults characters voice-clone runtime to unavailable honestly',
    (tester) async {
      const size = Size(1400, 900);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.binding.setSurfaceSize(size);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final drafts = CreationDraftsController();
      addTearDown(drafts.dispose);

      await tester.pumpWidget(
        StudioDesktopShellApp(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
          interactionOverride: DesktopInteractionPlatform.linux,
          initialRoute: StudioDesktopRoute.hub,
          initialWidth: size.width,
          drafts: drafts,
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('creation-hub-tool-characters')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('characters-open-voice-clone')));
      await tester.pump();

      expect(find.byKey(const Key('voice-quality-chip')), findsOneWidget);
      expect(find.byKey(const Key('voice-unavailable-chip')), findsOneWidget);
    },
  );
}
