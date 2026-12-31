import 'dart:io';

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/preview_transform_handle_overlay.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'dart:convert';

import 'professional/project_fixture.dart';

doc.ProjectDocument _buildSampleDocument() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final videoTemplate = jsonDecode(
    jsonEncode((videoTrack['items'] as List).first),
  ) as Map<String, dynamic>;
  videoTemplate['id'] = 'clip-v1';
  videoTrack['items'] = [videoTemplate];
  return doc.ProjectDocument.fromJson(raw);
}

Map<String, double>? _readTransform2d(
  doc.ProjectDocument project,
  String clipId,
) {
  final json = project.toJson();
  final effects = (json['effects'] as List? ?? const []).cast<Map>();
  for (final e in effects) {
    final owner = e['owner'];
    if (e['type'] == 'transform2d' &&
        e['enabled'] == true &&
        owner is Map &&
        owner['kind'] == 'clip' &&
        owner['id'] == clipId) {
      final params = e['parameters'] as Map;
      return {
        for (final entry in params.entries)
          entry.key as String: (entry.value as num).toDouble(),
      };
    }
  }
  return null;
}

const _body = Key('preview-transform-drag-body');
const _snapToggle = Key('preview-transform-snap-toggle-btn');
const _rotate90 = Key('preview-transform-rotate-90-btn');
const _aspectLock = Key('preview-transform-aspect-lock-btn');
const _guideX = Key('preview-transform-guide-center-x');
const _guideY = Key('preview-transform-guide-center-y');
const _badge = Key('preview-transform-snap-badge');
const _edgeLeft = Key('preview-transform-scale-left');
const _edgeRight = Key('preview-transform-scale-right');
const _edgeTop = Key('preview-transform-scale-top');
const _edgeBottom = Key('preview-transform-scale-bottom');
const _kbFocus = Key('preview-transform-keyboard-focus');
const _hud = Key('preview-transform-hud');

Widget _wrap(Widget child, {Size size = const Size(640, 360)}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: Center(
        child: SizedBox(width: size.width, height: size.height, child: child),
      ),
    ),
  );
}

DesktopWorkbenchSession _session() {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(_buildSampleDocument());
  session.selectClip('clip-v1');
  return session;
}

Widget _overlay(DesktopWorkbenchSession session) =>
    PreviewTransformHandleOverlay(
      controller: session.professional,
      enabled: true,
      child: const SizedBox.expand(key: Key('mock-monitor')),
    );

Future<void> _doubleTap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void _expectIdentity(Map<String, double>? t) {
  expect(t, isNotNull);
  expect(t!['translateX'], closeTo(0.0, 1e-6));
  expect(t['translateY'], closeTo(0.0, 1e-6));
  expect(t['scaleX'], closeTo(1.0, 1e-6));
  expect(t['scaleY'], closeTo(1.0, 1e-6));
  expect(t['rotationDeg'], closeTo(0.0, 1e-6));
}

void _expectTouch(WidgetTester tester, Key key) {
  final size = tester.getSize(find.byKey(key));
  expect(size.width, greaterThanOrEqualTo(48.0), reason: '$key width');
  expect(size.height, greaterThanOrEqualTo(48.0), reason: '$key height');
}

void main() {
  testWidgets(
    'T1: small body drag within ±0.03 snaps to center with live center guides and liveRegion badge; snap toggle off disables snapping',
    (tester) async {
      final session = _session();
      await tester.pumpWidget(_wrap(_overlay(session)));
      await tester.pumpAndSettle();

      expect(find.byKey(_snapToggle), findsOneWidget);
      _expectTouch(tester, _snapToggle);
      expect(find.byKey(_guideX), findsNothing);
      expect(find.byKey(_guideY), findsNothing);

      // The first moveBy is consumed by touch slop; the second moveBy is the
      // delivered pan delta: tx = -8 / 640 = -0.0125, ty = 4 / 360 = 0.0111.
      // Overlay is 640x360: tx = dx / 640, ty = dy / 360.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_body)),
      );
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-8, 4));
      await tester.pump();

      expect(find.byKey(_guideX), findsOneWidget);
      expect(find.byKey(_guideY), findsOneWidget);
      expect(find.byKey(_badge), findsOneWidget);
      final live = tester
          .widgetList<Semantics>(
            find.ancestor(
              of: find.byKey(_badge),
              matching: find.byType(Semantics),
            ),
          )
          .where((s) => s.properties.liveRegion == true);
      final badgeSelf = tester.widget<Widget>(find.byKey(_badge));
      final selfLive =
          badgeSelf is Semantics && badgeSelf.properties.liveRegion == true;
      expect(
        live.isNotEmpty || selfLive,
        isTrue,
        reason: 'snap badge liveRegion',
      );

      await gesture.up();
      await tester.pumpAndSettle();

      final snapped = _readTransform2d(
        session.professional.nleDocument,
        'clip-v1',
      );
      expect(snapped, isNotNull);
      expect(snapped!['translateX'], closeTo(0.0, 1e-9));
      expect(snapped['translateY'], closeTo(0.0, 1e-9));
      expect(find.byKey(_guideX), findsNothing);
      expect(find.byKey(_guideY), findsNothing);

      // Toggle snapping off: same small displacement no longer snaps.
      await tester.tap(find.byKey(_snapToggle));
      await tester.pumpAndSettle();
      final g2 = await tester.startGesture(tester.getCenter(find.byKey(_body)));
      await g2.moveBy(const Offset(30, 0));
      await tester.pump();
      await g2.moveBy(const Offset(-8, 4));
      await tester.pump();
      expect(find.byKey(_guideX), findsNothing);
      expect(find.byKey(_guideY), findsNothing);
      await g2.up();
      await tester.pumpAndSettle();

      final free = _readTransform2d(
        session.professional.nleDocument,
        'clip-v1',
      );
      expect(free, isNotNull);
      expect(free!['translateX']!.abs(), greaterThan(0.0));
      expect(free['translateX']!.abs(), lessThanOrEqualTo(0.03));
      expect(free['translateY']!.abs(), greaterThan(0.0));
      expect(free['translateY']!.abs(), lessThanOrEqualTo(0.03));
    },
  );

  testWidgets(
    'T2: 90° quick rotate steps 0→90→180→-90→0 with single-step undo; rotate drag snaps to standard angles within ±3°',
    (tester) async {
      final session = _session();
      await tester.pumpWidget(_wrap(_overlay(session)));
      await tester.pumpAndSettle();

      expect(find.byKey(_rotate90), findsOneWidget);
      _expectTouch(tester, _rotate90);

      Future<double> rot() async {
        final t = _readTransform2d(session.professional.nleDocument, 'clip-v1');
        return t?['rotationDeg'] ?? 0.0;
      }

      await tester.tap(find.byKey(_rotate90));
      await tester.pumpAndSettle();
      expect(await rot(), closeTo(90.0, 1e-6));

      session.undo();
      await tester.pumpAndSettle();
      expect(await rot(), closeTo(0.0, 1e-6));

      for (final expected in [90.0, 180.0, -90.0, 0.0]) {
        await tester.tap(find.byKey(_rotate90));
        await tester.pumpAndSettle();
        expect(await rot(), closeTo(expected, 1e-6));
      }

      session.undo();
      session.undo();
      session.undo();
      session.undo();
      await tester.pumpAndSettle();
      expect(await rot(), closeTo(0.0, 1e-6));

      // Rotate drag: deltaDeg = dx * 0.6 → dx ≈ 146.7 yields ≈ 88°, snaps to 90°.
      final g = await tester.startGesture(
        tester.getCenter(
          find.byKey(const Key('preview-transform-rotate-handle')),
        ),
      );
      await g.moveBy(const Offset(40, 0));
      await tester.pump();
      await g.moveBy(const Offset(106, 0));
      await tester.pump();
      expect(find.byKey(_badge), findsOneWidget);
      await g.up();
      await tester.pumpAndSettle();
      final snappedRot = await rot();
      expect(snappedRot, closeTo(90.0, 1e-6));
    },
  );

  testWidgets(
    'T3: double-tap on selection box resets to identity as one reversible step',
    (tester) async {
      final session = _session();
      await tester.pumpWidget(_wrap(_overlay(session)));
      await tester.pumpAndSettle();

      final applied = session.professional.applyInspectorClipTransform(
        'clip-v1',
        translateX: 0.25,
        translateY: -0.15,
        scaleX: 1.5,
        scaleY: 1.2,
        rotationDeg: 30.0,
      );
      expect(applied.ok, isTrue);
      await tester.pumpAndSettle();

      await _doubleTap(tester, find.byKey(_body));

      _expectIdentity(
        _readTransform2d(session.professional.nleDocument, 'clip-v1'),
      );

      session.undo();
      await tester.pumpAndSettle();
      final restored = _readTransform2d(
        session.professional.nleDocument,
        'clip-v1',
      );
      expect(restored, isNotNull);
      expect(restored!['translateX'], closeTo(0.25, 1e-6));
      expect(restored['translateY'], closeTo(-0.15, 1e-6));
      expect(restored['scaleX'], closeTo(1.5, 1e-6));
      expect(restored['scaleY'], closeTo(1.2, 1e-6));
      expect(restored['rotationDeg'], closeTo(30.0, 1e-6));
    },
  );

  testWidgets(
    'T4: aspect lock hides edge handles by default; unlocking shows 4 edge midpoint handles with single-axis stretch, dual-axis HUD and single-step undo',
    (tester) async {
      final session = _session();
      await tester.pumpWidget(_wrap(_overlay(session)));
      await tester.pumpAndSettle();

      expect(find.byKey(_aspectLock), findsOneWidget);
      _expectTouch(tester, _aspectLock);
      for (final k in [_edgeLeft, _edgeRight, _edgeTop, _edgeBottom]) {
        expect(find.byKey(k), findsNothing, reason: '$k hidden while locked');
      }

      await tester.tap(find.byKey(_aspectLock));
      await tester.pumpAndSettle();
      for (final k in [_edgeLeft, _edgeRight, _edgeTop, _edgeBottom]) {
        expect(
          find.byKey(k),
          findsOneWidget,
          reason: '$k visible when unlocked',
        );
        _expectTouch(tester, k);
      }

      await tester.drag(find.byKey(_edgeRight), const Offset(60, 30));
      await tester.pumpAndSettle();
      final afterRight = _readTransform2d(
        session.professional.nleDocument,
        'clip-v1',
      );
      expect(afterRight, isNotNull);
      expect(afterRight!['scaleX']!, greaterThan(1.05));
      expect(afterRight['scaleX']!, lessThanOrEqualTo(4.0));
      expect(afterRight['scaleY']!, closeTo(1.0, 1e-6));

      expect(
        find.descendant(
          of: find.byKey(_hud),
          matching: find.textContaining('×'),
        ),
        findsOneWidget,
      );

      session.undo();
      await tester.pumpAndSettle();
      expect(
        _readTransform2d(session.professional.nleDocument, 'clip-v1'),
        isNull,
      );

      await tester.drag(find.byKey(_edgeBottom), const Offset(30, 50));
      await tester.pumpAndSettle();
      final afterBottom = _readTransform2d(
        session.professional.nleDocument,
        'clip-v1',
      );
      expect(afterBottom, isNotNull);
      expect(afterBottom!['scaleY']!, greaterThan(1.05));
      expect(afterBottom['scaleY']!, lessThanOrEqualTo(4.0));
      expect(afterBottom['scaleX']!, closeTo(1.0, 1e-6));

      session.undo();
      await tester.pumpAndSettle();
      expect(
        _readTransform2d(session.professional.nleDocument, 'clip-v1'),
        isNull,
      );

      // Re-lock hides edge handles again.
      await tester.tap(find.byKey(_aspectLock));
      await tester.pumpAndSettle();
      expect(find.byKey(_edgeRight), findsNothing);
    },
  );

  testWidgets(
    'T5: focusing the selection box enables arrow-key nudge 0.01 and Shift+arrow 0.05, each a single undo step',
    (tester) async {
      final session = _session();
      await tester.pumpWidget(_wrap(_overlay(session)));
      await tester.pumpAndSettle();

      expect(find.byKey(_kbFocus), findsOneWidget);
      await tester.tap(find.byKey(_body));
      await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      var t = _readTransform2d(session.professional.nleDocument, 'clip-v1');
      expect(t, isNotNull);
      expect(t!['translateX'], closeTo(0.01, 1e-6));
      expect(t['translateY'], closeTo(0.0, 1e-6));

      session.undo();
      await tester.pumpAndSettle();
      expect(
        _readTransform2d(session.professional.nleDocument, 'clip-v1'),
        isNull,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      t = _readTransform2d(session.professional.nleDocument, 'clip-v1');
      expect(t, isNotNull);
      expect(t!['translateY'], closeTo(0.05, 1e-6));
      expect(t['translateX'], closeTo(0.0, 1e-6));

      session.undo();
      await tester.pumpAndSettle();
      expect(
        _readTransform2d(session.professional.nleDocument, 'clip-v1'),
        isNull,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      t = _readTransform2d(session.professional.nleDocument, 'clip-v1');
      expect(t, isNotNull);
      expect(t!['translateX'], closeTo(-0.01, 1e-6));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      t = _readTransform2d(session.professional.nleDocument, 'clip-v1');
      expect(t!['translateY'], closeTo(-0.01, 1e-6));
    },
  );

  testWidgets(
    'T6: 1280×800, 390×844 and 844×390 viewports render HUD and unlocked edge handles without overflow and with >=48×48dp targets',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        final session = _session();
        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: SizedBox.expand(
                child: KeyedSubtree(
                  key: ValueKey(size),
                  child: _overlay(session),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'locked overflow at $size',
        );

        await tester.tap(find.byKey(_aspectLock));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'unlocked overflow at $size',
        );

        for (final k in [
          _snapToggle,
          _rotate90,
          _aspectLock,
          const Key('preview-transform-reset-btn'),
          _edgeLeft,
          _edgeRight,
          _edgeTop,
          _edgeBottom,
          const Key('preview-transform-scale-tl'),
          const Key('preview-transform-scale-tr'),
          const Key('preview-transform-scale-bl'),
          const Key('preview-transform-scale-br'),
          const Key('preview-transform-rotate-handle'),
        ]) {
          expect(find.byKey(k), findsOneWidget, reason: '$k at $size');
          _expectTouch(tester, k);
        }

        final hudRect = tester.getRect(find.byKey(_hud));
        expect(
          hudRect.left,
          greaterThanOrEqualTo(0.0),
          reason: 'hud left $size',
        );
        expect(
          hudRect.right,
          lessThanOrEqualTo(size.width + 0.01),
          reason: 'hud right $size',
        );

        final hudMaterial = tester.widgetList<Material>(
          find.ancestor(of: find.byKey(_hud), matching: find.byType(Material)),
        );
        final selfMaterial = tester.widget(find.byKey(_hud));
        final clipped =
            hudMaterial.any((m) => m.clipBehavior == Clip.antiAlias) ||
            (selfMaterial is Material &&
                selfMaterial.clipBehavior == Clip.antiAlias);
        expect(clipped, isTrue, reason: 'HUD Material clipBehavior at $size');
        expect(
          find.descendant(
            of: find.byKey(_hud),
            matching: find.byType(MergeSemantics),
          ),
          findsWidgets,
        );
      }
    },
  );

  test('T6b: static public keys and redline guard on lib/preview_transform_handle_overlay.dart', () {
    final raw = File('lib/preview_transform_handle_overlay.dart')
        .readAsStringSync();
    final codeOnly = raw
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');
    for (final forbidden in const [
      'dart:io',
      'dart:ffi',
      'dart:isolate',
      'dart:html',
      'package:flutter/material.dart',
      'Color(0x',
      'DateTime.now',
      'Timer.',
      'showDialog(',
      'AlertDialog(',
      'SimpleDialog(',
      'showModalBottomSheet(',
    ]) {
      expect(
        codeOnly.contains(forbidden),
        isFalse,
        reason: 'Forbidden token: $forbidden',
      );
    }
    expect(codeOnly.contains('package:material_ui/material_ui.dart'), isTrue);
    expect(codeOnly.contains('Clip.antiAlias'), isTrue);
    expect(codeOnly.contains('liveRegion: true'), isTrue);
    expect(codeOnly.contains('MergeSemantics'), isTrue);
    expect(codeOnly.contains('Wrap('), isTrue);

    for (final name in const [
      'snapToggleButtonKey',
      'rotate90ButtonKey',
      'aspectLockButtonKey',
      'guideCenterXKey',
      'guideCenterYKey',
      'snapBadgeKey',
      'scaleLeftKey',
      'scaleRightKey',
      'scaleTopKey',
      'scaleBottomKey',
      'keyboardFocusKey',
      'selectionBoxKey',
      'dragBodyKey',
      'scaleTopLeftKey',
      'scaleTopRightKey',
      'scaleBottomLeftKey',
      'scaleBottomRightKey',
      'rotateHandleKey',
      'hudKey',
      'resetButtonKey',
      'errorKey',
    ]) {
      expect(
        codeOnly.contains('static const Key $name'),
        isTrue,
        reason: 'Missing public static key: $name',
      );
    }
  });
}
