import 'dart:io';

import 'package:test/test.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/studio_sdk.dart';

import 'multi_move_fixture.dart';

/// Post-deletion behavior for native rgba128-pts-v1 preview proxies
/// (design.md §3.11 item 4 / commit 50769539; user t576u authorized delete).

File _rgba128LegacyFixture() {
  final candidates = [
    File('test/fixtures/rgba128-legacy-with-proxyrefs.zip'),
    File('packages/studio_sdk/test/fixtures/rgba128-legacy-with-proxyrefs.zip'),
  ];
  for (final f in candidates) {
    if (f.existsSync()) return f;
  }
  throw StateError('missing rgba128-legacy-with-proxyrefs.zip fixture');
}

void main() {
  final fixture = _rgba128LegacyFixture();

  StudioWorkspace open(Directory root) => StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'rgba128-removed',
        mediaLibraryPath: multiMoveMediaLibraryPath(),
        mediaRootPath: '${root.path}/media',
      );

  test(
    'legacy archive with proxyRefs opens, saves, and previews from original',
    () async {
      expect(fixture.existsSync(), isTrue);
      final root = Directory.systemTemp.createTempSync('rgba128-legacy-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = open(root);
      addTearDown(w.close);
      w.openDemo();
      await w.restoreArchive(LocalFileGrant.fromUserSelection(fixture));
      final asset = w.current.toJson()['assets'][0];
      expect(asset['proxyRefs'], hasLength(1));
      final beforeHash = asset['proxyRefs'][0]['blobHash'];

      final pixels = await w.previewTimelineAt(Q.of(1, 2));
      expect(pixels.width, greaterThan(0));
      expect(pixels.height, greaterThan(0));
      expect(pixels.width, isNot(128));
      expect(pixels.rgba.any((v) => v != 0 && v != 255), isTrue);

      final saved = File('${root.path}/resave.zip');
      await w.saveArchive(saved);
      expect(await saved.length(), greaterThan(0));

      expect(
        w.current.toJson()['assets'][0]['proxyRefs'][0]['blobHash'],
        beforeHash,
      );
      expect(
        () => (w as dynamic).buildTimelinePreviewProxies(),
        throwsA(anything),
      );
      expect(
        () => (w as dynamic).repairTimelinePreviewProxies(
          assetId: asset['id'],
          expectedRevision: w.current.revision,
          confirmed: true,
        ),
        throwsA(anything),
      );
      expect(
        () => (w as dynamic).discardTimelinePreviewProxies(
          assetId: asset['id'],
          expectedRevision: w.current.revision,
          confirmed: true,
        ),
        throwsA(anything),
      );
    },
  );

  test(
    'NativeMedia no longer advertises rgba128PtsProxyV1',
    () {
      final lib = multiMoveMediaLibraryPath();
      expect(lib, isNotNull);
      final media = NativeMedia.open(lib!, Namespace('studio', 'local', 'cap'));
      addTearDown(media.close);
      expect(media.capabilities.containsKey('rgba128PtsProxyV1'), isFalse);
    },
  );
}
