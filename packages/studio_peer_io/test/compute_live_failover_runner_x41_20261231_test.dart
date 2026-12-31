import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/compute_session.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final _ns = Namespace('studio', 'local', 'x41-capability-aware-batch-telemetry');

Future<Directory> _makeLoopbackCertificates() async {
  final dir = Directory.systemTemp.createTempSync('studio-x41-tls-');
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
    '/CN=X41CapabilityBatchCA',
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
  final dir = Directory.systemTemp.createTempSync('studio-x41-db-');
  final repo = DocumentRepository.open(
    '${dir.path}/db',
    _ns,
    allowUnqualifiedSqliteForDevelopment: Platform.environment['CI'] == 'true',
  );
  repo.create(
    ProjectDocument.empty(
      namespace: _ns,
      projectId: 'proj-x41',
      title: 'X41 Capability-Aware Batch & Telemetry Test',
    ),
  );
  final coordinator = ComputeSessionCoordinator(
    repo,
    'proj-x41',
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

  group('Slice X41: capability-aware peer routing & zero-clock batch telemetry', () {
    test(
      'T1: routes hardware-capability chunks only to matching peers, records capabilityFilteredByChunkId without tripping breaker',
      () async {
        final rig = _createCoordinator('sess-x41-t1');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? gpuClient;
        PeerTlsClient? cpuClient;

        addTearDown(() async {
          await emitter.close();
          gpuClient?.close();
          cpuClient?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x41-t1',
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
        gpuClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        cpuClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-gpu'));
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-cpu'));

        final outcome = await runner.runCapabilityAwareConcurrentBatch(
          [
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-gpu',
                client: gpuClient,
                invite: invite,
              ),
              weight: 1,
            ),
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-cpu',
                client: cpuClient,
                invite: invite,
              ),
              weight: 4,
            ),
          ],
          const [
            ComputeCapabilityChunkInput(
              chunk: ComputeBatchChunkInput(
                chunkId: 'c-gpu-1',
                nodeId: 'digest-0',
              ),
              requiredCapabilities: {'h264_vaapi'},
            ),
            ComputeCapabilityChunkInput(
              chunk: ComputeBatchChunkInput(
                chunkId: 'c-any-2',
                nodeId: 'digest-1',
              ),
            ),
          ],
          capabilityProfiles: const [
            ComputePeerCapabilityProfile(
              peerId: 'peer-gpu',
              capabilities: {'compute.digest', 'h264_vaapi'},
            ),
            ComputePeerCapabilityProfile(
              peerId: 'peer-cpu',
              capabilities: {'compute.digest'},
            ),
          ],
          batchOperationId: 'op-x41-t1',
          maxConcurrency: 1,
        );

        expect(outcome.allSucceeded, isTrue);
        expect(outcome.totalChunks, 2);
        expect(outcome.succeededChunkCount, 2);
        expect(outcome.remoteChunkCount, 2);
        expect(outcome.localFallbackChunkCount, 0);
        expect(outcome.chunkOutcomes.map((c) => c.chunkId).toList(), [
          'c-gpu-1',
          'c-any-2',
        ]);
        expect(outcome.chunkOutcomes[0].outcome!.succeededPeerId, 'peer-gpu');
        expect(outcome.capabilityFilteredByChunkId['c-gpu-1'], ['peer-cpu']);
        expect(outcome.capabilityFilteredByChunkId['c-any-2'], isEmpty);
        expect(outcome.circuitStates['peer-cpu'], 'closed');
        expect(outcome.circuitStates['peer-gpu'], 'closed');
        expect(outcome.offlinePeerIds, isEmpty);
      },
    );

    test(
      'T2: filters gplBlocked peers and handles NO_CAPABLE_PEER via local fallback or fail-closed',
      () async {
        final rig = _createCoordinator('sess-x41-t2');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? gplClient;

        addTearDown(() async {
          await emitter.close();
          gplClient?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x41-t2',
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
        gplClient = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-gpl'));

        final fallbackOutcome = await runner.runCapabilityAwareConcurrentBatch(
          [
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-gpl',
                client: gplClient,
                invite: invite,
              ),
              weight: 2,
            ),
          ],
          const [
            ComputeCapabilityChunkInput(
              chunk: ComputeBatchChunkInput(
                chunkId: 'c-hevc-1',
                nodeId: 'digest-0',
              ),
              requiredCapabilities: {'hevc_nvenc'},
            ),
          ],
          capabilityProfiles: const [
            ComputePeerCapabilityProfile(
              peerId: 'peer-gpl',
              capabilities: {'compute.digest', 'hevc_nvenc'},
              gplBlocked: true,
            ),
          ],
          batchOperationId: 'op-x41-t2-fallback',
          maxConcurrency: 1,
          allowLocalFallback: true,
        );

        expect(fallbackOutcome.allSucceeded, isTrue);
        expect(fallbackOutcome.remoteChunkCount, 0);
        expect(fallbackOutcome.localFallbackChunkCount, 1);
        expect(
          fallbackOutcome.capabilityFilteredByChunkId['c-hevc-1'],
          ['peer-gpl'],
        );
        expect(
          fallbackOutcome.chunkOutcomes.single.outcome!.peerFailureCode,
          'NO_CAPABLE_PEER',
        );
        expect(
          fallbackOutcome.circuitStates['peer-gpl'],
          'closed',
        );

        final failClosedOutcome = await runner.runCapabilityAwareConcurrentBatch(
          [
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-gpl',
                client: gplClient,
                invite: invite,
              ),
              weight: 2,
            ),
          ],
          const [
            ComputeCapabilityChunkInput(
              chunk: ComputeBatchChunkInput(
                chunkId: 'c-hevc-2',
                nodeId: 'digest-1',
              ),
              requiredCapabilities: {'hevc_nvenc'},
            ),
          ],
          capabilityProfiles: const [
            ComputePeerCapabilityProfile(
              peerId: 'peer-gpl',
              capabilities: {'compute.digest', 'hevc_nvenc'},
              gplBlocked: true,
            ),
          ],
          batchOperationId: 'op-x41-t2-failclosed',
          maxConcurrency: 1,
          allowLocalFallback: false,
        );

        expect(failClosedOutcome.allSucceeded, isFalse);
        expect(failClosedOutcome.failedChunkCount, 1);
        expect(
          failClosedOutcome.chunkOutcomes.single.errorCode,
          'NO_CAPABLE_PEER',
        );
        expect(
          failClosedOutcome.capabilityFilteredByChunkId['c-hevc-2'],
          ['peer-gpl'],
        );
      },
    );

    test(
      'T3: emits strictly monotonic zero-clock ComputeBatchProgressSnapshot telemetry with deterministic toJson()',
      () async {
        final rig = _createCoordinator('sess-x41-t3');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? clientA;

        addTearDown(() async {
          await emitter.close();
          clientA?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x41-t3',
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
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-a'));

        final streamed = <ComputeBatchProgressSnapshot>[];
        final outcome = await runner.runCapabilityAwareConcurrentBatch(
          [
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-a',
                client: clientA,
                invite: invite,
              ),
              weight: 2,
            ),
          ],
          const [
            ComputeCapabilityChunkInput(
              chunk: ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-0'),
            ),
            ComputeCapabilityChunkInput(
              chunk: ComputeBatchChunkInput(chunkId: 'c2', nodeId: 'digest-1'),
            ),
          ],
          capabilityProfiles: const [
            ComputePeerCapabilityProfile(
              peerId: 'peer-a',
              capabilities: {'compute.digest'},
            ),
          ],
          batchOperationId: 'op-x41-t3',
          maxConcurrency: 1,
          onProgress: streamed.add,
        );

        expect(outcome.allSucceeded, isTrue);
        expect(streamed.length, outcome.progressSnapshots.length);
        expect(streamed.length, greaterThanOrEqualTo(4));
        for (var i = 0; i < streamed.length; i++) {
          expect(streamed[i].sequence, i + 1);
          expect(streamed[i].batchOperationId, 'op-x41-t3');
          expect(streamed[i].directRtcAvailable, isFalse);
          expect(streamed[i].totalChunks, 2);
        }
        final last = outcome.progressSnapshots.last;
        expect(last.completedChunks, 2);
        expect(last.failedChunks, 0);
        expect(last.inFlightChunks, 0);
        expect(outcome.peakInFlight, 1);
        expect(last.remoteChunks, 2);
        expect(last.localFallbackChunks, 0);
        expect(last.resumedSkippedChunks, 0);
        expect(last.cancelledChunks, 0);
        expect(last.circuitStates['peer-a'], 'closed');

        final jsonA = jsonEncode(last.toJson());
        final jsonB = jsonEncode(last.toJson());
        expect(jsonA, jsonB);
        expect(last.toJson()['directRtcAvailable'], isFalse);
        expect(last.toJson()['sequence'], last.sequence);
      },
    );

    test(
      'T4: pre-dispatch guards reject forged directRtcAvailable in profiles or backup invites, checkpoint node mismatch, and blank operationIdOverride',
      () async {
        final rig = _createCoordinator('sess-x41-t4');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? clientGood;
        PeerTlsClient? clientBad;

        addTearDown(() async {
          await emitter.close();
          clientGood?.close();
          clientBad?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x41-t4',
          nodes: const {'digest-0'},
        );
        final livePort = await rig.coordinator.listen(
          _tlsContext(certs, 'server'),
          InternetAddress.loopbackIPv4,
        );
        final goodInvite = rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0'},
        );
        final badInvite = <String, Object?>{
          ...goodInvite,
          'directRtcAvailable': true,
        };
        clientGood = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        clientBad = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );

        await expectLater(
          () => runner.runCapabilityAwareConcurrentBatch(
            [
              ComputeWeightedPeerCandidate(
                candidate: ComputePeerFailoverCandidate(
                  peerId: 'peer-good',
                  client: clientGood!,
                  invite: goodInvite,
                ),
                weight: 1,
              ),
            ],
            const [
              ComputeCapabilityChunkInput(
                chunk: ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-0'),
              ),
            ],
            capabilityProfiles: const [
              ComputePeerCapabilityProfile(
                peerId: 'peer-good',
                capabilities: {'compute.digest'},
                directRtcAvailable: true,
              ),
            ],
            batchOperationId: 'op-x41-t4-profile-rtc',
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'DIRECT_RTC_POLICY_DISABLED',
            ),
          ),
        );

        await expectLater(
          () => runner.runCapabilityAwareConcurrentBatch(
            [
              ComputeWeightedPeerCandidate(
                candidate: ComputePeerFailoverCandidate(
                  peerId: 'peer-good',
                  client: clientGood!,
                  invite: goodInvite,
                ),
                weight: 3,
              ),
              ComputeWeightedPeerCandidate(
                candidate: ComputePeerFailoverCandidate(
                  peerId: 'peer-bad-invite',
                  client: clientBad!,
                  invite: badInvite,
                ),
                weight: 1,
              ),
            ],
            const [
              ComputeCapabilityChunkInput(
                chunk: ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-0'),
              ),
            ],
            capabilityProfiles: const [
              ComputePeerCapabilityProfile(
                peerId: 'peer-good',
                capabilities: {'compute.digest'},
              ),
              ComputePeerCapabilityProfile(
                peerId: 'peer-bad-invite',
                capabilities: {'compute.digest'},
              ),
            ],
            batchOperationId: 'op-x41-t4-backup-rtc',
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'DIRECT_RTC_POLICY_DISABLED',
            ),
          ),
        );

        await expectLater(
          () => runner.runCapabilityAwareConcurrentBatch(
            [
              ComputeWeightedPeerCandidate(
                candidate: ComputePeerFailoverCandidate(
                  peerId: 'peer-good',
                  client: clientGood!,
                  invite: goodInvite,
                ),
                weight: 1,
              ),
            ],
            const [
              ComputeCapabilityChunkInput(
                chunk: ComputeBatchChunkInput(
                  chunkId: 'c1',
                  nodeId: 'digest-0',
                  operationIdOverride: '   ',
                ),
              ),
            ],
            capabilityProfiles: const [
              ComputePeerCapabilityProfile(
                peerId: 'peer-good',
                capabilities: {'compute.digest'},
              ),
            ],
            batchOperationId: 'op-x41-t4-blank-op',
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
          () => runner.runCapabilityAwareConcurrentBatch(
            [
              ComputeWeightedPeerCandidate(
                candidate: ComputePeerFailoverCandidate(
                  peerId: 'peer-good',
                  client: clientGood!,
                  invite: goodInvite,
                ),
                weight: 1,
              ),
            ],
            const [
              ComputeCapabilityChunkInput(
                chunk: ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-other'),
              ),
            ],
            capabilityProfiles: const [
              ComputePeerCapabilityProfile(
                peerId: 'peer-good',
                capabilities: {'compute.digest'},
              ),
            ],
            batchOperationId: 'op-x41-t4-mismatch',
            resumeFrom: const ComputeBatchCheckpoint(
              batchOperationId: 'op-x41-t4-mismatch',
              completedChunkIds: ['c1'],
              completedPeerByChunkId: {'c1': 'peer-good'},
              completedNodeByChunkId: {'c1': 'digest-0'},
              offlinePeerIds: [],
            ),
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CHECKPOINT_MISMATCH',
            ),
          ),
        );
      },
    );

    test(
      'T5: checkpoint resume, cancellation telemetry, and X40 breaker state tracking work together',
      () async {
        final rig = _createCoordinator('sess-x41-t5');
        final bridge = ComputeScheduleLiveBridge(rig.coordinator);
        final emitter = ComputeLiveEventEmitter(bridge);
        final runner = ComputeLiveFailoverRunner(emitter);
        PeerTlsClient? clientGood;
        PeerTlsClient? clientFlaky;

        addTearDown(() async {
          await emitter.close();
          clientGood?.close();
          clientFlaky?.close();
          await rig.coordinator.close();
          rig.repo.close();
          if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
        });

        rig.coordinator.grant(
          fingerprint: workerFp,
          deviceId: 'worker-x41-t5',
          nodes: const {'digest-0', 'digest-1'},
        );
        final livePort = await rig.coordinator.listen(
          _tlsContext(certs, 'server'),
          InternetAddress.loopbackIPv4,
        );
        final deadPort = await _closedLoopbackPort();
        final goodInvite = rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$livePort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0', 'digest-1'},
        );
        final deadInvite = rig.coordinator.invitation(
          endpoint: 'https://127.0.0.1:$deadPort/studio/peer/v1',
          certificatePem: serverPem,
          nodes: const {'digest-0', 'digest-1'},
        );
        clientGood = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$livePort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        clientFlaky = PeerTlsClient(
          endpoint: Uri.parse('https://127.0.0.1:$deadPort/studio/peer/v1'),
          context: _tlsContext(certs, 'worker'),
          serverFingerprint: serverFp,
        );
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-flaky'));
        emitter.registerPeerCapabilityAndEmit(_validPeerAdv('peer-good'));

        final breaker = ComputePeerCircuitBreaker(
          failureThreshold: 1,
          cooldownDispatches: 1,
        );
        final token = ComputeBatchCancellationToken();
        final outcome = await runner.runCapabilityAwareConcurrentBatch(
          [
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-flaky',
                client: clientFlaky,
                invite: deadInvite,
              ),
              weight: 5,
            ),
            ComputeWeightedPeerCandidate(
              candidate: ComputePeerFailoverCandidate(
                peerId: 'peer-good',
                client: clientGood,
                invite: goodInvite,
              ),
              weight: 1,
            ),
          ],
          const [
            ComputeCapabilityChunkInput(
              chunk: ComputeBatchChunkInput(chunkId: 'c1', nodeId: 'digest-0'),
            ),
            ComputeCapabilityChunkInput(
              chunk: ComputeBatchChunkInput(chunkId: 'c2', nodeId: 'digest-1'),
            ),
            ComputeCapabilityChunkInput(
              chunk: ComputeBatchChunkInput(chunkId: 'c3', nodeId: 'digest-0'),
            ),
          ],
          capabilityProfiles: const [
            ComputePeerCapabilityProfile(
              peerId: 'peer-flaky',
              capabilities: {'compute.digest'},
            ),
            ComputePeerCapabilityProfile(
              peerId: 'peer-good',
              capabilities: {'compute.digest'},
            ),
          ],
          batchOperationId: 'op-x41-t5',
          maxConcurrency: 1,
          circuitBreaker: breaker,
          cancellationToken: token,
          resumeFrom: const ComputeBatchCheckpoint(
            batchOperationId: 'op-x41-t5',
            completedChunkIds: ['c1'],
            completedPeerByChunkId: {'c1': 'peer-good'},
            completedNodeByChunkId: {'c1': 'digest-0'},
            offlinePeerIds: [],
          ),
          onChunkCompleted: (chunk) {
            if (chunk.chunkId == 'c2') {
              token.cancel(reason: 'user_stopped');
            }
          },
        );

        expect(outcome.cancelled, isTrue);
        expect(outcome.cancellationReason, 'user_stopped');
        expect(outcome.resumedSkippedChunkCount, 1);
        expect(outcome.cancelledChunkCount, 1);
        expect(outcome.succeededChunkCount, 2);
        expect(outcome.chunkOutcomes[0].succeeded, isTrue);
        expect(outcome.chunkOutcomes[0].outcome, isNull);
        expect(outcome.chunkOutcomes[1].succeeded, isTrue);
        expect(outcome.chunkOutcomes[2].succeeded, isFalse);
        expect(outcome.chunkOutcomes[2].errorCode, 'BATCH_CANCELLED');
        expect(outcome.progressSnapshots.last.resumedSkippedChunks, 1);
        expect(outcome.progressSnapshots.last.cancelledChunks, 1);
        expect(
          outcome.circuitStates['peer-flaky'],
          'open',
        );
      },
    );

    test(
      'T6: static zero-wall-clock guard on compute_live_failover_runner.dart',
      () {
        final source = File('lib/compute_live_failover_runner.dart')
            .readAsStringSync();
        expect(source.contains('DateTime.now'), isFalse);
        expect(source.contains('Timer.'), isFalse);
      },
    );
  });
}
