import 'package:flutter_test/flutter_test.dart';
import 'package:studio_android_harness/main.dart';
import 'package:studio_harness/studio_harness.dart';

/// Phase 40 Android commercial paths that do not require a booted emulator.
/// Emulator runtime remains an explicit gap (ADR 0564); APK build is separate.
void main() {
  testWidgets('Android commercial: harness boots and keeps physical E2E unclaimed', (
    tester,
  ) async {
    await tester.pumpWidget(const AndroidHarnessApp());
    expect(
      find.text('physical-e2e-claim: PLAY_LAN_PHYSICAL_E2E_UNCLAIMED'),
      findsOneWidget,
    );
    expect(find.textContaining('local-hash:'), findsOneWidget);
    expect(find.text('loopback-status: idle'), findsOneWidget);
  });

  test('Android commercial: harnessHash stays deterministic for fixture payload', () {
    final a = harnessHash({'title': 'android-harness'});
    final b = harnessHash({'title': 'android-harness'});
    expect(a, b);
    expect(a, isNotEmpty);
  });
}
