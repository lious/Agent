import 'dart:convert';

import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_io/collab_peer_sync_ops.dart';
import 'package:test/test.dart';

void main() {
  test('snapshot.get returns authorized chunk and denies stranger', () async {
    final book = CollabLedger(namespace: 'n', projectId: 'p');
    book.syncLog.append(kind: SyncEventKind.playEvent, refs: {'playEventId': 'e1'});
    book.syncLog.truncateWithSnapshot({
      'id': 'snap-big',
      'kind': 'collab-play-history',
      'visibilityGate': {'scope': 'public'},
      'proposals': {
        'p1': {'data': 'y' * (70 * 1024)},
      },
      'playEnvelopes': {},
    });
    final ops = CollabPeerSyncOps(
      ledger: book,
      authorizedFingerprints: {'peer-fp'},
    );

    final chunk = await ops.handle('peer-fp', {
      'operation': 'snapshot.get',
      'snapshotId': 'snap-big',
      'chunkIndex': 0,
    });
    expect(chunk!['type'], 'sync.snapshot.chunk');
    expect(chunk['snapshotId'], 'snap-big');
    expect(chunk['chunkIndex'], 0);
    expect(chunk['chunkCount'], greaterThan(1));
    expect(chunk['transferId'], isA<String>());
    final encoded = utf8.encode(jsonEncode(chunk));
    expect(encoded.length, lessThanOrEqualTo(64 * 1024));

    await expectLater(
      ops.handle('stranger-fp', {
        'operation': 'snapshot.get',
        'snapshotId': 'snap-big',
        'chunkIndex': 0,
      }),
      throwsA(isA<StudioException>()
          .having((e) => e.code, 'code', 'PEER_NOT_AUTHORIZED')),
    );
  });

  test('snapshot.get detects changed bytes for same transferId', () async {
    final book = CollabLedger(namespace: 'n', projectId: 'p');
    book.syncLog.append(kind: SyncEventKind.playEvent, refs: {'playEventId': 'e1'});
    book.syncLog.truncateWithSnapshot({
      'id': 'snap-big',
      'kind': 'collab-play-history',
      'visibilityGate': {'scope': 'public'},
      'proposals': {
        'p1': {'data': 'a' * (70 * 1024)},
      },
      'playEnvelopes': {},
    });
    final ops = CollabPeerSyncOps(
      ledger: book,
      authorizedFingerprints: {'peer-fp'},
    );

    final first = await ops.handle('peer-fp', {
      'operation': 'snapshot.get',
      'snapshotId': 'snap-big',
      'chunkIndex': 0,
    });
    final transferId = first!['transferId'] as String;
    expect(first['chunkCount'], greaterThan(1));

    book.syncLog.truncateWithSnapshot({
      'id': 'snap-big',
      'kind': 'collab-play-history',
      'visibilityGate': {'scope': 'public'},
      'proposals': {
        'p1': {'data': 'b' * (70 * 1024)},
      },
      'playEnvelopes': {},
    });

    await expectLater(
      ops.handle('peer-fp', {
        'operation': 'snapshot.get',
        'snapshotId': 'snap-big',
        'chunkIndex': 1,
        'transferId': transferId,
      }),
      throwsA(isA<StudioException>()
          .having((e) => e.code, 'code', 'SYNC_SNAPSHOT_CHANGED')),
    );
  });

  test('snapshot.get rejects unknown transferId', () async {
    final book = CollabLedger(namespace: 'n', projectId: 'p');
    book.syncLog.append(kind: SyncEventKind.playEvent, refs: {'playEventId': 'e1'});
    book.syncLog.truncateWithSnapshot({
      'id': 'snap-big',
      'kind': 'collab-play-history',
      'visibilityGate': {'scope': 'public'},
      'proposals': {
        'p1': {'data': 'y' * (40 * 1024)},
      },
      'playEnvelopes': {},
    });
    final ops = CollabPeerSyncOps(
      ledger: book,
      authorizedFingerprints: {'peer-fp'},
    );

    await expectLater(
      ops.handle('peer-fp', {
        'operation': 'snapshot.get',
        'snapshotId': 'snap-big',
        'chunkIndex': 0,
        'transferId': 'missing-transfer',
      }),
      throwsA(isA<StudioException>().having(
          (e) => e.code, 'code', 'SYNC_SNAPSHOT_TRANSFER_MISMATCH')),
    );
  });

  test('unauthorized snapshot.get drops saved transfers for requester', () async {
    final book = CollabLedger(namespace: 'n', projectId: 'p');
    book.syncLog.append(kind: SyncEventKind.playEvent, refs: {'playEventId': 'e1'});
    book.syncLog.truncateWithSnapshot({
      'id': 'snap-big',
      'kind': 'collab-play-history',
      'visibilityGate': {'scope': 'public'},
      'proposals': {
        'p1': {'data': 'y' * (70 * 1024)},
      },
      'playEnvelopes': {},
    });
    final ops = CollabPeerSyncOps(
      ledger: book,
      authorizedFingerprints: {'peer-fp'},
    );

    final first = await ops.handle('peer-fp', {
      'operation': 'snapshot.get',
      'snapshotId': 'snap-big',
      'chunkIndex': 0,
    });
    final transferId = first!['transferId'] as String;

    // Revoke authorization mid-transfer.
    ops.authorizedFingerprints = {};

    await expectLater(
      ops.handle('peer-fp', {
        'operation': 'snapshot.get',
        'snapshotId': 'snap-big',
        'chunkIndex': 1,
        'transferId': transferId,
      }),
      throwsA(isA<StudioException>()
          .having((e) => e.code, 'code', 'PEER_NOT_AUTHORIZED')),
    );

    // Restore auth: previous transfer must be gone (mismatch), not reuse stale bytes.
    ops.authorizedFingerprints = {'peer-fp'};
    await expectLater(
      ops.handle('peer-fp', {
        'operation': 'snapshot.get',
        'snapshotId': 'snap-big',
        'chunkIndex': 1,
        'transferId': transferId,
      }),
      throwsA(isA<StudioException>().having(
          (e) => e.code, 'code', 'SYNC_SNAPSHOT_TRANSFER_MISMATCH')),
    );
  });
}
