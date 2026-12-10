/// Thin same-device collab scenario coverage for mobile simulators.
///
/// Runs on iOS Simulator / Android Emulator via
/// `flutter test integration_test/collab_logic_scenarios_test.dart -d <device>`.
/// Same-host two logical peers only — not physical dual-device, not real
/// Bonjour multicast, not Web RTC. Does not change product logic.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'collab_logic_scenarios_lib.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  registerCollabLogicScenarios();
}
