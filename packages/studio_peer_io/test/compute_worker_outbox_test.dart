import 'dart:convert';
import 'dart:io';

import 'package:studio_document/studio_document.dart';
import 'package:studio_harness/builtin_compute.dart';
import 'package:studio_harness/studio_harness.dart';
import 'package:studio_harness/testing_fixtures.dart';
import 'package:studio_peer_io/pending_result_file.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  late Directory dir;
  late Namespace ns;
  late SessionRef session;
  late DocumentRepository repo;
  late HarnessPlan plan;
  late Map<String, Object?> input;
  late String outboxPath;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('compute-worker-outbox-');
    outboxPath = '${dir.path}/outbox';
    ns = Namespace('studio', 'local', 'devices');
    session = SessionRef(namespace: ns, id: 'session');
    repo = DocumentRepository.open('${dir.path}/db', ns);
    repo.create(
      ProjectDocument.empty(namespace: ns, projectId: 'p', title: 'p'),
    );
    final data = planFixture(ns);
    data['limits']['maxWallMs'] = '30000';
    input = {
      'payload': {'title': 'general worker outbox'},
    };
    for (final raw in data['nodes'] as List) {
      final node = raw as Map<String, dynamic>;
      node['timeoutMs'] = '10000';
      if (node['id'] != 'a') continue;
      node['handlerPin'] = BuiltinCompute.pin('core.digest-json');
      node['inputRef']['hash'] = harnessHash(input);
    }
    plan = HarnessPlan(data);
    repo.registerHarnessPlan(
      session,
      'p',
      plan,
      coordinatorBoot: 'boot',
      nowMs: 0,
    );
  });

  tearDown(() {
    repo.close();
    dir.deleteSync(recursive: true);
  });

  TaskLease claim() => repo.claimHarnessTask(
    session,
    plan.hash,
    'a',
    deviceFixture('worker-a', {'compute.digest'}),
    PlacementRequirement(),
    coordinatorBoot: 'boot',
    nowMs: 0,
    leaseMs: 5000,
  );

  Future<({int exitCode, String stdout, String stderr})> runWithEnv(
    TaskLease lease, {
    required String? outbox,
  }) async {
    final environment = Map<String, String>.from(Platform.environment);
    if (outbox == null) {
      environment.remove('STUDIO_PENDING_RESULT_OUTBOX');
    } else {
      environment['STUDIO_PENDING_RESULT_OUTBOX'] = outbox;
    }
    final worker = await Process.start(Platform.resolvedExecutable, [
      'run',
      'packages/studio_harness/tool/compute_worker.dart',
    ], environment: environment);
    worker.stdin.writeln(
      jsonEncode({
        'lease': lease.toJson(),
        'handlerPin': plan.node('a')['handlerPin'],
        'inputRef': plan.node('a')['inputRef'],
        'input': input,
      }),
    );
    await worker.stdin.close();
    final stdout = await worker.stdout.transform(utf8.decoder).join();
    final stderr = await worker.stderr.transform(utf8.decoder).join();
    return (exitCode: await worker.exitCode, stdout: stdout, stderr: stderr);
  }

  test('without STUDIO_PENDING_RESULT_OUTBOX the general worker does not write an outbox', () async {
    final lease = claim();
    final ran = await runWithEnv(lease, outbox: null);
    expect(ran.exitCode, 0, reason: ran.stderr);
    final reply = jsonDecode(ran.stdout) as Map<String, dynamic>;
    expect(reply['resultHash'], harnessHash(reply['result']));
    expect(reply.containsKey('pendingResultKey'), isFalse);
    expect(reply.containsKey('redelivered'), isFalse);
    expect(Directory(outboxPath).existsSync(), isFalse);
    repo.finishHarnessTask(
      session,
      lease,
      reply['result'],
      coordinatorBoot: 'boot',
      nowMs: 100,
    );
    expect(repo.read('p')!.revision, BigInt.zero);
  });

  test('general worker persists before finish, redelivers after failed finish, and drops the record only after a successful ACK', () async {
    final lease = claim();
    final first = await runWithEnv(lease, outbox: outboxPath);
    expect(first.exitCode, 0, reason: first.stderr);
    final reply = jsonDecode(first.stdout) as Map<String, dynamic>;
    expect(reply['resultHash'], harnessHash(reply['result']));
    expect(reply['redelivered'], isNull);
    final key = reply['pendingResultKey'] as String;
    final outbox = FilePendingResultOutbox(outboxPath);
    expect(outbox.pending(), hasLength(1));
    expect(pendingResultKey(outbox.pending().single), key);

    // A failed finish must not acknowledge (and must not drop) the record.
    expect(
      () => repo.finishHarnessTask(
        session,
        lease,
        reply['result'],
        coordinatorBoot: 'other',
        nowMs: 100,
      ),
      code('LEASE_FENCED'),
    );
    expect(outbox.pending(), hasLength(1));
    expect(repo.harnessStep(session, plan.hash, 'a')!.status, 'running');

    final second = await runWithEnv(lease, outbox: outboxPath);
    expect(second.exitCode, 0, reason: second.stderr);
    final redelivered = jsonDecode(second.stdout) as Map<String, dynamic>;
    expect(redelivered['redelivered'], isTrue);
    expect(redelivered['resultHash'], reply['resultHash']);
    expect(redelivered['result'], reply['result']);
    expect(redelivered['pendingResultKey'], key);
    expect(outbox.pending(), hasLength(1));

    repo.finishHarnessTask(
      session,
      lease,
      redelivered['result'],
      coordinatorBoot: 'boot',
      nowMs: 100,
    );
    expect(outbox.pending(), hasLength(1));
    outbox.acknowledge(key);
    expect(outbox.pending(), isEmpty);
    expect(FilePendingResultOutbox(outboxPath).pending(), isEmpty);
    expect(repo.harnessStep(session, plan.hash, 'a')!.status, 'committed');
    expect(repo.read('p')!.revision, BigInt.zero);
  });

  test('corrupt pending-result records fail closed and are not deleted by the general worker', () async {
    final lease = claim();
    final first = await runWithEnv(lease, outbox: outboxPath);
    expect(first.exitCode, 0, reason: first.stderr);
    final key =
        (jsonDecode(first.stdout) as Map<String, dynamic>)['pendingResultKey']
            as String;
    final file = File('$outboxPath/$key.json');
    expect(file.existsSync(), isTrue);
    file.writeAsStringSync('{"schemaVersion":"nope"}');
    final outbox = FilePendingResultOutbox(outboxPath);
    expect(() => outbox.pending(), code('PENDING_RESULT_PROTOCOL'));
    expect(file.existsSync(), isTrue);
    final second = await runWithEnv(lease, outbox: outboxPath);
    expect(second.exitCode, isNot(0));
    expect(file.existsSync(), isTrue);
    expect(() => outbox.pending(), code('PENDING_RESULT_PROTOCOL'));
  });
}
