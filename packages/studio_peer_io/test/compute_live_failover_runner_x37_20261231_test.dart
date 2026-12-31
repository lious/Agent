import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/compute_session.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final _ns = Namespace('studio', 'local', 'x37-multi-failover');

Future<Directory> _makeLoopbackCertificates() async {
  final dir = Directory.systemTemp.createTempSync('studio-x37-tls-');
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
    '/CN=X37FailoverCA',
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
  final dir = Directory.systemTemp.createTempSync('studio-x37-db-');
  final repo = DocumentRepository.open(
    '${dir.path}/db',
    _ns,
    allowUnqualifiedSqliteForDevelopment: Platform.environment['CI'] == 'true',
  );
  repo.create(
    ProjectDocument.empty(
      namespace: _ns,
      projectId: 'proj-x37',
      title: 'X37 Multi-Peer Failover Test',
    ),
  );
  final coordinator = ComputeSessionCoordinator(
    repo,
    'proj-x37',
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

Map<String, Object?> _validPeerAdv(String peerId) => <String, Object?>{
  'schema': 'studio.hwCodecCapability.v1',
  'peerId': peerId,
  'platform': 'linux',
  'directRtcAvailable': false,
  'gplBlocked': false,
  'availableHardwareCodecs': <String>['h264_vaapi'],
};

void main() {
  test(
    'T1: primary healthy peer succeeds on first attempt without touching secondary peer',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-x37-t1');
      PeerTlsClient? clientA;
      PeerTlsClient? clientB;
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);

      addTearDown(() async {
        await emitter.close();
        clientA?.close();
        clientB?.close();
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
        deviceId: 'worker-x37-t1',
        nodes: const {'digest-0'},
      );
      final livePort = await rig.coordinator.listen(
        _tlsContext(certs, 'server'),
        InternetAddress.loopbackIPv4,
      );
      final deadPortB = await _closedLoopbackPort();

      final inviteA = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      final inviteB = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPortB/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      clientA = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      clientB = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPortB/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );

      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-primary'));
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-secondary'));

      final outcome = await runner.runMultiPeerDigestWithFailover(
        <ComputePeerFailoverCandidate>[
          ComputePeerFailoverCandidate(
            peerId: 'peer-primary',
            client: clientA,
            invite: inviteA,
          ),
          ComputePeerFailoverCandidate(
            peerId: 'peer-secondary',
            client: clientB,
            invite: inviteB,
          ),
        ],
        'digest-0',
        operationId: 'op-x37-t1',
      );

      expect(outcome.executedOnPeer, isTrue);
      expect(outcome.fellBackToLocal, isFalse);
      expect(outcome.attemptedPeerId, 'peer-primary');
      expect(outcome.succeededPeerId, 'peer-primary');
      expect(outcome.attempts, hasLength(1));
      expect(outcome.attempts.single.peerId, 'peer-primary');
      expect(outcome.attempts.single.operationId, 'op-x37-t1-attempt-1');
      expect(outcome.attempts.single.succeeded, isTrue);
      expect(outcome.attempts.single.failureCode, isNull);
      expect(outcome.snapshot.peerCapabilities['peer-secondary']?.online, isTrue);
      expect(outcome.snapshot.directRtcAvailable, isFalse);
      expect(outcome.toJson()['directRtcAvailable'], isFalse);
      expect(outcome.toJson()['succeededPeerId'], 'peer-primary');
    },
  );

  test(
    'T2: primary peer recoverable failure marks primary offline and fails over to secondary live peer',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-x37-t2');
      PeerTlsClient? clientA;
      PeerTlsClient? clientB;
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      final events = <Map<String, Object?>>[];
      final sub = emitter.liveEvents.listen(events.add);

      addTearDown(() async {
        await sub.cancel();
        await emitter.close();
        clientA?.close();
        clientB?.close();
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
        deviceId: 'worker-x37-t2',
        nodes: const {'digest-0'},
      );
      final deadPortA = await _closedLoopbackPort();
      final livePortB = await rig.coordinator.listen(
        _tlsContext(certs, 'server'),
        InternetAddress.loopbackIPv4,
      );

      final inviteA = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPortA/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      final inviteB = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$livePortB/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      clientA = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPortA/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      clientB = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePortB/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );

      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-primary'));
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-secondary'));

      final outcome = await runner.runMultiPeerDigestWithFailover(
        <ComputePeerFailoverCandidate>[
          ComputePeerFailoverCandidate(
            peerId: 'peer-primary',
            client: clientA,
            invite: inviteA,
          ),
          ComputePeerFailoverCandidate(
            peerId: 'peer-secondary',
            client: clientB,
            invite: inviteB,
            operationId: 'op-x37-t2-secondary',
          ),
        ],
        'digest-0',
        operationId: 'op-x37-t2',
      );
      await Future<void>.delayed(Duration.zero);

      expect(outcome.executedOnPeer, isTrue);
      expect(outcome.fellBackToLocal, isFalse);
      expect(outcome.attemptedPeerId, 'peer-secondary');
      expect(outcome.succeededPeerId, 'peer-secondary');
      expect(outcome.digest, isNotEmpty);
      expect(outcome.attempts, hasLength(2));
      expect(outcome.attempts[0].peerId, 'peer-primary');
      expect(outcome.attempts[0].succeeded, isFalse);
      expect(outcome.attempts[0].failureCode, 'DIRECT_UNREACHABLE');
      expect(outcome.attempts[1].peerId, 'peer-secondary');
      expect(outcome.attempts[1].operationId, 'op-x37-t2-secondary');
      expect(outcome.attempts[1].succeeded, isTrue);
      expect(outcome.snapshot.peerCapabilities['peer-primary']?.online, isFalse);
      expect(outcome.snapshot.peerCapabilities['peer-secondary']?.online, isTrue);
      expect(outcome.snapshot.completedJobs, 1);
      expect(outcome.snapshot.directRtcAvailable, isFalse);
      expect(events, isNotEmpty);
      expect(events.last['directRtcAvailable'], isFalse);
    },
  );

  test(
    'T3: all peers recoverable failure with allowLocalFallback=true marks all offline and runs locally',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-x37-t3');
      PeerTlsClient? clientA;
      PeerTlsClient? clientB;
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);

      addTearDown(() async {
        await emitter.close();
        clientA?.close();
        clientB?.close();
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
        deviceId: 'worker-x37-t3',
        nodes: const {'digest-0'},
      );
      final deadPortA = await _closedLoopbackPort();
      final deadPortB = await _closedLoopbackPort();

      final inviteA = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPortA/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      final inviteB = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPortB/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      clientA = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPortA/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      clientB = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPortB/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );

      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-a'));
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-b'));

      final outcome = await runner.runMultiPeerDigestWithFailover(
        <ComputePeerFailoverCandidate>[
          ComputePeerFailoverCandidate(
            peerId: 'peer-a',
            client: clientA,
            invite: inviteA,
          ),
          ComputePeerFailoverCandidate(
            peerId: 'peer-b',
            client: clientB,
            invite: inviteB,
          ),
        ],
        'digest-0',
        operationId: 'op-x37-t3',
        allowLocalFallback: true,
      );

      expect(outcome.executedOnPeer, isFalse);
      expect(outcome.fellBackToLocal, isTrue);
      expect(outcome.succeededPeerId, isNull);
      expect(outcome.attemptedPeerId, 'peer-b');
      expect(outcome.peerFailureCode, 'DIRECT_UNREACHABLE');
      expect(outcome.digest, isNotEmpty);
      expect(outcome.attempts, hasLength(2));
      expect(outcome.attempts.every((a) => !a.succeeded), isTrue);
      expect(outcome.snapshot.peerCapabilities['peer-a']?.online, isFalse);
      expect(outcome.snapshot.peerCapabilities['peer-b']?.online, isFalse);
      expect(outcome.snapshot.executionMode, 'localFallback');
      expect(outcome.snapshot.completedJobs, 1);
      expect(outcome.snapshot.directRtcAvailable, isFalse);
    },
  );

  test(
    'T4: all peers fail with allowLocalFallback=false fails closed without local execution',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-x37-t4');
      PeerTlsClient? clientA;
      PeerTlsClient? clientB;
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);

      addTearDown(() async {
        await emitter.close();
        clientA?.close();
        clientB?.close();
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
        deviceId: 'worker-x37-t4',
        nodes: const {'digest-0'},
      );
      final deadPortA = await _closedLoopbackPort();
      final deadPortB = await _closedLoopbackPort();

      final inviteA = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPortA/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      final inviteB = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPortB/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      clientA = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPortA/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      clientB = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPortB/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );

      await expectLater(
        runner.runMultiPeerDigestWithFailover(
          <ComputePeerFailoverCandidate>[
            ComputePeerFailoverCandidate(
              peerId: 'peer-a',
              client: clientA,
              invite: inviteA,
            ),
            ComputePeerFailoverCandidate(
              peerId: 'peer-b',
              client: clientB,
              invite: inviteB,
            ),
          ],
          'digest-0',
          operationId: 'op-x37-t4',
          allowLocalFallback: false,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'DIRECT_UNREACHABLE',
          ),
        ),
      );
      expect(bridge.snapshot.completedJobs, 0);
    },
  );

  test(
    'T5: forged directRtcAvailable=true on primary fails closed immediately without trying secondary or local',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-x37-t5');
      PeerTlsClient? clientA;
      PeerTlsClient? clientB;
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);

      addTearDown(() async {
        await emitter.close();
        clientA?.close();
        clientB?.close();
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
        deviceId: 'worker-x37-t5',
        nodes: const {'digest-0'},
      );
      final livePort = await rig.coordinator.listen(
        _tlsContext(certs, 'server'),
        InternetAddress.loopbackIPv4,
      );

      final forgedInvite = <String, dynamic>{
        ...rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0'},
        ),
        'directRtcAvailable': true,
      };
      final healthyInvite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      clientA = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      clientB = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );

      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-forged'));
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-healthy'));

      await expectLater(
        runner.runMultiPeerDigestWithFailover(
          <ComputePeerFailoverCandidate>[
            ComputePeerFailoverCandidate(
              peerId: 'peer-forged',
              client: clientA,
              invite: forgedInvite,
            ),
            ComputePeerFailoverCandidate(
              peerId: 'peer-healthy',
              client: clientB,
              invite: healthyInvite,
            ),
          ],
          'digest-0',
          operationId: 'op-x37-t5',
          allowLocalFallback: true,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'DIRECT_RTC_POLICY_DISABLED',
          ),
        ),
      );
      expect(bridge.snapshot.completedJobs, 0);
      expect(bridge.snapshot.peerCapabilities['peer-forged']?.online, isTrue);
      expect(bridge.snapshot.directRtcAvailable, isFalse);
    },
  );

  test(
    'T6: invalid arguments fail closed before dispatch and toJson serialization is deterministic',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-x37-t6');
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
        deviceId: 'worker-x37-t6',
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

      final validCandidate = ComputePeerFailoverCandidate(
        peerId: 'peer-1',
        client: client,
        invite: invite,
      );

      // Empty candidates
      await expectLater(
        runner.runMultiPeerDigestWithFailover(
          const <ComputePeerFailoverCandidate>[],
          'digest-0',
          operationId: 'op-1',
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_ARGUMENT')),
      );
      // Empty nodeId
      await expectLater(
        runner.runMultiPeerDigestWithFailover(
          <ComputePeerFailoverCandidate>[validCandidate],
          '   ',
          operationId: 'op-1',
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_ARGUMENT')),
      );
      // Empty operationId
      await expectLater(
        runner.runMultiPeerDigestWithFailover(
          <ComputePeerFailoverCandidate>[validCandidate],
          'digest-0',
          operationId: '',
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_ARGUMENT')),
      );
      // Empty peerId
      await expectLater(
        runner.runMultiPeerDigestWithFailover(
          <ComputePeerFailoverCandidate>[
            ComputePeerFailoverCandidate(
              peerId: '  ',
              client: client,
              invite: invite,
            ),
          ],
          'digest-0',
          operationId: 'op-1',
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_ARGUMENT')),
      );
      // Duplicate peerId
      await expectLater(
        runner.runMultiPeerDigestWithFailover(
          <ComputePeerFailoverCandidate>[
            validCandidate,
            ComputePeerFailoverCandidate(
              peerId: ' peer-1 ',
              client: client,
              invite: invite,
            ),
          ],
          'digest-0',
          operationId: 'op-1',
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_ARGUMENT')),
      );
      // Blank candidate operationId override
      await expectLater(
        runner.runMultiPeerDigestWithFailover(
          <ComputePeerFailoverCandidate>[
            ComputePeerFailoverCandidate(
              peerId: 'peer-1',
              client: client,
              invite: invite,
              operationId: '   ',
            ),
          ],
          'digest-0',
          operationId: 'op-1',
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'INVALID_ARGUMENT')),
      );

      expect(bridge.snapshot.completedJobs, 0);

      // Deterministic ComputePeerFailoverAttempt JSON
      const attempt = ComputePeerFailoverAttempt(
        peerId: 'peer-1',
        operationId: 'op-1-attempt-1',
        succeeded: false,
        failureCode: 'DIRECT_UNREACHABLE',
        failureMessage: 'socket refused',
      );
      expect(attempt.toJson(), <String, Object?>{
        'peerId': 'peer-1',
        'operationId': 'op-1-attempt-1',
        'succeeded': false,
        'failureCode': 'DIRECT_UNREACHABLE',
        'failureMessage': 'socket refused',
      });
    },
  );
}
