import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';

import 'device_scheduler.dart';

const pendingResultSchema = 'pending-result-1';

/// Worker-local pending finish record. This is not a grant, lease or
/// coordinator receipt; it only prevents dropping a computed result before the
/// coordinator acknowledges the original finish.
String pendingResultKey(Map<String, dynamic> record) {
  validatePendingResult(record);
  return harnessHash({
    'sessionId': record['sessionId'],
    'planHash': record['planHash'],
    'nodeId': record['nodeId'],
    'epoch': record['epoch'],
    'fence': (record['lease'] as Map)['fence'],
  });
}

Map<String, dynamic> pendingResultRecord({
  required String sessionId,
  required String planHash,
  required String nodeId,
  required String epoch,
  required String operationId,
  required Map<String, dynamic> lease,
  required Object? result,
  required String resultHash,
}) {
  final record = <String, dynamic>{
    'schemaVersion': pendingResultSchema,
    'sessionId': sessionId,
    'planHash': planHash,
    'nodeId': nodeId,
    'epoch': epoch,
    'operationId': operationId,
    'lease': lease,
    'result': result,
    'resultHash': resultHash,
  };
  validatePendingResult(record);
  return record;
}

void validatePendingResult(Map<String, dynamic> record) {
  const fields = {
    'schemaVersion',
    'sessionId',
    'planHash',
    'nodeId',
    'epoch',
    'operationId',
    'lease',
    'result',
    'resultHash',
  };
  if (record.length != fields.length ||
      !record.keys.toSet().containsAll(fields) ||
      record['schemaVersion'] != pendingResultSchema) {
    throw const StudioException('PENDING_RESULT_PROTOCOL');
  }
  requireId(record['sessionId'] as String);
  requireId(record['nodeId'] as String);
  requireId(record['epoch'] as String);
  requireId(record['operationId'] as String);
  for (final value in [record['planHash'], record['resultHash']]) {
    if (value is! String || !RegExp(r'^[a-f0-9]{64}$').hasMatch(value)) {
      throw const StudioException('HARNESS_HASH');
    }
  }
  if (harnessHash(record['result']) != record['resultHash']) {
    throw const StudioException('COMPUTE_RESULT_HASH');
  }
  final lease = taskLeaseFromJson(
    Map<String, dynamic>.from(record['lease'] as Map),
  );
  if (lease.sessionId != record['sessionId'] ||
      lease.planHash != record['planHash'] ||
      lease.nodeId != record['nodeId']) {
    throw const StudioException('LEASE_FENCED');
  }
  if (utf8.encode(jsonEncode(record)).length > 16384) {
    throw const StudioException('PENDING_RESULT_LIMIT');
  }
}

Map<String, dynamic> pendingResultFinishRequest(Map<String, dynamic> record) {
  validatePendingResult(record);
  return {
    'schemaVersion': '1.0.0',
    'id': record['operationId'],
    'sessionId': record['sessionId'],
    'planHash': record['planHash'],
    'epoch': record['epoch'],
    'nodeId': record['nodeId'],
    'operation': 'finish',
    'payload': {
      'lease': record['lease'],
      'result': record['result'],
      'resultHash': record['resultHash'],
    },
  };
}
