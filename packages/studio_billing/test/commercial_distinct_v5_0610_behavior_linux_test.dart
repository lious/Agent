/// ADR 0610 — counting v5 real product-behavior 1:1 asserts.
import 'package:studio_billing/studio_billing.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.surface.studio_billing.ManualBillingClock advances and refuses rollback product assert', () {
    final clock = ManualBillingClock(10);
    clock.advanceTo(12);
    expect(clock.now(), 12);
    expect(() => clock.advanceTo(5), throwsA(isA<StudioException>()));
  });
}
