import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';

/// Digits-only passcode length bounds from the reviewed design.
const int peerPasscodeMinDigits = 6;
const int peerPasscodeMaxDigits = 8;
const int peerPasscodeMaxAttempts = 5;
const Duration peerPasscodeTtl = Duration(minutes: 5);

/// Soft QR capacity for a scannable invite that still carries certificatePem.
/// Measured against UTF-8 JSON length; callers decide split vs paste.
const int peerQrComfortCapacityBytes = 900;

final class PublicPeerInvite {
  PublicPeerInvite({
    required this.schemaVersion,
    required this.certificatePem,
    required this.endpoint,
    required this.fingerprint,
    required this.sessionId,
    required this.planHash,
    required this.nodeIds,
    required this.expiresAtMs,
    this.offerId,
  });

  final String schemaVersion;
  final String certificatePem;
  final String endpoint;
  final String fingerprint;
  final String sessionId;
  final String planHash;
  final List<String> nodeIds;
  final int expiresAtMs;
  final String? offerId;

  Map<String, Object?> toJson() => {
        'schemaVersion': schemaVersion,
        'certificatePem': certificatePem,
        'endpoint': endpoint,
        'fingerprint': fingerprint,
        'sessionId': sessionId,
        'planHash': planHash,
        'nodeIds': nodeIds,
        'expiresAtMs': expiresAtMs,
        if (offerId != null) 'offerId': offerId,
      };

  static PublicPeerInvite fromJson(Map<String, Object?> json) {
    if (json.containsKey('privateKeyPem') || json.containsKey('privatePem')) {
      throw const StudioException('PEER_INVITE_PRIVATE_FORBIDDEN');
    }
    return PublicPeerInvite(
      schemaVersion: json['schemaVersion'] as String,
      certificatePem: json['certificatePem'] as String,
      endpoint: json['endpoint'] as String,
      fingerprint: json['fingerprint'] as String,
      sessionId: json['sessionId'] as String,
      planHash: json['planHash'] as String,
      nodeIds: [
        for (final n in (json['nodeIds'] as List? ?? const [])) n as String
      ],
      expiresAtMs: json['expiresAtMs'] as int,
      offerId: json['offerId'] as String?,
    );
  }

  int encodedByteLength() => utf8.encode(jsonEncode(toJson())).length;

  bool fitsSingleQr({int capacity = peerQrComfortCapacityBytes}) =>
      encodedByteLength() <= capacity;
}

/// Host-side short-lived index. Passcode never carries the address.
final class PeerPasscodeIndex {
  PeerPasscodeIndex({Random? random}) : _random = random ?? Random.secure();

  final Random _random;
  final Map<String, _PasscodeEntry> _byCode = {};

  String issue({
    required PublicPeerInvite invite,
    required int nowMs,
    Duration ttl = peerPasscodeTtl,
    int digits = 6,
  }) {
    if (digits < peerPasscodeMinDigits || digits > peerPasscodeMaxDigits) {
      throw const StudioException('PEER_PASSCODE_DIGITS');
    }
    _purge(nowMs);
    final max = pow(10, digits).toInt();
    for (var attempt = 0; attempt < 32; attempt++) {
      final code = _random.nextInt(max).toString().padLeft(digits, '0');
      if (_byCode.containsKey(code)) continue;
      _byCode[code] = _PasscodeEntry(
        invite: invite,
        expiresAtMs: nowMs + ttl.inMilliseconds,
      );
      return code;
    }
    throw const StudioException('PEER_PASSCODE_EXHAUSTED');
  }

  /// Lookup requires the joiner already knows the host address.
  /// This index itself never returns an address to discover the host.
  PublicPeerInvite lookup({
    required String passcode,
    required int nowMs,
    required bool hostAddressAlreadyKnown,
    required bool peerCertificateConfirmed,
  }) {
    if (!hostAddressAlreadyKnown) {
      throw const StudioException('PEER_PASSCODE_NEEDS_ADDRESS');
    }
    if (!peerCertificateConfirmed) {
      throw const StudioException('PEER_PASSCODE_NEEDS_CERT_CONFIRM');
    }
    _purge(nowMs);
    final entry = _byCode[passcode];
    if (entry == null) {
      throw const StudioException('PEER_PASSCODE_UNKNOWN');
    }
    if (nowMs > entry.expiresAtMs) {
      _byCode.remove(passcode);
      throw const StudioException('PEER_PASSCODE_EXPIRED');
    }
    entry.attempts++;
    if (entry.attempts > peerPasscodeMaxAttempts) {
      _byCode.remove(passcode);
      throw const StudioException('PEER_PASSCODE_LOCKED');
    }
    return entry.invite;
  }

  void _purge(int nowMs) {
    _byCode.removeWhere((_, e) => nowMs > e.expiresAtMs);
  }
}

final class _PasscodeEntry {
  _PasscodeEntry({required this.invite, required this.expiresAtMs});
  final PublicPeerInvite invite;
  final int expiresAtMs;
  int attempts = 0;
}

/// Guide-connect policy: temporary accept is one-shot and never trusted.
final class GuideConnectSession {
  GuideConnectSession({required this.hostAddress, required this.hostPort});

  final String hostAddress;
  final int hostPort;
  String? observedFingerprint;
  String? observedCertificatePem;
  bool confirmed = false;
  bool discarded = false;

  /// Temporary acceptance of an unpinned certificate for THIS guide only.
  void acceptObservedCertificate({
    required String certificatePem,
    required String fingerprint,
  }) {
    if (discarded) throw const StudioException('GUIDE_CONNECT_DISCARDED');
    if (confirmed) throw const StudioException('GUIDE_CONNECT_ALREADY_CONFIRMED');
    observedCertificatePem = certificatePem;
    observedFingerprint = fingerprint;
  }

  /// User independently compared the full fingerprint with the host screen.
  void confirmFingerprint(String expectedFingerprint) {
    if (discarded) throw const StudioException('GUIDE_CONNECT_DISCARDED');
    if (observedFingerprint == null) {
      throw const StudioException('GUIDE_CONNECT_NO_CERT');
    }
    if (observedFingerprint != expectedFingerprint) {
      discarded = true;
      throw const StudioException('PAIRING_CONFIRMATION_MISMATCH');
    }
    confirmed = true;
  }

  /// End of guide connect: drop temporary acceptance; never leave it on a
  /// business client or trust store.
  Map<String, String>? takeConfirmedCertificateAndDiscard() {
    if (!confirmed || observedCertificatePem == null || observedFingerprint == null) {
      discarded = true;
      return null;
    }
    final out = {
      'certificatePem': observedCertificatePem!,
      'fingerprint': observedFingerprint!,
    };
    observedCertificatePem = null;
    observedFingerprint = null;
    discarded = true;
    confirmed = false;
    return out;
  }

  bool get maySendApplicationData => confirmed && !discarded;
}

String fingerprintSha256Der(List<int> der) => sha256.convert(der).toString();

String fingerprintFromPem(String pem) {
  final b64 = pem
      .split('\n')
      .where((l) => !l.startsWith('-----'))
      .join()
      .replaceAll(RegExp(r'\s'), '');
  return sha256.convert(base64.decode(b64)).toString();
}

Uint8List? decodePemBody(String pem) {
  final b64 = pem
      .split('\n')
      .where((l) => !l.startsWith('-----'))
      .join()
      .replaceAll(RegExp(r'\s'), '');
  try {
    return Uint8List.fromList(base64.decode(b64));
  } catch (_) {
    return null;
  }
}
