import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_save_as_copy_probe/studio_save_as_copy_probe.dart';
import 'package:test/test.dart';

/// Increment 3.97 official I-012 / s5b leftover: a new project
/// copy defaults to fork a new projectId, and relocate keeps the
/// id only with an explicit binding switch.
///
/// This file does not re-qualify Increment 3.19
/// SaveAsNamedVersionAdmission, Increment 3.10
/// ExplicitSaveAdmission, Increment 3.11
/// CheckpointIdentityAdmission, I-014 import/restore
/// fork-new-projectId, or named-version media recopy. InversePatch
/// kind stays restoreSnapshot. Project user_version stays 9. I-012
/// stays partial. Existing I-012 remainingAcceptance wording is
/// not silently cleared.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a new project copy defaults to fork a new projectId, and keeping the existing id is refused', () {
    final admission = SaveAsCopyAdmission();
    final copy = admission.admit(
      const SaveAsCopyRequest(kind: 'saveAsCopy', forksNewProjectId: true),
    );
    expect(copy.admitted, isTrue);
    expect(copy.newProjectId, isTrue);
    expect(copy.keepsProjectId, isFalse);
    expect(copy.bindingSwitched, isFalse);
    expect(
      () => admission.admit(const SaveAsCopyRequest(kind: 'saveAsCopy')),
      code(saveAsCopyRequiresNewProjectId),
    );
    expect(
      () => admission.admit(
        const SaveAsCopyRequest(kind: 'saveAsCopy', keepsProjectId: true),
      ),
      code(saveAsCopyRequiresNewProjectId),
    );
    expect(
      () => admission.admit(const SaveAsCopyRequest(kind: 'unknown')),
      code(saveAsCopyKindUnknown),
    );
    expect(admission.userVersion, 9);
    expect(admission.inversePatchKind, 'restoreSnapshot');
    expect(admission.documentWrites, 0);
  });

  test('relocate keeps the id and requires an explicit binding switch', () {
    final admission = SaveAsCopyAdmission();
    final relocate = admission.admit(
      const SaveAsCopyRequest(
        kind: 'saveAsRelocate',
        keepsProjectId: true,
        explicitBindingSwitch: true,
      ),
    );
    expect(relocate.admitted, isTrue);
    expect(relocate.newProjectId, isFalse);
    expect(relocate.keepsProjectId, isTrue);
    expect(relocate.bindingSwitched, isTrue);
    expect(
      () => admission.admit(
        const SaveAsCopyRequest(kind: 'saveAsRelocate', keepsProjectId: true),
      ),
      code(saveAsBindingSwitchRequired),
    );
    expect(
      () => admission.admit(
        const SaveAsCopyRequest(
          kind: 'saveAsRelocate',
          forksNewProjectId: true,
        ),
      ),
      code(saveAsRelocateKeepsProjectId),
    );
    expect(
      () => admission.admit(const SaveAsCopyRequest(kind: 'saveAsRelocate')),
      code(saveAsRelocateKeepsProjectId),
    );
    expect(admission.userVersion, 9);
    expect(admission.inversePatchKind, 'restoreSnapshot');
  });

  test('SaveAsNamedVersionAdmission, ExplicitSaveAdmission, CheckpointIdentityAdmission, and I-014 fork-new-projectId stay closed', () {
    final admission = SaveAsCopyAdmission();
    expect(admission.saveAsNamedVersionRequalified, isFalse);
    expect(admission.explicitSaveRequalified, isFalse);
    expect(admission.checkpointIdentityRequalified, isFalse);
    expect(admission.forkNewProjectIdRequalified, isFalse);
    expect(admission.namedVersionMediaRecopyRequalified, isFalse);
    expect(admission.flutterWidgetTreeInvented, isFalse);
    expect(admission.storagePortInvented, isFalse);
    expect(admission.restoreInvented, isFalse);
    expect(admission.walCheckpointInvented, isFalse);
    expect(admission.userVersion, 9);
    expect(admission.inversePatchKind, 'restoreSnapshot');
    expect(admission.documentWrites, 0);
  });
}
