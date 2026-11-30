import 'package:studio_assets/craft/signed_import/importer.dart';
import 'package:studio_assets/craft/signed_import/load.dart';
import 'package:studio_assets/craft/signed_import/operator_mapping.dart';
import 'package:studio_assets/craft/signed_import/shelf.dart';
import 'package:studio_assets/craft/signed_import/preview.dart';
import 'package:studio_assets/craft/skill_compiler.dart' show softCameraControl;
import 'package:studio_assets/craft/skill_privilege.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

import 'backend_test.dart' show backend;
import 'fixture.dart';

const _h0 =
    'sha256:0000000000000000000000000000000000000000000000000000000000000000';
const _h1 =
    'sha256:1111111111111111111111111111111111111111111111111111111111111111';
const _content =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((x) => x.code, 'code', equals(code)));

Matcher fails(String part) => throwsA(
  isA<StudioException>().having(
    (x) => x.code,
    'code',
    equals('SKILL_IMPORT_$part'),
  ),
);

SkillLoadedStep step({
  required String id,
  required String action,
  required String toolId,
}) => SkillLoadedStep(
  id: id,
  action: action,
  toolId: toolId,
  dependsOn: const [],
  argumentsTemplateHash: _h0,
  outputSchemaHash: _h1,
);

SkillLoadedSteps loaded({
  String skillId = 'craft.test',
  List<SkillLoadedStep>? steps,
  List<String>? requiredTools,
}) {
  final list =
      steps ?? [step(id: 'a', action: 'analyze', toolId: 'media.analyze')];
  return SkillLoadedSteps(
    skillId: skillId,
    version: '1.0.0',
    contentHash: _content,
    requiredTools: requiredTools ?? [for (final s in list) s.toolId],
    steps: list,
  );
}

void expectClosed(FilmCraftOperatorMap mapped) {
  expect(mapped.executionAuthority, isFalse);
  expect(mapped.privilegeEnlarged, isFalse);
  expect(mapped.documentWrites, 0);
  expect(mapped.commandCoordinatorInvoked, isFalse);
  expect(mapped.paidGenerationStarted, isFalse);
  expect(mapped.autoPromotedToCloud, isFalse);
  expect(mapped.physicalCameraControlClaimed, isFalse);
  expect(mapped.newPluginRegistered, isFalse);
  expect(mapped.projectDocumentMutated, isFalse);
  expect(mapped.commands, isEmpty);
  expect(mapped.inverseKind, 'restoreSnapshot');
  expect(mapped.gatesStillRequired, compilePreviewGatesStillRequired);
  expect(mapped.requiredApprovals, contains('userConfirm'));
  expect(mapped.mappingVersion, filmCraftOperatorMappingVersion);
}

void main() {
  test('analyze maps to an analysis report, not patches or commands', () {
    final mapped = mapFilmCraftOperators(
      loaded: loaded(),
      family: 'camera_craft',
    );
    expect(mapped.analysisReports, hasLength(1));
    expect(mapped.analysisReports.single['kind'], 'analysisProposal');
    expect(mapped.analysisReports.single['toolId'], 'media.analyze');
    expect(mapped.shotDesignPatchGroups, isEmpty);
    expect(mapped.editPatchGroups, isEmpty);
    expect(mapped.candidateProposals, isEmpty);
    expect(mapped.skillInvocations, isEmpty);
    expect(mapped.softWarnings, isEmpty);
    expectClosed(mapped);
  });

  test(
    'camera proposeShot is a soft promptSuggestion with SOFT_CAMERA_CONTROL',
    () {
      final mapped = mapFilmCraftOperators(
        loaded: loaded(
          steps: [
            step(
              id: 'shot',
              action: 'proposeShot',
              toolId: 'stage.proposeShot',
            ),
          ],
        ),
        family: 'camera_craft',
      );
      expect(mapped.shotDesignPatchGroups, hasLength(1));
      expect(mapped.shotDesignPatchGroups.single['kind'], 'promptSuggestion');
      expect(
        mapped.shotDesignPatchGroups.single['toolId'],
        'stage.proposeShot',
      );
      expect(mapped.softWarnings, [softCameraControl]);
      expect(mapped.editPatchGroups, isEmpty);
      expect(mapped.commands, isEmpty);
      expect(mapped.physicalCameraControlClaimed, isFalse);
      expectClosed(mapped);
    },
  );

  test('lighting proposeShot is a soft prompt without a camera warning', () {
    final mapped = mapFilmCraftOperators(
      loaded: loaded(
        steps: [
          step(id: 'shot', action: 'proposeShot', toolId: 'stage.proposeShot'),
        ],
      ),
      family: 'lighting_craft',
    );
    expect(mapped.shotDesignPatchGroups.single['kind'], 'promptSuggestion');
    expect(mapped.softWarnings, isEmpty);
    expect(mapped.physicalCameraControlClaimed, isFalse);
    expectClosed(mapped);
  });

  test('editing proposeEdit is a reviewed command proposal, not an applied EditOperation', () {
    final mapped = mapFilmCraftOperators(
      loaded: loaded(
        steps: [
          step(
            id: 'edit',
            action: 'proposeEdit',
            toolId: 'project.proposeEdit',
          ),
        ],
      ),
      family: 'editing_craft',
    );
    expect(mapped.editPatchGroups, hasLength(1));
    expect(mapped.editPatchGroups.single['kind'], 'reviewedCommandProposal');
    expect(mapped.editPatchGroups.single['toolId'], 'project.proposeEdit');
    expect(mapped.commands, isEmpty);
    expect(mapped.shotDesignPatchGroups, isEmpty);
    expectClosed(mapped);
  });

  test('generateCandidate does not start paid generation or auto-promote to a cloud job', () {
    final mapped = mapFilmCraftOperators(
      loaded: loaded(
        steps: [
          step(
            id: 'gen',
            action: 'generateCandidate',
            toolId: 'model.generateCandidate',
          ),
        ],
      ),
      family: 'workflow_craft',
    );
    expect(mapped.candidateProposals, hasLength(1));
    expect(
      mapped.candidateProposals.single['kind'],
      'generateCandidateProposal',
    );
    expect(mapped.paidGenerationStarted, isFalse);
    expect(mapped.autoPromotedToCloud, isFalse);
    expect(mapped.gatesStillRequired, containsAll(['budget', 'upload']));
    expectClosed(mapped);
  });

  test('runSkill reuses the existing scheduler and registers no plugin', () {
    final mapped = mapFilmCraftOperators(
      loaded: loaded(
        steps: [step(id: 'run', action: 'runSkill', toolId: 'skill.invoke')],
      ),
      family: 'workflow_craft',
    );
    expect(mapped.skillInvocations, hasLength(1));
    expect(mapped.skillInvocations.single['kind'], 'existingSchedulerReuse');
    expect(mapped.skillInvocations.single['toolId'], 'skill.invoke');
    expect(mapped.newPluginRegistered, isFalse);
    expectClosed(mapped);
  });

  test('official mixed steps land in the matching proposal slots', () {
    final mapped = mapFilmCraftOperators(
      loaded: loaded(
        steps: [
          step(id: 'a', action: 'analyze', toolId: 'media.analyze'),
          step(id: 'b', action: 'proposeShot', toolId: 'stage.proposeShot'),
          step(id: 'c', action: 'proposeEdit', toolId: 'project.proposeEdit'),
          step(
            id: 'd',
            action: 'generateCandidate',
            toolId: 'model.generateCandidate',
          ),
          step(id: 'e', action: 'runSkill', toolId: 'skill.invoke'),
        ],
      ),
      family: 'workflow_craft',
    );
    expect(mapped.operators, hasLength(5));
    expect(mapped.analysisReports, hasLength(1));
    expect(mapped.shotDesignPatchGroups.single['kind'], 'shotDesignProposal');
    expect(mapped.editPatchGroups, hasLength(1));
    expect(mapped.candidateProposals, hasLength(1));
    expect(mapped.skillInvocations, hasLength(1));
    expect(mapped.softWarnings, isEmpty);
    expectClosed(mapped);
  });

  test('mismatched action and toolId is PLAN_INVALID', () {
    expect(
      () => mapFilmCraftOperators(
        loaded: loaded(
          steps: [
            step(
              id: 'bad',
              action: 'proposeShot',
              toolId: 'project.proposeEdit',
            ),
          ],
        ),
        family: 'editing_craft',
      ),
      failsCode(skillPlanInvalid),
    );
  });

  test('unlisted toolId cannot be constructed as a loaded step', () {
    expect(
      () => SkillLoadedStep(
        id: 'bad',
        action: 'proposeEdit',
        toolId: 'shell',
        dependsOn: const [],
        argumentsTemplateHash: _h0,
        outputSchemaHash: _h1,
      ),
      fails('SCHEMA'),
    );
  });

  test('unknown family is PLAN_INVALID', () {
    expect(
      () => mapFilmCraftOperators(loaded: loaded(), family: 'unknown_craft'),
      failsCode(skillPlanInvalid),
    );
  });

  group('repository mapping', () {
    final crypto = backend();
    late FixtureSigner signer;
    late BuildTimeSignaturePolicy pinned;
    late ImportUserActionPort ui;
    late ImportAppSnapshot state;
    late MemorySkillShelf shelf;
    late FilmSkillRepository importer;

    ImportAppSnapshot snapshot({
      required Set<String> tools,
      Map<String, dynamic>? namespace,
    }) => ImportAppSnapshot(
      profile: AppProfile(appId: 'studio', region: 'test', features: {}),
      namespace: namespace ?? ns,
      policy: pinned,
      nowSeconds: 100,
      clockConfident: true,
      installedAllowlist: tools,
      sessionGrant: tools,
      branchScope: tools,
    );

    SkillShelfRecord installPack({
      String id = 'camera.test',
      String family = 'camera_craft',
      List<Map<String, dynamic>>? steps,
      List<String>? tools,
    }) {
      final pack = PackFixture();
      pack.film['id'] = id;
      pack.film['family'] = family;
      pack.payloadSkillId = id;
      pack.payloadVersion = pack.film['version'] as String;
      if (steps != null) {
        pack.film['steps'] = steps;
        pack.film['requiredTools'] = tools;
        pack.manifest['requiredTools'] = tools;
      }
      final bytes = pack.envelope([signer]);
      final report = importer.importPack(
        SkillReadToken.capture(bytes),
        ns,
        state.policy,
      );
      importer.acknowledge(ui.explicitPreviewConsent(report.previewId));
      return importer.install(ui.explicitInstallConsent(report.previewId));
    }

    setUp(() {
      signer = FixtureSigner(0);
      pinned = BuildTimeSignaturePolicy(policy([signer]));
      state = snapshot(tools: const {'media.analyze'});
      ui = ImportUserActionPort.forTrustedUi();
      shelf = MemorySkillShelf();
      importer = FilmSkillRepository(crypto, () => state, ui, shelf: shelf);
    });
    tearDown(() => signer.dispose());

    test('installed pack maps admitted steps without applying', () {
      final record = installPack();
      final mapped = importer.mapCompiledOperators(record.contentHash);
      expect(mapped.skillId, record.skillId);
      expect(mapped.contentHash, record.contentHash);
      expect(mapped.family, 'camera_craft');
      expect(mapped.analysisReports, hasLength(1));
      expectClosed(mapped);

      final preview = importer.previewCompiled(record.contentHash);
      expect(preview.editPatchGroups, isEmpty);
      expect(preview.shotDesignPatchGroups, isEmpty);
      expect(preview.commands, isEmpty);
      expect(preview.commandCoordinatorInvoked, isFalse);
    });

    test('grant missing is TOOL_NOT_ALLOWED; ack-only cannot map', () {
      final record = installPack();
      state = snapshot(tools: const {});
      expect(
        () => importer.mapCompiledOperators(record.contentHash),
        failsCode('TOOL_NOT_ALLOWED'),
      );

      final ackOnly = FilmSkillRepository(crypto, () => state, ui);
      expect(
        () => ackOnly.mapCompiledOperators(record.contentHash),
        fails('INSTALL_REFUSED'),
      );
    });

    test('editing pack maps proposeEdit after install', () {
      const tools = {'project.proposeEdit'};
      state = snapshot(tools: tools);
      importer = FilmSkillRepository(crypto, () => state, ui, shelf: shelf);
      final record = installPack(
        id: 'edit.cut',
        family: 'editing_craft',
        tools: const ['project.proposeEdit'],
        steps: [
          {
            'id': 'edit',
            'action': 'proposeEdit',
            'dependsOn': [],
            'toolId': 'project.proposeEdit',
            'argumentsTemplateHash': _h0,
            'outputSchemaHash': _h1,
            'budgetPolicy': 'inheritOnly',
          },
        ],
      );
      final mapped = importer.mapCompiledOperators(record.contentHash);
      expect(mapped.editPatchGroups.single['kind'], 'reviewedCommandProposal');
      expect(mapped.commands, isEmpty);
      expectClosed(mapped);
    });
  });
}
