import 'dart:convert';
import 'dart:io';

import 'package:studio_harness/builtin_compute.dart';
import 'package:studio_harness/studio_harness.dart';
// File outbox lives in studio_peer_io (dart:io). This tool is launched from
// the workspace root; studio_harness cannot depend on studio_peer_io without
// a package cycle. Outbox stays opt-in via STUDIO_PENDING_RESULT_OUTBOX.
// ignore: depend_on_referenced_packages
import 'package:studio_peer_io/pending_result_file.dart';

Future<void> main() async {
  // STDIO is a local test/development adapter, not authenticated device transport.
  final line = await stdin
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .first;
  if (line.length > 4 * 1024 * 1024) throw StateError('COMPUTE_INPUT_LIMIT');
  final request = jsonDecode(line) as Map<String, dynamic>,
      lease = taskLeaseFromJson(request['lease'] as Map<String, dynamic>),
      ref = request['inputRef'] as Map<String, dynamic>;
  if (harnessHash(ref) != lease.inputHash ||
      harnessHash(request['input']) != ref['hash']) {
    throw StateError('COMPUTE_INPUT_HASH_MISMATCH');
  }
  final outboxPath = Platform.environment['STUDIO_PENDING_RESULT_OUTBOX'];
  final outbox = outboxPath == null
      ? null
      : FilePendingResultOutbox(outboxPath);
  final epoch = (request['epoch'] as String?) ?? lease.coordinatorBoot;

  Map<String, dynamic> reply({
    required Object? result,
    required String resultHash,
    String? pendingKey,
    bool redelivered = false,
  }) => {
    'result': result,
    'resultHash': resultHash,
    'nodeId': lease.nodeId,
    'deviceId': lease.deviceId,
    'workerPid': pid,
    'pendingResultKey': ?pendingKey,
    if (redelivered) 'redelivered': true,
  };

  if (outbox != null) {
    // Corrupt records throw and are not deleted (fail-closed).
    final pending = outbox.pending().where(
      (record) =>
          record['sessionId'] == lease.sessionId &&
          record['planHash'] == lease.planHash &&
          record['nodeId'] == lease.nodeId &&
          record['epoch'] == epoch &&
          (record['lease'] as Map)['fence'] == lease.fence.toString(),
    );
    if (pending.isNotEmpty) {
      final record = pending.first;
      stdout.writeln(
        jsonEncode(
          reply(
            result: record['result'],
            resultHash: record['resultHash'] as String,
            pendingKey: pendingResultKey(record),
            redelivered: true,
          ),
        ),
      );
      return;
    }
  }

  final result = BuiltinCompute.execute(
    request['handlerPin'] as Map<String, dynamic>,
    request['input'],
  );
  final resultHash = harnessHash(result);
  String? pendingKey;
  if (outbox != null) {
    final operationId =
        (request['operationId'] as String?) ??
        'compute.${lease.nodeId}.${lease.fence}';
    final record = pendingResultRecord(
      sessionId: lease.sessionId,
      planHash: lease.planHash,
      nodeId: lease.nodeId,
      epoch: epoch,
      operationId: operationId,
      lease: Map<String, dynamic>.from(lease.toJson()),
      result: result,
      resultHash: resultHash,
    );
    outbox.put(record);
    pendingKey = pendingResultKey(record);
  }
  stdout.writeln(
    jsonEncode(
      reply(result: result, resultHash: resultHash, pendingKey: pendingKey),
    ),
  );
}
