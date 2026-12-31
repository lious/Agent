import 'dart:io';
import 'dart:ui' show Tristate;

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
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

bool _hasLiveRegionAncestor(WidgetTester tester, Finder finder) {
  final ancestors = find.ancestor(
    of: finder,
    matching: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.liveRegion == true,
    ),
  );
  return ancestors.evaluate().isNotEmpty;
}

void main() {
  group('Slice X35: OfflineMediaRelinkPanel CapCut dark a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, anti-aliased Material cards & 5 liveRegions',
      (tester) async {
        expect(
          OfflineMediaRelinkPanel.panelKey,
          const Key('offline-relink-panel'),
        );
        expect(
          OfflineMediaRelinkPanel.titleKey,
          const Key('offline-relink-title'),
        );
        expect(
          OfflineMediaRelinkPanel.noProbeNoticeKey,
          const Key('offline-relink-no-probe-notice'),
        );
        expect(
          OfflineMediaRelinkPanel.filterEmptyKey,
          const Key('offline-relink-filter-empty'),
        );
        expect(
          OfflineMediaRelinkPanel.inlineInputKey,
          const Key('offline-relink-inline-input'),
        );
        expect(
          OfflineMediaRelinkPanel.pathFieldKey,
          const Key('offline-relink-path-field'),
        );
        expect(
          OfflineMediaRelinkPanel.cancelButtonKey,
          const Key('offline-relink-cancel'),
        );
        expect(
          OfflineMediaRelinkPanel.confirmButtonKey,
          const Key('offline-relink-confirm'),
        );
        expect(
          OfflineMediaRelinkPanel.batchRelinkButtonKey,
          const Key('offline-batch-relink'),
        );
        expect(
          OfflineMediaRelinkPanel.filterAllKey,
          const Key('offline-relink-filter-all'),
        );
        expect(
          OfflineMediaRelinkPanel.filterMediaKey,
          const Key('offline-relink-filter-media'),
        );
        expect(
          OfflineMediaRelinkPanel.filterCaptionsKey,
          const Key('offline-relink-filter-captions'),
        );
        expect(
          OfflineMediaRelinkPanel.statusBadgeKey,
          const Key('offline-relink-status-badge'),
        );
        expect(
          OfflineMediaRelinkPanel.copySummaryButtonKey,
          const Key('offline-relink-copy-summary'),
        );
        expect(
          OfflineMediaRelinkPanel.copiedBadgeKey,
          const Key('offline-relink-copied-badge'),
        );
        expect(
          OfflineMediaRelinkPanel.messageKey,
          const Key('offline-relink-message'),
        );
        expect(
          OfflineMediaRelinkPanel.rowKeyFor('m1'),
          const Key('offline-relink-row-m1'),
        );
        expect(
          OfflineMediaRelinkPanel.relinkButtonKeyFor('m1'),
          const Key('offline-relink-m1'),
        );
        expect(
          OfflineMediaRelinkPanel.replaceButtonKeyFor('m1'),
          const Key('offline-replace-m1'),
        );
        expect(
          OfflineMediaRelinkPanel.captionKeyFor('cap-1'),
          const Key('offline-caption-cap-1'),
        );

        final sessionNoProbe = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd-x35-nopr');
        addTearDown(sessionNoProbe.dispose);
        sessionNoProbe.putMedia(_entry(id: 'm1', name: 'clip1.mp4'));

        await tester.pumpWidget(
          _host(OfflineMediaRelinkPanel(session: sessionNoProbe)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(OfflineMediaRelinkPanel.noProbeNoticeKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(OfflineMediaRelinkPanel.noProbeNoticeKey),
          ),
          isTrue,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(OfflineMediaRelinkPanel.statusBadgeKey),
          ),
          isTrue,
        );

        // Trigger filterEmptyKey liveRegion (no offline captions).
        await tester.tap(find.byKey(OfflineMediaRelinkPanel.filterCaptionsKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(OfflineMediaRelinkPanel.filterEmptyKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(OfflineMediaRelinkPanel.filterEmptyKey),
          ),
          isTrue,
        );

        // Switch to a probed session to verify copiedBadgeKey, messageKey & all Material clipBehavior.
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-x35');
        addTearDown(session.dispose);
        session.putMedia(_entry(id: 'm1', name: 'clip1.mp4'));
        session.putCaptionSidecar(_caption(id: 'cap-1', format: 'srt'));

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') return null;
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              key: const ValueKey('x35-probed'),
              session: session,
              probe: (uri) async => _entry(
                id: 'wrong',
                name: 'wrong.mp4',
                hash: _hashB,
                uri: uri,
                offline: false,
              ),
              listDirectoryFiles: (_) async => const [],
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.relinkButtonKeyFor('m1')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(OfflineMediaRelinkPanel.pathFieldKey),
          '/tmp/wrong.mp4',
        );
        await tester.tap(find.byKey(OfflineMediaRelinkPanel.confirmButtonKey));
        await tester.pumpAndSettle();

        // Keep legacy widget-type contracts intact.
        expect(
          tester.widget<Text>(find.byKey(OfflineMediaRelinkPanel.messageKey)),
          isA<Text>(),
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(OfflineMediaRelinkPanel.messageKey),
          ),
          isTrue,
        );

        // Trigger copiedBadgeKey liveRegion.
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(OfflineMediaRelinkPanel.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(OfflineMediaRelinkPanel.copiedBadgeKey),
          ),
          isTrue,
        );

        // Re-open inline input so all 4 inner Material cards + outer Material are rendered.
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.relinkButtonKeyFor('m1')),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<FilledButton>(
            find.byKey(OfflineMediaRelinkPanel.confirmButtonKey),
          ),
          isA<FilledButton>(),
        );

        final panelMaterials = tester
            .widgetList<Material>(
              find.descendant(
                of: find.byKey(OfflineMediaRelinkPanel.panelKey),
                matching: find.byType(Material),
              ),
            )
            .where((m) => m.shape is RoundedRectangleBorder);
        expect(panelMaterials, isNotEmpty);
        for (final m in panelMaterials) {
          expect(m.clipBehavior, Clip.antiAlias);
        }
      },
    );

    testWidgets(
      'T2: 3 filter chips and action buttons expose MergeSemantics + button/enabled/selected',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final session = DesktopWorkbenchSession()
            ..bindDraft(draftId: 'd-x35-sem');
          addTearDown(session.dispose);
          session.putMedia(_entry(id: 'm1', name: 'clip1.mp4'));
          session.putCaptionSidecar(_caption(id: 'cap-1', format: 'ass'));

          await tester.pumpWidget(
            _host(
              OfflineMediaRelinkPanel(
                session: session,
                probe: (uri) async => _entry(
                  id: 'cand',
                  name: 'clip1.mp4',
                  uri: uri,
                  offline: false,
                ),
                listDirectoryFiles: (_) async => const [],
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Open inline input so cancel & confirm are also in tree.
          await tester.tap(
            find.byKey(OfflineMediaRelinkPanel.relinkButtonKeyFor('m1')),
          );
          await tester.pumpAndSettle();

          for (final k in <Key>[
            OfflineMediaRelinkPanel.filterAllKey,
            OfflineMediaRelinkPanel.filterMediaKey,
            OfflineMediaRelinkPanel.filterCaptionsKey,
            OfflineMediaRelinkPanel.relinkButtonKeyFor('m1'),
            OfflineMediaRelinkPanel.replaceButtonKeyFor('m1'),
            OfflineMediaRelinkPanel.cancelButtonKey,
            OfflineMediaRelinkPanel.confirmButtonKey,
            OfflineMediaRelinkPanel.batchRelinkButtonKey,
            OfflineMediaRelinkPanel.copySummaryButtonKey,
          ]) {
            final f = find.byKey(k);
            expect(f, findsOneWidget, reason: 'missing $k');
            expect(
              find.ancestor(of: f, matching: find.byType(MergeSemantics)),
              findsAtLeastNWidgets(1),
              reason: 'missing MergeSemantics for $k',
            );
            final node = tester.getSemantics(f);
            expect(
              node.flagsCollection.isButton,
              isTrue,
              reason: 'expected button semantics for $k',
            );
            expect(
              node.flagsCollection.isEnabled,
              Tristate.isTrue,
              reason: 'expected enabled semantics for $k',
            );
          }

          expect(
            tester
                .getSemantics(find.byKey(OfflineMediaRelinkPanel.filterAllKey))
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(OfflineMediaRelinkPanel.filterMediaKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          await tester.tap(find.byKey(OfflineMediaRelinkPanel.filterMediaKey));
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(OfflineMediaRelinkPanel.filterMediaKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(find.byKey(OfflineMediaRelinkPanel.filterAllKey))
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock summary, permanentHonestyLocks, Clipboard + onSummaryCopied & timer-free reset',
      (tester) async {
        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd-x35-copy');
        addTearDown(session.dispose);
        session.putMedia(_entry(id: 'm1', name: 'clip1.mp4'));
        session.putCaptionSidecar(_caption(id: 'cap-1', format: 'srt'));

        String? copiedToClipboard;
        final callbackPayloads = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                copiedToClipboard = args['text'] as String?;
              }
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );

        Future<MediaBinEntry> probeA(String uri) async => _entry(id: 'pa', name: 'clip1.mp4', uri: uri, offline: false);
        Future<MediaBinEntry> probeB(String uri) async => _entry(id: 'pb', name: 'clip1.mp4', uri: uri, offline: false);

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: probeA,
              onSummaryCopied: callbackPayloads.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(OfflineMediaRelinkPanel.copiedBadgeKey),
          findsOneWidget,
        );
        expect(callbackPayloads, hasLength(1));
        expect(copiedToClipboard, callbackPayloads.single);
        expect(
          copiedToClipboard,
          contains(OfflineMediaRelinkPanel.permanentHonestyLocks),
        );

        // Route 1: filter switch resets copied badge without Timer.
        await tester.tap(find.byKey(OfflineMediaRelinkPanel.filterMediaKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(OfflineMediaRelinkPanel.copiedBadgeKey),
          findsNothing,
        );

        // Route 2: didUpdateWidget (probe change) resets copied badge without Timer.
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(OfflineMediaRelinkPanel.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: probeB,
              onSummaryCopied: callbackPayloads.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(OfflineMediaRelinkPanel.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs & >=48x48dp touch',
      (tester) async {
        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final session = DesktopWorkbenchSession()
            ..bindDraft(draftId: 'd-x35-vp');
          addTearDown(session.dispose);
          session.putMedia(_entry(id: 'm1', name: 'clip1.mp4'));
          session.putCaptionSidecar(_caption(id: 'cap-1', format: 'srt'));

          await tester.pumpWidget(
            _host(
              OfflineMediaRelinkPanel(
                session: session,
                probe: (uri) async => _entry(id: 'pv', name: 'clip1.mp4', uri: uri, offline: false),
                listDirectoryFiles: (_) async => const [],
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(OfflineMediaRelinkPanel.relinkButtonKeyFor('m1')),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);

          for (final k in <Key>[
            OfflineMediaRelinkPanel.filterAllKey,
            OfflineMediaRelinkPanel.filterMediaKey,
            OfflineMediaRelinkPanel.filterCaptionsKey,
            OfflineMediaRelinkPanel.relinkButtonKeyFor('m1'),
            OfflineMediaRelinkPanel.replaceButtonKeyFor('m1'),
            OfflineMediaRelinkPanel.cancelButtonKey,
            OfflineMediaRelinkPanel.confirmButtonKey,
            OfflineMediaRelinkPanel.batchRelinkButtonKey,
            OfflineMediaRelinkPanel.copySummaryButtonKey,
          ]) {
            final boxSize = tester.getSize(find.byKey(k));
            expect(
              boxSize.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$k width < 48 on $size',
            );
            expect(
              boxSize.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$k height < 48 on $size',
            );
          }
        }
      },
    );

    test(
      'T5: static Web-safe, redline, Clip.antiAlias, MergeSemantics, liveRegion & honesty locks guard',
      () {
        final src = File(
          'lib/offline_media_relink_panel.dart',
        ).readAsStringSync();
        for (final forbidden in <RegExp>[
          RegExp(r"import\s+'dart:io'"),
          RegExp(r"import\s+'dart:ffi'"),
          RegExp(r"import\s+'dart:html'"),
          RegExp(r"package:flutter/material\.dart"),
          RegExp(r'Color\(0x'),
          RegExp(r'showDialog'),
          RegExp(r'AlertDialog'),
          RegExp(r'SimpleDialog'),
          RegExp(r'\bDialog\b'),
          RegExp(r'showModalBottomSheet'),
          RegExp(r'DateTime\.now'),
          RegExp(r'Timer\.'),
          RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        ]) {
          expect(forbidden.hasMatch(src), isFalse, reason: 'Found $forbidden');
        }
        expect(src, contains('Clip.antiAlias'));
        expect(src, contains('MergeSemantics'));
        expect(src, contains('liveRegion: true'));
        expect(src, contains('permanentHonestyLocks'));
        expect(src, contains('onSummaryCopied'));
      },
    );
  });
}
