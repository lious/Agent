import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_peer_io/compute_session.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

final _ns = Namespace('studio', 'local', 'emitter-test');

Future<Directory> _makeLoopbackCertificates() async {
  final dir = Directory.systemTemp.createTempSync('studio-emitter-tls-');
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
    '/CN=EmitterTestCA',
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
  final dir = Directory.systemTemp.createTempSync('studio-emitter-db-');
  final repo = DocumentRepository.open(
    '${dir.path}/db',
    _ns,
    allowUnqualifiedSqliteForDevelopment: Platform.environment['CI'] == 'true',
  );
  repo.create(
    ProjectDocument.empty(
      namespace: _ns,
      projectId: 'proj-emitter',
      title: 'Emitter Live Test',
    ),
  );
  final coordinator = ComputeSessionCoordinator(
    repo,
    'proj-emitter',
    id: sessionId,
  );
  return (dir: dir, repo: repo, coordinator: coordinator);
}

void main() {
  test(
    'ComputeLiveEventEmitter emits liveEvents across capability, local run, loopback mTLS peer digest, and offline fallback',
    () async {
      final certs = await _makeLoopbackCertificates();
      final rig = _createCoordinator('sess-emit-1');
      PeerTlsClient? client;
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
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

      emitter.registerPeerCapabilityAndEmit(<String, Object?>{
        'schema': 'studio.hwCodecCapability.v1',
        'peerId': 'peer-loopback-1',
        'platform': 'linux',
        'directRtcAvailable': false,
        'gplBlocked': false,
        'availableHardwareCodecs': <String>['h264_vaapi'],
      });
      await emitter.runLocalNodeAndEmit('digest-0');
      await emitter.runPeerDigestAndEmit(
        client,
        invite,
        'digest-1',
        operationId: 'op-emitter-mtls-1',
        peerId: 'peer-loopback-1',
      );
      await rig.coordinator.close();
      emitter.markPeerOfflineAndEmit('peer-loopback-1');

      await Future<void>.delayed(Duration.zero);

      expect(events.length, greaterThanOrEqualTo(4));
      for (final evt in events) {
        expect(evt['sessionId'], 'sess-emit-1');
        expect(evt['directRtcAvailable'], isFalse);
      }
      expect(events.first['executionMode'], 'peerOffload');
      expect(events.last['executionMode'], 'localFallback');
      expect(events.last['completedJobs'], 2);
      expect(emitter.latestEvent['completedJobs'], 2);
      expect(emitter.latestEvent['directRtcAvailable'], isFalse);
    },
  );

  test(
    'ComputeLiveEventEmitter rejects forged directRtcAvailable: true without polluting liveEvents',
    () async {
      final rig = _createCoordinator('sess-emit-forged');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final events = <Map<String, Object?>>[];
      final sub = emitter.liveEvents.listen(events.add);

      addTearDown(() async {
        await sub.cancel();
        await emitter.close();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      expect(
        () => emitter.registerPeerCapabilityAndEmit(<String, Object?>{
          'schema': 'studio.hwCodecCapability.v1',
          'peerId': 'peer-bad',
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

      await Future<void>.delayed(Duration.zero);
      expect(events, isEmpty);
    },
  );

  test(
    'ComputeLiveEventEmitter close() is idempotent and suppresses further emissions',
    () async {
      final rig = _createCoordinator('sess-emit-close');
      final bridge = ComputeScheduleLiveBridge(rig.coordinator);
      final emitter = ComputeLiveEventEmitter(bridge);
      final events = <Map<String, Object?>>[];
      final sub = emitter.liveEvents.listen(events.add);

      addTearDown(() async {
        await sub.cancel();
        await rig.coordinator.close();
        rig.repo.close();
        if (rig.dir.existsSync()) rig.dir.deleteSync(recursive: true);
      });

      emitter.emitCurrentSnapshot();
      await Future<void>.delayed(Duration.zero);
      expect(events, hasLength(1));

      await emitter.close();
      await emitter.close();
      expect(emitter.isClosed, isTrue);

      emitter.emitCurrentSnapshot();
      await Future<void>.delayed(Duration.zero);
      expect(events, hasLength(1));
    },
  );
}
