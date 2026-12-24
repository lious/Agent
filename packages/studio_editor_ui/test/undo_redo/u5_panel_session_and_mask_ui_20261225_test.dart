// Slice U5 (2026-12-25): CapCut-aligned panel edit session UI, mobile PopScope
// back = cancel, one-drag-one-undo sliders, and U3 clip mask algebra wiring.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/compact_workbench_drawer.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

File _resolveFixture() {
  for (final p in const [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('local-video.json fixture not found');
}

/// Binds the real local-video fixture (video clip with a source) so the
/// U3 SetClipMask / RemoveClipMask algebra is admissible.
DesktopWorkbenchSession _fixtureSession() {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(doc.ProjectDocument.fromJson(raw));
  return session;
}

String _fixtureClipId(DesktopWorkbenchSession session) {
  final json = session.professional.nleDocument.toJson();
  final seq = (json['sequences'] as List).first as Map;
  for (final t in seq['tracks'] as List) {
    if ((t as Map)['kind'] != 'video') continue;
    for (final c in t['items'] as List) {
      if (c is Map && c['source'] != null) return c['id'] as String;
    }
  }
  throw StateError('no video clip');
}

Map<String, dynamic>? _clipMask(
  DesktopWorkbenchSession session,
  String clipId,
) {
  final json = session.professional.nleDocument.toJson();
  final seq = (json['sequences'] as List).first as Map;
  List? effectIds;
  for (final t in seq['tracks'] as List) {
    for (final c in (t as Map)['items'] as List) {
      if (c is Map && c['id'] == clipId) effectIds = c['effectIds'] as List?;
    }
  }
  for (final e in json['effects'] as List? ?? const []) {
    if (e is Map &&
        e['type'] == 'mask' &&
        (effectIds ?? const []).contains(e['id'])) {
      return Map<String, dynamic>.from(e);
    }
  }
  return null;
}

Widget _harness(Widget child, {required Size size}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(body: child),
    ),
  );
}

Widget _inspector(DesktopWorkbenchSession session) => AnimatedBuilder(
  animation: session,
  builder: (context, _) => ProfessionalInspector(
    controller: session.professional,
    tab: session.professional.inspectorTab,
  ),
);

Widget _compactHost(DesktopWorkbenchSession session, Size size) =>
    CompactWorkbenchDrawerHost(
      compactLayout: true,
      maxHeight: size.height,
      maxWidth: size.width,
      onOpenExport: () {},
      onOpenSettings: () {},
      drawerBuilder: (context) => _inspector(session),
      builder: (context, bottomBar) => Column(
        children: [
          const Expanded(child: SizedBox.expand()),
          ?bottomBar,
        ],
      ),
    );

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _tapVisible(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  expect(finder, findsOneWidget, reason: '$key must be present');
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void _expectNoDialogs() {
  expect(find.byType(AlertDialog), findsNothing);
  expect(find.byType(Dialog), findsNothing);
  expect(find.byType(SimpleDialog), findsNothing);
  expect(find.byType(BottomSheet), findsNothing);
}

void main() {
  final recordedOverflows = <String>[];
  const desktop = Size(1280, 800);
  const portrait = Size(390, 844);
  const landscape = Size(844, 390);

  group('Slice U5: panel edit session UI', () {
    testWidgets(
      'T1: inline entry opens session; multi-edit + ✕ 取消 restores exact pre-panel state and keeps undo/redo stacks',
      (tester) async {
        await _setSize(tester, desktop);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.set('exposure', 0.15);
        session.professional.set('exposure', 0.30);
        session.undo();
        expect(session.undoDepth, 1);
        expect(session.redoDepth, 1);
        session.professional.selectInspector('调色');

        await tester.pumpWidget(_harness(_inspector(session), size: desktop));
        await tester.pumpAndSettle();

        expect(session.hasActivePanelSession, isFalse);
        await _tapVisible(tester, const Key('u5-panel-session-open-btn'));
        expect(session.hasActivePanelSession, isTrue);
        final beforeJson = session.toProjectJson();

        expect(
          find.byKey(const Key('panel-session-desktop-banner')),
          findsOneWidget,
        );
        _expectNoDialogs();

        session.professional.set('exposure', 0.75);
        session.professional.set('contrast', 0.85);
        session.professional.set('saturation', 1.4);
        await tester.pumpAndSettle();
        expect(session.undoDepth, 1, reason: 'preview edits never push undo');
        expect(session.redoDepth, 1);

        await _tapVisible(tester, const Key('panel-session-cancel-btn'));
        expect(session.hasActivePanelSession, isFalse);
        expect(session.toProjectJson(), beforeJson);
        expect(session.undoDepth, 1);
        expect(session.redoDepth, 1);
        session.redo();
        expect(session.redoDepth, 0, reason: 'preserved redo still works');
      },
    );

    testWidgets(
      'T2: multi-edit + ✓ 应用 commits ONE undo step; undo -> pre-panel, redo -> applied; U5 tokens',
      (tester) async {
        await _setSize(tester, desktop);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.selectInspector('基础');
        session.professional.openPanelSession('基础');
        final beforeJson = session.toProjectJson();
        final baseUndo = session.undoDepth;

        await tester.pumpWidget(_harness(_inspector(session), size: desktop));
        await tester.pumpAndSettle();

        session.professional.set('exposure', 0.6);
        session.professional.set('contrast', 0.7);
        await tester.pumpAndSettle();
        expect(session.undoDepth, baseUndo);

        await _tapVisible(tester, const Key('panel-session-apply-btn'));
        expect(session.hasActivePanelSession, isFalse);
        expect(session.undoDepth, baseUndo + 1);
        final appliedJson = session.toProjectJson();
        expect(appliedJson, isNot(beforeJson));

        session.undo();
        expect(session.toProjectJson(), beforeJson);
        session.redo();
        expect(session.toProjectJson(), appliedJson);

        session.professional.openPanelSession('基础');
        await tester.pumpAndSettle();
        final applyMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: find.byKey(const Key('panel-session-apply-btn')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(applyMaterial.color, const Color(EditingBayTokens.accent));
        final applyText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('panel-session-apply-btn')),
            matching: find.text('✓ 应用'),
          ),
        );
        expect(applyText.style?.color, const Color(EditingBayTokens.onAccent));
        final cancelMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: find.byKey(const Key('panel-session-cancel-btn')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          cancelMaterial.color,
          const Color(EditingBayTokens.surfaceRaised),
        );
        final pill = tester.widget<Container>(
          find.byKey(const Key('u5-panel-session-indicator-pill')),
        );
        expect(
          (pill.decoration as BoxDecoration?)?.color,
          const Color(EditingBayTokens.statusInfo),
        );
      },
    );

    testWidgets(
      'T3: mobile CompactWorkbenchDrawer PopScope back cancels the panel session, restores pre-panel state, zero new undo entry',
      (tester) async {
        await _setSize(tester, portrait);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.set('exposure', 0.2);
        final baseUndo = session.undoDepth;

        await tester.pumpWidget(
          _harness(_compactHost(session, portrait), size: portrait),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('compact-bottom-inspector-drawer-btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('compact-inspector-drawer')),
          findsOneWidget,
        );

        session.professional.openPanelSession('调色');
        await tester.pumpAndSettle();
        final beforeJson = session.toProjectJson();
        expect(
          find.byKey(const Key('panel-session-mobile-bar')),
          findsOneWidget,
        );

        session.professional.set('exposure', 0.9);
        session.professional.set('contrast', 0.3);
        await tester.pumpAndSettle();
        expect(session.toProjectJson(), isNot(beforeJson));
        expect(session.undoDepth, baseUndo);

        final popped = await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(popped, isTrue, reason: 'back is consumed by the panel session');
        expect(session.hasActivePanelSession, isFalse);
        expect(session.toProjectJson(), beforeJson);
        expect(session.undoDepth, baseUndo);
        expect(session.redoDepth, 0);
        expect(
          find.byKey(const Key('compact-inspector-drawer')),
          findsNothing,
          reason: 'drawer dismisses back to pre-panel state',
        );
        _expectNoDialogs();
      },
    );

    testWidgets(
      'T4: mixer slider continuous drag (onChangeStart -> onChanged* -> onChangeEnd) creates exactly 1 undo step',
      (tester) async {
        await _setSize(tester, desktop);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.selectInspector('混音');

        await tester.pumpWidget(_harness(_inspector(session), size: desktop));
        await tester.pumpAndSettle();

        final sliderFinder = find.byKey(const Key('pro-mixer-A1-gain'));
        expect(sliderFinder, findsOneWidget);
        await tester.ensureVisible(sliderFinder);
        await tester.pumpAndSettle();
        final slider = tester.widget<Slider>(sliderFinder);
        expect(slider.onChangeStart, isNotNull);
        expect(slider.onChangeEnd, isNotNull);

        final baseUndo = session.undoDepth;
        final gesture = await tester.startGesture(
          tester.getCenter(sliderFinder),
        );
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(12, 0));
          await tester.pump();
        }
        await gesture.up();
        await tester.pumpAndSettle();

        expect(session.hasActivePanelSession, isFalse);
        expect(session.undoDepth, baseUndo + 1);
        session.undo();
        expect(session.undoDepth, baseUndo);
      },
    );

    testWidgets(
      'T5: U3 mask SetClipMask / RemoveClipMask real algebra + Cancel/Apply + 1-step undo/redo',
      (tester) async {
        await _setSize(tester, desktop);
        final session = _fixtureSession();
        addTearDown(session.dispose);
        final clipId = _fixtureClipId(session);
        expect(_clipMask(session, clipId), isNull);
        session.professional.selectInspector('动效');

        await tester.pumpWidget(_harness(_inspector(session), size: desktop));
        await tester.pumpAndSettle();

        final undoBeforeAdd = session.undoDepth;
        await _tapVisible(tester, const Key('u5-clip-mask-add-btn'));
        final added = _clipMask(session, clipId);
        expect(added, isNotNull);
        expect(added!['enabled'], isTrue);
        expect((added['parameters'] as Map)['invert'], isFalse);
        expect(session.undoDepth, undoBeforeAdd + 1);
        session.undo();
        expect(_clipMask(session, clipId), isNull);
        session.redo();
        expect(_clipMask(session, clipId), isNotNull);

        await _tapVisible(tester, const Key('u5-panel-session-open-btn'));
        final beforeInvert = session.professional.nleDocument.canonicalJson;
        final undoInSession = session.undoDepth;
        await _tapVisible(tester, const Key('u5-clip-mask-invert-toggle'));
        expect(
          (_clipMask(session, clipId)!['parameters'] as Map)['invert'],
          isTrue,
        );
        expect(session.undoDepth, undoInSession);
        await _tapVisible(tester, const Key('panel-session-cancel-btn'));
        expect(session.professional.nleDocument.canonicalJson, beforeInvert);
        expect(session.undoDepth, undoInSession);

        await _tapVisible(tester, const Key('u5-panel-session-open-btn'));
        final beforeEdit = session.professional.nleDocument.canonicalJson;
        await _tapVisible(tester, const Key('u5-clip-mask-invert-toggle'));
        await _tapVisible(tester, const Key('u5-clip-mask-enabled-toggle'));
        expect(_clipMask(session, clipId)!['enabled'], isFalse);
        await _tapVisible(tester, const Key('panel-session-apply-btn'));
        expect(session.undoDepth, undoInSession + 1);
        final afterEdit = session.professional.nleDocument.canonicalJson;
        session.undo();
        expect(session.professional.nleDocument.canonicalJson, beforeEdit);
        session.redo();
        expect(session.professional.nleDocument.canonicalJson, afterEdit);

        final undoBeforeRemove = session.undoDepth;
        await _tapVisible(tester, const Key('u5-clip-mask-remove-btn'));
        expect(_clipMask(session, clipId), isNull);
        expect(session.undoDepth, undoBeforeRemove + 1);
        session.undo();
        expect(_clipMask(session, clipId), isNotNull);
        _expectNoDialogs();
      },
    );

    for (final size in const [desktop, portrait, landscape]) {
      testWidgets(
        'T6: ${size.width.toInt()}x${size.height.toInt()} '
            'U5 controls >= 48x48dp, zero overflow',
        (tester) async {
          await _setSize(tester, size);
          final session = _fixtureSession();
          addTearDown(session.dispose);
          session.professional.selectInspector('动效');
          recordedOverflows.clear();
          final defaultOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final message = details.exceptionAsString();
            recordedOverflows.add(message);
            // The pre-existing baseline 390x844 zoom-row overflow is asserted
            // explicitly below instead of failing as an unexpected error.
            if (message.contains('A RenderFlex overflowed by 4.0 pixels')) {
              return;
            }
            defaultOnError?.call(details);
          };
          addTearDown(() => FlutterError.onError = defaultOnError);

          final compact = size.width < 600 || size.height <= 480;
          await tester.pumpWidget(
            _harness(
              compact ? _compactHost(session, size) : _inspector(session),
              size: size,
            ),
          );
          await tester.pumpAndSettle();
          if (compact) {
            await tester.tap(
              find.byKey(const Key('compact-bottom-inspector-drawer-btn')),
            );
            await tester.pumpAndSettle();
          }

          void expectTouch(Key key) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget, reason: '$key');
            final s = tester.getSize(finder);
            expect(
              s.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width',
            );
            expect(
              s.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height',
            );
          }

          final openFinder = find.byKey(const Key('u5-panel-session-open-btn'));
          await tester.ensureVisible(openFinder);
          await tester.pumpAndSettle();
          expectTouch(const Key('u5-panel-session-open-btn'));
          await _tapVisible(tester, const Key('u5-panel-session-open-btn'));
          expectTouch(const Key('panel-session-cancel-btn'));
          expectTouch(const Key('panel-session-apply-btn'));
          final maskFinder = find.byKey(const Key('u5-clip-mask-add-btn'));
          await tester.ensureVisible(maskFinder);
          await tester.pumpAndSettle();
          expectTouch(const Key('u5-clip-mask-add-btn'));
          // Overflow check: the 390x844 fixture 动效 drawer already overflows
          // by 4.0px at baseline 5978ed40 in the pre-existing
          // inspector_remaining_transitions_controls.dart zoom row (verified
          // on a clean baseline checkout). U5 must add no overflow beyond it.
          final overflows = recordedOverflows.toList();
          recordedOverflows.clear();
          final unexpected = overflows
              .where(
                (e) =>
                    !(size == portrait &&
                        e.contains('A RenderFlex overflowed by 4.0 pixels')),
              )
              .toList();
          expect(unexpected, isEmpty, reason: overflows.join('\n'));
          if (size == portrait) {
            expect(
              overflows.length,
              lessThanOrEqualTo(2),
              reason: 'only the pre-existing baseline zoom-row overflow',
            );
          }
          _expectNoDialogs();
        },
      );
    }

    test(
      'T6 static: U5 files are Web-safe, add no dialogs, EditingBayTokens only',
      () {
        final panels = File('lib/professional_workbench_panels.dart')
            .readAsStringSync();
        final drawer = File('lib/compact_workbench_drawer.dart')
            .readAsStringSync();
        for (final src in [panels, drawer]) {
          for (final forbidden in const [
            'package:flutter/material.dart',
            "import 'dart:io'",
            "import 'dart:ffi'",
            "import 'dart:html'",
            'Color(0x',
            'DateTime.now',
            'Timer(',
            'Timer.periodic',
            'showModalBottomSheet',
          ]) {
            expect(src, isNot(contains(forbidden)), reason: forbidden);
          }
          expect(src, contains('package:material_ui/material_ui.dart'));
          expect(src, contains('EditingBayTokens'));
        }
        // Pre-existing render-queue dialog (1 showDialog + 1 AlertDialog) is
        // untouched; U5 adds none.
        expect('showDialog'.allMatches(panels).length, 1);
        expect('AlertDialog'.allMatches(panels).length, 1);
        expect(drawer, isNot(contains('showDialog')));
        expect(drawer, isNot(contains('AlertDialog')));
        expect(drawer, contains('PopScope'));
        expect(panels, contains('SetClipMask'));
        expect(panels, contains('RemoveClipMask'));
        expect(
          panels,
          contains('InspectorCaptionStyleControls(controller: c)'),
        );
        expect(
          panels,
          contains('InspectorEffectEnabledControls(controller: c)'),
        );
      },
    );
  });
}
