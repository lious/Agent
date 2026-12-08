import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/collab_peer_sync_ops.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final ns = Namespace('studio', 'local', 'collab-sync-ops');
late Directory certificates;

Future<void> openssl(List<String> args) async {
  final result = await Process.run(
    'openssl',
    args,
    workingDirectory: certificates.path,
  );
  if (result.exitCode != 0) throw StateError('${result.stderr}');
}

String certPath(String name) => '${certificates.path}/$name.pem';
String fingerprint(String name) {
  final pem = File(certPath(name))
      .readAsLinesSync()
      .where((l) => !l.startsWith('-----'))
      .join();
  return sha256.convert(base64.decode(pem)).toString();
}

SecurityContext clientContext(String name) {
  final c = SecurityContext(withTrustedRoots: false);
  c.setTrustedCertificates(certPath('ca'));
  c.useCertificateChain(certPath(name));
  c.usePrivateKey('${certificates.path}/$name.key');
  return c;
}

Future<void> makeCertificates() async {
  certificates = Directory.systemTemp.createTempSync('studio-sync-ops-');
  await openssl([
    'req', '-x509', '-newkey', 'rsa:2048', '-nodes',
    '-keyout', 'ca.key', '-out', 'ca.pem',
    '-subj', '/CN=CA', '-days', '1',
  ]);
  for (final name in ['server', 'alpha']) {
    await openssl([
      'req', '-newkey', 'rsa:2048', '-nodes',
      '-keyout', '$name.key', '-out', '$name.csr',
      '-subj', '/CN=$name',
    ]);
    File('${certificates.path}/$name.ext').writeAsStringSync(
      'basicConstraints=CA:FALSE\nkeyUsage=digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth,clientAuth\nsubjectAltName=IP:127.0.0.1,DNS:localhost\n',
    );
    await openssl([
      'x509', '-req', '-in', '$name.csr',
      '-CA', 'ca.pem', '-CAkey', 'ca.key', '-CAcreateserial',
      '-out', '$name.pem', '-days', '1', '-extfile', '$name.ext',
    ]);
  }
}

void main() {
  setUpAll(makeCertificates);
  tearDownAll(() {
    try {
      certificates.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('authorizeSubscribe + catchUp/proposal.get over real PeerTlsServer',
      () async {
    final dir = Directory.systemTemp.createTempSync('sync-ops-db-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final repo = DocumentRepository.open(
      '${dir.path}/db',
      ns,
      allowUnqualifiedSqliteForDevelopment: true,
    );
    repo.create(
      ProjectDocument.empty(namespace: ns, projectId: 'p', title: 't'),
    );
    final ledger = CollabLedger(namespace: 'n', projectId: 'p');
    final proposal = EditProposal(
      proposalId: 'prop-1',
      idempotencyKey: 'idem-1',
      actorDeviceId: 'host',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock.zero('host'),
      intent: const RenameTitleIntent('Hello'),
    );
    ledger.upsertProposal(
      proposal: proposal,
      lifecycle: ProposalLifecycle.pending,
    );
    ledger.noteProposalAvailable(proposal.proposalId);

    final ops = CollabPeerSyncOps(
      ledger: ledger,
      authorizedFingerprints: {fingerprint('alpha')},
    );
    final context = SecurityContext(withTrustedRoots: false)
      ..useCertificateChain(certPath('server'))
      ..usePrivateKey('${certificates.path}/server.key')
      ..setTrustedCertificates(certPath('ca'))
      ..setClientAuthorities(certPath('ca'));
    final server = await PeerTlsServer.bind(
      repository: repo,
      context: context,
      coordinatorBoot: 'boot',
      monotonicMs: () => 0,
      wallMs: () => DateTime.now().millisecondsSinceEpoch,
      inputsByHash: const {},
      authorizeSubscribe: (fp, body) async => ops.authorizeSubscribe(fp, body),
      handleSyncOperation: ops.handle,
    );
    addTearDown(server.close);

    final client = PeerTlsClient(
      context: clientContext('alpha'),
      endpoint: Uri.parse('https://127.0.0.1:${server.port}/studio/peer/v1'),
      serverFingerprint: fingerprint('server'),
    );
    addTearDown(client.close);

    final page = await client.send({
      'operation': 'sync.catchUp',
      'sinceSeq': 0,
    });
    expect(page['events'], isNotEmpty);

    final got = await client.send({
      'operation': 'proposal.get',
      'proposalId': 'prop-1',
    });
    expect((got['proposal'] as Map)['proposalId'], 'prop-1');

    final reader = await client.subscribe({
      'operation': 'subscribe',
      'grantId': 'g1',
      'permissionEpoch': 1,
    });
    await server.syncHub.publish(
      {
        'type': 'sync.event',
        'seq': 99,
        'kind': 'proposalAvailable',
        'refs': {'proposalId': 'prop-1'},
      },
      allow: (_) => true,
    );
    final frame = await reader.readJsonLine(
      timeout: const Duration(seconds: 5),
    );
    if (frame['type'] == 'sync.keepalive') {
      final next = await reader.readJsonLine(
        timeout: const Duration(seconds: 5),
      );
      expect(next['type'], 'sync.event');
    } else {
      expect(frame['type'], 'sync.event');
    }
    await reader.cancel();
  }, timeout: const Timeout(Duration(seconds: 60)));
}
