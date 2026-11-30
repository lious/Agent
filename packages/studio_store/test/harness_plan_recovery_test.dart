import 'dart:convert';
import 'dart:io';

import 'package:studio_document/studio_document.dart';
import 'package:studio_harness/builtin_compute.dart';
import 'package:studio_harness/studio_harness.dart';
import 'package:studio_harness/testing_fixtures.dart';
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
  late Map<String, Object?> inputs;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('plan-continuation-');
    ns = Namespace('studio', 'local', 'devices');
    session = SessionRef(namespace: ns, id: 'session');
    repo = DocumentRepository.open('${dir.path}/db', ns);
    repo.create(
      ProjectDocument.empty(namespace: ns, projectId: 'p', title: 'p'),
    );
    final data = planFixture(ns);
    data['limits']['maxWallMs'] = '30000';
    inputs = <String, Object?>{
      'a': {
        'payload': {'title': 'same session 🙂'},
      },
      'b': {
        'samples': [0.5, -0.5, 0.5, -0.5],
      },
    };
    for (final raw in data['nodes'] as List) {
      final node = raw as Map<String, dynamic>;
      node['timeoutMs'] = '10000';
      if (node['id'] == 'c') continue;
      node['handlerPin'] = BuiltinCompute.pin(
        node['id'] == 'a' ? 'core.digest-json' : 'core.pcm-rms',
      );
      node['inputRef']['hash'] = harnessHash(inputs[node['id']]);
    }
    plan = HarnessPlan(data);
    repo.registerHarnessPlan(
      session,
      'p',
      plan,
      coordinatorBoot: 'old',
      nowMs: 0,
    );
  });

  tearDown(() {
    repo.close();
    dir.deleteSync(recursive: true);
  });

  TaskLease claim(String nodeId, String boot, String device, int now) =>
      repo.claimHarnessTask(
        session,
        plan.hash,
        nodeId,
        deviceFixture(device, {
          if (nodeId == 'a') 'compute.digest',
          if (nodeId == 'b') 'compute.audio',
          if (nodeId == 'c') 'compute.reduce',
        }),
        PlacementRequirement(),
        coordinatorBoot: boot,
        nowMs: now,
        leaseMs: 5000,
      );

  Future<Map<String, dynamic>> executeWorker(
    String nodeId,
    TaskLease lease,
  ) async {
    final worker = await Process.start(Platform.resolvedExecutable, [
      'run',
      'packages/studio_harness/tool/compute_worker.dart',
    ]);
    worker.stdin.writeln(
      jsonEncode({
        'lease': lease.toJson(),
        'handlerPin': plan.node(nodeId)['handlerPin'],
        'inputRef': plan.node(nodeId)['inputRef'],
        'input': inputs[nodeId],
      }),
    );
    await worker.stdin.close();
    final output = await worker.stdout.transform(utf8.decoder).join();
    final errors = await worker.stderr.transform(utf8.decoder).join();
    expect(await worker.exitCode, 0, reason: errors);
    return jsonDecode(output) as Map<String, dynamic>;
  }

  test('after takeover the original DAG continues: committed work is kept, remaining nodes stay on the pinned plan, old boot is fenced', () async {
    final first = claim('a', 'old', 'worker-a', 0);
    final computed = await executeWorker('a', first);
    repo.finishHarnessTask(
      session,
      first,
      computed['result'],
      coordinatorBoot: 'old',
      nowMs: 100,
    );
    final before = repo.harnessPlanContinuation(
      session,
      plan.hash,
      coordinatorBoot: 'old',
    );
    expect(before['schemaVersion'], 'harness-plan-continuation-1');
    expect(before['planHash'], plan.hash);
    expect(before['committed'], ['a']);
    expect(before['ready'], ['b']);
    expect(before['blocked'], ['c']);
    expect(before['running'], isEmpty);
    expect(before['cancelled'], isEmpty);

    // An in-flight lease on b is fenced by takeover and becomes reclaimable.
    final stale = claim('b', 'old', 'worker-b', 200);
    repo.takeoverHarnessPlan(
      session,
      plan.hash,
      expectedBoot: 'old',
      newBoot: 'new',
      operationId: 'owner-continue',
      unobservedElapsedUpperBoundMs: 200,
    );
    expect(
      () => repo.harnessPlanContinuation(
        session,
        plan.hash,
        coordinatorBoot: 'old',
      ),
      code('COORDINATOR_FENCED'),
    );
    expect(
      () => repo.finishHarnessTask(
        session,
        stale,
        {'rms': 0.5},
        coordinatorBoot: 'old',
        nowMs: 300,
      ),
      code('LEASE_FENCED'),
    );
    expect(
      () => repo.finishHarnessTask(
        session,
        stale,
        {'rms': 0.5},
        coordinatorBoot: 'new',
        nowMs: 0,
      ),
      code('LEASE_FENCED'),
    );

    final mid = repo.harnessPlanContinuation(
      session,
      plan.hash,
      coordinatorBoot: 'new',
    );
    expect(mid['planHash'], plan.hash);
    expect(mid['coordinatorBoot'], 'new');
    expect(mid['committed'], ['a']);
    expect(mid['ready'], ['b']);
    expect(mid['blocked'], ['c']);
    expect(
      repo
          .harnessOutbox(session)
          .where((row) => row['kind'] == 'candidate.ready'),
      hasLength(1),
    );

    // Reclaim b under the new boot with a general (non-digest-only) worker.
    // The previous worker-b slot is quarantined until its old lease would
    // have expired, so a different device continues the original node.
    final retry = claim('b', 'new', 'worker-b2', 0);
    final rms = await executeWorker('b', retry);
    expect(rms['result']['rms'], 0.5);
    repo.finishHarnessTask(
      session,
      retry,
      rms['result'],
      coordinatorBoot: 'new',
      nowMs: 100,
    );
    final afterB = repo.harnessPlanContinuation(
      session,
      plan.hash,
      coordinatorBoot: 'new',
    );
    expect(afterB['committed'], ['a', 'b']);
    expect(afterB['ready'], ['c']);
    expect(afterB['blocked'], isEmpty);

    final reduce = claim('c', 'new', 'worker-c', 200);
    repo.finishHarnessTask(
      session,
      reduce,
      {'reduced': true},
      coordinatorBoot: 'new',
      nowMs: 300,
    );
    final done = repo.harnessPlanContinuation(
      session,
      plan.hash,
      coordinatorBoot: 'new',
    );
    expect(done['committed'], ['a', 'b', 'c']);
    expect(done['ready'], isEmpty);
    expect(done['blocked'], isEmpty);
    expect(
      repo
          .harnessOutbox(session)
          .where((row) => row['kind'] == 'candidate.ready'),
      hasLength(3),
    );
    expect(repo.read('p')!.revision, BigInt.zero);
    expect(repo.harnessStep(session, plan.hash, 'a')!.resultHash, isNotNull);
  });

  test('failed takeover is fail-closed: original boot still continues and committed work is not dropped', () {
    final first = claim('a', 'old', 'worker-a', 0);
    repo.finishHarnessTask(
      session,
      first,
      {
        'payload': {'title': 'same session 🙂'},
      },
      coordinatorBoot: 'old',
      nowMs: 100,
    );
    expect(
      () => repo.takeoverHarnessPlan(
        session,
        plan.hash,
        expectedBoot: 'other',
        newBoot: 'new',
        operationId: 'bad-takeover',
        unobservedElapsedUpperBoundMs: 200,
      ),
      code('COORDINATOR_FENCED'),
    );
    expect(
      () => repo.harnessPlanContinuation(
        session,
        plan.hash,
        coordinatorBoot: 'new',
      ),
      code('COORDINATOR_FENCED'),
    );
    final still = repo.harnessPlanContinuation(
      session,
      plan.hash,
      coordinatorBoot: 'old',
    );
    expect(still['committed'], ['a']);
    expect(still['ready'], ['b']);
    expect(still['blocked'], ['c']);
    expect(repo.harnessStep(session, plan.hash, 'a')!.status, 'committed');
    final second = claim('b', 'old', 'worker-b', 200);
    repo.finishHarnessTask(
      session,
      second,
      {'rms': 0.5},
      coordinatorBoot: 'old',
      nowMs: 300,
    );
    expect(repo.read('p')!.revision, BigInt.zero);
  });

  test('inspect stays available after unknown downtime exhausts the wall budget; new claims fail closed', () {
    final first = claim('a', 'old', 'worker-a', 0);
    repo.finishHarnessTask(
      session,
      first,
      {
        'payload': {'title': 'same session 🙂'},
      },
      coordinatorBoot: 'old',
      nowMs: 100,
    );
    repo.takeoverHarnessPlan(
      session,
      plan.hash,
      expectedBoot: 'old',
      newBoot: 'new',
      operationId: 'exhaust',
    );
    final inspect = repo.harnessPlanContinuation(
      session,
      plan.hash,
      coordinatorBoot: 'new',
    );
    expect(inspect['committed'], ['a']);
    expect(inspect['ready'], ['b']);
    expect(inspect['blocked'], ['c']);
    expect(
      () => claim('b', 'new', 'worker-b', 0),
      code('PLAN_WALL_BUDGET_EXHAUSTED'),
    );
    expect(repo.harnessStep(session, plan.hash, 'a')!.status, 'committed');
    expect(repo.read('p')!.revision, BigInt.zero);
    expect(
      () => repo.harnessPlanContinuation(
        session,
        '0' * 64,
        coordinatorBoot: 'new',
      ),
      code('PLAN_NOT_FOUND'),
    );
  });
}
