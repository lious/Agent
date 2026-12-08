import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// Phase 40 density: parameterized core timeline ops (ADR 0582 / t418u).
void seed(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'ops-v',
        sourceHash: 'c' * 64,
        uri: 'ops.mp4',
        durationUs: 6000000,
      ),
      name: 'ops.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  for (final us in [0, 100000, 500000, 1000000, 2000000]) {
    test('ops scrubTo $us then mark in/out', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.scrubTo(us);
      expect(s.playheadUs, us);
      s.handleShortcut(DesktopShortcutId.markIn);
      expect(s.inPointUs, us);
      s.scrubTo(us + 200000);
      s.handleShortcut(DesktopShortcutId.markOut);
      expect(s.outPointUs, us + 200000);
    });
  }

  for (final overwrite in [false, true]) {
    for (final dur in [500000, 1000000, 2000000]) {
      test('ops insert overwrite=$overwrite dur=$dur', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        final before = s.clips.length;
        s.scrubTo(250000);
        s.insertClip(
          assetId: 'ops-v',
          label: 'x',
          durationUs: dur,
          overwrite: overwrite,
        );
        expect(s.clips.length, greaterThanOrEqualTo(before));
        expect(s.canUndo, isTrue);
        s.undo();
        expect(s.clips.length, before);
      });
    }
  }

  for (final rate in [0.5, 1.0, 1.5, 2.0]) {
    test('ops rateStretch $rate then undo', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.selectClip('clip-v1');
      final before = s.clips.firstWhere((c) => c.id == 'clip-v1').rate;
      s.rateStretchSelected(rate);
      final after = s.clips.firstWhere((c) => c.id == 'clip-v1');
      if (rate == before) {
        // may no-op but must stay valid
        expect(after.rate, greaterThan(0));
      } else {
        expect(after.rate, rate);
        s.undo();
        expect(
          s.clips.firstWhere((c) => c.id == 'clip-v1').rate,
          before,
        );
      }
    });
  }

  for (final gain in [-12.0, -6.0, 0.0, 3.0, 6.0]) {
    test('ops setClipGain $gain', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.setClipGain('clip-v1', gain);
      expect(s.clips.firstWhere((c) => c.id == 'clip-v1').gainDb, gain);
    });
  }

  for (final i in List.generate(10, (x) => x)) {
    test('ops split/undo/redo cycle #$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.scrubTo(1500000 + i * 1000);
      final v1 = s.clips.where((c) => c.trackId == 'V1').length;
      s.selectClip('clip-v1');
      s.splitAtPlayhead();
      expect(s.clips.where((c) => c.trackId == 'V1').length, greaterThan(v1));
      s.undo();
      expect(s.clips.where((c) => c.trackId == 'V1').length, v1);
      s.redo();
      expect(s.clips.where((c) => c.trackId == 'V1').length, greaterThan(v1));
    });
  }

  for (final i in List.generate(8, (x) => x)) {
    test('ops toggle marker/snapping #$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final markersBefore = s.markers.length;
      final snap = s.snapping;
      s.scrubTo(100000 * (i + 1));
      s.toggleMarker();
      expect(s.markers.length, isNot(equals(markersBefore)));
      s.toggleSnapping();
      expect(s.snapping, isNot(equals(snap)));
    });
  }
}
