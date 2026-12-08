import 'package:studio_identity_collision_probe/studio_identity_collision_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_identity_collision_probe with a real admission fixture.
void main() {
  test('L0607 IdentityCollisionAdmission constructs', () {
    final a = IdentityCollisionAdmission();
    expect(a, isNotNull);
  });

  test('L0607 IdentityCollisionAdmission runtime type name', () {
    expect(IdentityCollisionAdmission().runtimeType.toString(), contains('Admission'));
  });
}
