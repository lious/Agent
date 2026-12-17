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

final ns = Namespace('studio', 'local', 'joiner-push');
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
  certificates = Directory.systemTemp.createTempSync('studio-joiner-push-');
  await openssl([
    'req', '-x509', '-newkey', 'rsa:2048', '-nodes',
    '-keyout', 'ca.key', '-out', 'ca.pem',
    '-subj', '/CN=CA', '-days', '1',
  ]);
  for (final name in ['server', 'alpha', 'beta']) {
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

  test('joiner subscribe receives host publish then proposal.get (no compute)',
      () async {
    final dir = Directory.systemTemp.createTempSync('joiner-push-db-');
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
      proposalId: 'push-1',
      idempotencyKey: 'idem-push-1',
      actorDeviceId: 'host',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock.zero('host'),
      intent: const RenameTitleIntent('From host'),
    );
    ledger.upsertProposal(
      proposal: proposal,
      lifecycle: ProposalLifecycle.pending,
    );
    final event = ledger.noteProposalAvailable(proposal.proposalId);

    final ops = CollabPeerSyncOps(
      ledger: ledger,
      authorizedFingerprints: {fingerprint('alpha'), fingerprint('beta')},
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
    ops.syncHub = server.syncHub;
    addTearDown(server.close);

    final joiner = PeerTlsClient(
      context: clientContext('alpha'),
      endpoint: Uri.parse('https://127.0.0.1:${server.port}/studio/peer/v1'),
      serverFingerprint: fingerprint('server'),
    );
    addTearDown(joiner.close);

    // Subscribe first — not after a compute task.
    final reader = await joiner.subscribe({
      'operation': 'subscribe',
      'grantId': 'collab',
      'permissionEpoch': 1,
    });

    await server.syncHub.publish(
      {
        'type': 'sync.event',
        'seq': event.seq,
        'kind': 'proposalAvailable',
        'refs': {'proposalId': 'push-1'},
      },
      allow: (sub) => sub.fingerprint == fingerprint('alpha'),
    );

    var frame = await reader.readJsonLine(timeout: const Duration(seconds: 5));
    if (frame['type'] == 'sync.keepalive') {
      frame = await reader.readJsonLine(timeout: const Duration(seconds: 5));
    }
    expect(frame['type'], 'sync.event');
    expect((frame['refs'] as Map)['proposalId'], 'push-1');

    final got = await joiner.send({
      'operation': 'proposal.get',
      'proposalId': 'push-1',
    });
    expect((got['proposal'] as Map)['proposalId'], 'push-1');
    await reader.cancel();
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('joiner proposal.push publishes ref to other subscribers only', () async {
    final dir = Directory.systemTemp.createTempSync('joiner-push2-db-');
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
    final ops = CollabPeerSyncOps(
      ledger: ledger,
      authorizedFingerprints: {fingerprint('alpha'), fingerprint('beta')},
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
    ops.syncHub = server.syncHub;
    addTearDown(server.close);

    final alpha = PeerTlsClient(
      context: clientContext('alpha'),
      endpoint: Uri.parse('https://127.0.0.1:${server.port}/studio/peer/v1'),
      serverFingerprint: fingerprint('server'),
    );
    final beta = PeerTlsClient(
      context: clientContext('beta'),
      endpoint: Uri.parse('https://127.0.0.1:${server.port}/studio/peer/v1'),
      serverFingerprint: fingerprint('server'),
    );
    addTearDown(alpha.close);
    addTearDown(beta.close);

    final betaReader = await beta.subscribe({
      'operation': 'subscribe',
      'grantId': 'g-beta',
      'permissionEpoch': 1,
    });

    final proposal = EditProposal(
      proposalId: 'from-alpha',
      idempotencyKey: 'idem-alpha',
      actorDeviceId: 'alpha',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock.zero('alpha'),
      intent: const RenameTitleIntent('Joiner title'),
    );
    final ack = await alpha.send({
      'operation': 'proposal.push',
      'proposal': proposal.toJson(),
    });
    expect(ack['accepted'], isTrue);

    var frame =
        await betaReader.readJsonLine(timeout: const Duration(seconds: 5));
    if (frame['type'] == 'sync.keepalive') {
      frame = await betaReader.readJsonLine(timeout: const Duration(seconds: 5));
    }
    expect(frame['type'], 'sync.event');
    expect((frame['refs'] as Map)['proposalId'], 'from-alpha');
    expect(ledger.proposalBodyById('from-alpha'), isNotNull);
    await betaReader.cancel();
  }, timeout: const Timeout(Duration(seconds: 60)));
}
