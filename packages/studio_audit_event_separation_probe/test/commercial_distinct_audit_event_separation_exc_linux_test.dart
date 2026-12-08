import 'package:studio_audit_event_separation_probe/studio_audit_event_separation_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — AuditEventSeparationAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = AuditEventSeparationAdmission();

  test('L0604 EXC.AUDIT_EVENT_SEPARATION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const AuditEventSeparationRequest(
        kind: 'nope',
      )),
      code('AUDIT_EVENT_SEPARATION_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.AUDIT_EVENTS_MUST_REMAIN_SEPARATE', () {
    expect(
      () => a.admit(const AuditEventSeparationRequest(
        kind: 'auditEventSeparation', collapsesAuditEventKinds: true,
      )),
      code('AUDIT_EVENTS_MUST_REMAIN_SEPARATE'),
    );
  });

  test('L0604 AuditEventSeparationAdmission happy', () {
    final r = a.admit(const AuditEventSeparationRequest(
      kind: 'auditEventSeparation',
    ));
    expect(r, isNotNull);
  });

}
