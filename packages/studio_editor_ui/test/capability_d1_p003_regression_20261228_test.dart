import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

MediaBinEntry entry(String id, String hash, {int durationUs = 8000000}) =>
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: hash,
        uri: '/media/$id.mov',
        durationUs: durationUs,
      ),
      name: '$id.mov',
      type: MediaBinType.video,
    );

void main() {
  test('P-003 replace keeps media-bin id and clip structure', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final original = entry('bin-1', 'a' * 64);
    session.putMedia(original);
    session.insertClip(
      assetId: 'bin-1',
      label: 'A-roll',
      durationUs: 2000000,
      trackId: 'V1',
    );
    final before = [
      for (final clip in session.clips)
        (clip.id, clip.trackId, clip.startUs, clip.durationUs, clip.assetId, clip.sourceInUs),
    ];
    session.replaceMedia('bin-1', entry('other', 'b' * 64, durationUs: 9000000));
    final replaced = session.media.singleWhere((e) => e.id == 'bin-1');
    expect(replaced.id, 'bin-1');
    expect(replaced.source.assetId, 'bin-1');
    expect(replaced.source.sourceHash, 'b' * 64);
    final after = [
      for (final clip in session.clips)
        (clip.id, clip.trackId, clip.startUs, clip.durationUs, clip.assetId, clip.sourceInUs),
    ];
    expect(after, before);
  });

  test('P-003 export uses the master path even when a proxy path exists', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.highResProxyPath = '/proxy/half.mkv';
    expect(
      session.exportMasterPath(masterUri: '/master/source.mov'),
      '/master/source.mov',
    );
  });
}
