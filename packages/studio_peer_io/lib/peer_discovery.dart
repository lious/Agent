import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_io/src/dns_sd_codec.dart';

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


/// Merge decoded DNS-SD records for browse: emit once per content, drop TTL 0.
final class DnsSdBrowseMerge {
  final Map<String, PeerDiscoveryRecord> _known = {};

  Iterable<String> get knownServiceNames => _known.keys;

  List<PeerDiscoveryRecord> ingest(List<PeerDiscoveryRecord> records) {
    final emitted = <PeerDiscoveryRecord>[];
    for (final record in records) {
      final previous = _known[record.serviceName];
      if (previous != null &&
          previous.host == record.host &&
          previous.port == record.port &&
          previous.fingerprintPrefix == record.fingerprintPrefix &&
          previous.protocolVersion == record.protocolVersion) {
        continue;
      }
      _known[record.serviceName] = record;
      emitted.add(record);
    }
    return emitted;
  }

  /// Apply raw records so TTL 0 (goodbye) can clear known instances.
  List<PeerDiscoveryRecord> ingestRaw(List<DnsSdRawRecord> rawRecords) {
    final gone = <String>{};
    for (final rr in rawRecords) {
      if (rr.ttl != 0) continue;
      if (rr.type == dnsSdTypePtr ||
          rr.type == dnsSdTypeSrv ||
          rr.type == dnsSdTypeTxt ||
          rr.type == dnsSdTypeA) {
        final firstLabel = rr.name.split('.').first;
        for (final key in _known.keys.toList()) {
          if (key == firstLabel ||
              rr.name.startsWith('$key.') ||
              dnsSdNamesEqual(rr.name, '${key}.local')) {
            gone.add(key);
          }
        }
      }
    }
    for (final key in gone) {
      _known.remove(key);
    }
    return const [];
  }
}

/// Native mDNS/DNS-SD discovery for platforms where UDP multicast works.
///
/// Web keeps [UnavailablePeerDiscovery]. Passing codec tests or this class
/// existing does not prove LAN multicast or other platforms.
final class NativeMdnsPeerDiscovery implements PeerDiscovery {
  NativeMdnsPeerDiscovery({
    Future<bool> Function()? multicastAvailable,
    Random? random,
  })  : _multicastAvailable = multicastAvailable ?? (() async => true),
        _random = random ?? Random();

  final Future<bool> Function() _multicastAvailable;
  final Random _random;

  RawDatagramSocket? _socket;
  PeerDiscoveryRecord? _advertised;
  StreamSubscription<RawSocketEvent>? _socketSub;
  final _browseController =
      StreamController<PeerDiscoveryRecord>.broadcast(sync: false);
  Timer? _browseTimer;
  final _merge = DnsSdBrowseMerge();
  var _closed = false;
  Completer<void>? _advertiseCompleter;
  var _probing = false;

  static final _multicastAddress = InternetAddress('224.0.0.251');
  static const _mdnsPort = 5353;

  Future<void> _ensureSocket() async {
    if (!await _multicastAvailable()) {
      throw const StudioException('PEER_DISCOVERY_UNAVAILABLE');
    }
    if (_socket != null) return;
    try {
      final socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        _mdnsPort,
        reuseAddress: true,
      );
      socket.multicastHops = 255;
      socket.joinMulticast(_multicastAddress);
      _socket = socket;
      _socketSub = socket.listen(_onSocketEvent, onError: (_) {}, onDone: () {});
    } catch (_) {
      await _tearDownSocket();
      throw const StudioException('PEER_DISCOVERY_UNAVAILABLE');
    }
  }

  void _send(Uint8List bytes, {InternetAddress? address, int? port}) {
    final socket = _socket;
    if (socket == null) return;
    socket.send(
      bytes,
      address ?? _multicastAddress,
      port ?? _mdnsPort,
    );
  }

  void _onSocketEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    final socket = _socket;
    if (socket == null) return;
    final datagram = socket.receive();
    if (datagram == null) return;
    final decoded = decodeDnsSdPacket(Uint8List.fromList(datagram.data));
    final advertised = _advertised;
    if (advertised != null) {
      _checkConflict(decoded, advertised);
      if (!_probing) {
        _answerQuestions(decoded, advertised, datagram);
      }
    }
    if (!_browseController.isClosed) {
      final emitted = _merge.ingest(decoded.records);
      for (final record in emitted) {
        _browseController.add(record);
      }
      _merge.ingestRaw(decoded.rawRecords);
    }
  }

  void _checkConflict(DnsSdDecodedPacket decoded, PeerDiscoveryRecord own) {
    final ownInstance = '${own.serviceName}.$dnsSdServiceType';
    final ownHost = '${own.serviceName}.local';
    final ownSrv = _encodeSrvRdata(own);
    final ownTxt = _encodeTxtRdata(own);
    final ownA = Uint8List.fromList([
      for (final part in own.host.split('.')) int.parse(part),
    ]);
    for (final rr in decoded.rawRecords) {
      if (rr.type == dnsSdTypeSrv && dnsSdNamesEqual(rr.name, ownInstance)) {
        if (!_bytesEqual(ownSrv, rr.rdata)) {
          unawaited(_abortConflict(_advertiseCompleter));
          return;
        }
      } else if (rr.type == dnsSdTypeTxt &&
          dnsSdNamesEqual(rr.name, ownInstance)) {
        if (!_bytesEqual(ownTxt, rr.rdata)) {
          unawaited(_abortConflict(_advertiseCompleter));
          return;
        }
      } else if (rr.type == dnsSdTypeA && dnsSdNamesEqual(rr.name, ownHost)) {
        if (!_bytesEqual(ownA, rr.rdata)) {
          unawaited(_abortConflict(_advertiseCompleter));
          return;
        }
      }
    }
  }

  Uint8List _encodeSrvRdata(PeerDiscoveryRecord record) {
    final out = BytesBuilder(copy: false);
    void u16(int value) {
      out.addByte((value >> 8) & 0xff);
      out.addByte(value & 0xff);
    }

    void writeName(String name) {
      for (final label in name.split('.')) {
        final bytes = label.codeUnits;
        out.addByte(bytes.length);
        out.add(bytes);
      }
      out.addByte(0);
    }

    u16(0);
    u16(0);
    u16(record.port);
    writeName('${record.serviceName}.local');
    return out.toBytes();
  }

  Uint8List _encodeTxtRdata(PeerDiscoveryRecord record) {
    final out = BytesBuilder(copy: false);
    for (final entry in [
      'name=${record.serviceName}',
      'port=${record.port}',
      'fp=${record.fingerprintPrefix}',
      'v=${record.protocolVersion}',
    ]) {
      final bytes = entry.codeUnits;
      out.addByte(bytes.length);
      out.add(bytes);
    }
    return out.toBytes();
  }

  bool _bytesEqual(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _abortConflict(Completer<void>? completer) async {
    final current = _advertised;
    _advertised = null;
    _probing = false;
    if (current != null) {
      try {
        _send(encodeDnsSdGoodbye(current));
      } catch (_) {}
    }
    await _tearDownSocket();
    if (completer != null && !completer.isCompleted) {
      completer.completeError(
        const StudioException('PEER_DISCOVERY_NAME_CONFLICT'),
      );
    }
  }

  void _answerQuestions(
    DnsSdDecodedPacket decoded,
    PeerDiscoveryRecord own,
    Datagram datagram,
  ) {
    if (!decoded.isResponse && decoded.questions.isEmpty) {
      // Probe from others already handled in conflict check.
    }
    for (final question in decoded.questions) {
      final name = question.name;
      final type = question.type;
      final instance = '${own.serviceName}.$dnsSdServiceType';
      final hostName = '${own.serviceName}.local';
      Uint8List? response;
      if (dnsSdNamesEqual(name, dnsSdServiceType) &&
          (type == dnsSdTypePtr || type == dnsSdTypeAny)) {
        response = encodeDnsSdAnnouncement(own);
      } else if (dnsSdNamesEqual(name, instance) &&
          (type == dnsSdTypeSrv ||
              type == dnsSdTypeTxt ||
              type == dnsSdTypeAny)) {
        response = encodeDnsSdAnnouncement(own);
      } else if (dnsSdNamesEqual(name, hostName) &&
          (type == dnsSdTypeA || type == dnsSdTypeAny)) {
        response = encodeDnsSdAnnouncement(own);
      }
      if (response == null) continue;
      final unicast = question.qu || datagram.port != _mdnsPort;
      if (unicast) {
        _send(response, address: datagram.address, port: datagram.port);
      } else {
        _send(response);
      }
    }
  }

  @override
  Future<void> advertise(PeerDiscoveryRecord record) async {
    if (_closed) {
      throw const StudioException('PEER_DISCOVERY_UNAVAILABLE');
    }
    if (_advertised != null) {
      final previous = _advertised!;
      _send(encodeDnsSdGoodbye(previous));
      _advertised = null;
    }
    await _ensureSocket();
    final completer = Completer<void>();
    _advertiseCompleter = completer;
    _probing = true;
    try {
      final delayMs = _random.nextInt(251);
      await Future<void>.delayed(Duration(milliseconds: delayMs));
      for (var i = 0; i < 3; i++) {
        if (completer.isCompleted) break;
        _send(encodeDnsSdProbe(record));
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (completer.isCompleted) {
        await completer.future;
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (completer.isCompleted) {
        await completer.future;
        return;
      }
      _probing = false;
      _advertised = record;
      _send(encodeDnsSdAnnouncement(record));
      await Future<void>.delayed(const Duration(seconds: 1));
      if (completer.isCompleted) {
        await completer.future;
        return;
      }
      _send(encodeDnsSdAnnouncement(record));
      if (!completer.isCompleted) completer.complete();
      await completer.future;
    } catch (error) {
      _probing = false;
      _advertised = null;
      rethrow;
    } finally {
      if (identical(_advertiseCompleter, completer)) {
        _advertiseCompleter = null;
      }
    }
  }

  @override
  Future<void> stopAdvertising() async {
    final current = _advertised;
    _advertised = null;
    if (current != null) {
      try {
        _send(encodeDnsSdGoodbye(current));
      } catch (_) {}
    }
  }

  @override
  Stream<PeerDiscoveryRecord> browse() {
    if (_closed) {
      return Stream.error(const StudioException('PEER_DISCOVERY_UNAVAILABLE'));
    }
    Future<void>(() async {
      try {
        await _ensureSocket();
        void sendQuery() {
          _send(encodeDnsSdBrowseQuery());
        }

        sendQuery();
        _browseTimer?.cancel();
        _browseTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          sendQuery();
        });
      } catch (error) {
        if (!_browseController.isClosed) {
          _browseController.addError(error);
        }
      }
    });
    return _browseController.stream;
  }

  Future<void> _tearDownSocket() async {
    _browseTimer?.cancel();
    _browseTimer = null;
    await _socketSub?.cancel();
    _socketSub = null;
    _socket?.close();
    _socket = null;
  }

  @override
  Future<void> close() async {
    _closed = true;
    await stopAdvertising();
    await _tearDownSocket();
    if (!_browseController.isClosed) {
      await _browseController.close();
    }
  }
}
