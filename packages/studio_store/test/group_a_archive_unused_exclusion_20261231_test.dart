import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:studio_document/studio_document.dart';
import 'package:studio_store/streaming_project_archive.dart';
import 'package:test/test.dart';

File _writeAsset(Directory root, String relPath, List<int> bytes) {
  final file = File(p.join(root.path, relPath));
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes);
  return file;
}

Set<String> _zipEntryNames(File zipFile) {
  final input = InputFileStream(zipFile.path);
  try {
    final archive = ZipDecoder().decodeStream(input);
    return {for (final f in archive) f.name};
  } finally {
    input.closeSync();
  }
}

void main() {
  late Directory tempDir;
  late Directory projectDir;
  late StreamingProjectArchive streaming;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync(
      'studio_group_a3_unused_excl_',
    );
    projectDir = Directory(p.join(tempDir.path, 'proj'))..createSync();
    streaming = StreamingProjectArchive(chunkSize: 16 * 1024);
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Group A #3: StreamingProjectArchive includeUnusedAssets', () {
    test('T1: default includeUnusedAssets=true preserves backward compatibility and omits exclusion manifest keys', () async {
      final usedBytes = List<int>.generate(1200, (i) => (i * 7 + 1) & 0xff);
      final unusedBytes = List<int>.generate(2400, (i) => (i * 11 + 3) & 0xff);
      final usedFile = _writeAsset(projectDir, 'originals/used.mp4', usedBytes);
      final unusedFile = _writeAsset(
        projectDir,
        'originals/unused.mp4',
        unusedBytes,
      );

      final projectJson = <String, dynamic>{
        'schemaVersion': '1.0.0',
        'media': [
          {
            'id': 'm-used',
            'name': 'used.mp4',
            'type': 'video',
            'uri': usedFile.path,
            'proxies': const [],
          },
          {
            'id': 'm-unused',
            'name': 'unused.mp4',
            'type': 'video',
            'uri': unusedFile.path,
            'proxies': const [],
          },
        ],
        'clips': [
          {'id': 'c-1', 'assetId': 'm-used', 'track': 'video'},
        ],
      };

      final archiveFile = File(p.join(tempDir.path, 'default_compat.zip'));
      final result = await streaming.packWorkbenchBundle(
        projectJson: projectJson,
        projectRoot: projectDir.path,
        destination: archiveFile,
      );

      final syncedMedia = (result.syncedProjectJson['media'] as List)
          .cast<Map<String, dynamic>>();
      expect(syncedMedia.map((m) => m['id']), containsAll(['m-used', 'm-unused']));
      expect(result.excludedUnusedAssetCount, 0);
      expect(result.excludedUnusedAssetBytes, 0);
      expect(result.manifest.containsKey('includeUnusedAssets'), isFalse);
      expect(result.manifest.containsKey('excludedUnusedAssetCount'), isFalse);
      expect(result.manifest.containsKey('excludedUnusedAssetBytes'), isFalse);
      expect(result.manifest.containsKey('excludedUnusedAssetIds'), isFalse);
      expect(result.manifest.containsKey('unusedExclusionApplied'), isFalse);

      final zipEntries = _zipEntryNames(archiveFile);
      final originalEntries = zipEntries
          .where((e) => e.startsWith('originals/'))
          .toList();
      expect(originalEntries.length, 2);
    });

    test('T2: includeUnusedAssets=false excludes unused media and proxies, reports deduplicated bytes, and unpacks cleanly', () async {
      final usedBytes = List<int>.generate(1024, (i) => (i + 1) & 0xff);
      final unusedMainBytes = List<int>.generate(3000, (i) => (i * 5 + 2) & 0xff);
      final unusedProxyBytes = List<int>.generate(1500, (i) => (i * 13 + 9) & 0xff);
      final usedFile = _writeAsset(projectDir, 'originals/used.mp4', usedBytes);
      final unusedFile = _writeAsset(
        projectDir,
        'originals/unused.mp4',
        unusedMainBytes,
      );
      final unusedDupFile = _writeAsset(
        projectDir,
        'originals/unused_dup.mp4',
        unusedMainBytes,
      );
      final unusedProxyFile = _writeAsset(
        projectDir,
        'proxies/unused_proxy.mkv',
        unusedProxyBytes,
      );

      final projectJson = <String, dynamic>{
        'schemaVersion': '1.0.0',
        'media': [
          {
            'id': 'm-used',
            'name': 'used.mp4',
            'type': 'video',
            'uri': usedFile.path,
            'proxies': const [],
          },
          {
            'id': 'm-unused-b',
            'name': 'unused.mp4',
            'type': 'video',
            'uri': unusedFile.path,
            'proxies': [
              {'id': 'p-unused', 'uri': unusedProxyFile.path},
            ],
          },
          {
            'id': 'm-unused-a',
            'name': 'unused_dup.mp4',
            'type': 'video',
            'uri': unusedDupFile.path,
            'proxies': const [],
          },
          {
            'id': 'm-unused-missing',
            'name': 'missing_unused.mp4',
            'type': 'video',
            'uri': p.join(projectDir.path, 'originals/does_not_exist.mp4'),
            'proxies': const [],
          },
        ],
        'clips': [
          {'id': 'c-1', 'assetId': 'm-used'},
        ],
      };

      final archiveFile = File(p.join(tempDir.path, 'only_used.zip'));
      final result = await streaming.packWorkbenchBundle(
        projectJson: projectJson,
        projectRoot: projectDir.path,
        destination: archiveFile,
        includeUnusedAssets: false,
      );

      final syncedMedia = (result.syncedProjectJson['media'] as List)
          .cast<Map<String, dynamic>>();
      expect(syncedMedia.map((m) => m['id']).toList(), ['m-used']);
      expect(result.missingExternalRefs, isEmpty);
      expect(result.excludedUnusedAssetCount, 3);
      // m-unused-a and m-unused-b share the same content hash (3000 bytes), plus 1500 proxy bytes, plus 0 for missing
      expect(
        result.excludedUnusedAssetBytes,
        unusedMainBytes.length + unusedProxyBytes.length,
      );

      expect(result.manifest['includeUnusedAssets'], isFalse);
      expect(result.manifest['unusedExclusionApplied'], isTrue);
      expect(result.manifest['excludedUnusedAssetCount'], 3);
      expect(
        result.manifest['excludedUnusedAssetBytes'],
        unusedMainBytes.length + unusedProxyBytes.length,
      );
      expect(
        result.manifest['excludedUnusedAssetIds'],
        ['m-unused-a', 'm-unused-b', 'm-unused-missing'],
      );

      final zipEntries = _zipEntryNames(archiveFile);
      expect(
        zipEntries.where((e) => e.startsWith('originals/')).length,
        1,
      );
      expect(
        zipEntries.where((e) => e.startsWith('proxies/')),
        isEmpty,
      );

      final unpackDir = Directory(p.join(tempDir.path, 'unpacked'));
      final unpacked = await streaming.unpackWorkbenchBundle(
        archiveFile,
        unpackDir,
      );
      final leaks = ProjectAssetResolver.scanProjectJsonForAbsolutePaths(
        unpacked.projectJson,
      );
      expect(leaks, isEmpty);
      expect(
        ((unpacked.projectJson['media'] as List).cast<Map<String, dynamic>>())
            .map((m) => m['id'])
            .toList(),
        ['m-used'],
      );
    });

    test('T3: used closure covers clips (audio/video), prefabs, professional asset/nested sequence refs, conservatively keeps sidecars/fonts/blobs, and skips exclusion when clips missing', () async {
      final fClipVideo = _writeAsset(projectDir, 'originals/v.mp4', [1, 2, 3, 4]);
      final fClipAudio = _writeAsset(projectDir, 'originals/a.wav', [5, 6, 7, 8, 9]);
      final fPrefab = _writeAsset(projectDir, 'originals/prefab.png', [10, 11, 12]);
      final fProAsset = _writeAsset(projectDir, 'originals/pro.mp4', [13, 14, 15, 16]);
      final fNestedSeqAsset = _writeAsset(projectDir, 'originals/nested.mp4', [17, 18, 19]);
      final fUnused = _writeAsset(projectDir, 'originals/unused.mp4', [20, 21, 22, 23, 24, 25]);
      final fCaption = _writeAsset(projectDir, 'captions/sub.srt', utf8.encode('1\n00:00:00,000 --> 00:00:01,000\nHi\n'));
      final fFont = _writeAsset(projectDir, 'fonts/ui.ttf', [30, 31, 32, 33]);
      final fBlob = _writeAsset(projectDir, 'assets/blob.bin', [40, 41, 42]);

      final projectJson = <String, dynamic>{
        'schemaVersion': '1.0.0',
        'media': [
          {'id': 'm-video', 'name': 'v.mp4', 'type': 'video', 'uri': fClipVideo.path},
          {'id': 'm-audio', 'name': 'a.wav', 'type': 'audio', 'uri': fClipAudio.path},
          {'id': 'm-prefab', 'name': 'prefab.png', 'type': 'image', 'uri': fPrefab.path},
          {'id': 'm-pro', 'name': 'pro.mp4', 'type': 'video', 'uri': fProAsset.path},
          {'id': 'm-nested', 'name': 'nested.mp4', 'type': 'video', 'uri': fNestedSeqAsset.path},
          {'id': 'm-unused', 'name': 'unused.mp4', 'type': 'video', 'uri': fUnused.path},
        ],
        'clips': [
          {'id': 'c-v', 'assetId': 'm-video', 'trackType': 'video'},
          {'id': 'c-a', 'assetId': 'm-audio', 'trackType': 'audio'},
        ],
        'prefabs': [
          {'id': 'pf-1', 'assetId': 'm-prefab'},
        ],
        'captionSidecars': [
          {'id': 'cap-1', 'format': 'srt', 'uri': fCaption.path},
        ],
        'fontRefUris': {
          'NotoSans': fFont.path,
        },
        'professional': {
          'nleDocument': {
            'sequences': [
              {
                'id': 'seq-main',
                'tracks': [
                  {
                    'id': 't-1',
                    'items': [
                      {
                        'id': 'i-1',
                        'source': {'kind': 'asset', 'id': 'asset-m-pro'},
                      },
                      {
                        'id': 'i-2',
                        'source': {'kind': 'sequence', 'id': 'seq-sub'},
                      },
                    ],
                  },
                ],
              },
              {
                'id': 'seq-sub',
                'tracks': [
                  {
                    'id': 't-sub',
                    'items': [
                      {
                        'id': 'i-sub-1',
                        'source': {'kind': 'asset', 'id': 'asset-placeholder-m-nested'},
                      },
                      // Cycle back to seq-main to verify cycle guard
                      {
                        'id': 'i-sub-cycle',
                        'source': {'kind': 'sequence', 'id': 'seq-main'},
                      },
                    ],
                  },
                ],
              },
            ],
            'blobs': [
              {'id': 'b-1', 'packagePath': fBlob.path},
            ],
          },
        },
      };

      final archiveFile = File(p.join(tempDir.path, 'closure.zip'));
      final result = await streaming.packWorkbenchBundle(
        projectJson: projectJson,
        projectRoot: projectDir.path,
        destination: archiveFile,
        includeUnusedAssets: false,
      );

      final retainedIds = ((result.syncedProjectJson['media'] as List)
              .cast<Map<String, dynamic>>())
          .map((m) => m['id'])
          .toList();
      expect(
        retainedIds,
        containsAll(['m-video', 'm-audio', 'm-prefab', 'm-pro', 'm-nested']),
      );
      expect(retainedIds, isNot(contains('m-unused')));
      expect(result.excludedUnusedAssetCount, 1);
      expect(result.excludedUnusedAssetBytes, 6);

      // Conservatively kept sidecars, fonts, blobs
      final zipEntries = _zipEntryNames(archiveFile);
      expect(zipEntries.where((e) => e.startsWith('captions/')), isNotEmpty);
      expect(zipEntries.where((e) => e.startsWith('fonts/')), isNotEmpty);
      expect(zipEntries.where((e) => e.startsWith('assets/')), isNotEmpty);

      // Missing clips => conservative fallback: exclude nothing, unusedExclusionApplied=false
      final noClipsJson = <String, dynamic>{
        'schemaVersion': '1.0.0',
        'media': [
          {'id': 'm-video', 'name': 'v.mp4', 'type': 'video', 'uri': fClipVideo.path},
          {'id': 'm-unused', 'name': 'unused.mp4', 'type': 'video', 'uri': fUnused.path},
        ],
      };
      final noClipsArchive = File(p.join(tempDir.path, 'no_clips.zip'));
      final noClipsRes = await streaming.packWorkbenchBundle(
        projectJson: noClipsJson,
        projectRoot: projectDir.path,
        destination: noClipsArchive,
        includeUnusedAssets: false,
      );
      expect(noClipsRes.excludedUnusedAssetCount, 0);
      expect(noClipsRes.excludedUnusedAssetBytes, 0);
      expect(noClipsRes.manifest['unusedExclusionApplied'], isFalse);
      expect(
        ((noClipsRes.syncedProjectJson['media'] as List).length),
        2,
      );
    });
  });
}
