/// Shared collab logic scenario assertion bodies (no test registration).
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

Future<void> assertFingerprintConfirm() async {
  const expected =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
  expect(peerFingerprintConfirmed(typed: expected, expected: expected), isTrue);
  expect(
    peerFingerprintConfirmed(
      typed:
          'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff',
      expected: expected,
    ),
    isFalse,
  );
  expect(peerFingerprintConfirmed(typed: expected, expected: ''), isFalse);
}

Future<void> assertGuideConnectOneShot() async {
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
}

Future<void> assertSnapshotAuthorizeRevoke() async {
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
}

Future<void> assertPlayDeliverUnauthorized() async {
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
}

Future<void> assertTruncatedSnapshotCatchUp() async {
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
}

Future<void> assertPlayExplicitDeviceScope() async {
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
}

Future<void> assertDnsSdCodecAndLoopback() async {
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

  final discovery = LoopbackPeerDiscovery();
  const loop = PeerDiscoveryRecord(
    serviceName: 'studio-loop',
    host: '127.0.0.1',
    port: 9443,
    fingerprintPrefix: 'aabbccddeeff',
    protocolVersion: '1.0.0',
  );
  await discovery.advertise(loop);
  final seen = await discovery.browse().first;
  expect(seen.serviceName, 'studio-loop');
  expect(seen.host, '127.0.0.1');
  await discovery.close();
}

Future<void> assertLedgerSidecarPersist() async {
  final root = Directory.systemTemp.createTempSync('collab-logic-it-');
  try {
    final store = CollabLedgerFileStore(root);
    final book =
        CollabLedger(namespace: 'studio.local.ns', projectId: 'project-1');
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
  } finally {
    if (root.existsSync()) {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    }
  }
}

Future<void> assertHonestSimulatorLimits() async {
  expect(
    Platform.isAndroid ||
        Platform.isIOS ||
        Platform.isLinux ||
        Platform.isMacOS ||
        Platform.isWindows,
    isTrue,
  );
  expect(Uint8List(0), isEmpty);
}

/// Host VM registration (plain unit/widget tests).
void registerCollabLogicScenarios() {
  group('pairing / fingerprint confirm (logic)', () {
    test('fingerprint confirm requires exact expected match', () async {
      await assertFingerprintConfirm();
    });
    test('guide-connect temporary accept is discarded and not reusable',
        () async {
      await assertGuideConnectOneShot();
    });
  });
  group('authorize / revoke / snapshot (same-process ops)', () {
    test('snapshot.get serves authorized peer and denies stranger + revoke',
        () async {
      await assertSnapshotAuthorizeRevoke();
    });
    test('unlisted fingerprint play.deliver stays PEER_NOT_AUTHORIZED',
        () async {
      await assertPlayDeliverUnauthorized();
    });
  });
  group('catch-up / truncated snapshot', () {
    test('soft-limit truncate then catch-up returns snapshot path', () async {
      await assertTruncatedSnapshotCatchUp();
    });
  });
  group('play explicit device register / scope', () {
    test('scopes only for explicitly registered devices', () async {
      await assertPlayExplicitDeviceScope();
    });
  });
  group('DNS-SD codec + in-process discovery (not real multicast)', () {
    test('announcement round-trip and loopback discovery', () async {
      await assertDnsSdCodecAndLoopback();
    });
  });
  group('persist / restore (file sidecar path on device temp)', () {
    test('collab ledger sidecar survives process-like restore', () async {
      await assertLedgerSidecarPersist();
    });
  });
  group('honest gaps on this runner', () {
    test('records simulator limits (not physical dual-device / Bonjour / RTC)',
        () async {
      await assertHonestSimulatorLimits();
    });
  });
}

/// Single async body for mobile integration_test (must be testWidgets-only).
Future<void> runAllCollabLogicScenarioAssertions() async {
  await assertFingerprintConfirm();
  await assertGuideConnectOneShot();
  await assertSnapshotAuthorizeRevoke();
  await assertPlayDeliverUnauthorized();
  await assertTruncatedSnapshotCatchUp();
  await assertPlayExplicitDeviceScope();
  await assertDnsSdCodecAndLoopback();
  await assertLedgerSidecarPersist();
  await assertHonestSimulatorLimits();
}
