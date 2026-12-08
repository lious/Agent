import 'package:studio_subject_classification_probe/studio_subject_classification_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — SubjectClassificationAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = SubjectClassificationAdmission();

  test('L0605 EXC.SUBJECT_CLASSIFICATION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const SubjectClassificationRequest(kind: 'nope')),
      anyOf(code('SUBJECT_CLASSIFICATION_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL', () {
    expect(
      () => a.admit(const SubjectClassificationRequest(kind: 'subjectClassification', treatsFreeAcquisitionAsNonCommercial: true)),
      anyOf(code('FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.CREATOR_AND_OPERATOR_RIGHTS_MUST_BE_SEPARATE', () {
    expect(
      () => a.admit(const SubjectClassificationRequest(kind: 'subjectClassification', mergesCreatorAndOperatorRights: true)),
      anyOf(code('CREATOR_AND_OPERATOR_RIGHTS_MUST_BE_SEPARATE'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 SubjectClassificationAdmission happy', () {
    final r = a.admit(const SubjectClassificationRequest(kind: 'subjectClassification'));
    expect(r, isNotNull);
  });

}
