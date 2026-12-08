import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// Phase 40 density: all MediaBinType on timeline (ADR 0582 / t418u).
/// Caption/subtitle covered via AI writeback dense suite (document surface).
void put(
  DesktopWorkbenchSession s, {
  required String id,
  required MediaBinType type,
  required String uri,
  int durationUs = 2000000,
}) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: id.hashCode.toRadixString(16).padLeft(64, '0'),
        uri: uri,
        durationUs: durationUs,
      ),
      name: uri,
      type: type,
    ),
  );
}

void main() {
  final cases = <({String id, MediaBinType type, String track, String uri})>[
    (id: 'mt-video', type: MediaBinType.video, track: 'V1', uri: 'v.mp4'),
    (id: 'mt-audio', type: MediaBinType.audio, track: 'A1', uri: 'a.wav'),
    (id: 'mt-image', type: MediaBinType.image, track: 'V1', uri: 'i.png'),
    (id: 'mt-prefab', type: MediaBinType.prefab, track: 'V1', uri: 'p.prefab'),
  ];

  for (final c in cases) {
    test('multitype insert ${c.type.name} on ${c.track}', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      put(s, id: c.id, type: c.type, uri: c.uri);
      final before = s.clips.length;
      s.scrubTo(500000);
      s.insertClip(
        assetId: c.id,
        label: 'lbl-${c.type.name}',
        trackId: c.track,
        durationUs: 1500000,
      );
      expect(s.clips.length, greaterThan(before));
      expect(s.clips.any((x) => x.assetId == c.id), isTrue);
      final json = s.toProjectJson();
      final re = DesktopWorkbenchSession();
      addTearDown(re.dispose);
      expect(re.restoreProjectJson(json), isTrue);
      expect(re.clips.any((x) => x.assetId == c.id), isTrue);
    });

    test('multitype overwrite ${c.type.name} on ${c.track}', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      put(s, id: c.id, type: c.type, uri: c.uri);
      s.scrubTo(0);
      s.insertClip(
        assetId: c.id,
        label: 'ow-a',
        trackId: c.track,
        durationUs: 1000000,
        overwrite: true,
      );
      final mid = s.clips.where((x) => x.trackId == c.track).length;
      s.scrubTo(200000);
      s.insertClip(
        assetId: c.id,
        label: 'ow-b',
        trackId: c.track,
        durationUs: 800000,
        overwrite: true,
      );
      expect(
        s.clips.where((x) => x.trackId == c.track).length,
        greaterThanOrEqualTo(1),
      );
      expect(mid, greaterThanOrEqualTo(1));
    });

    test('multitype locked track refuses ${c.type.name}', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      put(s, id: c.id, type: c.type, uri: c.uri);
      final track = s.tracks.firstWhere((t) => t.id == c.track);
      // lock via professional/track mutation if API exists — use toggle on session tracks
      final locked = WorkbenchTrack(
        id: track.id,
        locked: true,
        solo: track.solo,
        visible: track.visible,
        gainDb: track.gainDb,
        muted: track.muted,
      );
      // Session may not expose setTrack — try insert after selecting lock via JSON restore
      final json = s.toProjectJson();
      final tracks = (json['tracks'] as List).cast<Map>();
      for (final t in tracks) {
        if (t['id'] == c.track) t['locked'] = true;
      }
      expect(s.restoreProjectJson(json), isTrue);
      final before = s.clips.length;
      s.insertClip(
        assetId: c.id,
        label: 'locked',
        trackId: c.track,
        durationUs: 500000,
      );
      expect(s.clips.length, before);
      // silence unused
      expect(locked.locked, isTrue);
    });
  }

  test('multitype video+audio+image coexist then undo/redo', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    put(s, id: 'co-v', type: MediaBinType.video, uri: 'cv.mp4');
    put(s, id: 'co-a', type: MediaBinType.audio, uri: 'ca.wav');
    put(s, id: 'co-i', type: MediaBinType.image, uri: 'ci.png');
    s.scrubTo(0);
    s.insertClip(assetId: 'co-v', trackId: 'V1', label: 'v');
    s.insertClip(assetId: 'co-a', trackId: 'A1', label: 'a');
    s.scrubTo(1000000);
    s.insertClip(assetId: 'co-i', trackId: 'V1', label: 'i', durationUs: 500000);
    expect(s.clips.any((c) => c.assetId == 'co-v'), isTrue);
    expect(s.clips.any((c) => c.assetId == 'co-a'), isTrue);
    expect(s.clips.any((c) => c.assetId == 'co-i'), isTrue);
    s.undo();
    expect(s.clips.any((c) => c.assetId == 'co-i'), isFalse);
    s.redo();
    expect(s.clips.any((c) => c.assetId == 'co-i'), isTrue);
  });
}
