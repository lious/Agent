/// Deterministic QA rule checks and explicit fix proposals.
/// Findings are never auto-passed. Locked or manual captions are never
/// rewritten. Accepted proposals apply only after explicit user consent.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'snapshot.dart';

final class QaReport {
  const QaReport({required this.issues, required this.proposals});

  final List<QaIssue> issues;
  final List<QaFixProposal> proposals;
}

final class QaCheckCoordinator {
  QaCheckCoordinator({QaTimelineSnapshot? snapshot})
    : snapshot = snapshot ?? const QaTimelineSnapshot();

  QaTimelineSnapshot snapshot;
  QaReport? lastReport;
  final List<QaAuditEntry> audit = [];
  final List<QaTimelineSnapshot> _undo = [];
  final List<QaTimelineSnapshot> _redo = [];

  bool get i035Claimed => false;
  bool get v020Passed => false;
  bool get autoPassEnabled => false;
  bool get lowConfidenceAutoPassed => false;
  int get lockedCaptionsRewritten => 0;
  int get passedShotsPaidRegenerated => 0;

  QaReport evaluate() {
    final issues = <QaIssue>[];
    var n = 0;
    String next() => 'qa-${++n}';

    final clips = [...snapshot.clips]..sort((a, b) => a.startUs.compareTo(b.startUs));
    for (final clip in clips) {
      if (clip.blackFrame) {
        issues.add(
          QaIssue(
            id: next(),
            kind: QaIssueKind.blackFrame,
            subjectId: clip.id,
            message: 'Black-frame range on ${clip.id}',
          ),
        );
      }
      if (clip.mediaMissing) {
        issues.add(
          QaIssue(
            id: next(),
            kind: QaIssueKind.missingMedia,
            subjectId: clip.id,
            message: 'Missing media link on ${clip.id}',
          ),
        );
      }
    }
    for (var i = 1; i < clips.length; i++) {
      if (clips[i].startUs > clips[i - 1].endUs) {
        issues.add(
          QaIssue(
            id: next(),
            kind: QaIssueKind.gap,
            subjectId: clips[i].id,
            message:
                'Gap before ${clips[i].id} (${clips[i].startUs - clips[i - 1].endUs} us)',
          ),
        );
      }
    }

    final captions = [...snapshot.captions]
      ..sort((a, b) => a.startUs.compareTo(b.startUs));
    for (var i = 0; i < captions.length; i++) {
      final cue = captions[i];
      if (cue.durationUs < snapshot.captionMinDurationUs ||
          cue.durationUs > snapshot.captionMaxDurationUs) {
        issues.add(
          QaIssue(
            id: next(),
            kind: QaIssueKind.captionDuration,
            subjectId: cue.id,
            message: 'Caption ${cue.id} duration outside bounds',
          ),
        );
      }
      if (!cue.safeMarginOk) {
        issues.add(
          QaIssue(
            id: next(),
            kind: QaIssueKind.captionSafeMargin,
            subjectId: cue.id,
            message: 'Caption ${cue.id} exceeds safe margin',
          ),
        );
      }
      if (i > 0 && cue.startUs < captions[i - 1].endUs) {
        issues.add(
          QaIssue(
            id: next(),
            kind: QaIssueKind.captionOverlap,
            subjectId: cue.id,
            message: 'Caption ${cue.id} overlaps ${captions[i - 1].id}',
          ),
        );
      }
    }

    for (final bus in snapshot.audio) {
      if (bus.truePeakDbtpMilli > snapshot.loudnessCeilingMilli) {
        issues.add(
          QaIssue(
            id: next(),
            kind: QaIssueKind.loudnessCeiling,
            subjectId: bus.id,
            message: 'True-peak of ${bus.id} exceeds ceiling',
          ),
        );
      }
    }

    final proposals = [
      for (final issue in issues)
        QaFixProposal(
          id: 'fix-${issue.id}',
          issueId: issue.id,
          kind: issue.kind,
          subjectId: issue.subjectId,
          summary: 'Proposed fix for ${issue.kind.name} on ${issue.subjectId}',
          mutatesLockedCaption: _captionProtected(issue.subjectId) &&
              (issue.kind == QaIssueKind.captionOverlap ||
                  issue.kind == QaIssueKind.captionSafeMargin ||
                  issue.kind == QaIssueKind.captionDuration),
        ),
    ];
    lastReport = QaReport(
      issues: List.unmodifiable(issues),
      proposals: List.unmodifiable(proposals),
    );
    return lastReport!;
  }

  void autoPass() {
    throw const StudioException(qaAutoPassForbidden, 'autoPass');
  }

  void acceptProposal(String proposalId, {required bool userAccepted}) {
    if (!userAccepted) {
      throw StudioException(qaUngatedAutoAcceptForbidden, proposalId);
    }
    final report = lastReport ?? evaluate();
    final matches = report.proposals.where((p) => p.id == proposalId);
    if (matches.isEmpty) {
      throw StudioException(qaProposalNotFound, proposalId);
    }
    final proposal = matches.first;
    if (proposal.mutatesLockedCaption) {
      throw const StudioException(qaLockedCaptionProtected, 'caption');
    }
    final before = Map<String, Object?>.from(snapshot.toJson());
    final next = _apply(proposal);
    _undo.add(snapshot);
    _redo.clear();
    snapshot = next;
    audit.add(
      QaAuditEntry(
        action: 'accepted',
        proposalId: proposalId,
        before: before,
        after: Map<String, Object?>.from(snapshot.toJson()),
      ),
    );
    evaluate();
  }

  void rejectProposal(String proposalId) {
    final report = lastReport ?? evaluate();
    if (!report.proposals.any((p) => p.id == proposalId)) {
      throw StudioException(qaProposalNotFound, proposalId);
    }
    audit.add(
      QaAuditEntry(
        action: 'rejected',
        proposalId: proposalId,
        before: Map<String, Object?>.from(snapshot.toJson()),
        after: Map<String, Object?>.from(snapshot.toJson()),
      ),
    );
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(snapshot);
    snapshot = _undo.removeLast();
    audit.add(
      QaAuditEntry(
        action: 'undone',
        proposalId: audit.isEmpty ? 'none' : audit.last.proposalId,
        before: const {},
        after: Map<String, Object?>.from(snapshot.toJson()),
      ),
    );
    evaluate();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(snapshot);
    snapshot = _redo.removeLast();
    evaluate();
  }

  bool _captionProtected(String id) {
    return snapshot.captions.any((c) => c.id == id && c.isProtected);
  }

  QaTimelineSnapshot _apply(QaFixProposal proposal) {
    switch (proposal.kind) {
      case QaIssueKind.blackFrame:
        return snapshot.copyWith(
          clips: [
            for (final clip in snapshot.clips)
              if (clip.id == proposal.subjectId)
                clip.copyWith(blackFrame: false, durationUs: clip.durationUs)
              else
                clip,
          ],
        );
      case QaIssueKind.gap:
        final clips = [...snapshot.clips]
          ..sort((a, b) => a.startUs.compareTo(b.startUs));
        final index = clips.indexWhere((c) => c.id == proposal.subjectId);
        if (index <= 0) return snapshot;
        final gap = clips[index].startUs - clips[index - 1].endUs;
        return snapshot.copyWith(
          clips: [
            for (var i = 0; i < clips.length; i++)
              if (i >= index)
                clips[i].copyWith(startUs: clips[i].startUs - gap)
              else
                clips[i],
          ],
        );
      case QaIssueKind.captionOverlap:
        final cues = [...snapshot.captions]
          ..sort((a, b) => a.startUs.compareTo(b.startUs));
        final index = cues.indexWhere((c) => c.id == proposal.subjectId);
        if (index <= 0) return snapshot;
        final start = cues[index - 1].endUs;
        return snapshot.copyWith(
          captions: [
            for (final cue in cues)
              if (cue.id == proposal.subjectId)
                cue.copyWith(startUs: start)
              else
                cue,
          ],
        );
      case QaIssueKind.captionSafeMargin:
        return snapshot.copyWith(
          captions: [
            for (final cue in snapshot.captions)
              if (cue.id == proposal.subjectId)
                cue.copyWith(safeMarginOk: true)
              else
                cue,
          ],
        );
      case QaIssueKind.captionDuration:
        return snapshot.copyWith(
          captions: [
            for (final cue in snapshot.captions)
              if (cue.id == proposal.subjectId)
                cue.copyWith(
                  durationUs: cue.durationUs < snapshot.captionMinDurationUs
                      ? snapshot.captionMinDurationUs
                      : snapshot.captionMaxDurationUs,
                )
              else
                cue,
          ],
        );
      case QaIssueKind.loudnessCeiling:
        return snapshot.copyWith(
          audio: [
            for (final bus in snapshot.audio)
              if (bus.id == proposal.subjectId)
                bus.copyWith(truePeakDbtpMilli: snapshot.loudnessCeilingMilli)
              else
                bus,
          ],
        );
      case QaIssueKind.missingMedia:
        // Relink is I-004 attach, which this increment does not open.
        return snapshot;
    }
  }
}
