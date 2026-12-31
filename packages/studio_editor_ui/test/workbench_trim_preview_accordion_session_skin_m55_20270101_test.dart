import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/default_workbench_live_preview.dart';
import 'package:studio_editor_ui/inspector_section_accordion.dart';
import 'package:studio_editor_ui/panel_edit_session_bar.dart';
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';
import 'package:studio_editor_ui/touch_trim_preview_overlay.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';

doc.ProjectDocument _threeClipsDoc() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['locked'] = false;
  track['items'] = [
    for (var i = 0; i < 3; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'sourceRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
        'timelineRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
      },
  ];
  return doc.ProjectDocument.fromJson(raw);
}

TouchTrimPreviewController _makeTrimController() {
  final controller = TouchTrimPreviewController(
    gestureCoordinator: TimelineTouchGestureCoordinator(),
  );
  controller.beginTrimPreview(
    document: _threeClipsDoc(),
    mode: TouchTrimMode.slip,
    clipId: 'clip-1',
  );
  controller.updateTrimDelta(doc.Q.of(1, 2));
  return controller;
}

List<InspectorSectionGroup> _sampleGroups() => const [
      InspectorSectionGroup(
        id: 'motion',
        title: '动效',
        keywords: ['motion', 'fade'],
        children: [Text('Motion Body')],
      ),
      InspectorSectionGroup(
        id: 'mask',
        title: '蒙版',
        keywords: ['mask', 'shape'],
        children: [Text('Mask Body')],
      ),
    ];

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
    } else if (widget is FilledButton) {
      final bg = widget.style?.backgroundColor?.resolve(<WidgetState>{});
      if (bg != null) out.add(bg.toARGB32());
    } else if (widget is TextButton) {
      final fg = widget.style?.foregroundColor?.resolve(<WidgetState>{});
      if (fg != null) out.add(fg.toARGB32());
    } else if (widget is Slider && widget.activeColor != null) {
      out.add(widget.activeColor!.toARGB32());
    }
  }
  return out;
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
    'Slice M55: TouchTrim / LivePreview / Accordion / PanelSessionBar Dynamic Skin',
    () {
      testWidgets(
        'T1: all 4 widgets dynamically track all 4 EditingBaySkinMode values',
        (tester) async {
          final theme = EditingBayThemeController();
          final trimCtrl = _makeTrimController();
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            _wrapWithController(
              theme,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    key: const Key('m55-trim-host'),
                    width: 420,
                    child: TouchTrimPreviewOverlay(controller: trimCtrl),
                  ),
                  SizedBox(
                    key: const Key('m55-preview-host'),
                    width: 420,
                    child: DefaultWorkbenchLivePreview(
                      session: session,
                      controls: true,
                    ),
                  ),
                  SizedBox(
                    key: const Key('m55-accordion-host'),
                    width: 420,
                    child: InspectorSectionAccordion(groups: _sampleGroups()),
                  ),
                  SizedBox(
                    key: const Key('m55-session-host'),
                    width: 420,
                    child: PanelEditSessionBar(
                      label: '调色',
                      opCount: 2,
                      hasChanges: true,
                      compact: false,
                      onCancel: () {},
                      onApply: () {},
                      localUndoDepth: 1,
                      localRedoDepth: 1,
                      onLocalUndo: () {},
                      onLocalRedo: () {},
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pump();

          for (final mode in EditingBaySkinMode.values) {
            theme.setSkinMode(mode);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            final p = theme.palette;

            final trimColors = _collectRenderedColors(
              tester,
              find.byKey(const Key('m55-trim-host')),
            );
            expect(
              trimColors.contains(p.surface) || trimColors.contains(p.surfaceRaised),
              isTrue,
              reason: 'TouchTrimPreviewOverlay must reflect ${mode.name} surface',
            );

            final previewColors = _collectRenderedColors(
              tester,
              find.byKey(const Key('m55-preview-host')),
            );
            expect(
              previewColors.contains(p.surface) ||
                  previewColors.contains(p.surfaceRaised),
              isTrue,
              reason: 'DefaultWorkbenchLivePreview must reflect ${mode.name} surface',
            );

            final accordionColors = _collectRenderedColors(
              tester,
              find.byKey(const Key('m55-accordion-host')),
            );
            expect(
              accordionColors.contains(p.surface) ||
                  accordionColors.contains(p.surfaceRaised),
              isTrue,
              reason: 'InspectorSectionAccordion must reflect ${mode.name} surface',
            );

            final sessionColors = _collectRenderedColors(
              tester,
              find.byKey(const Key('m55-session-host')),
            );
            expect(
              sessionColors.contains(p.surface) ||
                  sessionColors.contains(p.surfaceRaised),
              isTrue,
              reason: 'PanelEditSessionBar must reflect ${mode.name} surface',
            );
          }
        },
      );

      testWidgets(
        'T2: all 4 accent presets (iceBlue, emerald, amber, coral) dynamically update rendered accent colors',
        (tester) async {
          final theme = EditingBayThemeController();
          final trimCtrl = _makeTrimController();
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            _wrapWithController(
              theme,
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    key: const Key('m55-accent-trim'),
                    width: 420,
                    child: TouchTrimPreviewOverlay(controller: trimCtrl),
                  ),
                  SizedBox(
                    key: const Key('m55-accent-preview'),
                    width: 420,
                    child: DefaultWorkbenchLivePreview(
                      session: session,
                      controls: true,
                    ),
                  ),
                  SizedBox(
                    key: const Key('m55-accent-accordion'),
                    width: 420,
                    child: InspectorSectionAccordion(groups: _sampleGroups()),
                  ),
                  SizedBox(
                    key: const Key('m55-accent-session'),
                    width: 420,
                    child: PanelEditSessionBar(
                      label: '调色',
                      opCount: 2,
                      hasChanges: true,
                      compact: false,
                      onCancel: () {},
                      onApply: () {},
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pump();

          for (final accent in EditingBayAccentPreset.values) {
            theme.setAccentPreset(accent);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            final expectedAccent = theme.palette.accent;
            for (final key in const [
              Key('m55-accent-trim'),
              Key('m55-accent-preview'),
              Key('m55-accent-accordion'),
              Key('m55-accent-session'),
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
          final trimCtrl = _makeTrimController();
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          await tester.pumpWidget(
            _wrapWithController(
              theme,
              Column(
                key: const Key('m55-contrast-root'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TouchTrimPreviewOverlay(controller: trimCtrl),
                  DefaultWorkbenchLivePreview(session: session, controls: true),
                  InspectorSectionAccordion(groups: _sampleGroups()),
                  PanelEditSessionBar(
                    label: '调色',
                    opCount: 2,
                    hasChanges: true,
                    compact: false,
                    onCancel: () {},
                    onApply: () {},
                  ),
                ],
              ),
            ),
          );

          for (final entry in <(EditingBaySkinMode, double)>[
            (EditingBaySkinMode.lightStudio, 4.5),
            (EditingBaySkinMode.highContrastLight, 7.0),
          ]) {
            theme.setSkinMode(entry.$1);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            final p = theme.palette;
            expect(
              WorkbenchVisualAuditor.contrastRatio(p.textPrimary, p.surface),
              greaterThanOrEqualTo(entry.$2),
            );
            final colors = _collectRenderedColors(
              tester,
              find.byKey(const Key('m55-contrast-root')),
            );
            expect(colors.contains(EditingBayTokens.surface), isFalse);
            expect(colors.contains(EditingBayTokens.surfaceRaised), isFalse);
          }
        },
      );

      testWidgets(
        'T4: zero RenderFlex overflow & zero dialogs across 1280x800, 390x844, 844x390 under lightStudio',
        (tester) async {
          final theme = EditingBayThemeController()..setSkinMode(EditingBaySkinMode.lightStudio);
          final trimCtrl = _makeTrimController();
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          for (final vp in const [
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            await tester.pumpWidget(
              _wrapWithController(
                theme,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TouchTrimPreviewOverlay(controller: trimCtrl),
                    DefaultWorkbenchLivePreview(session: session, controls: true),
                    InspectorSectionAccordion(groups: _sampleGroups()),
                    PanelEditSessionBar(
                      label: '调色',
                      opCount: 2,
                      hasChanges: true,
                      compact: vp.width < 500,
                      onCancel: () {},
                      onApply: () {},
                      localUndoDepth: 1,
                      localRedoDepth: 1,
                      onLocalUndo: () {},
                      onLocalRedo: () {},
                    ),
                  ],
                ),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'No overflow at $vp');
            expect(find.byType(Dialog), findsNothing);
          }
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
        },
      );

      test(
        'T5: static redline & zero-residual static EditingBayTokens color guard on all 4 M55 files',
        () {
          final staticColorPattern = RegExp(
            r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|accentHover|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo)\b',
          );
          for (final rel in const [
            'lib/touch_trim_preview_overlay.dart',
            'lib/default_workbench_live_preview.dart',
            'lib/inspector_section_accordion.dart',
            'lib/panel_edit_session_bar.dart',
          ]) {
            final src = File(rel).readAsStringSync();
            expect(
              staticColorPattern.allMatches(src).length,
              0,
              reason: '$rel must have zero residual static EditingBayTokens color refs',
            );
            expect(src.contains('EditingBayPalette.of(context)'), isTrue, reason: rel);
            expect(src.contains('Color(0x'), isFalse, reason: rel);
            expect(src.contains('package:flutter/material.dart'), isFalse, reason: rel);
            expect(src.contains('dart:io'), isFalse, reason: rel);
            expect(src.contains('dart:ffi'), isFalse, reason: rel);
            expect(src.contains('showDialog('), isFalse, reason: rel);
            expect(src.contains('AlertDialog('), isFalse, reason: rel);
            expect(src.contains('showModalBottomSheet('), isFalse, reason: rel);
            expect(src.contains('DateTime.now'), isFalse, reason: rel);
            expect(src.contains('Timer.'), isFalse, reason: rel);
            expect(src.contains('剪映式'), isFalse, reason: rel);
          }
        },
      );
    },
  );
}
