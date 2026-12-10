import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _originalUri = 'file:///media/original/clip.mp4';
const _laterUri = 'file:///media/relinked/clip.mp4';
const _sourceHash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

MediaBinEntry _entry(String uri) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: 'clip-1',
    sourceHash: _sourceHash,
    uri: uri,
    durationUs: 1000000,
  ),
  name: 'clip',
  type: MediaBinType.video,
);

void main() {
  test(
    'queued export picture snapshot keeps the media-bin URI fixed at enqueue',
    () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.putMedia(_entry(_originalUri));
      session.insertClip(
        label: 'clip',
        assetId: 'clip-1',
        trackId: 'V1',
        durationUs: 1000000,
      );

      final id = session.professional.enqueue(ExportPreset.h264);
      final job = session.professional.queue.job(id)!;
      session.putMedia(_entry(_laterUri));
      expect(session.originalMediaBinUriByAssetId['clip-1'], _laterUri);

      final snapshot = session.professional.debugExportComposeSnapshot(job);
      expect(
        snapshot.mediaBinUriByAssetId?['clip-1'],
        _originalUri,
        reason: 'later media-bin relink must not change this queued export picture source',
      );
    },
  );
}
