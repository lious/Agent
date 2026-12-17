import 'dart:async';
import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_peer_io/peer_sync_channel.dart';
import 'package:test/test.dart';

void main() {
  test('stream reader splits confirm and frames on newlines', () async {
    final controller = StreamController<List<int>>();
    final reader = PeerSyncStreamReader(controller.stream);
    final lines = <String>[];
    final sub = reader.lines.listen(lines.add);
    await reader.start();
    controller.add(utf8.encode('{"type":"sync.subscribe.ok"}\n'));
    controller.add(utf8.encode('{"type":"sync.event","seq":1}\n'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(lines, hasLength(2));
    expect(jsonDecode(lines.first)['type'], 'sync.subscribe.ok');
    expect(jsonDecode(lines.last)['seq'], 1);
    await controller.close();
    await sub.cancel();
    await reader.cancel();
  });

  test('oversized frame is rejected', () async {
    final controller = StreamController<List<int>>();
    final reader = PeerSyncStreamReader(controller.stream);
    Object? err;
    final sub = reader.lines.listen((_) {}, onError: (e) => err = e);
    await reader.start();
    controller.add(utf8.encode('${'x' * (70 * 1024)}\n'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(err, isA<StudioException>());
    await controller.close();
    await sub.cancel();
    await reader.cancel();
  });
}
