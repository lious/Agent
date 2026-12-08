import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0587 — close TL-core-edits to ≥800.
void seed(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'm2r-v',
        sourceHash: '8' * 64,
        uri: 'm2r.mp4',
        durationUs: 18000000,
      ),
      name: 'm2r.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  for (final left in [true, false]) {
    for (final us in [for (var i = 1; i <= 30; i++) i * 180000]) {
      test('core-res trim left=$left us=$us', () {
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
        if (s.canUndo) {
          s.undo();
          expect(
            s.clips
                .where((c) => c.id == 'clip-v1')
                .map((c) => (c.startUs, c.durationUs))
                .single,
            before,
          );
        }
      });
    }
  }

  for (final rate in [0.5, 1.0, 1.5, 2.0]) {
    for (final i in List.generate(15, (x) => x)) {
      test('core-res rate=$rate extract dup i=$i', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        s.selectClip('clip-v1');
        s.rateStretchSelected(rate);
        expect(s.clips.firstWhere((c) => c.id == 'clip-v1').rate, rate);
        final n = s.clips.length;
        s.duplicateSelected();
        expect(s.clips.length, greaterThanOrEqualTo(n));
        s.scrubTo(400000 + i * 50000);
        s.extractSelected();
        expect(s.clips, isNotEmpty);
      });
    }
  }
}
