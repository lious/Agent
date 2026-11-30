/// DEV Look / three-view presentation preview. This is the art-page
/// component-interface binding for already-written s8e constraints.
/// Not I-004 attach, not a CharacterPack schema change, not a
/// FoundationApp four-zone rewrite, and not a pixel widget tree.
library;

import 'package:studio_contracts/studio_contracts.dart';

/// Official s8e ReferenceView.role values.
const lookReferenceRoles = [
  'front',
  'left',
  'right',
  'back',
  'threeQuarter',
  'fullBody',
  'expression',
  'wardrobeDetail',
];

/// Classical three-view completeness: front plus both sides.
/// s8e: 缺侧面可标缺, 不合成后冒充真实采集.
const threeViewRoles = ['front', 'left', 'right'];

const lookViewMissing = 'LOOK_VIEW_MISSING';
const unknownReferenceRole = 'UNKNOWN_REFERENCE_ROLE';
const lookIdMismatch = 'LOOK_ID_MISMATCH';
const syntheticPresentedAsCapture = 'SYNTHETIC_PRESENTED_AS_CAPTURE';
const syntheticFillUnapproved = 'SYNTHETIC_FILL_UNAPPROVED';
const originalReferenceOverwriteForbidden =
    'ORIGINAL_REFERENCE_OVERWRITE_FORBIDDEN';
const exact3dReconstructionUnsupported = 'EXACT_3D_RECONSTRUCTION_UNSUPPORTED';
const identityPixelLockUnsupported = 'IDENTITY_PIXEL_LOCK_UNSUPPORTED';
const i004AssetAttachUnopened = 'I004_ASSET_ATTACH_UNOPENED';

final _hash = RegExp(r'^sha256:[0-9a-f]{64}$');

final class LookReferenceSlot {
  LookReferenceSlot({
    required this.role,
    required this.present,
    this.referenceId,
    this.blobHash,
    this.source,
    this.expression,
    this.rightsId,
  });

  final String role;
  final bool present;
  final String? referenceId, blobHash, source, expression, rightsId;

  bool get missing => !present;
  bool get presentedAsRealCapture => present && source == 'userProvided';
  bool get presentedAsApprovedSynthetic =>
      present && source == 'syntheticApproved';
}

final class LookThreeViewPreview {
  LookThreeViewPreview({
    required this.lookId,
    required this.label,
    this.era,
    required this.wardrobe,
    this.hairOverride,
    this.makeup,
    required this.stateDescription,
    required List<String> forbiddenChanges,
    required List<LookReferenceSlot> slots,
  }) : forbiddenChanges = List.unmodifiable(forbiddenChanges),
       slots = List.unmodifiable(slots);

  final String lookId, label, wardrobe, stateDescription;
  final String? era, hairOverride, makeup;
  final List<String> forbiddenChanges;
  final List<LookReferenceSlot> slots;

  List<String> get missingRoles => [
    for (final slot in slots)
      if (slot.missing) slot.role,
  ];

  bool get threeViewComplete => threeViewRoles.every(
    (role) => slots.any((slot) => slot.role == role && slot.present),
  );

  bool get exact3dReconstructionClaimed => false;
  bool get identityPixelLocked => false;
  bool get i004Attached => false;
  bool get packMutated => false;
  bool get widgetTreeInvented => false;
  bool get semanticTreeWidgetInvented => false;
  bool get foundationAppRewritten => false;
  bool get faceRecognitionRun => false;
  int get documentWrites => 0;
}

final class LookGeneratedFillProposal {
  LookGeneratedFillProposal({
    required this.lookId,
    required this.role,
    required this.blobHash,
  });

  final String lookId, role, blobHash;
  final String source = 'syntheticApproved';
  bool get overwritesOriginal => false;
  bool get packMutated => false;
  int get documentWrites => 0;
}

/// Art-page DEV binding for Look / three-view presentation.
final class LookThreeViewPreviewApi {
  const LookThreeViewPreviewApi();

  LookThreeViewPreview preview({
    required Map<String, Object?> look,
    required List<Map<String, Object?>> references,
  }) {
    final lookId = look['id'];
    if (lookId is! String || lookId.isEmpty) {
      throw const StudioException('INVALID_ID', 'look.id');
    }
    final byRole = <String, Map<String, Object?>>{};
    for (final reference in references) {
      final role = reference['role'];
      if (role is! String || !lookReferenceRoles.contains(role)) {
        throw StudioException(unknownReferenceRole, '$role');
      }
      final refLook = reference['lookId'];
      if (refLook != lookId) {
        throw StudioException(lookIdMismatch, '$refLook');
      }
      final source = reference['source'];
      if (source != 'userProvided' && source != 'syntheticApproved') {
        throw StudioException('SCHEMA_INVALID', 'source');
      }
      final blobHash = reference['blobHash'];
      if (blobHash is! String || !_hash.hasMatch(blobHash)) {
        throw const StudioException('INVALID_ID', 'blobHash');
      }
      // One presentation slot per official role. Extra same-role rows
      // stay listed by first-admitted order; they do not invent a merge.
      byRole.putIfAbsent(role, () => reference);
    }
    final slots = [
      for (final role in lookReferenceRoles)
        if (byRole.containsKey(role))
          LookReferenceSlot(
            role: role,
            present: true,
            referenceId: byRole[role]!['id'] as String?,
            blobHash: byRole[role]!['blobHash'] as String?,
            source: byRole[role]!['source'] as String?,
            expression: byRole[role]!['expression'] as String?,
            rightsId: byRole[role]!['rightsId'] as String?,
          )
        else
          LookReferenceSlot(role: role, present: false),
    ];
    return LookThreeViewPreview(
      lookId: lookId,
      label: (look['label'] as String?) ?? '',
      era: look['era'] as String?,
      wardrobe: (look['wardrobe'] as String?) ?? '',
      hairOverride: look['hairOverride'] as String?,
      makeup: look['makeup'] as String?,
      stateDescription: (look['stateDescription'] as String?) ?? '',
      forbiddenChanges: [
        for (final item in look['forbiddenChanges'] as List? ?? const [])
          item as String,
      ],
      slots: slots,
    );
  }

  void refuseExact3dReconstruction() {
    throw const StudioException(exact3dReconstructionUnsupported, 'threeView');
  }

  void refuseIdentityPixelLock() {
    throw const StudioException(identityPixelLockUnsupported, 'identity');
  }

  void refuseI004Attach() {
    throw const StudioException(i004AssetAttachUnopened, 'appearanceRef');
  }

  void refusePresentMissingAsCapture(
    LookThreeViewPreview preview,
    String role,
  ) {
    if (!lookReferenceRoles.contains(role)) {
      throw StudioException(unknownReferenceRole, role);
    }
    final slot = preview.slots.firstWhere((item) => item.role == role);
    if (slot.missing) {
      throw StudioException(lookViewMissing, role);
    }
    if (slot.presentedAsApprovedSynthetic || !slot.presentedAsRealCapture) {
      throw StudioException(syntheticPresentedAsCapture, role);
    }
  }

  void refuseClaimThreeViewComplete(LookThreeViewPreview preview) {
    if (!preview.threeViewComplete) {
      throw const StudioException(lookViewMissing, 'threeView');
    }
  }

  LookGeneratedFillProposal admitGeneratedFill({
    required LookThreeViewPreview preview,
    required String role,
    required String blobHash,
    required bool userApproved,
  }) {
    if (!lookReferenceRoles.contains(role)) {
      throw StudioException(unknownReferenceRole, role);
    }
    if (!_hash.hasMatch(blobHash)) {
      throw const StudioException('INVALID_ID', 'blobHash');
    }
    if (!userApproved) {
      throw StudioException(syntheticFillUnapproved, role);
    }
    final slot = preview.slots.firstWhere((item) => item.role == role);
    if (slot.present) {
      throw StudioException(originalReferenceOverwriteForbidden, role);
    }
    return LookGeneratedFillProposal(
      lookId: preview.lookId,
      role: role,
      blobHash: blobHash,
    );
  }
}
