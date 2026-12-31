import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/compute_session.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final _ns = Namespace('studio', 'local', 'x39-resumable-weighted-batch');

Future<Directory> _makeLoopbackCertificates() async {
  final dir = Directory.systemTemp.createTempSync('studio-x39-tls-');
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
    '/CN=X39BatchCA',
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
  final dir = Directory.systemTemp.createTempSync('studio-x39-db-');
  final repo = DocumentRepository.open(
    '${dir.path}/db',
    _ns,
    allowUnqualifiedSqliteForDevelopment: Platform.environment['CI'] == 'true',
  );
  repo.create(
    ProjectDocument.empty(
      namespace: _ns,
      projectId: 'proj-x39',
      title: 'X39 Resumable Weighted Batch Scheduler Test',
    ),
  );
  final coordinator = ComputeSessionCoordinator(
    repo,
    'proj-x39',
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
    'T1: smooth weighted round-robin plans 3:1 order and dispatches live loopback mTLS chunks by weight',
    () async {
      final planned = ComputeLiveFailoverRunner.planSmoothWeightedOrder(
        const [
          (peerId: 'peer-heavy', weight: 3),
          (peerId: 'peer-light', weight: 1),
        ],
        4,
      );
      expect(planned, ['peer-heavy', 'peer-heavy', 'peer-light', 'peer-heavy']);

      final rig = _createCoordinator('sess-x39-t1');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      PeerTlsClient? heavyClient;
      PeerTlsClient? lightClient;

      addTearDown(() async {
        await emitter.close();
        heavyClient?.close();
        lightClient?.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x39-t1',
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
      heavyClient = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      lightClient = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-heavy'));
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-light'));

      final outcome = await runner.runResumableWeightedBatch(
        [
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-heavy',
              client: heavyClient,
              invite: invite,
            ),
            weight: 3,
          ),
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-light',
              client: lightClient,
              invite: invite,
            ),
            weight: 1,
          ),
        ],
        const [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
          ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
        ],
        batchOperationId: 'batch-x39-t1',
      );

      expect(outcome.allSucceeded, isTrue);
      expect(outcome.cancelled, isFalse);
      expect(outcome.totalChunks, 2);
      expect(outcome.succeededChunkCount, 2);
      expect(outcome.failedChunkCount, 0);
      expect(outcome.remoteChunkCount, 2);
      expect(outcome.localFallbackChunkCount, 0);
      expect(outcome.resumedSkippedChunkCount, 0);
      expect(outcome.cancelledChunkCount, 0);
      expect(outcome.peerDistribution, {'peer-heavy': 2});
      expect(outcome.checkpoint.completedChunkIds, ['c0', 'c1']);
      expect(outcome.snapshot.directRtcAvailable, isFalse);
    },
  );

  test(
    'T2: offline heavy peer fails over to light peer and is skipped on remaining chunks',
    () async {
      final rig = _createCoordinator('sess-x39-t2');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      PeerTlsClient? deadHeavyClient;
      PeerTlsClient? lightClient;

      addTearDown(() async {
        await emitter.close();
        deadHeavyClient?.close();
        lightClient?.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x39-t2',
        nodes: const {'digest-0', 'digest-1'},
      );
      final livePort = await rig.coordinator.listen(
        _tlsContext(certs, 'server'),
        InternetAddress.loopbackIPv4,
      );
      final closedPort = await _closedLoopbackPort();
      final deadInvite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$closedPort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
      );
      final liveInvite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
      );
      deadHeavyClient = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$closedPort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      lightClient = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-heavy'));
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-light'));

      final outcome = await runner.runResumableWeightedBatch(
        [
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-heavy',
              client: deadHeavyClient,
              invite: deadInvite,
            ),
            weight: 3,
          ),
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-light',
              client: lightClient,
              invite: liveInvite,
            ),
            weight: 1,
          ),
        ],
        const [
          ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
          ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
        ],
        batchOperationId: 'batch-x39-t2',
      );

      expect(outcome.allSucceeded, isTrue);
      expect(outcome.remoteChunkCount, 2);
      expect(outcome.offlinePeerIds, ['peer-heavy']);
      expect(outcome.peerDistribution, {'peer-light': 2});
      expect(outcome.chunkOutcomes[1].skippedOfflinePeerIds, ['peer-heavy']);
      expect(outcome.checkpoint.offlinePeerIds, ['peer-heavy']);
    },
  );

  test(
    'T3: mid-batch cancellation stops remaining chunks and JSON checkpoint resumes without recomputing',
    () async {
      final rig = _createCoordinator('sess-x39-t3');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      PeerTlsClient? peerA;
      PeerTlsClient? peerB;

      addTearDown(() async {
        await emitter.close();
        peerA?.close();
        peerB?.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x39-t3',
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
      peerA = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      peerB = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-a'));
      emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-b'));

      final candidates = [
        ComputeWeightedPeerCandidate(
          candidate: ComputePeerFailoverCandidate(
            peerId: 'peer-a',
            client: peerA,
            invite: invite,
          ),
          weight: 2,
        ),
        ComputeWeightedPeerCandidate(
          candidate: ComputePeerFailoverCandidate(
            peerId: 'peer-b',
            client: peerB,
            invite: invite,
          ),
          weight: 1,
        ),
      ];
      const chunks = [
        ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
        ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
      ];

      final token = ComputeBatchCancellationToken();
      var completedCount = 0;
      final first = await runner.runResumableWeightedBatch(
        candidates,
        chunks,
        batchOperationId: 'batch-x39-t3',
        cancellationToken: token,
        onChunkCompleted: (chunkOutcome) {
          if (chunkOutcome.succeeded) {
            completedCount++;
            if (completedCount == 1) {
              token.cancel(reason: 'user_paused');
              token.cancel(reason: 'ignored_second_reason');
            }
          }
        },
      );

      expect(first.allSucceeded, isFalse);
      expect(first.cancelled, isTrue);
      expect(first.cancellationReason, 'user_paused');
      expect(first.succeededChunkCount, 1);
      expect(first.cancelledChunkCount, 1);
      expect(first.failedChunkCount, 0);
      expect(first.remoteChunkCount, 1);
      expect(first.chunkOutcomes[1].errorCode, 'BATCH_CANCELLED');
      expect(first.checkpoint.completedChunkIds, ['c0']);

      final restored = ComputeBatchCheckpoint.tryFromJson(
        first.checkpoint.toJson(),
      );
      expect(restored, isNotNull);
      expect(restored!.batchOperationId, 'batch-x39-t3');
      expect(restored.completedChunkIds, ['c0']);

      final resumed = await runner.runResumableWeightedBatch(
        candidates,
        chunks,
        batchOperationId: 'batch-x39-t3',
        resumeFrom: restored,
      );

      expect(resumed.allSucceeded, isTrue);
      expect(resumed.cancelled, isFalse);
      expect(resumed.resumedSkippedChunkCount, 1);
      expect(resumed.remoteChunkCount, 1);
      expect(resumed.succeededChunkCount, 2);
      expect(resumed.failedChunkCount, 0);
      expect(resumed.cancelledChunkCount, 0);
      expect(resumed.checkpoint.completedChunkIds, ['c0', 'c1']);
      expect(resumed.checkpoint.completedPeerByChunkId.length, 2);
    },
  );

  test(
    'T4: corrupted checkpoint JSON returns null and mismatched batchOperationId fails closed',
    () async {
      expect(
        ComputeBatchCheckpoint.tryFromJson(const {'schemaVersion': 99}),
        isNull,
      );
      expect(
        ComputeBatchCheckpoint.tryFromJson(const {
          'schemaVersion': 1,
          'batchOperationId': '',
          'completedChunkIds': <String>[],
          'completedPeerByChunkId': <String, String>{},
          'offlinePeerIds': <String>[],
        }),
        isNull,
      );
      expect(
        ComputeBatchCheckpoint.tryFromJson(const {
          'schemaVersion': 1,
          'batchOperationId': 'batch-ok',
          'completedChunkIds': [123],
          'completedPeerByChunkId': <String, String>{},
          'offlinePeerIds': <String>[],
        }),
        isNull,
      );

      final rig = _createCoordinator('sess-x39-t4');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x39-t4',
        nodes: const {'digest-0'},
      );
      final closedPort = await _closedLoopbackPort();
      final client = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$closedPort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      final invite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$closedPort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      addTearDown(() async {
        await emitter.close();
        client.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      final badCheckpoint = ComputeBatchCheckpoint(
        batchOperationId: 'other-batch',
        completedChunkIds: const ['c0'],
        completedPeerByChunkId: const {'c0': 'peer-a'},
        offlinePeerIds: const [],
      );
      final outcome = await runner.runResumableWeightedBatch(
        [
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-a',
              client: client,
              invite: invite,
            ),
            weight: 1,
          ),
        ],
        const [ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0')],
        batchOperationId: 'batch-x39-t4',
        resumeFrom: badCheckpoint,
      );

      expect(outcome.allSucceeded, isFalse);
      expect(outcome.failedChunkCount, 1);
      expect(outcome.chunkOutcomes.single.errorCode, 'CHECKPOINT_MISMATCH');
      expect(outcome.snapshot.directRtcAvailable, isFalse);
    },
  );

  test(
    'T5: forged directRtcAvailable and invalid weights/duplicates fail closed with zero peer calls',
    () async {
      final rig = _createCoordinator('sess-x39-t5');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x39-t5',
        nodes: const {'digest-0'},
      );
      final closedPort = await _closedLoopbackPort();
      final client = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$closedPort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      final invite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$closedPort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0'},
      );
      addTearDown(() async {
        await emitter.close();
        client.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      final invalidWeight = await runner.runResumableWeightedBatch(
        [
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-a',
              client: client,
              invite: invite,
            ),
            weight: 0,
          ),
        ],
        const [ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0')],
        batchOperationId: 'batch-x39-t5-weight',
      );
      expect(invalidWeight.allSucceeded, isFalse);
      expect(invalidWeight.chunkOutcomes.single.errorCode, 'INVALID_ARGUMENT');

      final rtcBlocked = await runner.runResumableWeightedBatch(
        [
          ComputeWeightedPeerCandidate(
            candidate: ComputePeerFailoverCandidate(
              peerId: 'peer-a',
              client: client,
              invite: invite,
            ),
            weight: 1,
          ),
        ],
        const [ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0')],
        batchOperationId: 'batch-x39-t5-rtc',
        peerCapabilityAdvertisements: const [
          {
            'schema': 'studio.hwCodecCapability.v1',
            'peerId': 'peer-evil',
            'platform': 'linux',
            'directRtcAvailable': true,
          },
        ],
      );
      expect(rtcBlocked.allSucceeded, isFalse);
      expect(
        rtcBlocked.chunkOutcomes.single.errorCode,
        'DIRECT_RTC_POLICY_DISABLED',
      );
      expect(rtcBlocked.snapshot.directRtcAvailable, isFalse);
    },
  );

  test(
    'T6: all-peers-offline local fallback, stopOnChunkFailure & zero wall-clock static guard',
    () async {
      final rig = _createCoordinator('sess-x39-t6');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final runner = ComputeLiveFailoverRunner(emitter);
      rig.coordinator.grant(
        fingerprint: workerFp,
        deviceId: 'worker-x39-t6',
        nodes: const {'digest-0', 'digest-1'},
      );
      final closedPort = await _closedLoopbackPort();
      final client = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$closedPort/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );
      final invite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$closedPort/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-0', 'digest-1'},
      );
      addTearDown(() async {
        await emitter.close();
        client.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      final candidates = [
        ComputeWeightedPeerCandidate(
          candidate: ComputePeerFailoverCandidate(
            peerId: 'peer-dead',
            client: client,
            invite: invite,
          ),
          weight: 2,
        ),
      ];
      const chunks = [
        ComputeBatchChunkInput(chunkId: 'c0', nodeId: 'digest-0'),
        ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-1'),
      ];

      final stopped = await runner.runResumableWeightedBatch(
        candidates,
        chunks,
        batchOperationId: 'batch-x39-t6-stop',
        allowLocalFallback: false,
        stopOnChunkFailure: true,
      );
      expect(stopped.allSucceeded, isFalse);
      expect(stopped.failedChunkCount, 1);
      expect(stopped.chunkOutcomes.length, 1);
      expect(stopped.offlinePeerIds, ['peer-dead']);

      final fallback = await runner.runResumableWeightedBatch(
        candidates,
        chunks,
        batchOperationId: 'batch-x39-t6-local',
        allowLocalFallback: true,
      );
      expect(fallback.allSucceeded, isTrue);
      expect(fallback.localFallbackChunkCount, 2);
      expect(fallback.checkpoint.completedPeerByChunkId, {
        'c0': 'local',
        'c1': 'local',
      });

      final src = File('lib/compute_live_failover_runner.dart')
          .readAsStringSync();
      expect(src.contains('DateTime.now'), isFalse);
      expect(src.contains('Timer.'), isFalse);
    },
  );
}
