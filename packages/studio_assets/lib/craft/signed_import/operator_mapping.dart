/// DEV mapping of already-admitted FilmCraft toolIds onto existing
/// CraftSkillCompiler proposal slots. Not project application, not a
/// CommandCoordinator apply, and not a production FTS/RAG path.
library;

import 'package:studio_assets/craft/skill_compiler.dart' show softCameraControl;
import 'package:studio_assets/craft/skill_privilege.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'load.dart';
import 'preview.dart';

/// Official s8g SkillStep action ↔ toolId pairs. SkillValidator
/// requires a match; a mismatch is PLAN_INVALID.
const filmCraftActionToolPairs = {
  'proposeShot': 'stage.proposeShot',
  'proposeEdit': 'project.proposeEdit',
  'analyze': 'media.analyze',
  'generateCandidate': 'model.generateCandidate',
  'runSkill': 'skill.invoke',
};

const admittedFilmCraftFamilies = {
  'camera_craft',
  'lighting_craft',
  'transition_craft',
  'editing_craft',
  'workflow_craft',
};

const filmCraftOperatorMappingVersion = '1.0.0';

enum FilmCraftMappingTarget {
  shotDesign,
  editCommand,
  analysis,
  candidate,
  skillInvoke,
}

const _targetByTool = {
  'stage.proposeShot': FilmCraftMappingTarget.shotDesign,
  'project.proposeEdit': FilmCraftMappingTarget.editCommand,
  'media.analyze': FilmCraftMappingTarget.analysis,
  'model.generateCandidate': FilmCraftMappingTarget.candidate,
  'skill.invoke': FilmCraftMappingTarget.skillInvoke,
};

final class FilmCraftMappedOperator {
  FilmCraftMappedOperator({
    required this.stepId,
    required this.action,
    required this.toolId,
    required this.target,
    required this.kind,
    required this.argumentsTemplateHash,
    required this.outputSchemaHash,
  });

  final String stepId, action, toolId, kind;
  final FilmCraftMappingTarget target;
  final String argumentsTemplateHash, outputSchemaHash;
}

/// Closed mapping of admitted steps onto Craft proposal slots.
/// Patch groups are values and are never applied by this mapper.
final class FilmCraftOperatorMap {
  FilmCraftOperatorMap({
    required this.skillId,
    required this.version,
    required this.contentHash,
    required this.family,
    required List<FilmCraftMappedOperator> operators,
    required List<Map<String, dynamic>> shotDesignPatchGroups,
    required List<Map<String, dynamic>> editPatchGroups,
    required List<Map<String, dynamic>> analysisReports,
    required List<Map<String, dynamic>> candidateProposals,
    required List<Map<String, dynamic>> skillInvocations,
    this.softWarnings = const [],
    this.requiredApprovals = const ['userConfirm'],
  }) : operators = List.unmodifiable(operators),
       shotDesignPatchGroups = List.unmodifiable(shotDesignPatchGroups),
       editPatchGroups = List.unmodifiable(editPatchGroups),
       analysisReports = List.unmodifiable(analysisReports),
       candidateProposals = List.unmodifiable(candidateProposals),
       skillInvocations = List.unmodifiable(skillInvocations);

  final String skillId, version, contentHash, family;
  final List<FilmCraftMappedOperator> operators;
  final List<Map<String, dynamic>> shotDesignPatchGroups,
      editPatchGroups,
      analysisReports,
      candidateProposals,
      skillInvocations;
  final List<String> softWarnings, requiredApprovals;
  final String mappingVersion = filmCraftOperatorMappingVersion;
  final List<Object> commands = const [];
  final List<String> gatesStillRequired = compilePreviewGatesStillRequired;
  final String inverseKind = 'restoreSnapshot';
  bool get executionAuthority => false;
  bool get privilegeEnlarged => false;
  int get documentWrites => 0;
  bool get commandCoordinatorInvoked => false;
  bool get paidGenerationStarted => false;
  bool get autoPromotedToCloud => false;
  bool get physicalCameraControlClaimed => false;
  bool get newPluginRegistered => false;
  bool get projectDocumentMutated => false;
}

FilmCraftOperatorMap mapFilmCraftOperators({
  required SkillLoadedSteps loaded,
  required String family,
}) {
  if (!admittedFilmCraftFamilies.contains(family)) {
    throw StudioException(skillPlanInvalid, 'family');
  }
  if (loaded.steps.length > 16 || loadedStepsHaveCycle(loaded.steps)) {
    throw const StudioException(skillPlanInvalid, 'steps');
  }
  final operators = <FilmCraftMappedOperator>[];
  final shots = <Map<String, dynamic>>[];
  final edits = <Map<String, dynamic>>[];
  final analysis = <Map<String, dynamic>>[];
  final candidates = <Map<String, dynamic>>[];
  final invocations = <Map<String, dynamic>>[];
  final warnings = <String>{};
  for (final step in loaded.steps) {
    if (!admittedFilmCraftTools.contains(step.toolId)) {
      throw StudioException('UNSUPPORTED_EDIT_TECHNIQUE', step.toolId);
    }
    if (filmCraftActionToolPairs[step.action] != step.toolId) {
      throw StudioException(skillPlanInvalid, 'action');
    }
    final target = _targetByTool[step.toolId]!;
    final kind = _kindFor(family, target);
    final patch = _stepPatch(step, kind);
    operators.add(
      FilmCraftMappedOperator(
        stepId: step.id,
        action: step.action,
        toolId: step.toolId,
        target: target,
        kind: kind,
        argumentsTemplateHash: step.argumentsTemplateHash,
        outputSchemaHash: step.outputSchemaHash,
      ),
    );
    switch (target) {
      case FilmCraftMappingTarget.shotDesign:
        shots.add(patch);
        if (family == 'camera_craft') warnings.add(softCameraControl);
      case FilmCraftMappingTarget.editCommand:
        edits.add(patch);
      case FilmCraftMappingTarget.analysis:
        analysis.add(patch);
      case FilmCraftMappingTarget.candidate:
        candidates.add(patch);
      case FilmCraftMappingTarget.skillInvoke:
        invocations.add(patch);
    }
  }
  return FilmCraftOperatorMap(
    skillId: loaded.skillId,
    version: loaded.version,
    contentHash: loaded.contentHash,
    family: family,
    operators: operators,
    shotDesignPatchGroups: shots,
    editPatchGroups: edits,
    analysisReports: analysis,
    candidateProposals: candidates,
    skillInvocations: invocations,
    softWarnings: List.unmodifiable(warnings),
  );
}

bool _softCamera(String family) =>
    family == 'camera_craft' || family == 'lighting_craft';

String _kindFor(String family, FilmCraftMappingTarget target) {
  switch (target) {
    case FilmCraftMappingTarget.shotDesign:
      return _softCamera(family) ? 'promptSuggestion' : 'shotDesignProposal';
    case FilmCraftMappingTarget.editCommand:
      return 'reviewedCommandProposal';
    case FilmCraftMappingTarget.analysis:
      return 'analysisProposal';
    case FilmCraftMappingTarget.candidate:
      return 'generateCandidateProposal';
    case FilmCraftMappingTarget.skillInvoke:
      return 'existingSchedulerReuse';
  }
}

Map<String, dynamic> _stepPatch(SkillLoadedStep step, String kind) => {
  'kind': kind,
  'stepId': step.id,
  'action': step.action,
  'toolId': step.toolId,
  'argumentsTemplateHash': step.argumentsTemplateHash,
  'outputSchemaHash': step.outputSchemaHash,
};
