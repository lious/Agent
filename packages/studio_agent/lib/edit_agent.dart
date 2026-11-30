import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// DEV s10 EditAgent suggestions for Qwen3-1.7B. This is not a llama.cpp
/// or XCFramework runtime and does not generate video.
final class EditCommandProposal {
  const EditCommandProposal({required this.commandId, required this.kind});

  final String commandId, kind;
}

final class EditAgentReceipt {
  EditAgentReceipt({
    required this.packId,
    required this.commands,
    required this.realInferenceClaimed,
    required this.videoGenerationClaimed,
    required this.manualEditAllowed,
  });

  final String packId;
  final List<EditCommandProposal> commands;
  final bool realInferenceClaimed, videoGenerationClaimed, manualEditAllowed;
}

final class EditAgentSession {
  EditAgentSession({this.modelInstall, this.modelLifecycle});

  final ModelPackInstaller? modelInstall;
  final ModelReadyGate? modelLifecycle;
  bool paidApiCalled = false;
  bool llamaCppOpened = false;

  /// Whitelist EditCommand suggestions only. [requestVideoGeneration]
  /// is refused. A missing pack does not block manual editing.
  EditAgentReceipt proposeEditCommands({bool requestVideoGeneration = false}) {
    if (requestVideoGeneration) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'videoGeneration',
      );
    }
    requireInstalledPack(modelInstall, packQwen317b);
    requireReadyPack(modelLifecycle, packQwen317b);
    paidApiCalled = false;
    llamaCppOpened = false;
    return EditAgentReceipt(
      packId: packQwen317b,
      commands: const [
        EditCommandProposal(commandId: 'cmd.cut.suggest', kind: 'Cut'),
      ],
      realInferenceClaimed: false,
      videoGenerationClaimed: false,
      manualEditAllowed: true,
    );
  }

  void assertManualEditAllowed() {
    // ADR 0237: a missing Qwen pack must not block manual editing.
  }
}
