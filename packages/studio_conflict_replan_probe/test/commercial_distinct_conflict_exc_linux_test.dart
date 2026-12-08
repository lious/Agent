import 'package:studio_conflict_replan_probe/studio_conflict_replan_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0603 — ConflictReplanAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = ConflictReplanAdmission();

  test('L0603 EXC.CONFLICT_CODE_UNKNOWN', () {
    expect(
      () => a.admit(const ConflictSubmitRequest(
        conflictCode: 'SOMETHING_ELSE',
        candidateRetained: true,
        replanned: true,
        previewedAfterReplan: true,
      )),
      code('CONFLICT_CODE_UNKNOWN'),
    );
  });

  test('L0603 EXC.AUTO_RETRY_OVERWRITE_FORBIDDEN', () {
    expect(
      () => a.admit(const ConflictSubmitRequest(
        conflictCode: 'REVISION_CONFLICT',
        candidateRetained: true,
        replanned: true,
        previewedAfterReplan: true,
        autoRetryOverwrite: true,
      )),
      code('AUTO_RETRY_OVERWRITE_FORBIDDEN'),
    );
  });

  test('L0603 EXC.CANDIDATE_NOT_RETAINED', () {
    expect(
      () => a.admit(const ConflictSubmitRequest(
        conflictCode: 'READSET_STALE',
        candidateRetained: false,
        replanned: true,
        previewedAfterReplan: true,
      )),
      code('CANDIDATE_NOT_RETAINED'),
    );
  });

  test('L0603 EXC.REPLAN_PREVIEW_REQUIRED missing replan', () {
    expect(
      () => a.admit(const ConflictSubmitRequest(
        conflictCode: 'FIELD_LOCKED',
        candidateRetained: true,
        replanned: false,
        previewedAfterReplan: true,
      )),
      code('REPLAN_PREVIEW_REQUIRED'),
    );
  });

  test('L0603 EXC.REPLAN_PREVIEW_REQUIRED missing preview', () {
    expect(
      () => a.admit(const ConflictSubmitRequest(
        conflictCode: 'REVISION_CONFLICT',
        candidateRetained: true,
        replanned: true,
        previewedAfterReplan: false,
      )),
      code('REPLAN_PREVIEW_REQUIRED'),
    );
  });

  test('L0603 ConflictReplanAdmission happy REVISION_CONFLICT', () {
    final r = a.admit(const ConflictSubmitRequest(
      conflictCode: 'REVISION_CONFLICT',
      candidateRetained: true,
      replanned: true,
      previewedAfterReplan: true,
    ));
    expect(r.submitted, isTrue);
    expect(r.candidateRetained, isTrue);
  });

  test('L0603 ConflictReplanAdmission happy READSET_STALE', () {
    final r = a.admit(const ConflictSubmitRequest(
      conflictCode: 'READSET_STALE',
      candidateRetained: true,
      replanned: true,
      previewedAfterReplan: true,
    ));
    expect(r.submitted, isTrue);
  });

  test('L0603 ConflictReplanAdmission happy FIELD_LOCKED', () {
    final r = a.admit(const ConflictSubmitRequest(
      conflictCode: 'FIELD_LOCKED',
      candidateRetained: true,
      replanned: true,
      previewedAfterReplan: true,
    ));
    expect(r.submitted, isTrue);
  });
}
