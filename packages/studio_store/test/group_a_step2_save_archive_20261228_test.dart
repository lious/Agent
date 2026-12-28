import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/project_asset_resolver.dart';
import 'package:studio_store/atomic_draft_storage.dart';
import 'package:studio_store/project_archive.dart';
import 'package:studio_store/streaming_project_archive.dart';
import 'package:test/test.dart';

void main() {
  group('Group A Step 2 (T17/T18/T19): Atomic save, recovery store & streaming archive', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('step2_store_');
    });

    tearDown(() async {
      if (await temp.exists()) {
        await temp.delete(recursive: true);
      }
    });

    test('T17/T19: AtomicDraftFileStore serializes background writes and tracks draft/byte counts', () async {
      final file = File('${temp.path}/drafts.json');
      final store = AtomicDraftFileStore(file.path);

      final futures = <Future<void>>[];
      for (var i = 1; i <= 5; i++) {
        final payload = jsonEncode({
          'schema': 1,
          'drafts': [
            {'id': 'd-$i', 'title': 'Draft $i', 'project': {}},
          ],
        });
        futures.add(store.write(payload));
      }
      await Future.wait(futures);

      final readBack = await store.readWithRecovery();
      expect(readBack.content, isNotNull);
      final decoded = jsonDecode(readBack.content!) as Map<String, dynamic>;
      expect((decoded['drafts'] as List).first['id'], 'd-5');
      expect(store.lastSerializedDraftCount, 1);
      expect(store.lastSerializedByteCount, greaterThan(0));
      expect(File('${file.path}.bak').existsSync(), isTrue);
    });

    test('T17: NativeAutosaveRecoveryFileStore persists last 20 records per draft across restart', () async {
      final projectRoot = '${temp.path}/project-alpha';
      final writer = NativeAutosaveRecoveryFileStore();
      final records = [
        for (var i = 1; i <= 25; i++)
          {
            'id': 'autosave-$i',
            'sequence': i,
            'savedAtMs': 1700000000000 + i * 1000,
            'label': '自动保存 #$i',
            'projectJson': {'seq': i},
          },
      ];
      await writer.saveRawRecords(
        draftId: 'draft-alpha',
        projectRoot: projectRoot,
        records: records,
      );

      final reader = NativeAutosaveRecoveryFileStore();
      final loaded = await reader.loadRawRecords(
        draftId: 'draft-alpha',
        projectRoot: projectRoot,
      );
      expect(loaded.length, 20);
      expect(loaded.first['id'], 'autosave-6');
      expect(loaded.last['id'], 'autosave-25');
    });

    test('T18: packWorkbenchBundle handles dedup, nested source.uri, external runtimeSourcePaths, captions, fonts, and professional blobs', () async {
      final projectRoot = Directory('${temp.path}/proj')..createSync();
      final externalDir = Directory('${temp.path}/ext')..createSync();

      final videoBytes = utf8.encode('shared-video-payload-xyz');
      final videoHash = sha256.convert(videoBytes).toString();
      final extVideo = File('${externalDir.path}/ext_clip.mp4')
        ..writeAsBytesSync(videoBytes);

      final dupVideo = File('${projectRoot.path}/originals/dup.mp4')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(videoBytes);

      final capFile = File('${projectRoot.path}/captions/c1.srt')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('1\n00:00:00,000 --> 00:00:01,000\nHello\n');

      final fontFile = File('${projectRoot.path}/fonts/noto.ttf')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(utf8.encode('FAKE-TTF-DATA'));

      final blobFile = File('${projectRoot.path}/assets/b1.bin')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(utf8.encode('PRO-BLOB-DATA'));

      final projectJson = <String, dynamic>{
        'media': [
          {
            'id': 'm-ext',
            'uri': 'originals/$videoHash.mp4',
            'source': {'uri': 'originals/$videoHash.mp4'},
            'proxies': const [],
          },
          {
            'id': 'm-dup',
            'uri': 'originals/dup.mp4',
            'source': {'uri': 'originals/dup.mp4'},
            'proxies': const [],
          },
        ],
        'captionSidecars': [
          {'id': 'c1', 'format': 'srt', 'uri': 'captions/c1.srt'},
        ],
        'fontRefUris': {
          'noto': 'fonts/noto.ttf',
        },
        'professional': {
          'nleDocument': {
            'blobs': [
              {'id': 'b1', 'packagePath': 'assets/b1.bin'},
            ],
          },
        },
      };

      final archiveFile = File('${temp.path}/bundle.zip');
      final archive = StreamingProjectArchive();
      final packResult = await archive.packWorkbenchBundle(
        projectJson: projectJson,
        projectRoot: projectRoot.path,
        destination: archiveFile,
        mode: ArchiveExportMode.originals,
        runtimeSourcePaths: {
          'originals/$videoHash.mp4': extVideo.path,
        },
      );

      expect(archiveFile.existsSync(), isTrue);
      expect(packResult.metrics.deduplicatedCount, greaterThanOrEqualTo(1));
      expect(jsonEncode(packResult.syncedProjectJson), isNot(contains(externalDir.path)));
      expect(jsonEncode(packResult.manifest), isNot(contains(externalDir.path)));
      expect(
        ProjectAssetResolver.scanProjectJsonForAbsolutePaths(packResult.syncedProjectJson),
        isEmpty,
      );

      final media0 = (packResult.syncedProjectJson['media'] as List)[0] as Map<String, dynamic>;
      expect(media0['uri'], (media0['source'] as Map<String, dynamic>)['uri']);

      final unpackDir = Directory('${temp.path}/unpacked');
      final unpackResult = await archive.unpackWorkbenchBundle(archiveFile, unpackDir);
      expect(
        ProjectAssetResolver.scanProjectJsonForAbsolutePaths(unpackResult.projectJson),
        isEmpty,
      );
      expect(File('${unpackResult.projectRoot}/${media0['uri']}').readAsBytesSync(), videoBytes);
      expect(dupVideo.existsSync(), isTrue);
      expect(capFile.existsSync(), isTrue);
      expect(fontFile.existsSync(), isTrue);
      expect(blobFile.existsSync(), isTrue);
    });

    test('T18: rejects and does not publish archive when source file changes mid-pack', () async {
      final projectRoot = Directory('${temp.path}/proj-mod')..createSync();
      final mediaFile = File('${projectRoot.path}/originals/clip.mp4')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(Uint8List(64 * 1024)..fillRange(0, 64 * 1024, 7));

      final projectJson = <String, dynamic>{
        'media': [
          {'id': 'm1', 'uri': 'originals/clip.mp4', 'proxies': const []},
        ],
      };

      final archiveFile = File('${temp.path}/should_not_exist.zip');
      final archive = StreamingProjectArchive();

      await expectLater(
        () => archive.packWorkbenchBundle(
          projectJson: projectJson,
          projectRoot: projectRoot.path,
          destination: archiveFile,
          mode: ArchiveExportMode.originals,
          beforeWriteZipHookForTest: () {
            mediaFile.writeAsBytesSync(Uint8List(64 * 1024)..fillRange(0, 64 * 1024, 9));
          },
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'ARCHIVE_SOURCE_MODIFIED'),
        ),
      );
      expect(archiveFile.existsSync(), isFalse);
    });

    test('T19: 200-clip + 20-draft atomic save and 32 MiB archive performance sample', () async {
      final clips = [
        for (var i = 0; i < 200; i++)
          {
            'id': 'clip-$i',
            'trackId': 'v1',
            'label': 'Clip $i',
            'startUs': i * 1000000,
            'durationUs': 1000000,
            'sourceInUs': 0,
            'assetId': 'm-${i % 10}',
            'rate': 1.0,
            'gainDb': 0.0,
            'muted': false,
            'selected': false,
          },
      ];
      final envelope = jsonEncode({
        'schema': 1,
        'drafts': [
          for (var d = 0; d < 20; d++)
            {
              'id': 'draft-$d',
              'title': 'Draft $d',
              'kind': 'video',
              'updatedAt': '2026-12-28T00:00:00Z',
              'project': {'clips': d == 0 ? clips : clips.take(10).toList()},
            },
        ],
      });
      final draftsFile = File('${temp.path}/perf_drafts.json');
      final store = AtomicDraftFileStore(draftsFile.path);
      final writeTimesMs = <double>[];
      await store.write(envelope);
      for (var i = 0; i < 10; i++) {
        final sw = Stopwatch()..start();
        await store.write(envelope);
        sw.stop();
        writeTimesMs.add(sw.elapsedMicroseconds / 1000.0);
      }
      writeTimesMs.sort();
      final p95 = writeTimesMs[(writeTimesMs.length * 0.95).ceil() - 1];
      expect(store.lastSerializedDraftCount, 20);
      expect(store.lastSerializedByteCount, greaterThan(10000));
      print('T19_SAVE_METRIC drafts=20 bytes=${store.lastSerializedByteCount} p95Ms=${p95.toStringAsFixed(2)}');

      final projectRoot = Directory('${temp.path}/perf_proj')..createSync();
      final bigFile = File('${projectRoot.path}/originals/big32m.bin')
        ..parent.createSync(recursive: true);
      final chunk = Uint8List(1024 * 1024);
      for (var i = 0; i < chunk.length; i++) {
        chunk[i] = i & 0xFF;
      }
      final raf = bigFile.openSync(mode: FileMode.write);
      for (var m = 0; m < 32; m++) {
        raf.writeFromSync(chunk);
      }
      raf.closeSync();

      final archiveFile = File('${temp.path}/perf32m.zip');
      final archive = StreamingProjectArchive();
      final pack = await archive.packWorkbenchBundle(
        projectJson: {
          'media': [
            {'id': 'big', 'uri': 'originals/big32m.bin', 'proxies': const []},
          ],
        },
        projectRoot: projectRoot.path,
        destination: archiveFile,
        mode: ArchiveExportMode.originals,
      );
      expect(archiveFile.existsSync(), isTrue);
      print(
        'T19_ARCHIVE_32M_METRIC elapsedMs=${pack.metrics.elapsedMs} '
        'peakRssMiB=${(pack.metrics.peakRssBytes / (1024 * 1024)).toStringAsFixed(1)} '
        'bytesWritten=${pack.metrics.bytesWritten}',
      );
    });
  });
}
