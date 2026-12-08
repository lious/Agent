import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/peer_guide_connect.dart';
import 'package:studio_peer_io/peer_invite.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final ns = Namespace('studio', 'local', 'guide-live');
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
  certificates = Directory.systemTemp.createTempSync('studio-guide-live-');
  await Process.run('chmod', ['700', certificates.path]);
  await openssl([
    'req', '-x509', '-newkey', 'rsa:2048', '-nodes',
    '-keyout', 'ca.key', '-out', 'ca.pem',
    '-subj', '/CN=EphemeralTestCA', '-days', '1',
  ]);
  for (final name in ['server', 'client']) {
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

  Future<PeerTlsServer> bindServer() async {
    final dir = Directory.systemTemp.createTempSync('guide-live-db-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final repo = DocumentRepository.open(
      '${dir.path}/db',
      ns,
      allowUnqualifiedSqliteForDevelopment: true,
    );
    repo.create(
      ProjectDocument.empty(namespace: ns, projectId: 'p', title: 't'),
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
    );
    addTearDown(server.close);
    return server;
  }

  test('guide observe against real PeerTlsServer reads cert without app data',
      () async {
    final server = await bindServer();
    final session = await PeerGuideConnector.observe(
      host: '127.0.0.1',
      port: server.port,
    );
    expect(session.observedFingerprint, fingerprint('server'));
    expect(session.maySendApplicationData, isFalse);
    session.confirmFingerprint(fingerprint('server'));
    expect(session.maySendApplicationData, isTrue);
    final taken = session.takeConfirmedCertificateAndDiscard();
    expect(taken?['fingerprint'], fingerprint('server'));
    expect(session.maySendApplicationData, isFalse);
  });

  test('guide observe may present client cert to PeerTlsServer', () async {
    final server = await bindServer();
    final session = await PeerGuideConnector.observe(
      host: '127.0.0.1',
      port: server.port,
      clientContext: clientContext('client'),
    );
    expect(session.observedFingerprint, fingerprint('server'));
    expect(session.confirmed, isFalse);
    expect(session.maySendApplicationData, isFalse);
  });
}
