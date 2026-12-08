import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_store/blob_store.dart';
import 'package:test/test.dart';

/// ADR 0599 — distinct Linux namespace storage policy refuse paths.
Matcher code(String s) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', s));

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('studio-0599-storage-'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  final ns = Namespace('test', 'local', 'ws');

  test('L0599 EXC.STORAGE_POLICY_UNSAFE oversized policy file', () {
    final store = BlobStore(Directory('${dir.path}/cas'), ns);
    File('${store.directory.path}/.storage-policy-v1.json')
      ..writeAsBytesSync(List.filled(5000, 65));
    expect(() => store.namespaceStoragePolicy(), code('STORAGE_POLICY_UNSAFE'));
  });

  test('L0599 EXC.STORAGE_POLICY_UNSAFE policy is directory', () {
    final store = BlobStore(Directory('${dir.path}/casd'), ns);
    Directory('${store.directory.path}/.storage-policy-v1.json').createSync();
    expect(() => store.namespaceStoragePolicy(), code('STORAGE_POLICY_UNSAFE'));
  });

  test('L0599 EXC.STORAGE_POLICY_INVALID bad json shape', () {
    final store = BlobStore(Directory('${dir.path}/cas2'), ns);
    File('${store.directory.path}/.storage-policy-v1.json')
        .writeAsStringSync('{"version":1}');
    expect(() => store.namespaceStoragePolicy(), code('STORAGE_POLICY_INVALID'));
  });

  test('L0599 EXC.STORAGE_POLICY_INVALID bad casFileByteLimit type', () {
    final store = BlobStore(Directory('${dir.path}/cas3'), ns);
    File('${store.directory.path}/.storage-policy-v1.json').writeAsStringSync(
      '{"version":1,"casFileByteLimit":123,"retention":"preserveAll"}',
    );
    expect(() => store.namespaceStoragePolicy(), code('STORAGE_POLICY_INVALID'));
  });

  test('L0599 EXC.STORAGE_POLICY_INVALID retention wrong', () {
    final store = BlobStore(Directory('${dir.path}/cas4'), ns);
    File('${store.directory.path}/.storage-policy-v1.json').writeAsStringSync(
      '{"version":1,"casFileByteLimit":null,"retention":"delete"}',
    );
    expect(() => store.namespaceStoragePolicy(), code('STORAGE_POLICY_INVALID'));
  });

  test('L0599 namespaceInventory returns default policy when empty cas', () {
    final store = BlobStore(Directory('${dir.path}/cas5'), ns);
    final inv = store.namespaceInventory();
    expect(inv['policy'], isA<Map>());
    expect(inv['entries'], isA<int>());
    expect(inv['policy']['retention'], 'preserveAll');
  });

  test('L0599 EXC.STORAGE_INVENTORY_UNSAFE via subdirectory entry', () {
    final store = BlobStore(Directory('${dir.path}/cas6'), ns);
    Directory('${store.directory.path}/unexpected-subdir').createSync();
    final inv = store.namespaceInventory();
    expect(inv['unsafeEntries'], isNotEmpty);
  });
}
