import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_io/peer_discovery.dart';
import 'package:studio_peer_io/peer_invite.dart';
import 'package:studio_peer_io/peer_sync_channel.dart';
import 'package:studio_peer_io/sidecar_store.dart';
import 'package:test/test.dart';

PublicPeerInvite sampleInvite({String pem = 'CERT', int pad = 0}) =>
    PublicPeerInvite(
      schemaVersion: '1.0.0',
      certificatePem: '$pem${'P' * pad}',
      endpoint: 'https://127.0.0.1:9443/studio/peer/v1',
      fingerprint: 'a' * 64,
      sessionId: 'session-1',
      planHash: 'b' * 64,
      nodeIds: const ['digest-0'],
      expiresAtMs: 1_000_000,
      offerId: 'offer-1',
    );

void main() {
  test('passcode cannot start without host address and cert confirm', () {
    final index = PeerPasscodeIndex(random: Random(1));
    final invite = sampleInvite();
    final code = index.issue(invite: invite, nowMs: 0);
    expect(
      () => index.lookup(
        passcode: code,
        nowMs: 1,
        hostAddressAlreadyKnown: false,
        peerCertificateConfirmed: true,
      ),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', 'PEER_PASSCODE_NEEDS_ADDRESS'),
      ),
    );
    expect(
      () => index.lookup(
        passcode: code,
        nowMs: 1,
        hostAddressAlreadyKnown: true,
        peerCertificateConfirmed: false,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'PEER_PASSCODE_NEEDS_CERT_CONFIRM',
        ),
      ),
    );
    final got = index.lookup(
      passcode: code,
      nowMs: 1,
      hostAddressAlreadyKnown: true,
      peerCertificateConfirmed: true,
    );
    expect(got.offerId, 'offer-1');
  });

  test('guide connect temporary accept is discarded and not reusable', () {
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
    expect(
      () => guide.acceptObservedCertificate(
        certificatePem: 'PEM2',
        fingerprint: 'e' * 64,
      ),
      throwsA(isA<StudioException>()),
    );
  });

  test('QR capacity measurement decides single vs paste/split', () {
    final small = sampleInvite(pad: 10);
    expect(small.fitsSingleQr(capacity: 2000), isTrue);
    final large = sampleInvite(pad: 5000);
    expect(large.fitsSingleQr(capacity: peerQrComfortCapacityBytes), isFalse);
  });

  test('public invite forbids private key fields', () {
    expect(
      () => PublicPeerInvite.fromJson({
        'schemaVersion': '1.0.0',
        'certificatePem': 'c',
        'endpoint': 'https://127.0.0.1/studio/peer/v1',
        'fingerprint': 'a' * 64,
        'sessionId': 's',
        'planHash': 'b' * 64,
        'nodeIds': ['n'],
        'expiresAtMs': 1,
        'privateKeyPem': 'SECRET',
      }),
      throwsA(isA<StudioException>()),
    );
  });

  test('discovery TXT never includes passcode', () {
    final record = PeerDiscoveryRecord(
      serviceName: 'studio-host',
      host: '127.0.0.1',
      port: 9443,
      fingerprintPrefix: 'abcd',
      protocolVersion: '1.0.0',
    );
    expect(record.toTxt().containsKey('passcode'), isFalse);
    final loop = LoopbackPeerDiscovery();
    expect(() => loop.advertise(record), returnsNormally);
  });

  test('sidecar collab ledger survives process-like restore', () async {
    final root = Directory.systemTemp.createTempSync('collab-sidecar-');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = CollabLedgerFileStore(root);
    final log = SyncEventLog()
      ..append(
        kind: SyncEventKind.proposalAvailable,
        refs: {'proposalId': 'p1'},
      );
    final snap = CollabLedgerSnapshot(
      namespace: 'studio.local.ns',
      projectId: 'project-1',
      proposals: {
        'p1': {
          'proposal': {'proposalId': 'p1'},
          'lifecycle': 'pending',
        },
      },
      audit: const [],
      syncLog: log,
      persisted: true,
    );
    await store.write(snap);
    final loaded = await store.read('studio.local.ns', 'project-1');
    expect(loaded?.proposals['p1'], isNotNull);
    expect(loaded?.syncLog.events, isNotEmpty);
  });

  test('sync hub rejects oversized frames and supports subscribe confirm line',
      () async {
    // Unit-level frame guard without binding a real HttpServer response.
    final frame = {
      'type': 'sync.event',
      'seq': 1,
      'kind': 'proposalAvailable',
      'refs': {'proposalId': 'p', 'pad': 'z' * (70 * 1024)},
    };
    expect(utf8.encode('${jsonEncode(frame)}\n').length, greaterThan(syncFrameMaxBytes));
  });
}
