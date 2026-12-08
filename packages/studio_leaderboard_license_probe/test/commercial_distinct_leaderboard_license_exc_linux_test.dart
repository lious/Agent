import 'package:studio_leaderboard_license_probe/studio_leaderboard_license_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — LeaderboardLicenseAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = LeaderboardLicenseAdmission();

  test('L0604 EXC.LEADERBOARD_LICENSE_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const LeaderboardLicenseRequest(
        kind: 'nope',
      )),
      code('LEADERBOARD_LICENSE_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.LEADERBOARD_MUST_NOT_SUPPLEMENT_LICENSE', () {
    expect(
      () => a.admit(const LeaderboardLicenseRequest(
        kind: 'leaderboardLicenseEvidence', supplementsLicenseWithLeaderboard: true,
      )),
      code('LEADERBOARD_MUST_NOT_SUPPLEMENT_LICENSE'),
    );
  });

  test('L0604 LeaderboardLicenseAdmission happy', () {
    final r = a.admit(const LeaderboardLicenseRequest(
      kind: 'leaderboardLicenseEvidence',
    ));
    expect(r, isNotNull);
  });

}
