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
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.qa, widget.erase]),
      builder: (context, _) {
        final report = widget.qa.coordinator.lastReport;
        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.qaErase,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.qaErase),
            key: const Key('qa-erase-workbench-panel'),
            title: const Text('QA and erase workbench'),
            children: [
              EditingBayHonestyFrame(
                child: ListTile(
                  key: Key('qa-erase-honesty-badge'),
                  title: Text(
                    'code-layer QA & erase wiring / I-035 planned, I-045 partial',
                  ),
                  subtitle: Text(
                    'No auto-pass, no locked-caption rewrite, no ungated accept. I-035 stays planned. I-045 stays partial.',
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('qa-evaluate'),
                    onPressed: widget.qa.evaluate,
                    child: const Text('Run QA checks'),
                  ),
                  OutlinedButton(
                    key: const Key('qa-undo'),
                    onPressed: widget.qa.coordinator.canUndo
                        ? widget.qa.undo
                        : null,
                    child: const Text('Undo QA fix'),
                  ),
                ],
              ),
              if (widget.qa.lastError != null)
                ListTile(
                  key: const Key('qa-error'),
                  title: Text(widget.qa.lastError.toString()),
                ),
              if (widget.erase.lastError != null)
                ListTile(
                  key: const Key('erase-error'),
                  title: Text(widget.erase.lastError.toString()),
                ),
              if (report != null)
                for (final proposal in report.proposals)
                  ListTile(
                    key: Key('qa-proposal-${proposal.id}'),
                    title: Text(proposal.summary),
                    subtitle: Text(
                      proposal.mutatesLockedCaption
                          ? 'Locked/manual caption — accept is refused'
                          : proposal.kind.name,
                    ),
                    trailing: Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          key: Key('qa-accept-${proposal.id}'),
                          onPressed: () => widget.qa.accept(proposal.id),
                          child: const Text('Accept'),
                        ),
                        OutlinedButton(
                          key: Key('qa-reject-${proposal.id}'),
                          onPressed: () => widget.qa.reject(proposal.id),
                          child: const Text('Reject'),
                        ),
                      ],
                    ),
                  ),
              const ListTile(title: Text('Erase session')),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('erase-lock'),
                    onPressed: widget.erase.lockDemoTiles,
                    child: const Text('Lock region'),
                  ),
                  OutlinedButton(
                    key: const Key('erase-propose-brush'),
                    onPressed: () => widget.erase.propose(
                      EraseRegionKind.brush,
                      tileIds: const ['tile-free'],
                    ),
                    child: const Text('Propose brush'),
                  ),
                  OutlinedButton(
                    key: const Key('erase-propose-polygon'),
                    onPressed: () => widget.erase.propose(
                      EraseRegionKind.polygon,
                      tileIds: const ['tile-free'],
                    ),
                    child: const Text('Propose polygon'),
                  ),
                  OutlinedButton(
                    key: const Key('erase-propose-smart'),
                    onPressed: () => widget.erase.propose(
                      EraseRegionKind.smartMask,
                      tileIds: const ['tile-free'],
                    ),
                    child: const Text('Propose smart mask'),
                  ),
                  OutlinedButton(
                    key: const Key('erase-review'),
                    onPressed: widget.erase.review,
                    child: const Text('Review before/after'),
                  ),
                  OutlinedButton(
                    key: const Key('erase-accept'),
                    onPressed: widget.erase.accept,
                    child: const Text('Accept erase'),
                  ),
                  OutlinedButton(
                    key: const Key('erase-reject'),
                    onPressed: widget.erase.reject,
                    child: const Text('Reject erase'),
                  ),
                  OutlinedButton(
                    key: const Key('erase-undo'),
                    onPressed: widget.erase.undo,
                    child: const Text('Undo erase'),
                  ),
                ],
              ),
              if (widget.erase.engine.staged != null)
                ListTile(
                  key: const Key('erase-staged'),
                  title: Text(
                    'Staged ${widget.erase.engine.staged!.kind.name} ${widget.erase.engine.staged!.id}',
                  ),
                  subtitle: Text(
                    widget.erase.engine.reviewedSideBySide
                        ? 'Side-by-side reviewed'
                        : 'Review required before accept',
                  ),
                ),
              if (widget.erase.engine.committed)
                const ListTile(
                  key: Key('erase-committed'),
                  title: Text('Erase committed in one undoable transaction'),
                ),
            ],
          ),
        );
      },
    );
  }
}
