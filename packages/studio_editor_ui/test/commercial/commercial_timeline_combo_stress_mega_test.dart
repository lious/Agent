import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0586 — mega combo stress: hundreds of op-variant sequences.
void seed(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'combo-v',
        sourceHash: '3' * 64,
        uri: 'combo.mp4',
        durationUs: 16000000,
      ),
      name: 'combo.mp4',
      type: MediaBinType.video,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'combo-a',
        sourceHash: '4' * 64,
        uri: 'combo.wav',
        durationUs: 16000000,
      ),
      name: 'combo.wav',
      type: MediaBinType.audio,
    ),
  );
}

void main() {
  for (final steps in [8, 16, 24, 32]) {
    for (final seedN in List.generate(40, (x) => x)) {
      test('combo-mega steps=$steps seed=$seedN invariants', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        s.insertClip(assetId: 'combo-a', trackId: 'A1', durationUs: 4000000);
        var ops = 0;
        for (var i = 0; i < steps; i++) {
          final us = ((seedN * 37 + i * 97) % 50) * 200000 + 100000;
          s.scrubTo(us);
          switch ((seedN + i) % 7) {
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
                s.setClipGain(s.clips.first.id, (i % 5 - 2) * 1.0);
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
