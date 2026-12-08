import 'package:studio_prepared_stage_probe/studio_prepared_stage_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — PreparedStageAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = PreparedStageAdmission();

  test('L0604 EXC.PREPARED_STAGE_REQUIRED', () {
    expect(
      () => a.admit(const PreparedStageRequest(
        preparedStage: false,
      )),
      code('PREPARED_STAGE_REQUIRED'),
    );
  });

  test('L0604 EXC.PREPARED_STAGE_LONG_WRITE_FORBIDDEN', () {
    expect(
      () => a.admit(const PreparedStageRequest(
        preparedStage: true, holdsLongSqliteWriteTransaction: true,
      )),
      code('PREPARED_STAGE_LONG_WRITE_FORBIDDEN'),
    );
  });

  test('L0604 PreparedStageAdmission happy', () {
    final r = a.admit(const PreparedStageRequest(
      preparedStage: true,
    ));
    expect(r, isNotNull);
  });

}
