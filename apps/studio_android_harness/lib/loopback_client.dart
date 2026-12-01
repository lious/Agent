import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_harness/loopback_compute_adapter.dart';

/// TCP client for the same-box loopback compute adapter.
/// Used with `adb reverse` on an emulator; not authenticated transport.
Future<Map<String, Object?>> sendLoopbackRequest(
  Map<String, Object?> request, {
  String host = '127.0.0.1',
  int port = loopbackComputeDefaultPort,
  Duration timeout = const Duration(seconds: 8),
}) async {
  final socket = await Socket.connect(host, port, timeout: timeout);
  try {
    final reply = utf8.decoder
        .bind(socket)
        .transform(const LineSplitter())
        .first
        .timeout(timeout);
    socket.writeln(jsonEncode(request));
    return Map<String, Object?>.from(jsonDecode(await reply) as Map);
  } finally {
    socket.destroy();
  }
}
