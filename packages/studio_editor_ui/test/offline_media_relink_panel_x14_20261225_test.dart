import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _hashC =
    'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';

MediaBinEntry _entry({
  required String id,
  required String name,
  String hash = _hashA,
  String? uri,
  int durationUs = 2000000,
  MediaBinType type = MediaBinType.video,
  bool offline = true,
}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: id,
    sourceHash: hash,
    uri: uri ?? '/sandbox/old/originals/$name',
    durationUs: durationUs,
    sampleRate: 48000,
    channels: 2,
  ),
  name: name,
  type: type,
  offline: offline,
);

WorkbenchCaptionSidecar _caption({
  required String id,
  String format = 'srt',
  bool offline = true,
}) => WorkbenchCaptionSidecar(
  id: id,
  uri: '/sandbox/old/captions/$id.$format',
  format: format,
  hash: _hashC,
  offline: offline,
);

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(child: child),
  ),
);

void main() {
  group('Slice X14: OfflineMediaRelinkPanel desktop/mobile polish', () {
    testWidgets(
      'T1: status badge, default all filter, category filter chips with accent highlight & empty state',
      (tester) async {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-x14');
        addTearDown(session.dispose);
        session.putMedia(_entry(id: 'm1', name: 'intro.mp4'));
        session.putCaptionSidecar(_caption(id: 'cap-zh', format: 'ass'));

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: (uri) async => _entry(id: 'cand', name: 'intro.mp4', uri: uri, offline: false),
            ),
          ),
        );

        final badge = find.byKey(const Key('offline-relink-status-badge'));
        expect(badge, findsOneWidget);
        expect(
          find.descendant(
            of: badge,
            matching: find.textContaining('媒体 1 · 字幕 1 · 可重链'),
          ),
          findsOneWidget,
        );

        expect(find.byKey(const Key('offline-relink-filter-all')), findsOneWidget);
        expect(find.byKey(const Key('offline-relink-filter-media')), findsOneWidget);
        expect(find.byKey(const Key('offline-relink-filter-captions')), findsOneWidget);

        // Default 'all' shows both media row and caption sidecar row.
        expect(find.byKey(const Key('offline-relink-row-m1')), findsOneWidget);
        expect(find.byKey(const Key('offline-caption-cap-zh')), findsOneWidget);
        expect(find.byKey(const Key('offline-relink-filter-empty')), findsNothing);

        // Filter to media only.
        await tester.tap(find.byKey(const Key('offline-relink-filter-media')));
        await tester.pump();
        expect(find.byKey(const Key('offline-relink-row-m1')), findsOneWidget);
        expect(find.byKey(const Key('offline-caption-cap-zh')), findsNothing);

        // Filter to captions only.
        await tester.tap(find.byKey(const Key('offline-relink-filter-captions')));
        await tester.pump();
        expect(find.byKey(const Key('offline-relink-row-m1')), findsNothing);
        expect(find.byKey(const Key('offline-caption-cap-zh')), findsOneWidget);

        // Switch to a session with only offline media and verify empty state on captions filter + missing probe badge.
        final mediaOnly = DesktopWorkbenchSession()..bindDraft(draftId: 'd-no-probe');
        addTearDown(mediaOnly.dispose);
        mediaOnly.putMedia(_entry(id: 'm2', name: 'broll.mov'));
        await tester.pumpWidget(_host(OfflineMediaRelinkPanel(session: mediaOnly)));
        expect(
          find.descendant(
            of: find.byKey(const Key('offline-relink-status-badge')),
            matching: find.textContaining('媒体 1 · 字幕 0 · 缺文件适配器'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('offline-relink-filter-captions')));
        await tester.pump();
        expect(find.byKey(const Key('offline-relink-filter-empty')), findsOneWidget);
        expect(find.text('当前分类无离线项'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: deterministic offline summary copy writes Clipboard, shows receipt badge, and resets on filter/action',
      (tester) async {
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                copiedText = (call.arguments as Map)['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final m1 = _entry(id: 'm1', name: 'scene01.mp4', type: MediaBinType.video);
        final c1 = _caption(id: 'sub-en', format: 'vtt');
        final expected1 = OfflineMediaRelinkPanel.buildDeterministicOfflineSummaryText(
          offlineMedia: [m1],
          offlineCaptions: [c1],
          hasMediaProbe: true,
          hasDirectoryLister: false,
          boundDraftId: 'draft-42',
        );
        final expected2 = OfflineMediaRelinkPanel.buildDeterministicOfflineSummaryText(
          offlineMedia: [m1],
          offlineCaptions: [c1],
          hasMediaProbe: true,
          hasDirectoryLister: false,
          boundDraftId: 'draft-42',
        );
        expect(expected1, equals(expected2));
        expect(expected1, contains('draft=draft-42; offlineMedia=1; offlineCaptions=1'));
        expect(expected1, contains('media:m1|video|scene01.mp4'));
        expect(expected1, contains('caption:sub-en|vtt'));
        expect(
          expected1,
          contains(
            'directRtcAvailable=false; sixPlatformVerified=false; physicalPresentationVerified=false; previewExportConsistent=false; captionBurnIn=false',
          ),
        );

        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'draft-42');
        addTearDown(session.dispose);
        session.putMedia(m1);
        session.putCaptionSidecar(c1);

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: (uri) async => _entry(id: 'cand', name: 'scene01.mp4', uri: uri, offline: false),
            ),
          ),
        );

        final copyBtn = find.byKey(const Key('offline-relink-copy-summary'));
        expect(copyBtn, findsOneWidget);
        final copySize = tester.getSize(copyBtn);
        expect(copySize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(copySize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

        await tester.tap(copyBtn);
        await tester.pump();
        expect(copiedText, equals(expected1));
        expect(find.byKey(const Key('offline-relink-copied-badge')), findsOneWidget);

        // Switching filter resets copied badge.
        await tester.tap(find.byKey(const Key('offline-relink-filter-media')));
        await tester.pump();
        expect(find.byKey(const Key('offline-relink-copied-badge')), findsNothing);

        // Copying again then opening inline relink resets copied badge.
        await tester.tap(copyBtn);
        await tester.pump();
        expect(find.byKey(const Key('offline-relink-copied-badge')), findsOneWidget);
        await tester.tap(find.byKey(const Key('offline-relink-m1')));
        await tester.pump();
        expect(find.byKey(const Key('offline-relink-copied-badge')), findsNothing);
      },
    );

    testWidgets(
      'T3: relink mismatch, successful relink, replace, and batch directory relink preserve legacy keys',
      (tester) async {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-relink');
        addTearDown(session.dispose);
        session.putMedia(_entry(id: 'm1', name: 'clip1.mp4', hash: _hashA));
        session.putMedia(_entry(id: 'm2', name: 'clip2.mp4', hash: _hashB));

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: (uri) async {
                if (uri.contains('wrong')) {
                  return _entry(id: 'wrong', name: 'clip1.mp4', hash: _hashC, uri: uri, offline: false);
                }
                if (uri.contains('clip2')) {
                  return _entry(id: 'c2', name: 'clip2.mp4', hash: _hashB, uri: uri, offline: false);
                }
                return _entry(id: 'c1', name: 'clip1.mp4', hash: _hashA, uri: uri, offline: false);
              },
              listDirectoryFiles: (dir) async => ['$dir/clip2.mp4'],
            ),
          ),
        );

        // Mismatch keeps m1 offline and shows inline error message.
        await tester.tap(find.byKey(const Key('offline-relink-m1')));
        await tester.pump();
        await tester.enterText(find.byKey(const Key('offline-relink-path-field')), '/tmp/wrong.mp4');
        await tester.tap(find.byKey(const Key('offline-relink-confirm')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offline-relink-message')), findsOneWidget);
        expect(find.textContaining('重新链接失败'), findsOneWidget);
        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isTrue);

        // Replace m1 succeeds.
        await tester.tap(find.byKey(const Key('offline-replace-m1')));
        await tester.pump();
        await tester.enterText(find.byKey(const Key('offline-relink-path-field')), '/tmp/clip1.mp4');
        await tester.tap(find.byKey(const Key('offline-relink-confirm')));
        await tester.pumpAndSettle();
        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isFalse);

        // Batch relink resolves remaining m2 and collapses panel cleanly.
        await tester.tap(find.byKey(const Key('offline-batch-relink')));
        await tester.pump();
        await tester.enterText(find.byKey(const Key('offline-relink-path-field')), '/tmp/media');
        await tester.tap(find.byKey(const Key('offline-relink-confirm')));
        await tester.pumpAndSettle();
        expect(session.media.firstWhere((e) => e.id == 'm2').offline, isFalse);
        expect(find.byKey(const Key('offline-relink-panel')), findsNothing);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow and >=48x48dp touch targets across 1280x800, 390x844, and 844x390',
      (tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          addTearDown(() => FlutterError.onError = prevOnError);

          final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-vp');
          addTearDown(session.dispose);
          session.putMedia(_entry(id: 'm1', name: 'very-long-cross-device-filename-clip.mp4'));
          session.putCaptionSidecar(_caption(id: 'cap-1', format: 'srt'));

          await tester.pumpWidget(
            _host(
              OfflineMediaRelinkPanel(
                session: session,
                probe: (uri) async => _entry(id: 'cand', name: 'clip.mp4', uri: uri, offline: false),
                listDirectoryFiles: (_) async => const [],
              ),
            ),
          );

          await tester.tap(find.byKey(const Key('offline-relink-m1')));
          await tester.pump();

          final keysToCheck = <Key>[
            const Key('offline-relink-copy-summary'),
            const Key('offline-relink-filter-all'),
            const Key('offline-relink-filter-media'),
            const Key('offline-relink-filter-captions'),
            const Key('offline-relink-m1'),
            const Key('offline-replace-m1'),
            const Key('offline-batch-relink'),
            const Key('offline-relink-cancel'),
            const Key('offline-relink-confirm'),
          ];
          for (final key in keysToCheck) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget, reason: 'missing $key on $size');
            final box = tester.getSize(finder);
            expect(box.width, greaterThanOrEqualTo(EditingBayTokens.minTouch), reason: '$key width on $size');
            expect(box.height, greaterThanOrEqualTo(EditingBayTokens.minTouch), reason: '$key height on $size');
          }

          final overflows = errors.where((e) => e.toString().contains('RenderFlex overflowed')).toList();
          expect(overflows, isEmpty, reason: 'overflow on $size: $overflows');
          expect(find.byType(Dialog), findsNothing);
        }
      },
    );

    test('T5: static Web-safe and UI redline guard on offline_media_relink_panel.dart', () {
      final raw = File('lib/offline_media_relink_panel.dart').readAsStringSync();
      final code = raw
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(code.contains(forbidden), isFalse, reason: 'forbidden token: $forbidden');
      }
      expect(code.contains('EditingBayTokens'), isTrue);
      expect(code.contains('directRtcAvailable=false'), isTrue);
      expect(code.contains('captionBurnIn=false'), isTrue);
    });
  });
}
