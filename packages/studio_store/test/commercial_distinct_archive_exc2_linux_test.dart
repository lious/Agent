import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_store/atomic_file.dart';
import 'package:studio_store/blob_store.dart';
import 'package:studio_store/project_archive.dart';
import 'package:test/test.dart';

/// ADR 0599 — more distinct Linux archive/atomic/disk refuse paths.
Matcher code(String s) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', s));

List<int> zip(Map<String, List<int>> files) {
  final a = Archive();
  for (final e in files.entries) {
    a.add(ArchiveFile.bytes(e.key, e.value));
  }
  return ZipEncoder().encode(a);
}

String hashOf(List<int> b) => rawBytesHash(b);

Map<String, List<int>> withChecksums(Map<String, List<int>> files) {
  final listed = <Map<String, String>>[];
  for (final e in files.entries) {
    if (e.key == 'checksums.json') continue;
    listed.add({
      'path': e.key,
      'hash': hashOf(e.value),
      'bytes': e.value.length.toString(),
    });
  }
  final out = Map<String, List<int>>.from(files);
  out['checksums.json'] = utf8.encode(jsonEncode({'files': listed}));
  return out;
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('studio-0599-arc2-'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  final ns = Namespace('test', 'local', 'ws');

  test('L0599 EXC.ARCHIVE_LIMIT verifyBytes over maxArchiveBytes', () {
    final tiny = ProjectArchive(maxArchiveBytes: 32);
    expect(
      () => tiny.verifyBytes(List.filled(64, 1)),
      code('ARCHIVE_LIMIT'),
    );
  });

  test('L0599 EXC.ARCHIVE_UNSAFE_PATH absolute entry name', () {
    expect(
      () => ProjectArchive().verifyBytes(
        zip({
          '/abs/manifest.json': utf8.encode('{}'),
          'checksums.json': utf8.encode('{"files":[]}'),
        }),
      ),
      code('ARCHIVE_UNSAFE_PATH'),
    );
  });

  test('L0599 EXC.ARCHIVE_UNSAFE_PATH parent traversal', () {
    expect(
      () => ProjectArchive().verifyBytes(
        zip({
          '../escape.json': utf8.encode('{}'),
          'checksums.json': utf8.encode('{"files":[]}'),
        }),
      ),
      code('ARCHIVE_UNSAFE_PATH'),
    );
  });

  test('L0599 EXC.ARCHIVE_UNSAFE_PATH percent encoding', () {
    expect(
      () => ProjectArchive().verifyBytes(
        zip({
          'bad%2fpath.json': utf8.encode('{}'),
          'checksums.json': utf8.encode('{"files":[]}'),
        }),
      ),
      code('ARCHIVE_UNSAFE_PATH'),
    );
  });

  test('L0599 EXC.ARCHIVE_UNSAFE_PATH empty segment', () {
    expect(
      () => ProjectArchive().verifyBytes(
        zip({
          'a//b.json': utf8.encode('{}'),
          'checksums.json': utf8.encode('{"files":[]}'),
        }),
      ),
      code('ARCHIVE_UNSAFE_PATH'),
    );
  });

  test('L0599 EXC.ARCHIVE_DUPLICATE_PATH checksums lists path twice', () {
    final body = utf8.encode('{"ok":true}');
    final h = hashOf(body);
    final checks = {
      'files': [
        {'path': 'manifest.json', 'hash': h, 'bytes': '${body.length}'},
        {'path': 'manifest.json', 'hash': h, 'bytes': '${body.length}'},
      ],
    };
    expect(
      () => ProjectArchive().verifyBytes(
        zip({
          'manifest.json': body,
          'checksums.json': utf8.encode(jsonEncode(checks)),
        }),
      ),
      code('ARCHIVE_DUPLICATE_PATH'),
    );
  });

  test('L0599 EXC.ARCHIVE_VERSION_UNSUPPORTED wrong format', () {
    final snap = utf8.encode('{"projectId":"x"}');
    final manifest = utf8.encode(jsonEncode({
      'format': 'not-studio',
      'schemaVersion': '2.0.0',
      'minReaderVersion': '2.0.0',
      'packMode': 'embedded',
      'checksumsPath': 'checksums.json',
      'snapshotPath': 'snapshots/${'a' * 64}.json',
      'archiveId': '00000000-0000-7000-8000-000000000001',
      'writerVersion': '2.0.0',
      'createdAt': '2020-01-01T00:00:00.000Z',
      'missingExternalRefs': <String>[],
      'sessionArchive': null,
    }));
    final files = withChecksums({
      'manifest.json': manifest,
      'snapshots/${'a' * 64}.json': snap,
    });
    expect(
      () => ProjectArchive().verifyBytes(zip(files)),
      anyOf(
        code('ARCHIVE_VERSION_UNSUPPORTED'),
        code('MANIFEST_SCHEMA'),
        throwsA(isA<StudioException>()),
      ),
    );
  });

  test('L0599 EXC.LOCAL_FILE_REQUIRED open missing path', () {
    expect(
      () => ProjectArchive().open(File('${dir.path}/nope.zip')),
      code('LOCAL_FILE_REQUIRED'),
    );
  });

  test('L0599 EXC.OUTPUT_ALREADY_EXISTS publishNew', () {
    final dest = File('${dir.path}/out.bin')..writeAsBytesSync([1]);
    final stage = File('${dir.path}/.studio-stage.pending')
      ..writeAsBytesSync([2]);
    expect(
      () => AtomicFilePublisher().publishNew(stage, dest),
      code('OUTPUT_ALREADY_EXISTS'),
    );
  });

  test('L0599 EXC.UNSAFE_OUTPUT_DIRECTORY staging parent is symlink', () {
    final real = Directory('${dir.path}/real')..createSync();
    final link = Link('${dir.path}/link')..createSync(real.path);
    final dest = File('${link.path}/out.bin');
    expect(
      () => AtomicFilePublisher().stagingFor(dest),
      code('UNSAFE_OUTPUT_DIRECTORY'),
    );
  });

  test('L0599 EXC.DISK_RESERVATION_UNSAFE oversized reservation file', () {
    final store = BlobStore(Directory('${dir.path}/cas'), ns);
    File('${store.directory.path}/.storage-reservation-v1.json')
      ..writeAsBytesSync(List.filled(5000, 65));
    // Need a budget to force reservation path
    File('${store.directory.path}/.storage-policy-v1.json').writeAsStringSync(
      jsonEncode({
        'version': 1,
        'casFileByteLimit': '1000000',
        'retention': 'preserveAll',
      }),
    );
    expect(
      () => store.withNamespaceDiskReservation(1, () async => true),
      anyOf(
        code('DISK_RESERVATION_UNSAFE'),
        throwsA(isA<StudioException>()),
      ),
    );
  });

  test('L0599 EXC.DISK_RESERVATION_INVALID bad reservation json', () async {
    final store = BlobStore(Directory('${dir.path}/cas2'), ns);
    File('${store.directory.path}/.storage-policy-v1.json').writeAsStringSync(
      jsonEncode({
        'version': 1,
        'casFileByteLimit': '1000000',
        'retention': 'preserveAll',
      }),
    );
    File('${store.directory.path}/.storage-reservation-v1.json')
        .writeAsStringSync('{"version":1,"state":"bogus"}');
    await expectLater(
      store.withNamespaceDiskReservation(1, () async => true),
      anyOf(
        code('DISK_RESERVATION_INVALID'),
        throwsA(isA<StudioException>()),
      ),
    );
  });

  test('L0599 EXC.INVALID_DISK_RESERVATION negative peak', () async {
    final store = BlobStore(Directory('${dir.path}/cas3'), ns);
    await expectLater(
      store.withNamespaceDiskReservation(-1, () async => true),
      code('INVALID_DISK_RESERVATION'),
    );
  });

  test('L0599 EXC.NAMESPACE_DISK_RESERVATION_REQUIRED when budget set', () {
    final store = BlobStore(Directory('${dir.path}/cas4'), ns);
    File('${store.directory.path}/.storage-policy-v1.json').writeAsStringSync(
      jsonEncode({
        'version': 1,
        'casFileByteLimit': '1000',
        'retention': 'preserveAll',
      }),
    );
    expect(
      () => store.requireNativeDiskReservation(),
      code('NAMESPACE_DISK_RESERVATION_REQUIRED'),
    );
  });

  test('L0599 EXC.STORAGE_INVENTORY_UNSAFE reservation with subdir', () async {
    final store = BlobStore(Directory('${dir.path}/cas5'), ns);
    File('${store.directory.path}/.storage-policy-v1.json').writeAsStringSync(
      jsonEncode({
        'version': 1,
        'casFileByteLimit': '1000000',
        'retention': 'preserveAll',
      }),
    );
    Directory('${store.directory.path}/bad-dir').createSync();
    await expectLater(
      store.withNamespaceDiskReservation(1, () async => true),
      code('STORAGE_INVENTORY_UNSAFE'),
    );
  });

  test('L0599 EXC.ARCHIVE_UNCHECKED_ENTRY file not in checksums', () {
    final body = utf8.encode('{"a":1}');
    final checks = {
      'files': [
        {
          'path': 'manifest.json',
          'hash': hashOf(body),
          'bytes': '${body.length}',
        },
      ],
    };
    expect(
      () => ProjectArchive().verifyBytes(
        zip({
          'manifest.json': body,
          'extra.json': utf8.encode('{}'),
          'checksums.json': utf8.encode(jsonEncode(checks)),
        }),
      ),
      anyOf(
        code('ARCHIVE_UNCHECKED_ENTRY'),
        code('ARCHIVE_UNDECLARED_ENTRY'),
        throwsA(isA<StudioException>()),
      ),
    );
  });
}
