import 'package:studio_library_archive_probe/studio_library_archive_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — LibraryArchiveAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = LibraryArchiveAdmission();

  test('L0604 EXC.LIBRARY_ARCHIVE_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const LibraryArchiveRequest(
        kind: 'nope',
      )),
      code('LIBRARY_ARCHIVE_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.LIBRARY_ARCHIVE_NOT_REVISION', () {
    expect(
      () => a.admit(const LibraryArchiveRequest(
        kind: 'libraryArchive', bumpsProjectRevision: true,
      )),
      code('LIBRARY_ARCHIVE_NOT_REVISION'),
    );
  });

  test('L0604 EXC.LIBRARY_ARCHIVE_CAS_DELETE_FORBIDDEN', () {
    expect(
      () => a.admit(const LibraryArchiveRequest(
        kind: 'libraryArchive', deletesCas: true,
      )),
      code('LIBRARY_ARCHIVE_CAS_DELETE_FORBIDDEN'),
    );
  });

  test('L0604 EXC.LIBRARY_ARCHIVE_JOB_MUTATION_FORBIDDEN', () {
    expect(
      () => a.admit(const LibraryArchiveRequest(
        kind: 'libraryArchive', mutatesCloudJobs: true,
      )),
      code('LIBRARY_ARCHIVE_JOB_MUTATION_FORBIDDEN'),
    );
  });

  test('L0604 EXC.ARCHIVED_LIBRARY_NOT_WRITABLE', () {
    expect(
      () => a.admit(const LibraryArchiveRequest(
        kind: 'libraryArchive', opensWritable: true,
      )),
      code('ARCHIVED_LIBRARY_NOT_WRITABLE'),
    );
  });

  test('L0604 EXC.AUTO_ATTACH_ARCHIVED_FORBIDDEN', () {
    expect(
      () => a.admit(const LibraryArchiveRequest(
        kind: 'libraryArchive', autoAttachesToArchived: true,
      )),
      code('AUTO_ATTACH_ARCHIVED_FORBIDDEN'),
    );
  });

  test('L0604 EXC.CANDIDATE_REVIEW_REQUIRED', () {
    expect(
      () => a.admit(const LibraryArchiveRequest(
        kind: 'libraryRestore', acceptsCandidatesWithoutReview: true,
      )),
      code('CANDIDATE_REVIEW_REQUIRED'),
    );
  });

  test('L0604 LibraryArchiveAdmission happy archive', () {
    final r = a.admit(const LibraryArchiveRequest(
      kind: 'libraryArchive',
    ));
    expect(r, isNotNull);
  });

}
