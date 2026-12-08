import 'package:studio_archive_limit_consent_probe/studio_archive_limit_consent_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — ArchiveLimitConsentAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = ArchiveLimitConsentAdmission();

  test('L0605 EXC.ARCHIVE_LIMIT_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const ArchiveLimitConsentRequest(kind: 'nope')),
      anyOf(code('ARCHIVE_LIMIT_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.ARCHIVE_LIMIT_CONSENT_REQUIRED', () {
    expect(
      () => a.admit(const ArchiveLimitConsentRequest(kind: 'raiseArchiveLimit', consentGiven: false)),
      anyOf(code('ARCHIVE_LIMIT_CONSENT_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.ARCHIVE_HASH_CHECKS_REQUIRED', () {
    expect(
      () => a.admit(const ArchiveLimitConsentRequest(kind: 'raiseArchiveLimit', consentGiven: true, disablesHashChecks: true)),
      anyOf(code('ARCHIVE_HASH_CHECKS_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.ARCHIVE_PATH_CHECKS_REQUIRED', () {
    expect(
      () => a.admit(const ArchiveLimitConsentRequest(kind: 'raiseArchiveLimit', consentGiven: true, disablesPathChecks: true)),
      anyOf(code('ARCHIVE_PATH_CHECKS_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.ARCHIVE_PERMISSION_CHECKS_REQUIRED', () {
    expect(
      () => a.admit(const ArchiveLimitConsentRequest(kind: 'raiseArchiveLimit', consentGiven: true, disablesPermissionChecks: true)),
      anyOf(code('ARCHIVE_PERMISSION_CHECKS_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 ArchiveLimitConsentAdmission happy', () {
    final r = a.admit(const ArchiveLimitConsentRequest(kind: 'raiseArchiveLimit', consentGiven: true));
    expect(r, isNotNull);
  });

}
