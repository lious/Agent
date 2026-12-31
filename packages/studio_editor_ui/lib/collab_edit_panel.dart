/// XD-008 collaboration proposal and conflict panel.
/// This library does not import dart:io and can be used by Linux and Web.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'ai_project_writeback.dart';

import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/multidevice_4panels_i18n.dart';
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
  String syncPathLabel = Multidevice4PanelsI18n.zhHansSyncPathLocalOnly;

  void attachLedger(CollabLedger value) {
    ledger = value;
    if (submitToPeer == null && catchUpFromPeer == null) {
      syncPathLabel = Multidevice4PanelsI18n.zhHansSyncPathLedgerOnly;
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
      syncPathLabel = Multidevice4PanelsI18n.zhHansSyncPathPushSubscribed;
    } else if (submit != null || catchUp != null) {
      syncPathLabel = Multidevice4PanelsI18n.zhHansSyncPathPushCatchUp;
    } else if (ledger != null) {
      syncPathLabel = Multidevice4PanelsI18n.zhHansSyncPathLedgerOnly;
    } else {
      syncPathLabel = Multidevice4PanelsI18n.zhHansSyncPathLocalOnly;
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

enum CollabPanelFilter { all, conflicts, sync }

class CollabEditPanel extends StatefulWidget {
  const CollabEditPanel({
    super.key,
    required this.controller,
    this.persisted = false,
    this.usingMemoryPort = false,
  });

  final EditorCollabEditController controller;
  final bool persisted;
  final bool usingMemoryPort;

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'physicalPresentationVerified=false',
  ];

  static String buildDeterministicCollabSummary({
    required EditorCollabEditController controller,
    required bool persisted,
    required bool usingMemoryPort,
    CollabPanelFilter activeFilter = CollabPanelFilter.all,
  }) {
    final sortedConflicts = List<ProposalRecord>.of(controller.conflicts)
      ..sort(
        (a, b) => a.proposal.proposalId.compareTo(b.proposal.proposalId),
      );
    final truncatedState = controller.truncatedCatchUpSnapshot != null
        ? 'snapshot-loaded'
        : (controller.truncatedCatchUpSnapshotRef != null
            ? 'snapshot-ref-pending'
            : 'none');
    final lines = <String>[
      'schema=studio.collabEditSummary.v1',
      'deviceId=${controller.deviceId}',
      'deviceLabel=${controller.deviceLabel}',
      'revision=${controller.revision}',
      'holdsWriterLease=${controller.holdsWriterLease}',
      'manualEditingAvailable=${controller.manualEditingAvailable}',
      'persisted=$persisted',
      'usingMemoryPort=$usingMemoryPort',
      'syncPath=${controller.syncPathLabel}',
      'pendingCount=${controller.pending.length}',
      'remoteInboxCount=${controller.remoteInbox.length}',
      'conflictCount=${sortedConflicts.length}',
      'truncatedSnapshot=$truncatedState',
      'activeFilter=${activeFilter.name}',
      for (final c in sortedConflicts)
        'conflict=${c.proposal.proposalId}:${c.classification?.code ?? conflictUnresolved}',
      ...permanentHonestyLocks,
    ];
    return lines.join('\n');
  }

  @override
  State<CollabEditPanel> createState() => _CollabEditPanelState();
}

class _CollabEditPanelState extends State<CollabEditPanel> {
  CollabPanelFilter _filter = CollabPanelFilter.all;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant CollabEditPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _copiedSummary = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (_copiedSummary && mounted) {
      setState(() {
        _copiedSummary = false;
      });
    }
  }

  void _selectFilter(CollabPanelFilter next) {
    if (_filter == next && !_copiedSummary) return;
    setState(() {
      _filter = next;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary() async {
    final text = CollabEditPanel.buildDeterministicCollabSummary(
      controller: widget.controller,
      persisted: widget.persisted,
      usingMemoryPort: widget.usingMemoryPort,
      activeFilter: _filter,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() {
      _copiedSummary = true;
    });
  }

  ButtonStyle _actionButtonStyle(EditingBayPalette palette, {bool primary = false}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      backgroundColor: primary
          ? Color(palette.accent)
          : Color(palette.surface),
      foregroundColor: primary
          ? Color(palette.onAccent)
          : Color(palette.textPrimary),
      side: BorderSide(
        color: Color(
          primary ? palette.accent : palette.hairline,
        ),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    );
  }

  Widget _buildStatusBadge(
    EditingBayPalette palette,
    Multidevice4PanelsI18n i18n,
    List<ProposalRecord> conflicts,
  ) {
    final String label;
    final int tone;
    if (conflicts.isNotEmpty) {
      label = i18n.collabStatusConflicts(conflicts.length);
      tone = palette.statusError;
    } else if (widget.controller.holdsWriterLease) {
      label = i18n.collabStatusHoldsLease;
      tone = palette.statusOk;
    } else {
      label = i18n.collabStatusReadOnly;
      tone = palette.statusWarn;
    }
    return Material(
      key: const Key('collab-edit-status-badge'),
      color: Color(palette.surfaceRaised),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(tone)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            color: Color(tone),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required EditingBayPalette palette,
    required Key chipKey,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      key: chipKey,
      color: Color(
        selected ? palette.accent : palette.surfaceRaised,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(
          color: Color(
            selected ? palette.accent : palette.hairline,
          ),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: Color(
                    selected
                        ? palette.onAccent
                        : palette.textPrimary,
                  ),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard({
    required EditingBayPalette palette,
    Key? cardKey,
    required Widget child,
    int? borderColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        key: cardKey,
        color: Color(palette.surfaceRaised),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: Color(borderColor ?? palette.hairline)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: child,
        ),
      ),
    );
  }

  Widget _buildActionRowCard({
    required EditingBayPalette palette,
    required Key rowKey,
    required String title,
    String? subtitle,
    required Widget action,
  }) {
    return _buildCard(
      palette: palette,
      cardKey: rowKey,
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Color(palette.textPrimary),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          action,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = Multidevice4PanelsI18n.of(context);
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final conflicts = controller.conflicts;
        final showSyncSection =
            _filter == CollabPanelFilter.all || _filter == CollabPanelFilter.sync;
        final showConflictsSection = _filter == CollabPanelFilter.all ||
            _filter == CollabPanelFilter.conflicts;
        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.collabConflict,
          child: Material(
            color: Color(palette.surface),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(color: Color(palette.hairline)),
            ),
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              leading: editingBayPanelLeading(EditingBayPanelId.collabConflict),
              key: const Key('collab-edit-panel'),
              title: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Cross-device edit proposals', style: TextStyle(color: Color(palette.textPrimary))),
                  _buildStatusBadge(palette, i18n, conflicts),
                  Directionality(
                    key: const Key('x52_collab_edit_technical_ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '${controller.deviceId} · rev:${controller.revision}',
                      style: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Text(
                'Device ${controller.deviceLabel} · revision ${controller.revision} · '
                '${conflicts.length} conflict(s)',
                style: TextStyle(color: Color(palette.textSecondary)),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip(
      palette: palette,
                        chipKey: const Key('collab-filter-all'),
                        label: i18n.collabFilterAll,
                        selected: _filter == CollabPanelFilter.all,
                        onTap: () => _selectFilter(CollabPanelFilter.all),
                      ),
                      const SizedBox(width: 8),
                      _buildFilterChip(
      palette: palette,
                        chipKey: const Key('collab-filter-conflicts'),
                        label: i18n.collabFilterConflicts(conflicts.length),
                        selected: _filter == CollabPanelFilter.conflicts,
                        onTap: () => _selectFilter(CollabPanelFilter.conflicts),
                      ),
                      const SizedBox(width: 8),
                      _buildFilterChip(
      palette: palette,
                        chipKey: const Key('collab-filter-sync'),
                        label: i18n.collabFilterSync,
                        selected: _filter == CollabPanelFilter.sync,
                        onTap: () => _selectFilter(CollabPanelFilter.sync),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        key: const Key('collab-copy-summary'),
                        style: _actionButtonStyle(palette, ),
                        onPressed: _copySummary,
                        child: Text(i18n.collabCopySummary),
                      ),
                    ],
                  ),
                ),
                if (_copiedSummary) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Material(
                      key: const Key('collab-copied-badge'),
                      color: Color(palette.surfaceRaised),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        side: BorderSide(
                          color: Color(palette.statusOk),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: Text(
                          i18n.collabCopiedBadge,
                          style: TextStyle(
                            color: Color(palette.statusOk),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (showSyncSection) ...[
                  _buildCard(
      palette: palette,
                    cardKey: const Key('collab-persistence-status'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          i18n.collabPersistedLabel(widget.persisted),
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          i18n.collabPortBindingLabel(widget.usingMemoryPort),
                          style: TextStyle(
                            color: Color(palette.textSecondary),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (controller.truncatedCatchUpSnapshot != null ||
                      controller.truncatedCatchUpSnapshotRef != null)
                    _buildCard(
      palette: palette,
                      cardKey: const Key('collab-truncated-snapshot-status'),
                      borderColor: palette.statusWarn,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            i18n.collabTruncatedTitle,
                            style: TextStyle(
                              color: Color(palette.statusWarn),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            i18n.collabTruncatedBody(controller.truncatedCatchUpSnapshot != null),
                            style: TextStyle(
                              color: Color(palette.textSecondary),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  _buildCard(
      palette: palette,
                    cardKey: const Key('collab-sync-path'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          i18n.collabSyncPathTitle,
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          i18n.localizeSyncPathLabel(controller.syncPathLabel),
                          style: TextStyle(
                            color: Color(palette.textSecondary),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildActionRowCard(
      palette: palette,
                    rowKey: const Key('collab-submit-local'),
                    title: i18n.collabSubmitLocalTitle,
                    action: OutlinedButton(
                      key: const Key('collab-submit-button'),
                      style: _actionButtonStyle(palette, primary: true),
                      onPressed: () => controller.submitTitleProposal(
                        'Collaborative title ${controller.revision}',
                      ),
                      child: Text(i18n.collabSubmitButton),
                    ),
                  ),
                  _buildActionRowCard(
      palette: palette,
                    rowKey: const Key('collab-receive-remote'),
                    title: i18n.collabRemoteInboxTitle(controller.remoteInbox.length),
                    action: OutlinedButton(
                      key: const Key('collab-receive-button'),
                      style: _actionButtonStyle(palette, ),
                      onPressed: controller.remoteInbox.isEmpty &&
                              controller.catchUpFromPeer == null
                          ? null
                          : () => controller.receiveNextRemote(),
                      child: Text(i18n.collabReceiveButton),
                    ),
                  ),
                  _buildActionRowCard(
      palette: palette,
                    rowKey: const Key('collab-lease-status'),
                    title: controller.holdsWriterLease
                        ? 'Writer lease held by ${controller.deviceId}'
                        : 'Writer lease not held',
                    action: OutlinedButton(
                      key: const Key('collab-lease-toggle'),
                      style: _actionButtonStyle(palette, ),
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
                  _buildCard(
      palette: palette,
                    cardKey: const Key('collab-revision'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Project revision ${controller.revision}',
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Manual editing available: ${controller.manualEditingAvailable}',
                          style: TextStyle(
                            color: Color(palette.textSecondary),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildCard(
      palette: palette,
                    cardKey: const Key('collab-pending-count'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pending proposals: ${controller.pending.length}',
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Conflicts: ${conflicts.length}',
                          style: TextStyle(
                            color: Color(palette.textSecondary),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (controller.lastError != null)
                    _buildCard(
      palette: palette,
                      cardKey: const Key('collab-last-error'),
                      borderColor: palette.statusError,
                      child: Text(
                        '${controller.lastError}',
                        style: TextStyle(
                          color: Color(palette.statusError),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  if (controller.lastOutcome != null)
                    _buildCard(
      palette: palette,
                      cardKey: const Key('collab-last-outcome'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Last outcome: ${controller.lastOutcome!.kind.name}'
                            '${controller.lastOutcome!.code == null ? '' : ' (${controller.lastOutcome!.code})'}',
                            style: TextStyle(
                              color: Color(palette.textPrimary),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            controller.lastOutcome!.detail,
                            style: TextStyle(
                              color: Color(palette.textSecondary),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                if (showConflictsSection) ...[
                  if (_filter == CollabPanelFilter.conflicts &&
                      conflicts.isEmpty)
                    _buildCard(
      palette: palette,
                      cardKey: const Key('collab-filter-empty'),
                      child: Text(
                        i18n.collabNoConflictsHint,
                        style: TextStyle(
                          color: Color(palette.textSecondary),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  for (final conflict in conflicts)
                    _ConflictRow(
                      record: conflict,
                      onResolve: (strategy) => controller.resolve(
                        conflict.proposal.proposalId,
                        strategy,
                      ),
                    ),
                ],
                if (showSyncSection && controller.auditTrail.isNotEmpty)
                  _buildCard(
      palette: palette,
                    cardKey: const Key('collab-last-audit'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Last audit: ${controller.auditTrail.last.kind}',
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          controller.auditTrail.last.detail,
                          style: TextStyle(
                            color: Color(palette.textSecondary),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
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

  ButtonStyle _resolveButtonStyle(EditingBayPalette palette) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      backgroundColor: Color(palette.surface),
      foregroundColor: Color(palette.textPrimary),
      side: BorderSide(color: Color(palette.hairline)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final id = record.proposal.proposalId;
    final code = record.classification?.code ?? conflictUnresolved;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Color(palette.surfaceRaised),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: Color(palette.statusError)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                key: Key('collab-conflict-row-$id'),
                'Conflict $id · $code',
                style: TextStyle(
                  color: Color(palette.statusError),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: Key('collab-accept-local-$id'),
                    style: _resolveButtonStyle(palette),
                    onPressed: () => onResolve(ResolutionStrategy.acceptLocal),
                    child: const Text('Accept local'),
                  ),
                  OutlinedButton(
                    key: Key('collab-accept-remote-$id'),
                    style: _resolveButtonStyle(palette),
                    onPressed: () => onResolve(ResolutionStrategy.acceptRemote),
                    child: const Text('Accept remote'),
                  ),
                  OutlinedButton(
                    key: Key('collab-rebase-$id'),
                    style: _resolveButtonStyle(palette),
                    onPressed: () =>
                        onResolve(ResolutionStrategy.rebaseProposal),
                    child: const Text('Rebase'),
                  ),
                  OutlinedButton(
                    key: Key('collab-manual-merge-$id'),
                    style: _resolveButtonStyle(palette),
                    onPressed: () => onResolve(ResolutionStrategy.manualMerge),
                    child: const Text('Manual merge'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
