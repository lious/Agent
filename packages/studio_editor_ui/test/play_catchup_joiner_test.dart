import 'package:flutter_test/flutter_test.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_editor_ui/collab_peer_sync_bridge.dart';
import 'package:studio_play/studio_play.dart';

EditorCollabEditController _controller() {
  final port = MemoryProjectCommandPort(
    ProjectDocument.empty(
      namespace: Namespace('studio', 'local', 'catchup'),
      projectId: 'c',
      title: 'C',
    ),
  );
  return EditorCollabEditController(
    port: ProjectCommandCollabPort(port),
    deviceId: 'joiner',
  );
}

Map<String, Object?> _envelope() {
  final session = PlaySession.crew(
    id: 'crew-local',
    namespace: Namespace('studio', 'local', 'play'),
    hostPersonId: 'host-person',
    hostDeviceId: 'host-device',
  );
  final lan = PlayLanEndpoint(
    session: session,
    deviceId: session.hostDeviceId,
    personId: session.hostPersonId,
    grantId: session.hostGrantId,
  );
  return lan
      .compose(
        kind: PlayLanMessageKind.event,
        payload: {'kind': 'missed-while-disconnected'},
        sentAtMs: 10,
      )
      .toJson();
}

void main() {
  test('joiner catch-up fetches missed play event and does not ingest it as proposal',
      () async {
    final envelope = _envelope();
    final delivered = <Map<String, Object?>>[];
    final controller = _controller();
    var playGets = 0;
    controller.attachPeerSync(
      catchUp: (since) async {
        expect(since, 0);
        return [
          {
            'type': 'sync.event',
            'seq': 4,
            'kind': 'playEvent',
            'refs': {'playEventId': 'play-crew-local-host-device-1'},
          },
          {
            'type': 'sync.event',
            'seq': 5,
            'kind': 'play.snapshot.hint',
            'refs': {'playEventId': 'play-crew-local-host-device-1'},
          },
        ];
      },
      fetchPlayById: (id) async {
        playGets++;
        expect(id, 'play-crew-local-host-device-1');
        return envelope;
      },
      onPlayEnvelope: delivered.add,
    );

    final outcome = await controller.receiveNextRemote();
    expect(outcome, isNull);
    expect(playGets, 2);
    expect(delivered, hasLength(2));
    expect(delivered.first['payload'], {'kind': 'missed-while-disconnected'});
    expect(controller.remoteInbox, isEmpty);
    expect(controller.lastCatchUpSeq, 5);
  });

  test('PLAY_SCOPE_DENIED skips that play event and still reads later pages frames',
      () async {
    final envelope = _envelope();
    final delivered = <Map<String, Object?>>[];
    final controller = _controller();
    controller.attachPeerSync(
      catchUp: (since) async => [
        {
          'type': 'sync.event',
          'seq': 1,
          'kind': 'play.event',
          'refs': {'playEventId': 'denied'},
        },
        {
          'type': 'sync.event',
          'seq': 2,
          'kind': 'playSnapshotHint',
          'refs': {'playEventId': 'allowed'},
        },
      ],
      fetchPlayById: (id) async {
        if (id == 'denied') {
          throw const StudioException('PLAY_SCOPE_DENIED');
        }
        return envelope;
      },
      onPlayEnvelope: delivered.add,
    );

    await controller.pullCatchUpGaps();
    expect(delivered, hasLength(1));
    expect(controller.remoteInbox, isEmpty);
    expect(controller.lastCatchUpSeq, 2);
  });

  test('play fetch failure does not advance watermark past the failed frame',
      () async {
    final controller = _controller();
    controller.attachPeerSync(
      catchUp: (since) async => [
        {
          'type': 'sync.event',
          'seq': 7,
          'kind': 'playEvent',
          'refs': {'playEventId': 'later-page'},
        },
        {
          'type': 'sync.event',
          'seq': 8,
          'kind': 'proposalAvailable',
          'refs': {'proposalId': 'p1'},
        },
      ],
      fetchPlayById: (id) async {
        throw const StudioException('DIRECT_UNREACHABLE');
      },
    );
    await controller.pullCatchUpGaps();
    expect(controller.lastCatchUpSeq, 0);
    expect(controller.remoteInbox, isEmpty);
  });

  test('bridge queues play envelope until presentation listener attaches', () {
    final bridge = CollabPeerSyncBridge();
    final envelope = _envelope();
    bridge.deliverPlayEnvelope(envelope);
    final got = <Map<String, Object?>>[];
    bridge.setPlayEnvelopeListener(got.add);
    expect(got, hasLength(1));
    expect(got.single['sessionId'], envelope['sessionId']);
  });
}
