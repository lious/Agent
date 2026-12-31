import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_panels_i18n.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

Widget _hostWithLocaleAndTheme({
  required WorkbenchLocaleStore localeStore,
  required EditingBayThemeController themeController,
  required Widget child,
}) {
  return MaterialApp(
    home: WorkbenchThemeHost(
      controller: themeController,
      child: WorkbenchLocaleHost(
        store: localeStore,
        builder: (context) => Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
}

void main() {
  group('Slice X43: Cross-Device Panels 5-Locale & Arabic RTL i18n', () {
    testWidgets(
      'T1: default (no scope) and zh-CN preserve 100% legacy Chinese copy & Widget Keys',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    CrossDeviceProjectHandoffPanel(session: session),
                    const CrossDeviceDispatchDiagnosticsDock(
                      sessionId: 'sess-x43',
                      localRole: ComputeSessionRole.standalone,
                      connectedPeerCount: 0,
                      initiallyExpanded: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('跨端同会话与工程交接向导'), findsOneWidget);
        expect(find.text('1. 同会话算力'), findsWidgets);
        expect(find.text('复制摘要'), findsOneWidget);
        expect(find.text('刷新状态'), findsOneWidget);
        expect(find.text('跨端 XD10 调度与审计诊断（11 项）'), findsOneWidget);
        expect(find.text('状态：单机未采集'), findsOneWidget);
        expect(find.byKey(CrossDeviceProjectHandoffPanel.panelKey), findsOneWidget);
        expect(find.byKey(CrossDeviceDispatchDiagnosticsDock.dockKey), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 5-locale instant switching updates both panels & X41 telemetry card while keeping state',
      (tester) async {
        final localeStore = WorkbenchLocaleStore();
        final themeController = EditingBayThemeController();
        final session = DesktopWorkbenchSession();
        addTearDown(() {
          localeStore.dispose();
          themeController.dispose();
          session.dispose();
        });

        final validTelemetry = <String, Object?>{
          'batchOperationId': 'op-x43-live',
          'sequence': 4,
          'totalChunks': 5,
          'completedChunks': 3,
          'failedChunks': 0,
          'cancelledChunks': 0,
          'inFlightChunks': 2,
          'remoteChunks': 3,
          'localFallbackChunks': 0,
          'resumedSkippedChunks': 0,
          'directRtcAvailable': false,
          'circuitStates': <String, Object?>{'peer-a': 'closed'},
        };

        await tester.pumpWidget(
          _hostWithLocaleAndTheme(
            localeStore: localeStore,
            themeController: themeController,
            child: Column(
              children: [
                CrossDeviceProjectHandoffPanel(session: session),
                CrossDeviceDispatchDiagnosticsDock(
                  sessionId: 'sess-x43',
                  localRole: ComputeSessionRole.coordinator,
                  connectedPeerCount: 1,
                  initiallyExpanded: true,
                  batchProgressSnapshotJson: validTelemetry,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch step to 3 (archive) before changing locale to verify state preservation
        await tester.tap(find.byKey(CrossDeviceProjectHandoffPanel.stepTabKey(CrossDeviceHandoffStep.archive)));
        await tester.pumpAndSettle();

        for (final locale in StudioUiLocale.values) {
          localeStore.selectLocale(locale);
          await tester.pumpAndSettle();
          final s = CrossDevicePanelsStrings.forLocale(locale);
          expect(find.text(s.handoffTitle), findsOneWidget);
          expect(find.text(s.dockTitle), findsOneWidget);
          expect(find.text(s.copySummary), findsOneWidget);
          expect(find.text(s.refreshStatus), findsOneWidget);
          expect(find.byKey(CrossDeviceDispatchDiagnosticsDock.batchProgressCardKey), findsOneWidget);
          // Archive step remains active across locale switches & step bar translates live
          expect(find.text(s.archiveIntro), findsOneWidget);
          expect(find.text(s.stepCompute), findsOneWidget);
          expect(find.text(s.stepRelink), findsOneWidget);
          expect(find.text(s.stepArchive), findsNWidgets(2));
          expect(find.text(s.honestyDirectRtc), findsOneWidget);
          expect(find.text(s.honestyCloudLinuxOnly), findsOneWidget);
          expect(find.text(s.honestyNotSixPlatform), findsOneWidget);
          if (locale != StudioUiLocale.zhHans) {
            expect(find.text(CrossDeviceHandoffStep.compute.label), findsNothing);
            expect(find.text(CrossDeviceDispatchDiagnosticsDock.honestyLocks.first), findsNothing);
          }
        }
      },
    );

    testWidgets(
      'T3: Arabic RTL flips chrome to RTL while keeping technical IDs, telemetry & forged RTC alert LTR',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        final themeController = EditingBayThemeController();
        final session = DesktopWorkbenchSession();
        addTearDown(() {
          localeStore.dispose();
          themeController.dispose();
          session.dispose();
        });

        final forgedTelemetry = <String, Object?>{
          'batchOperationId': 'op-forged-x43',
          'sequence': 2,
          'totalChunks': 2,
          'completedChunks': 1,
          'failedChunks': 0,
          'cancelledChunks': 0,
          'inFlightChunks': 1,
          'completedRatio': 0.5,
          'directRtcAvailable': true,
          'peerCircuitStates': <String, String>{'peer-b': 'open'},
        };

        await tester.pumpWidget(
          _hostWithLocaleAndTheme(
            localeStore: localeStore,
            themeController: themeController,
            child: Column(
              children: [
                CrossDeviceProjectHandoffPanel(session: session),
                CrossDeviceDispatchDiagnosticsDock(
                  sessionId: 'sess-rtl-01',
                  localRole: ComputeSessionRole.coordinator,
                  connectedPeerCount: 1,
                  initiallyExpanded: true,
                  batchProgressSnapshotJson: forgedTelemetry,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final panelCtx = tester.element(find.byKey(CrossDeviceProjectHandoffPanel.panelKey));
        expect(Directionality.of(panelCtx), TextDirection.rtl);

        final dockCtx = tester.element(find.byKey(CrossDeviceDispatchDiagnosticsDock.dockKey));
        expect(Directionality.of(dockCtx), TextDirection.rtl);

        // Technical metadata widgets must enforce LTR
        final handoffMetaLtr = find.byKey(CrossDeviceProjectHandoffPanel.technicalMetaLtrKey);
        expect(handoffMetaLtr, findsOneWidget);
        expect(
          tester.widget<Directionality>(handoffMetaLtr).textDirection,
          TextDirection.ltr,
        );

        final dockMetaLtr = find.byKey(CrossDeviceDispatchDiagnosticsDock.technicalMetaLtrKey);
        expect(dockMetaLtr, findsOneWidget);
        expect(
          tester.widget<Directionality>(dockMetaLtr).textDirection,
          TextDirection.ltr,
        );

        // Forged directRtcAvailable=true still fails closed with localized Arabic alert
        final alertFinder = find.byKey(CrossDeviceDispatchDiagnosticsDock.batchProgressPolicyAlertKey);
        expect(alertFinder, findsOneWidget);
        final arStrings = CrossDevicePanelsStrings.forLocale(StudioUiLocale.ar);
        expect(find.text(arStrings.batchTelemetryBlockedRtc), findsOneWidget);
        // Honesty locks translate in display layer while static constants & evidence JSON stay untouched
        expect(find.text(arStrings.handoffHonestyDirectRtc), findsOneWidget);
        expect(find.text(arStrings.handoffHonestySixPlatform), findsOneWidget);
        expect(find.text(arStrings.handoffHonestyPreviewExport), findsOneWidget);
        expect(find.text(arStrings.honestyDirectRtc), findsOneWidget);
        expect(find.text(CrossDeviceProjectHandoffPanel.honestyLocks.first), findsNothing);
        expect(find.text(CrossDeviceDispatchDiagnosticsDock.honestyLocks.first), findsNothing);
        expect(
          CrossDeviceProjectHandoffPanel.honestyLocks.first,
          contains('直连 RTC 受托管网络策略不可用'),
        );
        expect(
          CrossDeviceDispatchDiagnosticsDock.honestyLocks.first,
          '直接 RTC 不可用（托管网络策略）',
        );
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight x 3 viewports zero RenderFlex overflow & zero dialogs',
      (tester) async {
        for (final skin in [EditingBaySkinMode.lightStudio, EditingBaySkinMode.highContrastLight]) {
          for (final size in const [Size(1280, 800), Size(390, 844), Size(844, 390)]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
            final themeController = EditingBayThemeController();
            themeController.setSkinMode(skin);
            final session = DesktopWorkbenchSession();

            await tester.pumpWidget(
              _hostWithLocaleAndTheme(
                localeStore: localeStore,
                themeController: themeController,
                child: Column(
                  children: [
                    CrossDeviceProjectHandoffPanel(session: session),
                    const CrossDeviceDispatchDiagnosticsDock(
                      sessionId: 'sess-vp',
                      localRole: ComputeSessionRole.standalone,
                      connectedPeerCount: 0,
                      initiallyExpanded: true,
                    ),
                  ],
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.byType(Dialog), findsNothing);

            localeStore.dispose();
            themeController.dispose();
            session.dispose();
          }
        }
      },
    );

    test(
      'T5: 5-locale catalog completeness & static Web-safe / zero-static-color redline guard',
      () {
        for (final locale in StudioUiLocale.values) {
          final s = CrossDevicePanelsStrings.forLocale(locale);
          expect(s.handoffTitle.trim(), isNotEmpty);
          expect(s.dockTitle.trim(), isNotEmpty);
          expect(s.copySummary.trim(), isNotEmpty);
          expect(s.refreshStatus.trim(), isNotEmpty);
          expect(s.batchTelemetryBlockedRtc.trim(), isNotEmpty);
          expect(s.batchTelemetryMalformed.trim(), isNotEmpty);
          expect(s.handoffTitle, isNot(contains('剪映式')));
          expect(s.dockTitle, isNot(contains('剪映式')));
        }

        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo|focusRing|disabled)\b',
        );
        for (final rel in const [
          'lib/cross_device_panels_i18n.dart',
          'lib/cross_device_project_handoff_panel.dart',
          'lib/cross_device_dispatch_diagnostics_dock.dart',
        ]) {
          final src = File(rel).readAsStringSync();
          expect(staticColorPattern.allMatches(src), isEmpty, reason: rel);
          expect(src, isNot(contains('Color(0x')));
          expect(src, isNot(contains('dart:io')));
          expect(src, isNot(contains('dart:ffi')));
          expect(src, isNot(contains('dart:html')));
          expect(src, isNot(contains('studio_peer_io')));
          expect(src, isNot(contains('DateTime.now')));
          expect(src, isNot(contains('Timer.')));
          expect(src, isNot(contains('showDialog')));
          expect(src, isNot(contains('AlertDialog')));
          expect(src, isNot(contains('剪映式')));
        }
      },
    );

    testWidgets(
      'T6: path migration record & missing font refs translate in non-zh locales while preserving zh-CN legacy text',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        final themeController = EditingBayThemeController();
        final session = DesktopWorkbenchSession();
        addTearDown(() {
          localeStore.dispose();
          themeController.dispose();
          session.dispose();
        });
        session.lastMigrationReport = const ProjectAssetMigrationReport(
          hadLegacyAbsolutePaths: true,
          migratedCount: 2,
          offlineEntryIds: <String>[],
          missingFontRefs: <String>['SourceHanSans.otf'],
          droppedUnresolvedProxies: 1,
        );

        await tester.pumpWidget(
          _hostWithLocaleAndTheme(
            localeStore: localeStore,
            themeController: themeController,
            child: CrossDeviceProjectHandoffPanel(
              session: session,
              initialStep: CrossDeviceHandoffStep.relink,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final en = CrossDevicePanelsStrings.forLocale(StudioUiLocale.en);
        expect(
          find.text(
            en.formatMigrationRecord(
              hadLegacyAbsolutePaths: true,
              migratedCount: 2,
              droppedUnresolvedProxies: 1,
            ),
          ),
          findsOneWidget,
        );
        expect(find.text('${en.missingFontRefsLabel}SourceHanSans.otf'), findsOneWidget);
        expect(find.textContaining('路径迁移记录'), findsNothing);
        expect(find.textContaining('缺失字体引用'), findsNothing);

        localeStore.selectLocale(StudioUiLocale.zhHans);
        await tester.pumpAndSettle();
        expect(
          find.text('路径迁移记录：历史绝对路径=是 · 已迁移 2 项 · 丢弃失效代理 1 项'),
          findsOneWidget,
        );
        expect(find.text('缺失字体引用：SourceHanSans.otf'), findsOneWidget);
      },
    );
  });
}
