import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

/// Increment 3.80 official DEV Qwen EditAgent session. This does not
/// open llama.cpp / XCFramework, does not generate video, and is not
/// V-020 qualification. Manual editing stays allowed when the pack is
/// missing.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test('a missing Qwen pack does not block manual editing and is not auto-promoted', () {
    final session = EditAgentSession();
    expect(session.proposeEditCommands, code(modelNotInstalled));
    session.assertManualEditAllowed();
    expect(session.paidApiCalled, isFalse);
    expect(session.llamaCppOpened, isFalse);
  });

  test(
    'proposeEditCommands installed but not ready reports MODEL_PACK_NOT_READY',
    () async {
      final installer = await SyntheticModelPacks.install([packQwen317b]);
      final session = EditAgentSession(modelInstall: installer);
      expect(session.proposeEditCommands, code(modelPackNotReady));
      session.assertManualEditAllowed();
    },
  );

  test('proposeEditCommands after ready returns whitelist suggestions without opening llama.cpp', () async {
    final packs = await SyntheticModelPacks.installAndReady([packQwen317b]);
    final session = EditAgentSession(
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    final receipt = session.proposeEditCommands();
    expect(receipt.packId, packQwen317b);
    expect(receipt.commands, isNotEmpty);
    expect(receipt.commands.first.kind, 'Cut');
    expect(receipt.realInferenceClaimed, isFalse);
    expect(receipt.videoGenerationClaimed, isFalse);
    expect(receipt.manualEditAllowed, isTrue);
    expect(session.llamaCppOpened, isFalse);
    expect(session.paidApiCalled, isFalse);
  });

  test(
    'video generation is refused even after the Qwen pack is ready',
    () async {
      final packs = await SyntheticModelPacks.installAndReady([packQwen317b]);
      final session = EditAgentSession(
        modelInstall: packs.installer,
        modelLifecycle: packs.lifecycle,
      );
      expect(
        () => session.proposeEditCommands(requestVideoGeneration: true),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(session.llamaCppOpened, isFalse);
    },
  );
}
