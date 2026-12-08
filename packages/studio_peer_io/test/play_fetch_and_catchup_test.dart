import 'dart:convert';

import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_io/collab_peer_sync_ops.dart';
import 'package:test/test.dart';

void main() {
  CollabLedger ledger() => CollabLedger(namespace: 'n', projectId: 'p');

  test('play.deliver persists envelope and play.get rechecks scope', () async {
    final book = ledger();
    final ops = CollabPeerSyncOps(
      ledger: book,
      authorizedFingerprints: {'peer-fp'},
      localHostFingerprint: 'host-fp',
      playScopesByFingerprint: {
        'peer-fp': {'public', 'crew.confidential'},
      },
      playDeliver: (fp, body) async => {
        'accepted': true,
        'envelope': Map<String, Object?>.from(body['envelope'] as Map),
      },
    );
    final delivered = await ops.handle('host-fp', {
      'operation': 'play.deliver',
      'envelope': {
        'sessionId': 'crew-local',
        'seq': 1,
        'senderDeviceId': 'host-device',
        'kind': 'event',
        'scope': 'crew.confidential',
        'payload': {'secret': 'yes'},
      },
    });
    final playEventId = delivered!['playEventId'] as String;
    expect(book.playEnvelopeById(playEventId), isNotNull);
    expect(
      book.syncLog.events.single.kind,
      SyncEventKind.playEvent,
    );

    final got = await ops.handle('peer-fp', {
      'operation': 'play.get',
      'playEventId': playEventId,
    });
    expect((got!['envelope'] as Map)['payload'], {'secret': 'yes'});

    final stranger = CollabPeerSyncOps(
      ledger: book,
      authorizedFingerprints: {'other-fp'},
      playScopesByFingerprint: const {},
    );
    await expectLater(
      stranger.handle('other-fp', {
        'operation': 'play.get',
        'playEventId': playEventId,
      }),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'PLAY_SCOPE_DENIED',
        ),
      ),
    );
  });

  test('catch-up includes play events only when requester may see scope',
      () async {
    final book = ledger();
    final ops = CollabPeerSyncOps(
      ledger: book,
      authorizedFingerprints: {'mapped-fp', 'unmapped-fp'},
      localHostFingerprint: 'host-fp',
      playScopesByFingerprint: {
        'mapped-fp': {'crew.confidential'},
      },
      playDeliver: (fp, body) async => {
        'accepted': true,
        'envelope': Map<String, Object?>.from(body['envelope'] as Map),
      },
    );
    await ops.handle('host-fp', {
      'operation': 'play.deliver',
      'envelope': {
        'sessionId': 'crew-local',
        'seq': 2,
        'senderDeviceId': 'host-device',
        'kind': 'event',
        'scope': 'crew.confidential',
        'payload': {'x': 1},
      },
    });
    await ops.handle('host-fp', {
      'operation': 'play.deliver',
      'envelope': {
        'sessionId': 'crew-local',
        'seq': 3,
        'senderDeviceId': 'host-device',
        'kind': 'event',
        'scope': 'public',
        'payload': {'y': 2},
      },
    });

    final mapped = await ops.handle('mapped-fp', {
      'operation': 'sync.catchUp',
      'sinceSeq': 0,
    });
    final mappedKinds = [
      for (final e in mapped!['events'] as List)
        (e as Map)['kind'],
    ];
    expect(mappedKinds, containsAll(['playEvent', 'playEvent']));

    final unmapped = await ops.handle('unmapped-fp', {
      'operation': 'sync.catchUp',
      'sinceSeq': 0,
    });
    final unmappedEvents = unmapped!['events'] as List;
    expect(unmappedEvents, hasLength(1));
    expect((unmappedEvents.single as Map)['refs']['scope'], 'public');
  });

  test('oversized play push carries playEventId for later play.get', () async {
    final book = ledger();
    final huge = 'x' * (70 * 1024);
    final ops = CollabPeerSyncOps(
      ledger: book,
      authorizedFingerprints: {'peer-fp'},
      localHostFingerprint: 'host-fp',
      playDeliver: (fp, body) async => {
        'accepted': true,
        'envelope': Map<String, Object?>.from(body['envelope'] as Map),
      },
    );
    final envelope = {
      'sessionId': 'crew-local',
      'seq': 9,
      'senderDeviceId': 'host-device',
      'kind': 'event',
      'scope': 'public',
      'payload': {'blob': huge},
    };
    final playEventId = playEventIdForEnvelope(envelope);
    final frame = buildPlayPushFrame(envelope, playEventId: playEventId);
    expect(frame['kind'], 'play.event');
    expect((frame['refs'] as Map)['playEventId'], playEventId);
    expect(
      utf8.encode('${jsonEncode(frame)}\n').length,
      lessThanOrEqualTo(syncFrameMaxBytes),
    );

    await ops.handle('host-fp', {
      'operation': 'play.deliver',
      'envelope': envelope,
    });
    final got = await ops.handle('peer-fp', {
      'operation': 'play.get',
      'playEventId': playEventId,
    });
    expect((got!['envelope'] as Map)['payload'], {'blob': huge});
  });

  test('ledger snapshot restores play envelopes without store v10', () async {
    final snaps = <CollabLedgerSnapshot>[];
    final book = CollabLedger(
      namespace: 'n',
      projectId: 'p',
      onFlush: (s) async => snaps.add(s),
      flushInterval: Duration.zero,
      flushBatchSize: 1,
    );
    book.upsertPlayEnvelope(
      playEventId: 'play-1',
      envelope: {
        'sessionId': 's',
        'seq': 1,
        'scope': 'public',
        'kind': 'event',
        'payload': const {},
      },
    );
    book.notePlayEvent(playEventId: 'play-1', scope: 'public');
    await book.flushIfNeeded(force: true);
    expect(snaps, isNotEmpty);
    expect(snaps.last.toJson()['schemaVersion'], 1);

    final restored = CollabLedger(namespace: 'n', projectId: 'p');
    restored.restore(snaps.last);
    expect(restored.playEnvelopeById('play-1'), isNotNull);
    expect(restored.syncLog.events.single.refs['playEventId'], 'play-1');
  });
}
