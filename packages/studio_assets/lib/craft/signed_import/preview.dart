/// DEV compile preview/diff of already-loaded admitted FilmCraft steps.
/// Not project application, not a CommandCoordinator apply, and not a
/// production FTS/RAG path.
library;

import 'load.dart';

/// Official s8f execute gates that remain required before a later apply.
/// This preview does not mark them passed.
const compilePreviewGatesStillRequired = [
  'toolRuntime',
  'budget',
  'upload',
  'license',
  'portrait',
];

final class SkillCompilePreview {
  SkillCompilePreview({
    required this.skillId,
    required this.version,
    required this.contentHash,
    required List<String> requiredTools,
    required List<SkillLoadedStep> steps,
  }) : requiredTools = List.unmodifiable(requiredTools),
       steps = List.unmodifiable(steps);

  final String skillId, version, contentHash;
  final List<String> requiredTools;
  final List<SkillLoadedStep> steps;
  final List<Map<String, dynamic>> editPatchGroups = const [];
  final List<Map<String, dynamic>> shotDesignPatchGroups = const [];
  final List<Object> commands = const [];
  final List<String> gatesStillRequired = compilePreviewGatesStillRequired;
  final String inverseKind = 'restoreSnapshot';
  bool get executionAuthority => false;
  bool get privilegeEnlarged => false;
  int get documentWrites => 0;
  bool get commandCoordinatorInvoked => false;
}

SkillCompilePreview previewFromLoadedSteps(SkillLoadedSteps loaded) =>
    SkillCompilePreview(
      skillId: loaded.skillId,
      version: loaded.version,
      contentHash: loaded.contentHash,
      requiredTools: loaded.requiredTools,
      steps: loaded.steps,
    );
