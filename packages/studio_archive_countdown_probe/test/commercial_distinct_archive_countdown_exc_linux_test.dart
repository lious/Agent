import 'package:studio_archive_countdown_probe/studio_archive_countdown_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — ArchiveCountdownAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = ArchiveCountdownAdmission();

  test('L0604 EXC.ARCHIVE_COUNTDOWN_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const ArchiveCountdownRequest(
        kind: 'nope',
      )),
      code('ARCHIVE_COUNTDOWN_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.ARCHIVE_COUNTDOWN_FORBIDDEN', () {
    expect(
      () => a.admit(const ArchiveCountdownRequest(
        kind: 'libraryArchive', startsRecycleCountdown: true,
      )),
      code('ARCHIVE_COUNTDOWN_FORBIDDEN'),
    );
  });

  test('L0604 ArchiveCountdownAdmission happy', () {
    final r = a.admit(const ArchiveCountdownRequest(
      kind: 'portableArchive',
    ));
    expect(r, isNotNull);
  });

}
