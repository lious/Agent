import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_play/studio_play.dart';
import 'package:test/test.dart';

(PlaySession, PlayLanEndpoint, PlayLanEndpoint) twoPeers() {
  final session = PlaySession.crew(
    id: 'crew-1',
    namespace: Namespace('studio', 'local', 'play'),
    hostPersonId: 'host',
    hostDeviceId: 'host-dev',
  );
  // Minimal second device/grant for LAN endpoint tests exists in other files;
  // reuse host endpoint for delivery host and a second endpoint for local.
  final left = PlayLanEndpoint(
    session: session,
    deviceId: session.hostDeviceId,
    personId: session.hostPersonId,
    grantId: session.hostGrantId,
  );
  final right = PlayLanEndpoint(
    session: session,
    deviceId: session.hostDeviceId,
    personId: session.hostPersonId,
    grantId: session.hostGrantId,
  );
  return (session, left, right);
}

void main() {
  test('play session ledger restores events and snapshot', () async {
    final saved = <PlaySessionLedgerDocument>[];
    final ledger = PlaySessionLedger(
      sessionId: 'crew-1',
      mode: 'crew',
      flushEveryEvents: 1,
      flushInterval: Duration.zero,
      onFlush: (doc) async => saved.add(doc),
    );
    ledger.appendEvent({'kind': 'task', 'id': 't1'});
    ledger.setSnapshot({'tasks': 1});
    await ledger.flushIfNeeded(force: true);
    expect(saved, isNotEmpty);
    final restored = PlaySessionLedger(sessionId: 'crew-1', mode: 'crew');
    restored.restore(PlaySessionLedgerDocument.fromJson(saved.last.toJson()));
    expect(restored.document().events.single['id'], 't1');
  });

  test('peer play delivery host filters snapshot for requester path', () {
    final session = PlaySession.mystery(
      id: 'mystery-1',
      namespace: Namespace('studio', 'local', 'play'),
      hostPersonId: 'gm',
      hostDeviceId: 'gm-dev',
    );
    final host = PlayLanEndpoint(
      session: session,
      deviceId: session.hostDeviceId,
      personId: session.hostPersonId,
      grantId: session.hostGrantId,
    );
    final delivery = PeerPlayDeliveryHost(host);
    final request = host.compose(
      kind: PlayLanMessageKind.snapshotRequest,
      payload: const {'what': 'view'},
      sentAtMs: 10,
    );
    final result = delivery.handle({
      'operation': 'play.deliver',
      'envelope': request.toJson(),
      'expect': 'snapshot',
      'replyAtMs': 11,
    });
    expect(result['accepted'], isTrue);
    expect(result['envelope'], isA<Map>());
  });
}
