import 'dart:io';

import 'package:test/test.dart';
import 'package:studio_sdk/studio_sdk.dart';

import 'multi_move_fixture.dart';

void main() {
  test(
    'rgba128 discardTimelinePreviewProxies API removed; legacy proxyRefs still open',
    () async {
      final dir = Directory.systemTemp.createTempSync('proxy-discard-');
      addTearDown(() {
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${dir.path}/db',
        tenantId: 'local',
        workspaceId: 'discard',
        mediaLibraryPath: multiMoveMediaLibraryPath(),
        mediaRootPath: '${dir.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      final fixture = File(
        File('test/fixtures/rgba128-legacy-with-proxyrefs.zip').existsSync()
            ? 'test/fixtures/rgba128-legacy-with-proxyrefs.zip'
            : 'packages/studio_sdk/test/fixtures/rgba128-legacy-with-proxyrefs.zip',
      );
      await w.restoreArchive(LocalFileGrant.fromUserSelection(fixture));
      expect(w.current.toJson()['assets'][0]['proxyRefs'], hasLength(1));
      expect(
        () => (w as dynamic).discardTimelinePreviewProxies(
          assetId: w.current.toJson()['assets'][0]['id'],
          expectedRevision: w.current.revision,
          confirmed: true,
        ),
        throwsA(anything),
      );
      expect(
        () => (w as dynamic).buildTimelinePreviewProxies(),
        throwsA(anything),
      );
      w.clearPreviewProxies();
      expect(w.sourcePreviewCache.bytes, 0);
    },
  );
}
