import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_rotation_once_probe/studio_rotation_once_probe.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = RotationOnceAdmission();
  test('L0604 EXC.ROTATION_APPLIED_TWICE', () {
    expect(
      () => a.admit(const RotationOnceRequest(
        applyDisplayMatrix: true,
        applyBakedPixelRotation: true,
      )),
      code('ROTATION_APPLIED_TWICE'),
    );
  });
  test('L0604 RotationOnceAdmission display matrix once', () {
    final r = a.admit(const RotationOnceRequest(
      applyDisplayMatrix: true,
      applyBakedPixelRotation: false,
    ));
    expect(r.containerRotationAppliedOnce, isTrue);
  });
  test('L0604 RotationOnceAdmission user transform only', () {
    final r = a.admit(const RotationOnceRequest(
      applyDisplayMatrix: false,
      applyBakedPixelRotation: false,
      userTransformRotationDeg: 90,
    ));
    expect(r.userTransformRotationDeg, 90);
  });
}
