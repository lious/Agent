import 'dart:io';
import 'dart:typed_data';

import 'package:studio_assets/studio_assets.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0599 — distinct Linux CharacterLibraryStore CAS refuse paths.
Matcher code(String s) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', s));

void main() {
  late Directory dir;
  late CharacterLibraryStore store;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio-0599-cas-');
    store = CharacterLibraryStore.open(
      dir.path,
      Namespace('test', 'local', 'ws'),
    );
  });
  tearDown(() {
    store.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('L0599 EXC.INVALID_HASH putCas bad format', () {
    expect(() => store.putCas('not-a-hash', [1]), code('INVALID_HASH'));
  });

  test('L0599 EXC.BLOB_HASH_MISMATCH putCas wrong digest', () {
    final bytes = Uint8List.fromList([1, 2, 3]);
    final wrong = 'sha256:${'0' * 64}';
    expect(() => store.putCas(wrong, bytes), code('BLOB_HASH_MISMATCH'));
  });

  test('L0599 EXC.RESOURCE_MISSING readCas absent', () {
    final hash = rawBytesHash([9, 9, 9]);
    expect(() => store.readCas(hash), code('RESOURCE_MISSING'));
  });

  test('L0599 EXC.CAS_CORRUPT readCas after bit flip', () {
    final bytes = Uint8List.fromList([4, 5, 6, 7]);
    final hash = rawBytesHash(bytes);
    store.putCas(hash, bytes);
    final file = File('${dir.path}/cas/${hash.substring('sha256:'.length)}');
    expect(file.existsSync(), isTrue);
    final corrupted = file.readAsBytesSync();
    corrupted[0] = (corrupted[0] + 1) & 0xff;
    file.writeAsBytesSync(corrupted);
    expect(() => store.readCas(hash), code('CAS_CORRUPT'));
  });

  test('L0599 EXC.CAS_CORRUPT putCas when existing file corrupt', () {
    final bytes = Uint8List.fromList([1, 1, 1]);
    final hash = rawBytesHash(bytes);
    store.putCas(hash, bytes);
    final file = File('${dir.path}/cas/${hash.substring('sha256:'.length)}');
    file.writeAsBytesSync([9, 9, 9]);
    expect(() => store.putCas(hash, bytes), code('CAS_CORRUPT'));
  });
}
