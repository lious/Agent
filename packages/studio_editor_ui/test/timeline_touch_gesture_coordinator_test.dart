import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';

void main() {
  group('TimelineTouchGestureCoordinator state machine', () {
    test('long-press enters multi-select and never commits a move even if pointer drags', () {
      var commits = 0;
      Set<String> lastSelection = const {};
      final c = TimelineTouchGestureCoordinator(
        onSelectionChanged: (s) => lastSelection = s,
        onCommitMove: (_, _) => commits++,
      );

      c.pointerDown(1);
      c.longPressClip('clip-1');
      expect(c.state, TimelineTouchGestureState.longPressMultiSelect);
      expect(lastSelection, {'clip-1'});
      expect(c.isGestureActive, isTrue);

      // Concurrent/subsequent drag on same gesture sequence must NOT upgrade to drag or commit.
      c.dragStart('clip-1');
      c.dragUpdate(48.0);
      c.dragEnd();
      expect(c.state, TimelineTouchGestureState.longPressMultiSelect);
      expect(commits, 0);

      c.pointerUp(1);
      expect(c.state, TimelineTouchGestureState.idle);
      expect(c.isGestureActive, isFalse);
      expect(commits, 0);
    });

    test('drag updates ghost only and commits exactly once on normal release with non-zero delta', () {
      final committed = <(Set<String>, double)>[];
      final c = TimelineTouchGestureCoordinator(
        initialSelection: const {'clip-1', 'clip-2'},
        onCommitMove: (ids, delta) => committed.add((Set.of(ids), delta)),
      );

      c.pointerDown(1);
      c.dragStart('clip-1');
      expect(c.state, TimelineTouchGestureState.draggingGhost);
      expect(c.isGestureActive, isTrue);

      c.dragUpdate(20.0);
      c.dragUpdate(55.0);
      expect(c.ghostDeltaPx, 55.0);
      expect(committed, isEmpty);

      c.dragEnd();
      c.pointerUp(1);
      expect(c.state, TimelineTouchGestureState.idle);
      expect(c.ghostDeltaPx, isNull);
      expect(committed.length, 1);
      expect(committed.single.$1, {'clip-1', 'clip-2'});
      expect(committed.single.$2, 55.0);
    });

    test('pinch-zoom preempts active drag, discards ghost, never commits move, and only scales timeline viewport', () {
      var commits = 0;
      double? latestPps;
      final c = TimelineTouchGestureCoordinator(
        initialPixelsPerSecond: 100.0,
        minPixelsPerSecond: 20.0,
        maxPixelsPerSecond: 400.0,
        onZoomChanged: (pps) => latestPps = pps,
        onCommitMove: (_, _) => commits++,
      );

      c.pointerDown(1);
      c.dragStart('clip-1');
      c.dragUpdate(30.0);
      expect(c.state, TimelineTouchGestureState.draggingGhost);

      // Second finger arrives: pinch preempts drag immediately.
      c.pointerDown(2);
      expect(c.state, TimelineTouchGestureState.pinchZooming);
      expect(c.ghostDeltaPx, isNull);
      expect(c.isGestureActive, isTrue);

      // Single-finger drag updates during pinch are locked out.
      c.dragUpdate(90.0);
      c.dragEnd();
      expect(commits, 0);

      // Pinch scales timeline viewport clamped to [20, 400].
      c.pinchScaleUpdate(2.5);
      expect(c.pixelsPerSecond, 250.0);
      expect(latestPps, 250.0);

      c.pinchScaleUpdate(10.0);
      expect(c.pixelsPerSecond, 400.0);

      // Lifting only one finger keeps pinchZooming active until ALL pointers lift.
      c.pointerUp(2);
      expect(c.state, TimelineTouchGestureState.pinchZooming);
      expect(c.isGestureActive, isTrue);

      c.pointerUp(1);
      expect(c.state, TimelineTouchGestureState.idle);
      expect(c.isGestureActive, isFalse);
      expect(commits, 0);
    });

    test('cancel (Escape / pointerCancel) discards ghost and never writes document', () {
      var commits = 0;
      final c = TimelineTouchGestureCoordinator(
        onCommitMove: (_, _) => commits++,
      );

      c.pointerDown(1);
      c.dragStart('clip-1');
      c.dragUpdate(42.0);
      c.cancel();
      expect(c.ghostDeltaPx, isNull);
      c.dragEnd();
      c.pointerUp(1);
      expect(c.state, TimelineTouchGestureState.idle);
      expect(commits, 0);
    });
  });

  group('StudioTouchTimelineToolbar & Surface Widget tests (Linux simulation)', () {
    testWidgets('touch target controls enforce >= 48x48 dp and button alternatives work', (tester) async {
      final coordinator = TimelineTouchGestureCoordinator(
        initialPixelsPerSecond: 100.0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudioTouchTimelineToolbar(
              coordinator: coordinator,
              activeClipId: 'clip-1',
            ),
          ),
        ),
      );

      for (final keyName in const [
        'touch-timeline-multiselect-toggle',
        'touch-timeline-zoom-out',
        'touch-timeline-zoom-in',
      ]) {
        final size = tester.getSize(find.byKey(Key(keyName)));
        expect(size.width, greaterThanOrEqualTo(48.0), reason: '$keyName width >= 48');
        expect(size.height, greaterThanOrEqualTo(48.0), reason: '$keyName height >= 48');
      }

      await tester.tap(find.byKey(const Key('touch-timeline-zoom-in')));
      await tester.pump();
      expect(coordinator.pixelsPerSecond, greaterThan(100.0));

      await tester.tap(find.byKey(const Key('touch-timeline-multiselect-toggle')));
      await tester.pump();
      expect(coordinator.selectedClipIds, contains('clip-1'));
    });

    testWidgets('Escape key cancels active drag ghost without committing', (tester) async {
      var commits = 0;
      final coordinator = TimelineTouchGestureCoordinator(
        onCommitMove: (_, _) => commits++,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudioTouchTimelineSurface(
              coordinator: coordinator,
              hitTestClipId: (_) => 'clip-1',
              child: const SizedBox(width: 400, height: 120),
            ),
          ),
        ),
      );

      final surface = find.byKey(const Key('touch-timeline-surface'));
      final center = tester.getCenter(surface);
      final gesture = await tester.startGesture(center);
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(coordinator.state, TimelineTouchGestureState.draggingGhost);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(commits, 0);
      expect(coordinator.state, TimelineTouchGestureState.idle);
    });

    testWidgets('two-finger pinch scales viewport only and preempts drag with zero move commits', (tester) async {
      var commits = 0;
      final coordinator = TimelineTouchGestureCoordinator(
        initialPixelsPerSecond: 100.0,
        minPixelsPerSecond: 20.0,
        maxPixelsPerSecond: 400.0,
        onCommitMove: (_, _) => commits++,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudioTouchTimelineSurface(
              coordinator: coordinator,
              hitTestClipId: (_) => 'clip-1',
              child: const SizedBox(width: 400, height: 120),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byKey(const Key('touch-timeline-surface')));
      final g1 = await tester.startGesture(center - const Offset(30, 0), pointer: 10);
      await tester.pump();
      await g1.moveBy(const Offset(10, 0));
      await tester.pump();

      final g2 = await tester.startGesture(center + const Offset(30, 0), pointer: 11);
      await tester.pump();
      expect(coordinator.state, TimelineTouchGestureState.pinchZooming);
      expect(coordinator.ghostDeltaPx, isNull);

      await g1.moveBy(const Offset(-30, 0));
      await g2.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(coordinator.pixelsPerSecond, greaterThan(100.0));

      await g2.up();
      await tester.pump();
      expect(coordinator.state, TimelineTouchGestureState.pinchZooming);

      await g1.up();
      await tester.pump();
      expect(coordinator.state, TimelineTouchGestureState.idle);
      expect(commits, 0);
    });

    testWidgets('long-press + drag enters multi-select and never commits a move', (tester) async {
      var commits = 0;
      final coordinator = TimelineTouchGestureCoordinator(
        onCommitMove: (_, _) => commits++,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudioTouchTimelineSurface(
              coordinator: coordinator,
              hitTestClipId: (_) => 'clip-1',
              child: const SizedBox(width: 400, height: 120),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byKey(const Key('touch-timeline-surface')));
      final g = await tester.startGesture(center, pointer: 20);
      await tester.pump(const Duration(milliseconds: 650));
      expect(coordinator.state, TimelineTouchGestureState.longPressMultiSelect);
      expect(coordinator.selectedClipIds, contains('clip-1'));

      await g.moveBy(const Offset(50, 0));
      await tester.pump();
      await g.up();
      await tester.pump();
      expect(coordinator.state, TimelineTouchGestureState.idle);
      expect(commits, 0);
    });
  });
}
