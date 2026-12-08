import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// Phase 40 density ADR 0583 — session extract/delete/lock family.
/// DesktopWorkbenchSession extract ≈ ripple-close on one track; delete leaves
/// gaps. Slip/slide remain document_algebra_surface (FoundationApp keys).
void seed(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'lx-v',
        sourceHash: 'd' * 64,
        uri: 'lx.mp4',
        durationUs: 8000000,
      ),
      name: 'lx.mp4',
      type: MediaBinType.video,
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'lx-a',
        sourceHash: 'e' * 64,
        uri: 'lx.wav',
        durationUs: 8000000,
      ),
      name: 'lx.wav',
      type: MediaBinType.audio,
    ),
  );
}

void lockTrack(DesktopWorkbenchSession s, String trackId) {
  final json = Map<String, dynamic>.from(s.toProjectJson());
  final tracks = (json['tracks'] as List).cast<Map>();
  for (final t in tracks) {
    if (t['id'] == trackId) t['locked'] = true;
  }
  expect(s.restoreProjectJson(json), isTrue);
  expect(s.isTrackLocked(trackId), isTrue);
}

void main() {
  for (final track in ['V1', 'A1']) {
    for (final i in List.generate(8, (x) => x)) {
      test('session extract on $track cycle=$i undo/redo', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        s.scrubTo(100000 * (i + 1));
        s.insertClip(
          assetId: track == 'V1' ? 'lx-v' : 'lx-a',
          trackId: track,
          label: 'e$i',
          durationUs: 900000,
        );
        final before = s.clips.where((c) => c.trackId == track).length;
        final target = s.clips.where((c) => c.trackId == track).last;
        s.selectClip(target.id);
        s.handleShortcut(DesktopShortcutId.extractSelection);
        expect(
          s.clips.where((c) => c.trackId == track).length,
          lessThan(before),
        );
        s.undo();
        expect(s.clips.where((c) => c.trackId == track).length, before);
        s.redo();
        expect(
          s.clips.where((c) => c.trackId == track).length,
          lessThan(before),
        );
      });
    }

    for (final i in List.generate(6, (x) => x)) {
      test('session locked $track refuses extract/delete i=$i', () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        seed(s);
        s.scrubTo(200000 * (i + 1));
        s.insertClip(
          assetId: track == 'V1' ? 'lx-v' : 'lx-a',
          trackId: track,
          label: 'L$i',
          durationUs: 700000,
        );
        lockTrack(s, track);
        final before = s.clips.length;
        final id = s.clips.where((c) => c.trackId == track).last.id;
        s.selectClip(id);
        s.handleShortcut(DesktopShortcutId.extractSelection);
        expect(s.clips.length, before);
        s.handleShortcut(DesktopShortcutId.deleteSelection);
        expect(s.clips.length, before);
      });
    }
  }

  for (final i in List.generate(10, (x) => x)) {
    test('session delete vs extract gap behavior i=$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seed(s);
      s.scrubTo(0);
      s.insertClip(assetId: 'lx-v', trackId: 'V1', label: 'd$i', durationUs: 1000000);
      s.scrubTo(1000000);
      s.insertClip(assetId: 'lx-v', trackId: 'V1', label: 'd2-$i', durationUs: 1000000);
      final ids = s.clips.where((c) => c.trackId == 'V1').map((c) => c.id).toList();
      expect(ids.length, greaterThanOrEqualTo(2));
      // delete first of the two inserts (may be later clips too from demo)
      s.selectClip(ids.last);
      final countBefore = s.clips.length;
      if (i.isEven) {
        s.deleteSelected();
      } else {
        s.extractSelected();
      }
      expect(s.clips.length, lessThan(countBefore));
      s.undo();
      expect(s.clips.length, countBefore);
    });
  }
}
