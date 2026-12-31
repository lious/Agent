import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/compute_session.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final _ns = Namespace('studio', 'local', 'x38-multi-chunk-batch');

Future<Directory> _makeLoopbackCertificates() async {
  final dir = Directory.systemTemp.createTempSync('studio-x38-tls-');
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
    '/CN=X38BatchCA',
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
  final dir = Directory.systemTemp.createTempSync('studio-x38-db-');
  final repo = DocumentRepository.open(
    '${dir.path}/db',
    _ns,
    allowUnqualifiedSqliteForDevelopment: Platform.environment['CI'] == 'true',
  );
  repo.create(
    ProjectDocument.empty(
      namespace: _ns,
      projectId: 'proj-x38',
      title: 'X38 Multi-Chunk Batch Scheduler Test',
    ),
  );
  final coordinator = ComputeSessionCoordinator(
    repo,
    'proj-x38',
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
  late Directory certs;
  late String workerFp;
  late String serverFp;
  late String serverPem;

  setUpAll(() async {
    certs = await _makeLoopbackCertificates();
    workerFp = _certFingerprint(certs, 'worker');
    serverFp = _certFingerprint(certs, 'server');
    serverPem = File('${certs.path}/server.pem').readAsStringSync();
  });

  tearDownAll(() {
    if (certs.existsSync()) certs.deleteSync(recursive: true);
  });

  test(
    'T1: healthy multi-peer round-robin distributes 2 chunks evenly across 2 peers',
    () async {
      final rig = _createCoordinator('sess-x38-t1');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      PeerTlsClient? clientA;
      PeerTlsClient? clientB;

      addTearDown(() async {
        await emitter.close();
        clientA?.close();
        clientB?.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x38-t1',
        nodes: const {'digest-0', 'digest-1'},
      );
      final livePort = await rig.coordinator.listen(
        _tlsContext(certs, 'server'),
        InternetAddress.loopbackIPv4,
      );
      final invite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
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
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-a'));
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-b'));

      final result = await runner.runMultiChunkBatchWithFailover(
        chunks: const [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
          ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
        ],
        candidates: [
          ComputePeerFailoverCandidate(
            peerId: 'peer-a',
            client: clientA,
            invite: invite,
          ),
          ComputePeerFailoverCandidate(
            peerId: 'peer-b',
            client: clientB,
            invite: invite,
          ),
        ],
        batchOperationId: 'x38-batch-t1',
      );

      expect(result.allSucceeded, isTrue);
      expect(result.totalChunks, 2);
      expect(result.succeededChunkCount, 2);
      expect(result.failedChunkCount, 0);
      expect(result.remoteChunkCount, 2);
      expect(result.localFallbackChunkCount, 0);
      expect(result.peerDistribution, const {'peer-a': 1, 'peer-b': 1});
      expect(result.offlinePeerIds, isEmpty);
      expect(result.directRtcAvailable, isFalse);
      expect(result.abortedErrorCode, isNull);
      expect(
        result.chunkOutcomes.map((c) => c.chunkIndex).toList(),
        const [0, 1],
      );
      expect(result.toJson()['directRtcAvailable'], isFalse);
      expect(result.toJson()['allSucceeded'], isTrue);
    },
  );

  test(
    'T2: unreachable peer-a fails over on chunk 0 and is automatically skipped on chunk 1',
    () async {
      final rig = _createCoordinator('sess-x38-t2');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      PeerTlsClient? clientA;
      PeerTlsClient? clientB;

      addTearDown(() async {
        await emitter.close();
        clientA?.close();
        clientB?.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x38-t2',
        nodes: const {'digest-0', 'digest-1'},
      );
      final livePort = await rig.coordinator.listen(
        _tlsContext(certs, 'server'),
        InternetAddress.loopbackIPv4,
      );
      final deadPort = await _closedLoopbackPort();
      final inviteA = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
      );
      final inviteB = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
      );
      clientA = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      clientB = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-a'));
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-b'));

      final result = await runner.runMultiChunkBatchWithFailover(
        chunks: const [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
          ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
        ],
        candidates: [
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
        batchOperationId: 'x38-batch-t2',
      );

      expect(result.allSucceeded, isTrue);
      expect(result.remoteChunkCount, 2);
      expect(result.localFallbackChunkCount, 0);
      expect(result.peerDistribution, const {'peer-b': 2});
      expect(result.offlinePeerIds, const ['peer-a']);
      expect(result.chunkOutcomes[0].skippedOfflinePeerIds, isEmpty);
      expect(
        result.chunkOutcomes[0].outcome!.attempts.map((a) => a.peerId).toList(),
        const ['peer-a', 'peer-b'],
      );
      expect(result.chunkOutcomes[1].skippedOfflinePeerIds, const ['peer-a']);
      expect(
        result.chunkOutcomes[1].outcome!.attempts.map((a) => a.peerId).toList(),
        const ['peer-b'],
      );
    },
  );

  test(
    'T3: all peers offline with allowLocalFallback=true completes remaining chunks locally',
    () async {
      final rig = _createCoordinator('sess-x38-t3');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      PeerTlsClient? clientA;
      PeerTlsClient? clientB;

      addTearDown(() async {
        await emitter.close();
        clientA?.close();
        clientB?.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x38-t3',
        nodes: const {'digest-0', 'digest-1'},
      );
      final deadPortA = await _closedLoopbackPort();
      final deadPortB = await _closedLoopbackPort();
      final inviteA = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPortA/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
      );
      final inviteB = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPortB/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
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

      final result = await runner.runMultiChunkBatchWithFailover(
        chunks: const [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
          ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
        ],
        candidates: [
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
        batchOperationId: 'x38-batch-t3',
        allowLocalFallback: true,
      );

      expect(result.allSucceeded, isTrue);
      expect(result.remoteChunkCount, 0);
      expect(result.localFallbackChunkCount, 2);
      expect(result.offlinePeerIds, const ['peer-a', 'peer-b']);
      expect(result.chunkOutcomes[0].outcome!.fellBackToLocal, isTrue);
      expect(
        result.chunkOutcomes[1].skippedOfflinePeerIds,
        const ['peer-a', 'peer-b'],
      );
      expect(result.chunkOutcomes[1].outcome!.fellBackToLocal, isTrue);
    },
  );

  test(
    'T4: allowLocalFallback=false respects stopOnChunkFailure=false and stopOnChunkFailure=true',
    () async {
      final deadPort = await _closedLoopbackPort();
      final client = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$deadPort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      addTearDown(client.close);

      final rigA = _createCoordinator('sess-x38-t4a');
      final emitterA = ComputeLiveEventEmitter(ComputeScheduleLiveBridge(rigA.coordinator));
      final runnerA = ComputeLiveFailoverRunner(emitterA);
      addTearDown(() async {
        await emitterA.close();
        await rigA.coordinator.close();
        rigA.repo.close();
        if (rigA.dir.existsSync()) rigA.dir.deleteSync(recursive: true);
      });
      rigA.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x38-t4a',
        nodes: const {'digest-0', 'digest-1'},
      );
      emitterA.registerPeerCapabilityAndEmit(_validPeerAdv('peer-dead'));
      final inviteA = rigA.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
      );
      final resContinue = await runnerA.runMultiChunkBatchWithFailover(
        chunks: const [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
          ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
        ],
        candidates: [
          ComputePeerFailoverCandidate(
            peerId: 'peer-dead',
            client: client,
            invite: inviteA,
          ),
        ],
        batchOperationId: 'x38-batch-t4a',
        allowLocalFallback: false,
        stopOnChunkFailure: false,
      );
      expect(resContinue.allSucceeded, isFalse);
      expect(resContinue.failedChunkCount, 2);
      expect(resContinue.chunkOutcomes.length, 2);
      expect(resContinue.chunkOutcomes[1].errorCode, 'ALL_PEERS_OFFLINE');

      final rigB = _createCoordinator('sess-x38-t4b');
      final emitterB = ComputeLiveEventEmitter(ComputeScheduleLiveBridge(rigB.coordinator));
      final runnerB = ComputeLiveFailoverRunner(emitterB);
      addTearDown(() async {
        await emitterB.close();
        await rigB.coordinator.close();
        rigB.repo.close();
        if (rigB.dir.existsSync()) rigB.dir.deleteSync(recursive: true);
      });
      rigB.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x38-t4b',
        nodes: const {'digest-0', 'digest-1'},
      );
      emitterB.registerPeerCapabilityAndEmit(_validPeerAdv('peer-dead'));
      final inviteB = rigB.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
      );
      final resStop = await runnerB.runMultiChunkBatchWithFailover(
        chunks: const [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
          ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
        ],
        candidates: [
          ComputePeerFailoverCandidate(
            peerId: 'peer-dead',
            client: client,
            invite: inviteB,
          ),
        ],
        batchOperationId: 'x38-batch-t4b',
        allowLocalFallback: false,
        stopOnChunkFailure: true,
      );
      expect(resStop.allSucceeded, isFalse);
      expect(resStop.failedChunkCount, 1);
      expect(resStop.chunkOutcomes.length, 1);
    },
  );

  test(
    'T5: pre-dispatch DIRECT_RTC_POLICY_DISABLED and INVALID_ARGUMENT fail closed with zero dispatches',
    () async {
      final rig = _createCoordinator('sess-x38-t5');
      final emitter = ComputeLiveEventEmitter(ComputeScheduleLiveBridge(rig.coordinator));
      final runner = ComputeLiveFailoverRunner(emitter);
      final client = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:9/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      addTearDown(() async {
        await emitter.close();
        client.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      final rtcRes = await runner.runMultiChunkBatchWithFailover(
        chunks: const [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
        ],
        candidates: [
          ComputePeerFailoverCandidate(
            peerId: 'peer-rtc',
            client: client,
            invite: <String, dynamic>{
              'peerId': 'peer-rtc',
              'directRtcAvailable': true,
            },
          ),
        ],
        batchOperationId: 'x38-batch-t5-rtc',
      );
      expect(rtcRes.allSucceeded, isFalse);
      expect(rtcRes.abortedErrorCode, 'DIRECT_RTC_POLICY_DISABLED');
      expect(rtcRes.chunkOutcomes, isEmpty);
      expect(rtcRes.directRtcAvailable, isFalse);

      final invalidRes = await runner.runMultiChunkBatchWithFailover(
        chunks: const [
          ComputeBatchChunkInput(chunkId: 'dup', nodeId: 'digest-0'),
          ComputeBatchChunkInput(chunkId: 'dup', nodeId: 'digest-1'),
        ],
        candidates: [
          ComputePeerFailoverCandidate(
            peerId: 'peer-a',
            client: client,
            invite: const {'directRtcAvailable': false},
          ),
        ],
        batchOperationId: 'x38-batch-t5-invalid',
      );
      expect(invalidRes.allSucceeded, isFalse);
      expect(invalidRes.abortedErrorCode, 'INVALID_ARGUMENT');
      expect(invalidRes.chunkOutcomes, isEmpty);
    },
  );

  test(
    'T6: static redline guard on compute_live_failover_runner.dart (no wall clock, directRtcAvailable=false)',
    () {
      final source = File('lib/compute_live_failover_runner.dart').readAsStringSync();
      expect(source, isNot(contains('DateTime.now')));
      expect(source, isNot(contains('Timer.')));
      expect(source, contains('DIRECT_RTC_POLICY_DISABLED'));
      expect(source, contains('directRtcAvailable'));
      expect(_ns.toString(), isNotEmpty);
    },
  );
}
