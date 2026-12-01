import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_qa_loop/studio_qa_loop.dart';
import 'package:test/test.dart';

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

QaTimelineSnapshot fixture() => const QaTimelineSnapshot(
  clips: [
    QaClip(id: 'a', startUs: 0, durationUs: 1000000),
    QaClip(id: 'b', startUs: 1500000, durationUs: 1000000, blackFrame: true),
    QaClip(id: 'c', startUs: 2500000, durationUs: 1000000, mediaMissing: true),
  ],
  captions: [
    QaCaption(
      id: 'cap-lock',
      startUs: 0,
      durationUs: 200000,
      text: 'locked short',
      locked: true,
    ),
    QaCaption(
      id: 'cap-open',
      startUs: 100000,
      durationUs: 2000000,
      text: 'overlap and margin',
      safeMarginOk: false,
    ),
  ],
  audio: [QaAudioBus(id: 'bus', truePeakDbtpMilli: 200)],
);

void main() {
  test('honesty flags stay false and auto-pass is forbidden', () {
    final qa = QaCheckCoordinator(snapshot: fixture());
    expect(qa.i035Claimed, isFalse);
    expect(qa.v020Passed, isFalse);
    expect(qa.autoPassEnabled, isFalse);
    expect(qa.lowConfidenceAutoPassed, isFalse);
    expect(qa.lockedCaptionsRewritten, 0);
    expect(qa.passedShotsPaidRegenerated, 0);
    expect(qa.autoPass, code(qaAutoPassForbidden));
  });

  test('deterministic checks emit issues and explicit proposals', () {
    final qa = QaCheckCoordinator(snapshot: fixture());
    final report = qa.evaluate();
    expect(report.issues.map((i) => i.kind), containsAll([
      QaIssueKind.blackFrame,
      QaIssueKind.gap,
      QaIssueKind.missingMedia,
      QaIssueKind.captionOverlap,
      QaIssueKind.captionSafeMargin,
      QaIssueKind.captionDuration,
      QaIssueKind.loudnessCeiling,
    ]));
    expect(report.proposals, isNotEmpty);
    expect(report.proposals.every((p) => p.id.startsWith('fix-')), isTrue);
  });

  test('locked captions cannot be rewritten even when the user accepts', () {
    final qa = QaCheckCoordinator(snapshot: fixture());
    final report = qa.evaluate();
    final locked = report.proposals.firstWhere(
      (p) => p.subjectId == 'cap-lock' && p.mutatesLockedCaption,
    );
    expect(
      () => qa.acceptProposal(locked.id, userAccepted: true),
      code(qaLockedCaptionProtected),
    );
    expect(qa.snapshot.captions.singleWhere((c) => c.id == 'cap-lock').durationUs, 200000);
  });

  test('ungated accept is refused; explicit accept is undoable', () {
    final qa = QaCheckCoordinator(snapshot: fixture());
    final report = qa.evaluate();
    final loudness = report.proposals.firstWhere(
      (p) => p.kind == QaIssueKind.loudnessCeiling,
    );
    expect(
      () => qa.acceptProposal(loudness.id, userAccepted: false),
      code(qaUngatedAutoAcceptForbidden),
    );
    qa.acceptProposal(loudness.id, userAccepted: true);
    expect(qa.snapshot.audio.single.truePeakDbtpMilli, -1000);
    expect(qa.audit.last.action, 'accepted');
    expect(qa.audit.last.before, isNot(equals(qa.audit.last.after)));
    qa.undo();
    expect(qa.snapshot.audio.single.truePeakDbtpMilli, 200);
    qa.redo();
    expect(qa.snapshot.audio.single.truePeakDbtpMilli, -1000);
  });

  test('a gap proposal shifts later clips; missing media is not auto-attached', () {
    final qa = QaCheckCoordinator(snapshot: fixture());
    final report = qa.evaluate();
    final gap = report.proposals.firstWhere((p) => p.kind == QaIssueKind.gap);
    qa.acceptProposal(gap.id, userAccepted: true);
    expect(
      qa.snapshot.clips.firstWhere((c) => c.id == 'b').startUs,
      1000000,
    );
    final missing = qa.evaluate().proposals.firstWhere(
      (p) => p.kind == QaIssueKind.missingMedia,
    );
    qa.acceptProposal(missing.id, userAccepted: true);
    expect(
      qa.snapshot.clips.firstWhere((c) => c.id == 'c').mediaMissing,
      isTrue,
    );
  });

  test('erase session guards locked tiles, review, and auto-accept', () {
    final erase = EraseSessionEngine();
    expect(erase.i045Claimed, isFalse);
    expect(erase.i043Claimed, isFalse);
    expect(erase.proposeSmartMaskInvoked, isFalse);
    expect(erase.autoPassEnabled, isFalse);
    erase.lockTiles(['tile-locked']);
    expect(
      () => erase.propose(kind: EraseRegionKind.brush, tileIds: ['tile-locked']),
      code(eraseLockedRegionProtected),
    );
    final proposal = erase.propose(
      kind: EraseRegionKind.smartMask,
      tileIds: ['tile-free'],
      id: 'smart-1',
    );
    expect(proposal.kind, EraseRegionKind.smartMask);
    expect(erase.proposeSmartMaskInvoked, isFalse);
    expect(erase.autoAccept, code(eraseUngatedAutoAcceptForbidden));
    expect(
      () => erase.accept(userAccepted: true),
      code(eraseReviewRequired),
    );
    erase.reviewSideBySide();
    expect(
      () => erase.accept(userAccepted: false),
      code(eraseUngatedAutoAcceptForbidden),
    );
    erase.accept(userAccepted: true);
    expect(erase.committed, isTrue);
    expect(erase.transactionCount, 1);
    expect(erase.lockedPixelsUntouched, isTrue);
    erase.undo();
    expect(erase.committed, isFalse);
    erase.redo();
    expect(erase.acceptedProposalId, 'smart-1');
  });
}
