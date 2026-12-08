import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final ns = Namespace('studio', 'local', 'subscribe-devices');
late Directory certificates;

Future<void> openssl(List<String> args) async {
  final result = await Process.run(
    'openssl',
    args,
    workingDirectory: certificates.path,
  );
  if (result.exitCode != 0) {
    throw StateError('OpenSSL failed: ${result.stderr}');
  }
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
  certificates = Directory.systemTemp.createTempSync('studio-sub-');
  await Process.run('chmod', ['700', certificates.path]);
  await openssl([
    'req',
    '-x509',
    '-newkey',
    'rsa:2048',
    '-nodes',
    '-keyout',
    'ca.key',
    '-out',
    'ca.pem',
    '-subj',
    '/CN=EphemeralTestCA',
    '-days',
    '1',
  ]);
  for (final name in ['server', 'alpha']) {
    await openssl([
      'req',
      '-newkey',
      'rsa:2048',
      '-nodes',
      '-keyout',
      '$name.key',
      '-out',
      '$name.csr',
      '-subj',
      '/CN=$name',
    ]);
    File('${certificates.path}/$name.ext').writeAsStringSync(
      'basicConstraints=CA:FALSE\nkeyUsage=digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth,clientAuth\nsubjectAltName=IP:127.0.0.1,DNS:localhost\n',
    );
    await openssl([
      'x509',
      '-req',
      '-in',
      '$name.csr',
      '-CA',
      'ca.pem',
      '-CAkey',
      'ca.key',
      '-CAcreateserial',
      '-out',
      '$name.pem',
      '-days',
      '1',
      '-extfile',
      '$name.ext',
    ]);
    await Process.run('chmod', ['600', '${certificates.path}/$name.key']);
  }
}

void main() {
  setUpAll(makeCertificates);
  tearDownAll(() {
    try {
      certificates.deleteSync(recursive: true);
    } catch (_) {}
  });

  test(
    'subscribe streams newline frames and does not close immediately',
    () async {
    final dir = Directory.systemTemp.createTempSync('studio-sub-db-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final repo = DocumentRepository.open(
      '${dir.path}/db',
      ns,
      allowUnqualifiedSqliteForDevelopment: true,
    );
    repo.create(
      ProjectDocument.empty(namespace: ns, projectId: 'p', title: 'local'),
    );

    final context = SecurityContext(withTrustedRoots: false)
      ..useCertificateChain(certPath('server'))
      ..usePrivateKey('${certificates.path}/server.key')
      ..setTrustedCertificates(certPath('ca'))
      ..setClientAuthorities(certPath('ca'));

    final server = await PeerTlsServer.bind(
      repository: repo,
      context: context,
      coordinatorBoot: 'boot-1',
      monotonicMs: () => 0,
      wallMs: () => DateTime.now().millisecondsSinceEpoch,
      inputsByHash: const {},
      authorizeSubscribe: (fp, body) async => fp == fingerprint('alpha'),
    );
    addTearDown(server.close);

    final client = PeerTlsClient(
      context: clientContext('alpha'),
      endpoint: Uri.parse('https://127.0.0.1:${server.port}/studio/peer/v1'),
      serverFingerprint: fingerprint('server'),
    );
    addTearDown(client.close);

    final reader = await client.subscribe({
      'operation': 'subscribe',
      'grantId': 'g1',
      'permissionEpoch': 1,
    });
    expect(server.syncHub.activeCount, 1);

    await server.syncHub.publish(
      {
        'type': 'sync.event',
        'seq': 1,
        'kind': 'proposalAvailable',
        'refs': {'proposalId': 'p1'},
      },
      allow: (_) => true,
    );

    final frame = await reader.readJsonLine(
      timeout: const Duration(seconds: 5),
    );
    // May receive keepalive first if timer fired; accept either.
    if (frame['type'] == 'sync.keepalive') {
      final next = await reader.readJsonLine(
        timeout: const Duration(seconds: 5),
      );
      expect(next['type'], 'sync.event');
      expect(next['seq'], 1);
    } else {
      expect(frame['type'], 'sync.event');
      expect(frame['seq'], 1);
    }

    await reader.cancel();
    await server.syncHub.revokeFingerprint(fingerprint('alpha'));
    expect(server.syncHub.activeCount, 0);
  },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
