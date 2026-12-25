import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

Widget _wrap(Widget child, {Size size = const Size(1280, 800)}) => MediaQuery(
  data: MediaQueryData(size: size),
  child: MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      ),
    ),
  ),
);

void main() {
  group('Slice X13: DevicePairingPanel desktop/mobile UX', () {
    testWidgets(
      'T1: section filter chips and copy button satisfy >=48x48dp and accent/onAccent active highlight',
      (tester) async {
        await tester.pumpWidget(_wrap(const DevicePairingPanel()));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('device-pairing-panel')), findsOneWidget);
        expect(
          find.byKey(const Key('device-pairing-status-badge')),
          findsOneWidget,
        );

        const keys = [
          Key('device-pairing-section-all'),
          Key('device-pairing-section-compute'),
          Key('device-pairing-section-handoff'),
          Key('device-pairing-copy-summary'),
        ];
        for (final key in keys) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget);
          final size = tester.getSize(finder);
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width ${size.width} < 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height ${size.height} < 48dp',
          );
        }

        OutlinedButton btn(String k) =>
            tester.widget<OutlinedButton>(find.byKey(Key(k)));
        expect(
          btn('device-pairing-section-all').style?.backgroundColor?.resolve({}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          btn('device-pairing-section-all').style?.foregroundColor?.resolve({}),
          const Color(EditingBayTokens.onAccent),
        );

        await tester.tap(find.byKey(const Key('device-pairing-section-compute')));
        await tester.pumpAndSettle();
        expect(
          btn('device-pairing-section-compute')
              .style
              ?.backgroundColor
              ?.resolve({}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          btn('device-pairing-section-all').style?.backgroundColor?.resolve({}),
          const Color(EditingBayTokens.surface),
        );
      },
    );

    testWidgets(
      'T2: section filters focus compute/handoff cleanly and show honest empty state when handoff is omitted',
      (tester) async {
        // Mounted handoff wizard case
        await tester.pumpWidget(
          _wrap(
            const DevicePairingPanel(
              nativePeerPanel: Text(
                'MockPeerHost',
                key: Key('mock-peer-host'),
              ),
              projectHandoffPanel: Text(
                'MockHandoffWizard',
                key: Key('mock-handoff-wizard'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Native + non-Web preserves legacy contract: no device-pairing-panel key.
        expect(find.byKey(const Key('device-pairing-panel')), findsNothing);
        expect(
          find.byKey(const Key('device-pairing-native-host')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('mock-handoff-wizard')), findsOneWidget);

        await tester.tap(find.byKey(const Key('device-pairing-section-compute')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('device-pairing-native-host')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('mock-handoff-wizard')), findsNothing);

        await tester.tap(find.byKey(const Key('device-pairing-section-handoff')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('device-pairing-native-host')),
          findsNothing,
        );
        expect(find.byKey(const Key('mock-handoff-wizard')), findsOneWidget);

        await tester.tap(find.byKey(const Key('device-pairing-section-all')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('device-pairing-native-host')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('mock-handoff-wizard')), findsOneWidget);

        // Omitted handoff wizard -> honest inline empty state
        await tester.pumpWidget(_wrap(const DevicePairingPanel()));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('device-pairing-section-handoff')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('device-pairing-handoff-empty')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic pairing summary reflects live listenable updates, copies to Clipboard, and resets on filter change',
      (tester) async {
        final scheduleNotifier = ValueNotifier<ComputeSessionScheduleSnapshot>(
          ComputeSessionScheduleSnapshot.fromJobs(
            sessionId: 'sess-x13-alpha',
            localRole: ComputeSessionRole.coordinator,
            connectedPeerCount: 2,
            jobs: const [],
          ),
        );
        final diagNotifier = ValueNotifier<ComputeLiveDiagnosticsState>(
          const ComputeLiveDiagnosticsState(
            lastErrorCode: 'PEER_2_TIMEOUT',
          ),
        );
        addTearDown(() {
          scheduleNotifier.dispose();
          diagNotifier.dispose();
        });

        final s1 = DevicePairingPanel.buildDeterministicPairingSummaryText(
          isWeb: true,
          hasNativePeerPanel: false,
          hasProjectHandoffPanel: true,
          snapshot: scheduleNotifier.value,
          liveDiagnostics: diagNotifier.value,
        );
        final s2 = DevicePairingPanel.buildDeterministicPairingSummaryText(
          isWeb: true,
          hasNativePeerPanel: false,
          hasProjectHandoffPanel: true,
          snapshot: scheduleNotifier.value,
          liveDiagnostics: diagNotifier.value,
        );
        expect(s1, s2);
        expect(s1, contains('sessionId=sess-x13-alpha'));
        expect(s1, contains('connectedPeerCount=2'));
        expect(s1, contains('liveError=PEER_2_TIMEOUT'));
        expect(s1, contains('directRtcAvailable=false'));
        expect(s1, contains('sixPlatformVerified=false'));
        expect(s1, contains('physicalPresentationVerified=false'));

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

        await tester.pumpWidget(
          _wrap(
            DevicePairingPanel(
              isWeb: true,
              computeScheduleListenable: scheduleNotifier,
              computeLiveDiagnosticsListenable: diagNotifier,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('已连 2 台'), findsOneWidget);

        // Live update via ValueNotifier must update status badge and copied summary.
        scheduleNotifier.value = ComputeSessionScheduleSnapshot.fromJobs(
          sessionId: 'sess-x13-beta',
          localRole: ComputeSessionRole.worker,
          connectedPeerCount: 3,
          jobs: const [],
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('已连 3 台'), findsOneWidget);

        await tester.tap(find.byKey(const Key('device-pairing-copy-summary')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('device-pairing-copied-badge')),
          findsOneWidget,
        );
        expect(copiedText, contains('sessionId=sess-x13-beta'));
        expect(copiedText, contains('connectedPeerCount=3'));
        expect(copiedText, contains('directRtcAvailable=false'));

        // Switching section filter resets copied receipt.
        await tester.tap(find.byKey(const Key('device-pairing-section-compute')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('device-pairing-copied-badge')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow and zero dialogs across 1280x800, 390x844, 844x390',
      (tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];
        for (final vp in viewports) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final errors = <FlutterErrorDetails>[];
          final prev = FlutterError.onError;
          FlutterError.onError = (details) => errors.add(details);
          try {
            await tester.pumpWidget(
              _wrap(const DevicePairingPanel(isWeb: true), size: vp),
            );
            await tester.pumpAndSettle();
            expect(
              errors.where((e) => e.toString().contains('overflowed')),
              isEmpty,
              reason: 'RenderFlex overflow at $vp',
            );
            expect(find.byType(AlertDialog), findsNothing);
            expect(find.byType(Dialog), findsNothing);
          } finally {
            FlutterError.onError = prev;
          }
        }
      },
    );

    test(
      'T5: static Web-safe and redline guard on device_pairing_panel.dart',
      () {
        final raw = File('lib/device_pairing_panel.dart').readAsStringSync();
        final codeOnly = raw
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        const forbidden = [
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
          'showModalBottomSheet',
        ];
        for (final token in forbidden) {
          expect(
            codeOnly.contains(token),
            isFalse,
            reason: 'Forbidden token found in device_pairing_panel.dart: $token',
          );
        }
      },
    );
  });
}
