import 'dart:convert';

import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

void main() {
  test('push frames never inline proposal bodies and stay under 64KiB', () {
    final log = SyncEventLog();
    final event = log.append(
      kind: SyncEventKind.proposalAvailable,
      refs: {'proposalId': 'prop-1'},
    );
    final frame = event.toWireFrame();
    expect(frame.containsKey('proposal'), isFalse);
    expect(frame['refs'], {'proposalId': 'prop-1'});
    expect(utf8.encode(jsonEncode(frame)).length, lessThanOrEqualTo(syncFrameMaxBytes));
  });

  test('catch-up pages stay under 64KiB and paginate', () {
    final log = SyncEventLog();
    for (var i = 0; i < 200; i++) {
      log.append(
        kind: SyncEventKind.proposalAvailable,
        refs: {
          'proposalId': 'prop-$i',
          'pad': 'x' * 200,
        },
      );
    }
    final page1 = log.catchUp(sinceSeq: 0, visibleToRequester: (_) => true);
    expect(utf8.encode(jsonEncode(page1.toJson())).length,
        lessThanOrEqualTo(syncFrameMaxBytes));
    expect(page1.complete, isFalse);
    expect(page1.nextSinceSeq, isNotNull);
    final page2 = log.catchUp(
      sinceSeq: page1.nextSinceSeq!,
      visibleToRequester: (_) => true,
    );
    expect(page2.events, isNotEmpty);
    expect(utf8.encode(jsonEncode(page2.toJson())).length,
        lessThanOrEqualTo(syncFrameMaxBytes));
  });

  test('truncated snapshot returns ref when too large', () {
    final log = SyncEventLog();
    log.append(kind: SyncEventKind.leaseChanged, refs: {'leaseId': 'l1'});
    log.truncateWithSnapshot({
      'id': 'snap-1',
      'blob': 'y' * (70 * 1024),
    });
    final page = log.catchUp(sinceSeq: 0, visibleToRequester: (_) => true);
    expect(page.snapshotRef, isNotNull);
    expect(page.events, isEmpty);
  });

  test('collab ledger restores proposals and sync log without store v10', () async {
    final snaps = <CollabLedgerSnapshot>[];
    final ledger = CollabLedger(
      namespace: 'ns',
      projectId: 'proj',
      onFlush: (s) async => snaps.add(s),
      flushInterval: Duration.zero,
      flushBatchSize: 1,
    );
    final proposal = EditProposal(
      proposalId: 'prop-a',
      idempotencyKey: 'idem-a',
      actorDeviceId: 'dev-a',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock.zero('dev-a'),
      intent: const RenameTitleIntent('Hello'),
    );
    ledger.upsertProposal(
      proposal: proposal,
      lifecycle: ProposalLifecycle.pending,
    );
    ledger.noteProposalAvailable('prop-a');
    await ledger.flushIfNeeded(force: true);
    expect(snaps, isNotEmpty);
    expect(snaps.last.persisted, isTrue);

    final restored = CollabLedger(
      namespace: 'ns',
      projectId: 'proj',
    );
    restored.restore(CollabLedgerSnapshot.fromJson(snaps.last.toJson()));
    expect(restored.proposalBodyById('prop-a')?['proposalId'], 'prop-a');
    expect(restored.syncLog.events, isNotEmpty);
  });

  test('proposal body over 256KiB is rejected', () {
    final ledger = CollabLedger(namespace: 'ns', projectId: 'p');
    final huge = EditProposal(
      proposalId: 'prop-huge',
      idempotencyKey: 'idem-huge',
      actorDeviceId: 'dev',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock.zero('dev'),
      intent: RenameTitleIntent('t' * (300 * 1024)),
    );
    expect(
      () => ledger.upsertProposal(
        proposal: huge,
        lifecycle: ProposalLifecycle.pending,
      ),
      throwsA(isA<StudioException>()),
    );
  });
}
