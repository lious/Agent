import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_quality/studio_quality.dart';
import 'package:test/test.dart';

/// Increment 3.81 official I-035 DEV QAService / RepairPlanner /
/// ReviewSession slice. This is not a real QA model runtime, not a
/// pixel 审片 UI, and not V-020 qualification. Gate V-020=qa stays
/// unmet. Precision/recall is not claimed. Paid generation is not
/// started. The frozen V-020 suite is not rewritten.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test('evaluate keeps human labels and model scores separate; unknown and uncalibrated hard items need a human and do not auto-pass', () {
    final service = QaService();
    final evaluation = service.evaluate(
      profilePin: 'qa-profile-dev',
      subjects: [
        QaSubject(
          id: 'shot-good',
          dimension: QaDimension.story,
          humanLabel: QaStatus.pass,
          modelScore: 0.91,
          calibrationHash: 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
          evidenceRefs: const ['ev-story-1'],
          alreadyPassed: true,
        ),
        QaSubject(
          id: 'shot-unknown',
          dimension: QaDimension.emotion,
          severity: QaSeverity.hard,
          modelScore: 0.95,
        ),
      ],
    );
    expect(evaluation.humanLabels['shot-good'], QaStatus.pass);
    expect(evaluation.modelScores['shot-good'], 0.91);
    expect(
      evaluation.findings
          .singleWhere((f) => f.subjectId == 'shot-unknown')
          .status,
      QaStatus.unknown,
    );
    expect(evaluation.needsHumanIds, contains('shot-unknown'));
    expect(evaluation.unknownAutoPassed, isFalse);
    expect(evaluation.lowConfidenceAutoPassed, isFalse);
    expect(evaluation.precisionRecallClaimed, isFalse);
    expect(evaluation.v020Passed, isFalse);
    expect(evaluation.paidGenerationStarted, isFalse);
    expect(evaluation.submitted, isFalse);
    expect(evaluation.documentWrites, 0);
  });

  test('already-passed shots are not paid-regenerated; locked captions are not rewritten; a lock intersection needs review', () {
    final service = QaService();
    final planner = RepairPlanner();
    final evaluation = service.evaluate(
      profilePin: 'qa-profile-dev',
      subjects: [
        QaSubject(
          id: 'shot-pass',
          dimension: QaDimension.identity,
          humanLabel: QaStatus.pass,
          alreadyPassed: true,
          evidenceRefs: const ['ev-id-1'],
        ),
        QaSubject(
          id: 'shot-fail',
          dimension: QaDimension.caption,
          humanLabel: QaStatus.fail,
          lockedFields: const ['caption'],
          severity: QaSeverity.hard,
          evidenceRefs: const ['cue-1'],
        ),
      ],
    );
    final plan = planner.propose(
      RepairRequest(
        findings: evaluation.findings,
        lockedWriteSet: const ['caption', 'shot-fail'],
        alreadyPassedShotIds: const ['shot-pass'],
        remainingBudgetMicros: 0,
      ),
    );
    expect(plan.passedShotsPaidRegenerated, 0);
    expect(plan.passedShotsRegenerated, 0);
    expect(plan.preserveIds, contains('shot-pass'));
    expect(plan.targetNodeIds, isNot(contains('shot-pass')));
    expect(plan.lockedCaptionsRewritten, 0);
    expect(plan.lockedCaptionRewritten, isFalse);
    expect(plan.lockedSegmentCoverage, 0);
    expect(plan.needsReview, isTrue);
    expect(plan.submitted, isFalse);
    expect(plan.paidGenerationStarted, isFalse);
    expect(plan.documentWrites, 0);
  });

  test('unapproved paid repair and a third repair round are refused; an automatic budget is not a blank check', () {
    final planner = RepairPlanner();
    final failed = [
      QaFinding(
        id: 'finding-fail',
        subjectId: 'shot-fail',
        dimension: QaDimension.story,
        mode: QaMode.human,
        status: QaStatus.fail,
        severity: QaSeverity.hard,
        evidenceRefs: const ['ev-1'],
      ),
    ];
    expect(
      () => planner.propose(
        RepairRequest(
          findings: failed,
          remainingBudgetMicros: 1000,
          approvedPaidQuote: false,
        ),
      ),
      code('APPROVAL_REQUIRED'),
    );
    expect(
      () => planner.propose(RepairRequest(findings: failed, repairRound: 3)),
      code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('unclear model-only findings escalate to a human and cannot loop on self-score', () {
    final planner = RepairPlanner();
    final findings = [
      QaFinding(
        id: 'finding-model',
        subjectId: 'shot-model',
        dimension: QaDimension.story,
        mode: QaMode.model,
        status: QaStatus.fail,
        severity: QaSeverity.hard,
      ),
    ];
    final first = planner.propose(RepairRequest(findings: findings));
    expect(first.needsReview, isTrue);
    expect(
      () => planner.propose(RepairRequest(findings: findings)),
      code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('review session requires a human for hard unknown, refuses low-confidence auto-pass, and recheck or rollback does not write or pay', () {
    final service = QaService();
    final planner = RepairPlanner();
    final subjects = [
      QaSubject(
        id: 'shot-unknown',
        dimension: QaDimension.emotion,
        severity: QaSeverity.hard,
        modelScore: 0.95,
      ),
    ];
    final evaluation = service.evaluate(
      profilePin: 'qa-profile-dev',
      subjects: subjects,
    );
    final plan = planner.propose(
      RepairRequest(findings: evaluation.findings, remainingBudgetMicros: 0),
    );
    final review = ReviewSession(evaluation: evaluation, plan: plan);
    review.confirmHardUnknown('shot-unknown');
    expect(review.dispositions['shot-unknown'], ReviewDisposition.confirmed);
    review.blockHardUnknown('shot-unknown');
    expect(review.dispositions['shot-unknown'], ReviewDisposition.blocked);
    expect(review.autoPassLowConfidence, code('UNSUPPORTED_EDIT_TECHNIQUE'));
    expect(review.previewDeterministic, code('UNSUPPORTED_EDIT_TECHNIQUE'));
    expect(
      () => review.acceptContentChange(userAccepted: false),
      code('APPROVAL_REQUIRED'),
    );
    review.acceptContentChange(userAccepted: true);
    final again = review.recheck(service, subjects);
    expect(again.v020Passed, isFalse);
    expect(again.documentWrites, 0);
    review.rollback();
    expect(review.previewStaged, isFalse);
    expect(review.rolledBack, isTrue);
    expect(review.passedShotsPaidRegenerated, 0);
    expect(review.lockedCaptionsRewritten, 0);
    expect(review.lowConfidenceAutoPassed, isFalse);
    expect(review.paidGenerationStarted, isFalse);
    expect(review.submitted, isFalse);
    expect(review.v020Passed, isFalse);
    expect(review.documentWrites, 0);
  });

  test('a no-cost unlocked deterministic preview may be staged and does not submit', () {
    final service = QaService();
    final planner = RepairPlanner();
    final evaluation = service.evaluate(
      profilePin: 'qa-profile-dev',
      subjects: [
        QaSubject(
          id: 'shot-fail',
          dimension: QaDimension.story,
          humanLabel: QaStatus.fail,
          evidenceRefs: const ['ev-1'],
        ),
      ],
    );
    final plan = planner.propose(
      RepairRequest(findings: evaluation.findings, remainingBudgetMicros: 0),
    );
    expect(plan.requiresApproval, isFalse);
    expect(plan.needsReview, isFalse);
    final review = ReviewSession(evaluation: evaluation, plan: plan);
    review.previewDeterministic();
    expect(review.previewStaged, isTrue);
    expect(review.submitted, isFalse);
    expect(review.paidGenerationStarted, isFalse);
    expect(review.documentWrites, 0);
  });
}
