import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// ADR 0596 — distinct Linux session shortcut handlers (t421u/t422u).
/// One test per DesktopShortcutId command path. No param mega grids.
/// Counts toward Linux floor only. Formal acceptances unmarked.
void main() {
  test('L0596 SC.playPause session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    final before = s.isPlaying;
    s.handleShortcut(DesktopShortcutId.playPause);
    expect(s.isPlaying, isNot(equals(before)));
  });
  test('L0596 SC.shuttleReverse session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.handleShortcut(DesktopShortcutId.shuttleReverse);
    expect(s.shuttleRate, lessThan(0));
    expect(s.isPlaying, isTrue);
  });
  test('L0596 SC.shuttlePause session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.isPlaying = true;
    s.shuttleRate = 2;
    s.handleShortcut(DesktopShortcutId.shuttlePause);
    expect(s.isPlaying, isFalse);
    expect(s.shuttleRate, 0);
  });
  test('L0596 SC.shuttleForward session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.handleShortcut(DesktopShortcutId.shuttleForward);
    expect(s.shuttleRate, greaterThan(0));
    expect(s.isPlaying, isTrue);
  });
  test('L0596 SC.frameBack session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(500000);
    final before = s.playheadUs;
    s.handleShortcut(DesktopShortcutId.frameBack);
    expect(s.playheadUs, lessThan(before));
  });
  test('L0596 SC.frameForward session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(500000);
    final before = s.playheadUs;
    s.handleShortcut(DesktopShortcutId.frameForward);
    expect(s.playheadUs, greaterThan(before));
  });
  test('L0596 SC.skipBack1s session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(2000000);
    final before = s.playheadUs;
    s.handleShortcut(DesktopShortcutId.skipBack1s);
    expect(s.playheadUs, before - 1000000);
  });
  test('L0596 SC.skipForward1s session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(1000000);
    final before = s.playheadUs;
    s.handleShortcut(DesktopShortcutId.skipForward1s);
    expect(s.playheadUs, before + 1000000);
  });
  test('L0596 SC.goStart session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(3000000);
    s.handleShortcut(DesktopShortcutId.goStart);
    expect(s.playheadUs, 0);
    expect(s.isPlaying, isFalse);
  });
  test('L0596 SC.goEnd session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(0);
    s.handleShortcut(DesktopShortcutId.goEnd);
    expect(s.playheadUs, s.timelineDurationUs);
    expect(s.isPlaying, isFalse);
  });
  test('L0596 SC.markIn session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(1234567);
    s.handleShortcut(DesktopShortcutId.markIn);
    expect(s.inPointUs, 1234567);
  });
  test('L0596 SC.markOut session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(2345678);
    s.handleShortcut(DesktopShortcutId.markOut);
    expect(s.outPointUs, 2345678);
  });
  test('L0596 SC.undo session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.selectClip('clip-v1');
    s.toggleMuteSelected();
    expect(s.canUndo, isTrue);
    s.handleShortcut(DesktopShortcutId.undo);
  });
  test('L0596 SC.redo session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.selectClip('clip-v1');
    s.toggleMuteSelected();
    s.undo();
    expect(s.canRedo, isTrue);
    s.handleShortcut(DesktopShortcutId.redo);
  });
  test('L0596 SC.split session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.selectClip('clip-v1');
    s.scrubTo(2000000);
    final n = s.clips.length;
    s.handleShortcut(DesktopShortcutId.split);
    expect(s.clips.length, greaterThan(n));
  });
  test('L0596 SC.deleteSelection session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.selectClip('clip-v2');
    final n = s.clips.length;
    s.handleShortcut(DesktopShortcutId.deleteSelection);
    expect(s.clips.length, lessThan(n));
  });
  test('L0596 SC.extractSelection session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.selectClip('clip-v2');
    final n = s.clips.length;
    s.handleShortcut(DesktopShortcutId.extractSelection);
    expect(s.clips.length, lessThan(n));
  });
  test('L0596 SC.duplicateSelection session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.selectClip('clip-v1');
    final n = s.clips.length;
    s.handleShortcut(DesktopShortcutId.duplicateSelection);
    expect(s.clips.length, greaterThan(n));
  });
  test('L0596 SC.toggleSnapping session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    final before = s.snapping;
    s.handleShortcut(DesktopShortcutId.toggleSnapping);
    expect(s.snapping, isNot(equals(before)));
  });
  test('L0596 SC.toggleMarker session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(1500000);
    final n = s.markers.length;
    s.handleShortcut(DesktopShortcutId.toggleMarker);
    expect(s.markers.length, isNot(equals(n)));
  });
  test('L0596 SC.trimInToHead session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.selectClip('clip-v1');
    s.scrubTo(1000000);
    final before = s.clips.firstWhere((c) => c.id == 'clip-v1').durationUs;
    s.handleShortcut(DesktopShortcutId.trimInToHead);
    expect(s.clips.firstWhere((c) => c.id == 'clip-v1').durationUs, lessThan(before));
  });
  test('L0596 SC.trimOutToHead session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.selectClip('clip-v1');
    s.scrubTo(2000000);
    final before = s.clips.firstWhere((c) => c.id == 'clip-v1').durationUs;
    s.handleShortcut(DesktopShortcutId.trimOutToHead);
    expect(s.clips.firstWhere((c) => c.id == 'clip-v1').durationUs, lessThan(before));
  });
  test('L0596 SC.splitAll session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.scrubTo(2000000);
    final n = s.clips.length;
    s.handleShortcut(DesktopShortcutId.splitAll);
    expect(s.clips.length, greaterThanOrEqualTo(n));
  });
  test('L0596 SC.selectAll session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.clearSelection();
    s.handleShortcut(DesktopShortcutId.selectAll);
    expect(s.selected.length, s.clips.length);
  });
  test('L0596 SC.escape session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.selectAll();
    s.handleShortcut(DesktopShortcutId.escape);
    expect(s.selected, isEmpty);
  });
  test('L0596 SC.save session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    final before = s.saveCount;
    s.handleShortcut(DesktopShortcutId.save);
    expect(s.saveCount, before + 1);
  });
  test('L0596 SC.export session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    final before = s.exportCount;
    s.handleShortcut(DesktopShortcutId.export);
    expect(s.exportCount, before + 1);
  });
  test('L0596 SC.newDraft session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    // Shell-routed no-op on session; must not throw.
    s.handleShortcut(DesktopShortcutId.newDraft);
    expect(s.clips, isNotEmpty);
  });
  test('L0596 SC.zoomIn session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.zoomTimeline(1);
    final before = s.zoom;
    s.handleShortcut(DesktopShortcutId.zoomIn);
    expect(s.zoom, greaterThan(before));
  });
  test('L0596 SC.zoomOut session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.zoomTimeline(2);
    final before = s.zoom;
    s.handleShortcut(DesktopShortcutId.zoomOut);
    expect(s.zoom, lessThan(before));
  });
  test('L0596 SC.zoomFit session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    s.zoomTimeline(4);
    s.panTimeline(100);
    s.handleShortcut(DesktopShortcutId.zoomFit);
    expect(s.zoom, 1);
    expect(s.scrollOffset, 0);
  });
  test('L0596 SC.toggleCheatsheet session handler', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);

    final before = s.cheatsheetOpen;
    s.handleShortcut(DesktopShortcutId.toggleCheatsheet);
    expect(s.cheatsheetOpen, isNot(equals(before)));
  });
}
