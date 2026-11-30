/// Display-only TemplateSlot safeRect / license / pin-upgrade presentation.
/// Art-page component-interface binding for already-written 4A constraints.
/// Not an ImageDocument operator, not I-004 attach, not V-003, not a
/// pixel widget tree, and not a FoundationApp four-zone rewrite.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'graphic_asset.dart';
import 'image_codes.dart';
import 'template_pack.dart';

const safeRectOutsideCanvas = 'SAFE_RECT_OUTSIDE_CANVAS';
const selectionIsNotRedistribution = 'SELECTION_IS_NOT_REDISTRIBUTION';
const pinUpgradeRequiresExplicitConfirmation =
    'PIN_UPGRADE_REQUIRES_EXPLICIT_CONFIRMATION';

/// Official 4A `safeRect` is `[x, y, width, height]` in pack-canvas
/// coordinates and must lie inside the canvas.
bool safeRectLiesInsideCanvas({
  required List<num> safeRect,
  required int width,
  required int height,
}) {
  if (safeRect.length != 4) return false;
  final x = safeRect[0].toDouble();
  final y = safeRect[1].toDouble();
  final w = safeRect[2].toDouble();
  final h = safeRect[3].toDouble();
  if (w <= 0 || h <= 0 || x < 0 || y < 0) return false;
  return x + w <= width && y + h <= height;
}

final class SlotSafeRectView {
  const SlotSafeRectView({
    required this.slotId,
    required this.layerId,
    required this.kind,
    required this.required,
    required this.fit,
    required this.safeRect,
    required this.insideCanvas,
  });

  final String slotId, layerId, kind, fit;
  final bool required, insideCanvas;
  final List<num> safeRect;
}

final class PackDisplayView {
  PackDisplayView({
    required this.packId,
    required this.name,
    required this.family,
    required this.width,
    required this.height,
    required List<SlotSafeRectView> slots,
  }) : slots = List.unmodifiable(slots);

  final String packId, name, family;
  final int width, height;
  final List<SlotSafeRectView> slots;
  bool get presentedAsStickerProduct => false;
  bool get imageDocumentOperatorsInvented => false;
  bool get widgetTreeInvented => false;
  bool get semanticTreeWidgetInvented => false;
  bool get foundationAppRewritten => false;
  bool get i004AssetAttachOpened => false;
  int get documentWrites => 0;
  int get userVersion => 9;
}

final class LicenseView {
  const LicenseView({
    required this.rightsId,
    required this.redistributable,
    required this.allowedUses,
    this.subjectKind,
  });

  final String rightsId;
  final bool redistributable;
  final List<String> allowedUses;

  /// `portrait` follows PortraitRights; `ordinary` follows Rights.
  /// Display label only; this slice does not open a portrait runtime.
  final String? subjectKind;
  bool get selectionGrantsRedistribution => false;
  bool get mayEmbedInSharedTemplate => redistributable;
  int get documentWrites => 0;
  int get userVersion => 9;
}

final class ProjectPinSnapshot {
  const ProjectPinSnapshot({required this.projectId, required this.pinned});

  final String projectId;
  final GraphicPin pinned;
}

final class ProjectPinStatus {
  const ProjectPinStatus({
    required this.projectId,
    required this.pinned,
    required this.head,
  });

  final String projectId;
  final GraphicPin pinned;
  final GraphicPin head;
  bool get remainsAtPinnedUnlessExplicitlyUpgraded => true;
  bool get wouldMoveIfHeadPublishedWithoutExplicitUpgrade => false;
}

final class UpgradeConflictItem {
  const UpgradeConflictItem({
    required this.path,
    required this.base,
    required this.local,
    required this.next,
  });

  final String path, base, local, next;
  bool get requiresConfirmation => local != next || local != base;
}

final class PinUpgradeView {
  PinUpgradeView({
    required this.head,
    required List<ProjectPinStatus> projects,
    required List<UpgradeConflictItem> conflicts,
    required this.metadataRecognized,
  }) : projects = List.unmodifiable(projects),
       conflicts = List.unmodifiable(conflicts);

  final GraphicPin head;
  final List<ProjectPinStatus> projects;
  final List<UpgradeConflictItem> conflicts;
  final bool metadataRecognized;
  bool get applied => false;
  bool get upgradeRefusedBecauseUnknownTemplate => !metadataRecognized;
  bool get imageDocumentOperatorsInvented => false;
  bool get widgetTreeInvented => false;
  bool get semanticTreeWidgetInvented => false;
  bool get foundationAppRewritten => false;
  bool get i004AssetAttachOpened => false;
  int get documentWrites => 0;
  int get userVersion => 9;
}

final class TemplatePrefabDisplay {
  const TemplatePrefabDisplay();

  PackDisplayView presentPack(TemplatePack pack) {
    final slots = [
      for (final slot in pack.slots)
        SlotSafeRectView(
          slotId: slot.id,
          layerId: slot.layerId,
          kind: slot.kind.name,
          required: slot.required,
          fit: slot.fit,
          safeRect: slot.safeRect,
          insideCanvas: safeRectLiesInsideCanvas(
            safeRect: slot.safeRect,
            width: pack.width,
            height: pack.height,
          ),
        ),
    ];
    return PackDisplayView(
      packId: pack.id,
      name: pack.name,
      family: pack.family,
      width: pack.width,
      height: pack.height,
      slots: slots,
    );
  }

  LicenseView presentLicense({
    required String rightsId,
    required bool redistributable,
    List<String> allowedUses = const [],
    String? subjectKind,
  }) {
    requireId(rightsId);
    if (subjectKind != null &&
        subjectKind != 'portrait' &&
        subjectKind != 'ordinary') {
      throw const StudioException('INVALID_ID', 'subjectKind');
    }
    return LicenseView(
      rightsId: rightsId,
      redistributable: redistributable,
      allowedUses: List.unmodifiable(allowedUses),
      subjectKind: subjectKind,
    );
  }

  PinUpgradeView presentPinUpgrade({
    required GraphicPin head,
    required List<ProjectPinSnapshot> projectPins,
    List<UpgradeConflictItem> threeWay = const [],
    bool metadataRecognized = true,
  }) {
    return PinUpgradeView(
      head: head,
      projects: [
        for (final snapshot in projectPins)
          ProjectPinStatus(
            projectId: snapshot.projectId,
            pinned: snapshot.pinned,
            head: head,
          ),
      ],
      conflicts: threeWay,
      metadataRecognized: metadataRecognized,
    );
  }

  Never refuseSilentClampSafeRect() {
    throw const StudioException(safeRectOutsideCanvas, 'clamp');
  }

  Never refuseInsideCanvasClaim(SlotSafeRectView slot) {
    if (!slot.insideCanvas) {
      throw StudioException(safeRectOutsideCanvas, slot.slotId);
    }
    throw const StudioException(safeRectOutsideCanvas, 'already-inside');
  }

  Never refuseSelectionAsRedistribution() {
    throw const StudioException(selectionIsNotRedistribution);
  }

  Never refuseSharedEmbedWithoutRights(LicenseView license) {
    if (!license.mayEmbedInSharedTemplate) {
      throw const StudioException(rightsRequired, 'redistribute');
    }
    throw const StudioException(rightsRequired, 'already-redistributable');
  }

  Never refuseImplicitUpgradeOfOtherProjects() {
    throw const StudioException(
      pinUpgradeRequiresExplicitConfirmation,
      'implicit',
    );
  }

  Never refuseUnresolvedConflict(UpgradeConflictItem item) {
    if (item.requiresConfirmation) {
      throw StudioException(templateVersionConflict, item.path);
    }
    throw StudioException(templateVersionConflict, item.path);
  }

  Never refuseUnknownTemplateUpgrade() {
    throw const StudioException(unknownTemplate, 'upgrade');
  }

  Never refuseUnknownTemplateRebind() {
    throw const StudioException(unknownTemplate, 'rebind');
  }

  Never refuseApplyUpgrade() {
    throw const StudioException(
      pinUpgradeRequiresExplicitConfirmation,
      'apply',
    );
  }

  Never refuseImageDocumentOperator() {
    throw const StudioException(
      pinUpgradeRequiresExplicitConfirmation,
      'image-document-operator',
    );
  }
}
