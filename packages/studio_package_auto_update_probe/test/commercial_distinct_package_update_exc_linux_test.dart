import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_package_auto_update_probe/studio_package_auto_update_probe.dart';
import 'package:test/test.dart';

/// ADR 0603 — PackageAutoUpdateAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = PackageAutoUpdateAdmission();

  test('L0603 EXC.PACKAGE_TARGET_UNKNOWN', () {
    expect(
      () => a.admit(const PackageAutoUpdateRequest(targetKind: 'usbStick')),
      code('PACKAGE_TARGET_UNKNOWN'),
    );
  });

  test('L0603 EXC.TARGET_NOT_PLAIN_FILE assumed path on provider', () {
    expect(
      () => a.admit(const PackageAutoUpdateRequest(
        targetKind: 'providerNetwork',
        assumedFilePathMeansNoUpload: true,
        localSaveDisclosed: true,
        pendingExternalUpdateDisclosed: true,
      )),
      code('TARGET_NOT_PLAIN_FILE'),
    );
  });

  test('L0603 EXC.PROVIDER_AUTO_OVERWRITE_FORBIDDEN background', () {
    expect(
      () => a.admit(const PackageAutoUpdateRequest(
        targetKind: 'osSyncHosted',
        backgroundAutoOverwrite: true,
        localSaveDisclosed: true,
        pendingExternalUpdateDisclosed: true,
      )),
      code('PROVIDER_AUTO_OVERWRITE_FORBIDDEN'),
    );
  });

  test('L0603 EXC.PROVIDER_AUTO_OVERWRITE_FORBIDDEN external auto', () {
    expect(
      () => a.admit(const PackageAutoUpdateRequest(
        targetKind: 'unknown',
        externalPackageAuto: true,
      )),
      code('PROVIDER_AUTO_OVERWRITE_FORBIDDEN'),
    );
  });

  test('L0603 EXC.PACKAGE_UPDATE_DISCLOSURE_REQUIRED', () {
    expect(
      () => a.admit(const PackageAutoUpdateRequest(
        targetKind: 'authorizedLocal',
        externalPackageAuto: false,
        localSaveDisclosed: false,
        pendingExternalUpdateDisclosed: false,
      )),
      code('PACKAGE_UPDATE_DISCLOSURE_REQUIRED'),
    );
  });

  test('L0603 EXC.CAS_ORIGINAL_RECOPY_FORBIDDEN', () {
    expect(
      () => a.admit(const PackageAutoUpdateRequest(
        targetKind: 'authorizedLocal',
        externalPackageAuto: true,
        recopiesCasOriginals: true,
      )),
      code('CAS_ORIGINAL_RECOPY_FORBIDDEN'),
    );
  });

  test('L0603 PackageAutoUpdateAdmission happy disclosed local', () {
    final r = a.admit(const PackageAutoUpdateRequest(
      targetKind: 'authorizedLocal',
      localSaveDisclosed: true,
      pendingExternalUpdateDisclosed: true,
    ));
    expect(r.externalPackageAuto, isFalse);
  });

  test('L0603 PackageAutoUpdateAdmission happy authorized local auto', () {
    final r = a.admit(const PackageAutoUpdateRequest(
      targetKind: 'authorizedLocal',
      externalPackageAuto: true,
      recopiesCasOriginals: false,
    ));
    expect(r.externalPackageAuto, isTrue);
  });
}
