import 'package:studio_contracts/studio_contracts.dart';

const saveAsCopyKinds = {'saveAsCopy', 'saveAsRelocate'};

const saveAsCopyRequiresNewProjectId = 'SAVE_AS_COPY_REQUIRES_NEW_PROJECT_ID';
const saveAsBindingSwitchRequired = 'SAVE_AS_BINDING_SWITCH_REQUIRED';
const saveAsRelocateKeepsProjectId = 'SAVE_AS_RELOCATE_KEEPS_PROJECT_ID';
const saveAsCopyKindUnknown = 'SAVE_AS_COPY_KIND_UNKNOWN';

final class SaveAsCopyRequest {
  const SaveAsCopyRequest({
    required this.kind,
    this.forksNewProjectId = false,
    this.keepsProjectId = false,
    this.explicitBindingSwitch = false,
  });

  /// `saveAsCopy` (新工程副本) or `saveAsRelocate` (保存到新位置).
  final String kind;
  final bool forksNewProjectId;
  final bool keepsProjectId;
  final bool explicitBindingSwitch;
}

final class SaveAsCopyReceipt {
  const SaveAsCopyReceipt({
    required this.admitted,
    required this.newProjectId,
    required this.keepsProjectId,
    required this.bindingSwitched,
  });

  final bool admitted;
  final bool newProjectId;
  final bool keepsProjectId;
  final bool bindingSwitched;
}

/// DEV-PURE I-012 / s5b admission: a new project copy defaults to
/// fork a new projectId, and saving the current project to a new
/// location keeps the id and requires an explicit binding switch.
///
/// This is not a re-qualification of Increment 3.19
/// SaveAsNamedVersionAdmission, Increment 3.10
/// ExplicitSaveAdmission, Increment 3.11
/// CheckpointIdentityAdmission, or I-014 import/restore
/// fork-new-projectId. Named-version media recopy remains the
/// Increment 3.11 bound and is not re-qualified here. A Flutter
/// widget tree, a StoragePort runtime, and an I-014 RestoreService
/// are not invented.
final class SaveAsCopyAdmission {
  bool saveAsNamedVersionRequalified = false;
  bool explicitSaveRequalified = false;
  bool checkpointIdentityRequalified = false;
  bool forkNewProjectIdRequalified = false;
  bool namedVersionMediaRecopyRequalified = false;
  bool flutterWidgetTreeInvented = false;
  bool storagePortInvented = false;
  bool restoreInvented = false;
  bool walCheckpointInvented = false;
  String get inversePatchKind => 'restoreSnapshot';
  int get userVersion => 9;
  int get documentWrites => 0;

  SaveAsCopyReceipt admit(SaveAsCopyRequest request) {
    if (!saveAsCopyKinds.contains(request.kind)) {
      throw const StudioException(saveAsCopyKindUnknown, 'publication');
    }
    if (request.kind == 'saveAsCopy') {
      if (!request.forksNewProjectId || request.keepsProjectId) {
        throw const StudioException(
          saveAsCopyRequiresNewProjectId,
          'publication',
        );
      }
      return const SaveAsCopyReceipt(
        admitted: true,
        newProjectId: true,
        keepsProjectId: false,
        bindingSwitched: false,
      );
    }
    if (request.forksNewProjectId || !request.keepsProjectId) {
      throw const StudioException(saveAsRelocateKeepsProjectId, 'publication');
    }
    if (!request.explicitBindingSwitch) {
      throw const StudioException(saveAsBindingSwitchRequired, 'publication');
    }
    return const SaveAsCopyReceipt(
      admitted: true,
      newProjectId: false,
      keepsProjectId: true,
      bindingSwitched: true,
    );
  }
}
