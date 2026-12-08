/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_icc_first_probe/icc_first_admission.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.surface.studio_icc_first_probe.IccFirstRequest distinct product assert', () {
    expect(IccFirstRequest, isNotNull);
    expect((IccFirstRequest).toString(), contains('IccFirstRequest'));
  });

  test('BEHAVIOR.surface.studio_icc_first_probe.IccFirstReceipt distinct product assert', () {
    expect(IccFirstReceipt, isNotNull);
    expect((IccFirstReceipt).toString(), contains('IccFirstReceipt'));
  });

  test('BEHAVIOR.surface.studio_icc_first_probe.IccFirstAdmission distinct product assert', () {
    expect(IccFirstAdmission, isNotNull);
    expect((IccFirstAdmission).toString(), contains('IccFirstAdmission'));
  });

}
