import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/compute_session.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final _ns = Namespace('studio', 'local', 'x40-concurrent-batch-circuit-breaker');

Future<Directory> _makeLoopbackCertificates() async {
  final dir = Directory.systemTemp.createTempSync('studio-x40-tls-');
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
    '/CN=X40ConcurrentBatchCA',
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
  final dir = Directory.systemTemp.createTempSync('studio-x40-db-');
  final repo = DocumentRepository.open(
    '${dir.path}/db',
    _ns,
    allowUnqualifiedSqliteForDevelopment: Platform.environment['CI'] == 'true',
  );
  repo.create(
    ProjectDocument.empty(
      namespace: _ns,
      projectId: 'proj-x40',
      title: 'X40 Concurrent Batch & Circuit Breaker Test',
    ),
  );
  final coordinator = ComputeSessionCoordinator(
    repo,
    'proj-x40',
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

  group('Slice X40: Bounded concurrent batch & logical-tick circuit breaker', () {
    test(
      'T1: bounded concurrency dispatches 2 chunks across 2 loopback mTLS peers with deterministic chunkIndex order',
      () async {
        final rig = _createCoordinator('sess-x40-t1');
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
          deviceId: 'worker-x40-t1',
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

        final outcome = await runner.runConcurrentWeightedBatch(
          [
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-a',
                client: clientA,
                invite: invite,
              ),
              weight: 2,
            ),
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-b',
                client: clientB,
                invite: invite,
              ),
              weight: 2,
            ),
          ],
          const [
            ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
            ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
          ],
          batchOperationId: 'batch-x40-t1',
          maxConcurrency: 2,
        );

        expect(outcome.allSucceeded, isTrue);
        expect(outcome.cancelled, isFalse);
        expect(outcome.abortedErrorCode, isNull);
        expect(outcome.maxConcurrency, 2);
        expect(outcome.peakInFlight, 2);
        expect(outcome.totalChunks, 2);
        expect(outcome.succeededChunkCount, 2);
        expect(outcome.failedChunkCount, 0);
        expect(outcome.remoteChunkCount, greaterThanOrEqualTo(1));
        expect(
          outcome.remoteChunkCount + outcome.localFallbackChunkCount,
          2,
        );
        expect(outcome.chunkOutcomes.map((c) => c.chunkIndex).toList(), [0, 1]);
        expect(outcome.chunkOutcomes.map((c) => c.chunkId).toList(), ['c0', 'c1']);
        expect(outcome.snapshot.directRtcAvailable, isFalse);
        expect(outcome.checkpoint.completedChunkIds, containsAll(['c0', 'c1']));
      },
    );

    test(
      'T2: ComputePeerCircuitBreaker deterministic closed -> open -> halfOpen -> closed lifecycle',
      () {
        expect(
          () => ComputePeerCircuitBreaker(failureThreshold: 0),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'INVALID_ARGUMENT'),
          ),
        );
        expect(
          () => ComputePeerCircuitBreaker(cooldownDispatches: 0),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'INVALID_ARGUMENT'),
          ),
        );

        final breaker = ComputePeerCircuitBreaker(
          failureThreshold: 2,
          cooldownDispatches: 2,
        );

        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.closed);
        expect(breaker.isDispatchable('peer-a'), isTrue);

        breaker.recordFailure('peer-a');
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.closed);
        expect(breaker.isDispatchable('peer-a'), isTrue);

        breaker.recordFailure('peer-a');
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.open);
        expect(breaker.isDispatchable('peer-a'), isFalse);
        expect(breaker.openPeerIds, ['peer-a']);

        breaker.advanceTick();
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.open);
        expect(breaker.isDispatchable('peer-a'), isFalse);

        breaker.advanceTick();
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.halfOpen);
        expect(breaker.isDispatchable('peer-a'), isTrue);

        // Probe failure immediately re-opens and resets cooldown.
        breaker.recordFailure('peer-a');
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.open);
        expect(breaker.isDispatchable('peer-a'), isFalse);

        breaker.advanceTick();
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.open);
        breaker.advanceTick();
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.halfOpen);

        // Probe success recovers peer back to closed.
        breaker.recordSuccess('peer-a');
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.closed);
        expect(breaker.isDispatchable('peer-a'), isTrue);
        expect(breaker.openPeerIds, isEmpty);
        expect(breaker.recoveredPeerIds, ['peer-a']);
        expect(breaker.snapshotStates()['peer-a'], 'closed');
      },
    );

    test(
      'T3: loopback mTLS batch opens failed primary circuit and skips it on subsequent chunk',
      () async {
        final deadPort = await _closedLoopbackPort();
        final rig = _createCoordinator('sess-x40-t3');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? deadClient;
        PeerTlsClient? liveClient;

        addTearDown(() async {
          await emitter.close();
          deadClient?.close();
          liveClient?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x40-t3',
          nodes: const {'digest-0', 'digest-1'},
        );
        final livePort = await rig.coordinator.listen(
          _tlsContext(certs, 'server'),
          InternetAddress.loopbackIPv4,
        );
        final deadInvite = rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0', 'digest-1'},
        );
        final liveInvite = rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0', 'digest-1'},
        );
        deadClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$deadPort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        liveClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-dead'));
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-live'));

        final breaker = ComputePeerCircuitBreaker(
          failureThreshold: 1,
          cooldownDispatches: 5,
        );
        final outcome = await runner.runConcurrentWeightedBatch(
          [
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-dead',
                client: deadClient,
                invite: deadInvite,
              ),
              weight: 3,
            ),
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-live',
                client: liveClient,
                invite: liveInvite,
              ),
              weight: 1,
            ),
          ],
          const [
            ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
            ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
          ],
          batchOperationId: 'batch-x40-t3',
          maxConcurrency: 1,
          circuitBreaker: breaker,
        );

        expect(outcome.allSucceeded, isTrue);
        expect(outcome.remoteChunkCount, 2);
        expect(outcome.peerDistribution['peer-live'], 2);
        expect(outcome.offlinePeerIds, contains('peer-dead'));
        expect(outcome.circuitStates['peer-dead'], 'open');
        expect(outcome.circuitStates['peer-live'], 'closed');
        expect(outcome.chunkOutcomes[1].skippedOfflinePeerIds, contains('peer-dead'));
        expect(
          outcome.chunkOutcomes[1].outcome?.attempts.map((a) => a.peerId).toList(),
          ['peer-live'],
        );
      },
    );

    test(
      'T4: checkpoint resume skips completed chunks and pre-cancelled token emits BATCH_CANCELLED with zero network calls',
      () async {
        final rig = _createCoordinator('sess-x40-t4');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? liveClient;

        addTearDown(() async {
          await emitter.close();
          liveClient?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x40-t4',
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
        liveClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-live'));

        final candidates = [
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-live',
              client: liveClient,
              invite: invite,
            ),
            weight: 1,
          ),
        ];
        const chunks = [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
          ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
        ];

        final resumed = await runner.runConcurrentWeightedBatch(
          candidates,
          chunks,
          batchOperationId: 'batch-x40-t4',
          maxConcurrency: 2,
          resumeFrom: const ComputeBatchCheckpoint(
            batchOperationId: 'batch-x40-t4',
            completedChunkIds: ['c0'],
            completedPeerByChunkId: {'c0': 'peer-live'},
            offlinePeerIds: [],
          ),
        );

        expect(resumed.allSucceeded, isTrue);
        expect(resumed.resumedSkippedChunkCount, 1);
        expect(resumed.remoteChunkCount, 1);
        expect(resumed.chunkOutcomes.map((c) => c.chunkIndex).toList(), [0, 1]);

        final token = ComputeBatchCancellationToken()..cancel(reason: 'user_requested');
        final cancelled = await runner.runConcurrentWeightedBatch(
          candidates,
          chunks,
          batchOperationId: 'batch-x40-t4-cancel',
          maxConcurrency: 2,
          cancellationToken: token,
        );

        expect(cancelled.allSucceeded, isFalse);
        expect(cancelled.cancelled, isTrue);
        expect(cancelled.cancellationReason, 'user_requested');
        expect(cancelled.cancelledChunkCount, 2);
        expect(cancelled.remoteChunkCount, 0);
        expect(
          cancelled.chunkOutcomes.every((c) => c.errorCode == 'BATCH_CANCELLED'),
          isTrue,
        );
      },
    );

    test(
      'T5: policy & argument fail-closed guards (INVALID_ARGUMENT, CHECKPOINT_MISMATCH, DIRECT_RTC_POLICY_DISABLED)',
      () async {
        final deadPort = await _closedLoopbackPort();
        final rig = _createCoordinator('sess-x40-t5');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? deadClient;

        addTearDown(() async {
          await emitter.close();
          deadClient?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x40-dead',
          nodes: const {'digest-0'},
        );
        final deadInvite = rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0'},
        );
        deadClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$deadPort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );

        final candidates = [
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-1',
              client: deadClient,
              invite: deadInvite,
            ),
            weight: 1,
          ),
        ];
        const chunks = [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
        ];

        final badConc = await runner.runConcurrentWeightedBatch(
          candidates,
          chunks,
          batchOperationId: 'batch-x40-t5',
          maxConcurrency: 0,
        );
        expect(badConc.allSucceeded, isFalse);
        expect(badConc.abortedErrorCode, 'INVALID_ARGUMENT');

        final badCp = await runner.runConcurrentWeightedBatch(
          candidates,
          chunks,
          batchOperationId: 'batch-x40-t5',
          maxConcurrency: 2,
          resumeFrom: const ComputeBatchCheckpoint(
            batchOperationId: 'wrong-batch-id',
            completedChunkIds: ['c0'],
            completedPeerByChunkId: {'c0': 'peer-1'},
            offlinePeerIds: [],
          ),
        );
        expect(badCp.allSucceeded, isFalse);
        expect(badCp.abortedErrorCode, 'CHECKPOINT_MISMATCH');

        final forgedRtc = await runner.runConcurrentWeightedBatch(
          candidates,
          chunks,
          batchOperationId: 'batch-x40-t5',
          maxConcurrency: 2,
          peerCapabilityAdvertisements: const [
            <String, Object?>{
              'schema': 'studio.hwCodecCapability.v1',
              'peerId': 'peer-1',
              'platform': 'linux',
              'directRtcAvailable': true,
              'gplBlocked': false,
              'availableHardwareCodecs': <String>['h264_vaapi'],
            },
          ],
        );
        expect(forgedRtc.allSucceeded, isFalse);
        expect(forgedRtc.abortedErrorCode, 'DIRECT_RTC_POLICY_DISABLED');
        expect(forgedRtc.snapshot.directRtcAvailable, isFalse);
      },
    );

    test(
      'T6: all-peers-open local fallback vs fail-closed and zero wall-clock static guard',
      () async {
        final deadPort = await _closedLoopbackPort();
        final rig = _createCoordinator('sess-x40-t6');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? deadClient;

        addTearDown(() async {
          await emitter.close();
          deadClient?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x40-dead',
          nodes: const {'digest-0'},
        );
        final deadInvite = rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0'},
        );
        deadClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$deadPort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );

        final breaker = ComputePeerCircuitBreaker(
          failureThreshold: 1,
          cooldownDispatches: 10,
        )..recordFailure('peer-dead');

        final candidates = [
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-dead',
              client: deadClient,
              invite: deadInvite,
            ),
            weight: 1,
          ),
        ];
        const chunks = [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
        ];

        final fallbackOk = await runner.runConcurrentWeightedBatch(
          candidates,
          chunks,
          batchOperationId: 'batch-x40-t6-fallback',
          maxConcurrency: 2,
          circuitBreaker: breaker,
          allowLocalFallback: true,
        );
        expect(fallbackOk.allSucceeded, isTrue);
        expect(fallbackOk.localFallbackChunkCount, 1);
        expect(fallbackOk.remoteChunkCount, 0);
        expect(fallbackOk.circuitStates['peer-dead'], 'open');

        final failClosed = await runner.runConcurrentWeightedBatch(
          candidates,
          chunks,
          batchOperationId: 'batch-x40-t6-failclosed',
          maxConcurrency: 2,
          circuitBreaker: breaker,
          allowLocalFallback: false,
        );
        expect(failClosed.allSucceeded, isFalse);
        expect(failClosed.failedChunkCount, 1);
        expect(failClosed.chunkOutcomes.single.errorCode, 'ALL_PEERS_OFFLINE');

        final source = File('lib/compute_live_failover_runner.dart').readAsStringSync();
        expect(source.contains('DateTime.now'), isFalse);
        expect(source.contains('Timer.'), isFalse);
      },
    );

    test(
      'T7: halfOpen allows only one concurrent probe and stale epoch success cannot overwrite an open circuit',
      () {
        final breaker = ComputePeerCircuitBreaker(
          failureThreshold: 1,
          cooldownDispatches: 2,
        );

        // Open peer-a at epoch 0 -> transitions to epoch 1.
        final epoch0 = breaker.tryAcquireDispatch('peer-a');
        expect(epoch0, 0);
        breaker.recordFailure('peer-a', expectedEpoch: epoch0);
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.open);
        expect(breaker.epochFor('peer-a'), 1);

        // Stale in-flight success from epoch 0 must NOT overwrite open circuit.
        breaker.recordSuccess('peer-a', expectedEpoch: epoch0);
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.open);
        expect(breaker.recoveredPeerIds, isEmpty);

        // Advance cooldown -> halfOpen.
        breaker.advanceTick();
        breaker.advanceTick();
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.halfOpen);
        expect(breaker.isDispatchable('peer-a'), isTrue);

        // First concurrent acquire claims the single half-open probe slot.
        final probeEpoch = breaker.tryAcquireDispatch('peer-a');
        expect(probeEpoch, 1);
        // Second concurrent acquire is blocked while probe is in flight.
        expect(breaker.isDispatchable('peer-a'), isFalse);
        expect(breaker.tryAcquireDispatch('peer-a'), isNull);

        // Probe succeeds -> recovers cleanly to closed and records recovery.
        breaker.recordSuccess('peer-a', expectedEpoch: probeEpoch);
        expect(breaker.stateFor('peer-a'), ComputePeerCircuitState.closed);
        expect(breaker.isDispatchable('peer-a'), isTrue);
        expect(breaker.recoveredPeerIds, ['peer-a']);
      },
    );

    test(
      'T8: pre-dispatch rejects forged directRtcAvailable=true on backup or open-circuit candidates with zero fallback',
      () async {
        final rig = _createCoordinator('sess-x40-t8');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? liveClient;

        addTearDown(() async {
          await emitter.close();
          liveClient?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x40-t8',
          nodes: const {'digest-0'},
        );
        final livePort = await rig.coordinator.listen(
          _tlsContext(certs, 'server'),
          InternetAddress.loopbackIPv4,
        );
        final validInvite = rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0'},
        );
        final forgedBackupInvite = <String, dynamic>{
          ...validInvite,
          'directRtcAvailable': true,
        };
        liveClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-healthy'));

        // Case A: forged directRtcAvailable on backup candidate while primary is healthy.
        final backupForged = await runner.runConcurrentWeightedBatch(
          [
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-healthy',
                client: liveClient,
                invite: validInvite,
              ),
              weight: 3,
            ),
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-forged-backup',
                client: liveClient,
                invite: forgedBackupInvite,
              ),
              weight: 1,
            ),
          ],
          const [ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0')],
          batchOperationId: 'batch-x40-t8-backup',
          maxConcurrency: 2,
          allowLocalFallback: true,
        );
        expect(backupForged.allSucceeded, isFalse);
        expect(backupForged.abortedErrorCode, 'DIRECT_RTC_POLICY_DISABLED');
        expect(backupForged.remoteChunkCount, 0);
        expect(backupForged.localFallbackChunkCount, 0);

        // Case B: forged directRtcAvailable on a peer whose circuit is already open.
        final openBreaker = ComputePeerCircuitBreaker(
          failureThreshold: 1,
          cooldownDispatches: 10,
        )..recordFailure('peer-forged-open');
        final openForged = await runner.runConcurrentWeightedBatch(
          [
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-forged-open',
                client: liveClient,
                invite: forgedBackupInvite,
              ),
              weight: 1,
            ),
          ],
          const [ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0')],
          batchOperationId: 'batch-x40-t8-open',
          maxConcurrency: 1,
          circuitBreaker: openBreaker,
          allowLocalFallback: true,
        );
        expect(openForged.allSucceeded, isFalse);
        expect(openForged.abortedErrorCode, 'DIRECT_RTC_POLICY_DISABLED');
        expect(openForged.localFallbackChunkCount, 0);
      },
    );

    test(
      'T9: operationIdOverride validation and checkpoint completedNodeByChunkId integrity fail-closed',
      () async {
        final deadPort = await _closedLoopbackPort();
        final rig = _createCoordinator('sess-x40-t9');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? deadClient;

        addTearDown(() async {
          await emitter.close();
          deadClient?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x40-t9',
          nodes: const {'digest-0'},
        );
        final deadInvite = rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0'},
        );
        deadClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$deadPort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        final candidates = [
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-1',
              client: deadClient,
              invite: deadInvite,
            ),
            weight: 1,
          ),
        ];

        // Blank operationIdOverride must fail closed with INVALID_ARGUMENT.
        final badOp = await runner.runConcurrentWeightedBatch(
          candidates,
          const [
            ComputeBatchChunkInput(
              chunkId: 'c0',
              nodeId: 'digest-0',
              operationIdOverride: '   ',
            ),
          ],
          batchOperationId: 'batch-x40-t9',
        );
        expect(badOp.allSucceeded, isFalse);
        expect(badOp.abortedErrorCode, 'INVALID_ARGUMENT');

        // Checkpoint with mismatched nodeId for completed chunk must fail closed.
        final nodeMismatch = await runner.runConcurrentWeightedBatch(
          candidates,
          const [ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0')],
          batchOperationId: 'batch-x40-t9',
          resumeFrom: const ComputeBatchCheckpoint(
            batchOperationId: 'batch-x40-t9',
            completedChunkIds: ['c0'],
            completedPeerByChunkId: {'c0': 'peer-1'},
            completedNodeByChunkId: {'c0': 'digest-OTHER'},
            offlinePeerIds: [],
          ),
        );
        expect(nodeMismatch.allSucceeded, isFalse);
        expect(nodeMismatch.abortedErrorCode, 'CHECKPOINT_MISMATCH');
      },
    );
  });
}
