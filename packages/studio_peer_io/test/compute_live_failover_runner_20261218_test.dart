import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/compute_session.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final _ns = Namespace('studio', 'local', 'failover-test');

Future<Directory> _makeLoopbackCertificates() async {
  final dir = Directory.systemTemp.createTempSync('studio-failover-tls-');
  await Process.run('chmod', ['700', dir.path]);

  Future<void> openssl(List<String> args) async {
    final res = await Process.run('openssl', args, workingDirectory: dir.path);
    if (res.exitCode != 0) {
      throw StateError('openssl failed: ${res.stderr}');
    }
  }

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
    '/CN=FailoverTestCA',
    '-days',
    '1',
  ]);
  for (final name in ['server', 'worker']) {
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
    File('${dir.path}/$name.ext').writeAsStringSync(
      'basicConstraints=CA:FALSE\n'
      'keyUsage=digitalSignature,keyEncipherment\n'
      'extendedKeyUsage=serverAuth,clientAuth\n'
      'subjectAltName=IP:127.0.0.1,DNS:localhost\n',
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
    await Process.run('chmod', ['600', '${dir.path}/$name.key']);
  }
  await Process.run('chmod', ['600', '${dir.path}/ca.key']);
  return dir;
}

String _certFingerprint(Directory dir, String name) {
  final pem = File('${dir.path}/$name.pem')
      .readAsLinesSync()
      .where((l) => !l.startsWith('-----'))
      .join();
  return sha256.convert(base64.decode(pem)).toString();
}

SecurityContext _tlsContext(Directory dir, String name) {
  final ctx = SecurityContext(withTrustedRoots: false);
  ctx.setTrustedCertificates('${dir.path}/ca.pem');
  ctx.useCertificateChain('${dir.path}/$name.pem');
  ctx.usePrivateKey('${dir.path}/$name.key');
  return ctx;
}

({Directory dir, DocumentRepository repo, ComputeSessionCoordinator coordinator})
_createCoordinator(String sessionId) {
  final dir = Directory.systemTemp.createTempSync('studio-failover-db-');
  final repo = DocumentRepository.open(
    '${dir.path}/db',
    _ns,
    allowUnqualifiedSqliteForDevelopment: Platform.environment['CI'] == 'true',
  );
  repo.create(
    ProjectDocument.empty(
      namespace: _ns,
      projectId: 'proj-failover',
      title: 'Failover Live Test',
    ),
  );
  final coordinator = ComputeSessionCoordinator(
    repo,
    'proj-failover',
    id: sessionId,
  );
  return (dir: dir, repo: repo, coordinator: coordinator);
}

Future<int> _closedLoopbackPort() async {
  final sock = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = sock.port;
  await sock.close();
  return port;
}

Map<String, Object?> _validPeerAdv({
  String peerId = 'peer-loopback-1',
  bool directRtcAvailable = false,
}) => <String, Object?>{
  'schema': 'studio.hwCodecCapability.v1',
  'peerId': peerId,
  'platform': 'linux',
  'directRtcAvailable': directRtcAvailable,
  'gplBlocked': false,
  'availableHardwareCodecs': <String>['h264_vaapi'],
};

void main() {
  test(
    'T1: online loopback mTLS peer executes on peer without fallback and emits canonical snapshot',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-failover-ok');
      PeerTlsClient? client;
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      final events = <Map<String, Object?>>[];
      final sub = emitter.liveEvents.listen(events.add);

      addTearDown(() async {
        await sub.cancel();
        await emitter.close();
        client?.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        if (certs.existsSync()) certs.deleteSync(recursive: true);
      });

      final workerFp = _certFingerprint(certs, 'worker');
      final serverFp = _certFingerprint(certs, 'server');
      final serverPem = File('${certs.path}/server.pem').readAsStringSync();

      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-linux-1',
        nodes: const {'digest-0'},
      );
      final port = await rig.coordinator.listen(
        _tlsContext(certs, 'server'),
        InternetAddress.loopbackIPv4,
      );
      final invite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$port/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      client = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$port/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );

      emitter.registerPeerCapabilityAndEmit(_validPeerAdv());
      final outcome = await runner.runPeerDigestWithLocalFallback(
        client,
        invite,
        'digest-0',
        operationId: 'op-peer-ok-1',
        peerId: 'peer-loopback-1',
      );
      await Future<void>.delayed(Duration.zero);

      expect(outcome.executedOnPeer, isTrue);
      expect(outcome.fellBackToLocal, isFalse);
      expect(outcome.nodeId, 'digest-0');
      expect(outcome.digest, isNotEmpty);
      expect(outcome.peerFailureCode, isNull);
      expect(outcome.snapshot.completedJobs, 1);
      expect(outcome.snapshot.directRtcAvailable, isFalse);

      final json = outcome.toJson();
      expect(json['executedOnPeer'], isTrue);
      expect(json['fellBackToLocal'], isFalse);
      expect(json['directRtcAvailable'], isFalse);
      expect(events.last['completedJobs'], 1);
      expect(events.last['directRtcAvailable'], isFalse);
    },
  );

  test(
    'T2: peer TLS transport failure marks peer offline, falls back to local execution in same session, and emits snapshots',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-failover-fb');
      PeerTlsClient? client;
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      final events = <Map<String, Object?>>[];
      final sub = emitter.liveEvents.listen(events.add);

      addTearDown(() async {
        await sub.cancel();
        await emitter.close();
        client?.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        if (certs.existsSync()) certs.deleteSync(recursive: true);
      });

      final workerFp = _certFingerprint(certs, 'worker');
      final serverFp = _certFingerprint(certs, 'server');
      final serverPem = File('${certs.path}/server.pem').readAsStringSync();

      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-linux-2',
        nodes: const {'digest-0'},
      );
      final deadPort = await _closedLoopbackPort();
      final invite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      client = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );

      emitter.registerPeerCapabilityAndEmit(_validPeerAdv());

      final outcome = await runner.runPeerDigestWithLocalFallback(
        client,
        invite,
        'digest-0',
        operationId: 'op-peer-drop-1',
        peerId: 'peer-loopback-1',
      );
      await Future<void>.delayed(Duration.zero);

      expect(outcome.executedOnPeer, isFalse);
      expect(outcome.fellBackToLocal, isTrue);
      expect(outcome.attemptedPeerId, 'peer-loopback-1');
      expect(outcome.peerFailureCode, 'DIRECT_UNREACHABLE');
      expect(outcome.peerFailureMessage, isNotEmpty);
      expect(outcome.digest, isNotEmpty);
      expect(outcome.snapshot.executionMode, 'localFallback');
      expect(outcome.snapshot.availableRemoteWorkerCount, 0);
      expect(outcome.snapshot.peerCapabilities['peer-loopback-1']?.online, isFalse);
      expect(outcome.snapshot.completedJobs, 1);
      expect(outcome.snapshot.directRtcAvailable, isFalse);
      expect(events.last['executionMode'], 'localFallback');
      expect(events.last['completedJobs'], 1);
    },
  );

  test(
    'T3: allowLocalFallback=false and invalid arguments fail closed without local fallback',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-failover-closed');
      PeerTlsClient? client;
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);

      addTearDown(() async {
        await emitter.close();
        client?.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        if (certs.existsSync()) certs.deleteSync(recursive: true);
      });

      final workerFp = _certFingerprint(certs, 'worker');
      final serverFp = _certFingerprint(certs, 'server');
      final serverPem = File('${certs.path}/server.pem').readAsStringSync();
      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-linux-3',
        nodes: const {'digest-0'},
      );
      final deadPort = await _closedLoopbackPort();
      final invite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      client = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );

      await expectLater(
        runner.runPeerDigestWithLocalFallback(
          client,
          invite,
          '   ',
          operationId: 'op-1',
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'INVALID_ARGUMENT',
          ),
        ),
      );
      await expectLater(
        runner.runPeerDigestWithLocalFallback(
          client,
          invite,
          'digest-0',
          operationId: '',
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'INVALID_ARGUMENT',
          ),
        ),
      );

      await expectLater(
        runner.runPeerDigestWithLocalFallback(
          client,
          invite,
          'digest-0',
          operationId: 'op-no-fallback',
          peerId: 'peer-loopback-1',
          allowLocalFallback: false,
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'DIRECT_UNREACHABLE')),
      );
      expect(bridge.snapshot.completedJobs, 0);
    },
  );

  test(
    'T4: recoverSession restores committed node progress into live emitter and rejects forged directRtcAvailable=true fail-closed',
    () async {
      final rig = _createCoordinator('sess-recover-1');
      ComputeLiveFailoverRunner? recoveredRunner;

      addTearDown(() async {
        await recoveredRunner?.emitter.close();
        await recoveredRunner?.emitter.bridge.coordinator.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      final ownerFp = sha256.convert(utf8.encode('owner-fp-recover-01')).toString();
      rig.coordinator.enableRecovery(ownerFp);
      await rig.coordinator.runLocalNode('digest-0');
      final planHash = rig.coordinator.plan.hash;
      await rig.coordinator.close();

      // Forged directRtcAvailable: true must fail closed with DIRECT_RTC_POLICY_DISABLED.
      await expectLater(
        ComputeLiveFailoverRunner.recoverSession(
          rig.repo,
          'proj-failover',
          sessionId: 'sess-recover-1',
          planHash: planHash,
          ownerFingerprint: ownerFp,
          peerCapabilityAdvertisements: <Map<String, Object?>>[
            _validPeerAdv(directRtcAvailable: true),
          ],
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'DIRECT_RTC_POLICY_DISABLED',
          ),
        ),
      );

      // Valid recovery restores committed digest-0 and exposes live emitter snapshot.
      recoveredRunner = await ComputeLiveFailoverRunner.recoverSession(
        rig.repo,
        'proj-failover',
        sessionId: 'sess-recover-1',
        planHash: planHash,
        ownerFingerprint: ownerFp,
        peerCapabilityAdvertisements: <Map<String, Object?>>[
          _validPeerAdv(directRtcAvailable: false),
        ],
      );

      expect(recoveredRunner.emitter.bridge.snapshot.sessionId, 'sess-recover-1');
      expect(recoveredRunner.emitter.bridge.snapshot.completedJobs, 1);
      expect(recoveredRunner.emitter.bridge.snapshot.connectedPeerCount, 1);
      expect(recoveredRunner.emitter.bridge.snapshot.directRtcAvailable, isFalse);
      expect(recoveredRunner.emitter.latestEvent['completedJobs'], 1);
      expect(recoveredRunner.emitter.latestEvent['directRtcAvailable'], isFalse);
    },
  );
}
