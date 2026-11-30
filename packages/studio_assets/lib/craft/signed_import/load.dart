/// DEV shelf load of admitted FilmCraft steps by installed contentHash.
/// Not project application, not a CommandCoordinator apply, and not a
/// production FTS/RAG path.
library;

import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import '../skill_privilege.dart';
import 'retrieve.dart';
import 'shelf.dart';
import 'strict_json.dart';

const _admittedActions = {
  'proposeShot',
  'proposeEdit',
  'analyze',
  'generateCandidate',
  'runSkill',
};

final class SkillLoadedStep {
  SkillLoadedStep({
    required this.id,
    required this.action,
    required this.toolId,
    required List<String> dependsOn,
    required this.argumentsTemplateHash,
    required this.outputSchemaHash,
    this.budgetPolicy = 'inheritOnly',
  }) : dependsOn = List.unmodifiable(dependsOn) {
    requireId(id);
    requireId(toolId);
    requireThat(_admittedActions.contains(action), 'SCHEMA', 'action');
    requireThat(admittedFilmCraftTools.contains(toolId), 'SCHEMA', 'toolId');
    requireThat(isHash(argumentsTemplateHash), 'HASH', 'argumentsTemplateHash');
    requireThat(isHash(outputSchemaHash), 'HASH', 'outputSchemaHash');
    requireThat(budgetPolicy == 'inheritOnly', 'SCHEMA', 'budgetPolicy');
    requireThat(dependsOn.length <= 16, 'LIMIT', 'dependsOn');
    for (final dep in dependsOn) {
      requireId(dep);
    }
  }

  final String id, action, toolId, argumentsTemplateHash, outputSchemaHash;
  final String budgetPolicy;
  final List<String> dependsOn;
}

final class SkillLoadedSteps {
  SkillLoadedSteps({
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
  bool get executionAuthority => false;
  bool get privilegeEnlarged => false;
  int get documentWrites => 0;
}

bool loadedStepsHaveCycle(List<SkillLoadedStep> steps) {
  final byId = {for (final step in steps) step.id: step};
  const visiting = 1, done = 2;
  final state = <String, int>{};
  bool walk(String id) {
    final seen = state[id];
    if (seen == visiting) return true;
    if (seen == done) return false;
    state[id] = visiting;
    final step = byId[id];
    if (step != null) {
      for (final dep in step.dependsOn) {
        if (walk(dep)) return true;
      }
    }
    state[id] = done;
    return false;
  }

  for (final step in steps) {
    if (walk(step.id)) return true;
  }
  return false;
}

/// Re-reads already-installed envelope bytes. Hash/parse failure returns null.
SkillLoadedSteps? decodeInstalledSteps(
  SkillShelfRecord record,
  Uint8List bytes,
) {
  final film = decodeInstalledFilm(record, bytes);
  if (film == null) return null;
  try {
    final required = _strings(film['requiredTools'], 16, 128);
    final raw = array(film['steps'], 16);
    final ids = <String>{};
    final steps = <SkillLoadedStep>[];
    for (final item in raw) {
      final s = object(item);
      final id = s['id'];
      requireThat(id is String && ids.add(id), 'SCHEMA', 'steps');
      final toolId = s['toolId'];
      requireThat(
        toolId is String && required.contains(toolId),
        'SCHEMA',
        'steps',
      );
      if (!admittedFilmCraftTools.contains(toolId)) {
        throw StudioException('UNSUPPORTED_EDIT_TECHNIQUE', toolId as String);
      }
      final depends = array(s['dependsOn'], 16);
      requireThat(depends.every((d) => d is String), 'SCHEMA', 'dependsOn');
      steps.add(
        SkillLoadedStep(
          id: id as String,
          action: s['action'] as String,
          toolId: toolId as String,
          dependsOn: [for (final d in depends) d as String],
          argumentsTemplateHash: s['argumentsTemplateHash'] as String,
          outputSchemaHash: s['outputSchemaHash'] as String,
          budgetPolicy: s['budgetPolicy'] as String,
        ),
      );
    }
    if (steps.length > 16 || loadedStepsHaveCycle(steps)) {
      throw const StudioException(skillPlanInvalid, 'steps');
    }
    return SkillLoadedSteps(
      skillId: film['id'] as String,
      version: film['version'] as String,
      contentHash: record.contentHash,
      requiredTools: required,
      steps: steps,
    );
  } on StudioException catch (error) {
    if (error.code == skillPlanInvalid ||
        error.code == 'UNSUPPORTED_EDIT_TECHNIQUE') {
      rethrow;
    }
    return null;
  }
}

List<String> _strings(Object? raw, int maxItems, int maxLen) {
  final list = array(raw, maxItems);
  requireThat(list.every((e) => e is String && (e).length <= maxLen), 'SCHEMA');
  return [for (final e in list) e as String];
}
