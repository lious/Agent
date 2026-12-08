import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0587 — mega2 combo stress.
void seed(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'c2-v',
        sourceHash: '6' * 64,
        uri: 'c2.mp4',
        durationUs: 20000000,
      ),
      name: 'c2.mp4',
      type: MediaBinType.video,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'c2-a',
        sourceHash: '7' * 64,
        uri: 'c2.wav',
        durationUs: 20000000,
      ),
      name: 'c2.wav',
      type: MediaBinType.audio,
    ),
  );
}

void main() {
  for (final steps in [10, 20, 30, 40, 50]) {
    for (final seedN in List.generate(50, (x) => x)) {
      test('combo-mega2 steps=$steps seed=$seedN', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        s.insertClip(assetId: 'c2-a', trackId: 'A1', durationUs: 5000000);
        var ops = 0;
        for (var i = 0; i < steps; i++) {
          final us = ((seedN * 41 + i * 89) % 60) * 150000 + 50000;
          s.scrubTo(us);
          switch ((seedN + i) % 8) {
            case 0:
              s.selectClip('clip-v1');
              s.splitAtPlayhead();
              ops++;
            case 1:
              if (s.clips.isNotEmpty) {
                s.selectClip(s.clips.first.id);
                s.toggleMuteSelected();
                ops++;
              }
            case 2:
              if (s.clips.isNotEmpty) {
                s.selectClip(s.clips.first.id);
                s.duplicateSelected();
                ops++;
              }
            case 3:
              s.toggleSnapping();
              ops++;
            case 4:
              if (s.clips.isNotEmpty) {
                s.selectClip(s.clips.first.id);
                s.setClipGain(s.clips.first.id, (i % 6 - 3) * 1.0);
                ops++;
              }
            case 5:
              if (s.canUndo) {
                s.undo();
                ops++;
              }
            case 6:
              if (s.canRedo) {
                s.redo();
                ops++;
              }
            case 7:
              s.rateStretchSelected([0.5, 1.0, 1.5, 2.0][i % 4]);
              ops++;
          }
          for (final c in s.clips) {
            expect(c.durationUs, greaterThan(0));
          }
        }
        expect(ops, greaterThan(0));
        final json = s.toProjectJson();
        final re = DesktopWorkbenchSession();
        addTearDown(re.dispose);
        expect(re.restoreProjectJson(json), isTrue);
        expect(re.clips, isNotEmpty);
      });
    }
  }
}
