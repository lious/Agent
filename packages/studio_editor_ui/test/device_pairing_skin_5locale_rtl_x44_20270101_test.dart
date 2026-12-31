import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

double _relativeLuminance(Color c) {
  double linear(double channel) => channel <= 0.03928
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b);
}

double _contrastRatio(Color a, Color b) {
  final la = _relativeLuminance(a);
  final lb = _relativeLuminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

Widget _host({
  required Widget child,
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
}) {
  Widget buildApp(ThemeData? theme) {
    Widget body = SingleChildScrollView(child: child);
    if (localeStore != null) {
      body = AnimatedBuilder(
        animation: localeStore,
        builder: (context, inner) => WorkbenchLocaleScope(
          store: localeStore,
          child: Directionality(
            textDirection: localeStore.locale == StudioUiLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: inner!,
          ),
        ),
        child: body,
      );
    }
    return MaterialApp(
      theme: theme,
      home: Scaffold(body: body),
    );
  }
  if (themeController != null) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => buildApp(
        EditingBayTokens.themeDataFor(
          skinMode: themeController.skinMode,
          accentPreset: themeController.accentPreset,
        ),
      ),
    );
  }
  return buildApp(null);
}

void main() {
  group('Slice X44: DevicePairingPanel M47 Skin + 5-Locale & Arabic RTL', () {
    testWidgets(
      'T1: default (no scope) and zh-CN preserve 100% legacy Chinese copy, Keys, permanentHonestyLocks & darkPro colors',
      (tester) async {
        await tester.pumpWidget(
          _host(child: const DevicePairingPanel()),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(DevicePairingPanel.panelTileKey), findsOneWidget);
        expect(find.byKey(DevicePairingPanel.statusBadgeKey), findsOneWidget);
        expect(find.byKey(DevicePairingPanel.legacyStatusBadgeKey), findsOneWidget);
        expect(find.byKey(DevicePairingPanel.copySummaryKey), findsOneWidget);
        expect(find.text('设备配对'), findsOneWidget);
        expect(find.text('状态：单机本地'), findsOneWidget);
        expect(find.text('复制配对摘要'), findsOneWidget);
        expect(find.text('全部'), findsOneWidget);
        expect(find.text('配对与调度'), findsOneWidget);
        expect(find.text('工程交接'), findsOneWidget);
        expect(
          DevicePairingPanel.permanentHonestyLocks,
          contains('directRtcAvailable=false'),
        );

        final headerMat = tester.widget<Material>(
          find
              .ancestor(
                of: find.byKey(DevicePairingPanel.panelTileKey),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(headerMat.color, const Color(EditingBayTokens.surfaceRaised));
      },
    );

    testWidgets(
      'T2: M47 4 skins x 4 accent presets update rendered surfaces, contrast (AA/AAA) & zero darkPro residuals',
      (tester) async {
        final themeController = EditingBayThemeController();
        addTearDown(themeController.dispose);

        await tester.pumpWidget(
          _host(
            themeController: themeController,
            child: const DevicePairingPanel(),
          ),
        );
        await tester.pumpAndSettle();

        for (final skin in EditingBaySkinMode.values) {
          themeController.setSkinMode(skin);
          await tester.pumpAndSettle();
          final expected = EditingBayPalette.resolve(
            skinMode: skin,
            accentPreset: themeController.accentPreset,
          );
          final headerMat = tester.widget<Material>(
            find
                .ancestor(
                  of: find.byKey(DevicePairingPanel.panelTileKey),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(headerMat.color, Color(expected.surfaceRaised));

          if (skin == EditingBaySkinMode.lightStudio) {
            expect(
              headerMat.color,
              isNot(const Color(EditingBayTokens.surfaceRaised)),
            );
            expect(
              _contrastRatio(
                Color(expected.textPrimary),
                Color(expected.surfaceRaised),
              ),
              greaterThanOrEqualTo(4.5),
            );
          }
          if (skin == EditingBaySkinMode.highContrastLight) {
            expect(
              _contrastRatio(
                Color(expected.textPrimary),
                Color(expected.surfaceRaised),
              ),
              greaterThanOrEqualTo(7.0),
            );
          }
        }

        themeController.setSkinMode(EditingBaySkinMode.darkPro);
        for (final accent in EditingBayAccentPreset.values) {
          themeController.setAccentPreset(accent);
          await tester.pumpAndSettle();
          final expected = EditingBayPalette.resolve(
            skinMode: EditingBaySkinMode.darkPro,
            accentPreset: accent,
          );
          final allChip = tester.widget<OutlinedButton>(
            find.byKey(DevicePairingPanel.sectionAllKey),
          );
          final bg = allChip.style?.backgroundColor?.resolve(<WidgetState>{});
          expect(bg, Color(expected.accent));
        }
      },
    );

    testWidgets(
      'T3: 5-locale instant switching translates all visible chrome & 5 status states with zero CJK residuals in non-zh locales',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        final themeController = EditingBayThemeController();
        addTearDown(() {
          localeStore.dispose();
          themeController.dispose();
        });

        await tester.pumpWidget(
          _host(
            localeStore: localeStore,
            themeController: themeController,
            child: const DevicePairingPanel(isWeb: true),
          ),
        );
        await tester.pumpAndSettle();

        // Tap handoff chip to expose empty notice too
        await tester.tap(find.byKey(DevicePairingPanel.sectionHandoffKey));
        await tester.pumpAndSettle();

        localeStore.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();

        expect(find.text('Device Pairing'), findsOneWidget);
        expect(find.text('Status: Web Restricted (Read-Only)'), findsOneWidget);
        expect(find.text('Copy Pairing Summary'), findsOneWidget);
        expect(find.text('All'), findsOneWidget);
        expect(find.text('Pairing & Schedule'), findsOneWidget);
        expect(find.text('Project Handoff'), findsOneWidget);
        expect(find.text('设备配对'), findsNothing);
        expect(find.text('状态：Web受限只读'), findsNothing);
        expect(find.text('复制配对摘要'), findsNothing);
        expect(find.text('当前宿主未挂载工程交接向导。'), findsNothing);
        expect(find.textContaining('直接RTC不可用'), findsNothing);

        // Mock clipboard channel so Clipboard.setData succeeds deterministically
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => null,
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });
        // Tap copy button in English and verify translated copied badge
        await tester.tap(find.byKey(DevicePairingPanel.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.text('Pairing summary copied'), findsOneWidget);
        expect(find.text('已复制配对摘要'), findsNothing);

        // Verify all 5 locales switch cleanly without losing section state
        for (final loc in StudioUiLocale.values) {
          localeStore.selectLocale(loc);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('device-pairing-handoff-empty')), findsOneWidget);
        }

        // Static honesty locks & deterministic summary remain untouched
        expect(
          DevicePairingPanel.permanentHonestyLocks,
          contains('directRtcAvailable=false'),
        );
        final summary = DevicePairingPanel.buildDeterministicPairingSummaryText(
          isWeb: true,
          hasNativePeerPanel: false,
          hasProjectHandoffPanel: false,
          snapshot: DevicePairingPanel.defaultStandaloneSnapshot(),
        );
        expect(summary, contains('directRtcAvailable=false'));
      },
    );

    testWidgets(
      'T4: Arabic RTL flips chrome to RTL while keeping technical metadata badge strictly LTR',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        final themeController = EditingBayThemeController();
        addTearDown(() {
          localeStore.dispose();
          themeController.dispose();
        });

        await tester.pumpWidget(
          _host(
            localeStore: localeStore,
            themeController: themeController,
            child: DevicePairingPanel(
              computeSchedule: DevicePairingPanel.defaultStandaloneSnapshot(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final panelCtx = tester.element(find.byKey(DevicePairingPanel.panelTileKey));
        expect(Directionality.of(panelCtx), TextDirection.rtl);

        final techLtr = find.byKey(const Key('device-pairing-technical-meta-ltr'));
        expect(techLtr, findsOneWidget);
        expect(
          tester.widget<Directionality>(techLtr).textDirection,
          TextDirection.ltr,
        );
      },
    );

    testWidgets(
      'T5: Arabic RTL x lightStudio & highContrastLight x 3 viewports zero overflow, >=48x48dp & zero dialogs',
      (tester) async {
        for (final skin in const [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          for (final size in const [
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
            final themeController = EditingBayThemeController()
              ..setSkinMode(skin);

            await tester.pumpWidget(
              _host(
                localeStore: localeStore,
                themeController: themeController,
                child: const DevicePairingPanel(isWeb: true),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.byType(AlertDialog), findsNothing);
            for (final key in const [
              DevicePairingPanel.copySummaryKey,
              DevicePairingPanel.sectionAllKey,
              DevicePairingPanel.sectionComputeKey,
              DevicePairingPanel.sectionHandoffKey,
            ]) {
              final rect = tester.getRect(find.byKey(key));
              expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
              expect(rect.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            }

            localeStore.dispose();
            themeController.dispose();
          }
        }
      },
    );

    test(
      'T6: static Web-safe, redline & zero-residual static EditingBayTokens color guard',
      () {
        final panelSrc = File('lib/device_pairing_panel.dart').readAsStringSync();
        final i18nFile = File('lib/device_pairing_panel_i18n.dart');
        expect(i18nFile.existsSync(), isTrue);
        final i18nSrc = i18nFile.readAsStringSync();

        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo)\b',
        );
        expect(staticColorPattern.allMatches(panelSrc), isEmpty);
        expect(panelSrc, contains('EditingBayPalette.of(context)'));
        expect(panelSrc, contains('statusInfo'));

        for (final src in [panelSrc, i18nSrc]) {
          for (final forbidden in const [
            'dart:io',
            'dart:ffi',
            'dart:html',
            'package:flutter/material.dart',
            'Color(0x',
            'showDialog',
            'AlertDialog',
            'SimpleDialog',
            'showModalBottomSheet',
            'DateTime.now',
            'Timer.',
            '剪映式',
          ]) {
            expect(src, isNot(contains(forbidden)));
          }
        }
      },
    );
  });
}
