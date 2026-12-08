import 'package:flutter_test/flutter_test.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_web/web_sidecars.dart';

void main() {
  test('injectable web collab/play sidecars round-trip like localStorage',
      () async {
    final values = <String, String>{};
    final collab = WebCollabLedgerStore(
      prefix: 'test.collab.ledger',
      getItem: (k) => values[k],
      setItem: (k, v) => values[k] = v,
    );
    final play = WebPlaySessionStore(
      prefix: 'test.play.session',
      getItem: (k) => values[k],
      setItem: (k, v) => values[k] = v,
    );
    final log = SyncEventLog()
      ..append(
        kind: SyncEventKind.proposalAvailable,
        refs: {'proposalId': 'pw1'},
      );
    final snap = CollabLedgerSnapshot(
      namespace: '["studio","local","web"]',
      projectId: 'draft-web-1',
      proposals: {
        'pw1': {
          'proposal': {'proposalId': 'pw1'},
          'lifecycle': 'pending',
        },
      },
      audit: const [],
      syncLog: log,
      persisted: true,
    );
    await collab.write(snap);
    final loaded = await collab.read(snap.namespace, snap.projectId);
    expect(loaded?.proposals['pw1'], isNotNull);
    expect(loaded?.syncLog.events, isNotEmpty);

    await play.write('crew-1', {'kind': 'crew', 'turn': 2});
    final session = await play.read('crew-1');
    expect(session?['kind'], 'crew');
    expect(session?['turn'], 2);
  });
}
