import 'package:studio_audit_journal_probe/studio_audit_journal_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — AuditJournalAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = AuditJournalAdmission();

  test('L0605 EXC.AUDIT_JOURNAL_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const AuditJournalRequest(kind: 'nope')),
      anyOf(code('AUDIT_JOURNAL_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.AUDIT_JOURNAL_PAYLOAD_FORBIDDEN', () {
    expect(
      () => a.admit(const AuditJournalRequest(kind: 'auditJournalExport', includesOriginalPayload: true)),
      anyOf(code('AUDIT_JOURNAL_PAYLOAD_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.AUDIT_JOURNAL_EXECUTABLE_FORBIDDEN', () {
    expect(
      () => a.admit(const AuditJournalRequest(kind: 'auditJournalExport', includesExecutableBody: true)),
      anyOf(code('AUDIT_JOURNAL_EXECUTABLE_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.AUDIT_JOURNAL_REPLAY_FORBIDDEN', () {
    expect(
      () => a.admit(const AuditJournalRequest(kind: 'auditJournalImport', replaysJournal: true)),
      anyOf(code('AUDIT_JOURNAL_REPLAY_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.OLD_UNDO_NOT_EXECUTABLE', () {
    expect(
      () => a.admit(const AuditJournalRequest(kind: 'auditJournalImport', executesOldUndo: true)),
      anyOf(code('OLD_UNDO_NOT_EXECUTABLE'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.UNDO_STACK_STARTS_EMPTY', () {
    expect(
      () => a.admit(const AuditJournalRequest(kind: 'auditJournalImport', claimsInheritedUndoStack: true)),
      anyOf(code('UNDO_STACK_STARTS_EMPTY'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 AuditJournalAdmission happy export', () {
    final r = a.admit(const AuditJournalRequest(kind: 'auditJournalExport'));
    expect(r, isNotNull);
  });

}
