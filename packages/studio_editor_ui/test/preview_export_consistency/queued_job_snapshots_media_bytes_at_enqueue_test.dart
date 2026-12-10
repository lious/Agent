import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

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

String _localPath(String uri) =>
    uri.startsWith('file://') ? Uri.parse(uri).toFilePath() : uri;

Map<String, String> jsonPinned(RenderJob job) {
  final raw = job.pinnedParameters[exportMediaBinUriPinKey];
  if (raw == null) return const {};
  return Map<String, String>.from(jsonDecode(raw) as Map);
}

void main() {
  late Directory root;
  setUp(() {
    root = Directory.systemTemp.createTempSync('export-media-snapshot-');
  });
  tearDown(() {
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });

  // Test-only copier with dart:io. Mirrors the demo-side copier: one unique
  // snapshot directory per copier call, original URI kept when copy fails.
  var calls = 0;
  Map<String, String> copier(Map<String, String> uriByAssetId) {
    final dir = Directory('${root.path}/export-media-snapshots/snap-${calls++}')
      ..createSync(recursive: true);
    final out = <String, String>{};
    for (final e in uriByAssetId.entries) {
      try {
        final src = File(_localPath(e.value));
        if (!src.existsSync()) continue;
        final name = src.uri.pathSegments.last;
        final dst = src.copySync('${dir.path}/${e.key}-$name');
        out[e.key] = dst.uri.toString();
      } catch (_) {
        // Keep original URI for this asset.
      }
    }
    return out;
  }

  DesktopWorkbenchSession sessionWith(String uri) {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.putMedia(_entry(uri));
    session.insertClip(
      label: 'clip',
      assetId: 'clip-1',
      trackId: 'V1',
      durationUs: 1000000,
    );
    return session;
  }

  test(
    'queued export pins a job-owned snapshot of the media bytes at enqueue',
    () {
      final original = File('${root.path}/clip.bin')
        ..writeAsBytesSync([1, 2, 3, 4]);
      final originalUri = original.uri.toString();
      final session = sessionWith(originalUri);
      session.professional.exportMediaSnapshotCopier = copier;

      final id = session.professional.enqueue(ExportPreset.h264);
      final job = session.professional.queue.job(id)!;

      // Same-path in-place byte replacement after enqueue.
      original.writeAsBytesSync([9, 9, 9, 9, 9]);

      final pinned = jsonPinned(job);
      final snapshotUri = pinned['clip-1'];
      expect(snapshotUri, isNotNull);
      expect(snapshotUri, isNot(originalUri));
      expect(File(_localPath(snapshotUri!)).readAsBytesSync(), [
        1,
        2,
        3,
        4,
      ], reason: 'snapshot keeps enqueue-time bytes after in-place overwrite');
      expect(original.readAsBytesSync(), [9, 9, 9, 9, 9]);

      final snapshot = session.professional.debugExportComposeSnapshot(job);
      expect(snapshot.mediaBinUriByAssetId?['clip-1'], snapshotUri);
    },
  );

  test('two queued exports do not share one snapshot file', () {
    final original = File('${root.path}/clip.bin')..writeAsBytesSync([1]);
    final session = sessionWith(original.uri.toString());
    session.professional.exportMediaSnapshotCopier = copier;

    final a = session.professional.enqueue(ExportPreset.h264);
    original.writeAsBytesSync([2]);
    final b = session.professional.enqueue(ExportPreset.h264);

    final pa = jsonPinned(session.professional.queue.job(a)!)['clip-1']!;
    final pb = jsonPinned(session.professional.queue.job(b)!)['clip-1']!;
    expect(pa, isNot(pb));
    expect(File(_localPath(pa)).readAsBytesSync(), [1]);
    expect(File(_localPath(pb)).readAsBytesSync(), [2]);
  });

  test(
    'copier failure or missing file keeps the enqueue-time original URI',
    () {
      final original = File('${root.path}/clip.bin')..writeAsBytesSync([1]);
      final originalUri = original.uri.toString();

      final throwing = sessionWith(originalUri);
      throwing.professional.exportMediaSnapshotCopier = (_) =>
          throw StateError('copy failed');
      final t = throwing.professional.enqueue(ExportPreset.h264);
      expect(
        jsonPinned(throwing.professional.queue.job(t)!)['clip-1'],
        originalUri,
      );

      final missing = sessionWith('file://${root.path}/does-not-exist.bin');
      missing.professional.exportMediaSnapshotCopier = copier;
      final m = missing.professional.enqueue(ExportPreset.h264);
      expect(
        jsonPinned(missing.professional.queue.job(m)!)['clip-1'],
        'file://${root.path}/does-not-exist.bin',
      );
    },
  );

  test('without a copier the live enqueue-time map is pinned as before', () {
    final session = sessionWith('file:///media/original/clip.mp4');
    final id = session.professional.enqueue(ExportPreset.h264);
    expect(
      jsonPinned(session.professional.queue.job(id)!)['clip-1'],
      'file:///media/original/clip.mp4',
    );
  });
}
