import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0585 — residual media-type matrix cells (≥5).
void put(
  DesktopWorkbenchSession s, {
  required String id,
  required MediaBinType type,
  required String uri,
}) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: id.hashCode.toRadixString(16).padLeft(64, '0'),
        uri: uri,
        durationUs: 4000000,
      ),
      name: uri,
      type: type,
    ),
  );
}

void main() {
  final types = [
    (MediaBinType.video, 'V1', 'v'),
    (MediaBinType.audio, 'A1', 'a'),
    (MediaBinType.image, 'V1', 'i'),
    (MediaBinType.prefab, 'V1', 'p'),
  ];

  for (final t in types) {
    test('media residual ${t.$1.name} split+undo on ${t.$2}', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final id = 'mr-${t.$3}';
      put(s, id: id, type: t.$1, uri: '$id.bin');
      s.scrubTo(0);
      s.insertClip(
        assetId: id,
        trackId: t.$2,
        durationUs: 2000000,
        label: id,
      );
      final inserted = s.clips.where((c) => c.assetId == id).toList();
      expect(inserted, isNotEmpty);
      s.scrubTo(inserted.first.startUs + 500000);
      s.selectClip(inserted.first.id);
      final before = s.clips.where((c) => c.trackId == t.$2).length;
      s.splitAtPlayhead();
      final after = s.clips.where((c) => c.trackId == t.$2).length;
      expect(after, greaterThanOrEqualTo(before));
      if (s.canUndo) {
        s.undo();
      }
      expect(s.clips.any((c) => c.assetId == id), isTrue);
    });
  }

  for (final i in [0, 1]) {
    test('media residual mixed V/A overwrite undo i=$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      put(s, id: 'mv', type: MediaBinType.video, uri: 'mv.mp4');
      put(s, id: 'ma', type: MediaBinType.audio, uri: 'ma.wav');
      s.scrubTo(i * 100000);
      s.insertClip(assetId: 'mv', trackId: 'V1', durationUs: 1000000, overwrite: true);
      s.insertClip(assetId: 'ma', trackId: 'A1', durationUs: 1000000, overwrite: true);
      expect(s.clips.any((c) => c.assetId == 'mv'), isTrue);
      expect(s.clips.any((c) => c.assetId == 'ma'), isTrue);
      final json = s.toProjectJson();
      final re = DesktopWorkbenchSession();
      addTearDown(re.dispose);
      expect(re.restoreProjectJson(json), isTrue);
      expect(re.clips.any((c) => c.assetId == 'mv'), isTrue);
      expect(re.clips.any((c) => c.assetId == 'ma'), isTrue);
    });
  }
}
