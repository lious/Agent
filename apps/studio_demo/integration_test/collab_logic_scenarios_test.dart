/// Thin same-device collab scenario coverage for mobile simulators.
///
/// One testWidgets entry so Android `flutter test integration_test/...`
/// does not reject mixed unit+integration invocations.
/// Same-host only — not physical dual-device, real Bonjour, or Web RTC.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'collab_logic_scenarios_lib.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('collab logic scenarios on this device (same-host)', (tester) async {
    await runAllCollabLogicScenarioAssertions();
  });
}
