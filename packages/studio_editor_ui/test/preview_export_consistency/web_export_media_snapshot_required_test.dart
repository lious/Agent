import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _sourceHash =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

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

Map<String, String> jsonPinned(RenderJob job, String key) {
  final raw = job.pinnedParameters[key];
  if (raw == null) return const {};
  return Map<String, String>.from(jsonDecode(raw) as Map);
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

/// Design 3.11 item 6: Web enqueue must snapshot media (and font) bytes.
void main() {
  test('required media snapshot with no copier refuses enqueue', () {
    final session = sessionWith('blob:memory/original/clip.mp4');
    session.professional.requireExportMediaSnapshot = true;
    expect(
      () => session.professional.enqueue(ExportPreset.h264),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'EXPORT_MEDIA_SNAPSHOT_REQUIRED',
        ),
      ),
    );
  });

  test('required media snapshot: throwing copier refuses (no live fallback)', () {
    final session = sessionWith('blob:memory/original/clip.mp4');
    session.professional.requireExportMediaSnapshot = true;
    session.professional.exportMediaSnapshotCopier =
        (_) => throw StateError('idb write failed');
    expect(
      () => session.professional.enqueue(ExportPreset.h264),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'EXPORT_MEDIA_SNAPSHOT_FAILED',
        ),
      ),
    );
  });

  test('required media snapshot: incomplete copy map refuses enqueue', () {
    final session = sessionWith('blob:memory/original/clip.mp4');
    session.professional.requireExportMediaSnapshot = true;
    session.professional.exportMediaSnapshotCopier = (_) => const {};
    expect(
      () => session.professional.enqueue(ExportPreset.h264),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'EXPORT_MEDIA_SNAPSHOT_FAILED',
        ),
      ),
    );
  });

  test('required media snapshot: successful copier pins snapshot URIs', () {
    final store = <String, List<int>>{};
    final session = sessionWith('blob:memory/original/clip.mp4');
    session.professional.requireExportMediaSnapshot = true;
    session.professional.exportMediaSnapshotCopier = (uriByAssetId) {
      final out = <String, String>{};
      for (final e in uriByAssetId.entries) {
        final snap = 'blob:job-snap/${e.key}';
        store[snap] = [1, 2, 3, 4];
        out[e.key] = snap;
      }
      return out;
    };
    final id = session.professional.enqueue(ExportPreset.h264);
    final pinned = jsonPinned(
      session.professional.queue.job(id)!,
      exportMediaBinUriPinKey,
    );
    expect(pinned['clip-1'], 'blob:job-snap/clip-1');
    expect(store['blob:job-snap/clip-1'], [1, 2, 3, 4]);
  });

  test('required font snapshot: missing font bytes refuse enqueue', () {
    final session = sessionWith('blob:memory/original/clip.mp4');
    session.professional.requireExportMediaSnapshot = true;
    session.professional.requireExportFontSnapshot = true;
    session.professional.exportMediaSnapshotCopier = (uriByAssetId) => {
          for (final e in uriByAssetId.entries)
            e.key: 'blob:job-snap/${e.key}',
        };
    session.professional.exportCaptionFontRefs = ['font:DejaVuSans'];
    session.professional.exportFontSnapshotCopier = (refs) {
      // Web host failed to materialize font bytes into the task store.
      return <String, String>{};
    };
    expect(
      () => session.professional.enqueue(ExportPreset.h264),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'EXPORT_FONT_SNAPSHOT_FAILED',
        ),
      ),
    );
  });

  test('required font snapshot: successful copier pins font snapshot URIs', () {
    final session = sessionWith('blob:memory/original/clip.mp4');
    session.professional.requireExportMediaSnapshot = true;
    session.professional.requireExportFontSnapshot = true;
    session.professional.exportMediaSnapshotCopier = (uriByAssetId) => {
          for (final e in uriByAssetId.entries)
            e.key: 'blob:job-snap/${e.key}',
        };
    session.professional.exportCaptionFontRefs = ['font:DejaVuSans'];
    session.professional.exportFontSnapshotCopier = (refs) => {
          for (final r in refs) r: 'blob:job-font/$r',
        };
    final id = session.professional.enqueue(ExportPreset.h264);
    final fonts = jsonPinned(
      session.professional.queue.job(id)!,
      exportFontSnapshotUriPinKey,
    );
    expect(fonts['font:DejaVuSans'], 'blob:job-font/font:DejaVuSans');
  });
}
