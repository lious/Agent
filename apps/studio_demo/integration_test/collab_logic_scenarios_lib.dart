/// Shared collab logic scenario assertions for host VM and mobile simulators.
///
/// Same-host / same-device only. Not physical dual-device, real Bonjour LAN,
/// or Web RTC.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_io/collab_peer_sync_ops.dart';
import 'package:studio_peer_io/peer_discovery.dart';
import 'package:studio_peer_io/peer_invite.dart';
import 'package:studio_peer_io/sidecar_store.dart';
import 'package:studio_peer_io/src/dns_sd_codec.dart';
import 'package:studio_peer_ui/peer_invite_fields.dart';
import 'package:studio_play/studio_play.dart';

void registerCollabLogicScenarios() {
  group('pairing / fingerprint confirm (logic)', () {
    test('fingerprint confirm requires exact expected match', () {
      const expected =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      expect(
        peerFingerprintConfirmed(typed: expected, expected: expected),
        isTrue,
      );
      expect(
        peerFingerprintConfirmed(
          typed:
              'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff',
          expected: expected,
        ),
        isFalse,
      );
      expect(
        peerFingerprintConfirmed(typed: expected, expected: ''),
        isFalse,
      );
    });

    test('guide-connect temporary accept is discarded and not reusable', () {
      final guide = GuideConnectSession(hostAddress: '127.0.0.1', hostPort: 1);
      guide.acceptObservedCertificate(
        certificatePem: 'PEM',
        fingerprint: 'f' * 64,
      );
      expect(guide.maySendApplicationData, isFalse);
      guide.confirmFingerprint('f' * 64);
      expect(guide.maySendApplicationData, isTrue);
      final taken = guide.takeConfirmedCertificateAndDiscard();
      expect(taken?['fingerprint'], 'f' * 64);
      expect(guide.discarded, isTrue);
      expect(guide.maySendApplicationData, isFalse);
    });
  });

  group('authorize / revoke / snapshot (same-process ops)', () {
    test('snapshot.get serves authorized peer and denies stranger + revoke',
        () async {
      final book = CollabLedger(namespace: 'n', projectId: 'p');
      book.syncLog.append(
        kind: SyncEventKind.playEvent,
        refs: {'playEventId': 'e1'},
      );
      book.syncLog.truncateWithSnapshot({
        'id': 'snap-big',
        'kind': 'collab-play-history',
        'visibilityGate': {'scope': 'public'},
        'proposals': {
          'p1': {'data': 'y' * (70 * 1024)},
        },
        'playEnvelopes': {},
      });
      final ops = CollabPeerSyncOps(
        ledger: book,
        authorizedFingerprints: {'peer-fp'},
      );

      final chunk = await ops.handle('peer-fp', {
        'operation': 'snapshot.get',
        'snapshotId': 'snap-big',
        'chunkIndex': 0,
      });
      expect(chunk!['type'], 'sync.snapshot.chunk');
      expect(chunk['chunkCount'], greaterThan(1));
      final encoded = utf8.encode(jsonEncode(chunk));
      expect(encoded.length, lessThanOrEqualTo(64 * 1024));

      await expectLater(
        ops.handle('stranger-fp', {
          'operation': 'snapshot.get',
          'snapshotId': 'snap-big',
          'chunkIndex': 0,
        }),
        throwsA(
          isA<StudioException>()
              .having((e) => e.code, 'code', 'PEER_NOT_AUTHORIZED'),
        ),
      );

      ops.authorizedFingerprints = {};
      await expectLater(
        ops.handle('peer-fp', {
          'operation': 'snapshot.get',
          'snapshotId': 'snap-big',
          'chunkIndex': 0,
        }),
        throwsA(
          isA<StudioException>()
              .having((e) => e.code, 'code', 'PEER_NOT_AUTHORIZED'),
        ),
      );
    });

    test('unlisted fingerprint play.deliver stays PEER_NOT_AUTHORIZED', () async {
      final book = CollabLedger(namespace: 'n', projectId: 'p');
      final ops = CollabPeerSyncOps(
        ledger: book,
        authorizedFingerprints: {'peer-fp'},
        localHostFingerprint: 'host-fp',
        playDeliver: (fp, body) async => {'accepted': true},
      );
      await expectLater(
        ops.handle('stranger-fp', {
          'operation': 'play.deliver',
          'envelope': {'sessionId': 's', 'seq': 1, 'kind': 'event'},
        }),
        throwsA(
          isA<StudioException>()
              .having((e) => e.code, 'code', 'PEER_NOT_AUTHORIZED'),
        ),
      );
    });
  });

  group('catch-up / truncated snapshot', () {
    test('soft-limit truncate then catch-up returns snapshot path', () {
      final book = CollabLedger(
        namespace: 'n',
        projectId: 'p',
        syncLogSoftLimit: 3,
      );
      for (var i = 0; i < 3; i++) {
        book.notePlayEvent(playEventId: 'play-$i', scope: 'public');
      }
      expect(book.syncLog.lowestSeq, greaterThan(1));
      final page = book.syncLog.catchUp(
        sinceSeq: 0,
        visibleToRequester: (_) => true,
      );
      expect(
        page.events.any((e) => e['type'] == 'sync.snapshot') ||
            page.snapshotRef != null,
        isTrue,
      );
    });
  });

  group('play explicit device register / scope', () {
    test('scopes only for explicitly registered devices', () {
      final session = PlaySession.crew(
        id: 'crew-1',
        namespace: Namespace('studio', 'local', 'play'),
        hostPersonId: 'host',
        hostDeviceId: 'host-device',
      );
      expect(session.scopesForRegisteredDevice('peer-os-device'), isNull);
      session.addPerson(id: 'ben', label: 'Ben');
      session.addDevice(
        id: 'peer-os-device',
        personId: 'ben',
        kind: DeviceKind.privateClient,
        scopes: {TrustScope.public, TrustScope.crewConfidential},
      );
      expect(
        session.scopesForRegisteredDevice('peer-os-device'),
        {'public', 'crew.confidential'},
      );
    });
  });

  group('DNS-SD codec + in-process discovery (not real multicast)', () {
    test('announcement round-trip via codec', () {
      const sample = PeerDiscoveryRecord(
        serviceName: 'studio-a1b2c3d4',
        host: '192.168.1.8',
        port: 8443,
        fingerprintPrefix: 'a1b2c3d4e5f6',
        protocolVersion: '1.0.0',
      );
      final bytes = encodeDnsSdAnnouncement(sample);
      final decoded = decodeDnsSdPacket(bytes);
      expect(decoded.records, hasLength(1));
      final record = decoded.records.single;
      expect(record.serviceName, sample.serviceName);
      expect(record.host, sample.host);
      expect(record.port, sample.port);
      expect(record.fingerprintPrefix, sample.fingerprintPrefix);
    });

    test('loopback discovery advertises without multicast', () async {
      final discovery = LoopbackPeerDiscovery();
      addTearDown(discovery.close);
      const record = PeerDiscoveryRecord(
        serviceName: 'studio-loop',
        host: '127.0.0.1',
        port: 9443,
        fingerprintPrefix: 'aabbccddeeff',
        protocolVersion: '1.0.0',
      );
      await discovery.advertise(record);
      final seen = await discovery.browse().first;
      expect(seen.serviceName, 'studio-loop');
      expect(seen.host, '127.0.0.1');
    });
  });

  group('persist / restore (file sidecar path on device temp)', () {
    test('collab ledger sidecar survives process-like restore', () async {
      final root = Directory.systemTemp.createTempSync('collab-logic-it-');
      addTearDown(() {
        if (root.existsSync()) root.deleteSync(recursive: true);
      });
      final store = CollabLedgerFileStore(root);
      final book = CollabLedger(namespace: 'studio.local.ns', projectId: 'project-1');
      book.notePlayEvent(playEventId: 'play-1', scope: 'public');
      await store.write(book.snapshot(markPersisted: true));
      final loaded = await store.read('studio.local.ns', 'project-1');
      expect(loaded, isNotNull);
      expect(loaded!.syncLog.events, isNotEmpty);
      expect(loaded.projectId, 'project-1');
      final restored = CollabLedger(
        namespace: 'studio.local.ns',
        projectId: 'project-1',
      );
      restored.restore(loaded);
      expect(restored.syncLog.events, isNotEmpty);
    });
  });

  group('honest gaps on this runner', () {
    test('records simulator limits (not physical dual-device / Bonjour / RTC)',
        () {
      // Evidence marker for the report matrix: this file never claims these.
      expect(Platform.isAndroid || Platform.isIOS || Platform.isLinux ||
          Platform.isMacOS || Platform.isWindows, isTrue);
      // Real LAN Bonjour multicast, physical two-device pairing, and Web RTC
      // remain untested / blocked outside this suite.
      expect(Uint8List(0), isEmpty);
    });
  });
}
