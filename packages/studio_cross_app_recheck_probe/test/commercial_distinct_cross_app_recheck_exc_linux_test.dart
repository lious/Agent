import 'package:studio_cross_app_recheck_probe/studio_cross_app_recheck_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — CrossAppRecheckAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = CrossAppRecheckAdmission();

  test('L0605 EXC.CROSS_APP_RECHECK_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const CrossAppRecheckRequest(kind: 'nope', sourceAppId: 'a', targetAppId: 'b', sourceOperation: 'C', targetOperation: 'C', sourceRegion: 'us', targetRegion: 'us', sourceSubject: 's', targetSubject: 's')),
      anyOf(code('CROSS_APP_RECHECK_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.CROSS_APP_OPERATION_RECHECK_REQUIRED', () {
    expect(
      () => a.admit(const CrossAppRecheckRequest(kind: 'crossAppRecheck', sourceAppId: 'a', targetAppId: 'b', sourceOperation: 'C', targetOperation: 'H', sourceRegion: 'us', targetRegion: 'us', sourceSubject: 's', targetSubject: 's', operationRechecked: false, regionRechecked: true, subjectRechecked: true)),
      anyOf(code('CROSS_APP_OPERATION_RECHECK_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.CROSS_APP_REGION_RECHECK_REQUIRED', () {
    expect(
      () => a.admit(const CrossAppRecheckRequest(kind: 'crossAppRecheck', sourceAppId: 'a', targetAppId: 'b', sourceOperation: 'C', targetOperation: 'C', sourceRegion: 'us', targetRegion: 'eu', sourceSubject: 's', targetSubject: 's', operationRechecked: true, regionRechecked: false, subjectRechecked: true)),
      anyOf(code('CROSS_APP_REGION_RECHECK_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.CROSS_APP_SUBJECT_RECHECK_REQUIRED', () {
    expect(
      () => a.admit(const CrossAppRecheckRequest(kind: 'crossAppRecheck', sourceAppId: 'a', targetAppId: 'b', sourceOperation: 'C', targetOperation: 'C', sourceRegion: 'us', targetRegion: 'us', sourceSubject: 's1', targetSubject: 's2', operationRechecked: true, regionRechecked: true, subjectRechecked: false)),
      anyOf(code('CROSS_APP_SUBJECT_RECHECK_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 CrossAppRecheckAdmission happy', () {
    final r = a.admit(const CrossAppRecheckRequest(kind: 'crossAppRecheck', sourceAppId: 'a', targetAppId: 'b', sourceOperation: 'C', targetOperation: 'C', sourceRegion: 'us', targetRegion: 'us', sourceSubject: 's', targetSubject: 's', operationRechecked: true, regionRechecked: true, subjectRechecked: true));
    expect(r, isNotNull);
  });

}
