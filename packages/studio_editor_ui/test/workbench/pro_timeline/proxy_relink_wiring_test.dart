import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';

MediaBinEntry entry(String path, {bool offline = false}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: 'media',
    sourceHash: 'a' * 64,
    uri: path,
    durationUs: 1000000,
  ),
  name: 'take.mov',
  type: MediaBinType.video,
  offline: offline,
);

void main() {
  test('Relink history restores path and offline state exactly; media JSON roundtrip', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(entry('/old', offline: true));
    final before = s.toProjectJson();
    s.relinkMedia('media', entry('/new'));
    final after = s.toProjectJson();
    expect(s.media.single.source.uri, '/new');
    s.undo();
    expect(s.toProjectJson(), before);
    s.redo();
    expect(s.toProjectJson(), after);
    s.setProxyMode(ProxyMode.quarter);
    final restored = DesktopWorkbenchSession();
    addTearDown(restored.dispose);
    expect(
      restored.restoreProjectJson(jsonDecode(jsonEncode(s.toProjectJson()))),
      isTrue,
    );
    expect(restored.media.single.source.uri, '/new');
    expect(restored.proxyMode, ProxyMode.quarter);
    s.bindDraft(draftId: 'fresh');
    expect(s.media, isEmpty);
    expect(s.proxyMode, ProxyMode.original);
  });
  testWidgets('media bin Relink dialog, insertion and honest offline state', (
    tester,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(entry('/old', offline: true));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaBinPanel(session: s, probe: (uri) async => entry(uri)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('离线 OFFLINE'), findsOneWidget);
    await tester.tap(find.text('Relink'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('media-path-field')), '/new');
    await tester.tap(find.byKey(const Key('media-path-confirm')));
    await tester.pumpAndSettle();
    expect(s.media.single.source.uri, '/new');
    expect(s.media.single.offline, isFalse);
    expect(find.textContaining('离线 OFFLINE'), findsNothing);
    final count = s.clips.length;
    await tester.tap(find.text('插入时间线'));
    await tester.pumpAndSettle();
    expect(s.clips.any((c) => c.assetId == 'media'), isTrue);
    expect(s.clips.length, greaterThan(count));
    s.undo();
    s.undo();
    await tester.pumpAndSettle();
    expect(s.media.single.source.uri, '/old');
    expect(s.media.single.offline, isTrue);
    expect(tester.takeException(), isNull);
  });
}
