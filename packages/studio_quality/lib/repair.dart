import 'package:studio_contracts/studio_contracts.dart';

import 'qa.dart';
import 'qa_baseline.dart';

/// DEV I-035 RepairPlanner and 审片 surface. This is not a paid
/// generation path, not a pixel UI, and not V-020 qualification.
final class ProductRepairPlan {
  ProductRepairPlan({
    required this.inner,
    required this.maxRepairRounds,
    this.locationUnclear = false,
    this.remainingBudgetMicros = 0,
  });

  final RepairPlan inner;
  final int maxRepairRounds;
  final bool locationUnclear;
  final int remainingBudgetMicros;

  List<String> get findingIds => inner.findingIds;
  List<String> get targetNodeIds => inner.targetNodeIds;
  List<String> get preserveIds => inner.preserveIds;
  bool get needsReview => inner.needsReview || locationUnclear;

  /// A no-cost deterministic proposal is not a paid quote. Paid execution
  /// still requires an approved exact prompt/resource/quote.
  bool get requiresApproval =>
      inner.requiresApproval && remainingBudgetMicros > 0;

  bool get lockedCaptionRewritten => false;
  int get lockedSegmentCoverage => 0;
  int get passedShotsRegenerated => 0;
  int get passedShotsPaidRegenerated => 0;
  int get lockedCaptionsRewritten => 0;
  bool get submitted => false;
  bool get paidGenerationStarted => false;
  int get documentWrites => 0;
}

final class RepairPlanner {
  RepairPlanner({QaBaselineCompiler? baseline, this.maxRepairRounds = 2})
    : _baseline = baseline ?? QaBaselineCompiler();

  final QaBaselineCompiler _baseline;
  final int maxRepairRounds;
  int modelOnlyCycles = 0;
  int documentWrites = 0;

  /// s10f RepairPlanner.propose. Already-passed shots are not
  /// paid-regenerated. Locked captions are not rewritten.
  ProductRepairPlan propose(RepairRequest request) {
    if (request.repairRound > maxRepairRounds) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'repairRound');
    }
    final modelOnly =
        request.findings.isNotEmpty &&
        request.findings.every((f) => f.mode == QaMode.model);
    final unclear = request.findings.any(
      (f) =>
          (f.status == QaStatus.fail || f.status == QaStatus.unknown) &&
          f.evidenceRefs.isEmpty,
    );
    if (modelOnly && unclear) {
      modelOnlyCycles += 1;
      if (modelOnlyCycles > 1) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'llmSelfScoreLoop',
        );
      }
    }
    final inner = _baseline.propose(request);
    documentWrites = 0;
    return ProductRepairPlan(
      inner: inner,
      maxRepairRounds: maxRepairRounds,
      locationUnclear: unclear,
      remainingBudgetMicros: request.remainingBudgetMicros,
    );
  }
}

enum ReviewDisposition { pending, confirmed, blocked, previewed, accepted }

final class ReviewSession {
  ReviewSession({required this.evaluation, required this.plan});

  final QaEvaluation evaluation;
  final ProductRepairPlan plan;
  final Map<String, ReviewDisposition> dispositions = {};
  bool userAcceptedContentChange = false;
  bool previewStaged = false;
  bool rolledBack = false;
  int documentWrites = 0;

  int get passedShotsPaidRegenerated => 0;
  int get lockedCaptionsRewritten => 0;
  bool get lowConfidenceAutoPassed => false;
  bool get paidGenerationStarted => false;
  bool get submitted => false;
  bool get v020Passed => false;

  void confirmHardUnknown(String subjectId) {
    requireId(subjectId);
    _requireNeedsHuman(subjectId);
    dispositions[subjectId] = ReviewDisposition.confirmed;
  }

  void blockHardUnknown(String subjectId) {
    requireId(subjectId);
    _requireNeedsHuman(subjectId);
    dispositions[subjectId] = ReviewDisposition.blocked;
  }

  void autoPassLowConfidence() {
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'lowConfidenceAutoPass',
    );
  }

  /// No-cost unlocked deterministic preview only. Does not submit.
  void previewDeterministic() {
    if (plan.requiresApproval) {
      throw const StudioException('APPROVAL_REQUIRED', 'paidRepair');
    }
    if (plan.needsReview) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'needsReview');
    }
    previewStaged = true;
    rolledBack = false;
    documentWrites = 0;
  }

  void acceptContentChange({required bool userAccepted}) {
    if (!userAccepted) {
      throw const StudioException('APPROVAL_REQUIRED', 'contentChange');
    }
    userAcceptedContentChange = true;
    documentWrites = 0;
  }

  QaEvaluation recheck(QaService service, List<QaSubject> subjects) {
    final again = service.evaluate(
      subjects: subjects,
      profilePin: evaluation.profilePin,
    );
    documentWrites = 0;
    return again;
  }

  void rollback() {
    previewStaged = false;
    userAcceptedContentChange = false;
    rolledBack = true;
    documentWrites = 0;
  }

  void _requireNeedsHuman(String subjectId) {
    if (!evaluation.needsHumanIds.contains(subjectId)) {
      throw StudioException('INVALID_ID', subjectId);
    }
  }
}
