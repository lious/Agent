import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0596 — distinct Linux media-role timeline paths (t421u/t422u).
MediaBinEntry _entry(String id, MediaBinType type, {String uri = 'x'}) {
  // sourceHash must be 64 hex chars (MEDIA_SOURCE_INVALID otherwise).
  final hex = (id.codeUnits.fold<int>(0, (a, b) => a + b).toRadixString(16) * 64)
      .substring(0, 64);
  return MediaBinEntry(
    source: MediaCacheSource(
      assetId: id,
      sourceHash: hex,
      uri: uri,
      durationUs: 2000000,
    ),
    name: '$id.bin',
    type: type,
  );
}

void main() {
  test('L0596 media role video put+insert on V1', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('role-v', MediaBinType.video));
    s.scrubTo(9000000);
    final n = s.clips.length;
    s.insertClip(assetId: 'role-v', label: 'vid', trackId: 'V1', durationUs: 1000000);
    expect(s.clips.length, greaterThan(n));
    expect(s.clips.any((c) => c.assetId == 'role-v'), isTrue);
  });

  test('L0596 media role audio put+insert on A1', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('role-a', MediaBinType.audio));
    s.scrubTo(9000000);
    final n = s.clips.length;
    s.insertClip(assetId: 'role-a', label: 'aud', trackId: 'A1', durationUs: 1000000);
    expect(s.clips.length, greaterThan(n));
    expect(s.clips.any((c) => c.assetId == 'role-a'), isTrue);
  });

  test('L0596 media role image put+insert on V1', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('role-i', MediaBinType.image));
    s.scrubTo(9000000);
    final n = s.clips.length;
    s.insertClip(assetId: 'role-i', label: 'img', trackId: 'V1', durationUs: 500000);
    expect(s.clips.length, greaterThan(n));
  });

  test('L0596 media role prefab put into bin', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('role-p', MediaBinType.prefab));
    expect(s.media.any((m) => m.type == MediaBinType.prefab), isTrue);
  });

  test('L0596 media overwrite video replaces interval', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('ow-v', MediaBinType.video));
    s.scrubTo(0);
    s.insertClip(assetId: 'ow-v', label: 'ow1', trackId: 'V1', durationUs: 1000000, overwrite: true);
    s.scrubTo(0);
    s.insertClip(assetId: 'ow-v', label: 'ow2', trackId: 'V1', durationUs: 1000000, overwrite: true);
    expect(s.clips.where((c) => c.label == 'ow2').isNotEmpty, isTrue);
  });

  test('L0596 media insert locked V refuses', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('lk-v', MediaBinType.video));
    s.setTrack('V1', locked: true);
    final n = s.clips.length;
    s.insertClip(assetId: 'lk-v', label: 'nope', trackId: 'V1', durationUs: 500000);
    expect(s.clips.length, n);
  });

  test('L0596 media insert locked A refuses', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('lk-a', MediaBinType.audio));
    s.setTrack('A1', locked: true);
    final n = s.clips.length;
    s.insertClip(assetId: 'lk-a', label: 'nope', trackId: 'A1', durationUs: 500000);
    expect(s.clips.length, n);
  });

  test('L0596 media refreshMediaStatus length mismatch no-op', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('rf', MediaBinType.video));
    final before = s.media.length;
    s.refreshMediaStatus(const []);
    expect(s.media.length, before);
  });

  test('L0596 railQuery filters media by name', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('star-roll', MediaBinType.video, uri: 'star-roll.mp4'));
    s.putMedia(_entry('moon-broll', MediaBinType.video, uri: 'moon-broll.mp4'));
    s.setRailQuery('star');
    expect(s.railMatchingMedia.every((m) => m.name.contains('star') || m.source.uri.contains('star') || m.id.contains('star')), isTrue);
  });

  test('L0596 railQuery empty returns no match rows (bin shows full list separately)', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.putMedia(_entry('all1', MediaBinType.video));
    s.setRailQuery('all1');
    expect(s.railMatchingMedia.isNotEmpty, isTrue);
    s.setRailQuery('');
    // Empty query clears match rows; MediaBinPanel renders unfiltered bin itself.
    expect(s.railMatchingMedia, isEmpty);
  });
}

