import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/play_presentation_host.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_play/studio_play.dart';

void main() {
  group('Slice X16: PlayPresentationHostPage desktop/mobile polish', () {
    void expectMinTouch(WidgetTester tester, String keyName) {
      final finder = find.byKey(Key(keyName));
      expect(finder, findsOneWidget, reason: 'Expected widget Key($keyName)');
      final size = tester.getSize(finder);
      expect(
        size.width,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
        reason: '$keyName width must be >= 48dp',
      );
      expect(
        size.height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
        reason: '$keyName height must be >= 48dp',
      );
    }

    Widget wrapPage(Widget child) {
      return MaterialApp(
        theme: EditingBayTokens.themeData(),
        home: EditingBayTheme(child: child),
      );
    }

    testWidgets(
      'T1: three viewports (1280x800, 390x844, 844x390) zero overflow, >=48dp touch targets & deferred visual notice preserved',
      (tester) async {
        for (final kind in const <PlayPresentationKind>[
          PlayPresentationKind.crew,
          PlayPresentationKind.mystery,
        ]) {
          for (final viewport in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;

            final controller = PlayPresentationController(
              kind: kind,
              savePersisted: (_, _) async {},
            );

            await tester.pumpWidget(
              wrapPage(
                PlayPresentationHostPage(
                  controller: controller,
                  onBack: () {},
                  pairedPeerDeviceId: 'peer-1',
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason:
                  'Zero overflow for $kind at ${viewport.width}x${viewport.height}',
            );

            for (final keyName in const <String>[
              'play-host-back',
              'play-host-filter-all',
              'play-host-filter-persistence',
              'play-host-filter-peer',
              'play-host-copy-summary',
              'play-host-peer-deliver',
              'play-host-checkpoint',
              'play-host-register-paired-device-button',
            ]) {
              await tester.ensureVisible(find.byKey(Key(keyName)));
              await tester.pumpAndSettle();
              expectMinTouch(tester, keyName);
            }

            await tester.ensureVisible(
              find.byKey(const Key('play-host-visual-deferred')),
            );
            await tester.pumpAndSettle();
            expect(
              find.text('角色牌 / 场景标记等视觉由美术设计落地；此处仅会话宿主逻辑挂钩'),
              findsOneWidget,
            );

            controller.dispose();
          }
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    testWidgets(
      'T2: live semantic status badge tracks all four peer x persistence states',
      (tester) async {
        final cases = <(bool canPeer, bool persisted, String expected)>[
          (false, false, '仅本机内存'),
          (false, true, '本机已落盘'),
          (true, false, '已接 peer · 未落盘'),
          (true, true, '已接 peer · 已落盘'),
        ];

        for (final entry in cases) {
          final controller = PlayPresentationController(
            kind: PlayPresentationKind.crew,
            persisted: entry.$2,
            peerDelivery: entry.$1
                ? PlayPeerDeliveryHooks(
                    sendPlayDeliver: (_) async => const <String, Object?>{
                      'accepted': true,
                    },
                  )
                : const PlayPeerDeliveryHooks(),
          );
          await tester.pumpWidget(
            wrapPage(
              PlayPresentationHostPage(
                controller: controller,
                onBack: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          final badge = find.byKey(const Key('play-host-status-badge'));
          expect(badge, findsOneWidget);
          expect(
            find.descendant(of: badge, matching: find.text(entry.$3)),
            findsOneWidget,
            reason:
                'Expected badge "${entry.$3}" for canPeer=${entry.$1}, persisted=${entry.$2}',
          );
          controller.dispose();
        }
      },
    );

    testWidgets(
      'T3: filter chips narrow visible host cards while preserving deferred visual notice',
      (tester) async {
        final controller = PlayPresentationController(
          kind: PlayPresentationKind.mystery,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          wrapPage(
            PlayPresentationHostPage(
              controller: controller,
              onBack: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('play-host-persistence')), findsOneWidget);
        expect(find.byKey(const Key('play-host-session-id')), findsOneWidget);
        expect(find.byKey(const Key('play-host-peer-delivery')), findsOneWidget);
        expect(
          find.byKey(const Key('play-host-register-paired-device')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('play-host-filter-persistence')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('play-host-persistence')), findsOneWidget);
        expect(find.byKey(const Key('play-host-session-id')), findsOneWidget);
        expect(find.byKey(const Key('play-host-peer-delivery')), findsNothing);
        expect(
          find.byKey(const Key('play-host-register-paired-device')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('play-host-visual-deferred')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('play-host-filter-peer')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('play-host-persistence')), findsNothing);
        expect(find.byKey(const Key('play-host-session-id')), findsNothing);
        expect(find.byKey(const Key('play-host-peer-delivery')), findsOneWidget);
        expect(
          find.byKey(const Key('play-host-register-paired-device')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('play-host-visual-deferred')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('play-host-filter-all')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('play-host-persistence')), findsOneWidget);
        expect(find.byKey(const Key('play-host-peer-delivery')), findsOneWidget);
      },
    );

    testWidgets(
      'T4: deterministic host summary carries 5 honesty locks, copies to clipboard & auto-resets receipt',
      (tester) async {
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final controller = PlayPresentationController(
          kind: PlayPresentationKind.crew,
        );
        addTearDown(controller.dispose);

        final expected = PlayPresentationHostPage.buildDeterministicHostSummary(
          controller: controller,
          pairedPeerDeviceId: 'peer-99',
        );
        for (final lock in const <String>[
          'directRtcAvailable=false',
          'sixPlatformVerified=false',
          'previewExportConsistent=false',
          'i023Closed=false',
          'physicalPresentationVerified=false',
          'visualDeferredToArtDesign=true',
          'pairingAutoRegistersPlayDevice=false',
          'userVersionRaised=false',
          'kind=crew',
          'sessionId=crew-local',
          'pairedPeerDeviceId=peer-99',
        ]) {
          expect(expected, contains(lock));
        }

        await tester.pumpWidget(
          wrapPage(
            PlayPresentationHostPage(
              controller: controller,
              onBack: () {},
              pairedPeerDeviceId: 'peer-99',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('play-host-copied-badge')), findsNothing);

        await tester.tap(find.byKey(const Key('play-host-copy-summary')));
        await tester.pumpAndSettle();
        expect(copiedText, equals(expected));
        expect(find.byKey(const Key('play-host-copied-badge')), findsOneWidget);
        expect(find.text('已复制宿主摘要'), findsOneWidget);

        // Auto-reset on controller change
        controller.setStatus('状态已更新');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('play-host-copied-badge')), findsNothing);

        // Copy again, then auto-reset on filter switch
        await tester.tap(find.byKey(const Key('play-host-copy-summary')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('play-host-copied-badge')), findsOneWidget);

        await tester.tap(find.byKey(const Key('play-host-filter-peer')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('play-host-copied-badge')), findsNothing);

        // Copy again, then auto-reset on didUpdateWidget prop change
        await tester.tap(find.byKey(const Key('play-host-copy-summary')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('play-host-copied-badge')), findsOneWidget);

        await tester.pumpWidget(
          wrapPage(
            PlayPresentationHostPage(
              controller: controller,
              onBack: () {},
              pairedPeerDeviceId: 'peer-100',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('play-host-copied-badge')), findsNothing);
      },
    );

    testWidgets(
      'T5: explicit paired peer device registration updates session, fires callback & disables button once registered',
      (tester) async {
        final session = PlaySession.crew(
          id: 'crew-x16',
          namespace: Namespace('studio', 'local', 'play-x16'),
          hostPersonId: 'host',
          hostDeviceId: 'host-device',
        );
        session.addPerson(id: 'gm', label: 'GM');
        final controller = PlayPresentationController(
          kind: PlayPresentationKind.crew,
          session: session,
        );
        addTearDown(controller.dispose);

        var callbackCount = 0;
        await tester.pumpWidget(
          wrapPage(
            PlayPresentationHostPage(
              controller: controller,
              onBack: () {},
              pairedPeerDeviceId: 'peer-42',
              onPairedPeerRegistered: () => callbackCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(session.scopesForRegisteredDevice('peer-42'), isNull);
        final btnFinder = find.byKey(
          const Key('play-host-register-paired-device-button'),
        );
        await tester.ensureVisible(btnFinder);
        await tester.pumpAndSettle();
        expect(tester.widget<OutlinedButton>(btnFinder).onPressed, isNotNull);

        await tester.tap(btnFinder);
        await tester.pumpAndSettle();

        expect(callbackCount, equals(1));
        expect(session.scopesForRegisteredDevice('peer-42'), isNotNull);
        expect(tester.widget<OutlinedButton>(btnFinder).onPressed, isNull);
        expect(
          PlayPresentationHostPage.buildDeterministicHostSummary(
            controller: controller,
            pairedPeerDeviceId: 'peer-42',
          ),
          contains('registeredDevices=${session.devices.length}'),
        );
      },
    );
  });
}
