import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';

import 'peer_invite.dart';
import 'studio_peer_io.dart';

/// One-shot TLS dial that only reads the peer certificate.
/// Temporary acceptance is not installed into any business client.
final class PeerGuideConnector {
  /// Connects, reads peer certificate, then disconnects.
  /// No HTTP application data is sent before user confirmation.
  static Future<GuideConnectSession> observe({
    required String host,
    required int port,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final session = GuideConnectSession(hostAddress: host, hostPort: port);
    SecureSocket? socket;
    try {
      // Intentionally unpinned: temporary accept lives only in [session].
      socket = await SecureSocket.connect(
        host,
        port,
        context: SecurityContext(withTrustedRoots: false),
        onBadCertificate: (cert) {
          session.acceptObservedCertificate(
            certificatePem: _pemFromDer(cert.der),
            fingerprint: certificateFingerprint(cert),
          );
          return true;
        },
        timeout: timeout,
      ).timeout(timeout);
      final cert = socket.peerCertificate;
      if (cert != null && session.observedFingerprint == null) {
        session.acceptObservedCertificate(
          certificatePem: _pemFromDer(cert.der),
          fingerprint: certificateFingerprint(cert),
        );
      }
      if (session.observedFingerprint == null) {
        session.discarded = true;
        throw const StudioException('GUIDE_CONNECT_NO_CERT');
      }
      return session;
    } on SocketException {
      session.discarded = true;
      throw const StudioException('DIRECT_UNREACHABLE');
    } on HandshakeException {
      session.discarded = true;
      throw const StudioException('PEER_TLS_REJECTED');
    } on TimeoutException {
      session.discarded = true;
      throw const StudioException('DIRECT_UNREACHABLE');
    } finally {
      try {
        await socket?.close();
      } catch (_) {}
    }
  }

  static String _pemFromDer(List<int> der) {
    final b64 = base64.encode(der);
    final buf = StringBuffer('-----BEGIN CERTIFICATE-----\n');
    for (var i = 0; i < b64.length; i += 64) {
      final end = (i + 64 < b64.length) ? i + 64 : b64.length;
      buf.writeln(b64.substring(i, end));
    }
    buf.writeln('-----END CERTIFICATE-----');
    return buf.toString();
  }
}
