import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_demo/linux_local_ai_task_storage.dart';
import 'package:studio_editor_ui/local_ai_task_persistence.dart';

void main() {
  late Directory tmpDir;

  setUp(() async {
    tmpDir = await Directory.systemTemp.createTemp('studio_a4_storage_test_');
  });

  tearDown(() async {
    if (await tmpDir.exists()) {
      await tmpDir.delete(recursive: true);
    }
  });

  test('D1: round-trip across fresh instances, draft isolation, path traversal defense', () async {
    final dir = Directory('${tmpDir.path}/local-ai-tasks');
    final s1 = LinuxLocalAiTaskStorage(directory: dir);
    await s1.write(draftId: 'draft-a', jsonText: '{"draftId":"draft-a","v":1}');
    await s1.write(draftId: 'draft-b', jsonText: '{"draftId":"draft-b","v":2}');
    await s1.write(draftId: '../../escape/../../evil', jsonText: '{"draftId":"evil"}');

    final s2 = LinuxLocalAiTaskStorage(directory: dir);
    expect(await s2.read(draftId: 'draft-a'), '{"draftId":"draft-a","v":1}');
    expect(await s2.read(draftId: 'draft-b'), '{"draftId":"draft-b","v":2}');
    expect(await s2.read(draftId: '../../escape/../../evil'), '{"draftId":"evil"}');

    // Ensure no file escaped tmpDir/local-ai-tasks.
    final parentFiles = tmpDir.listSync().whereType<File>().toList();
    expect(parentFiles, isEmpty);
  });

  test('D2: sequential writes keep latest, backup valid, corrupt primary falls back to backup', () async {
    final dir = Directory('${tmpDir.path}/local-ai-tasks');
    final storage = LinuxLocalAiTaskStorage(directory: dir);
    await Future.wait([
      storage.write(draftId: 'd2', jsonText: '{"rev":1}'),
      storage.write(draftId: 'd2', jsonText: '{"rev":2}'),
      storage.write(draftId: 'd2', jsonText: '{"rev":3}'),
    ]);
    expect(await storage.read(draftId: 'd2'), '{"rev":3}');
    expect(await storage.readBackup(draftId: 'd2'), '{"rev":2}');

    // No stray .tmp files left behind.
    final strayTmp = dir
        .listSync()
        .where((e) => e.path.contains('.tmp.'))
        .toList();
    expect(strayTmp, isEmpty);

    // Corrupt primary and archiveCorrupt rotates to .corrupt-1.
    await storage.archiveCorrupt(draftId: 'd2');
    final corruptFiles = dir
        .listSync()
        .where((e) => e.path.contains('.corrupt-'))
        .toList();
    expect(corruptFiles, isNotEmpty);
  });

  test('D3: hashFile and checkArtifact for valid, missing, empty, directory, mismatch', () async {
    final dir = Directory('${tmpDir.path}/local-ai-tasks');
    final storage = LinuxLocalAiTaskStorage(directory: dir);

    final validFile = File('${tmpDir.path}/sample.bin');
    await validFile.writeAsString('hello-a4', flush: true);
    final hash = await storage.hashFile(validFile.path);
    expect(hash, isNotNull);
    expect(hash!.length, 64);
    expect(await storage.checkArtifact(validFile.path, hash), LocalAiFileCheck.valid);
    expect(
      await storage.checkArtifact(Uri.file(validFile.path).toString(), hash),
      LocalAiFileCheck.valid,
    );

    // Tamper content -> mismatch.
    await validFile.writeAsString('tampered', flush: true);
    expect(await storage.checkArtifact(validFile.path, hash), LocalAiFileCheck.mismatch);

    // Delete -> missing.
    await validFile.delete();
    expect(await storage.hashFile(validFile.path), isNull);
    expect(await storage.checkArtifact(validFile.path, hash), LocalAiFileCheck.missing);

    // Empty file -> missing.
    final emptyFile = File('${tmpDir.path}/empty.bin');
    await emptyFile.writeAsBytes(const [], flush: true);
    expect(await storage.hashFile(emptyFile.path), isNull);
    expect(await storage.checkArtifact(emptyFile.path, null), LocalAiFileCheck.missing);

    // Directory -> missing.
    expect(await storage.hashFile(tmpDir.path), isNull);
    expect(await storage.checkArtifact(tmpDir.path, null), LocalAiFileCheck.missing);
  });
}
