import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

Set<int> _collectRenderedColors(WidgetTester tester, Finder root) {
  final out = <int>{};
  for (final widget in tester.widgetList(
    find.descendant(of: root, matching: find.byWidgetPredicate((_) => true)),
  )) {
    if (widget is Material && widget.color != null) {
      out.add(widget.color!.toARGB32());
      final shape = widget.shape;
      if (shape is RoundedRectangleBorder) {
        out.add(shape.side.color.toARGB32());
      }
    } else if (widget is Container) {
      if (widget.color != null) out.add(widget.color!.toARGB32());
      final dec = widget.decoration;
      if (dec is BoxDecoration) {
        if (dec.color != null) out.add(dec.color!.toARGB32());
        final border = dec.border;
        if (border is Border) {
          out.add(border.top.color.toARGB32());
          out.add(border.bottom.color.toARGB32());
        }
      }
    } else if (widget is DecoratedBox) {
      final dec = widget.decoration;
      if (dec is BoxDecoration) {
        if (dec.color != null) out.add(dec.color!.toARGB32());
        final border = dec.border;
        if (border is Border) {
          out.add(border.top.color.toARGB32());
          out.add(border.bottom.color.toARGB32());
        }
      }
    } else if (widget is Text && widget.style?.color != null) {
      out.add(widget.style!.color!.toARGB32());
    } else if (widget is Icon && widget.color != null) {
      out.add(widget.color!.toARGB32());
    } else if (widget is ButtonStyleButton) {
      final bg = widget.style?.backgroundColor?.resolve(<WidgetState>{});
      if (bg != null) out.add(bg.toARGB32());
      final fg = widget.style?.foregroundColor?.resolve(<WidgetState>{});
      if (fg != null) out.add(fg.toARGB32());
      final side = widget.style?.side?.resolve(<WidgetState>{});
      if (side != null) out.add(side.color.toARGB32());
    } else if (widget is ChoiceChip) {
      if (widget.selectedColor != null) {
        out.add(widget.selectedColor!.toARGB32());
      }
      if (widget.backgroundColor != null) {
        out.add(widget.backgroundColor!.toARGB32());
      }
    }
  }
  return out;
}

ComputeSessionScheduleSnapshot _sampleComputeSnapshot() {
  return ComputeSessionScheduleSnapshot.fromJobs(
    sessionId: 'sess-m57',
    localRole: ComputeSessionRole.coordinator,
    connectedPeerCount: 2,
    availableRemoteWorkerCount: 2,
    jobs: const [],
  );
}

EditorAiActionController _makeAiController() {
  return EditorAiActionController(catalog: EditorModelCatalogController());
}

Widget _wrapWithController(EditingBayThemeController theme, Widget child) {
  return ListenableBuilder(
    listenable: theme,
    builder: (context, _) => MaterialApp(
      theme: theme.themeData,
      home: Scaffold(
        body: SingleChildScrollView(child: child),
      ),
    ),
  );
}

void main() {
  group(
    'Slice M57: ProWorkbench / ComputeSchedule / AiActions / StateView Dynamic Skin',
    () {
      testWidgets(
        'T1: all 4 panels dynamically track all 4 EditingBaySkinMode values',
        (tester) async {
          final theme = EditingBayThemeController();
          final session = DesktopWorkbenchSession();
          final ai = _makeAiController();
          addTearDown(theme.dispose);
          addTearDown(session.dispose);
          addTearDown(ai.dispose);

          tester.view.physicalSize = const Size(1280, 2600);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrapWithController(
              theme,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    key: const Key('m57-pro'),
                    width: 640,
                    child: ProfessionalEditingToolbar(
                      controller: session.professional,
                    ),
                  ),
                  SizedBox(
                    key: const Key('m57-compute'),
                    width: 640,
                    child: ComputeScheduleStatusCard(
                      snapshot: _sampleComputeSnapshot(),
                      onManualRefresh: () {},
                    ),
                  ),
                  SizedBox(
                    key: const Key('m57-ai'),
                    width: 640,
                    child: AiWorkbenchActionPanel(controller: ai),
                  ),
                  SizedBox(
                    key: const Key('m57-state'),
                    width: 640,
                    child: WorkbenchStateView.empty(
                      title: 'Empty state',
                      detail: 'Add media to begin.',
                      actionLabel: 'Import',
                      onAction: () {},
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pump();
          final aiTileT1 = find.descendant(
            of: find.byKey(const Key('m57-ai')),
            matching: find.byType(ExpansionTile),
          );
          if (aiTileT1.evaluate().isNotEmpty) {
            await tester.tap(aiTileT1.first);
            await tester.pumpAndSettle();
          }

          for (final mode in EditingBaySkinMode.values) {
            theme.setSkinMode(mode);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
            final p = theme.palette;
            for (final key in const [
              Key('m57-pro'),
              Key('m57-compute'),
              Key('m57-ai'),
              Key('m57-state'),
            ]) {
              final colors = _collectRenderedColors(tester, find.byKey(key));
              expect(
                colors.contains(p.surface) || colors.contains(p.surfaceRaised),
                isTrue,
                reason: '$key must render ${mode.name} surface/surfaceRaised',
              );
              expect(
                colors.contains(p.textPrimary),
                isTrue,
                reason: '$key must render ${mode.name} textPrimary',
              );
            }
          }
        },
      );

      testWidgets(
        'T2: all 4 accent presets (iceBlue, emerald, amber, coral) dynamically update rendered accent colors',
        (tester) async {
          final theme = EditingBayThemeController();
          final session = DesktopWorkbenchSession();
          final ai = _makeAiController();
          addTearDown(theme.dispose);
          addTearDown(session.dispose);
          addTearDown(ai.dispose);

          tester.view.physicalSize = const Size(1280, 2600);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrapWithController(
              theme,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    key: const Key('m57-accent-pro'),
                    width: 640,
                    child: ProfessionalEditingToolbar(
                      controller: session.professional,
                    ),
                  ),
                  SizedBox(
                    key: const Key('m57-accent-compute'),
                    width: 640,
                    child: ComputeScheduleStatusCard(
                      snapshot: _sampleComputeSnapshot(),
                      onManualRefresh: () {},
                      onSummaryCopied: () {},
                    ),
                  ),
                  SizedBox(
                    key: const Key('m57-accent-ai'),
                    width: 640,
                    child: AiWorkbenchActionPanel(controller: ai),
                  ),
                  SizedBox(
                    key: const Key('m57-accent-state'),
                    width: 640,
                    child: WorkbenchStateView.empty(
                      title: 'Empty state',
                      detail: 'Add media to begin.',
                      actionLabel: 'Import',
                      onAction: () {},
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pump();
          final aiTileT2 = find.descendant(
            of: find.byKey(const Key('m57-accent-ai')),
            matching: find.byType(ExpansionTile),
          );
          if (aiTileT2.evaluate().isNotEmpty) {
            await tester.tap(aiTileT2.first);
            await tester.pumpAndSettle();
          }
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, (call) async {
                return null;
              });
          addTearDown(() {
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null);
          });
          final copyBtn = find.descendant(
            of: find.byKey(const Key('m57-accent-compute')),
            matching: find.byKey(ComputeScheduleStatusCard.copySummaryButtonKey),
          );
          if (copyBtn.evaluate().isNotEmpty) {
            await tester.tap(copyBtn.first);
            await tester.pumpAndSettle();
          }

          for (final accent in EditingBayAccentPreset.values) {
            theme.setAccentPreset(accent);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
            final expectedAccent = theme.palette.accent;
            for (final key in const [
              Key('m57-accent-pro'),
              Key('m57-accent-compute'),
              Key('m57-accent-ai'),
              Key('m57-accent-state'),
            ]) {
              final colors = _collectRenderedColors(tester, find.byKey(key));
              expect(
                colors.contains(expectedAccent),
                isTrue,
                reason: '$key must render ${accent.name} accent color',
              );
            }
          }
        },
      );

      testWidgets(
        'T3: lightStudio >= 4.5:1 AA & highContrastLight >= 7.0:1 AAA real contrast with zero darkPro residuals',
        (tester) async {
          final theme = EditingBayThemeController();
          final session = DesktopWorkbenchSession();
          final ai = _makeAiController();
          addTearDown(theme.dispose);
          addTearDown(session.dispose);
          addTearDown(ai.dispose);

          tester.view.physicalSize = const Size(1280, 2600);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrapWithController(
              theme,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    key: const Key('m57-c-pro'),
                    width: 640,
                    child: ProfessionalEditingToolbar(
                      controller: session.professional,
                    ),
                  ),
                  SizedBox(
                    key: const Key('m57-c-compute'),
                    width: 640,
                    child: ComputeScheduleStatusCard(
                      snapshot: _sampleComputeSnapshot(),
                      onManualRefresh: () {},
                    ),
                  ),
                  SizedBox(
                    key: const Key('m57-c-ai'),
                    width: 640,
                    child: AiWorkbenchActionPanel(controller: ai),
                  ),
                  SizedBox(
                    key: const Key('m57-c-state'),
                    width: 640,
                    child: WorkbenchStateView.loading(
                      title: 'Loading',
                      detail: 'Preparing workspace...',
                      showSkeleton: true,
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pump();

          for (final entry in const [
            (EditingBaySkinMode.lightStudio, 4.5),
            (EditingBaySkinMode.highContrastLight, 7.0),
          ]) {
            theme.setSkinMode(entry.$1);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 250));
            final p = theme.palette;
            final ratio = WorkbenchVisualAuditor.contrastRatio(
              p.textPrimary,
              p.surface,
            );
            expect(ratio, greaterThanOrEqualTo(entry.$2));
            for (final key in const [
              Key('m57-c-pro'),
              Key('m57-c-compute'),
              Key('m57-c-ai'),
              Key('m57-c-state'),
            ]) {
              final colors = _collectRenderedColors(tester, find.byKey(key));
              expect(
                colors.contains(EditingBayTokens.surface),
                isFalse,
                reason: '$key leaked darkPro surface under ${entry.$1.name}',
              );
              expect(
                colors.contains(EditingBayTokens.surfaceRaised),
                isFalse,
                reason:
                    '$key leaked darkPro surfaceRaised under ${entry.$1.name}',
              );
            }
          }
        },
      );

      testWidgets(
        'T4: zero RenderFlex overflow & zero dialogs across 1280x800, 390x844, 844x390 under lightStudio',
        (tester) async {
          final theme = EditingBayThemeController()..setSkinMode(EditingBaySkinMode.lightStudio);
          final session = DesktopWorkbenchSession();
          final ai = _makeAiController();
          addTearDown(theme.dispose);
          addTearDown(session.dispose);
          addTearDown(ai.dispose);

          for (final size in const [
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

            await tester.pumpWidget(
              _wrapWithController(
                theme,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ProfessionalEditingToolbar(
                      controller: session.professional,
                    ),
                    ComputeScheduleStatusCard(
                      snapshot: _sampleComputeSnapshot(),
                      onManualRefresh: () {},
                    ),
                    AiWorkbenchActionPanel(controller: ai),
                    WorkbenchStateView.error(
                      title: 'Operation failed',
                      detail: 'Retry when ready.',
                      errorCode: 'TEST_ERR',
                      actionLabel: 'Retry',
                      onAction: () {},
                    ),
                  ],
                ),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);
            expect(find.byType(AlertDialog), findsNothing);
          }
        },
      );

      test(
        'T5: static redline & zero-residual static EditingBayTokens color guard on all 4 M57 files',
        () {
          final staticColorPattern = RegExp(
            r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|accentHover|onAccent|textPrimary|textSecondary|disabled|statusOk|statusWarn|statusError|statusInfo)\b',
          );
          for (final rel in const [
            'lib/professional_workbench_panels.dart',
            'lib/compute_schedule_status_card.dart',
            'lib/ai_workbench_actions.dart',
            'lib/workbench_state_view.dart',
          ]) {
            final src = File(rel).readAsStringSync();
            expect(
              staticColorPattern.allMatches(src).length,
              0,
              reason: '$rel still has static EditingBayTokens color references',
            );
            expect(src.contains('package:flutter/material.dart'), isFalse);
            expect(src.contains("import 'dart:io'"), isFalse);
            expect(src.contains("import 'dart:ffi'"), isFalse);
            if (rel != 'lib/professional_workbench_panels.dart') {
              expect(src.contains('showDialog('), isFalse);
              expect(src.contains('AlertDialog('), isFalse);
              expect(src.contains('showModalBottomSheet('), isFalse);
            }
            expect(src.contains('剪映式'), isFalse);
          }
        },
      );
    },
  );
}
