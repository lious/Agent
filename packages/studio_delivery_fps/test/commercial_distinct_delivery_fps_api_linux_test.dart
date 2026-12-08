import 'package:studio_delivery_fps/studio_delivery_fps.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_delivery_fps with a real admission fixture.
void main() {
  test('L0607 DeliveryFpsAdmission constructs', () {
    final a = DeliveryFpsAdmission();
    expect(a, isNotNull);
  });

  test('L0607 DeliveryFpsAdmission runtime type name', () {
    expect(DeliveryFpsAdmission().runtimeType.toString(), contains('Admission'));
  });
}
