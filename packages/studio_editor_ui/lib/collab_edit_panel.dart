/// XD-008 collaboration proposal and conflict panel.
/// This library does not import dart:io and can be used by Linux and Web.
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'ai_project_writeback.dart';

import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class ProjectCommandCollabPort implements CollabProjectPort {
  ProjectCommandCollabPort(this.delegate);
  final ProjectCommandPort delegate;

  @override
  ProjectDocument get current => delegate.current;
  @override
  bool get canUndo => delegate.canUndo;
  @override
  bool get canRedo => delegate.canRedo;
  @override
  bool get manualEditingAvailable => delegate.manualEditingAvailable;

  @override
  Future<ProjectDocument> edit(
    EditOperation operation, {
    required BigInt expectedRevision,
  }) => delegate.edit(operation, expectedRevision: expectedRevision);

  @override
  Future<ProjectDocument> undo({required BigInt expectedRevision}) =>
      delegate.undo(expectedRevision: expectedRevision);

  @override
  Future<ProjectDocument> redo({required BigInt expectedRevision}) =>
      delegate.redo(expectedRevision: expectedRevision);
}

/// Editor-facing wrapper around [CollabSession].
final class EditorCollabEditController extends ChangeNotifier {
  EditorCollabEditController({
    required CollabProjectPort port,
    required this.deviceId,
    this.deviceLabel = 'This device',
  }) : session = CollabSession(port: port, localDeviceId: deviceId);

  final String deviceId;
  final String deviceLabel;
  final CollabSession session;
  Object? lastError;
  ApplyOutcome? lastOutcome;

  ProjectDocument get project => session.project;
  BigInt get revision => session.revision;
  bool get holdsWriterLease => session.holdsWriterLease;
  List<ProposalRecord> get conflicts => session.conflicts;
  List<ProposalRecord> get pending => session.pendingProposals;
  List<AuditEvent> get auditTrail => session.auditTrail;
  bool get canUndo => session.canUndo;
  bool get canRedo => session.canRedo;
  bool get manualEditingAvailable => session.manualEditingAvailable;

  void acquireLease() {
    lastError = null;
    session.acquireLease();
    notifyListeners();
  }

  void releaseLease() {
    lastError = null;
    session.releaseLease();
    notifyListeners();
  }

  Future<ApplyOutcome> submitIntent(
    CollabIntent intent, {
    required String proposalId,
    required String idempotencyKey,
  }) async {
    lastError = null;
    try {
      final proposal = session.proposalFromIntent(
        intent: intent,
        proposalId: proposalId,
        idempotencyKey: idempotencyKey,
      );
      lastOutcome = await session.submitLocal(proposal);
      notifyListeners();
      return lastOutcome!;
    } catch (error) {
      lastError = error;
      notifyListeners();
      rethrow;
    }
  }

  Future<ApplyOutcome> ingestRemote(EditProposal proposal) async {
    lastError = null;
    try {
      lastOutcome = await session.ingestRemote(proposal);
      notifyListeners();
      return lastOutcome!;
    } catch (error) {
      lastError = error;
      notifyListeners();
      rethrow;
    }
  }

  Future<ApplyOutcome> resolve(
    String proposalId,
    ResolutionStrategy strategy, {
    CollabIntent? manualIntent,
  }) async {
    lastError = null;
    try {
      lastOutcome = await session.resolve(
        proposalId: proposalId,
        strategy: strategy,
        manualIntent: manualIntent,
      );
      notifyListeners();
      return lastOutcome!;
    } catch (error) {
      lastError = error;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> undo() async {
    lastError = null;
    await session.undo();
    notifyListeners();
  }

  Future<void> redo() async {
    lastError = null;
    await session.redo();
    notifyListeners();
  }

  final List<EditProposal> remoteInbox = [];
  CollabLedger? ledger;
  /// Optional peer submit (POST proposal). Null => local/ledger only.
  Future<void> Function(EditProposal proposal)? submitToPeer;
  /// Optional catch-up that returns wire frames with proposalId refs.
  Future<List<Map<String, Object?>>> Function(int sinceSeq)? catchUpFromPeer;
  /// Optional fetch of proposal body by id after catch-up ref.
  Future<EditProposal?> Function(String proposalId)? fetchProposalById;
  /// Optional `play.get` for catch-up play refs. Never applied as a proposal.
  Future<Map<String, Object?>?> Function(String playEventId)? fetchPlayEventById;
  /// Optional `snapshot.get` chunk fetch for truncated catch-up refs.
  Future<Map<String, Object?>?> Function(
    String snapshotId,
    int chunkIndex,
    String? transferId,
  )? fetchSnapshotById;
  /// Deliver a fetched play envelope to the open play presentation.
  void Function(Map<String, Object?> envelope)? onPlayEnvelope;
  int lastCatchUpSeq = 0;

  /// Truncated sync history returned a snapshot instead of incremental events.
  bool catchUpHistoryTruncated = false;
  Map<String, Object?>? truncatedCatchUpSnapshot;
  Map<String, Object?>? truncatedCatchUpSnapshotRef;
  String syncPathLabel = '仅本机列表，未接网络同步';

  void attachLedger(CollabLedger value) {
    ledger = value;
    if (submitToPeer == null && catchUpFromPeer == null) {
      syncPathLabel = '已接本机账本；网络推送/补齐需配对后的 peer 桥';
    }
    notifyListeners();
  }

  void attachPeerSync({
    Future<void> Function(EditProposal proposal)? submit,
    Future<List<Map<String, Object?>>> Function(int sinceSeq)? catchUp,
    Future<EditProposal?> Function(String proposalId)? fetchById,
    Future<Map<String, Object?>?> Function(String playEventId)? fetchPlayById,
    void Function(Map<String, Object?> envelope)? onPlayEnvelope,
    bool pushSubscribed = false,
  }) {
    submitToPeer = submit;
    catchUpFromPeer = catchUp;
    fetchProposalById = fetchById;
    fetchPlayEventById = fetchPlayById;
    if (onPlayEnvelope != null) this.onPlayEnvelope = onPlayEnvelope;
    if (pushSubscribed) {
      syncPathLabel = '已接订阅推送（优先）；断线后补齐';
    } else if (submit != null || catchUp != null) {
      syncPathLabel = '已接推送/补齐同步路径';
    } else if (ledger != null) {
      syncPathLabel = '已接本机账本；网络推送/补齐需配对后的 peer 桥';
    } else {
      syncPathLabel = '仅本机列表，未接网络同步';
    }
    notifyListeners();
  }

  void enqueueRemote(EditProposal proposal) {
    if (remoteInbox.any((p) => p.proposalId == proposal.proposalId)) {
      return;
    }
    remoteInbox.add(proposal);
    notifyListeners();
  }

  /// Record a sync-log sequence confirmed on the live subscribe stream.
  ///
  /// Do not jump the watermark across an unseen seq. A visibility skip or a
  /// missed frame is filled by [pullCatchUpGaps], which can advance past
  /// filtered events. Advancing here would hide a play body that catch-up
  /// has not fetched yet.
  void noteConfirmedSyncSeq(int seq) {
    if (seq <= lastCatchUpSeq) return;
    if (seq > lastCatchUpSeq + 1) return;
    lastCatchUpSeq = seq;
  }

  static bool isPlaySyncKind(Object? kind) {
    return kind == 'playEvent' ||
        kind == 'playSnapshotHint' ||
        kind == 'play.event' ||
        kind == 'play.snapshot.hint' ||
        kind == 'play.envelope';
  }


  /// Assemble truncated snapshot body from `snapshot.get` chunks.
  ///
  /// Does not enqueue into [remoteInbox] and does not apply edits.
  /// Uses the first chunk's [chunkCount]; a later chunk with a different count
  /// discards everything received so far.
  Future<void> fetchTruncatedSnapshotRef() async {
    final ref = truncatedCatchUpSnapshotRef;
    final fetch = fetchSnapshotById;
    final snapshotId = ref?['snapshotId'];
    if (ref == null || fetch == null || snapshotId is! String) return;
    final parts = <int>[];
    var index = 0;
    var count = 1;
    int? expectedCount;
    String? transferId;
    while (index < count) {
      final Map<String, Object?>? chunk;
      try {
        chunk = await fetch(snapshotId, index, transferId);
      } on StudioException {
        return;
      }
      if (chunk == null) {
        return;
      }
      if (chunk['snapshotId'] != snapshotId || chunk['chunkIndex'] != index) {
        return;
      }
      final responseTransfer = chunk['transferId'];
      if (responseTransfer is! String || responseTransfer.isEmpty) {
        return;
      }
      if (transferId == null) {
        transferId = responseTransfer;
      } else if (responseTransfer != transferId) {
        return;
      }
      final responseCount = chunk['chunkCount'];
      if (responseCount is! int || responseCount < 1) {
        return;
      }
      if (expectedCount == null) {
        expectedCount = responseCount;
        count = responseCount;
      } else if (responseCount != expectedCount) {
        return;
      }
      final b64 = chunk['base64'];
      if (b64 is! String) return;
      parts.addAll(base64.decode(b64));
      index++;
    }
    final decoded = jsonDecode(utf8.decode(parts));
    if (decoded is Map) {
      truncatedCatchUpSnapshot = Map<String, Object?>.from(decoded);
      notifyListeners();
    }
  }

  /// Fill catch-up gaps (proposals into inbox, play into presentation).
  /// Does not apply a proposal to the edit session.
  Future<void> pullCatchUpGaps() async {
    final catchUp = catchUpFromPeer;
    if (catchUp == null) return;
    var frames = await catchUp(lastCatchUpSeq);
    var followedSnapshot = false;
    for (var index = 0; index < frames.length; index++) {
      final frame = frames[index];
      final type = frame['type'];
      if (type == 'sync.snapshot' || type == 'sync.snapshot.ref') {
        // History before the retained log was replaced by a snapshot.
        // Keep the payload/ref. Do not treat it as an edit proposal.
        catchUpHistoryTruncated = true;
        final snap = frame['snapshot'];
        if (snap is Map) {
          truncatedCatchUpSnapshot = Map<String, Object?>.from(snap);
        }
        if (type == 'sync.snapshot.ref') {
          truncatedCatchUpSnapshotRef = Map<String, Object?>.from(frame);
        }
        final retained = frame['retainedFromSeq'];
        if (!followedSnapshot && retained is int && retained > 0) {
          final resume = retained - 1;
          if (resume > lastCatchUpSeq) {
            lastCatchUpSeq = resume;
            followedSnapshot = true;
            final tail = await catchUp(lastCatchUpSeq);
            frames = [...frames, ...tail];
          }
        }
        continue;
      }
      final seq = frame['seq'];
      final kind = frame['kind'];
      final refs = frame['refs'];
      final playId = refs is Map ? refs['playEventId'] : null;
      final proposalId = refs is Map ? refs['proposalId'] : null;
      final inline = frame['envelope'];

      if (isPlaySyncKind(kind) || (playId is String && proposalId is! String)) {
        var advance = false;
        try {
          Map<String, Object?>? envelope;
          if (inline is Map) {
            envelope = Map<String, Object?>.from(inline);
          } else if (playId is String) {
            final fetch = fetchPlayEventById;
            if (fetch == null) {
              // Cannot retrieve body; do not advance past this frame.
              break;
            }
            envelope = await fetch(playId);
          } else {
            // Play kind without a ref or inline body: do not skip later frames
            // by advancing, and do not pretend it was applied.
            break;
          }
          if (envelope == null) break;
          onPlayEnvelope?.call(envelope);
          advance = true;
        } on StudioException catch (error) {
          if (error.code != 'PLAY_SCOPE_DENIED') {
            // Transient / unknown: keep watermark before this frame.
            break;
          }
          // Denied for this requester: skip the event, continue later frames.
          advance = true;
        }
        if (advance && seq is int && seq > lastCatchUpSeq) lastCatchUpSeq = seq;
        continue;
      }

      if (proposalId is String) {
        final fetch = fetchProposalById;
        if (fetch != null) {
          final proposal = await fetch(proposalId);
          if (proposal != null &&
              !remoteInbox.any((p) => p.proposalId == proposal.proposalId)) {
            remoteInbox.add(proposal);
          }
        }
      }
      if (seq is int && seq > lastCatchUpSeq) lastCatchUpSeq = seq;
    }
    if (truncatedCatchUpSnapshotRef != null && truncatedCatchUpSnapshot == null) {
      await fetchTruncatedSnapshotRef();
    }
    notifyListeners();
  }

  Future<ApplyOutcome?> receiveNextRemote() async {
    await pullCatchUpGaps();
    if (remoteInbox.isEmpty) {
      notifyListeners();
      return null;
    }
    final proposal = remoteInbox.removeAt(0);
    return ingestRemote(proposal);
  }

  Future<ApplyOutcome> submitTitleProposal(String title) async {
    final id = session.nextProposalId();
    final proposal = session.proposalFromIntent(
      intent: RenameTitleIntent(title),
      proposalId: id,
      idempotencyKey: 'idem-$id',
    );
    final outcome = await session.submitLocal(proposal);
    final book = ledger;
    if (book != null) {
      book.upsertProposal(
        proposal: proposal,
        lifecycle: ProposalLifecycle.pending,
      );
      book.noteProposalAvailable(proposal.proposalId);
      await book.flushIfNeeded(force: true);
    }
    final peer = submitToPeer;
    if (peer != null) {
      await peer(proposal);
    }
    lastOutcome = outcome;
    notifyListeners();
    return outcome;
  }
}

class CollabEditPanel extends StatelessWidget {
  const CollabEditPanel({
    super.key,
    required this.controller,
    this.persisted = false,
    this.usingMemoryPort = false,
  });

  final EditorCollabEditController controller;
  final bool persisted;
  final bool usingMemoryPort;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final conflicts = controller.conflicts;
        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.collabConflict,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.collabConflict),
            key: const Key('collab-edit-panel'),
            title: const Text('Cross-device edit proposals'),
            subtitle: Text(
              'Device ${controller.deviceLabel} · revision ${controller.revision} · '
              '${conflicts.length} conflict(s)',
            ),
            children: [
              ListTile(
                key: const Key('collab-persistence-status'),
                title: Text(
                  persisted ? '协作账本已落盘（sidecar）' : '尚未持久（内存）',
                ),
                subtitle: Text(
                  usingMemoryPort
                      ? '当前绑定空工程夹具；工作区打开后应改绑当前工程'
                      : '已绑定当前工程端口',
                ),
              ),
              if (controller.truncatedCatchUpSnapshot != null ||
                  controller.truncatedCatchUpSnapshotRef != null)
                ListTile(
                  key: const Key('collab-truncated-snapshot-status'),
                  title: const Text('截断历史的快照'),
                  subtitle: Text(
                    controller.truncatedCatchUpSnapshot != null
                        ? '这是截断前的协作状态，不是已应用的编辑。'
                        : '正文尚未取回。这不是已应用的编辑。',
                  ),
                ),
              ListTile(
                key: const Key('collab-sync-path'),
                title: const Text('同步路径'),
                subtitle: Text(controller.syncPathLabel),
              ),
              ListTile(
                key: const Key('collab-submit-local'),
                title: const Text('提交本机提案'),
                trailing: OutlinedButton(
                  key: const Key('collab-submit-button'),
                  onPressed: () => controller.submitTitleProposal(
                    'Collaborative title ${controller.revision}',
                  ),
                  child: const Text('提交'),
                ),
              ),
              ListTile(
                key: const Key('collab-receive-remote'),
                title: Text('待接收远端提案: ${controller.remoteInbox.length}'),
                trailing: OutlinedButton(
                  key: const Key('collab-receive-button'),
                  onPressed: controller.remoteInbox.isEmpty &&
                          controller.catchUpFromPeer == null
                      ? null
                      : () => controller.receiveNextRemote(),
                  child: const Text('接收'),
                ),
              ),
              ListTile(
                key: const Key('collab-lease-status'),
                title: Text(
                  controller.holdsWriterLease
                      ? 'Writer lease held by ${controller.deviceId}'
                      : 'Writer lease not held',
                ),
                trailing: OutlinedButton(
                  key: const Key('collab-lease-toggle'),
                  onPressed: controller.holdsWriterLease
                      ? controller.releaseLease
                      : controller.acquireLease,
                  child: Text(
                    controller.holdsWriterLease
                        ? 'Release lease'
                        : 'Acquire lease',
                  ),
                ),
              ),
              ListTile(
                key: const Key('collab-revision'),
                title: Text('Project revision ${controller.revision}'),
                subtitle: Text(
                  'Manual editing available: ${controller.manualEditingAvailable}',
                ),
              ),
              ListTile(
                key: const Key('collab-pending-count'),
                title: Text('Pending proposals: ${controller.pending.length}'),
                subtitle: Text('Conflicts: ${conflicts.length}'),
              ),
              if (controller.lastError != null)
                ListTile(
                  key: const Key('collab-last-error'),
                  title: Text('${controller.lastError}'),
                ),
              if (controller.lastOutcome != null)
                ListTile(
                  key: const Key('collab-last-outcome'),
                  title: Text(
                    'Last outcome: ${controller.lastOutcome!.kind.name}'
                    '${controller.lastOutcome!.code == null ? '' : ' (${controller.lastOutcome!.code})'}',
                  ),
                  subtitle: Text(controller.lastOutcome!.detail),
                ),
              for (final conflict in conflicts)
                _ConflictRow(
                  record: conflict,
                  onResolve: (strategy) => controller.resolve(
                    conflict.proposal.proposalId,
                    strategy,
                  ),
                ),
              if (controller.auditTrail.isNotEmpty)
                ListTile(
                  key: const Key('collab-last-audit'),
                  title: Text('Last audit: ${controller.auditTrail.last.kind}'),
                  subtitle: Text(controller.auditTrail.last.detail),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ConflictRow extends StatelessWidget {
  const _ConflictRow({required this.record, required this.onResolve});

  final ProposalRecord record;
  final Future<void> Function(ResolutionStrategy strategy) onResolve;

  @override
  Widget build(BuildContext context) {
    final id = record.proposal.proposalId;
    final code = record.classification?.code ?? conflictUnresolved;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(key: Key('collab-conflict-row-$id'), 'Conflict $id · $code'),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                key: Key('collab-accept-local-$id'),
                onPressed: () => onResolve(ResolutionStrategy.acceptLocal),
                child: const Text('Accept local'),
              ),
              OutlinedButton(
                key: Key('collab-accept-remote-$id'),
                onPressed: () => onResolve(ResolutionStrategy.acceptRemote),
                child: const Text('Accept remote'),
              ),
              OutlinedButton(
                key: Key('collab-rebase-$id'),
                onPressed: () => onResolve(ResolutionStrategy.rebaseProposal),
                child: const Text('Rebase'),
              ),
              OutlinedButton(
                key: Key('collab-manual-merge-$id'),
                onPressed: () => onResolve(ResolutionStrategy.manualMerge),
                child: const Text('Manual merge'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
