import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';

const int peerSyncMaxSubscriptions = 8;
const Duration peerSyncKeepaliveInterval = Duration(seconds: 3);
const Duration peerSyncFrameReadTimeout = Duration(seconds: 30);

final class PeerSyncSubscription {
  PeerSyncSubscription({
    required this.fingerprint,
    required this.grantId,
    required this.permissionEpoch,
    required this.response,
    required this.onClosed,
  });

  final String fingerprint;
  final String grantId;
  final int permissionEpoch;
  final HttpResponse response;
  final void Function(PeerSyncSubscription sub) onClosed;
  bool closed = false;
  Timer? _keepalive;

  Future<void> writeFrame(Map<String, Object?> frame) async {
    if (closed) throw const StudioException('SYNC_SUBSCRIPTION_CLOSED');
    final line = '${jsonEncode(frame)}\n';
    final bytes = utf8.encode(line);
    if (bytes.length > syncFrameMaxBytes) {
      throw const StudioException('SYNC_FRAME_TOO_LARGE');
    }
    response.add(bytes);
    await response.flush();
  }

  void startKeepalive({
    required Future<bool> Function() stillAuthorized,
    required Map<String, Object?> Function() keepaliveFrame,
  }) {
    _keepalive?.cancel();
    _keepalive = Timer.periodic(peerSyncKeepaliveInterval, (_) async {
      try {
        if (!await stillAuthorized()) {
          await close();
          return;
        }
        await writeFrame(keepaliveFrame());
      } catch (_) {
        await close();
      }
    });
  }

  Future<void> close() async {
    if (closed) return;
    closed = true;
    _keepalive?.cancel();
    _keepalive = null;
    try {
      await response.close();
    } catch (_) {}
    onClosed(this);
  }
}

final class PeerSyncHub {
  PeerSyncHub({this.maxSubscriptions = peerSyncMaxSubscriptions});

  final int maxSubscriptions;
  final List<PeerSyncSubscription> _subs = [];

  int get activeCount => _subs.length;

  Future<PeerSyncSubscription> admit({
    required String fingerprint,
    required String grantId,
    required int permissionEpoch,
    required HttpResponse response,
  }) async {
    if (_subs.length >= maxSubscriptions) {
      throw const StudioException('PEER_SYNC_BUSY');
    }
    response.bufferOutput = false;
    response.contentLength = -1;
    final sub = PeerSyncSubscription(
      fingerprint: fingerprint,
      grantId: grantId,
      permissionEpoch: permissionEpoch,
      response: response,
      onClosed: _subs.remove,
    );
    _subs.add(sub);
    await sub.writeFrame({
      'type': 'sync.subscribe.ok',
      'grantId': grantId,
      'permissionEpoch': permissionEpoch,
    });
    return sub;
  }

  Future<void> publish(
    Map<String, Object?> frame, {
    required bool Function(PeerSyncSubscription sub) allow,
  }) async {
    final encoded = utf8.encode('${jsonEncode(frame)}\n');
    if (encoded.length > syncFrameMaxBytes) {
      throw const StudioException('SYNC_FRAME_TOO_LARGE');
    }
    for (final sub in List<PeerSyncSubscription>.from(_subs)) {
      if (!allow(sub) || sub.closed) continue;
      try {
        await sub.writeFrame(frame);
      } catch (_) {
        await sub.close();
      }
    }
  }

  Future<void> revokeFingerprint(String fingerprint) async {
    for (final sub in List<PeerSyncSubscription>.from(_subs)) {
      if (sub.fingerprint == fingerprint) await sub.close();
    }
  }

  Future<void> closeAll() async {
    for (final sub in List<PeerSyncSubscription>.from(_subs)) {
      await sub.close();
    }
  }
}

/// Streaming subscribe reader: first line = confirm, later lines = frames.
final class PeerSyncStreamReader {
  PeerSyncStreamReader(this._stream);

  final Stream<List<int>> _stream;
  final BytesBuilder _buffer = BytesBuilder(copy: false);
  StreamSubscription<List<int>>? _sub;
  final StreamController<String> _lines = StreamController<String>.broadcast();
  bool _started = false;

  Stream<String> get lines => _lines.stream;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    _sub = _stream.listen(
      (chunk) {
        _buffer.add(chunk);
        _emitLines();
      },
      onError: _lines.addError,
      onDone: () async {
        if (_buffer.length > 0) {
          _lines.addError(const StudioException('SYNC_FRAME_INCOMPLETE'));
        }
        await _lines.close();
      },
      cancelOnError: true,
    );
  }

  void _emitLines() {
    final data = _buffer.takeBytes();
    var start = 0;
    for (var i = 0; i < data.length; i++) {
      if (data[i] == 10) {
        // newline
        final lineBytes = data.sublist(start, i);
        if (lineBytes.length > syncFrameMaxBytes) {
          _lines.addError(const StudioException('SYNC_FRAME_TOO_LARGE'));
          return;
        }
        final decoded = utf8.decode(lineBytes);
        _lines.add(decoded);
        _offerLine(decoded);
        start = i + 1;
      }
    }
    if (start < data.length) {
      final rest = data.sublist(start);
      if (rest.length > syncFrameMaxBytes) {
        _lines.addError(const StudioException('SYNC_FRAME_TOO_LARGE'));
        return;
      }
      _buffer.add(rest);
    }
  }

  final List<String> _queued = <String>[];
  Completer<String>? _waiter;

  void _offerLine(String line) {
    final waiter = _waiter;
    if (waiter != null && !waiter.isCompleted) {
      _waiter = null;
      waiter.complete(line);
    } else {
      _queued.add(line);
    }
  }

  Future<Map<String, Object?>> readJsonLine({
    Duration timeout = peerSyncFrameReadTimeout,
  }) async {
    await start();
    late final String line;
    if (_queued.isNotEmpty) {
      line = _queued.removeAt(0);
    } else {
      final waiter = Completer<String>();
      _waiter = waiter;
      line = await waiter.future.timeout(timeout);
    }
    final value = jsonDecode(line);
    if (value is! Map) throw const StudioException('PEER_SCHEMA');
    return Map<String, Object?>.from(value);
  }

  Future<void> cancel() async {
    await _sub?.cancel();
    if (!_lines.isClosed) await _lines.close();
  }
}
