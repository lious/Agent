/// Increment 4.89 QA and erase-session workbench.
/// This library does not import dart:io. It is a code-layer preview,
/// not an I-035 or I-045 qualification, and it never auto-passes or
/// auto-accepts results.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_qa_loop/studio_qa_loop.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class EditorQaLoopController extends ChangeNotifier {
  EditorQaLoopController({QaTimelineSnapshot? snapshot})
    : coordinator = QaCheckCoordinator(snapshot: snapshot ?? _demoSnapshot());

  final QaCheckCoordinator coordinator;

  bool get i035Claimed => coordinator.i035Claimed;
  bool get autoPassEnabled => coordinator.autoPassEnabled;

  Object? lastError;

  QaReport evaluate() {
    lastError = null;
    final report = coordinator.evaluate();
    notifyListeners();
    return report;
  }

  void accept(String proposalId) {
    lastError = null;
    try {
      coordinator.acceptProposal(proposalId, userAccepted: true);
    } catch (error) {
      lastError = error;
    }
    notifyListeners();
  }

  void reject(String proposalId) {
    lastError = null;
    try {
      coordinator.rejectProposal(proposalId);
    } catch (error) {
      lastError = error;
    }
    notifyListeners();
  }

  void undo() {
    lastError = null;
    coordinator.undo();
    notifyListeners();
  }

  static QaTimelineSnapshot _demoSnapshot() => const QaTimelineSnapshot(
    clips: [
      QaClip(id: 'clip-a', startUs: 0, durationUs: 1000000),
      QaClip(
        id: 'clip-b',
        startUs: 1500000,
        durationUs: 1000000,
        blackFrame: true,
      ),
      QaClip(
        id: 'clip-c',
        startUs: 2500000,
        durationUs: 1000000,
        mediaMissing: true,
      ),
    ],
    captions: [
      QaCaption(
        id: 'caption-locked',
        startUs: 0,
        durationUs: 200000,
        text: 'Locked caption',
        locked: true,
      ),
      QaCaption(
        id: 'caption-open',
        startUs: 100000,
        durationUs: 9000000,
        text: 'Open caption',
        safeMarginOk: false,
      ),
    ],
    audio: [QaAudioBus(id: 'mix', truePeakDbtpMilli: 500)],
  );
}

final class EditorEraseSessionController extends ChangeNotifier {
  EditorEraseSessionController({EraseSessionEngine? engine})
    : engine = engine ?? EraseSessionEngine();

  final EraseSessionEngine engine;

  bool get i045Claimed => engine.i045Claimed;
  bool get proposeSmartMaskInvoked => engine.proposeSmartMaskInvoked;
  Object? lastError;

  void lockDemoTiles() {
    lastError = null;
    engine.lockTiles(['tile-locked']);
    notifyListeners();
  }

  void propose(EraseRegionKind kind, {required Iterable<String> tileIds}) {
    lastError = null;
    try {
      engine.propose(kind: kind, tileIds: tileIds);
    } catch (error) {
      lastError = error;
    }
    notifyListeners();
  }

  void review() {
    lastError = null;
    try {
      engine.reviewSideBySide();
    } catch (error) {
      lastError = error;
    }
    notifyListeners();
  }

  void accept() {
    lastError = null;
    try {
      engine.accept(userAccepted: true);
    } catch (error) {
      lastError = error;
    }
    notifyListeners();
  }

  void reject() {
    lastError = null;
    try {
      engine.reject();
    } catch (error) {
      lastError = error;
    }
    notifyListeners();
  }

  void undo() {
    lastError = null;
    engine.undo();
    notifyListeners();
  }
}

class QaAndEraseWorkbenchPanel extends StatefulWidget {
  const QaAndEraseWorkbenchPanel({
    super.key,
    required this.qa,
    required this.erase,
  });

  final EditorQaLoopController qa;
  final EditorEraseSessionController erase;

  @override
  State<QaAndEraseWorkbenchPanel> createState() =>
      _QaAndEraseWorkbenchPanelState();
}

class _QaAndEraseWorkbenchPanelState extends State<QaAndEraseWorkbenchPanel> {
  static const Size _touchSize = Size(
    EditingBayTokens.minTouch,
    EditingBayTokens.minTouch,
  );

  ButtonStyle _secondaryButtonStyle() => OutlinedButton.styleFrom(
    minimumSize: _touchSize,
    tapTargetSize: MaterialTapTargetSize.padded,
    foregroundColor: const Color(EditingBayTokens.textPrimary),
    side: const BorderSide(color: Color(EditingBayTokens.hairline)),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
    ),
  );

  ButtonStyle _primaryButtonStyle() => OutlinedButton.styleFrom(
    minimumSize: _touchSize,
    tapTargetSize: MaterialTapTargetSize.padded,
    backgroundColor: const Color(EditingBayTokens.accent),
    foregroundColor: const Color(EditingBayTokens.onAccent),
    side: const BorderSide(color: Color(EditingBayTokens.accent)),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
    ),
  );

  ({String label, Color tone}) _resolveStatusBadge(QaReport? report) {
    if (widget.qa.lastError != null || widget.erase.lastError != null) {
      return (label: 'Refused', tone: const Color(EditingBayTokens.statusError));
    }
    if (widget.erase.engine.committed) {
      return (
        label: 'Erase committed',
        tone: const Color(EditingBayTokens.statusOk),
      );
    }
    if (widget.erase.engine.staged != null) {
      if (widget.erase.engine.reviewedSideBySide) {
        return (
          label: 'Erase reviewed',
          tone: const Color(EditingBayTokens.statusInfo),
        );
      }
      return (
        label: 'Erase staged',
        tone: const Color(EditingBayTokens.statusWarn),
      );
    }
    if (report != null) {
      return (
        label: 'QA · ${report.proposals.length} proposals',
        tone: const Color(EditingBayTokens.statusInfo),
      );
    }
    return (label: 'Idle', tone: const Color(EditingBayTokens.textSecondary));
  }

  Widget _buildSemanticFrame({
    Key? key,
    required Color borderColor,
    required Color surfaceColor,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        key: key,
        color: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }

  Widget _buildSectionCard({
    required String heading,
    required String subtitle,
    required List<Widget> children,
  }) {
    return _buildSemanticFrame(
      borderColor: const Color(EditingBayTokens.hairline),
      surfaceColor: const Color(EditingBayTokens.surface),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              heading,
              style: const TextStyle(
                color: Color(EditingBayTokens.textPrimary),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                color: Color(EditingBayTokens.textSecondary),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildProposalCard(QaFixProposal proposal) {
    final borderColor = proposal.mutatesLockedCaption
        ? const Color(EditingBayTokens.statusWarn)
        : const Color(EditingBayTokens.hairline);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        key: Key('qa-proposal-${proposal.id}'),
        color: const Color(EditingBayTokens.surfaceRaised),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                proposal.summary,
                style: const TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                proposal.mutatesLockedCaption
                    ? 'Locked/manual caption — accept is refused'
                    : proposal.kind.name,
                style: TextStyle(
                  color: proposal.mutatesLockedCaption
                      ? const Color(EditingBayTokens.statusWarn)
                      : const Color(EditingBayTokens.textSecondary),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: Key('qa-accept-${proposal.id}'),
                    style: _secondaryButtonStyle(),
                    onPressed: () => widget.qa.accept(proposal.id),
                    child: const Text('Accept'),
                  ),
                  OutlinedButton(
                    key: Key('qa-reject-${proposal.id}'),
                    style: _secondaryButtonStyle(),
                    onPressed: () => widget.qa.reject(proposal.id),
                    child: const Text('Reject'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.qa, widget.erase]),
      builder: (context, _) {
        final report = widget.qa.coordinator.lastReport;
        final status = _resolveStatusBadge(report);
        final eraseStaged = widget.erase.engine.staged;
        final eraseReviewed = widget.erase.engine.reviewedSideBySide;
        final eraseCommitted = widget.erase.engine.committed;

        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.qaErase,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.qaErase),
            key: const Key('qa-erase-workbench-panel'),
            title: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('QA and erase workbench'),
                Material(
                  key: const Key('qa-erase-status-badge'),
                  color: const Color(EditingBayTokens.surfaceRaised),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    side: BorderSide(color: status.tone),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    child: Text(
                      status.label,
                      style: TextStyle(
                        color: status.tone,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: EditingBayHonestyFrame(
                  child: const ListTile(
                    key: Key('qa-erase-honesty-badge'),
                    title: Text(
                      'code-layer QA & erase wiring / I-035 planned, I-045 partial',
                    ),
                    subtitle: Text(
                      'No auto-pass, no locked-caption rewrite, no ungated accept. I-035 stays planned. I-045 stays partial.',
                    ),
                  ),
                ),
              ),
              if (widget.qa.lastError != null)
                _buildSemanticFrame(
                  borderColor: const Color(EditingBayTokens.statusError),
                  surfaceColor: const Color(EditingBayTokens.surfaceRaised),
                  child: ListTile(
                    key: const Key('qa-error'),
                    title: Text(
                      widget.qa.lastError.toString(),
                      style: const TextStyle(
                        color: Color(EditingBayTokens.statusError),
                      ),
                    ),
                  ),
                ),
              if (widget.erase.lastError != null)
                _buildSemanticFrame(
                  borderColor: const Color(EditingBayTokens.statusError),
                  surfaceColor: const Color(EditingBayTokens.surfaceRaised),
                  child: ListTile(
                    key: const Key('erase-error'),
                    title: Text(
                      widget.erase.lastError.toString(),
                      style: const TextStyle(
                        color: Color(EditingBayTokens.statusError),
                      ),
                    ),
                  ),
                ),
              _buildSectionCard(
                heading: 'QA check loop',
                subtitle: 'Evaluate proposals and apply or undo fixes inline.',
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        key: const Key('qa-evaluate'),
                        style: report == null
                            ? _primaryButtonStyle()
                            : _secondaryButtonStyle(),
                        onPressed: widget.qa.evaluate,
                        child: const Text('Run QA checks'),
                      ),
                      OutlinedButton(
                        key: const Key('qa-undo'),
                        style: _secondaryButtonStyle(),
                        onPressed: widget.qa.coordinator.canUndo
                            ? widget.qa.undo
                            : null,
                        child: const Text('Undo QA fix'),
                      ),
                    ],
                  ),
                  if (report != null)
                    for (final proposal in report.proposals)
                      _buildProposalCard(proposal),
                ],
              ),
              _buildSectionCard(
                heading: 'Erase session',
                subtitle:
                    'Propose a region, review side-by-side, then accept in one undoable transaction.',
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        key: const Key('erase-lock'),
                        style: _secondaryButtonStyle(),
                        onPressed: widget.erase.lockDemoTiles,
                        child: const Text('Lock region'),
                      ),
                      OutlinedButton(
                        key: const Key('erase-propose-brush'),
                        style: _secondaryButtonStyle(),
                        onPressed: () => widget.erase.propose(
                          EraseRegionKind.brush,
                          tileIds: const ['tile-free'],
                        ),
                        child: const Text('Propose brush'),
                      ),
                      OutlinedButton(
                        key: const Key('erase-propose-polygon'),
                        style: _secondaryButtonStyle(),
                        onPressed: () => widget.erase.propose(
                          EraseRegionKind.polygon,
                          tileIds: const ['tile-free'],
                        ),
                        child: const Text('Propose polygon'),
                      ),
                      OutlinedButton(
                        key: const Key('erase-propose-smart'),
                        style: _secondaryButtonStyle(),
                        onPressed: () => widget.erase.propose(
                          EraseRegionKind.smartMask,
                          tileIds: const ['tile-free'],
                        ),
                        child: const Text('Propose smart mask'),
                      ),
                      OutlinedButton(
                        key: const Key('erase-review'),
                        style: eraseStaged != null && !eraseReviewed
                            ? _primaryButtonStyle()
                            : _secondaryButtonStyle(),
                        onPressed: widget.erase.review,
                        child: const Text('Review before/after'),
                      ),
                      OutlinedButton(
                        key: const Key('erase-accept'),
                        style:
                            eraseStaged != null &&
                                eraseReviewed &&
                                !eraseCommitted
                            ? _primaryButtonStyle()
                            : _secondaryButtonStyle(),
                        onPressed: widget.erase.accept,
                        child: const Text('Accept erase'),
                      ),
                      OutlinedButton(
                        key: const Key('erase-reject'),
                        style: _secondaryButtonStyle(),
                        onPressed: widget.erase.reject,
                        child: const Text('Reject erase'),
                      ),
                      OutlinedButton(
                        key: const Key('erase-undo'),
                        style: _secondaryButtonStyle(),
                        onPressed: widget.erase.undo,
                        child: const Text('Undo erase'),
                      ),
                    ],
                  ),
                ],
              ),
              if (eraseStaged != null)
                _buildSemanticFrame(
                  borderColor: eraseReviewed
                      ? const Color(EditingBayTokens.statusInfo)
                      : const Color(EditingBayTokens.statusWarn),
                  surfaceColor: const Color(EditingBayTokens.surfaceRaised),
                  child: ListTile(
                    key: const Key('erase-staged'),
                    title: Text(
                      'Staged ${eraseStaged.kind.name} ${eraseStaged.id}',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                      ),
                    ),
                    subtitle: Text(
                      eraseReviewed
                          ? 'Side-by-side reviewed'
                          : 'Review required before accept',
                      style: TextStyle(
                        color: eraseReviewed
                            ? const Color(EditingBayTokens.statusInfo)
                            : const Color(EditingBayTokens.statusWarn),
                      ),
                    ),
                  ),
                ),
              if (eraseCommitted)
                _buildSemanticFrame(
                  borderColor: const Color(EditingBayTokens.statusOk),
                  surfaceColor: const Color(EditingBayTokens.surfaceRaised),
                  child: const ListTile(
                    key: Key('erase-committed'),
                    title: Text(
                      'Erase committed in one undoable transaction',
                      style: TextStyle(color: Color(EditingBayTokens.statusOk)),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}
