import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_generation_resource_probe/studio_generation_resource_probe.dart';
import 'package:test/test.dart';

/// Increment 3.99 official I-012 / s5b leftover: in-generation
/// resources write progress in the workspace outbox or candidate
/// table and must not mint a project revision, recopy weights, or
/// forge a ready Asset.
///
/// This file does not re-qualify I-040, I-033, I-024 ExportService,
/// Increment 2.50 packMode, the s5c PENDING_MEDIA complete-archive
/// sentence, Increment 3.97 SaveAsCopyAdmission, or ADR 0098.
/// I-004 attach and I-013 job archival stay unopened. InversePatch
/// kind stays restoreSnapshot. Project user_version stays 9. I-012
/// stays partial. Existing I-012 remainingAcceptance wording is
/// not silently cleared.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('long-task progress stays in the outbox or candidate table and must not mint a revision, recopy weights, or forge a ready Asset', () {
    final admission = GenerationResourceAdmission();
    final ok = admission.admit(
      const GenerationResourceRequest(
        kind: 'longTaskProgress',
        writesProgressToOutboxOrCandidateTable: true,
      ),
    );
    expect(ok.admitted, isTrue);
    expect(ok.progressInOutboxOrCandidateTable, isTrue);
    expect(ok.documentWrites, 0);
    expect(
      () => admission.admit(
        const GenerationResourceRequest(
          kind: 'longTaskProgress',
          writesProgressToOutboxOrCandidateTable: true,
          mintsProjectRevision: true,
        ),
      ),
      code(generationMustNotMintRevision),
    );
    expect(
      () => admission.admit(
        const GenerationResourceRequest(
          kind: 'longTaskProgress',
          writesProgressToOutboxOrCandidateTable: true,
          recopiesWeights: true,
        ),
      ),
      code(weightsRecopyForbidden),
    );
    expect(
      () => admission.admit(
        const GenerationResourceRequest(
          kind: 'longTaskProgress',
          writesProgressToOutboxOrCandidateTable: true,
          forgesReadyAsset: true,
        ),
      ),
      code(candidateNotReadyAsset),
    );
    expect(admission.userVersion, 9);
    expect(admission.inversePatchKind, 'restoreSnapshot');
    expect(admission.documentWrites, 0);
  });

  test('Shot+Gap is admitted; archive descriptions record only logicalId and stateAtFreeze; unreadied export is PENDING_MEDIA; save must disclose unfinished shots', () {
    final admission = GenerationResourceAdmission();
    final shot = admission.admit(
      const GenerationResourceRequest(
        kind: 'plannedShot',
        plannedShotIsShotPlusGap: true,
      ),
    );
    expect(shot.admitted, isTrue);
    expect(shot.plannedShotIsShotPlusGap, isTrue);

    final description = admission.admit(
      const GenerationResourceRequest(
        kind: 'archiveDescription',
        recordsLogicalIdAndStateAtFreeze: true,
      ),
    );
    expect(description.admitted, isTrue);
    expect(
      () => admission.admit(
        const GenerationResourceRequest(
          kind: 'archiveDescription',
          recordsLogicalIdAndStateAtFreeze: true,
          containsResumeToken: true,
        ),
      ),
      code(resumeTokenForbidden),
    );

    expect(
      () => admission.admit(
        const GenerationResourceRequest(
          kind: 'export',
          exportUnreadiedSources: true,
          claimsCompleteExport: true,
        ),
      ),
      code(pendingMedia),
    );

    final saved = admission.admit(
      const GenerationResourceRequest(
        kind: 'projectSave',
        disclosesUnfinishedShots: true,
      ),
    );
    expect(saved.admitted, isTrue);
    expect(saved.unfinishedShotsDisclosed, isTrue);
    expect(
      () =>
          admission.admit(const GenerationResourceRequest(kind: 'projectSave')),
      code(unfinishedShotsUndisclosed),
    );
    expect(
      () => admission.admit(
        const GenerationResourceRequest(kind: 'attachArtifacts'),
      ),
      code(attachNotOpened),
    );
    expect(
      () => admission.admit(
        const GenerationResourceRequest(
          kind: 'longTaskProgress',
          writesProgressToOutboxOrCandidateTable: true,
          inventsPendingEnum: true,
        ),
      ),
      code(pendingEnumNotInvented),
    );
    expect(
      () => admission.admit(const GenerationResourceRequest(kind: 'unknown')),
      code(generationResourceKindUnknown),
    );
  });

  test('I-040, I-033, I-024, Increment 2.50 packMode, I-004 attach, and I-013 job archival stay closed', () {
    final admission = GenerationResourceAdmission();
    expect(admission.i040ProviderRequalified, isFalse);
    expect(admission.i040GeneratedOutputRequalified, isFalse);
    expect(admission.i033Requalified, isFalse);
    expect(admission.i024ExportRequalified, isFalse);
    expect(admission.i013PackModeRequalified, isFalse);
    expect(admission.i013JobArchivalInvented, isFalse);
    expect(admission.i004AttachInvented, isFalse);
    expect(admission.pendingEnumInvented, isFalse);
    expect(admission.generationRuntimeOpened, isFalse);
    expect(admission.productionWeightsDownloaded, isFalse);
    expect(admission.saveAsCopyRequalified, isFalse);
    expect(admission.adr0098Requalified, isFalse);
    expect(admission.flutterWidgetTreeInvented, isFalse);
    expect(admission.storagePortInvented, isFalse);
    expect(admission.restoreInvented, isFalse);
    expect(admission.userVersion, 9);
    expect(admission.inversePatchKind, 'restoreSnapshot');
    expect(admission.documentWrites, 0);
  });
}
