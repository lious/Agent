import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/compute_session.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final _ns = Namespace('studio', 'local', 'bridge-test');

Future<Directory> _makeLoopbackCertificates() async {
  final dir = Directory.systemTemp.createTempSync('studio-bridge-tls-');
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
    '/CN=BridgeTestCA',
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
  final dir = Directory.systemTemp.createTempSync('studio-bridge-db-');
  final repo = DocumentRepository.open(
    '${dir.path}/db',
    _ns,
    allowUnqualifiedSqliteForDevelopment: Platform.environment['CI'] == 'true',
  );
  repo.create(
    ProjectDocument.empty(
      namespace: _ns,
      projectId: 'proj-bridge',
      title: 'Bridge Live Test',
    ),
  );
  final coordinator = ComputeSessionCoordinator(
    repo,
    'proj-bridge',
    id: sessionId,
  );
  return (dir: dir, repo: repo, coordinator: coordinator);
}

void main() {
  test(
    'projects initial standalone snapshot with directRtcAvailable false and canonical JSON',
    () async {
      final rig = _createCoordinator('sess-standalone-1');
      addTearDown(() async {
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final snap = bridge.snapshot;
      expect(snap.sessionId, 'sess-standalone-1');
      expect(snap.localRole, 'standalone');
      expect(snap.connectedPeerCount, 0);
      expect(snap.availableRemoteWorkerCount, 0);
      expect(snap.directRtcAvailable, isFalse);
      expect(snap.executionMode, 'localFallback');
      expect(snap.fallbackReason, isNotNull);
      expect(snap.queuedJobs, 2);
      expect(snap.runningJobs, 0);
      expect(snap.completedJobs, 0);
      expect(snap.cancelledJobs, 0);
      expect(snap.totalJobs, 2);

      final json = snap.toJson();
      expect(json['sessionId'], 'sess-standalone-1');
      expect(json['directRtcAvailable'], isFalse);
      expect(json['executionMode'], 'localFallback');
      expect(json['queuedJobs'], 2);
      expect(json['totalJobs'], 2);
    },
  );

  test(
    'runLocalNodeAndRefresh emits running -> completed snapshots for real local compute',
    () async {
      final rig = _createCoordinator('sess-local-1');
      addTearDown(() async {
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      final emitted = <ComputeLiveScheduleSnapshot>[];
      final bridge = ComputeScheduleLiveBridge(
        rig.coordinator,
        onSnapshot: emitted.add,
      );

      final resultHash = await bridge.runLocalNodeAndRefresh('digest-0');
      expect(resultHash, isNotEmpty);

      // Should have emitted a running snapshot and then a completed snapshot.
      expect(emitted.length, greaterThanOrEqualTo(2));
      expect(
        emitted.any((s) => s.runningJobs == 1 && s.queuedJobs == 1),
        isTrue,
      );
      final latest = bridge.snapshot;
      expect(latest.completedJobs, 1);
      expect(latest.queuedJobs, 1);
      expect(latest.runningJobs, 0);
      expect(latest.directRtcAvailable, isFalse);
      final job0 = latest.jobs.firstWhere((j) => j.jobId == 'digest-0');
      expect(job0.state, 'completed');
      expect(job0.lane, 'localCpu');
    },
  );

  test(
    'ingestPeerCapabilityAdvertisement enforces directRtcAvailable false, gplBlocked gate, and offline fallback',
    () async {
      final rig = _createCoordinator('sess-cap-1');
      addTearDown(() async {
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      final bridge = ComputeScheduleLiveBridge(rig.coordinator);

      expect(
        () => bridge.ingestPeerCapabilityAdvertisement(<String, Object?>{
          'schema': 'studio.hwCodecCapability.v1',
          'peerId': 'peer-forged',
          'platform': 'macos',
          'directRtcAvailable': true,
          'gplBlocked': false,
          'availableHardwareCodecs': <String>['h264_videotoolbox'],
        }),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'DIRECT_RTC_POLICY_DISABLED',
          ),
        ),
      );

      final blockedSnap = bridge.ingestPeerCapabilityAdvertisement(
        <String, Object?>{
          'schema': 'studio.hwCodecCapability.v1',
          'peerId': 'peer-gpl',
          'platform': 'linux',
          'directRtcAvailable': false,
          'gplBlocked': true,
          'availableHardwareCodecs': <String>['h264_vaapi'],
        },
      );
      expect(blockedSnap.connectedPeerCount, 1);
      expect(blockedSnap.availableRemoteWorkerCount, 0);
      expect(blockedSnap.executionMode, 'localFallback');

      final eligibleSnap = bridge.ingestPeerCapabilityAdvertisement(
        <String, Object?>{
          'schema': 'studio.hwCodecCapability.v1',
          'peerId': 'peer-mac',
          'platform': 'macos',
          'directRtcAvailable': false,
          'gplBlocked': false,
          'availableHardwareCodecs': <String>['h264_videotoolbox'],
        },
      );
      expect(eligibleSnap.localRole, 'coordinator');
      expect(eligibleSnap.connectedPeerCount, 2);
      expect(eligibleSnap.availableRemoteWorkerCount, 1);
      expect(eligibleSnap.executionMode, 'peerOffload');
      expect(eligibleSnap.directRtcAvailable, isFalse);

      final offlineSnap = bridge.markPeerOffline('peer-mac');
      expect(offlineSnap.availableRemoteWorkerCount, 0);
      expect(offlineSnap.executionMode, 'localFallback');
      expect(offlineSnap.directRtcAvailable, isFalse);
    },
  );

  test(
    'runPeerDigestAndRefresh executes real loopback mTLS peer digest and updates live snapshot',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-mtls-1');
      PeerTlsClient? client;
      addTearDown(() async {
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
        deviceId: 'worker-linux-loopback',
        nodes: const {'digest-1'},
      );
      final port = await rig.coordinator.listen(
        _tlsContext(certs, 'server'),
        InternetAddress.loopbackIPv4,
      );
      final invite = rig.coordinator.invitation(
        endpoint: 'https://127.0.0.1:$port/studio/peer/v1',
        certificatePem: serverPem,
        nodes: const {'digest-1'},
      );
      client = PeerTlsClient(
        endpoint: Uri.parse('https://127.0.0.1:$port/studio/peer/v1'),
        context: _tlsContext(certs, 'worker'),
        serverFingerprint: serverFp,
      );

      final emitted = <ComputeLiveScheduleSnapshot>[];
      final bridge = ComputeScheduleLiveBridge(
        rig.coordinator,
        onSnapshot: emitted.add,
      );
      bridge.ingestPeerCapabilityAdvertisement(<String, Object?>{
        'schema': 'studio.hwCodecCapability.v1',
        'peerId': 'worker-linux-loopback',
        'platform': 'linux',
        'directRtcAvailable': false,
        'gplBlocked': false,
        'availableHardwareCodecs': <String>[],
      });

      await bridge.runLocalNodeAndRefresh('digest-0');
      final peerReply = await bridge.runPeerDigestAndRefresh(
        client,
        invite,
        'digest-1',
        operationId: 'op-bridge-1',
        peerId: 'worker-linux-loopback',
      );
      expect(peerReply, isNotEmpty);

      expect(
        emitted.any(
          (s) => s.jobs.any(
            (j) =>
                j.jobId == 'digest-1' &&
                j.state == 'running' &&
                j.lane == 'peerOffload' &&
                j.assignedPeerId == 'worker-linux-loopback',
          ),
        ),
        isTrue,
      );

      final finalSnap = bridge.snapshot;
      expect(finalSnap.completedJobs, 2);
      expect(finalSnap.queuedJobs, 0);
      expect(finalSnap.runningJobs, 0);
      expect(finalSnap.directRtcAvailable, isFalse);
      expect(finalSnap.executionMode, 'peerOffload');
      final job1 = finalSnap.jobs.firstWhere((j) => j.jobId == 'digest-1');
      expect(job1.state, 'completed');
      expect(job1.lane, 'peerOffload');
      expect(job1.assignedPeerId, 'worker-linux-loopback');
    },
  );
}
