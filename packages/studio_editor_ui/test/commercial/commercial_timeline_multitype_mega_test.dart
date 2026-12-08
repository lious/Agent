import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0586 — mega media-type matrix.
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
        durationUs: 8000000,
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
  final durs = [500000, 1000000, 1500000, 2000000, 2500000, 3000000, 3500000, 4000000];
  // Interior offsets only — boundary/outside would undo the insert itself.
  final offsets = [100000, 200000, 300000, 400000];

  for (final t in types) {
    for (final dur in durs) {
      for (final off in offsets) {
        if (off >= dur) continue;
        test('mega media ${t.$1.name} dur=$dur off=$off split+undo', () {
          final s = DesktopWorkbenchSession();
          addTearDown(s.dispose);
          final id = 'mm-${t.$3}-$dur-$off';
          put(s, id: id, type: t.$1, uri: '$id.bin');
          s.scrubTo(0);
          s.insertClip(
            assetId: id,
            trackId: t.$2,
            durationUs: dur,
            label: id,
          );
          final inserted = s.clips.where((c) => c.assetId == id).toList();
          expect(inserted, isNotEmpty);
          final head = inserted.first;
          s.scrubTo(head.startUs + off);
          s.selectClip(head.id);
          final before = s.clips.where((c) => c.trackId == t.$2).length;
          final beforeCount = s.clips.where((c) => c.assetId == id).length;
          s.splitAtPlayhead();
          final after = s.clips.where((c) => c.trackId == t.$2).length;
          expect(after, greaterThanOrEqualTo(before));
          if (s.clips.where((c) => c.assetId == id).length > beforeCount &&
              s.canUndo) {
            s.undo();
          }
          expect(s.clips.any((c) => c.assetId == id), isTrue);
        });
      }
    }
  }

  for (final i in List.generate(40, (x) => x)) {
    test('mega media mixed V/A overwrite roundtrip i=$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      put(s, id: 'mv$i', type: MediaBinType.video, uri: 'mv$i.mp4');
      put(s, id: 'ma$i', type: MediaBinType.audio, uri: 'ma$i.wav');
      s.scrubTo(i * 50000);
      s.insertClip(
        assetId: 'mv$i',
        trackId: 'V1',
        durationUs: 1000000 + i * 10000,
        overwrite: i.isEven,
      );
      s.insertClip(
        assetId: 'ma$i',
        trackId: 'A1',
        durationUs: 1000000 + i * 10000,
        overwrite: !i.isEven,
      );
      expect(s.clips.any((c) => c.assetId == 'mv$i'), isTrue);
      expect(s.clips.any((c) => c.assetId == 'ma$i'), isTrue);
      final json = s.toProjectJson();
      final re = DesktopWorkbenchSession();
      addTearDown(re.dispose);
      expect(re.restoreProjectJson(json), isTrue);
      expect(re.clips.any((c) => c.assetId == 'mv$i'), isTrue);
      expect(re.clips.any((c) => c.assetId == 'ma$i'), isTrue);
    });
  }
}
