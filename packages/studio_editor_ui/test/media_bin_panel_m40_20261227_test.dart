import 'dart:io';

import 'dart:ui' show Tristate;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

MediaBinEntry _sampleEntry({
  required String id,
  required String name,
  bool offline = false,
}) {
  return MediaBinEntry(
    name: name,
    type: MediaBinType.video,
    source: MediaCacheSource(
      assetId: id,
      uri: 'file:///clips/$id.mp4',
      sourceHash: 'a' * 64,
      durationUs: 5000000,
    ),
    offline: offline,
  );
}

bool _hasLiveRegion(WidgetTester tester, Finder finder) {
  final node = tester.getSemantics(finder);
  return node.getSemanticsData().flagsCollection.isLiveRegion;
}

void main() {
  group('Slice M40: MediaBinPanel & MediaProxyToolbar CapCut dark polish', () {
    testWidgets(
      'T1: preserves legacy Keys via static constants and exposes liveRegion on statusBadge, message & offlineBanner',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final session = DesktopWorkbenchSession();
        session.putMedia(_sampleEntry(id: 'v1', name: 'A-Roll', offline: true));

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: Column(
                children: [
                  MediaProxyToolbar(session: session, onOpen: () {}),
                  Expanded(
                    child: MediaBinPanel(
                      session: session,
                      probe: (uri) async => throw StateError('probe-failed'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(MediaProxyToolbar.openButtonKey, const Key('media-bin-open'));
        expect(
          MediaProxyToolbar.globalProxyModeKey,
          const Key('global-proxy-mode'),
        );
        expect(
          MediaProxyToolbar.offlineBannerKey,
          const Key('offline-media-banner'),
        );
        expect(MediaBinPanel.panelKey, const Key('media-bin-panel'));
        expect(
          MediaBinPanel.statusBadgeKey,
          const Key('media-bin-status-badge'),
        );
        expect(MediaBinPanel.importButtonKey, const Key('media-bin-import'));
        expect(MediaBinPanel.searchFieldKey, const Key('media-bin-search'));
        expect(MediaBinPanel.messageKey, const Key('media-bin-message'));
        expect(
          MediaBinPanel.pathInlineCardKey,
          const Key('media-path-inline-card'),
        );
        expect(MediaBinPanel.pathFieldKey, const Key('media-path-field'));
        expect(MediaBinPanel.pathConfirmKey, const Key('media-path-confirm'));
        expect(
          MediaBinPanel.assetLifecycleSectionKey,
          const Key('media-bin-asset-lifecycle-section'),
        );
        expect(
          MediaBinPanel.assetLifecycleToggleKey,
          const Key('media-bin-asset-lifecycle-toggle'),
        );
        expect(MediaBinPanel.mediaEntryKey('v1'), const Key('media-entry-v1'));

        expect(find.byKey(MediaBinPanel.statusBadgeKey), findsOneWidget);
        expect(
          _hasLiveRegion(tester, find.byKey(MediaBinPanel.statusBadgeKey)),
          isTrue,
        );
        expect(
          _hasLiveRegion(tester, find.byKey(MediaProxyToolbar.offlineBannerKey)),
          isTrue,
        );

        // Trigger inline import failure to surface media-bin-message liveRegion.
        await tester.tap(find.byKey(MediaBinPanel.importButtonKey));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(MediaBinPanel.pathFieldKey),
          '/tmp/broken.mp4',
        );
        await tester.tap(find.byKey(MediaBinPanel.pathConfirmKey));
        await tester.pumpAndSettle();

        expect(find.byKey(MediaBinPanel.messageKey), findsOneWidget);
        expect(
          _hasLiveRegion(tester, find.byKey(MediaBinPanel.messageKey)),
          isTrue,
        );

        semantics.dispose();
      },
    );

    testWidgets(
      'T2: core controls expose MergeSemantics + button/enabled/selected semantics and >=48x48dp touch targets',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final session = DesktopWorkbenchSession();
        session.putMedia(_sampleEntry(id: 'v1', name: 'Clip 1', offline: true));

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: Column(
                children: [
                  MediaProxyToolbar(session: session, onOpen: () {}),
                  Expanded(
                    child: MediaBinPanel(
                      session: session,
                      probe: (uri) async => _sampleEntry(id: 'v2', name: uri),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final key in <Key>[
          MediaProxyToolbar.openButtonKey,
          MediaProxyToolbar.offlineBannerKey,
          MediaBinPanel.importButtonKey,
          MediaBinPanel.assetLifecycleToggleKey,
        ]) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget);
          final size = tester.getSize(finder);
          expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          final data = tester.getSemantics(finder).getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.flagsCollection.isEnabled, Tristate.isTrue);
        }

        // Toggle lifecycle section and verify selected semantics updates.
        final toggleFinder = find.byKey(MediaBinPanel.assetLifecycleToggleKey);
        expect(
          tester
              .getSemantics(toggleFinder)
              .getSemanticsData()
              .flagsCollection
              .isSelected,
          Tristate.isFalse,
        );
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(
          tester
              .getSemantics(toggleFinder)
              .getSemanticsData()
              .flagsCollection
              .isSelected,
          Tristate.isTrue,
        );

        semantics.dispose();
      },
    );

    test(
      'T3: 6 permanentHonestyLocks & zero-clock buildDeterministicSummaryText are idempotent',
      () {
        expect(MediaBinPanel.permanentHonestyLocks, <String, bool>{
          'autoCloudMediaSyncClaimed': false,
          'offlineMediaSilentlyRepaired': false,
          'directRtcAvailable': false,
          'verifiedOnCloudLinuxOnly': true,
          'sixPlatformVerified': false,
          'previewExportConsistent': false,
        });

        final session = DesktopWorkbenchSession();
        session.putMedia(_sampleEntry(id: 'v1', name: 'A-Roll', offline: true));
        session.putMedia(_sampleEntry(id: 'v2', name: 'B-Roll', offline: false));
        session.setProxyMode(ProxyMode.half);

        final first = MediaBinPanel.buildDeterministicSummaryText(session);
        final second = MediaBinPanel.buildDeterministicSummaryText(session);
        expect(first, second);
        expect(first, contains('mediaCount=2'));
        expect(first, contains('offlineCount=1'));
        expect(first, contains('proxyMode=half'));
        expect(first, contains('autoCloudMediaSyncClaimed=false'));
        expect(first, contains('offlineMediaSilentlyRepaired=false'));
        expect(first, contains('directRtcAvailable=false'));
        expect(first, contains('verifiedOnCloudLinuxOnly=true'));
        expect(first, contains('sixPlatformVerified=false'));
        expect(first, contains('previewExportConsistent=false'));
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & zero modals across 1280x800, 390x844, 844x390 with inline path card',
      (tester) async {
        final session = DesktopWorkbenchSession();
        session.putMedia(_sampleEntry(id: 'v1', name: 'Scene 1', offline: true));

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          addTearDown(() => FlutterError.onError = prevOnError);

          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: Column(
                  children: [
                    MediaProxyToolbar(session: session, onOpen: () {}),
                    Expanded(
                      child: MediaBinPanel(
                        key: ValueKey('m40-$size'),
                        session: session,
                        probe: (uri) async => _sampleEntry(id: 'v2', name: uri),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(MediaBinPanel.importButtonKey));
          await tester.pumpAndSettle();
          expect(find.byKey(MediaBinPanel.pathInlineCardKey), findsOneWidget);
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SimpleDialog), findsNothing);

          await tester.ensureVisible(find.text('取消'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('取消'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('取消'));
          await tester.pumpAndSettle();
          expect(find.byKey(MediaBinPanel.pathInlineCardKey), findsNothing);

          FlutterError.onError = prevOnError;
          expect(
            errors,
            isEmpty,
            reason: 'Unexpected FlutterErrors at $size: $errors',
          );
        }
      },
    );

    test(
      'T5: static Web-safe, redline, zero-new-import & Clip.antiAlias guard on media_bin_panel.dart',
      () {
        final file = File('lib/media_bin_panel.dart');
        expect(file.existsSync(), isTrue);
        final lines = file.readAsLinesSync();
        final codeOnly = lines
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        for (final forbidden in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'DateTime.now',
          'Timer.',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
        ]) {
          expect(
            codeOnly.contains(forbidden),
            isFalse,
            reason: 'Forbidden token $forbidden found in media_bin_panel.dart',
          );
        }

        expect(codeOnly.contains('Clip.antiAlias'), isTrue);
        expect(codeOnly.contains('MergeSemantics'), isTrue);
        expect(codeOnly.contains('liveRegion: true'), isTrue);
        expect(codeOnly.contains('permanentHonestyLocks'), isTrue);
        expect(codeOnly.contains('buildDeterministicSummaryText'), isTrue);
      },
    );
  });
}
