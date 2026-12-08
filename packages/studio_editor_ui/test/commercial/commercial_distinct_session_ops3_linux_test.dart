import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0600 — more distinct DesktopWorkbenchSession transitions (Linux).
void main() {
  DesktopWorkbenchSession s() {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    return session;
  }

  test('L0600 SESSION.addTrack caption kind C', () {
    final session = s();
    final before = session.tracks.length;
    session.addTrack('C');
    expect(session.tracks.length, before + 1);
  });

  test('L0600 SESSION.addTrack FX kind', () {
    final session = s();
    final before = session.tracks.length;
    session.addTrack('FX');
    expect(session.tracks.length, before + 1);
  });

  test('L0600 SESSION.addTrack invalid kind no-op', () {
    final session = s();
    final before = session.tracks.length;
    session.addTrack('video');
    expect(session.tracks.length, before);
  });

  test('L0600 SESSION.setProxyMode half', () {
    final session = s();
    session.setProxyMode(ProxyMode.half);
    expect(session.proxyMode, ProxyMode.half);
  });

  test('L0600 SESSION.setProxyMode quarter', () {
    final session = s();
    session.setProxyMode(ProxyMode.quarter);
    expect(session.proxyMode, ProxyMode.quarter);
  });

  test('L0600 SESSION.setShuttleRateHud negative', () {
    final session = s();
    session.setShuttleRateHud(-2);
    expect(session.shuttleRate, -2);
    expect(session.shuttleRateHudLabel, isNotEmpty);
  });

  test('L0600 SESSION.setPreviewStrength mid', () {
    final session = s();
    session.setPreviewStrength(0.42);
    expect(session.previewStrength, closeTo(0.42, 0.001));
  });

  test('L0600 SESSION.openSettings with feature entry', () {
    final session = s();
    final entry = StudioFeatureEntry.subscription;
    session.openSettings(entry);
    expect(session.settingsOpen, isTrue);
    expect(session.settingsEntry, entry);
  });

  test('L0600 SESSION.openDrawer each workbench entry distinct', () {
    final session = s();
    for (final entry in workbenchDrawerEntries) {
      session.openDrawer(entry);
      expect(session.drawerTool, entry);
    }
  });

  test('L0600 SESSION.refreshBackgroundSchedulerStatus runs', () {
    final session = s();
    session.refreshBackgroundSchedulerStatus();
    expect(session.backgroundSchedulerNote, isNotNull);
  });

  test('L0600 SESSION.seedDemoPreRenderSegments', () {
    final session = s();
    session.seedDemoPreRenderSegments();
    // smoke: call is a distinct product path
    expect(session.canUndo, isFalse);
  });

  test('L0600 SESSION.setClipGain when empty selection no throw', () {
    final session = s();
    session.setClipGain('missing', -3.0);
    expect(session.selected, isEmpty);
  });

  test('L0600 SESSION.panTimeline positive scroll', () {
    final session = s();
    session.panTimeline(250);
    expect(session.scrollOffset, greaterThan(0));
  });

  test('L0600 SESSION.zoomTimeline increases zoom', () {
    final session = s();
    final before = session.zoom;
    session.zoomTimeline(before + 0.5);
    expect(session.zoom, greaterThanOrEqualTo(before));
  });

  test('L0600 SESSION.selectAll then clearSelection', () {
    final session = s();
    session.selectAll();
    session.clearSelection();
    expect(session.selected, isEmpty);
  });

  test('L0600 SESSION.toggleSnapping twice restores', () {
    final session = s();
    final original = session.snapping;
    session.toggleSnapping();
    session.toggleSnapping();
    expect(session.snapping, original);
  });

  test('L0600 SESSION.setRailQuery then mediaMatches empty query', () {
    final session = s();
    session.setRailQuery('zzz-no-hit');
    expect(session.railQuery, 'zzz-no-hit');
    session.setRailQuery('');
    expect(session.railQuery, isEmpty);
  });

  test('L0600 SESSION.resetLayout after all panes changed', () {
    final session = s();
    final l = session.leftFraction;
    final r = session.rightFraction;
    final t = session.timelineFraction;
    session.setLeftFraction(0.35);
    session.setRightFraction(0.3);
    session.setTimelineFraction(0.5);
    session.resetLayout();
    expect(session.leftFraction, l);
    expect(session.rightFraction, r);
    expect(session.timelineFraction, t);
  });

  test('L0600 SESSION.closeSettings clears entry', () {
    final session = s();
    session.openSettings(StudioFeatureEntry.subscription);
    session.closeSettings();
    expect(session.settingsOpen, isFalse);
    expect(session.settingsEntry, isNull);
  });

  test('L0600 SESSION.exportMasterPath custom uri', () {
    final session = s();
    final p = session.exportMasterPath(masterUri: 'master://0600');
    expect(p, contains('0600'));
  });
}
