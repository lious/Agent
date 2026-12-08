import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0585 — residual core timeline edits (≥10) on DesktopWorkbenchSession.
void seed(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'res-v',
        sourceHash: '1' * 64,
        uri: 'res.mp4',
        durationUs: 8000000,
      ),
      name: 'res.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  for (final left in [true, false]) {
    for (final us in [800000, 1600000, 2400000]) {
      test('residual trimSelectionToPlayhead left=$left us=$us + undo', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        s.scrubTo(us);
        s.selectClip('clip-v1');
        final before = s.clips
            .where((c) => c.id == 'clip-v1')
            .map((c) => (c.startUs, c.durationUs))
            .single;
        s.trimSelectionToPlayhead(left: left);
        final after = s.clips
            .where((c) => c.id == 'clip-v1')
            .map((c) => (c.startUs, c.durationUs))
            .toList();
        // Either trimmed or refused if playhead is outside — must stay valid.
        if (after.isNotEmpty) {
          expect(after.single.$2, greaterThan(0));
        }
        if (s.canUndo) {
          s.undo();
          final restored = s.clips
              .where((c) => c.id == 'clip-v1')
              .map((c) => (c.startUs, c.durationUs))
              .single;
          expect(restored, before);
        }
      });
    }
  }

  for (final i in List.generate(4, (x) => x)) {
    test('residual mute + gain + duplicate undo #$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.selectClip('clip-v1');
      final mutedBefore =
          s.clips.firstWhere((c) => c.id == 'clip-v1').muted;
      s.toggleMuteSelected();
      expect(
        s.clips.firstWhere((c) => c.id == 'clip-v1').muted,
        isNot(equals(mutedBefore)),
      );
      final gain = [-6.0, -3.0, 0.0, 3.0][i];
      s.setClipGain('clip-v1', gain);
      expect(s.clips.firstWhere((c) => c.id == 'clip-v1').gainDb, gain);
      final count = s.clips.length;
      s.duplicateSelected();
      expect(s.clips.length, greaterThan(count));
      s.undo();
      expect(s.clips.length, count);
    });
  }

  for (final rate in [0.5, 1.5, 2.0]) {
    test('residual rateStretch $rate + undo', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.selectClip('clip-v1');
      final before = s.clips.firstWhere((c) => c.id == 'clip-v1').rate;
      s.rateStretchSelected(rate);
      expect(s.clips.firstWhere((c) => c.id == 'clip-v1').rate, rate);
      if (rate != before) {
        s.undo();
        expect(s.clips.firstWhere((c) => c.id == 'clip-v1').rate, before);
      }
    });
  }
}
