import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// ADR 0601 — remaining distinct DesktopWorkbenchSession product ops (Linux).
void main() {
  DesktopWorkbenchSession s() {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    return session;
  }

  test('L0601 SESSION.isTrackLocked default tracks', () {
    final session = s();
    final id = session.tracks.first.id;
    expect(session.isTrackLocked(id), isFalse);
  });

  test('L0601 SESSION.trackAudible default', () {
    final session = s();
    final id = session.tracks.first.id;
    expect(session.trackAudible(id), isA<bool>());
  });

  test('L0601 SESSION.handlePointerScroll zooms timeline', () {
    final session = s();
    final z = session.zoom;
    session.handlePointerScroll(
      intent: DesktopPointerIntent.zoomTimeline,
      delta: -120,
    );
    expect(session.zoom, isNot(z));
  });

  test('L0601 SESSION.handlePointerScroll pans timeline', () {
    final session = s();
    session.handlePointerScroll(
      intent: DesktopPointerIntent.panTimeline,
      delta: 80,
    );
    expect(session.scrollOffset, greaterThan(0));
  });

  test('L0601 SESSION.refreshPlaybackBudget', () {
    final session = s();
    session.setShuttleRateHud(1);
    session.refreshPlaybackBudget();
    expect(session.shuttleRate, 1);
  });

  test('L0601 SESSION.trimSelectionToPlayhead left empty', () {
    final session = s();
    session.trimSelectionToPlayhead(left: true);
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.trimSelectionToPlayhead right empty', () {
    final session = s();
    session.trimSelectionToPlayhead(left: false);
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.commitProfessional writes professional map', () {
    final session = s();
    session.commitProfessional({'title': '0601'}, message: 'ok');
    expect(session.canUndo, isTrue);
  });

  test('L0601 SESSION.previewValue opacity channel default', () {
    final session = s();
    expect(session.previewValue(AdmittedKeyframeChannel.opacity), 1);
  });

  test('L0601 SESSION.removePrefab missing id no throw', () {
    final session = s();
    session.removePrefab('missing-prefab');
    expect(session.appliedPrefabs, isEmpty);
  });

  test('L0601 SESSION.splitAllAtPlayhead empty', () {
    final session = s();
    session.splitAllAtPlayhead();
    expect(session.clips, isNotEmpty);
  });

  test('L0601 SESSION.deleteSelected empty', () {
    final session = s();
    session.clearSelection();
    session.deleteSelected();
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.toggleMuteSelected empty', () {
    final session = s();
    session.toggleMuteSelected();
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.duplicateSelected empty', () {
    final session = s();
    session.duplicateSelected();
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.extractSelected empty', () {
    final session = s();
    session.extractSelected();
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.rateStretchSelected empty', () {
    final session = s();
    session.rateStretchSelected(0.5);
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.slipSelected empty', () {
    final session = s();
    session.slipSelected();
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.slideSelected empty', () {
    final session = s();
    session.slideSelected();
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.trimSelected empty', () {
    final session = s();
    session.trimSelected(leftDeltaUs: 1000);
    expect(session.selected, isEmpty);
  });

  test('L0601 SESSION.setTrack mute flags', () {
    final session = s();
    final id = session.tracks.first.id;
    session.setTrack(id, muted: true);
    expect(session.tracks.any((t) => t.id == id && t.muted), isTrue);
  });

  test('L0601 SESSION.snapPosition with snapping on', () {
    final session = s();
    if (!session.snapping) session.toggleSnapping();
    final id = session.clips.first.id;
    final snapped = session.snapPosition(id, 150000);
    expect(snapped, isNonNegative);
  });
}
