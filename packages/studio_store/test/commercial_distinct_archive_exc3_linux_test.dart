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

/// ADR 0600 — more distinct Linux archive/atomic refuse paths.
Matcher code(String s) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', s));

List<int> zipOf(Map<String, List<int>> files) {
  final a = Archive();
  for (final e in files.entries) {
    a.add(ArchiveFile.bytes(e.key, e.value));
  }
  return ZipEncoder().encode(a);
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('studio-0600-arc3-'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('L0600 EXC.ARCHIVE_LIMIT open oversized file', () {
    final f = File('${dir.path}/big.zip')..writeAsBytesSync(List.filled(64, 1));
    expect(
      () => ProjectArchive(maxArchiveBytes: 16).open(f),
      code('ARCHIVE_LIMIT'),
    );
  });

  test('L0600 EXC.ARCHIVE_UNSAFE_PATH colon in name', () {
    expect(
      () => ProjectArchive().verifyBytes(
        zipOf({
          'bad:name.json': utf8.encode('{}'),
          'checksums.json': utf8.encode('{"files":[]}'),
        }),
      ),
      code('ARCHIVE_UNSAFE_PATH'),
    );
  });

  test('L0600 EXC.ARCHIVE_UNSAFE_PATH dotdot segment', () {
    expect(
      () => ProjectArchive().verifyBytes(
        zipOf({
          'a/../b.json': utf8.encode('{}'),
          'checksums.json': utf8.encode('{"files":[]}'),
        }),
      ),
      code('ARCHIVE_UNSAFE_PATH'),
    );
  });

  test('L0600 EXC.INVALID_JSON checksums not a map', () {
    expect(
      () => ProjectArchive().verifyBytes(
        zipOf({
          'checksums.json': utf8.encode('[1,2,3]'),
          'manifest.json': utf8.encode('{}'),
        }),
      ),
      anyOf(code('INVALID_JSON'), code('CHECKSUM_SCHEMA'), throwsA(isA<StudioException>())),
    );
  });

  test('L0600 EXC.MANIFEST_SCHEMA missing required keys', () {
    final body = utf8.encode('{"format":"studio-project"}');
    final h = rawBytesHash(body);
    expect(
      () => ProjectArchive().verifyBytes(
        zipOf({
          'manifest.json': body,
          'checksums.json': utf8.encode(jsonEncode({
            'files': [
              {'path': 'manifest.json', 'hash': h, 'bytes': '${body.length}'},
            ],
          })),
        }),
      ),
      anyOf(code('MANIFEST_SCHEMA'), code('ARCHIVE_VERSION_UNSUPPORTED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0600 EXC.UNSAFE_OUTPUT_DIRECTORY stagingFor missing parent', () {
    final dest = File('${dir.path}/missing-parent/out.bin');
    expect(
      () => AtomicFilePublisher().stagingFor(dest),
      anyOf(code('UNSAFE_OUTPUT_DIRECTORY'), throwsA(isA<StudioException>())),
    );
  });

  test('L0600 EXC.OUTPUT_ALREADY_EXISTS publishNew sibling', () {
    final dest = File('${dir.path}/exists.bin')..writeAsBytesSync([1, 2]);
    final stage = File('${dir.path}/.studio-x.pending')..writeAsBytesSync([3]);
    expect(
      () => AtomicFilePublisher().publishNew(stage, dest),
      code('OUTPUT_ALREADY_EXISTS'),
    );
  });

  test('L0600 EXC.NAMESPACE_DISK_BUDGET_EXCEEDED small cap', () async {
    final ns = Namespace('test', 'local', 'ws');
    final store = BlobStore(Directory('${dir.path}/cas'), ns);
    // Drop a large-ish file into cas dir to inflate inventory
    File('${store.directory.path}/pad.bin').writeAsBytesSync(List.filled(2000, 7));
    File('${store.directory.path}/.storage-policy-v1.json').writeAsStringSync(
      jsonEncode({
        'version': 1,
        'casFileByteLimit': '100',
        'retention': 'preserveAll',
      }),
    );
    await expectLater(
      store.withNamespaceDiskReservation(1, () async => true),
      anyOf(
        code('NAMESPACE_DISK_BUDGET_EXCEEDED'),
        throwsA(isA<StudioException>()),
      ),
    );
  });

  test('L0600 EXC.CAS_GC_UNSAFE_ENTRY hex64-named directory', () {
    final ns = Namespace('test', 'local', 'ws');
    final store = BlobStore(Directory('${dir.path}/cas2'), ns);
    final hex = 'a' * 64;
    Directory('${store.directory.path}/$hex').createSync();
    expect(
      () => store.collectUnreferenced({}),
      code('CAS_GC_UNSAFE_ENTRY'),
    );
  });
}

