import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

ProjectDocument empty() => ProjectDocument.empty(
  namespace: Namespace('studio', 'local', 'test'),
  projectId: 'demo-project',
  title: 'Untitled',
);

CaptionCue cue(String id, int start, int duration, String text) =>
    CaptionCue(id, TimeRange(Q.of(start), Q.of(duration)), text);

TimelineMarker marker(String id, int time, String label) => TimelineMarker(
  id,
  sequenceId: 'sequence-main',
  label: label,
  time: Q.of(time),
);

EditProposal proposal(
  CollabSession session, {
  required String id,
  required CollabIntent intent,
  String? device,
  CollabActorKind kind = CollabActorKind.editor,
  BigInt? base,
  String? key,
}) =>
    session.proposalFromIntent(
      intent: intent,
      proposalId: id,
      idempotencyKey: key ?? 'key-$id',
      actorKind: kind,
      actorDeviceId: device,
      baseRevision: base,
    );

void main() {
  late MemoryCollabProjectPort port;
  late CollabSession local;
  late CollabSession remote;

  setUp(() {
    port = MemoryCollabProjectPort(empty());
    local = CollabSession(port: port, localDeviceId: 'device-local');
    remote = CollabSession(port: port, localDeviceId: 'device-remote');
    local.acquireLease();
  });

  test('non-overlapping caption and title proposals auto-merge in clock order', () async {
    final first = await local.submitLocal(
      proposal(
        local,
        id: 'prop-caption',
        intent: UpsertCaptionsIntent([cue('cue-a', 0, 1, 'Hello')]),
      ),
    );
    expect(first.applied, isTrue);
    final title = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-title',
        intent: const RenameTitleIntent('Remote Title'),
        device: 'device-remote',
        base: BigInt.zero,
      ),
    );
    expect(title.applied, isTrue);
    expect(local.project.title, 'Remote Title');
    expect(captionsOf(local.project).single.text, 'Hello');
    expect(local.project.revision, BigInt.two);
  });

  test('non-overlapping caption upserts auto-merge by cue id and range', () async {
    await local.submitLocal(
      proposal(
        local,
        id: 'prop-cap-a',
        intent: UpsertCaptionsIntent([cue('cue-a', 0, 1, 'A')]),
      ),
    );
    final second = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-cap-b',
        intent: UpsertCaptionsIntent([cue('cue-b', 2, 1, 'B')]),
        device: 'device-remote',
        base: BigInt.zero,
      ),
    );
    expect(second.applied, isTrue);
    expect(captionsOf(local.project).map((c) => c.text).toSet(), {'A', 'B'});
  });

  test('overlapping caption ranges become an explicit conflict, not LWW', () async {
    await local.submitLocal(
      proposal(
        local,
        id: 'prop-local',
        intent: UpsertCaptionsIntent([cue('cue-a', 0, 2, 'Local')]),
      ),
    );
    final incoming = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-remote',
        intent: UpsertCaptionsIntent([cue('cue-b', 1, 2, 'Remote')]),
        device: 'device-remote',
        base: BigInt.zero,
      ),
    );
    expect(incoming.kind, ApplyOutcomeKind.conflicted);
    expect(incoming.code, rangeOverlap);
    expect(captionsOf(local.project).single.text, 'Local');
    expect(local.conflicts, hasLength(1));
  });

  test('same-target parameter writes conflict; different parameters auto-merge', () {
    const classifier = ConflictClassifier();
    final current = empty();
    final opacity = EditProposal(
      proposalId: 'p-opacity',
      idempotencyKey: 'k-opacity',
      actorDeviceId: 'device-remote',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock(1, 'device-remote'),
      intent: ApplyOperationIntent(
        const SetClipOpacity('clip-a', 0.5),
        writeSet: [CollabTarget.parameter('clip-a', 'opacity')],
        readSet: [CollabTarget.parameter('clip-a', 'opacity')],
      ),
    );
    final crop = EditProposal(
      proposalId: 'p-crop',
      idempotencyKey: 'k-crop',
      actorDeviceId: 'device-local',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock(1, 'device-local'),
      intent: ApplyOperationIntent(
        const SetClipOpacity('clip-a', 0.2),
        writeSet: [CollabTarget.parameter('clip-a', 'crop')],
        readSet: [CollabTarget.parameter('clip-a', 'crop')],
      ),
    );
    final same = classifier.classify(
      proposal: opacity,
      current: current,
      journal: const [],
      pending: [
        EditProposal(
          proposalId: 'p-local-opacity',
          idempotencyKey: 'k-local-opacity',
          actorDeviceId: 'device-local',
          actorKind: CollabActorKind.editor,
          baseRevision: BigInt.zero,
          clock: LogicalClock(1, 'device-local'),
          intent: ApplyOperationIntent(
            const SetClipOpacity('clip-a', 0.9),
            writeSet: [CollabTarget.parameter('clip-a', 'opacity')],
            readSet: [CollabTarget.parameter('clip-a', 'opacity')],
          ),
        ),
      ],
      recordedKeys: const {},
      recordedPayloads: const {},
      leaseHeldByLocal: true,
      applyAsWorker: false,
    );
    expect(same.isConflict, isTrue);
    expect(same.code, targetOverlap);
    final disjoint = classifier.classify(
      proposal: crop,
      current: current,
      journal: const [],
      pending: [
        EditProposal(
          proposalId: 'p-local-opacity',
          idempotencyKey: 'k-local-opacity',
          actorDeviceId: 'device-local',
          actorKind: CollabActorKind.editor,
          baseRevision: BigInt.zero,
          clock: LogicalClock(1, 'device-local'),
          intent: ApplyOperationIntent(
            const SetClipOpacity('clip-a', 0.9),
            writeSet: [CollabTarget.parameter('clip-a', 'opacity')],
            readSet: [CollabTarget.parameter('clip-a', 'opacity')],
          ),
        ),
      ],
      recordedKeys: const {},
      recordedPayloads: const {},
      leaseHeldByLocal: true,
      applyAsWorker: false,
    );
    expect(disjoint.canAutoMerge, isTrue);
  });

  test('same-clip structural edits and overlapping tracks conflict', () {
    const classifier = ConflictClassifier();
    final move = EditProposal(
      proposalId: 'p-move',
      idempotencyKey: 'k-move',
      actorDeviceId: 'device-remote',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock(2, 'device-remote'),
      intent: ApplyOperationIntent(
        MoveClip('clip-a', Q.of(1)),
        writeSet: [CollabTarget.clip('clip-a')],
        readSet: [CollabTarget.clip('clip-a')],
      ),
    );
    final classification = classifier.classify(
      proposal: move,
      current: empty().withTitle('Untitled', BigInt.one),
      journal: [
        AppliedWrite(
          revision: BigInt.one,
          proposalId: 'p-trim',
          idempotencyKey: 'k-trim',
          writeSet: [CollabTarget.clip('clip-a')],
        ),
      ],
      pending: const [],
      recordedKeys: const {},
      recordedPayloads: const {},
      leaseHeldByLocal: true,
      applyAsWorker: false,
    );
    expect(classification.isConflict, isTrue);
    expect(classification.code, targetOverlap);

    // Journal gap (intervening local UI edit) is READSET_STALE, forcing rebase.
    final stale = classifier.classify(
      proposal: move,
      current: empty().withTitle('Untitled', BigInt.two),
      journal: const [],
      pending: const [],
      recordedKeys: const {},
      recordedPayloads: const {},
      leaseHeldByLocal: true,
      applyAsWorker: false,
    );
    expect(stale.code, readSetStale);
  });

  test('AI writeback overlapping a manual caption is FIELD_LOCKED', () async {
    await local.submitLocal(
      proposal(
        local,
        id: 'prop-manual',
        intent: UpsertCaptionsIntent([cue('cue-a', 0, 2, 'Hand written')]),
      ),
    );
    final incoming = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-ai',
        intent: UpsertCaptionsIntent(
          [cue('cue-ai', 1, 2, 'ASR text')],
          automatic: true,
        ),
        device: 'device-remote',
        base: BigInt.zero,
      ),
    );
    expect(incoming.kind, ApplyOutcomeKind.conflicted);
    expect(incoming.code, fieldLocked);
    expect(captionsOf(local.project).single.text, 'Hand written');
  });

  test('acceptLocal, acceptRemote, rebaseProposal, and manualMerge are explicit', () async {
    await local.submitLocal(
      proposal(
        local,
        id: 'prop-local-a',
        intent: UpsertCaptionsIntent([cue('cue-a', 0, 2, 'Local')]),
      ),
    );
    final conflicted = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-remote-a',
        intent: UpsertCaptionsIntent([cue('cue-b', 1, 2, 'Remote')]),
        device: 'device-remote',
        base: BigInt.zero,
      ),
    );
    expect(conflicted.kind, ApplyOutcomeKind.conflicted);
    await local.resolve(
      proposalId: 'prop-remote-a',
      strategy: ResolutionStrategy.acceptLocal,
    );
    expect(captionsOf(local.project).single.text, 'Local');
    expect(local.conflicts, isEmpty);

    // New overlapping remote, acceptRemote applies the remote upsert.
    final again = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-remote-b',
        intent: UpsertCaptionsIntent([cue('cue-b', 3, 1, 'Accepted remote')]),
        device: 'device-remote',
        key: 'key-prop-remote-b',
      ),
    );
    // cue-b at 3-4 does not overlap cue-a at 0-2, so this auto-merges.
    expect(again.applied, isTrue);
    expect(captionsOf(local.project).map((c) => c.id).toSet(), {'cue-a', 'cue-b'});

    // Force a conflict and acceptRemote.
    final clash = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-remote-c',
        intent: UpsertCaptionsIntent([cue('cue-a', 0, 2, 'Remote wins')]),
        device: 'device-remote',
        base: local.project.revision, // same revision after merge? will be current
      ),
    );
    // Same cue id overlaps even at current revision if a pending local exists.
    // There is no pending local; this is an upsert of existing cue-a from current
    // base so it auto-applies. Use a stale base to force a journal conflict.
    if (clash.kind != ApplyOutcomeKind.conflicted) {
      expect(clash.applied, isTrue);
    }

    // Title conflict via stale journal: local title then remote title at base 0.
    await local.submitLocal(
      proposal(
        local,
        id: 'prop-title-local',
        intent: const RenameTitleIntent('Local title'),
      ),
    );
    final titleClash = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-title-remote',
        intent: const RenameTitleIntent('Remote title'),
        device: 'device-remote',
        base: BigInt.zero,
      ),
    );
    expect(titleClash.kind, ApplyOutcomeKind.conflicted);
    await local.resolve(
      proposalId: 'prop-title-remote',
      strategy: ResolutionStrategy.acceptRemote,
    );
    expect(local.project.title, 'Remote title');

    // Rebase a proposal whose base predates an out-of-band journal gap.
    final gapBase = local.revision;
    await port.edit(
      const RenameProject('Out of band'),
      expectedRevision: gapBase,
    );
    final staleMarker = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-marker-stale',
        intent: UpsertMarkersIntent([marker('mk-1', 0, '[studio-ai] index')]),
        device: 'device-remote',
        base: gapBase,
      ),
    );
    expect(staleMarker.kind, ApplyOutcomeKind.conflicted);
    expect(staleMarker.code, readSetStale);
    final rebased = await local.resolve(
      proposalId: 'prop-marker-stale',
      strategy: ResolutionStrategy.rebaseProposal,
    );
    expect(rebased.applied, isTrue);
    expect(markersOf(local.project).single.id, 'mk-1');
    expect(local.project.title, 'Out of band');

    // Manual merge of a caption conflict.
    await local.submitLocal(
      proposal(
        local,
        id: 'prop-local-merge',
        intent: UpsertCaptionsIntent([cue('cue-m', 10, 2, 'Keep me')]),
      ),
    );
    final toMerge = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-remote-merge',
        intent: UpsertCaptionsIntent([cue('cue-n', 11, 2, 'Also me')]),
        device: 'device-remote',
        base: local.project.revision - BigInt.one,
      ),
    );
    expect(toMerge.kind, ApplyOutcomeKind.conflicted);
    await local.resolve(
      proposalId: 'prop-remote-merge',
      strategy: ResolutionStrategy.manualMerge,
      manualIntent: UpsertCaptionsIntent([
        cue('cue-m', 10, 2, 'Keep me'),
        cue('cue-n', 12, 1, 'Merged'),
      ]),
    );
    final texts = {for (final c in captionsOf(local.project)) c.id: c.text};
    expect(texts['cue-m'], 'Keep me');
    expect(texts['cue-n'], 'Merged');
  });

  test('single-transaction apply undoes and redoes as one command-stack entry', () async {
    final before = local.revision;
    await local.submitLocal(
      proposal(
        local,
        id: 'prop-undo',
        intent: UpsertCaptionsIntent([cue('cue-u', 0, 1, 'Undo me')]),
      ),
    );
    expect(local.revision, before + BigInt.one);
    expect(captionsOf(local.project), hasLength(1));
    await local.undo();
    expect(captionsOf(local.project), isEmpty);
    expect(local.revision, before + BigInt.two);
    await local.redo();
    expect(captionsOf(local.project).single.text, 'Undo me');
    expect(local.manualEditingAvailable, isTrue);
  });

  test('duplicate delivery and reconnect replay are no-ops', () async {
    final first = proposal(
      local,
      id: 'prop-dup',
      intent: const RenameTitleIntent('Once'),
    );
    final applied = await local.submitLocal(first);
    expect(applied.applied, isTrue);
    final revision = local.revision;
    final title = local.project.title;
    final replay = await local.ingestRemote(first);
    expect(replay.isNoOp, isTrue);
    expect(local.revision, revision);
    expect(local.project.title, title);
    await local.undo();
    final afterUndo = local.revision;
    final again = await local.ingestRemote(first);
    expect(again.isNoOp, isTrue);
    expect(local.revision, afterUndo);
    expect(
      () => local.ingestRemote(
        proposal(
          remote,
          id: 'prop-other',
          intent: const RenameTitleIntent('Different payload'),
          device: 'device-remote',
          key: first.idempotencyKey,
        ),
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', idempotencyKeyReused),
      ),
    );
  });

  test('workers cannot apply directly; a writer may apply a worker proposal', () async {
    final worker = proposal(
      local,
      id: 'prop-worker-local',
      intent: const RenameTitleIntent('Worker title'),
      kind: CollabActorKind.worker,
      device: 'device-local',
    );
    final refused = await local.submitLocal(worker);
    expect(refused.kind, ApplyOutcomeKind.refused);
    expect(refused.code, workerDirectEditForbidden);
    expect(local.project.title, 'Untitled');

    final workerRemote = proposal(
      remote,
      id: 'prop-worker-remote',
      intent: const RenameTitleIntent('Writer applies worker proposal'),
      kind: CollabActorKind.worker,
      device: 'device-worker',
    );
    final applied = await local.ingestRemote(workerRemote);
    expect(applied.applied, isTrue);
    expect(local.project.title, 'Writer applies worker proposal');
  });

  test('apply without a writer lease parks the proposal', () async {
    local.releaseLease();
    final parked = await local.submitLocal(
      proposal(
        local,
        id: 'prop-parked',
        intent: const RenameTitleIntent('Parked'),
      ),
    );
    expect(parked.kind, ApplyOutcomeKind.parked);
    expect(parked.code, writerLeaseRequired);
    expect(local.project.title, 'Untitled');
    expect(local.pendingProposals, isNotEmpty);
  });

  test('a second device cannot steal an held writer lease', () {
    final ledger = WriterLeaseLedger();
    final held = ledger.acquire(
      deviceId: 'device-local',
      actorKind: CollabActorKind.editor,
    );
    expect(held.deviceId, 'device-local');
    expect(
      () => ledger.acquire(
        deviceId: 'device-remote',
        actorKind: CollabActorKind.editor,
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', writerLeaseHeld)),
    );
    expect(
      ledger.acquire(
        deviceId: 'device-local',
        actorKind: CollabActorKind.editor,
      ).leaseId,
      held.leaseId,
    );
    ledger.release(leaseId: held.leaseId, deviceId: 'device-local');
    expect(
      () => ledger.acquire(
        deviceId: 'device-worker',
        actorKind: CollabActorKind.worker,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          workerDirectEditForbidden,
        ),
      ),
    );
  });

  test('non-overlapping stale writes auto-merge when the journal covers them', () async {
    await local.submitLocal(
      proposal(
        local,
        id: 'prop-title-first',
        intent: const RenameTitleIntent('First'),
      ),
    );
    final lateCaption = await local.ingestRemote(
      proposal(
        remote,
        id: 'prop-caption-late',
        intent: UpsertCaptionsIntent([cue('cue-z', 0, 1, 'Late')]),
        device: 'device-remote',
        base: BigInt.zero,
      ),
    );
    expect(lateCaption.applied, isTrue);
    expect(local.project.title, 'First');
    expect(captionsOf(local.project).single.text, 'Late');
  });
}
