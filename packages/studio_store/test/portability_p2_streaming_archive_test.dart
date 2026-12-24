import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_store/blob_store.dart';
import 'package:studio_store/project_archive.dart';
import 'package:studio_store/streaming_project_archive.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('studio_p2_stream_archive_');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('StreamingProjectArchive defaults have no 128/256 MiB in-memory cap and stream-pack/unpack ProjectDocument', () async {
    final streaming = StreamingProjectArchive(chunkSize: 64 * 1024);
    expect(streaming.maxArchiveBytes, isNull);
    expect(streaming.maxExpandedBytes, isNull);

    final ns = Namespace('test', 'local', 'ws');
    final casDir = Directory(p.join(tempDir.path, 'cas'));
    final blobs = BlobStore(casDir, ns);

    // Create a 1.5 MiB deterministic payload (24 chunks at 64 KiB).
    final payload = Uint8List.fromList(
      List<int>.generate(1536 * 1024, (i) => (i * 31 + 17) & 0xff),
    );
    final srcBlobFile = File(p.join(tempDir.path, 'big_source.bin'))
      ..writeAsBytesSync(payload);
    final imported = await blobs.importFile(
      LocalFileGrant.fromUserSelection(srcBlobFile),
    );
    final hash = imported.hash;
    final fixtureFile = File('fixtures/project/local-video.json').existsSync()
        ? File('fixtures/project/local-video.json')
        : File('../../fixtures/project/local-video.json');
    final baseJson = jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
    baseJson['projectId'] = 'p2-stream-doc';
    baseJson['namespace'] = ns.toJson();
    (baseJson['assets'][0] as Map<String, dynamic>)['originalBlobHash'] = hash;
    (baseJson['assets'][0] as Map<String, dynamic>)['contentFingerprint'] = hash;
    (baseJson['assets'][0] as Map<String, dynamic>)['proxyRefs'] = const [];
    baseJson['blobs'] = [imported.toJson()];
    final project = ProjectDocument.fromJson(baseJson);

    final archiveFile = File(p.join(tempDir.path, 'doc.studio.zip'));
    final progressEvents = <ArchiveProgress>[];
    final metrics = await streaming.saveDocumentStreaming(
      project,
      blobs,
      archiveFile,
      onProgress: progressEvents.add,
    );

    expect(archiveFile.existsSync(), isTrue);
    expect(metrics.bytesRead, greaterThanOrEqualTo(payload.length));
    expect(metrics.bytesWritten, greaterThan(0));
    expect(metrics.entryCount, greaterThanOrEqualTo(4));
    expect(metrics.elapsedMs, greaterThanOrEqualTo(0));
    expect(metrics.throughputMiBPerSec, greaterThan(0));
    expect(metrics.peakRssBytes, greaterThan(0));
    expect(progressEvents, isNotEmpty);

    // Unpack to a brand new directory via streaming unpack.
    final unpackDir = Directory(p.join(tempDir.path, 'unpacked-doc'));
    final unpacked = await streaming.unpackDocumentStreaming(
      archiveFile,
      unpackDir,
    );
    expect(unpacked.project.hash, project.hash);
    expect(unpacked.project.projectId, 'p2-stream-doc');
    final unpackedBlob = File(p.join(unpackDir.path, 'originals', hash.substring(7)));
    expect(unpackedBlob.existsSync(), isTrue);
    expect(unpackedBlob.lengthSync(), payload.length);
    expect(rawBytesHash(unpackedBlob.readAsBytesSync()), hash);
  });

  test('packWorkbenchBundle & unpackWorkbenchBundle stream assets, caption sidecars, fontRef closure, deduplicate by hash, and sync relative paths', () async {
    final projectRoot = Directory(p.join(tempDir.path, 'sandbox-orig'))
      ..createSync(recursive: true);
    final origDir = Directory(p.join(projectRoot.path, 'originals'))..createSync();
    final proxyDir = Directory(p.join(projectRoot.path, 'proxies'))..createSync();
    final capDir = Directory(p.join(projectRoot.path, 'captions'))..createSync();
    final fontDir = Directory(p.join(projectRoot.path, 'fonts'))..createSync();

    // Two media entries with identical bytes -> should deduplicate!
    final mediaBytes = Uint8List.fromList(
      List<int>.generate(256 * 1024, (i) => (i * 13 + 7) & 0xff),
    );
    final mediaA = File(p.join(origDir.path, 'clip_a.mp4'))..writeAsBytesSync(mediaBytes);
    final mediaB = File(p.join(origDir.path, 'clip_b_dup.mp4'))..writeAsBytesSync(mediaBytes);
    final proxyA = File(p.join(proxyDir.path, 'clip_a_proxy.mkv'))
      ..writeAsBytesSync(List<int>.generate(32 * 1024, (i) => i & 0xff));
    final srt = File(p.join(capDir.path, 'main.srt'))
      ..writeAsStringSync('1\n00:00:00,000 --> 00:00:01,000\nHello P2\n');
    final font = File(p.join(fontDir.path, 'custom.ttf'))
      ..writeAsBytesSync(List<int>.generate(16 * 1024, (i) => (255 - i) & 0xff));

    final projectJson = <String, dynamic>{
      'media': [
        {
          'id': 'm-1',
          'name': 'clip_a.mp4',
          'type': 'video',
          'source': {
            'assetId': 'm-1',
            'sourceHash': 'a' * 64,
            'uri': mediaA.path, // deliberately pass absolute to verify path sync!
            'durationUs': 1000000,
          },
          'proxies': [
            {
              'mode': 'half',
              'uri': proxyA.path,
              'width': 960,
              'height': 540,
            },
          ],
        },
        {
          'id': 'm-2',
          'name': 'clip_b_dup.mp4',
          'type': 'video',
          'source': {
            'assetId': 'm-2',
            'sourceHash': 'b' * 64,
            'uri': mediaB.path,
            'durationUs': 1000000,
          },
          'proxies': const [],
        },
      ],
      'captionSidecars': [
        {
          'id': 'cap-1',
          'uri': srt.path,
          'format': 'srt',
          'hash': 'cap_hash_1',
        },
      ],
      'fontRefUris': {
        'font-main': font.path,
      },
      'clips': [
        {'id': 'c-1', 'trackId': 'V1', 'assetId': 'm-1', 'label': 'clip_a.mp4', 'startUs': 0, 'durationUs': 1000000},
      ],
    };

    final streaming = StreamingProjectArchive(chunkSize: 32 * 1024);
    final zipFile = File(p.join(tempDir.path, 'workbench_bundle.zip'));
    final packResult = await streaming.packWorkbenchBundle(
      projectJson: projectJson,
      projectRoot: projectRoot.path,
      destination: zipFile,
      mode: ArchiveExportMode.originals,
    );

    expect(zipFile.existsSync(), isTrue);
    expect(packResult.metrics.deduplicatedCount, greaterThanOrEqualTo(1));
    expect(packResult.missingExternalRefs, isEmpty);
    expect(
      ProjectAssetResolver.scanProjectJsonForAbsolutePaths(packResult.syncedProjectJson),
      isEmpty,
    );

    // Unpack into a completely different random directory.
    final destDir = Directory(p.join(tempDir.path, 'relocated-sandbox-999'));
    final unpackResult = await streaming.unpackWorkbenchBundle(zipFile, destDir);

    expect(
      ProjectAssetResolver.scanProjectJsonForAbsolutePaths(unpackResult.projectJson),
      isEmpty,
    );
    final mediaList = unpackResult.projectJson['media'] as List;
    final uri1 = (mediaList[0] as Map)['source']['uri'] as String;
    final uri2 = (mediaList[1] as Map)['source']['uri'] as String;
    // Deduplicated to the same relative path!
    expect(uri1, uri2);
    expect(uri1, startsWith('originals/'));
    expect(File(p.join(destDir.path, uri1)).lengthSync(), mediaBytes.length);

    final proxyUri = ((mediaList[0] as Map)['proxies'] as List).first['uri'] as String;
    expect(proxyUri, startsWith('proxies/'));
    expect(File(p.join(destDir.path, proxyUri)).existsSync(), isTrue);

    final capUri = ((unpackResult.projectJson['captionSidecars'] as List).first as Map)['uri'] as String;
    expect(capUri, startsWith('captions/'));
    expect(File(p.join(destDir.path, capUri)).readAsStringSync(), contains('Hello P2'));

    final fontUri = (unpackResult.projectJson['fontRefUris'] as Map)['font-main'] as String;
    expect(fontUri, startsWith('fonts/'));
    expect(File(p.join(destDir.path, fontUri)).lengthSync(), 16 * 1024);
  });

  test('tampered bundle fails closed with ARCHIVE_CHECKSUM_MISMATCH and leaves no partial unpack dir', () async {
    final projectRoot = Directory(p.join(tempDir.path, 'tamper-src'))..createSync();
    final capDir = Directory(p.join(projectRoot.path, 'captions'))..createSync();
    File(p.join(capDir.path, 't.srt')).writeAsStringSync('1\n00:00:00,000 --> 00:00:01,000\nOK\n');

    final streaming = StreamingProjectArchive(chunkSize: 16 * 1024);
    final zipFile = File(p.join(tempDir.path, 'good_bundle.zip'));
    await streaming.packWorkbenchBundle(
      projectJson: {
        'media': const [],
        'captionSidecars': [{'id': 'c1', 'uri': 'captions/t.srt', 'format': 'srt', 'hash': 'h1'}],
      },
      projectRoot: projectRoot.path,
      destination: zipFile,
    );

    // Tamper one byte inside the caption entry while keeping checksums.json unchanged.
    final decoded = ZipDecoder().decodeBytes(zipFile.readAsBytesSync());
    final tamperedArchive = Archive();
    for (final entry in decoded) {
      final bytes = Uint8List.fromList(entry.content as List<int>);
      if (entry.name.startsWith('captions/')) {
        bytes[0] = (bytes[0] ^ 0xff);
      }
      tamperedArchive.add(ArchiveFile.bytes(entry.name, bytes));
    }
    final tamperedFile = File(p.join(tempDir.path, 'tampered.zip'))
      ..writeAsBytesSync(ZipEncoder().encode(tamperedArchive));

    final destDir = Directory(p.join(tempDir.path, 'should-not-exist'));
    await expectLater(
      streaming.unpackWorkbenchBundle(tamperedFile, destDir),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'ARCHIVE_CHECKSUM_MISMATCH')),
    );
    expect(destDir.existsSync(), isFalse);
  });

  test('cancellation mid-pack cleans up staging file and leaves no partial archive', () async {
    final projectRoot = Directory(p.join(tempDir.path, 'cancel-src'))..createSync();
    final origDir = Directory(p.join(projectRoot.path, 'originals'))..createSync();
    final media = File(p.join(origDir.path, 'm.bin'))
      ..writeAsBytesSync(List<int>.generate(128 * 1024, (i) => i & 0xff));

    final cancelToken = ArchiveCancelToken();
    final streaming = StreamingProjectArchive(chunkSize: 16 * 1024);
    final destZip = File(p.join(tempDir.path, 'cancelled.zip'));

    await expectLater(
      streaming.packWorkbenchBundle(
        projectJson: {
          'media': [
            {
              'id': 'm1',
              'name': 'm.bin',
              'type': 'video',
              'source': {'assetId': 'm1', 'sourceHash': 'c' * 64, 'uri': media.path, 'durationUs': 1000},
              'proxies': const [],
            },
          ],
        },
        projectRoot: projectRoot.path,
        destination: destZip,
        cancelToken: cancelToken,
        onProgress: (_) => cancelToken.cancel(),
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'ARCHIVE_CANCELLED')),
    );
    expect(destZip.existsSync(), isFalse);
    final leftovers = tempDir
        .listSync()
        .where((e) => p.basename(e.path).endsWith('.pending'))
        .toList();
    expect(leftovers, isEmpty);
  });

  test('missing source fails closed in originals mode and reports missingExternalRefs in linked mode', () async {
    final projectRoot = Directory(p.join(tempDir.path, 'missing-src'))..createSync();
    final fontDir = Directory(p.join(projectRoot.path, 'fonts'))..createSync();
    final font = File(p.join(fontDir.path, 'f.ttf'))..writeAsBytesSync([1, 2, 3, 4]);

    final projectJson = {
      'media': [
        {
          'id': 'm-missing',
          'name': 'gone.mp4',
          'type': 'video',
          'source': {'assetId': 'm-missing', 'sourceHash': 'd' * 64, 'uri': 'originals/gone.mp4', 'durationUs': 1000},
          'proxies': const [],
        },
      ],
      'fontRefUris': {'f1': font.path},
    };

    final streaming = StreamingProjectArchive();
    final zip1 = File(p.join(tempDir.path, 'fail_orig.zip'));
    await expectLater(
      streaming.packWorkbenchBundle(
        projectJson: projectJson,
        projectRoot: projectRoot.path,
        destination: zip1,
        mode: ArchiveExportMode.originals,
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'ARCHIVE_MISSING_SOURCE')),
    );
    expect(zip1.existsSync(), isFalse);

    final zip2 = File(p.join(tempDir.path, 'linked_ok.zip'));
    final linked = await streaming.packWorkbenchBundle(
      projectJson: projectJson,
      projectRoot: projectRoot.path,
      destination: zip2,
      mode: ArchiveExportMode.linked,
    );
    expect(zip2.existsSync(), isTrue);
    expect(linked.missingExternalRefs, contains('m-missing'));
  });
}
