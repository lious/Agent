import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0595 — first **mutually distinct** commercial slice (t421u / t422u).
///
/// Each test exercises a qualitatively different refuse reason or chrome state
/// machine branch. No frame/id/enum mega grids. Counts toward **Linux** distinct
/// inventory only (per-platform floor); does not fill Web/Android floors.
/// Does NOT mark I-010 / I-023 / 真机 / store / paid / XD / OS cold / Web 60s.
void main() {
  test('distinct slip refuses empty selection', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.clearSelection();
    expect(s.selected, isEmpty);
    s.slipSelected(sourceDeltaUs: 100000);
    expect(s.editMessage, contains('滑移拒绝'));
    expect(s.canUndo, isFalse);
  });

  test('distinct slide refuses multi-select', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    s.selectClip('clip-v2', additive: true);
    expect(s.selected.length, greaterThanOrEqualTo(2));
    final before = s.clips.map((c) => (c.id, c.startUs, c.durationUs)).toList();
    s.slideSelected(timelineDeltaUs: 100000);
    expect(s.editMessage, contains('单选'));
    expect(
      s.clips.map((c) => (c.id, c.startUs, c.durationUs)).toList(),
      before,
    );
    expect(s.canUndo, isFalse);
  });

  test('distinct slide refuses when right neighbor too short', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectAll();
    s.deleteSelected();
    s.scrubTo(0);
    s.insertClip(label: 'L', trackId: 'V1', durationUs: 2000000);
    s.scrubTo(2000000);
    s.insertClip(label: 'M', trackId: 'V1', durationUs: 1000000);
    s.scrubTo(3000000);
    s.insertClip(label: 'R', trackId: 'V1', durationUs: 50000); // too short for +100ms
    final mid = s.clips.firstWhere((c) => c.label == 'M');
    final right = s.clips.firstWhere((c) => c.label == 'R');
    s.selectClip(mid.id);
    final midBefore = mid.startUs;
    final rightDur = right.durationUs;
    s.slideSelected(timelineDeltaUs: 100000);
    expect(s.editMessage, contains('右侧'));
    expect(s.clips.firstWhere((c) => c.id == mid.id).startUs, midBefore);
    expect(s.clips.firstWhere((c) => c.label == 'R').durationUs, rightDur);
  });

  test('distinct slide refuses when left neighbor too short', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectAll();
    s.deleteSelected();
    s.scrubTo(0);
    s.insertClip(label: 'L', trackId: 'V1', durationUs: 50000); // too short for -100ms
    s.scrubTo(50000);
    s.insertClip(label: 'M', trackId: 'V1', durationUs: 1000000);
    s.scrubTo(1050000);
    s.insertClip(label: 'R', trackId: 'V1', durationUs: 2000000);
    final mid = s.clips.firstWhere((c) => c.label == 'M');
    final left = s.clips.firstWhere((c) => c.label == 'L');
    s.selectClip(mid.id);
    final midBefore = mid.startUs;
    final leftDur = left.durationUs;
    s.slideSelected(timelineDeltaUs: -100000);
    expect(s.editMessage, contains('左侧'));
    expect(s.clips.firstWhere((c) => c.id == mid.id).startUs, midBefore);
    expect(s.clips.firstWhere((c) => c.label == 'L').durationUs, leftDur);
  });

  test('distinct locked track delete sets refuse message', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTrack('V1', locked: true);
    s.selectClip('clip-v1');
    final n = s.clips.length;
    s.deleteSelected();
    expect(s.editMessage, contains('轨道已锁定'));
    expect(s.clips.length, n);
  });

  test('distinct rateStretch invalid rate no-ops', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    final before = s.clips.firstWhere((c) => c.id == 'clip-v1').rate;
    s.rateStretchSelected(0.25);
    expect(s.clips.firstWhere((c) => c.id == 'clip-v1').rate, before);
    expect(s.canUndo, isFalse);
  });

  test('distinct additive select keeps prior clip', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    s.selectClip('clip-v2', additive: true);
    final ids = s.selected.map((c) => c.id).toSet();
    expect(ids.contains('clip-v1'), isTrue);
    expect(ids.contains('clip-v2'), isTrue);
  });

  test('distinct editClip locked refuse', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTrack('V1', locked: true);
    final ok = s.editClip('clip-v1', startUs: 100000);
    expect(ok, isFalse);
    expect(s.editMessage, contains('轨道已锁定'));
  });

  test('distinct editClip overlap refuse', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    // clip-v1 then clip-v2 on V1 with gap in demo — move v2 into v1.
    final v1 = s.clips.firstWhere((c) => c.id == 'clip-v1');
    final ok = s.editClip('clip-v2', startUs: v1.startUs + 1000);
    expect(ok, isFalse);
    expect(s.editMessage, contains('重叠'));
  });

  test('distinct addTrack V/A/C/FX and invalid refuse', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final before = s.tracks.length;
    s.addTrack('V');
    expect(s.tracks.any((t) => t.id.startsWith('V') && t.id != 'V1'), isTrue);
    s.addTrack('A');
    s.addTrack('C');
    s.addTrack('FX');
    expect(s.tracks.length, greaterThanOrEqualTo(before + 4));
    final n = s.tracks.length;
    s.addTrack('Z');
    expect(s.tracks.length, n);
  });

  test('distinct escape clears cheatsheet when open', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.handleShortcut(DesktopShortcutId.toggleCheatsheet);
    expect(s.cheatsheetOpen, isTrue);
    s.handleShortcut(DesktopShortcutId.escape);
    expect(s.cheatsheetOpen, isFalse);
  });

  test('distinct escape closes settings when open', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.openSettings();
    expect(s.settingsOpen, isTrue);
    s.handleShortcut(DesktopShortcutId.escape);
    expect(s.settingsOpen, isFalse);
  });

  test('distinct character pose invalid view/expression no-ops', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.applyPrefab(
      assetId: 'pose-asset',
      label: 'pose',
      type: 'character',
      clipId: 'clip-v1',
    );
    final id = s.appliedPrefabs.single.id;
    final view = s.appliedPrefabs.single.view;
    final expr = s.appliedPrefabs.single.expression;
    final undoBefore = s.canUndo;
    s.setCharacterPose(id, view: 'diagonal');
    expect(s.appliedPrefabs.single.view, view);
    s.setCharacterPose(id, expression: 'angry');
    expect(s.appliedPrefabs.single.expression, expr);
    expect(s.canUndo, undoBefore); // invalid pose must not push undo
  });

  test('distinct putMedia + relink updates uri without mega grid', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    const hash = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    s.putMedia(
      MediaBinEntry(
        source: MediaCacheSource(
          assetId: 'p40-distinct-relink',
          sourceHash: hash,
          uri: 'old://clip.mp4',
          durationUs: 3000000,
        ),
        name: 'old.mp4',
        type: MediaBinType.video,
        offline: true,
      ),
    );
    expect(s.media.single.source.uri, 'old://clip.mp4');
    s.relinkMedia(
      'p40-distinct-relink',
      MediaBinEntry(
        source: MediaCacheSource(
          assetId: 'p40-distinct-relink',
          sourceHash: hash, // identity must match OfflineRelinkService
          uri: 'new://clip.mp4',
          durationUs: 3000000,
        ),
        name: 'new.mp4',
        type: MediaBinType.video,
      ),
    );
    expect(s.media.single.source.uri, 'new://clip.mp4');
    expect(s.media.single.offline, isFalse);
  });
}
