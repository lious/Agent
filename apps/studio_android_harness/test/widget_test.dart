import 'package:flutter_test/flutter_test.dart';
import 'package:studio_android_harness/main.dart';
import 'package:studio_harness/studio_harness.dart';

void main() {
  testWidgets('shows local BuiltinCompute digest and unclaimed physical E2E', (
    tester,
  ) async {
    await tester.pumpWidget(const AndroidHarnessApp());
    final expected = harnessHash({'title': 'android-harness'});
    expect(find.text('local-hash: $expected'), findsOneWidget);
    expect(
      find.text('physical-e2e-claim: PLAY_LAN_PHYSICAL_E2E_UNCLAIMED'),
      findsOneWidget,
    );
    expect(find.text('loopback-status: idle'), findsOneWidget);
  });
}
