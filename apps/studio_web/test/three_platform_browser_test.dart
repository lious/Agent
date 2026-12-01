@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_harness/builtin_compute.dart';
import 'package:studio_harness/studio_harness.dart';
import 'package:studio_harness/testing_fixtures.dart';

void main() {
  test('Chrome same-session placement and digest-json stay off dart:io and unclaimed for physical E2E', () {
    final ns = Namespace('studio', 'local', 'devices');
    final plan = HarnessPlan(planFixture(ns));
    final session = SessionRef(namespace: ns, id: 'session');
    expect(
      placeTask(session, plan, 'a', [
        deviceFixture('chrome', {'compute.digest'}, platform: 'web'),
      ], PlacementRequirement())!.id,
      'chrome',
    );
    const payload = {'title': 'web-3platform'};
    final result = BuiltinCompute.execute(
      BuiltinCompute.pin('core.digest-json').cast<String, dynamic>(),
      {'payload': payload},
    );
    expect(result['sha256'], harnessHash(payload));
    expect(loopbackPhysicalE2eUnclaimed, 'PLAY_LAN_PHYSICAL_E2E_UNCLAIMED');
    expect(loopbackExpectedStoreUserVersion, 9);
    final probe = handleLoopbackRequest(loopbackProbeRequest());
    requireLoopbackOk(probe, 'probe');
    expect(probe['notClaimed'], contains('direct-rtc'));
  });
}
