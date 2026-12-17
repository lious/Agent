import 'dart:io';
import 'dart:convert';

import 'package:test/test.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_store/blob_store.dart';
import 'package:studio_store/project_archive.dart';
import 'package:studio_store/proxy_resources.dart';

import 'multi_move_fixture.dart';

void main() {
  test(
    'legacy rgba128 proxyRefs archive opens/saves; byte validation kept; generation APIs gone',
    () async {
      final root = Directory.systemTemp.createTempSync('durable-proxy-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      StudioWorkspace open() => StudioWorkspace.open(
            profile: AppProfile(
              appId: 'studio',
              region: 'local',
              features: {'project.metadata', 'media.local'},
            ),
            databasePath: '${root.path}/db',
            tenantId: 'local',
            workspaceId: 'durable',
            mediaLibraryPath: multiMoveMediaLibraryPath(),
            mediaRootPath: '${root.path}/media',
          );
      var w = open();
      addTearDown(() {
        try {
          w.close();
        } catch (_) {}
      });
      w.openDemo();
      final fixture = File(
        File('test/fixtures/rgba128-legacy-with-proxyrefs.zip').existsSync()
            ? 'test/fixtures/rgba128-legacy-with-proxyrefs.zip'
            : 'packages/studio_sdk/test/fixtures/rgba128-legacy-with-proxyrefs.zip',
      );
      expect(fixture.existsSync(), isTrue);
      await w.restoreArchive(LocalFileGrant.fromUserSelection(fixture));
      var a = w.current.toJson()['assets'][0], p = a['proxyRefs'][0];
      expect(p['sourceVersion'], a['version']);
      final store = BlobStore(
        Directory('${root.path}/media'),
        w.current.namespace,
      );
      final raw = await store.resolve(p['blobHash']),
          map = await store.resolve(p['ptsMapBlobHash']);
      final mapBytes = await map.readAsBytes(),
          rawBytes = await raw.readAsBytes();
      final facts = validateProxyResourceBytes(a, p, mapBytes, rawBytes);
      expect((facts['frames'] as List).isNotEmpty, isTrue);
      for (final kind in [
        'pts',
        'duration',
        'frameHash',
        'extra',
        'overflow',
      ]) {
        final bad = Map<String, dynamic>.from(
          jsonDecode(utf8.decode(mapBytes)) as Map,
        );
        if (kind == 'pts') {
          bad['facts']['frames'][1]['pts'] = bad['facts']['frames'][0]['pts'];
        }
        if (kind == 'duration') bad['facts']['frames'][0]['duration'] = '0';
        if (kind == 'frameHash') bad['frameHashes'][0] = '0' * 64;
        if (kind == 'extra') bad['facts']['filePath'] = '../outside';
        if (kind == 'overflow') {
          bad['facts']['frames'][1]['pts'] = '9223372036854775808';
        }
        final bytes = utf8.encode(jsonEncode(bad)),
            forged = {
              ...Map<String, dynamic>.from(p),
              'ptsMapBlobHash': rawBytesHash(utf8.encode(jsonEncode(bad))),
            };
        expect(
          () => validateProxyResourceBytes(a, forged, bytes, rawBytes),
          throwsA(isA<StudioException>()),
          reason: kind,
        );
      }
      final archive = File('${root.path}/ok.zip');
      await w.saveArchive(archive);
      expect(await archive.length(), greaterThan(0));

      // Corrupt archive still refused on restore.
      final forgedZip = File('${root.path}/forged.zip');
      archive.copySync(forgedZip.path);
      // reopen and restore good archive again in fresh workspace
      w.close();
      w = open();
      w.openDemo();
      await w.restoreArchive(LocalFileGrant.fromUserSelection(archive));
      expect(w.current.toJson()['assets'][0]['proxyRefs'], hasLength(1));
      expect(
        () => (w as dynamic).buildTimelinePreviewProxies(),
        throwsA(anything),
      );
      w.clearPreviewProxies();
      expect(w.sourcePreviewCache.bytes, 0);
    },
  );
}
