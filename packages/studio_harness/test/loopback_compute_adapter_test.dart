import 'package:studio_harness/studio_harness.dart';
import 'package:test/test.dart';

void main() {
  test(
    'probe is explicit about the unclaimed physical E2E and store v9 boundary',
    () {
      final reply = handleLoopbackRequest(loopbackProbeRequest());
      requireLoopbackOk(reply, 'probe');
      expect(reply['expectedStoreUserVersion'], 9);
      expect(reply['physicalE2e'], 'PLAY_LAN_PHYSICAL_E2E_UNCLAIMED');
      expect(
        reply['notClaimed'],
        containsAll([
          'physical-device-e2e',
          'xd-010',
          'authenticated-device-transport',
          'direct-rtc',
        ]),
      );
    },
  );

  test('compute runs BuiltinCompute digest-json and refuses unknown schema/handler/input fail-closed', () {
    const payload = {'title': '3platform loopback'};
    final reply = handleLoopbackRequest(
      loopbackComputeRequest(
        handlerId: 'core.digest-json',
        input: {'payload': payload},
      ),
    );
    requireLoopbackOk(reply, 'compute');
    final result = Map<String, Object?>.from(reply['result'] as Map);
    expect(result['sha256'], harnessHash(payload));
    expect(reply['resultHash'], harnessHash(result));
    expect(reply['physicalE2e'], 'PLAY_LAN_PHYSICAL_E2E_UNCLAIMED');

    expect(
      handleLoopbackRequest({
        'schemaVersion': 'other',
        'operation': 'probe',
      })['code'],
      'LOOPBACK_PROTOCOL_VERSION',
    );
    expect(
      handleLoopbackRequest({
        'schemaVersion': loopbackComputeProtocolId,
        'operation': 'open-rtc',
      })['code'],
      'LOOPBACK_OPERATION',
    );
    expect(
      handleLoopbackRequest({
        'schemaVersion': loopbackComputeProtocolId,
        'operation': 'compute',
        'handlerPin': {'id': 'core.shell'},
        'input': {'payload': payload},
      })['code'],
      'HANDLER_NOT_INSTALLED',
    );
    expect(
      handleLoopbackRequest(
        loopbackComputeRequest(handlerId: 'core.digest-json', input: 'nope'),
      )['code'],
      'COMPUTE_INPUT_INVALID',
    );
  });
}
