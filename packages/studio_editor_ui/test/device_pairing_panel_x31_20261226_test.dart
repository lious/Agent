import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

Widget _wrapHost(Widget child, {Size size = const Size(1280, 800)}) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: SingleChildScrollView(child: child),
        ),
      ),
    ),
  );
}

ComputeSessionScheduleSnapshot _snapshot({
  String sessionId = 'sess-x31',
  ComputeSessionRole role = ComputeSessionRole.standalone,
  int connectedPeers = 0,
}) {
  return ComputeSessionScheduleSnapshot.fromJobs(
    sessionId: sessionId,
    localRole: role,
    connectedPeerCount: connectedPeers,
    jobs: const [],
  );
}

void main() {
  group('Slice X31: DevicePairingPanel CapCut polish', () {
    testWidgets(
      'T1: preserves 6 legacy Keys & text, renders 5-state liveRegion statusBadgeKey',
      (WidgetTester tester) async {
        // State 5: 单机本地
        await tester.pumpWidget(_wrapHost(const DevicePairingPanel()));
        await tester.pumpAndSettle();

        expect(find.byKey(DevicePairingPanel.panelTileKey), findsOneWidget);
        expect(
          find.byKey(DevicePairingPanel.legacyStatusBadgeKey),
          findsOneWidget,
        );
        expect(find.byKey(DevicePairingPanel.copySummaryKey), findsOneWidget);
        expect(find.byKey(DevicePairingPanel.sectionAllKey), findsOneWidget);
        expect(
          find.byKey(DevicePairingPanel.sectionComputeKey),
          findsOneWidget,
        );
        expect(
          find.byKey(DevicePairingPanel.sectionHandoffKey),
          findsOneWidget,
        );
        expect(find.byKey(DevicePairingPanel.statusBadgeKey), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(DevicePairingPanel.statusBadgeKey),
            matching: find.text('状态：单机本地'),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .getSemantics(find.byKey(DevicePairingPanel.statusBadgeKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // State 4: 宿主已挂载
        await tester.pumpWidget(
          _wrapHost(
            const DevicePairingPanel(
              nativePeerPanel: SizedBox(key: Key('stub-peer'), height: 48),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(DevicePairingPanel.statusBadgeKey),
            matching: find.text('状态：宿主已挂载'),
          ),
          findsOneWidget,
        );

        // State 3: Web受限只读
        await tester.pumpWidget(
          _wrapHost(const DevicePairingPanel(isWeb: true)),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(DevicePairingPanel.statusBadgeKey),
            matching: find.text('状态：Web受限只读'),
          ),
          findsOneWidget,
        );

        // State 2: 协同在线
        await tester.pumpWidget(
          _wrapHost(
            DevicePairingPanel(
              computeSchedule: _snapshot(
                role: ComputeSessionRole.coordinator,
                connectedPeers: 2,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(DevicePairingPanel.statusBadgeKey),
            matching: find.text('状态：协同在线'),
          ),
          findsOneWidget,
        );

        // State 1: 实时告警
        final diagNotifier = ValueNotifier<ComputeLiveDiagnosticsState>(
          const ComputeLiveDiagnosticsState(
            lastErrorCode: 'TRANSPORT_UNAVAILABLE',
            rejectedEventCount: 1,
          ),
        );
        addTearDown(diagNotifier.dispose);
        await tester.pumpWidget(
          _wrapHost(
            DevicePairingPanel(
              computeSchedule: _snapshot(
                role: ComputeSessionRole.coordinator,
                connectedPeers: 2,
              ),
              computeLiveDiagnosticsListenable: diagNotifier,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(DevicePairingPanel.statusBadgeKey),
            matching: find.text('状态：实时告警'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: exposes MergeSemantics + Semantics(button, selected) on all 4 buttons & liveRegion badges',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(_wrapHost(const DevicePairingPanel()));
          await tester.pumpAndSettle();

          expect(
            tester
                .getSemantics(
                  find.byKey(DevicePairingPanel.legacyStatusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          final allFlags = tester
              .getSemantics(find.byKey(DevicePairingPanel.sectionAllKey))
              .flagsCollection;
          expect(allFlags.isButton, isTrue);
          expect(allFlags.isSelected, Tristate.isTrue);

          final computeFlags = tester
              .getSemantics(find.byKey(DevicePairingPanel.sectionComputeKey))
              .flagsCollection;
          expect(computeFlags.isButton, isTrue);
          expect(computeFlags.isSelected, Tristate.isFalse);

          final handoffFlags = tester
              .getSemantics(find.byKey(DevicePairingPanel.sectionHandoffKey))
              .flagsCollection;
          expect(handoffFlags.isButton, isTrue);
          expect(handoffFlags.isSelected, Tristate.isFalse);

          final copyFlagsBefore = tester
              .getSemantics(find.byKey(DevicePairingPanel.copySummaryKey))
              .flagsCollection;
          expect(copyFlagsBefore.isButton, isTrue);
          expect(copyFlagsBefore.isSelected, Tristate.isFalse);

          // Tap sectionComputeKey -> flips selected
          await tester.tap(find.byKey(DevicePairingPanel.sectionComputeKey));
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(find.byKey(DevicePairingPanel.sectionComputeKey))
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(find.byKey(DevicePairingPanel.sectionAllKey))
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          // Tap sectionHandoffKey -> flips selected
          await tester.tap(find.byKey(DevicePairingPanel.sectionHandoffKey));
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(find.byKey(DevicePairingPanel.sectionHandoffKey))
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
      'T3: zero-clock deterministic summary, clipboard copy & 4-route timer-free auto-reset',
      (WidgetTester tester) async {
        String? clipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                clipboardText = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final snap = _snapshot(
          sessionId: 'sess-x31-det',
          role: ComputeSessionRole.coordinator,
          connectedPeers: 1,
        );
        final a = DevicePairingPanel.buildDeterministicPairingSummaryText(
          isWeb: false,
          hasNativePeerPanel: true,
          hasProjectHandoffPanel: false,
          snapshot: snap,
        );
        final b = DevicePairingPanel.buildDeterministicPairingSummaryText(
          isWeb: false,
          hasNativePeerPanel: true,
          hasProjectHandoffPanel: false,
          snapshot: snap,
        );
        expect(a, equals(b));
        for (final lock in DevicePairingPanel.permanentHonestyLocks) {
          expect(a, contains(lock));
        }

        final scheduleNotifier = ValueNotifier<ComputeSessionScheduleSnapshot>(
          snap,
        );
        final diagNotifier = ValueNotifier<ComputeLiveDiagnosticsState>(
          const ComputeLiveDiagnosticsState(),
        );
        addTearDown(scheduleNotifier.dispose);
        addTearDown(diagNotifier.dispose);

        await tester.pumpWidget(
          _wrapHost(
            DevicePairingPanel(
              computeScheduleListenable: scheduleNotifier,
              computeLiveDiagnosticsListenable: diagNotifier,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Copy summary -> badge appears with liveRegion
        await tester.tap(find.byKey(DevicePairingPanel.copySummaryKey));
        await tester.pumpAndSettle();
        expect(clipboardText, isNotNull);
        expect(clipboardText, contains('verifiedOnCloudLinuxOnly=true'));
        expect(clipboardText, contains('previewExportConsistent=false'));
        expect(find.byKey(DevicePairingPanel.copiedBadgeKey), findsOneWidget);
        expect(
          tester
              .getSemantics(find.byKey(DevicePairingPanel.copiedBadgeKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // Route 1: scheduleListenable update resets _copied
        scheduleNotifier.value = _snapshot(
          sessionId: 'sess-x31-det-2',
          role: ComputeSessionRole.coordinator,
          connectedPeers: 2,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(DevicePairingPanel.copiedBadgeKey), findsNothing);

        // Copy again, Route 2: diagnosticsListenable update resets _copied
        await tester.tap(find.byKey(DevicePairingPanel.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(DevicePairingPanel.copiedBadgeKey), findsOneWidget);
        diagNotifier.value = const ComputeLiveDiagnosticsState(
          lastErrorCode: 'PEER_STALE',
          rejectedEventCount: 1,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(DevicePairingPanel.copiedBadgeKey), findsNothing);

        // Copy again, Route 3: switching section resets _copied
        await tester.tap(find.byKey(DevicePairingPanel.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(DevicePairingPanel.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(DevicePairingPanel.sectionHandoffKey));
        await tester.pumpAndSettle();
        expect(find.byKey(DevicePairingPanel.copiedBadgeKey), findsNothing);

        // Copy again, Route 4: didUpdateWidget prop change resets _copied
        await tester.tap(find.byKey(DevicePairingPanel.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(DevicePairingPanel.copiedBadgeKey), findsOneWidget);
        await tester.pumpWidget(
          _wrapHost(
            DevicePairingPanel(
              isWeb: true,
              computeScheduleListenable: scheduleNotifier,
              computeLiveDiagnosticsListenable: diagNotifier,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(DevicePairingPanel.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];
        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrapHost(
              DevicePairingPanel(
                isWeb: true,
                computeSchedule: _snapshot(
                  role: ComputeSessionRole.coordinator,
                  connectedPeers: 1,
                ),
              ),
              size: size,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            DevicePairingPanel.copySummaryKey,
            DevicePairingPanel.sectionAllKey,
            DevicePairingPanel.sectionComputeKey,
            DevicePairingPanel.sectionHandoffKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
          }
        }
      },
    );

    test('T5: static Web-safe, redline & 5 permanentHonestyLocks guard', () {
      expect(
        DevicePairingPanel.permanentHonestyLocks,
        containsAll(<String>[
          'directRtcAvailable=false',
          'verifiedOnCloudLinuxOnly=true',
          'sixPlatformVerified=false',
          'physicalPresentationVerified=false',
          'previewExportConsistent=false',
        ]),
      );

      final src = File('lib/device_pairing_panel.dart').readAsStringSync();
      final nonComment = src
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in <RegExp>[
        RegExp(r'dart:io'),
        RegExp(r'dart:ffi'),
        RegExp(r'dart:isolate'),
        RegExp(r'dart:html'),
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        RegExp(r'Color\(0x'),
        RegExp(r'showDialog'),
        RegExp(r'AlertDialog'),
        RegExp(r'SimpleDialog'),
        RegExp(r'\bDialog\b'),
        RegExp(r'showModalBottomSheet'),
        RegExp(r'DateTime\.now'),
        RegExp(r'Timer\.'),
      ]) {
        expect(
          forbidden.hasMatch(nonComment),
          isFalse,
          reason: 'Forbidden pattern matched: ${forbidden.pattern}',
        );
      }
    });
  });
}
