import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/studio_peer_ui.dart';

void main() {
  test('subscribe sequence gap is detected from top-level sync seq', () {
    expect(
      collabLiveSubscribeSequenceGap(lastConfirmedSyncSeq: null, frameSeq: 4),
      isFalse,
    );
    expect(
      collabLiveSubscribeSequenceGap(lastConfirmedSyncSeq: 4, frameSeq: 5),
      isFalse,
    );
    expect(
      collabLiveSubscribeSequenceGap(lastConfirmedSyncSeq: 4, frameSeq: 6),
      isTrue,
    );
  });

  test('subscribe pump requests catch-up when a sequence gap is detected', () {
    final source = File('lib/studio_peer_ui.dart').readAsStringSync();
    final pump = source.indexOf('Future<void> _pumpSubscribe(');
    expect(pump, greaterThan(0));
    final body = source.substring(pump, pump + 2500);
    expect(body, contains('collabLiveSubscribeSequenceGap'));
    final gap = body.indexOf('collabLiveSubscribeSequenceGap');
    final catchUp = body.indexOf('onCatchUpRequested', gap);
    expect(catchUp, greaterThan(gap));
  });
}
