import 'dart:async';

import 'package:studio_contracts/studio_contracts.dart';

/// Bonjour/mDNS discovery record. Never carries a passcode.
final class PeerDiscoveryRecord {
  const PeerDiscoveryRecord({
    required this.serviceName,
    required this.host,
    required this.port,
    required this.fingerprintPrefix,
    required this.protocolVersion,
  });

  final String serviceName;
  final String host;
  final int port;
  final String fingerprintPrefix;
  final String protocolVersion;

  Map<String, Object?> toTxt() => {
        'name': serviceName,
        'port': port,
        'fp': fingerprintPrefix,
        'v': protocolVersion,
      };
}

abstract interface class PeerDiscovery {
  Future<void> advertise(PeerDiscoveryRecord record);
  Future<void> stopAdvertising();
  Stream<PeerDiscoveryRecord> browse();
  Future<void> close();
}

/// Web and unsupported hosts.
final class UnavailablePeerDiscovery implements PeerDiscovery {
  @override
  Future<void> advertise(PeerDiscoveryRecord record) async {
    throw const StudioException('PEER_DISCOVERY_UNAVAILABLE');
  }

  @override
  Future<void> stopAdvertising() async {}

  @override
  Stream<PeerDiscoveryRecord> browse() =>
      Stream.error(const StudioException('PEER_DISCOVERY_UNAVAILABLE'));

  @override
  Future<void> close() async {}
}

/// In-process discovery for logic tests (not real mDNS / Bonjour).
final class LoopbackPeerDiscovery implements PeerDiscovery {
  final _records = <PeerDiscoveryRecord>[];
  final _controller = StreamController<PeerDiscoveryRecord>.broadcast();

  @override
  Future<void> advertise(PeerDiscoveryRecord record) async {
    _records.removeWhere((r) => r.serviceName == record.serviceName);
    _records.add(record);
    _controller.add(record);
  }

  @override
  Future<void> stopAdvertising() async {
    _records.clear();
  }

  @override
  Stream<PeerDiscoveryRecord> browse() async* {
    for (final r in List<PeerDiscoveryRecord>.from(_records)) {
      yield r;
    }
    yield* _controller.stream;
  }

  @override
  Future<void> close() async {
    await _controller.close();
  }
}
