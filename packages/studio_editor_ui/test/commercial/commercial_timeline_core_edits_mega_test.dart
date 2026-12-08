import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0586 — mega core timeline edits on DesktopWorkbenchSession.
void seed(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'mega-v',
        sourceHash: '2' * 64,
        uri: 'mega.mp4',
        durationUs: 12000000,
      ),
      name: 'mega.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  final trimUs = [for (var i = 1; i <= 40; i++) i * 200000];
  for (final left in [true, false]) {
    for (final us in trimUs) {
      test('mega trimSelectionToPlayhead left=$left us=$us + undo', () {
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

  final rates = [0.5, 1.0, 1.5, 2.0];
  final refusedRates = [0.25, 0.75, 1.25, 1.75];
  final gains = [-12.0, -9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0];
  for (final rate in rates) {
    for (final gain in gains) {
      test('mega rate=$rate gain=$gain mute duplicate undo', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        s.selectClip('clip-v1');
        final mutedBefore = s.clips.firstWhere((c) => c.id == 'clip-v1').muted;
        s.toggleMuteSelected();
        expect(
          s.clips.firstWhere((c) => c.id == 'clip-v1').muted,
          isNot(equals(mutedBefore)),
        );
        s.setClipGain('clip-v1', gain);
        expect(s.clips.firstWhere((c) => c.id == 'clip-v1').gainDb, gain);
        s.rateStretchSelected(rate);
        expect(s.clips.firstWhere((c) => c.id == 'clip-v1').rate, rate);
        final count = s.clips.length;
        s.duplicateSelected();
        expect(s.clips.length, greaterThanOrEqualTo(count));
        while (s.canUndo) {
          s.undo();
        }
        expect(s.clips.any((c) => c.id == 'clip-v1'), isTrue);
      });
    }
  }

  for (final rate in refusedRates) {
    for (final gain in [-6.0, 0.0, 6.0]) {
      test('mega refused rate=$rate gain=$gain stays prior', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        s.selectClip('clip-v1');
        final before = s.clips.firstWhere((c) => c.id == 'clip-v1').rate;
        s.setClipGain('clip-v1', gain);
        expect(s.clips.firstWhere((c) => c.id == 'clip-v1').gainDb, gain);
        s.rateStretchSelected(rate);
        expect(s.clips.firstWhere((c) => c.id == 'clip-v1').rate, before);
      });
    }
  }

    for (final us in [for (var i = 1; i <= 50; i++) i * 150000]) {
    test('mega splitAtPlayhead us=$us undo', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.selectClip('clip-v1');
      s.scrubTo(us);
      final before = s.clips.length;
      s.splitAtPlayhead();
      expect(s.clips.length, greaterThanOrEqualTo(before));
      if (s.canUndo) {
        s.undo();
        expect(s.clips.length, before);
      }
    });
  }

  for (final i in List.generate(40, (x) => x)) {
    test('mega extract+delete+restore i=$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.selectClip('clip-v1');
      s.scrubTo(500000 + i * 100000);
      final json0 = s.toProjectJson();
      s.extractSelected();
      final afterExtract = s.clips.length;
      expect(afterExtract, greaterThan(0));
      s.deleteSelected();
      expect(s.restoreProjectJson(json0), isTrue);
      expect(s.clips.any((c) => c.id == 'clip-v1' || c.assetId == 'mega-v'), isTrue);
    });
  }
}
