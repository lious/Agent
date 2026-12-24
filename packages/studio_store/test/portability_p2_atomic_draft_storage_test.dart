import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:studio_store/atomic_draft_storage.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studio_p2_atomic_draft_');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('writes atomically via unique staging file, flush, rename, and dir fsync', () async {
    final target = File(p.join(dir.path, 'drafts.json'));
    final store = AtomicDraftFileStore(target.path);

    await store.write(jsonEncode({'schema': 1, 'drafts': [], 'v': 1}));
    expect(target.existsSync(), isTrue);
    expect(jsonDecode(await store.read() ?? '')['v'], 1);

    await store.write(jsonEncode({'schema': 1, 'drafts': [], 'v': 2}));
    expect(jsonDecode(await store.read() ?? '')['v'], 2);

    // Backup holds previous valid version and no .pending staging files remain.
    final bak = File('${target.path}.bak');
    expect(bak.existsSync(), isTrue);
    expect(jsonDecode(bak.readAsStringSync())['v'], 1);

    final leftovers = dir
        .listSync()
        .where((e) => p.basename(e.path).endsWith('.pending'))
        .toList();
    expect(leftovers, isEmpty);
  });

  test('cleanupOrphanedStaging removes only .studio-*.pending files', () {
    final target = File(p.join(dir.path, 'drafts.json'));
    final orphan1 = File(p.join(dir.path, '.studio-0194-orphan-1.pending'))
      ..writeAsStringSync('partial');
    final orphan2 = File(p.join(dir.path, '.studio-0194-orphan-2.pending'))
      ..writeAsStringSync('partial');
    final unrelated = File(p.join(dir.path, 'user-notes.pending'))
      ..writeAsStringSync('keep me');

    final store = AtomicDraftFileStore(target.path);
    final removed = store.cleanupOrphanedStaging();

    expect(removed, 2);
    expect(orphan1.existsSync(), isFalse);
    expect(orphan2.existsSync(), isFalse);
    expect(unrelated.existsSync(), isTrue);
  });

  test('recovers from valid backup when primary drafts.json is corrupted without overwriting primary', () async {
    final target = File(p.join(dir.path, 'drafts.json'));
    final store = AtomicDraftFileStore(target.path);

    final v1 = jsonEncode({'schema': 1, 'drafts': [{'id': 'd1', 'title': 'Old'}]});
    final v2 = jsonEncode({'schema': 1, 'drafts': [{'id': 'd1', 'title': 'New'}]});
    await store.write(v1);
    await store.write(v2);

    // Simulate external corruption of primary file.
    target.writeAsStringSync('{"schema": 1, "drafts": [CORRUPTED');

    final recovered = await store.readWithRecovery();
    expect(recovered.recoveredFromBackup, isTrue);
    expect(recovered.warning, isNotNull);
    expect(recovered.content, v1);
    // Primary file was NOT silently overwritten.
    expect(target.readAsStringSync(), contains('CORRUPTED'));
  });

  test('SIGKILL during staging write preserves previous complete version and cleans orphan', () async {
    final target = File(p.join(dir.path, 'drafts.json'));
    final store = AtomicDraftFileStore(target.path);
    final v1 = jsonEncode({'schema': 1, 'drafts': [{'id': 'd1', 'title': 'Stable-V1'}]});
    await store.write(v1);

    // Spawn a child Dart process that creates a staging file, writes partial bytes,
    // prints READY, and sleeps until SIGKILLed before rename.
    final helper = File(p.join(dir.path, 'crash_writer.dart'))
      ..writeAsStringSync(r'''
import 'dart:io';
void main(List<String> args) {
  final dir = args[0];
  final stage = File('$dir/.studio-crash-test.pending');
  stage.writeAsStringSync('{"schema":1,"drafts":[{"id":"partial', flush: true);
  stdout.writeln('STAGED');
  sleep(const Duration(seconds: 30));
}
''');

    final proc = await Process.start('dart', ['run', helper.path, dir.path]);
    final firstLine = await proc.stdout.transform(utf8.decoder).first;
    expect(firstLine.trim(), 'STAGED');
    proc.kill(ProcessSignal.sigkill);
    await proc.exitCode;

    // Crashed staging file exists before startup recovery.
    expect(File(p.join(dir.path, '.studio-crash-test.pending')).existsSync(), isTrue);

    // Startup readWithRecovery preserves intact v1 and automatically cleans orphan.
    final result = await store.readWithRecovery();
    expect(result.recoveredFromBackup, isFalse);
    expect(result.content, v1);
    expect(File(p.join(dir.path, '.studio-crash-test.pending')).existsSync(), isFalse);
  });
}
