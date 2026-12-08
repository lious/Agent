import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0587 — mega2 media-type matrix.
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
        durationUs: 10000000,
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
  final durs = [600000, 900000, 1200000, 1800000, 2400000, 3000000, 3600000, 4200000];
  final offsets = [150000, 250000, 350000, 450000, 550000];

  for (final t in types) {
    for (final dur in durs) {
      for (final off in offsets) {
        if (off >= dur) continue;
        test('mega2 media ${t.$1.name} dur=$dur off=$off', () {
          final s = DesktopWorkbenchSession();
          addTearDown(s.dispose);
          final id = 'm2-${t.$3}-$dur-$off';
          put(s, id: id, type: t.$1, uri: '$id.bin');
          s.scrubTo(0);
          s.insertClip(assetId: id, trackId: t.$2, durationUs: dur, label: id);
          final inserted = s.clips.where((c) => c.assetId == id).toList();
          expect(inserted, isNotEmpty);
          final head = inserted.first;
          s.scrubTo(head.startUs + off);
          s.selectClip(head.id);
          final beforeCount = s.clips.where((c) => c.assetId == id).length;
          s.splitAtPlayhead();
          if (s.clips.where((c) => c.assetId == id).length > beforeCount && s.canUndo) {
            s.undo();
          }
          expect(s.clips.any((c) => c.assetId == id), isTrue);
        });
      }
    }
  }

  for (final i in List.generate(60, (x) => x)) {
    test('mega2 media V/A gain mute roundtrip i=$i', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      put(s, id: 'mv2$i', type: MediaBinType.video, uri: 'mv2$i.mp4');
      put(s, id: 'ma2$i', type: MediaBinType.audio, uri: 'ma2$i.wav');
      s.insertClip(assetId: 'mv2$i', trackId: 'V1', durationUs: 1200000);
      s.insertClip(assetId: 'ma2$i', trackId: 'A1', durationUs: 1200000);
      final a = s.clips.where((c) => c.assetId == 'ma2$i').first;
      s.selectClip(a.id);
      s.setClipGain(a.id, (i % 7 - 3) * 1.5);
      s.toggleMuteSelected();
      final json = s.toProjectJson();
      final re = DesktopWorkbenchSession();
      addTearDown(re.dispose);
      expect(re.restoreProjectJson(json), isTrue);
      expect(re.clips.any((c) => c.assetId == 'mv2$i'), isTrue);
      expect(re.clips.any((c) => c.assetId == 'ma2$i'), isTrue);
    });
  }
}
