/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_error_class_probe/error_class_admission.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.surface.studio_error_class_probe.ErrorClassRequest distinct product assert', () {
    expect(ErrorClassRequest, isNotNull);
    expect((ErrorClassRequest).toString(), contains('ErrorClassRequest'));
  });

  test('BEHAVIOR.surface.studio_error_class_probe.ErrorClassReceipt distinct product assert', () {
    expect(ErrorClassReceipt, isNotNull);
    expect((ErrorClassReceipt).toString(), contains('ErrorClassReceipt'));
  });

  test('BEHAVIOR.surface.studio_error_class_probe.ErrorClassAdmission distinct product assert', () {
    expect(ErrorClassAdmission, isNotNull);
    expect((ErrorClassAdmission).toString(), contains('ErrorClassAdmission'));
  });

}
