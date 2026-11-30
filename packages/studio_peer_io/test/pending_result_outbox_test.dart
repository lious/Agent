import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_harness/studio_harness.dart';
import 'package:studio_harness/builtin_compute.dart';
import 'package:studio_peer_io/pending_result_file.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

Map<String, dynamic> _record(String operationId, {String node = 'digest-0'}) {
  final input = {
        'payload': {'k': 'v'},
      },
      result = BuiltinCompute.execute(
        BuiltinCompute.pin('core.digest-json').cast<String, dynamic>(),
        input,
      ),
      hash = harnessHash(result);
  final lease = TaskLease(
    sessionId: 'session',
    nodeId: node,
    deviceId: 'worker',
    planHash: 'a' * 64,
    inputHash: 'b' * 64,
    coordinatorBoot: 'boot',
    fence: BigInt.one,
    cancelEpoch: BigInt.zero,
    untilMs: 1000,
  );
  return pendingResultRecord(
    sessionId: 'session',
    planHash: 'a' * 64,
    nodeId: node,
    epoch: '1',
    operationId: operationId,
    lease: lease.toJson(),
    result: result,
    resultHash: hash,
  );
}

void main() {
  test('file pending-result outbox survives reopen and only drops after successful finish ack', () async {
    final root = Directory.systemTemp.createTempSync('pending-result-');
    try {
      final first = FilePendingResultOutbox('${root.path}/outbox');
      final record = _record('finish-1');
      first.put(record);
      final key = pendingResultKey(record);
      final reopened = FilePendingResultOutbox('${root.path}/outbox');
      expect(reopened.pending(), hasLength(1));
      expect(pendingResultKey(reopened.pending().single), key);
      await expectLater(
        deliverFilePendingResult(reopened, reopened.pending().single, (
          request,
        ) async {
          expect(request['operation'], 'finish');
          expect(request['id'], 'finish-1');
          throw const StudioException('PEER_UNREACHABLE');
        }),
        code('PEER_UNREACHABLE'),
      );
      expect(reopened.pending(), hasLength(1));
      var sends = 0;
      final receipt = await deliverFilePendingResult(
        reopened,
        reopened.pending().single,
        (request) async {
          sends++;
          return {'resultHash': request['payload']['resultHash']};
        },
      );
      expect(sends, 1);
      expect(receipt['resultHash'], record['resultHash']);
      expect(reopened.pending(), isEmpty);
      expect(FilePendingResultOutbox('${root.path}/outbox').pending(), isEmpty);
    } finally {
      root.deleteSync(recursive: true);
    }
  });

  test('corrupt or conflicting pending-result records fail closed and are not deleted', () {
    final root = Directory.systemTemp.createTempSync('pending-corrupt-');
    try {
      final outbox = FilePendingResultOutbox('${root.path}/outbox');
      final record = _record('finish-ok');
      expect(
        () => pendingResultRecord(
          sessionId: 'session',
          planHash: 'a' * 64,
          nodeId: 'digest-0',
          epoch: '1',
          operationId: 'bad-hash',
          lease: (record['lease'] as Map).cast<String, dynamic>(),
          result: record['result'],
          resultHash: '0' * 64,
        ),
        code('COMPUTE_RESULT_HASH'),
      );
      outbox.put(record);
      final key = pendingResultKey(record);
      File('${root.path}/outbox/$key.json')
          .writeAsStringSync('{"schemaVersion":"nope"}');
      expect(() => outbox.pending(), code('PENDING_RESULT_PROTOCOL'));
      expect(File('${root.path}/outbox/$key.json').existsSync(), isTrue);
    } finally {
      root.deleteSync(recursive: true);
    }
  });
}
