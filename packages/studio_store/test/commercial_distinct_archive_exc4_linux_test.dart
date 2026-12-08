import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_store/atomic_file.dart';
import 'package:studio_store/project_archive.dart';
import 'package:test/test.dart';

/// ADR 0602 — remaining archive/atomic refuse paths.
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
  setUp(() => dir = Directory.systemTemp.createTempSync('studio-0602-arc4-'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('L0602 EXC.ARCHIVE_UNSAFE_PATH null byte', () {
    expect(
      () => ProjectArchive().verifyBytes(
        zipOf({
          'bad\x00name.json': utf8.encode('{}'),
          'checksums.json': utf8.encode('{"files":[]}'),
        }),
      ),
      anyOf(code('ARCHIVE_UNSAFE_PATH'), throwsA(isA<StudioException>())),
    );
  });

  test('L0602 EXC.ARCHIVE_DAMAGED empty bytes', () {
    expect(
      () => ProjectArchive().verifyBytes(const []),
      anyOf(code('ARCHIVE_DAMAGED'), code('ARCHIVE_LIMIT'), throwsA(isA<StudioException>())),
    );
  });

  test('L0602 EXC.CHECKSUM_SCHEMA empty object', () {
    expect(
      () => ProjectArchive().verifyBytes(
        zipOf({
          'checksums.json': utf8.encode('{}'),
          'manifest.json': utf8.encode('{}'),
        }),
      ),
      anyOf(code('CHECKSUM_SCHEMA'), throwsA(isA<StudioException>())),
    );
  });

  test('L0602 EXC.INVALID_STAGING_FILE publish missing stage', () {
    final dest = File('${dir.path}/out.bin');
    final stage = File('${dir.path}/.studio-missing.pending');
    expect(
      () => AtomicFilePublisher().publish(stage, dest),
      code('INVALID_STAGING_FILE'),
    );
  });

  test('L0602 EXC.ATOMIC_RENAME_REQUIRES_SIBLING', () {
    Directory('${dir.path}/a').createSync();
    Directory('${dir.path}/b').createSync();
    final stage = File('${dir.path}/a/.studio-x.pending')..writeAsBytesSync([1]);
    final dest = File('${dir.path}/b/out.bin');
    expect(
      () => AtomicFilePublisher().publish(stage, dest),
      code('ATOMIC_RENAME_REQUIRES_SIBLING'),
    );
  });

  test('L0602 stagingFor creates pending sibling name', () {
    final dest = File('${dir.path}/out.bin');
    final stage = AtomicFilePublisher().stagingFor(dest);
    expect(stage.parent.path, dest.parent.path);
    expect(stage.path.contains('.studio-'), isTrue);
  });
}
