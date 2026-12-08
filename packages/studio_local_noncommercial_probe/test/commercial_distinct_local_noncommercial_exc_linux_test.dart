import 'package:studio_local_noncommercial_probe/studio_local_noncommercial_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — LocalNoncommercialAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = LocalNoncommercialAdmission();

  test('L0604 EXC.LOCAL_NONCOMMERCIAL_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const LocalNoncommercialRequest(
        kind: 'nope',
      )),
      code('LOCAL_NONCOMMERCIAL_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.LOCAL_DOES_NOT_MEAN_NONCOMMERCIAL', () {
    expect(
      () => a.admit(const LocalNoncommercialRequest(
        kind: 'localNoncommercial', runsLocally: true, treatsLocalAsNonCommercial: true,
      )),
      code('LOCAL_DOES_NOT_MEAN_NONCOMMERCIAL'),
    );
  });

  test('L0604 LocalNoncommercialAdmission happy', () {
    final r = a.admit(const LocalNoncommercialRequest(
      kind: 'localNoncommercial',
    ));
    expect(r, isNotNull);
  });

}
