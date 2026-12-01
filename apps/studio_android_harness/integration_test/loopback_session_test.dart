import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_android_harness/main.dart';
import 'package:studio_harness/studio_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'adb-reversed loopback probe and digest match local BuiltinCompute',
    (tester) async {
      await tester.pumpWidget(const AndroidHarnessApp());
      await tester.pumpAndSettle();
      final expected = harnessHash({'title': 'android-harness'});
      expect(find.text('local-hash: $expected'), findsOneWidget);
      await tester.tap(find.byKey(const Key('ping-loopback')));
      for (
        var i = 0;
        i < 80 && find.text('loopback-status: ok').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      expect(find.text('loopback-status: ok'), findsOneWidget);
      expect(find.text('loopback-hash: $expected'), findsOneWidget);
      expect(
        find.text('physical-e2e-claim: $loopbackPhysicalE2eUnclaimed'),
        findsOneWidget,
      );
    },
  );
}
