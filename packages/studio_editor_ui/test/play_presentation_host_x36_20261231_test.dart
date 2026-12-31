import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/play_presentation_host.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Widget _host(Widget child) => MaterialApp(home: child);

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
  group('Slice X36: PlayPresentationHostPage CapCut dark a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, anti-aliased Material cards & 4 liveRegions',
      (tester) async {
        expect(
          PlayPresentationHostPage.pageKeyFor(PlayPresentationKind.crew),
          const Key('play-crew-host'),
        );
        expect(
          PlayPresentationHostPage.pageKeyFor(PlayPresentationKind.mystery),
          const Key('play-mystery-host'),
        );
        expect(
          PlayPresentationHostPage.backButtonKey,
          const Key('play-host-back'),
        );
        expect(
          PlayPresentationHostPage.statusBadgeKey,
          const Key('play-host-status-badge'),
        );
        expect(
          PlayPresentationHostPage.copySummaryButtonKey,
          const Key('play-host-copy-summary'),
        );
        expect(
          PlayPresentationHostPage.copiedBadgeKey,
          const Key('play-host-copied-badge'),
        );
        expect(
          PlayPresentationHostPage.filterAllKey,
          const Key('play-host-filter-all'),
        );
        expect(
          PlayPresentationHostPage.filterPersistenceKey,
          const Key('play-host-filter-persistence'),
        );
        expect(
          PlayPresentationHostPage.filterPeerKey,
          const Key('play-host-filter-peer'),
        );
        expect(
          PlayPresentationHostPage.persistenceKey,
          const Key('play-host-persistence'),
        );
        expect(
          PlayPresentationHostPage.sessionIdKey,
          const Key('play-host-session-id'),
        );
        expect(
          PlayPresentationHostPage.checkpointButtonKey,
          const Key('play-host-checkpoint'),
        );
        expect(
          PlayPresentationHostPage.peerDeliveryKey,
          const Key('play-host-peer-delivery'),
        );
        expect(
          PlayPresentationHostPage.peerDeliverButtonKey,
          const Key('play-host-peer-deliver'),
        );
        expect(
          PlayPresentationHostPage.registerPairedDeviceSectionKey,
          const Key('play-host-register-paired-device'),
        );
        expect(
          PlayPresentationHostPage.registerPairedDeviceButtonKey,
          const Key('play-host-register-paired-device-button'),
        );
        expect(
          PlayPresentationHostPage.visualDeferredKey,
          const Key('play-host-visual-deferred'),
        );

        final controller = PlayPresentationController(
          kind: PlayPresentationKind.crew,
          savePersisted: (_, _) async {},
          peerDelivery: PlayPeerDeliveryHooks(
            sendPlayDeliver: (_) async => const <String, Object?>{'ok': true},
          ),
        );
        addTearDown(controller.dispose);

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
            PlayPresentationHostPage(
              controller: controller,
              onBack: () {},
              pairedPeerDeviceId: 'peer-dev-1',
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(PlayPresentationHostPage.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        for (final k in const <Key>[
          PlayPresentationHostPage.statusBadgeKey,
          PlayPresentationHostPage.copiedBadgeKey,
          PlayPresentationHostPage.persistenceKey,
          PlayPresentationHostPage.peerDeliveryKey,
        ]) {
          expect(find.byKey(k), findsOneWidget);
          expect(
            _hasLiveRegionAncestor(tester, find.byKey(k)),
            isTrue,
            reason: 'missing liveRegion ancestor for $k',
          );
        }

        // Preserve OutlinedButton direct key contract.
        expect(
          tester.widget<OutlinedButton>(
            find.byKey(PlayPresentationHostPage.registerPairedDeviceButtonKey),
          ),
          isA<OutlinedButton>(),
        );

        for (final k in <Key>[
          PlayPresentationHostPage.pageKeyFor(PlayPresentationKind.crew),
          PlayPresentationHostPage.statusBadgeKey,
          PlayPresentationHostPage.copiedBadgeKey,
          PlayPresentationHostPage.filterAllKey,
          PlayPresentationHostPage.filterPersistenceKey,
          PlayPresentationHostPage.filterPeerKey,
          PlayPresentationHostPage.persistenceKey,
          PlayPresentationHostPage.sessionIdKey,
          PlayPresentationHostPage.peerDeliveryKey,
          PlayPresentationHostPage.registerPairedDeviceSectionKey,
        ]) {
          final m = tester.widget<Material>(find.byKey(k));
          expect(m.clipBehavior, Clip.antiAlias, reason: '$k clipBehavior');
        }
      },
    );

    testWidgets(
      'T2: 3 filter chips and action buttons expose MergeSemantics + button/enabled/selected',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final controller = PlayPresentationController(
            kind: PlayPresentationKind.mystery,
            savePersisted: (_, _) async {},
            peerDelivery: PlayPeerDeliveryHooks(
              sendPlayDeliver: (_) async => const <String, Object?>{'ok': true},
            ),
          );
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            _host(
              PlayPresentationHostPage(
                controller: controller,
                onBack: () {},
                pairedPeerDeviceId: 'peer-dev-2',
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final k in const <Key>[
            PlayPresentationHostPage.backButtonKey,
            PlayPresentationHostPage.copySummaryButtonKey,
            PlayPresentationHostPage.filterAllKey,
            PlayPresentationHostPage.filterPersistenceKey,
            PlayPresentationHostPage.filterPeerKey,
            PlayPresentationHostPage.checkpointButtonKey,
            PlayPresentationHostPage.peerDeliverButtonKey,
            PlayPresentationHostPage.registerPairedDeviceButtonKey,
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
                .getSemantics(find.byKey(PlayPresentationHostPage.filterAllKey))
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(PlayPresentationHostPage.filterPeerKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          await tester.tap(find.byKey(PlayPresentationHostPage.filterPeerKey));
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(PlayPresentationHostPage.filterPeerKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock summary, permanentHonestyLocks, Clipboard + onSummaryCopied & timer-free reset',
      (tester) async {
        final controller = PlayPresentationController(
          kind: PlayPresentationKind.crew,
        );
        addTearDown(controller.dispose);

        String? copiedClipboard;
        final received = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                copiedClipboard = args['text'] as String?;
              }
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
            PlayPresentationHostPage(
              controller: controller,
              onBack: () {},
              pairedPeerDeviceId: 'peer-a',
              onSummaryCopied: received.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(PlayPresentationHostPage.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(PlayPresentationHostPage.copiedBadgeKey),
          findsOneWidget,
        );
        expect(received, hasLength(1));
        expect(copiedClipboard, received.single);
        expect(
          copiedClipboard,
          contains(PlayPresentationHostPage.permanentHonestyLocks),
        );

        // Route 1: filter switch resets copied badge without Timer.
        await tester.tap(
          find.byKey(PlayPresentationHostPage.filterPersistenceKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(PlayPresentationHostPage.copiedBadgeKey),
          findsNothing,
        );

        // Route 2: didUpdateWidget pairedPeerDeviceId change resets copied badge without Timer.
        await tester.tap(
          find.byKey(PlayPresentationHostPage.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(PlayPresentationHostPage.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.pumpWidget(
          _host(
            PlayPresentationHostPage(
              controller: controller,
              onBack: () {},
              pairedPeerDeviceId: 'peer-b',
              onSummaryCopied: received.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(PlayPresentationHostPage.copiedBadgeKey),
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

          final controller = PlayPresentationController(
            kind: PlayPresentationKind.crew,
            savePersisted: (_, _) async {},
          );
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            _host(
              PlayPresentationHostPage(
                controller: controller,
                onBack: () {},
                pairedPeerDeviceId: 'peer-vp',
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);

          for (final k in const <Key>[
            PlayPresentationHostPage.backButtonKey,
            PlayPresentationHostPage.copySummaryButtonKey,
            PlayPresentationHostPage.filterAllKey,
            PlayPresentationHostPage.filterPersistenceKey,
            PlayPresentationHostPage.filterPeerKey,
            PlayPresentationHostPage.checkpointButtonKey,
            PlayPresentationHostPage.peerDeliverButtonKey,
            PlayPresentationHostPage.registerPairedDeviceButtonKey,
          ]) {
            final box = tester.getSize(find.byKey(k));
            expect(
              box.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$k width < 48 on $size',
            );
            expect(
              box.height,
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
        final src = File('lib/play_presentation_host.dart').readAsStringSync();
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
          RegExp(r'Timer\.'),
          RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        ]) {
          expect(forbidden.hasMatch(src), isFalse, reason: 'Found $forbidden');
        }
        final uiSection = src.substring(
          src.indexOf('class PlayPresentationHostPage'),
        );
        expect(
          RegExp(r'DateTime\.now').hasMatch(uiSection),
          isFalse,
          reason: 'UI widget must stay clock-free',
        );
        expect(src, contains('Clip.antiAlias'));
        expect(src, contains('MergeSemantics'));
        expect(src, contains('liveRegion: true'));
        expect(src, contains('permanentHonestyLocks'));
        expect(src, contains('onSummaryCopied'));
      },
    );
  });
}
