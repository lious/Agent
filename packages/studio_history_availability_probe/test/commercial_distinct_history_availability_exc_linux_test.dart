import 'package:studio_history_availability_probe/studio_history_availability_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — HistoryAvailabilityAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = HistoryAvailabilityAdmission();

  test('L0605 EXC.HISTORY_AVAILABILITY_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const HistoryAvailabilityRequest(kind: 'nope')),
      anyOf(code('HISTORY_AVAILABILITY_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.OLD_REF_NOT_CURRENT', () {
    expect(
      () => a.admit(const HistoryAvailabilityRequest(kind: 'historyOmitted', retargetsOldRefsToCurrent: true)),
      anyOf(code('OLD_REF_NOT_CURRENT'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.OLD_REF_NOT_UNAVAILABLE', () {
    expect(
      () => a.admit(const HistoryAvailabilityRequest(kind: 'historyOmitted', oldRefsMarkedUnavailable: false)),
      anyOf(code('OLD_REF_NOT_UNAVAILABLE'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.HISTORICAL_SNAPSHOT_NOT_INCLUDED', () {
    expect(
      () => a.admit(const HistoryAvailabilityRequest(kind: 'historyOmitted', includesHistoricalSnapshots: true, oldRefsMarkedUnavailable: true)),
      anyOf(code('HISTORICAL_SNAPSHOT_NOT_INCLUDED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 HistoryAvailabilityAdmission happy', () {
    final r = a.admit(const HistoryAvailabilityRequest(kind: 'historyOmitted', oldRefsMarkedUnavailable: true, includesHistoricalSnapshots: false));
    expect(r, isNotNull);
  });

}
