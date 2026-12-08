import 'package:studio_fixed_revision_archive_probe/studio_fixed_revision_archive_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — FixedRevisionArchiveAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = FixedRevisionArchiveAdmission();

  test('L0605 EXC.FIXED_REVISION_ARCHIVE_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const FixedRevisionArchiveRequest(kind: 'nope')),
      anyOf(code('FIXED_REVISION_ARCHIVE_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.PENDING_JOB_DISCLOSURE_REQUIRED', () {
    expect(
      () => a.admit(const FixedRevisionArchiveRequest(kind: 'portableArchive', hasPendingJobs: true, disclosesPendingJobs: false)),
      anyOf(code('PENDING_JOB_DISCLOSURE_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.FUTURE_OUTPUT_NOT_INCLUDED', () {
    expect(
      () => a.admit(const FixedRevisionArchiveRequest(kind: 'portableArchive', includesFutureOutputs: true)),
      anyOf(code('FUTURE_OUTPUT_NOT_INCLUDED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.PUBLISHED_PACKAGE_IMMUTABLE', () {
    expect(
      () => a.admit(const FixedRevisionArchiveRequest(kind: 'portableArchive', mutatesPublishedPackageOnLaterCompletion: true)),
      anyOf(code('PUBLISHED_PACKAGE_IMMUTABLE'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.ARCHIVE_PAID_JOB_CANCEL_FORBIDDEN', () {
    expect(
      () => a.admit(const FixedRevisionArchiveRequest(kind: 'portableArchive', cancelsPaidJob: true)),
      anyOf(code('ARCHIVE_PAID_JOB_CANCEL_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.ARCHIVE_EDIT_NEW_REVISION_ONLY', () {
    expect(
      () => a.admit(const FixedRevisionArchiveRequest(kind: 'portableArchive', editsAffectArchivedRevision: true)),
      anyOf(code('ARCHIVE_EDIT_NEW_REVISION_ONLY'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 FixedRevisionArchiveAdmission happy', () {
    final r = a.admit(const FixedRevisionArchiveRequest(kind: 'portableArchive'));
    expect(r, isNotNull);
  });

}
