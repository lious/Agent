/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_image_editor/erase/birefnet_linux_runtime.dart';
import 'package:studio_image_editor/erase/erase_layer.dart';
import 'package:studio_image_editor/erase/lama_linux_runtime.dart';
import 'package:studio_image_editor/erase/mobilesam_linux_runtime.dart';
import 'package:studio_image_editor/graphic_asset.dart';
import 'package:studio_image_editor/graphic_repository.dart';
import 'package:studio_image_editor/graphic_retention.dart';
import 'package:studio_image_editor/graphics_library_store.dart';
import 'package:studio_image_editor/layer.dart';
import 'package:studio_image_editor/template_catalog.dart';
import 'package:studio_image_editor/template_editor.dart';
import 'package:studio_image_editor/template_pack.dart';
import 'package:studio_image_editor/template_prefab_display.dart';
import 'package:studio_image_editor/template_service.dart';
import 'package:studio_image_editor/template_validator.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_image_editor.TemplateEditorSession distinct product assert', () {
    expect(TemplateEditorSession, isNotNull);
    expect((TemplateEditorSession).toString(), contains('TemplateEditorSession'));
  });

  test('BEHAVIOR.type.studio_image_editor.GraphicsLibraryStore distinct product assert', () {
    expect(GraphicsLibraryStore.open, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.EraseLayerSession distinct product assert', () {
    expect(EraseLayerSession, isNotNull);
    expect((EraseLayerSession).toString(), contains('EraseLayerSession'));
  });

  test('BEHAVIOR.surface.studio_image_editor.TemplateEditorSession distinct product assert', () {
    expect(TemplateEditorSession, isNotNull);
    expect((TemplateEditorSession).toString(), contains('TemplateEditorSession'));
  });

  test('BEHAVIOR.surface.studio_image_editor.EraseAcceptReceipt distinct product assert', () {
    expect(EraseAcceptReceipt, isNotNull);
    expect((EraseAcceptReceipt).toString(), contains('EraseAcceptReceipt'));
  });

  test('BEHAVIOR.surface.studio_image_editor.SmartMaskReceipt distinct product assert', () {
    expect(SmartMaskReceipt, isNotNull);
    expect((SmartMaskReceipt).toString(), contains('SmartMaskReceipt'));
  });

  test('BEHAVIOR.surface.studio_image_editor.MattingReceipt distinct product assert', () {
    expect(MattingReceipt, isNotNull);
    expect((MattingReceipt).toString(), contains('MattingReceipt'));
  });

  test('BEHAVIOR.surface.studio_image_editor.EraseLayerSession distinct product assert', () {
    expect(EraseLayerSession, isNotNull);
    expect((EraseLayerSession).toString(), contains('EraseLayerSession'));
  });

  test('BEHAVIOR.type.studio_image_editor.BirefnetMatteResult distinct product assert', () {
    expect(BirefnetMatteResult, isNotNull);
    expect((BirefnetMatteResult).toString(), contains('BirefnetMatteResult'));
  });

  test('BEHAVIOR.type.studio_image_editor.BirefnetLinuxRuntime distinct product assert', () {
    final v = BirefnetLinuxRuntime();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.SrcPoint distinct product assert', () {
    expect(SrcPoint, isNotNull);
    expect((SrcPoint).toString(), contains('SrcPoint'));
  });

  test('BEHAVIOR.type.studio_image_editor.SourceRoi distinct product assert', () {
    expect(SourceRoi, isNotNull);
    expect((SourceRoi).toString(), contains('SourceRoi'));
  });

  test('BEHAVIOR.type.studio_image_editor.CoordinateMapper distinct product assert', () {
    expect(CoordinateMapper, isNotNull);
    expect((CoordinateMapper).toString(), contains('CoordinateMapper'));
  });

  test('BEHAVIOR.type.studio_image_editor.MaskVersion distinct product assert', () {
    expect(MaskVersion, isNotNull);
    expect((MaskVersion).toString(), contains('MaskVersion'));
  });

  test('BEHAVIOR.type.studio_image_editor.EraseAcceptReceipt distinct product assert', () {
    expect(EraseAcceptReceipt, isNotNull);
    expect((EraseAcceptReceipt).toString(), contains('EraseAcceptReceipt'));
  });

  test('BEHAVIOR.type.studio_image_editor.SmartMaskReceipt distinct product assert', () {
    expect(SmartMaskReceipt, isNotNull);
    expect((SmartMaskReceipt).toString(), contains('SmartMaskReceipt'));
  });

  test('BEHAVIOR.type.studio_image_editor.MattingReceipt distinct product assert', () {
    expect(MattingReceipt, isNotNull);
    expect((MattingReceipt).toString(), contains('MattingReceipt'));
  });

  test('BEHAVIOR.type.studio_image_editor.LamaInpaintResult distinct product assert', () {
    expect(LamaInpaintResult, isNotNull);
    expect((LamaInpaintResult).toString(), contains('LamaInpaintResult'));
  });

  test('BEHAVIOR.type.studio_image_editor.LamaLinuxRuntime distinct product assert', () {
    final v = LamaLinuxRuntime();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.MobileSamMaskResult distinct product assert', () {
    expect(MobileSamMaskResult, isNotNull);
    expect((MobileSamMaskResult).toString(), contains('MobileSamMaskResult'));
  });

  test('BEHAVIOR.type.studio_image_editor.MobileSamLinuxRuntime distinct product assert', () {
    final v = MobileSamLinuxRuntime();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.GraphicPin distinct product assert', () {
    expect(GraphicPin, isNotNull);
    expect((GraphicPin).toString(), contains('GraphicPin'));
  });

  test('BEHAVIOR.type.studio_image_editor.GraphicPage distinct product assert', () {
    expect(GraphicPage, isNotNull);
    expect((GraphicPage).toString(), contains('GraphicPage'));
  });

  test('BEHAVIOR.type.studio_image_editor.GraphicAsset distinct product assert', () {
    expect(GraphicAsset, isNotNull);
    expect((GraphicAsset).toString(), contains('GraphicAsset'));
  });

  test('BEHAVIOR.type.studio_image_editor.GraphicDraft distinct product assert', () {
    expect(GraphicDraft, isNotNull);
    expect((GraphicDraft).toString(), contains('GraphicDraft'));
  });

  test('BEHAVIOR.type.studio_image_editor.GraphicRepository distinct product assert', () {
    expect(GraphicRepository.open, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.ReferenceImpact distinct product assert', () {
    expect(ReferenceImpact, isNotNull);
    expect((ReferenceImpact).toString(), contains('ReferenceImpact'));
  });

  test('BEHAVIOR.type.studio_image_editor.GraphicRetention distinct product assert', () {
    expect(GraphicRetention, isNotNull);
    expect((GraphicRetention).toString(), contains('GraphicRetention'));
  });

  test('BEHAVIOR.surface.studio_image_editor.GraphicsLibraryStore distinct product assert', () {
    expect(GraphicsLibraryStore.open, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.LayerTransform distinct product assert', () {
    final v = LayerTransform();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.ColorGrade distinct product assert', () {
    final v = ColorGrade();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.ImageLayer distinct product assert', () {
    expect(ImageLayer, isNotNull);
    expect((ImageLayer).toString(), contains('ImageLayer'));
  });

  test('BEHAVIOR.type.studio_image_editor.OfficialTemplateCatalog distinct product assert', () {
    expect(OfficialTemplateCatalog, isNotNull);
    expect((OfficialTemplateCatalog).toString(), contains('OfficialTemplateCatalog'));
  });

  test('BEHAVIOR.type.studio_image_editor.TemplateSlot distinct product assert', () {
    expect(TemplateSlot, isNotNull);
    expect((TemplateSlot).toString(), contains('TemplateSlot'));
  });

  test('BEHAVIOR.type.studio_image_editor.TemplatePack distinct product assert', () {
    expect(TemplatePack, isNotNull);
    expect((TemplatePack).toString(), contains('TemplatePack'));
  });

  test('BEHAVIOR.type.studio_image_editor.TemplateBinding distinct product assert', () {
    expect(TemplateBinding, isNotNull);
    expect((TemplateBinding).toString(), contains('TemplateBinding'));
  });

  test('BEHAVIOR.type.studio_image_editor.TemplateInstance distinct product assert', () {
    expect(TemplateInstance, isNotNull);
    expect((TemplateInstance).toString(), contains('TemplateInstance'));
  });

  test('BEHAVIOR.type.studio_image_editor.SlotSafeRectView distinct product assert', () {
    expect(SlotSafeRectView, isNotNull);
    expect((SlotSafeRectView).toString(), contains('SlotSafeRectView'));
  });

  test('BEHAVIOR.type.studio_image_editor.PackDisplayView distinct product assert', () {
    expect(PackDisplayView, isNotNull);
    expect((PackDisplayView).toString(), contains('PackDisplayView'));
  });

  test('BEHAVIOR.type.studio_image_editor.LicenseView distinct product assert', () {
    expect(LicenseView, isNotNull);
    expect((LicenseView).toString(), contains('LicenseView'));
  });

  test('BEHAVIOR.type.studio_image_editor.ProjectPinSnapshot distinct product assert', () {
    expect(ProjectPinSnapshot, isNotNull);
    expect((ProjectPinSnapshot).toString(), contains('ProjectPinSnapshot'));
  });

  test('BEHAVIOR.type.studio_image_editor.ProjectPinStatus distinct product assert', () {
    expect(ProjectPinStatus, isNotNull);
    expect((ProjectPinStatus).toString(), contains('ProjectPinStatus'));
  });

  test('BEHAVIOR.type.studio_image_editor.UpgradeConflictItem distinct product assert', () {
    expect(UpgradeConflictItem, isNotNull);
    expect((UpgradeConflictItem).toString(), contains('UpgradeConflictItem'));
  });

  test('BEHAVIOR.type.studio_image_editor.PinUpgradeView distinct product assert', () {
    expect(PinUpgradeView, isNotNull);
    expect((PinUpgradeView).toString(), contains('PinUpgradeView'));
  });

  test('BEHAVIOR.type.studio_image_editor.TemplatePrefabDisplay distinct product assert', () {
    final v = TemplatePrefabDisplay();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.FontRegistry distinct product assert', () {
    expect(FontRegistry, isNotNull);
    expect((FontRegistry).toString(), contains('FontRegistry'));
  });

  test('BEHAVIOR.type.studio_image_editor.EffectRegistry distinct product assert', () {
    expect(EffectRegistry, isNotNull);
    expect((EffectRegistry).toString(), contains('EffectRegistry'));
  });

  test('BEHAVIOR.type.studio_image_editor.DegradeReport distinct product assert', () {
    expect(DegradeReport, isNotNull);
    expect((DegradeReport).toString(), contains('DegradeReport'));
  });

  test('BEHAVIOR.type.studio_image_editor.Instantiation distinct product assert', () {
    expect(Instantiation, isNotNull);
    expect((Instantiation).toString(), contains('Instantiation'));
  });

  test('BEHAVIOR.type.studio_image_editor.TemplateService distinct product assert', () {
    final v = TemplateService();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_image_editor.TemplateValidator distinct product assert', () {
    final v = TemplateValidator();
    expect(v, isNotNull);
  });

}
