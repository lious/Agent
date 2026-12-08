import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0584 density — core timeline edits on DesktopWorkbenchSession.
void seed(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'core-v',
        sourceHash: 'f' * 64,
        uri: 'core.mp4',
        durationUs: 10000000,
      ),
      name: 'core.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  for (final overwrite in [false, true]) {
    for (final us in [0, 250000, 500000, 1000000, 2000000]) {
      test('core insert overwrite=$overwrite at=$us + undo', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        final before = s.clips.length;
        s.scrubTo(us);
        s.insertClip(
          assetId: 'core-v',
          label: 'ins',
          durationUs: 800000,
          overwrite: overwrite,
        );
        expect(s.clips.length, greaterThanOrEqualTo(before));
        expect(s.canUndo, isTrue);
        s.undo();
        expect(s.clips.length, before);
        s.redo();
        expect(s.clips.length, greaterThanOrEqualTo(before));
      });
    }
  }

  for (final i in List.generate(8, (x) => x)) {
    test('core splitAll + trim-to-head cycle #$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.scrubTo(1500000 + i * 5000);
      s.selectClip('clip-v1');
      final v1 = s.clips.where((c) => c.trackId == 'V1').length;
      s.handleShortcut(DesktopShortcutId.splitAll);
      expect(s.clips.where((c) => c.trackId == 'V1').length, greaterThan(v1));
      s.selectClip(s.clips.firstWhere((c) => c.trackId == 'V1').id);
      s.trimSelectionToPlayhead(left: i.isEven);
      s.undo();
      s.redo();
      assertInvariants(s);
    });
  }

  for (final i in List.generate(8, (x) => x)) {
    test('core duplicate+selectAll+escape #$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.selectClip('clip-v1');
      final before = s.clips.length;
      s.handleShortcut(DesktopShortcutId.duplicateSelection);
      expect(s.clips.length, greaterThan(before));
      s.handleShortcut(DesktopShortcutId.selectAll);
      expect(s.clips.where((c) => c.selected).length, s.clips.length);
      s.handleShortcut(DesktopShortcutId.escape);
      // escape may clear selection or leave — either is valid if no throw
      assertInvariants(s);
    });
  }

  for (final i in List.generate(6, (x) => x)) {
    test('core marker+snapping+marks roundtrip #$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.scrubTo(100000 * (i + 1));
      final snap = s.snapping;
      s.toggleSnapping();
      expect(s.snapping, isNot(equals(snap)));
      final m0 = s.markers.length;
      s.toggleMarker();
      expect(s.markers.length, isNot(equals(m0)));
      s.inPointUs = s.playheadUs;
      s.outPointUs = s.playheadUs + 200000;
      final json = s.toProjectJson();
      final re = DesktopWorkbenchSession();
      addTearDown(re.dispose);
      expect(re.restoreProjectJson(json), isTrue);
      expect(re.inPointUs, s.inPointUs);
      expect(re.outPointUs, s.outPointUs);
    });
  }

  for (final i in List.generate(6, (x) => x)) {
    test('core lift vs extract refuse empty selection #$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.clearSelection();
      final before = s.clips.length;
      s.deleteSelected();
      s.extractSelected();
      expect(s.clips.length, before);
      // Operate on demo clip-v1 which is always present.
      s.selectClip('clip-v1');
      final count = s.clips.length;
      if (i.isEven) {
        s.deleteSelected();
      } else {
        s.extractSelected();
      }
      expect(s.clips.length, lessThan(count));
      s.undo();
      expect(s.clips.length, count);
    });
  }
}

void assertInvariants(DesktopWorkbenchSession s) {
  expect(s.playheadUs, greaterThanOrEqualTo(0));
  final ids = <String>{};
  for (final c in s.clips) {
    expect(c.durationUs, greaterThan(0));
    expect(ids.add(c.id), isTrue);
  }
}
