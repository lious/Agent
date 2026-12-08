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

final ns = Namespace('studio', 'local', 'play-deliver');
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
  certificates = Directory.systemTemp.createTempSync('studio-play-deliver-');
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

  test('same-machine TLS play.deliver validates then publishes to other subscriber',
      () async {
    final dir = Directory.systemTemp.createTempSync('play-deliver-db-');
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
    var delivered = 0;
    final ops = CollabPeerSyncOps(
      ledger: ledger,
      authorizedFingerprints: {fingerprint('alpha'), fingerprint('beta')},
      playDeliver: (fp, body) async {
        delivered++;
        expect(body['operation'], 'play.deliver');
        final env = Map<String, Object?>.from(body['envelope'] as Map);
        return {'accepted': true, 'envelope': env};
      },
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

    final beta = PeerTlsClient(
      context: clientContext('beta'),
      endpoint: Uri.parse('https://127.0.0.1:${server.port}/studio/peer/v1'),
      serverFingerprint: fingerprint('server'),
    );
    addTearDown(beta.close);
    final reader = await beta.subscribe({
      'operation': 'subscribe',
      'grantId': 'g',
      'permissionEpoch': 1,
    });

    final alpha = PeerTlsClient(
      context: clientContext('alpha'),
      endpoint: Uri.parse('https://127.0.0.1:${server.port}/studio/peer/v1'),
      serverFingerprint: fingerprint('server'),
    );
    addTearDown(alpha.close);

    final envelope = {
      'sessionId': 'crew-local',
      'seq': 1,
      'kind': 'event',
      'payload': {'kind': 'host.heartbeat'},
    };
    final response = await alpha.send({
      'operation': 'play.deliver',
      'envelope': envelope,
    });
    expect(response['accepted'], isTrue);
    expect(delivered, 1);

    final frame = await reader.readJsonLine(timeout: const Duration(seconds: 5));
    expect(frame['type'], 'sync.event');
    expect(frame['kind'], 'play.envelope');
    expect(frame['envelope'], isA<Map>());
    expect((frame['envelope'] as Map)['sessionId'], 'crew-local');
  });
}
