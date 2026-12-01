// Local DEVELOPMENT loopback adapter for the Linux + Web + Android harness.
// Not authenticated device transport, not a physical-device or XD-010 path,
// and not a direct-RTC retry.
import 'dart:convert';
import 'dart:io';

import 'package:studio_harness/loopback_compute_adapter.dart';

Future<void> main(List<String> args) async {
  final port = int.parse(
    Platform.environment['STUDIO_LOOPBACK_COMPUTE_PORT'] ??
        '$loopbackComputeDefaultPort',
  );
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('LISTEN ${server.address.address}:${server.port}');
  await stdout.flush();
  await for (final socket in server) {
    utf8.decoder
        .bind(socket)
        .transform(const LineSplitter())
        .listen(
          (line) {
            if (line.isEmpty) return;
            Object? raw;
            try {
              raw = jsonDecode(line);
            } on FormatException {
              socket.writeln(jsonEncode(loopbackErrorReply('LOOPBACK_SCHEMA')));
              return;
            }
            socket.writeln(jsonEncode(handleLoopbackRequest(raw)));
          },
          onError: (_) {
            socket.writeln(jsonEncode(loopbackErrorReply('LOOPBACK_SCHEMA')));
          },
        );
  }
}
