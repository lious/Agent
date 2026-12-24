import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

MediaBinEntry _videoEntry({
  required String id,
  required String hash,
  required String uri,
  bool offline = false,
  List<ProxyArtifact> proxies = const [],
}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: id,
    sourceHash: hash,
    uri: uri,
    durationUs: 2000000,
    sampleRate: 48000,
    channels: 2,
  ),
  name: 'clip.mp4',
  type: MediaBinType.video,
  offline: offline,
  proxies: proxies,
);

void main() {
  group('P1 relative-path serialization & guard on DesktopWorkbenchSession', () {
    test('toProjectJson writes only relative POSIX paths and omits projectRoot', () {
      const rootA = '/sandbox/container-A/projects/draft-1';
      final session = DesktopWorkbenchSession()..projectRoot = rootA;
      addTearDown(session.dispose);

      final hash = 'a' * 64;
      session.putMedia(
        _videoEntry(
          id: 'asset-1',
          hash: hash,
          uri: '$rootA/originals/$hash.mp4',
          proxies: [
            ProxyArtifact(
              uri: '$rootA/proxies/$hash-half.mkv',
              sourceHash: hash,
              hash: 'b' * 64,
              mode: ProxyMode.half,
              width: 960,
              height: 540,
            ),
          ],
        ),
      );
      session.putCaptionSidecar(
        WorkbenchCaptionSidecar(
          id: 'cap-1',
          uri: '$rootA/captions/main.srt',
          format: 'srt',
          hash: 'c' * 64,
        ),
      );
      session.putFontRefUri('font-main', '$rootA/fonts/DejaVuSans.ttf');

      final saved = session.toProjectJson();
      expect(saved.containsKey('projectRoot'), isFalse);
      expect(
        ProjectAssetResolver.scanProjectJsonForAbsolutePaths(saved),
        isEmpty,
      );
      final mediaJson = (saved['media'] as List).single as Map<String, dynamic>;
      expect(mediaJson['uri'], 'originals/$hash.mp4');
      expect(
        ((mediaJson['proxies'] as List).single as Map)['uri'],
        'proxies/$hash-half.mkv',
      );
      expect(
        ((saved['captionSidecars'] as List).single as Map)['uri'],
        'captions/main.srt',
      );
      expect(
        (saved['fontRefUris'] as Map)['font-main'],
        'fonts/DejaVuSans.ttf',
      );

      // Reopen under a brand-new sandbox root B.
      const rootB = '/sandbox/container-B/projects/draft-1';
      final reopened = DesktopWorkbenchSession()..projectRoot = rootB;
      addTearDown(reopened.dispose);
      expect(
        reopened.restoreProjectJson(
          jsonDecode(jsonEncode(saved)) as Map<String, dynamic>,
        ),
        isTrue,
      );
      expect(
        reopened.originalMediaBinUriByAssetId['asset-1'],
        '$rootB/originals/$hash.mp4',
      );
      expect(
        reopened.media.single.proxies.single.uri,
        '$rootB/proxies/$hash-half.mkv',
      );
      expect(
        reopened.captionSidecars.single.uri,
        '$rootB/captions/main.srt',
      );
      expect(
        reopened.fontRefUriById['font-main'],
        '$rootB/fonts/DejaVuSans.ttf',
      );
    });
  });

  group('P1 legacy absolute-path draft migration', () {
    test('migrates via previousProjectRoot, via hash lookup, and marks missing as offline', () {
      const oldRoot = '/old/sandbox/projects/draft-legacy';
      const newRoot = '/new/sandbox/projects/draft-legacy';
      final h1 = '1' * 64;
      final h2 = '2' * 64;
      final h3 = '3' * 64;

      final legacyJson = DesktopWorkbenchSession().toProjectJson();
      legacyJson['media'] = [
        _videoEntry(
          id: 'under-old-root',
          hash: h1,
          uri: '$oldRoot/originals/$h1.mp4',
        ).toJson(),
        _videoEntry(
          id: 'by-hash',
          hash: h2,
          uri: '/totally/different/machine/Downloads/raw.mp4',
        ).toJson(),
        _videoEntry(
          id: 'missing',
          hash: h3,
          uri: r'C:\Users\other\Desktop\gone.mp4',
        ).toJson(),
      ];
      legacyJson['fontRefUris'] = {
        'font-present': '$oldRoot/fonts/DejaVuSans.ttf',
        'font-missing': '/nonexistent/fonts/Missing.ttf',
      };

      final session = DesktopWorkbenchSession()..projectRoot = newRoot;
      addTearDown(session.dispose);

      final ok = session.restoreProjectJson(
        legacyJson,
        previousProjectRoot: oldRoot,
        findByHash: (hash, directory) {
          if (directory == 'originals' && hash == h2) {
            return 'originals/$h2.mp4';
          }
          return null;
        },
      );
      expect(ok, isTrue);

      final report = session.lastMigrationReport;
      expect(report, isNotNull);
      expect(report!.hadLegacyAbsolutePaths, isTrue);
      expect(report.migratedCount, greaterThanOrEqualTo(2));
      expect(report.offlineEntryIds, contains('missing'));
      expect(report.missingFontRefs, contains('font-missing'));

      final byId = {for (final e in session.media) e.id: e};
      expect(byId['under-old-root']!.offline, isFalse);
      expect(
        byId['under-old-root']!.source.uri,
        '$newRoot/originals/$h1.mp4',
      );
      expect(byId['by-hash']!.offline, isFalse);
      expect(byId['by-hash']!.source.uri, '$newRoot/originals/$h2.mp4');
      // CapCut/剪映 semantics: missing media is kept in bin as offline for Relink, never deleted.
      expect(byId['missing'], isNotNull);
      expect(byId['missing']!.offline, isTrue);

      // Re-saving after migration emits zero absolute paths.
      final resaved = session.toProjectJson();
      expect(
        ProjectAssetResolver.scanProjectJsonForAbsolutePaths(resaved),
        isEmpty,
      );
    });
  });

  group('P1 active offline detection on draft restore (剪映 alignment)', () {
    testWidgets('opening a draft with missing media immediately shows offline-media-banner', (
      tester,
    ) async {
      final hash = 'd' * 64;
      final base = DesktopWorkbenchSession()
        ..projectRoot = '/sandbox/A/projects/d1';
      base.putMedia(
        _videoEntry(
          id: 'missing-on-disk',
          hash: hash,
          uri: '/sandbox/A/projects/d1/originals/$hash.mp4',
        ),
      );
      final draftProject = base.toProjectJson();
      base.dispose();

      final drafts = CreationDraftsController();
      addTearDown(drafts.dispose);
      final draft = drafts.create(title: 'Relocated Draft');
      drafts.saveProject(draft.id, draftProject);

      await tester.pumpWidget(
        StudioDesktopShellApp(
          drafts: drafts,
          projectRootForDraft: (id) => '/sandbox/B/projects/$id',
          mediaExists: (uri) async => false,
        ),
      );
      await tester.pumpAndSettle();

      final state = tester.state<StudioDesktopShellAppState>(
        find.byType(StudioDesktopShellApp),
      );
      await state.openWorkbench(drafts.drafts.firstWhere((d) => d.id == draft.id));
      await tester.pumpAndSettle();

      expect(state.session.media.single.offline, isTrue);
      expect(find.byKey(const Key('offline-media-banner')), findsOneWidget);
    });
  });
}
