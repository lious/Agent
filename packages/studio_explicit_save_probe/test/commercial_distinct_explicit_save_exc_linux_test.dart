import 'package:studio_explicit_save_probe/studio_explicit_save_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — ExplicitSaveAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = ExplicitSaveAdmission();

  test('L0604 EXC.EXPLICIT_SAVE_MODE_UNKNOWN', () {
    expect(
      () => a.admit(const ExplicitSaveRequest(
        mode: 'nope',
      )),
      code('EXPLICIT_SAVE_MODE_UNKNOWN'),
    );
  });

  test('L0604 EXC.EXPLICIT_SAVE_RECEIPT_REQUIRED', () {
    expect(
      () => a.admit(const ExplicitSaveRequest(
        mode: 'saveManaged', checkpointWritten: true, explicitSaveReceiptWritten: false,
      )),
      code('EXPLICIT_SAVE_RECEIPT_REQUIRED'),
    );
  });

  test('L0604 EXC.UNBOUND_STUDIOPROJ_NOT_IMPLIED', () {
    expect(
      () => a.admit(const ExplicitSaveRequest(
        mode: 'saveManaged', checkpointWritten: true, explicitSaveReceiptWritten: true, claimsExternalFileWritten: true,
      )),
      code('UNBOUND_STUDIOPROJ_NOT_IMPLIED'),
    );
  });

  test('L0604 EXC.EXTERNAL_BINDING_REQUIRED', () {
    expect(
      () => a.admit(const ExplicitSaveRequest(
        mode: 'saveBoundPackage', boundToExternalFile: false, claimsExternalFileWritten: true,
      )),
      code('EXTERNAL_BINDING_REQUIRED'),
    );
  });

  test('L0604 EXC.STORAGE_PORT_RECEIPT_REQUIRED', () {
    expect(
      () => a.admit(const ExplicitSaveRequest(
        mode: 'saveBoundPackage', boundToExternalFile: true, claimsBoundSuccess: true, storagePortReceipt: false,
      )),
      code('STORAGE_PORT_RECEIPT_REQUIRED'),
    );
  });

  test('L0604 ExplicitSaveAdmission happy managed', () {
    final r = a.admit(const ExplicitSaveRequest(
      mode: 'saveManaged', checkpointWritten: true, explicitSaveReceiptWritten: true,
    ));
    expect(r, isNotNull);
  });

}
