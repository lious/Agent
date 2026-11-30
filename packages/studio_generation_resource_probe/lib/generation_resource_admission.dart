import 'package:studio_contracts/studio_contracts.dart';

const generationResourceKinds = {
  'longTaskProgress',
  'plannedShot',
  'archiveDescription',
  'export',
  'projectSave',
  'attachArtifacts',
};

const generationMustNotMintRevision = 'GENERATION_MUST_NOT_MINT_REVISION';
const weightsRecopyForbidden = 'WEIGHTS_RECOPY_FORBIDDEN';
const candidateNotReadyAsset = 'CANDIDATE_NOT_READY_ASSET';
const resumeTokenForbidden = 'RESUME_TOKEN_FORBIDDEN';
const pendingMedia = 'PENDING_MEDIA';
const unfinishedShotsUndisclosed = 'UNFINISHED_SHOTS_UNDISCLOSED';
const attachNotOpened = 'ATTACH_NOT_OPENED';
const pendingEnumNotInvented = 'PENDING_ENUM_NOT_INVENTED';
const generationResourceKindUnknown = 'GENERATION_RESOURCE_KIND_UNKNOWN';

final class GenerationResourceRequest {
  const GenerationResourceRequest({
    required this.kind,
    this.writesProgressToOutboxOrCandidateTable = false,
    this.mintsProjectRevision = false,
    this.recopiesWeights = false,
    this.forgesReadyAsset = false,
    this.inventsPendingEnum = false,
    this.plannedShotIsShotPlusGap = false,
    this.recordsLogicalIdAndStateAtFreeze = false,
    this.containsResumeToken = false,
    this.exportUnreadiedSources = false,
    this.claimsCompleteExport = false,
    this.disclosesUnfinishedShots = false,
  });

  /// `longTaskProgress`, `plannedShot`, `archiveDescription`,
  /// `export`, `projectSave`, or `attachArtifacts`.
  final String kind;
  final bool writesProgressToOutboxOrCandidateTable;
  final bool mintsProjectRevision;
  final bool recopiesWeights;
  final bool forgesReadyAsset;
  final bool inventsPendingEnum;
  final bool plannedShotIsShotPlusGap;
  final bool recordsLogicalIdAndStateAtFreeze;
  final bool containsResumeToken;
  final bool exportUnreadiedSources;
  final bool claimsCompleteExport;
  final bool disclosesUnfinishedShots;
}

final class GenerationResourceReceipt {
  const GenerationResourceReceipt({
    required this.admitted,
    required this.progressInOutboxOrCandidateTable,
    required this.plannedShotIsShotPlusGap,
    required this.unfinishedShotsDisclosed,
    required this.documentWrites,
  });

  final bool admitted;
  final bool progressInOutboxOrCandidateTable;
  final bool plannedShotIsShotPlusGap;
  final bool unfinishedShotsDisclosed;
  final int documentWrites;
}

/// DEV-PURE I-012 / s5b admission: in-generation resources write
/// progress in the workspace outbox or candidate table and must
/// not mint a project revision, recopy weights, or forge a ready
/// Asset. Planned shots may be Shot+Gap. Unfinished tasks record
/// only logicalId and stateAtFreeze. Export of unreadied sources
/// is PENDING_MEDIA. Project save is allowed and must disclose
/// unfinished shots.
///
/// This is not a re-qualification of I-040 VideoGenerationProvider
/// or GeneratedOutputAdmission, I-033 billing outbox, I-024
/// ExportService, Increment 2.50 packMode, or the s5c PENDING_MEDIA
/// complete-archive sentence. I-004 attach and I-013 job archival
/// stay unopened. A generation runtime, production weights, a
/// pending enum, a Flutter widget tree, and a StoragePort runtime
/// are not invented.
final class GenerationResourceAdmission {
  bool i040ProviderRequalified = false;
  bool i040GeneratedOutputRequalified = false;
  bool i033Requalified = false;
  bool i024ExportRequalified = false;
  bool i013PackModeRequalified = false;
  bool i013JobArchivalInvented = false;
  bool i004AttachInvented = false;
  bool pendingEnumInvented = false;
  bool generationRuntimeOpened = false;
  bool productionWeightsDownloaded = false;
  bool saveAsCopyRequalified = false;
  bool saveAsNamedVersionRequalified = false;
  bool explicitSaveRequalified = false;
  bool checkpointIdentityRequalified = false;
  bool adr0098Requalified = false;
  bool flutterWidgetTreeInvented = false;
  bool storagePortInvented = false;
  bool restoreInvented = false;
  String get inversePatchKind => 'restoreSnapshot';
  int get userVersion => 9;
  int get documentWrites => 0;

  GenerationResourceReceipt admit(GenerationResourceRequest request) {
    if (!generationResourceKinds.contains(request.kind)) {
      throw const StudioException(generationResourceKindUnknown, 'generation');
    }
    if (request.inventsPendingEnum) {
      throw const StudioException(pendingEnumNotInvented, 'generation');
    }
    if (request.kind == 'attachArtifacts') {
      throw const StudioException(attachNotOpened, 'generation');
    }
    if (request.kind == 'longTaskProgress') {
      if (request.mintsProjectRevision) {
        throw const StudioException(
          generationMustNotMintRevision,
          'generation',
        );
      }
      if (request.recopiesWeights) {
        throw const StudioException(weightsRecopyForbidden, 'generation');
      }
      if (request.forgesReadyAsset) {
        throw const StudioException(candidateNotReadyAsset, 'generation');
      }
      if (!request.writesProgressToOutboxOrCandidateTable) {
        throw const StudioException(
          generationMustNotMintRevision,
          'generation',
        );
      }
      return const GenerationResourceReceipt(
        admitted: true,
        progressInOutboxOrCandidateTable: true,
        plannedShotIsShotPlusGap: false,
        unfinishedShotsDisclosed: false,
        documentWrites: 0,
      );
    }
    if (request.kind == 'plannedShot') {
      if (!request.plannedShotIsShotPlusGap || request.forgesReadyAsset) {
        throw const StudioException(candidateNotReadyAsset, 'generation');
      }
      return const GenerationResourceReceipt(
        admitted: true,
        progressInOutboxOrCandidateTable: false,
        plannedShotIsShotPlusGap: true,
        unfinishedShotsDisclosed: false,
        documentWrites: 0,
      );
    }
    if (request.kind == 'archiveDescription') {
      if (request.containsResumeToken) {
        throw const StudioException(resumeTokenForbidden, 'generation');
      }
      if (!request.recordsLogicalIdAndStateAtFreeze) {
        throw const StudioException(resumeTokenForbidden, 'generation');
      }
      return const GenerationResourceReceipt(
        admitted: true,
        progressInOutboxOrCandidateTable: false,
        plannedShotIsShotPlusGap: false,
        unfinishedShotsDisclosed: false,
        documentWrites: 0,
      );
    }
    if (request.kind == 'export') {
      if (request.exportUnreadiedSources || request.claimsCompleteExport) {
        throw const StudioException(pendingMedia, 'generation');
      }
      return const GenerationResourceReceipt(
        admitted: true,
        progressInOutboxOrCandidateTable: false,
        plannedShotIsShotPlusGap: false,
        unfinishedShotsDisclosed: false,
        documentWrites: 0,
      );
    }
    // projectSave
    if (!request.disclosesUnfinishedShots) {
      throw const StudioException(unfinishedShotsUndisclosed, 'generation');
    }
    return const GenerationResourceReceipt(
      admitted: true,
      progressInOutboxOrCandidateTable: false,
      plannedShotIsShotPlusGap: false,
      unfinishedShotsDisclosed: true,
      documentWrites: 0,
    );
  }
}
