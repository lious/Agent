// P0 UI Batch 6 Slice 1 (2026-12-18):
// Inline Inspector controls for Dissolve, LumaWipe, ClockWipe (G10), and ZoomTransition (G11).
// Linux widget tests only; not six-platform acceptance; preview/export remain inconsistent.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'project_fixture.dart';

doc.ProjectDocument _threeClips({bool lockedTrack = false}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>,
      track = raw['sequences'][0]['tracks'][0] as Map;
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

Future<void> _pumpMotionInspector(
  WidgetTester tester,
  DesktopWorkbenchSession session,
) async {
  tester.view.physicalSize = const Size(1200, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ProfessionalInspector(
          controller: session.professional,
          tab: '动效',
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  expect(finder, findsOneWidget, reason: 'Expected widget with key $key');
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('P0 UI Batch 6 Slice 1: Dissolve, LumaWipe, ClockWipe, ZoomTransition controls', () {
    testWidgets(
      'Dissolve: apply via Slider + button (>=48dp), undo/redo, and remove',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');
        await _pumpMotionInspector(tester, s);

        expect(find.byKey(const Key('inspector-dissolve-section')), findsOneWidget);
        final applySize = tester.getSize(find.byKey(const Key('inspector-dissolve-apply')));
        expect(applySize.width, greaterThanOrEqualTo(48));
        expect(applySize.height, greaterThanOrEqualTo(48));

        await _tapKey(tester, 'inspector-dissolve-apply');
        var transitions = s.professional.nleDocument.toJson()['transitions'] as List;
        expect(transitions, hasLength(1));
        expect((transitions.single as Map)['leftClipId'], 'clip-0');

        s.undo();
        await tester.pumpAndSettle();
        expect(s.professional.nleDocument.toJson()['transitions'] as List, isEmpty);

        s.redo();
        await tester.pumpAndSettle();
        expect(s.professional.nleDocument.toJson()['transitions'] as List, hasLength(1));

        await _tapKey(tester, 'inspector-dissolve-remove');
        expect(s.professional.nleDocument.toJson()['transitions'] as List, isEmpty);
      },
    );

    testWidgets(
      'LumaWipe, ClockWipe (G10), and ZoomTransition (G11): apply, undo/redo, remove, and mutual exclusion',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');
        await _pumpMotionInspector(tester, s);

        // 1) LumaWipe
        await _tapKey(tester, 'inspector-luma-apply');
        expect(doc.lumaWipeEffects(s.professional.nleDocument.toJson()), hasLength(1));

        // Mutual exclusion: while LumaWipe is present, ZoomTransition must refuse with UNSUPPORTED_EDIT_TECHNIQUE
        await _tapKey(tester, 'inspector-zoom-apply');
        expect(doc.zoomTransitionEffects(s.professional.nleDocument.toJson()), isEmpty);
        expect(find.byKey(const Key('inspector-zoom-error')), findsOneWidget);

        await _tapKey(tester, 'inspector-luma-remove');
        expect(doc.lumaWipeEffects(s.professional.nleDocument.toJson()), isEmpty);

        // 2) ClockWipe (G10)
        await _tapKey(tester, 'inspector-clock-dir-counterClockwise');
        await _tapKey(tester, 'inspector-clock-apply');
        final clocks = doc.clockWipeTransitionEffects(s.professional.nleDocument.toJson());
        expect(clocks, hasLength(1));
        expect((clocks.single['parameters'] as Map)['direction'], 'counterClockwise');
        await _tapKey(tester, 'inspector-clock-remove');
        expect(doc.clockWipeTransitionEffects(s.professional.nleDocument.toJson()), isEmpty);

        // 3) ZoomTransition (G11)
        await _tapKey(tester, 'inspector-zoom-mode-zoomOut');
        await _tapKey(tester, 'inspector-zoom-apply');
        final zooms = doc.zoomTransitionEffects(s.professional.nleDocument.toJson());
        expect(zooms, hasLength(1));
        expect((zooms.single['parameters'] as Map)['mode'], 'zoomOut');

        s.undo();
        await tester.pumpAndSettle();
        expect(doc.zoomTransitionEffects(s.professional.nleDocument.toJson()), isEmpty);
        s.redo();
        await tester.pumpAndSettle();
        expect(doc.zoomTransitionEffects(s.professional.nleDocument.toJson()), hasLength(1));

        await _tapKey(tester, 'inspector-zoom-remove');
        expect(doc.zoomTransitionEffects(s.professional.nleDocument.toJson()), isEmpty);
      },
    );

    testWidgets(
      'Last clip refuses with TRANSITION_NOT_ADJACENT and locked track refuses with FIELD_LOCKED',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-2');
        await _pumpMotionInspector(tester, s);

        await _tapKey(tester, 'inspector-zoom-apply');
        expect(doc.zoomTransitionEffects(s.professional.nleDocument.toJson()), isEmpty);
        expect(find.byKey(const Key('inspector-zoom-error')), findsOneWidget);

        final lockedSession = DesktopWorkbenchSession();
        addTearDown(lockedSession.dispose);
        lockedSession.professional.bindNleDocument(_threeClips(lockedTrack: true));
        lockedSession.selectClip('clip-0');
        await _pumpMotionInspector(tester, lockedSession);

        await _tapKey(tester, 'inspector-clock-apply');
        expect(
          doc.clockWipeTransitionEffects(lockedSession.professional.nleDocument.toJson()),
          isEmpty,
        );
        expect(find.byKey(const Key('inspector-clock-error')), findsOneWidget);
      },
    );
  });
}
