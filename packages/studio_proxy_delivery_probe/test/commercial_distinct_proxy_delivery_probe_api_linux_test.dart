import 'package:studio_proxy_delivery_probe/studio_proxy_delivery_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_proxy_delivery_probe with a real admission fixture.
void main() {
  test('L0607 ProxyDeliveryAdmission constructs', () {
    final a = ProxyDeliveryAdmission();
    expect(a, isNotNull);
  });

  test('L0607 ProxyDeliveryAdmission runtime type name', () {
    expect(ProxyDeliveryAdmission().runtimeType.toString(), contains('Admission'));
  });
}
