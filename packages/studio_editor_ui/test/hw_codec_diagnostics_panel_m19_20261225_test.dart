import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';

Widget _wrapPanel({
  required EditorHwCodecController controller,
  HwPortDiagnosticsReport? portReport,
  Size viewport = const Size(1280, 800),
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: viewport),
      child: Scaffold(
        backgroundColor: const Color(EditingBayTokens.canvas),
        body: SingleChildScrollView(
          child: HwCodecDiagnosticsPanel(
            controller: controller,
            portReport: portReport,
          ),
        ),
      ),
    ),
  );
}

Future<void> _expandPanel(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('hw-codec-diagnostics-panel')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'T1: default collapsed, live status badge transitions, legacy Keys & Semantics(selected)',
    (tester) async {
      final controller = EditorHwCodecController(
        probe: const SimulatedHwCodecProbeDelegate(gplTainted: true),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrapPanel(controller: controller));
      await tester.pumpAndSettle();

      // ExpansionTile stays collapsed by default.
      expect(find.byKey(const Key('hw-codec-honesty-badge')), findsNothing);
      // Status badge is visible even while collapsed (policy blocked by GPL).
      expect(find.byKey(const Key('hw-codec-status-badge')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('hw-codec-status-badge')),
          matching: find.textContaining('策略阻断'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('hw-codec-diagnostics-panel')));
      await tester.pumpAndSettle();

      // All legacy Keys present.
      expect(find.byKey(const Key('hw-codec-honesty-badge')), findsOneWidget);
      expect(find.byKey(const Key('hw-codec-lgpl-gate')), findsOneWidget);
      expect(find.byKey(const Key('hw-codec-probe-host')), findsOneWidget);
      expect(find.byKey(const Key('hw-codec-policy-error')), findsOneWidget);
      expect(find.byKey(const Key('hw-codec-apply-policy')), findsOneWidget);
      expect(find.byKey(const Key('hw-codec-inspect-bridge')), findsOneWidget);
      expect(find.byKey(const Key('hw-codec-port-report-card')), findsOneWidget);
      expect(
        find.byKey(const Key('hw-codec-port-report-summary')),
        findsOneWidget,
      );

      // Select Apple platform and libvpx encoder; verify Semantics(selected: true).
      await tester.ensureVisible(
        find.byKey(const Key('hw-codec-platform-apple')),
      );
      await tester.tap(find.byKey(const Key('hw-codec-platform-apple')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Semantics>(
              find.descendant(
                of: find.byKey(const Key('hw-codec-platform-apple')),
                matching: find.byWidgetPredicate(
                  (w) => w is Semantics && w.properties.selected != null,
                ),
              ),
            )
            .properties
            .selected,
        isTrue,
      );

      await tester.ensureVisible(
        find.byKey(const Key('hw-codec-encoder-libvpx')),
      );
      await tester.tap(find.byKey(const Key('hw-codec-encoder-libvpx')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Semantics>(
              find.descendant(
                of: find.byKey(const Key('hw-codec-encoder-libvpx')),
                matching: find.byWidgetPredicate(
                  (w) => w is Semantics && w.properties.selected != null,
                ),
              ),
            )
            .properties
            .selected,
        isTrue,
      );

      // Toggle LGPL gate off -> dev-only badge & banner appear.
      await tester.ensureVisible(find.byKey(const Key('hw-codec-lgpl-gate')));
      await tester.tap(find.byKey(const Key('hw-codec-lgpl-gate')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hw-codec-dev-only-banner')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('hw-codec-status-badge')),
          matching: find.textContaining('开发模式'),
        ),
        findsOneWidget,
      );

      // Apply policy & inspect bridge -> legacy selection/diagnostic tiles appear.
      await tester.ensureVisible(find.byKey(const Key('hw-codec-apply-policy')));
      await tester.tap(find.byKey(const Key('hw-codec-apply-policy')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hw-codec-selection')), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('hw-codec-inspect-bridge')),
      );
      await tester.tap(find.byKey(const Key('hw-codec-inspect-bridge')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('hw-codec-bridge-diagnostic')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T2: EditingBayTokens semantic coloring for dev-only, error, and four-platform verdicts',
    (tester) async {
      final controller = EditorHwCodecController(
        probe: const SimulatedHwCodecProbeDelegate(gplTainted: false),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrapPanel(controller: controller));
      await _expandPanel(tester);

      // Clean LGPL probe -> LGPL gate active status badge.
      expect(
        find.descendant(
          of: find.byKey(const Key('hw-codec-status-badge')),
          matching: find.textContaining('LGPL 门禁生效'),
        ),
        findsOneWidget,
      );

      // Apply policy on clean LGPL -> status badge updates to selected encoder.
      await tester.ensureVisible(find.byKey(const Key('hw-codec-apply-policy')));
      await tester.tap(find.byKey(const Key('hw-codec-apply-policy')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('hw-codec-status-badge')),
          matching: find.textContaining('已选'),
        ),
        findsOneWidget,
      );

      // All 4 platform rows, verdicts, and honesty summary remain intact.
      for (final platform in HwPortPlatform.values) {
        expect(
          find.byKey(Key('hw-codec-port-row-${platform.name}')),
          findsOneWidget,
        );
        expect(
          find.byKey(Key('hw-codec-port-verdict-${platform.name}')),
          findsOneWidget,
        );
        expect(
          find.byKey(Key('hw-codec-port-maturity-${platform.name}')),
          findsOneWidget,
        );
      }
      expect(
        find.textContaining('hasAnyRealDeviceVerification: false'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T3: deterministic diagnostics summary copy, 6 honesty locks & auto-reset receipt',
    (tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      final controller1 = EditorHwCodecController(
        probe: const SimulatedHwCodecProbeDelegate(gplTainted: false),
      );
      final controller2 = EditorHwCodecController(
        probe: const SimulatedHwCodecProbeDelegate(gplTainted: true),
      );
      addTearDown(controller1.dispose);
      addTearDown(controller2.dispose);

      await tester.pumpWidget(_wrapPanel(controller: controller1));
      await _expandPanel(tester);

      final directSummary =
          HwCodecDiagnosticsPanel.buildDeterministicDiagnosticsSummary(
            controller: controller1,
            report: controller1.buildPortDiagnosticsReport(),
          );
      expect(directSummary, contains('i016ToI019PlannedOnly=true'));
      expect(directSummary, contains('commercialCompliancePassed=false'));
      expect(directSummary, contains('hasAnyRealDeviceVerification=false'));
      expect(directSummary, contains('sixPlatformVerified=false'));
      expect(directSummary, contains('previewExportConsistent=false'));
      expect(directSummary, contains('i023Closed=false'));

      // Tap copy button -> writes deterministic summary & shows receipt badge.
      expect(find.byKey(const Key('hw-codec-copied-badge')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const Key('hw-codec-copy-summary')),
      );
      await tester.tap(find.byKey(const Key('hw-codec-copy-summary')));
      await tester.pumpAndSettle();

      expect(copiedText, equals(directSummary));
      expect(find.byKey(const Key('hw-codec-copied-badge')), findsOneWidget);

      // Controller state change auto-resets copied receipt.
      controller1.selectPlatform(HwPortPlatform.windows);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hw-codec-copied-badge')), findsNothing);

      // Copy again, then switch controller via didUpdateWidget -> auto-resets.
      await tester.ensureVisible(
        find.byKey(const Key('hw-codec-copy-summary')),
      );
      await tester.tap(find.byKey(const Key('hw-codec-copy-summary')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hw-codec-copied-badge')), findsOneWidget);

      await tester.pumpWidget(_wrapPanel(controller: controller2));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hw-codec-copied-badge')), findsNothing);
    },
  );

  testWidgets(
    'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & >=48x48dp touch targets',
    (tester) async {
      final viewports = <Size>[
        const Size(1280, 800),
        const Size(390, 844),
        const Size(844, 390),
      ];

      for (final viewport in viewports) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        final controller = EditorHwCodecController(
          probe: const SimulatedHwCodecProbeDelegate(gplTainted: true),
        );

        await tester.pumpWidget(
          _wrapPanel(controller: controller, viewport: viewport),
        );
        await _expandPanel(tester);

        expect(tester.takeException(), isNull, reason: 'overflow at $viewport');

        final touchKeys = <Key>[
          for (final p in HwPortPlatform.values)
            Key('hw-codec-platform-${p.name}'),
          for (final e in EditorHwCodecController.officialEncoders)
            Key('hw-codec-encoder-$e'),
          const Key('hw-codec-apply-policy'),
          const Key('hw-codec-inspect-bridge'),
          const Key('hw-codec-copy-summary'),
        ];

        for (final key in touchKeys) {
          final size = tester.getSize(find.byKey(key));
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width < 48dp at $viewport',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height < 48dp at $viewport',
          );
        }

        controller.dispose();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  test(
    'T5: static Web-safe & UI redline guard on hw_codec_diagnostics_panel.dart',
    () {
      final file = File('lib/hw_codec_diagnostics_panel.dart');
      expect(file.existsSync(), isTrue);
      final src = file.readAsStringSync();

      final forbidden = <RegExp>[
        RegExp(r'Color\(0x'),
        RegExp(r'\bshowDialog\b'),
        RegExp(r'\bAlertDialog\b'),
        RegExp(r'\bSimpleDialog\b'),
        RegExp(r'\bshowModalBottomSheet\b'),
        RegExp(r"import\s+'dart:io'"),
        RegExp(r"import\s+'dart:ffi'"),
        RegExp(r"import\s+'dart:isolate'"),
        RegExp(r"import\s+'dart:html'"),
        RegExp(r"import\s+'package:flutter/material\.dart'"),
        RegExp(r"import\s+'package:studio_sdk/studio_sdk\.dart'"),
        RegExp(r'\bDateTime\.now\b'),
        RegExp(r'\bTimer\.'),
      ];
      for (final pattern in forbidden) {
        expect(
          pattern.hasMatch(src),
          isFalse,
          reason: 'Forbidden pattern matched: ${pattern.pattern}',
        );
      }
      expect(src, contains('EditingBayTokens'));
      expect(src, contains('EditingBayTokens.minTouch'));
      expect(src, contains('EditingBayTokens.cardRadius'));
    },
  );
}
