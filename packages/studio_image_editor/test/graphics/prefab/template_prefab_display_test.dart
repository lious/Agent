import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_image_editor/graphic_asset.dart';
import 'package:studio_image_editor/image_codes.dart';
import 'package:studio_image_editor/layer.dart';
import 'package:studio_image_editor/template_catalog.dart';
import 'package:studio_image_editor/template_pack.dart';
import 'package:studio_image_editor/template_prefab_display.dart';
import 'package:test/test.dart';

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

const _hash1 =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hash2 =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

void expectClosedPack(PackDisplayView view) {
  expect(view.presentedAsStickerProduct, isFalse);
  expect(view.imageDocumentOperatorsInvented, isFalse);
  expect(view.widgetTreeInvented, isFalse);
  expect(view.semanticTreeWidgetInvented, isFalse);
  expect(view.foundationAppRewritten, isFalse);
  expect(view.i004AssetAttachOpened, isFalse);
  expect(view.documentWrites, 0);
  expect(view.userVersion, 9);
}

void expectClosedUpgrade(PinUpgradeView view) {
  expect(view.applied, isFalse);
  expect(view.imageDocumentOperatorsInvented, isFalse);
  expect(view.widgetTreeInvented, isFalse);
  expect(view.foundationAppRewritten, isFalse);
  expect(view.i004AssetAttachOpened, isFalse);
  expect(view.documentWrites, 0);
  expect(view.userVersion, 9);
}

TemplatePack packWithSafeRect(List<num> safeRect) {
  return TemplatePack(
    id: 'tmpl-test-safe-rect',
    name: 'Test pack',
    family: 'photo-card',
    width: 1080,
    height: 1080,
    layers: [ImageLayer(id: 'ly-photo', kind: LayerKind.image, name: 'photo')],
    slots: [
      TemplateSlot(
        id: 'slot-photo',
        layerId: 'ly-photo',
        kind: SlotKind.image,
        required: true,
        safeRect: safeRect,
      ),
    ],
  );
}

void main() {
  const display = TemplatePrefabDisplay();

  test('official catalog slots present safeRect inside the pack canvas', () {
    for (final pack in OfficialTemplateCatalog.all()) {
      final view = display.presentPack(pack);
      expect(view.packId, pack.id);
      expect(view.width, pack.width);
      expect(view.height, pack.height);
      expect(view.slots, isNotEmpty);
      for (final slot in view.slots) {
        expect(slot.safeRect, hasLength(4));
        expect(slot.insideCanvas, isTrue, reason: '${pack.id} ${slot.slotId}');
        expect(slot.kind, isNotEmpty);
        expect(slot.fit, isNotEmpty);
      }
      expectClosedPack(view);
    }
    expect(
      OfficialTemplateCatalog.all().map((p) => p.family).toSet(),
      containsAll({'photo-card', 'paper-collage', 'brand-card'}),
    );

    final outside = display.presentPack(packWithSafeRect([80, 80, 1200, 100]));
    expect(outside.slots.single.insideCanvas, isFalse);
    expect(
      () => display.refuseInsideCanvasClaim(outside.slots.single),
      failsCode(safeRectOutsideCanvas),
    );
    expect(display.refuseSilentClampSafeRect, failsCode(safeRectOutsideCanvas));

    final negative = display.presentPack(packWithSafeRect([-10, 0, 100, 100]));
    expect(negative.slots.single.insideCanvas, isFalse);
  });

  test('selection is not redistribution; shared embed needs a live right', () {
    final ordinary = display.presentLicense(
      rightsId: 'rights-ordinary',
      redistributable: false,
      allowedUses: const ['libraryUse'],
      subjectKind: 'ordinary',
    );
    expect(ordinary.selectionGrantsRedistribution, isFalse);
    expect(ordinary.mayEmbedInSharedTemplate, isFalse);
    expect(ordinary.subjectKind, 'ordinary');
    expect(
      display.refuseSelectionAsRedistribution,
      failsCode(selectionIsNotRedistribution),
    );
    expect(
      () => display.refuseSharedEmbedWithoutRights(ordinary),
      failsCode(rightsRequired),
    );

    final allowed = display.presentLicense(
      rightsId: 'rights-share',
      redistributable: true,
      allowedUses: const ['libraryUse', 'redistribute'],
      subjectKind: 'portrait',
    );
    expect(allowed.mayEmbedInSharedTemplate, isTrue);
    expect(allowed.selectionGrantsRedistribution, isFalse);
    expect(allowed.subjectKind, 'portrait');
    expect(allowed.documentWrites, 0);
    expect(allowed.userVersion, 9);
  });

  test(
    'publishing a new head leaves other project pins at the old version',
    () {
      final pinV1 = GraphicPin(id: 'graphic-lan', version: 1, hash: _hash1);
      final pinV2 = GraphicPin(id: 'graphic-lan', version: 2, hash: _hash2);
      final view = display.presentPinUpgrade(
        head: pinV2,
        projectPins: [
          ProjectPinSnapshot(projectId: 'P', pinned: pinV1),
          ProjectPinSnapshot(projectId: 'Q', pinned: pinV1),
        ],
      );
      expect(view.projects, hasLength(2));
      for (final project in view.projects) {
        expect(project.pinned.version, 1);
        expect(project.head.version, 2);
        expect(project.remainsAtPinnedUnlessExplicitlyUpgraded, isTrue);
        expect(project.wouldMoveIfHeadPublishedWithoutExplicitUpgrade, isFalse);
      }
      expect(
        display.refuseImplicitUpgradeOfOtherProjects,
        failsCode(pinUpgradeRequiresExplicitConfirmation),
      );
      expectClosedUpgrade(view);
    },
  );

  test(
    'three-way conflicts need confirmation; unknown metadata blocks upgrade',
    () {
      final pinV2 = GraphicPin(id: 'tmpl-lan', version: 2, hash: _hash2);
      final conflict = const UpgradeConflictItem(
        path: 'slots/slot-title/defaultText',
        base: 'Title',
        local: 'Local title',
        next: 'New title',
      );
      expect(conflict.requiresConfirmation, isTrue);
      final view = display.presentPinUpgrade(
        head: pinV2,
        projectPins: const [],
        threeWay: [conflict],
      );
      expect(view.conflicts.single.requiresConfirmation, isTrue);
      expect(view.applied, isFalse);
      expect(
        () => display.refuseUnresolvedConflict(view.conflicts.single),
        failsCode(templateVersionConflict),
      );
      expect(
        display.refuseApplyUpgrade,
        failsCode(pinUpgradeRequiresExplicitConfirmation),
      );
      expect(
        display.refuseImageDocumentOperator,
        failsCode(pinUpgradeRequiresExplicitConfirmation),
      );

      final unknown = display.presentPinUpgrade(
        head: pinV2,
        projectPins: const [],
        metadataRecognized: false,
      );
      expect(unknown.upgradeRefusedBecauseUnknownTemplate, isTrue);
      expect(unknown.applied, isFalse);
      expect(display.refuseUnknownTemplateUpgrade, failsCode(unknownTemplate));
      expect(display.refuseUnknownTemplateRebind, failsCode(unknownTemplate));
      expectClosedUpgrade(unknown);
    },
  );

  test('official families are design samples, not a sticker product or widget tree', () {
    final view = display.presentPack(OfficialTemplateCatalog.all().first);
    expect(view.presentedAsStickerProduct, isFalse);
    expect(view.widgetTreeInvented, isFalse);
    expect(view.semanticTreeWidgetInvented, isFalse);
    expect(view.foundationAppRewritten, isFalse);
    expect(view.i004AssetAttachOpened, isFalse);
    expect(view.imageDocumentOperatorsInvented, isFalse);
    expectClosedPack(view);
  });
}
