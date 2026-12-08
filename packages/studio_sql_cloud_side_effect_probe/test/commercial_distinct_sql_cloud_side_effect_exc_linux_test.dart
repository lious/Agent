import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_sql_cloud_side_effect_probe/studio_sql_cloud_side_effect_probe.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = SqlCloudSideEffectAdmission();
  test('L0604 EXC.SQL_CLOUD_SIDE_EFFECT_FORBIDDEN', () {
    expect(
      () => a.admit(const LocalCommitRequest(startsCloudSideEffect: true)),
      code('SQL_CLOUD_SIDE_EFFECT_FORBIDDEN'),
    );
  });
  test('L0604 SqlCloudSideEffectAdmission happy', () {
    expect(a.admit(const LocalCommitRequest()).acknowledged, isTrue);
  });
}
