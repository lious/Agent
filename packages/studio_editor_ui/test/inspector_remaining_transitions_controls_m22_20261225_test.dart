// Slice M22 (2026-12-25): InspectorRemainingTransitionsControls dark editing bay,
// pre-existing 10px zoom-section overflow fix, and >=48x48dp touch targets.
// Cloud Linux widget tests only; not physical device, six-platform, PEC, I-023,
// default export limiter, or direct RTC acceptance.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_remaining_transitions_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';

doc.ProjectDocument _threeClips({bool lockedTrack = false}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['locked'] = lockedTrack;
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

DesktopWorkbenchSession _newSession({String selectedClip = 'clip-1'}) {
  final s = DesktopWorkbenchSession();
  addTearDown(s.dispose);
  s.professional.bindNleDocument(_threeClips());
  s.selectClip(selectedClip);
  return s;
}

Widget _wrap(DesktopWorkbenchSession session, {double width = 320}) =>
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: session,
                builder: (context, _) => InspectorRemainingTransitionsControls(
                  controller: session.professional,
                ),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets(
    'M22 T1: 4 transition sections use EditingBayTokens dark Material cards and live status badges',
    (tester) async {
      final session = _newSession(selectedClip: 'clip-1');

      await tester.pumpWidget(_wrap(session, width: 320));
      await tester.pumpAndSettle();

      const sectionKeys = [
        Key('inspector-dissolve-section'),
        Key('inspector-luma-section'),
        Key('inspector-clock-section'),
        Key('inspector-zoom-section'),
      ];
      const badgeKeys = [
        Key('inspector-dissolve-status-badge'),
        Key('inspector-luma-status-badge'),
        Key('inspector-clock-status-badge'),
        Key('inspector-zoom-status-badge'),
      ];

      for (final k in sectionKeys) {
        final sectionFinder = find.byKey(k);
        expect(sectionFinder, findsOneWidget);
        final mat = tester.widget<Material>(
          find.descendant(of: sectionFinder, matching: find.byType(Material)).first,
        );
        expect(mat.color, const Color(EditingBayTokens.surface));
        expect(mat.clipBehavior, Clip.antiAlias);
      }

      for (final bk in badgeKeys) {
        expect(find.byKey(bk), findsOneWidget);
        expect(
          find.descendant(of: find.byKey(bk), matching: find.text('未添加')),
          findsOneWidget,
        );
      }

      // Apply Dissolve and verify badge updates live
      await tester.ensureVisible(find.byKey(const Key('inspector-dissolve-apply')));
      await tester.tap(find.byKey(const Key('inspector-dissolve-apply')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('inspector-dissolve-status-badge')),
          matching: find.textContaining('已启用'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'M22 T2: narrow inspector (240dp) and 3 viewports (1280x800, 390x844, 844x390) zero overflow',
    (tester) async {
      final session = _newSession(selectedClip: 'clip-1');

      final errors = <FlutterErrorDetails>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = oldHandler);

      // Narrow 240dp inspector (reproduces mainline 10px overflow on inspector-zoom-section)
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrap(session, width: 240));
      await tester.pumpAndSettle();

      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(
          _wrap(session, width: size.width < 420 ? size.width - 24 : 300),
        );
        await tester.pumpAndSettle();
      }

      FlutterError.onError = oldHandler;
      expect(
        errors,
        isEmpty,
        reason: 'Expected zero RenderFlex overflows across narrow and 3 viewports',
      );
    },
  );

  testWidgets(
    'M22 T3: all interactive touch targets meet >=48x48dp EditingBayTokens.minTouch',
    (tester) async {
      final session = _newSession(selectedClip: 'clip-1');

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrap(session, width: 340));
      await tester.pumpAndSettle();

      const touchKeys = [
        Key('inspector-dissolve-apply'),
        Key('inspector-dissolve-remove'),
        Key('inspector-luma-invert-switch'),
        Key('inspector-luma-apply'),
        Key('inspector-luma-remove'),
        Key('inspector-clock-dir-clockwise'),
        Key('inspector-clock-dir-counterClockwise'),
        Key('inspector-clock-apply'),
        Key('inspector-clock-remove'),
        Key('inspector-zoom-mode-zoomIn'),
        Key('inspector-zoom-mode-zoomOut'),
        Key('inspector-zoom-apply'),
        Key('inspector-zoom-remove'),
      ];

      for (final k in touchKeys) {
        final finder = find.byKey(k);
        expect(finder, findsOneWidget, reason: 'Missing key $k');
        final size = tester.getSize(finder);
        expect(
          size.width >= EditingBayTokens.minTouch &&
              size.height >= EditingBayTokens.minTouch,
          isTrue,
          reason: '$k size=$size must be >= 48x48dp',
        );
      }
    },
  );

  testWidgets(
    'M22 T4: apply, remove, error banner, and clip-switch error reset zero regression',
    (tester) async {
      final session = _newSession(selectedClip: 'clip-0');

      await tester.pumpWidget(_wrap(session, width: 320));
      await tester.pumpAndSettle();

      // Apply & remove Zoom transition on clip-0 (adjacent to clip-1)
      await tester.ensureVisible(find.byKey(const Key('inspector-zoom-mode-zoomOut')));
      await tester.tap(find.byKey(const Key('inspector-zoom-mode-zoomOut')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('inspector-zoom-apply')));
      await tester.tap(find.byKey(const Key('inspector-zoom-apply')));
      await tester.pumpAndSettle();

      expect(session.professional.zoomTransitionForLeftClip('clip-0'), isNotNull);
      expect(
        find.descendant(
          of: find.byKey(const Key('inspector-zoom-status-badge')),
          matching: find.textContaining('已启用'),
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byKey(const Key('inspector-zoom-remove')));
      await tester.tap(find.byKey(const Key('inspector-zoom-remove')));
      await tester.pumpAndSettle();
      expect(session.professional.zoomTransitionForLeftClip('clip-0'), isNull);

      // Select clip-2 (last clip, no right neighbor -> error banner appears)
      session.selectClip('clip-2');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('inspector-dissolve-apply')));
      await tester.tap(find.byKey(const Key('inspector-dissolve-apply')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inspector-dissolve-error')), findsOneWidget);

      // Switching back to clip-1 clears error banner
      session.selectClip('clip-1');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inspector-dissolve-error')), findsNothing);
    },
  );

  test(
    'M22 T5: static Web-safe & UI redline guard on inspector_remaining_transitions_controls.dart',
    () {
      final src = File('lib/inspector_remaining_transitions_controls.dart')
          .readAsStringSync();
      expect(src, isNot(contains('package:flutter/material.dart')));
      expect(src, isNot(contains('dart:io')));
      expect(src, isNot(contains('dart:ffi')));
      expect(src, isNot(contains('dart:isolate')));
      expect(src, isNot(contains('dart:html')));
      expect(src, isNot(contains('package:studio_sdk/studio_sdk.dart')));
      expect(src, isNot(contains('Color(0x')));
      expect(src, isNot(contains('showDialog')));
      expect(src, isNot(contains('AlertDialog')));
      expect(src, isNot(contains('showModalBottomSheet')));
      expect(src, isNot(contains('DateTime.now')));
      expect(src, isNot(contains('Timer.')));
      expect(src, contains('EditingBayPalette.of(context)'));
      expect(src, contains('palette.surface'));
      expect(src, contains('EditingBayTokens.minTouch'));
    },
  );
}
