import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_model_install/studio_model_install.dart';

import 'timeline_route_types.dart';

/// DEV s10 EditAgent suggestions for Qwen3-1.7B. This is not a llama.cpp
/// or XCFramework runtime and does not generate video.
final class EditCommandProposal {
  const EditCommandProposal({
    required this.commandId,
    required this.kind,
    this.capabilityId,
    this.args = const {},
  });

  final String commandId, kind;
  final String? capabilityId;
  final Map<String, Object?> args;
}

final class EditAgentReceipt {
  EditAgentReceipt({
    required this.packId,
    required this.commands,
    required this.realInferenceClaimed,
    required this.videoGenerationClaimed,
    required this.manualEditAllowed,
    this.timelinePlan,
  });

  final String packId;
  final List<EditCommandProposal> commands;
  final bool realInferenceClaimed, videoGenerationClaimed, manualEditAllowed;
  final TimelineEditPlan? timelinePlan;
}

final class EditAgentSession {
  EditAgentSession({this.modelInstall, this.modelLifecycle});

  final ModelPackInstaller? modelInstall;
  final ModelReadyGate? modelLifecycle;
  bool paidApiCalled = false;
  bool llamaCppOpened = false;

  /// Whitelist EditCommand suggestions only, aligned with structured
  /// [TimelineCapabilityRouter] capability IDs. [requestVideoGeneration]
  /// is refused. A missing pack does not block manual editing.
  EditAgentReceipt proposeEditCommands({
    bool requestVideoGeneration = false,
    ProjectDocument? document,
    String? clipId,
    Q? splitAt,
    String planId = 'edit-agent-cut',
    String? label,
  }) {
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
    final args = <String, Object?>{
      'clipId': ?clipId,
      if (splitAt != null) 'at': splitAt.toJson(),
    };
    TimelineEditPlan? plan;
    if (document != null && clipId != null && splitAt != null) {
      plan = TimelineEditPlan(
        planId: planId,
        expectedRevision: document.revision,
        mode: TimelinePlanMode.dryRun,
        label: label ?? 'edit-agent:split',
        steps: [
          TimelinePlanStep(
            stepId: 'cut-1',
            capabilityId: 'timeline.clip.split',
            args: args,
          ),
        ],
      );
    }
    return EditAgentReceipt(
      packId: packQwen317b,
      commands: [
        EditCommandProposal(
          commandId: 'cmd.cut.suggest',
          kind: 'Cut',
          capabilityId: 'timeline.clip.split',
          args: args,
        ),
      ],
      realInferenceClaimed: false,
      videoGenerationClaimed: false,
      manualEditAllowed: true,
      timelinePlan: plan,
    );
  }

  /// Build a structured dry-run [TimelineEditPlan] from EditAgent suggestions
  /// ready for [TimelineCapabilityRouter] / [AgentHarness] execution.
  TimelineEditPlan proposeTimelinePlan({
    required ProjectDocument document,
    required String clipId,
    required Q splitAt,
    String planId = 'edit-agent-cut',
    String? label,
    bool requestVideoGeneration = false,
  }) {
    final receipt = proposeEditCommands(
      requestVideoGeneration: requestVideoGeneration,
      document: document,
      clipId: clipId,
      splitAt: splitAt,
      planId: planId,
      label: label,
    );
    return receipt.timelinePlan!;
  }

  void assertManualEditAllowed() {
    // ADR 0237: a missing Qwen pack must not block manual editing.
  }
}
