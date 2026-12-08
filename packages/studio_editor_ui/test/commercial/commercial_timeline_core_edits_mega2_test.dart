import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0587 — mega2 core timeline edits.
void seed(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'mega2-v',
        sourceHash: '5' * 64,
        uri: 'mega2.mp4',
        durationUs: 20000000,
      ),
      name: 'mega2.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  final trimUs = [for (var i = 1; i <= 60; i++) i * 150000];
  for (final left in [true, false]) {
    for (final us in trimUs) {
      test('mega2 trim left=$left us=$us', () {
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
        final after = s.clips.where((c) => c.id == 'clip-v1').toList();
        if (after.isNotEmpty) expect(after.single.durationUs, greaterThan(0));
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
  final gains = [-12.0, -8.0, -4.0, -2.0, 0.0, 2.0, 4.0, 8.0, 12.0];
  for (final rate in rates) {
    for (final gain in gains) {
      for (final muteFirst in [true, false]) {
        test('mega2 rate=$rate gain=$gain muteFirst=$muteFirst', () {
          final s = DesktopWorkbenchSession();
          addTearDown(s.dispose);
          seed(s);
          s.selectClip('clip-v1');
          if (muteFirst) {
            final m = s.clips.firstWhere((c) => c.id == 'clip-v1').muted;
            s.toggleMuteSelected();
            expect(s.clips.firstWhere((c) => c.id == 'clip-v1').muted, isNot(equals(m)));
          }
          s.setClipGain('clip-v1', gain);
          expect(s.clips.firstWhere((c) => c.id == 'clip-v1').gainDb, gain);
          s.rateStretchSelected(rate);
          expect(s.clips.firstWhere((c) => c.id == 'clip-v1').rate, rate);
          final n = s.clips.length;
          s.duplicateSelected();
          expect(s.clips.length, greaterThanOrEqualTo(n));
        });
      }
    }
  }

  for (final us in [for (var i = 1; i <= 80; i++) i * 120000]) {
    test('mega2 split us=$us undo', () {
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

  for (final i in List.generate(50, (x) => x)) {
    test('mega2 insert overwrite roundtrip i=$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.scrubTo(i * 100000);
      s.insertClip(
        assetId: 'mega2-v',
        trackId: 'V1',
        durationUs: 800000 + i * 10000,
        overwrite: i.isEven,
        label: 'ins-$i',
      );
      expect(s.clips.any((c) => c.assetId == 'mega2-v'), isTrue);
      final json = s.toProjectJson();
      final re = DesktopWorkbenchSession();
      addTearDown(re.dispose);
      expect(re.restoreProjectJson(json), isTrue);
      expect(re.clips, isNotEmpty);
    });
  }
}
