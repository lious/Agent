import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_harness/studio_harness.dart';
import 'package:test/test.dart';

Directory repoRoot() {
  var dir = Directory.current;
  while (true) {
    final pubspec = File('${dir.path}/pubspec.yaml');
    if (pubspec.existsSync() &&
        pubspec.readAsStringSync().contains('studio_workspace')) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError(
        'workspace root not found from ${Directory.current.path}',
      );
    }
    dir = parent;
  }
}

void main() {
  test(
    'loopback TCP adapter answers probe and digest-json on 127.0.0.1',
    () async {
      final server = await Process.start(
        Platform.resolvedExecutable,
        ['run', 'packages/studio_peer_io/tool/loopback_compute_server.dart'],
        environment: {
          ...Platform.environment,
          'STUDIO_LOOPBACK_COMPUTE_PORT': '0',
        },
        workingDirectory: repoRoot().path,
      );
      final listen = await server.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first
          .timeout(const Duration(seconds: 20));
      addTearDown(() {
        server.kill();
      });
      expect(listen, startsWith('LISTEN 127.0.0.1:'));
      final port = int.parse(listen.split(':').last);
      final socket = await Socket.connect(
        InternetAddress.loopbackIPv4,
        port,
        timeout: const Duration(seconds: 5),
      );
      addTearDown(socket.destroy);
      final replies = <Map<String, Object?>>[];
      final waiters = <Completer<void>>[];
      utf8.decoder.bind(socket).transform(const LineSplitter()).listen((line) {
        replies.add(Map<String, Object?>.from(jsonDecode(line) as Map));
        if (waiters.isNotEmpty) {
          waiters.removeAt(0).complete();
        }
      });

      Future<Map<String, Object?>> send(Map<String, Object?> request) async {
        socket.writeln(jsonEncode(request));
        if (replies.isEmpty) {
          final waiter = Completer<void>();
          waiters.add(waiter);
          await waiter.future.timeout(const Duration(seconds: 5));
        }
        return replies.removeAt(0);
      }

      final probe = await send(loopbackProbeRequest());
      requireLoopbackOk(probe, 'probe');
      expect(probe['expectedStoreUserVersion'], 9);
      expect(probe['physicalE2e'], 'PLAY_LAN_PHYSICAL_E2E_UNCLAIMED');

      const payload = {'title': 'linux-loopback'};
      final compute = await send(
        loopbackComputeRequest(
          handlerId: 'core.digest-json',
          input: {'payload': payload},
        ),
      );
      requireLoopbackOk(compute, 'compute');
      expect((compute['result'] as Map)['sha256'], harnessHash(payload));
    },
  );
}
