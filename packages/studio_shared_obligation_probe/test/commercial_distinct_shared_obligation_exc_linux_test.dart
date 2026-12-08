import 'package:studio_shared_obligation_probe/studio_shared_obligation_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — SharedObligationAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = SharedObligationAdmission();

  test('L0604 EXC.SHARED_OBLIGATION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const SharedObligationRequest(
        kind: 'nope', componentKind: 'code',
      )),
      code('SHARED_OBLIGATION_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.COMPONENT_RIGHTS_UNVERIFIED', () {
    expect(
      () => a.admit(const SharedObligationRequest(
        kind: 'sharedObligation', componentKind: 'code',
      )),
      code('COMPONENT_RIGHTS_UNVERIFIED'),
    );
  });

  test('L0604 EXC.LICENSE_TEXT_NOT_RETAINED', () {
    expect(
      () => a.admit(const SharedObligationRequest(
        kind: 'sharedObligation', componentKind: 'code', rightsVerified: true,
      )),
      code('LICENSE_TEXT_NOT_RETAINED'),
    );
  });

  test('L0604 EXC.NOTICE_NOT_RETAINED', () {
    expect(
      () => a.admit(const SharedObligationRequest(
        kind: 'sharedObligation', componentKind: 'weights', rightsVerified: true, licenseRetained: true,
      )),
      code('NOTICE_NOT_RETAINED'),
    );
  });

  test('L0604 EXC.MODIFICATION_NOTICE_NOT_RETAINED', () {
    expect(
      () => a.admit(const SharedObligationRequest(
        kind: 'sharedObligation', componentKind: 'vae', rightsVerified: true, licenseRetained: true, noticeRetained: true,
      )),
      code('MODIFICATION_NOTICE_NOT_RETAINED'),
    );
  });

  test('L0604 EXC.ATTRIBUTION_NOT_RETAINED', () {
    expect(
      () => a.admit(const SharedObligationRequest(
        kind: 'sharedObligation', componentKind: 'tokenizer', rightsVerified: true, licenseRetained: true, noticeRetained: true, modificationNoticeRetained: true,
      )),
      code('ATTRIBUTION_NOT_RETAINED'),
    );
  });

  test('L0604 EXC.AUP_NOT_RETAINED', () {
    expect(
      () => a.admit(const SharedObligationRequest(
        kind: 'sharedObligation', componentKind: 'phonemizer', rightsVerified: true, licenseRetained: true, noticeRetained: true, modificationNoticeRetained: true, attributionRetained: true,
      )),
      code('AUP_NOT_RETAINED'),
    );
  });

  test('L0604 SharedObligationAdmission happy', () {
    final r = a.admit(const SharedObligationRequest(
      kind: 'sharedObligation', componentKind: 'code', rightsVerified: true, licenseRetained: true, noticeRetained: true, modificationNoticeRetained: true, attributionRetained: true, aupRetained: true,
    ));
    expect(r, isNotNull);
  });

}
