import 'package:studio_contracts/studio_contracts.dart';

import 'builtin_compute.dart';
import 'device_scheduler.dart';

/// Line-delimited JSON protocol for the same-box 3-platform loopback
/// compute adapter.
///
/// This is a local development/test adapter, not authenticated device
/// transport, not a substitute for mTLS peer sessions, and not a
/// physical-device or XD-010 claim. Direct RTC is not used or retried.
const loopbackComputeProtocolId = 'studio-3platform-loopback-1';
const loopbackComputeDefaultPort = 18765;
const loopbackPhysicalE2eUnclaimed = 'PLAY_LAN_PHYSICAL_E2E_UNCLAIMED';
const loopbackExpectedStoreUserVersion = 9;

const _allowedHandlers = {'core.digest-json', 'core.pcm-rms'};

Map<String, Object?> loopbackProbeRequest() => {
  'schemaVersion': loopbackComputeProtocolId,
  'operation': 'probe',
};

Map<String, Object?> loopbackComputeRequest({
  required String handlerId,
  required Object? input,
}) => {
  'schemaVersion': loopbackComputeProtocolId,
  'operation': 'compute',
  'handlerPin': BuiltinCompute.pin(handlerId),
  'input': input,
};

Map<String, Object?> loopbackErrorReply(String code) => {
  'schemaVersion': loopbackComputeProtocolId,
  'ok': false,
  'code': code,
  'adapter': 'loopback-dev-not-transport',
  'physicalE2e': loopbackPhysicalE2eUnclaimed,
};

Map<String, Object?> loopbackProbeReply() => {
  'schemaVersion': loopbackComputeProtocolId,
  'ok': true,
  'operation': 'probe',
  'adapter': 'loopback-dev-not-transport',
  'physicalE2e': loopbackPhysicalE2eUnclaimed,
  'expectedStoreUserVersion': loopbackExpectedStoreUserVersion,
  'notClaimed': const [
    'physical-device-e2e',
    'xd-010',
    'authenticated-device-transport',
    'direct-rtc',
  ],
};

Map<String, Object?> handleLoopbackRequest(Object? raw) {
  if (raw is! Map) return loopbackErrorReply('LOOPBACK_SCHEMA');
  final request = Map<String, Object?>.from(raw);
  if (request['schemaVersion'] != loopbackComputeProtocolId) {
    return loopbackErrorReply('LOOPBACK_PROTOCOL_VERSION');
  }
  final operation = request['operation'];
  if (operation == 'probe') {
    if (request.keys.toSet().difference({
      'schemaVersion',
      'operation',
    }).isNotEmpty) {
      return loopbackErrorReply('LOOPBACK_SCHEMA');
    }
    return loopbackProbeReply();
  }
  if (operation != 'compute') {
    return loopbackErrorReply('LOOPBACK_OPERATION');
  }
  final pin = request['handlerPin'];
  final input = request['input'];
  if (pin is! Map || !request.containsKey('input')) {
    return loopbackErrorReply('LOOPBACK_SCHEMA');
  }
  final handler = Map<String, dynamic>.from(pin);
  final id = handler['id'];
  if (id is! String || !_allowedHandlers.contains(id)) {
    return loopbackErrorReply('HANDLER_NOT_INSTALLED');
  }
  try {
    final result = BuiltinCompute.execute(handler, input);
    BuiltinCompute.validateResult(id, result);
    return {
      'schemaVersion': loopbackComputeProtocolId,
      'ok': true,
      'operation': 'compute',
      'handlerId': id,
      'result': result,
      'resultHash': harnessHash(result),
      'adapter': 'loopback-dev-not-transport',
      'physicalE2e': loopbackPhysicalE2eUnclaimed,
    };
  } on StudioException catch (error) {
    return loopbackErrorReply(error.code);
  }
}

void requireLoopbackOk(Map<String, Object?> reply, String operation) {
  if (reply['schemaVersion'] != loopbackComputeProtocolId ||
      reply['ok'] != true ||
      reply['operation'] != operation ||
      reply['adapter'] != 'loopback-dev-not-transport' ||
      reply['physicalE2e'] != loopbackPhysicalE2eUnclaimed) {
    throw const StudioException('LOOPBACK_REPLY');
  }
}
