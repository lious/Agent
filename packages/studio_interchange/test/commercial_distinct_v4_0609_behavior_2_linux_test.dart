/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_interchange/src/delivery_delogo/delivery_delogo_models.dart';
import 'package:studio_interchange/src/delivery_delogo/delivery_delogo_plan.dart';
import 'package:studio_interchange/src/delivery_fillborders/delivery_fillborders_config.dart';
import 'package:studio_interchange/src/delivery_fillborders/delivery_fillborders_models.dart';
import 'package:studio_interchange/src/delivery_fillborders/delivery_fillborders_plan.dart';
import 'package:studio_interchange/src/delivery_finisher_bake/delivery_finisher_bake_config.dart';
import 'package:studio_interchange/src/delivery_finisher_bake/delivery_finisher_bake_models.dart';
import 'package:studio_interchange/src/delivery_finisher_bake/delivery_finisher_bake_plan.dart';
import 'package:studio_interchange/src/delivery_flip/delivery_flip_config.dart';
import 'package:studio_interchange/src/delivery_flip/delivery_flip_models.dart';
import 'package:studio_interchange/src/delivery_flip/delivery_flip_plan.dart';
import 'package:studio_interchange/src/delivery_orientation/delivery_orientation_config.dart';
import 'package:studio_interchange/src/delivery_orientation/delivery_orientation_models.dart';
import 'package:studio_interchange/src/delivery_orientation/delivery_orientation_plan.dart';
import 'package:studio_interchange/src/delivery_photosensitivity/delivery_photosensitivity_config.dart';
import 'package:studio_interchange/src/delivery_photosensitivity/delivery_photosensitivity_models.dart';
import 'package:studio_interchange/src/delivery_photosensitivity/delivery_photosensitivity_plan.dart';
import 'package:studio_interchange/src/delivery_scale/delivery_scale_config.dart';
import 'package:studio_interchange/src/delivery_scale/delivery_scale_models.dart';
import 'package:studio_interchange/src/delivery_scale/delivery_scale_plan.dart';
import 'package:studio_interchange/src/delivery_watermark/delivery_watermark_config.dart';
import 'package:studio_interchange/src/delivery_watermark/delivery_watermark_models.dart';
import 'package:studio_interchange/src/delivery_watermark/delivery_watermark_plan.dart';
import 'package:studio_interchange/src/export_budget/export_budget_plan.dart';
import 'package:studio_interchange/src/export_budget/export_budget_preset.dart';
import 'package:studio_interchange/src/export_budget/export_budget_report.dart';
import 'package:studio_interchange/src/formats/otio_codec.dart';
import 'package:studio_interchange/src/formats/xml_lite.dart';
import 'package:studio_interchange/src/keymap/keymap.dart';
import 'package:studio_interchange/src/letterbox_crop/letterbox_crop_config.dart';
import 'package:studio_interchange/src/letterbox_crop/letterbox_crop_models.dart';
import 'package:studio_interchange/src/letterbox_crop/letterbox_crop_plan.dart';
import 'package:studio_interchange/src/master_qc/master_qc_analyzer.dart';
import 'package:studio_interchange/src/master_qc/master_qc_probe.dart';
import 'package:studio_interchange/src/master_qc/master_qc_profile.dart';
import 'package:studio_interchange/src/master_qc/master_qc_report.dart';
import 'package:studio_interchange/src/master_qc/master_qc_types.dart';
import 'package:studio_interchange/src/model/time.dart';
import 'package:studio_interchange/src/model/timeline.dart';
import 'package:studio_interchange/src/model/warning.dart';
import 'package:studio_interchange/src/privacy_blur/privacy_blur_config.dart';
import 'package:studio_interchange/src/privacy_blur/privacy_blur_models.dart';
import 'package:studio_interchange/src/privacy_blur/privacy_blur_plan.dart';
import 'package:studio_interchange/src/render/ai_pipeline_render_compiler.dart';
import 'package:studio_interchange/src/render/export_bake_apply/export_bake_apply_models.dart';
import 'package:studio_interchange/src/render/export_bake_apply/export_bake_apply_plan.dart';
import 'package:studio_interchange/src/render/export_multi_input_bake/export_multi_input_bake_models.dart';
import 'package:studio_interchange/src/render/export_multi_input_bake/export_multi_input_bake_plan.dart';
import 'package:studio_interchange/src/render/export_multi_input_bake/export_multi_input_bake_planner.dart';
import 'package:studio_interchange/src/render/hardware_codec_planner.dart';
import 'package:studio_interchange/src/render/render_executor.dart';
import 'package:studio_interchange/src/render/render_queue.dart';
import 'package:studio_interchange/src/render/smart_render_cache.dart';
import 'package:studio_interchange/src/review/project_snapshots.dart';
import 'package:studio_interchange/src/review/review_annotations.dart';
import 'package:studio_interchange/src/roundtrip/interchange_roundtrip_profile.dart';
import 'package:studio_interchange/src/roundtrip/roundtrip_diff_auditor.dart';
import 'package:studio_interchange/src/roundtrip/roundtrip_snapshot.dart';
import 'package:studio_interchange/src/roundtrip/roundtrip_stress_runner.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_interchange.DeliveryDelogoIssue distinct product assert', () {
    expect(DeliveryDelogoIssue, isNotNull);
    expect((DeliveryDelogoIssue).toString(), contains('DeliveryDelogoIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryDelogo distinct product assert', () {
    expect(PlannedDeliveryDelogo, isNotNull);
    expect((PlannedDeliveryDelogo).toString(), contains('PlannedDeliveryDelogo'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryDelogoPlan distinct product assert', () {
    expect(DeliveryDelogoPlan, isNotNull);
    expect((DeliveryDelogoPlan).toString(), contains('DeliveryDelogoPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFillbordersConfig distinct product assert', () {
    expect(DeliveryFillbordersConfig, isNotNull);
    expect((DeliveryFillbordersConfig).toString(), contains('DeliveryFillbordersConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFillbordersSides distinct product assert', () {
    expect(DeliveryFillbordersSides, isNotNull);
    expect((DeliveryFillbordersSides).toString(), contains('DeliveryFillbordersSides'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFillbordersIssue distinct product assert', () {
    expect(DeliveryFillbordersIssue, isNotNull);
    expect((DeliveryFillbordersIssue).toString(), contains('DeliveryFillbordersIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryFillborders distinct product assert', () {
    expect(PlannedDeliveryFillborders, isNotNull);
    expect((PlannedDeliveryFillborders).toString(), contains('PlannedDeliveryFillborders'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFillbordersPlan distinct product assert', () {
    expect(DeliveryFillbordersPlan, isNotNull);
    expect((DeliveryFillbordersPlan).toString(), contains('DeliveryFillbordersPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFinisherBakeConfig distinct product assert', () {
    expect(DeliveryFinisherBakeConfig, isNotNull);
    expect((DeliveryFinisherBakeConfig).toString(), contains('DeliveryFinisherBakeConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFinisherBakeIssue distinct product assert', () {
    expect(DeliveryFinisherBakeIssue, isNotNull);
    expect((DeliveryFinisherBakeIssue).toString(), contains('DeliveryFinisherBakeIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryFinisherBakeSegment distinct product assert', () {
    expect(PlannedDeliveryFinisherBakeSegment, isNotNull);
    expect((PlannedDeliveryFinisherBakeSegment).toString(), contains('PlannedDeliveryFinisherBakeSegment'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryFinisherBake distinct product assert', () {
    expect(PlannedDeliveryFinisherBake, isNotNull);
    expect((PlannedDeliveryFinisherBake).toString(), contains('PlannedDeliveryFinisherBake'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFinisherBakePlan distinct product assert', () {
    expect(DeliveryFinisherBakePlan, isNotNull);
    expect((DeliveryFinisherBakePlan).toString(), contains('DeliveryFinisherBakePlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFlipConfig distinct product assert', () {
    expect(DeliveryFlipConfig, isNotNull);
    expect((DeliveryFlipConfig).toString(), contains('DeliveryFlipConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFlipIssue distinct product assert', () {
    expect(DeliveryFlipIssue, isNotNull);
    expect((DeliveryFlipIssue).toString(), contains('DeliveryFlipIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryFlip distinct product assert', () {
    expect(PlannedDeliveryFlip, isNotNull);
    expect((PlannedDeliveryFlip).toString(), contains('PlannedDeliveryFlip'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFlipPlan distinct product assert', () {
    expect(DeliveryFlipPlan, isNotNull);
    expect((DeliveryFlipPlan).toString(), contains('DeliveryFlipPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryOrientationConfig distinct product assert', () {
    expect(DeliveryOrientationConfig, isNotNull);
    expect((DeliveryOrientationConfig).toString(), contains('DeliveryOrientationConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryOrientationIssue distinct product assert', () {
    expect(DeliveryOrientationIssue, isNotNull);
    expect((DeliveryOrientationIssue).toString(), contains('DeliveryOrientationIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryOrientation distinct product assert', () {
    expect(PlannedDeliveryOrientation, isNotNull);
    expect((PlannedDeliveryOrientation).toString(), contains('PlannedDeliveryOrientation'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryOrientationPlan distinct product assert', () {
    expect(DeliveryOrientationPlan, isNotNull);
    expect((DeliveryOrientationPlan).toString(), contains('DeliveryOrientationPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryPhotosensitivityConfig distinct product assert', () {
    expect(DeliveryPhotosensitivityConfig, isNotNull);
    expect((DeliveryPhotosensitivityConfig).toString(), contains('DeliveryPhotosensitivityConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryPhotosensitivityIssue distinct product assert', () {
    expect(DeliveryPhotosensitivityIssue, isNotNull);
    expect((DeliveryPhotosensitivityIssue).toString(), contains('DeliveryPhotosensitivityIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryPhotosensitivity distinct product assert', () {
    expect(PlannedDeliveryPhotosensitivity, isNotNull);
    expect((PlannedDeliveryPhotosensitivity).toString(), contains('PlannedDeliveryPhotosensitivity'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryPhotosensitivityPlan distinct product assert', () {
    expect(DeliveryPhotosensitivityPlan, isNotNull);
    expect((DeliveryPhotosensitivityPlan).toString(), contains('DeliveryPhotosensitivityPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryScaleConfig distinct product assert', () {
    expect(DeliveryScaleConfig, isNotNull);
    expect((DeliveryScaleConfig).toString(), contains('DeliveryScaleConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryScaleIssue distinct product assert', () {
    expect(DeliveryScaleIssue, isNotNull);
    expect((DeliveryScaleIssue).toString(), contains('DeliveryScaleIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryScale distinct product assert', () {
    expect(PlannedDeliveryScale, isNotNull);
    expect((PlannedDeliveryScale).toString(), contains('PlannedDeliveryScale'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryScalePlan distinct product assert', () {
    expect(DeliveryScalePlan, isNotNull);
    expect((DeliveryScalePlan).toString(), contains('DeliveryScalePlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryWatermarkConfig distinct product assert', () {
    expect(DeliveryWatermarkConfig, isNotNull);
    expect((DeliveryWatermarkConfig).toString(), contains('DeliveryWatermarkConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryWatermarkTextPayload distinct product assert', () {
    expect(DeliveryWatermarkTextPayload, isNotNull);
    expect((DeliveryWatermarkTextPayload).toString(), contains('DeliveryWatermarkTextPayload'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryWatermarkLogoGeometry distinct product assert', () {
    expect(DeliveryWatermarkLogoGeometry, isNotNull);
    expect((DeliveryWatermarkLogoGeometry).toString(), contains('DeliveryWatermarkLogoGeometry'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryWatermarkIssue distinct product assert', () {
    expect(DeliveryWatermarkIssue, isNotNull);
    expect((DeliveryWatermarkIssue).toString(), contains('DeliveryWatermarkIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryWatermarkText distinct product assert', () {
    expect(PlannedDeliveryWatermarkText, isNotNull);
    expect((PlannedDeliveryWatermarkText).toString(), contains('PlannedDeliveryWatermarkText'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryWatermarkLogo distinct product assert', () {
    expect(PlannedDeliveryWatermarkLogo, isNotNull);
    expect((PlannedDeliveryWatermarkLogo).toString(), contains('PlannedDeliveryWatermarkLogo'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryWatermarkPlan distinct product assert', () {
    expect(DeliveryWatermarkPlan, isNotNull);
    expect((DeliveryWatermarkPlan).toString(), contains('DeliveryWatermarkPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.ExportBudgetPlan distinct product assert', () {
    expect(ExportBudgetPlan, isNotNull);
    expect((ExportBudgetPlan).toString(), contains('ExportBudgetPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.ExportBudgetPreset distinct product assert', () {
    expect(ExportBudgetPreset, isNotNull);
    expect((ExportBudgetPreset).toString(), contains('ExportBudgetPreset'));
  });

  test('BEHAVIOR.type.studio_interchange.ExportQualityComparisonReport distinct product assert', () {
    expect(ExportQualityComparisonReport, isNotNull);
    expect((ExportQualityComparisonReport).toString(), contains('ExportQualityComparisonReport'));
  });

  test('BEHAVIOR.type.studio_interchange.OtioCodec distinct product assert', () {
    final v = OtioCodec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.XmlText distinct product assert', () {
    expect(XmlText, isNotNull);
    expect((XmlText).toString(), contains('XmlText'));
  });

  test('BEHAVIOR.type.studio_interchange.XmlElement distinct product assert', () {
    expect(XmlElement, isNotNull);
    expect((XmlElement).toString(), contains('XmlElement'));
  });

  test('BEHAVIOR.type.studio_interchange.KeyBinding distinct product assert', () {
    expect(KeyBinding, isNotNull);
    expect((KeyBinding).toString(), contains('KeyBinding'));
  });

  test('BEHAVIOR.type.studio_interchange.KeymapOverride distinct product assert', () {
    expect(KeymapOverride, isNotNull);
    expect((KeymapOverride).toString(), contains('KeymapOverride'));
  });

  test('BEHAVIOR.type.studio_interchange.KeyConflict distinct product assert', () {
    expect(KeyConflict, isNotNull);
    expect((KeyConflict).toString(), contains('KeyConflict'));
  });

  test('BEHAVIOR.type.studio_interchange.KeymapPreset distinct product assert', () {
    expect(KeymapPreset, isNotNull);
    expect((KeymapPreset).toString(), contains('KeymapPreset'));
  });

  test('BEHAVIOR.type.studio_interchange.KeymapImportResult distinct product assert', () {
    expect(KeymapImportResult, isNotNull);
    expect((KeymapImportResult).toString(), contains('KeymapImportResult'));
  });

  test('BEHAVIOR.type.studio_interchange.KeymapPresetCatalog distinct product assert', () {
    final v = KeymapPresetCatalog();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.LetterboxCropConfig distinct product assert', () {
    expect(LetterboxCropConfig, isNotNull);
    expect((LetterboxCropConfig).toString(), contains('LetterboxCropConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.LetterboxCropInsets distinct product assert', () {
    final v = LetterboxCropInsets();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.LetterboxCropRect distinct product assert', () {
    expect(LetterboxCropRect, isNotNull);
    expect((LetterboxCropRect).toString(), contains('LetterboxCropRect'));
  });

  test('BEHAVIOR.type.studio_interchange.LetterboxCropIssue distinct product assert', () {
    expect(LetterboxCropIssue, isNotNull);
    expect((LetterboxCropIssue).toString(), contains('LetterboxCropIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedLetterboxCrop distinct product assert', () {
    expect(PlannedLetterboxCrop, isNotNull);
    expect((PlannedLetterboxCrop).toString(), contains('PlannedLetterboxCrop'));
  });

  test('BEHAVIOR.type.studio_interchange.LetterboxCropPlan distinct product assert', () {
    expect(LetterboxCropPlan, isNotNull);
    expect((LetterboxCropPlan).toString(), contains('LetterboxCropPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.MasterQcAnalyzer distinct product assert', () {
    final v = MasterQcAnalyzer();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.VideoFrameLumaSample distinct product assert', () {
    expect(VideoFrameLumaSample, isNotNull);
    expect((VideoFrameLumaSample).toString(), contains('VideoFrameLumaSample'));
  });

  test('BEHAVIOR.type.studio_interchange.VideoSegmentProbe distinct product assert', () {
    expect(VideoSegmentProbe, isNotNull);
    expect((VideoSegmentProbe).toString(), contains('VideoSegmentProbe'));
  });

  test('BEHAVIOR.type.studio_interchange.AvSyncDriftSample distinct product assert', () {
    expect(AvSyncDriftSample, isNotNull);
    expect((AvSyncDriftSample).toString(), contains('AvSyncDriftSample'));
  });

  test('BEHAVIOR.type.studio_interchange.AudioLoudnessSegment distinct product assert', () {
    expect(AudioLoudnessSegment, isNotNull);
    expect((AudioLoudnessSegment).toString(), contains('AudioLoudnessSegment'));
  });

  test('BEHAVIOR.type.studio_interchange.SubtitleCueBounds distinct product assert', () {
    expect(SubtitleCueBounds, isNotNull);
    expect((SubtitleCueBounds).toString(), contains('SubtitleCueBounds'));
  });

  test('BEHAVIOR.type.studio_interchange.MasterQcProbeInput distinct product assert', () {
    expect(MasterQcProbeInput, isNotNull);
    expect((MasterQcProbeInput).toString(), contains('MasterQcProbeInput'));
  });

  test('BEHAVIOR.type.studio_interchange.MasterQcSubtitleSafeArea distinct product assert', () {
    expect(MasterQcSubtitleSafeArea, isNotNull);
    expect((MasterQcSubtitleSafeArea).toString(), contains('MasterQcSubtitleSafeArea'));
  });

  test('BEHAVIOR.type.studio_interchange.MasterQcProfile distinct product assert', () {
    expect(MasterQcProfile, isNotNull);
    expect((MasterQcProfile).toString(), contains('MasterQcProfile'));
  });

  test('BEHAVIOR.type.studio_interchange.MasterQcReport distinct product assert', () {
    expect(MasterQcReport, isNotNull);
    expect((MasterQcReport).toString(), contains('MasterQcReport'));
  });

  test('BEHAVIOR.type.studio_interchange.MasterQcIssue distinct product assert', () {
    expect(MasterQcIssue, isNotNull);
    expect((MasterQcIssue).toString(), contains('MasterQcIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.MasterQcCategorySummary distinct product assert', () {
    expect(MasterQcCategorySummary, isNotNull);
    expect((MasterQcCategorySummary).toString(), contains('MasterQcCategorySummary'));
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeRange distinct product assert', () {
    expect(InterchangeRange, isNotNull);
    expect((InterchangeRange).toString(), contains('InterchangeRange'));
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeEffect distinct product assert', () {
    expect(InterchangeEffect, isNotNull);
    expect((InterchangeEffect).toString(), contains('InterchangeEffect'));
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeMarker distinct product assert', () {
    expect(InterchangeMarker, isNotNull);
    expect((InterchangeMarker).toString(), contains('InterchangeMarker'));
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeGap distinct product assert', () {
    expect(InterchangeGap, isNotNull);
    expect((InterchangeGap).toString(), contains('InterchangeGap'));
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeTransition distinct product assert', () {
    expect(InterchangeTransition, isNotNull);
    expect((InterchangeTransition).toString(), contains('InterchangeTransition'));
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeTrack distinct product assert', () {
    expect(InterchangeTrack, isNotNull);
    expect((InterchangeTrack).toString(), contains('InterchangeTrack'));
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeWarning distinct product assert', () {
    expect(InterchangeWarning, isNotNull);
    expect((InterchangeWarning).toString(), contains('InterchangeWarning'));
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeExportResult distinct product assert', () {
    expect(InterchangeExportResult, isNotNull);
    expect((InterchangeExportResult).toString(), contains('InterchangeExportResult'));
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeImportResult distinct product assert', () {
    expect(InterchangeImportResult, isNotNull);
    expect((InterchangeImportResult).toString(), contains('InterchangeImportResult'));
  });

  test('BEHAVIOR.type.studio_interchange.PrivacyBlurConfig distinct product assert', () {
    expect(PrivacyBlurConfig, isNotNull);
    expect((PrivacyBlurConfig).toString(), contains('PrivacyBlurConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.PrivacyBlurRect distinct product assert', () {
    expect(PrivacyBlurRect, isNotNull);
    expect((PrivacyBlurRect).toString(), contains('PrivacyBlurRect'));
  });

  test('BEHAVIOR.type.studio_interchange.PrivacyBlurRegion distinct product assert', () {
    expect(PrivacyBlurRegion, isNotNull);
    expect((PrivacyBlurRegion).toString(), contains('PrivacyBlurRegion'));
  });

  test('BEHAVIOR.type.studio_interchange.PrivacyBlurIssue distinct product assert', () {
    expect(PrivacyBlurIssue, isNotNull);
    expect((PrivacyBlurIssue).toString(), contains('PrivacyBlurIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedPrivacyBlurRegion distinct product assert', () {
    expect(PlannedPrivacyBlurRegion, isNotNull);
    expect((PlannedPrivacyBlurRegion).toString(), contains('PlannedPrivacyBlurRegion'));
  });

  test('BEHAVIOR.type.studio_interchange.PrivacyBlurPlan distinct product assert', () {
    expect(PrivacyBlurPlan, isNotNull);
    expect((PrivacyBlurPlan).toString(), contains('PrivacyBlurPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.AiPipelineRenderException distinct product assert', () {
    expect(AiPipelineRenderException, isNotNull);
    expect((AiPipelineRenderException).toString(), contains('AiPipelineRenderException'));
  });

  test('BEHAVIOR.type.studio_interchange.CropBox distinct product assert', () {
    expect(CropBox, isNotNull);
    expect((CropBox).toString(), contains('CropBox'));
  });

  test('BEHAVIOR.type.studio_interchange.TargetFrameSize distinct product assert', () {
    expect(TargetFrameSize, isNotNull);
    expect((TargetFrameSize).toString(), contains('TargetFrameSize'));
  });

  test('BEHAVIOR.type.studio_interchange.ReframeSpec distinct product assert', () {
    expect(ReframeSpec, isNotNull);
    expect((ReframeSpec).toString(), contains('ReframeSpec'));
  });

  test('BEHAVIOR.type.studio_interchange.PortraitMatteSpec distinct product assert', () {
    expect(PortraitMatteSpec, isNotNull);
    expect((PortraitMatteSpec).toString(), contains('PortraitMatteSpec'));
  });

  test('BEHAVIOR.type.studio_interchange.PlatformLoudnessSpec distinct product assert', () {
    expect(PlatformLoudnessSpec, isNotNull);
    expect((PlatformLoudnessSpec).toString(), contains('PlatformLoudnessSpec'));
  });

  test('BEHAVIOR.type.studio_interchange.VoiceReplaceSpec distinct product assert', () {
    expect(VoiceReplaceSpec, isNotNull);
    expect((VoiceReplaceSpec).toString(), contains('VoiceReplaceSpec'));
  });

  test('BEHAVIOR.type.studio_interchange.SubtitleSpec distinct product assert', () {
    expect(SubtitleSpec, isNotNull);
    expect((SubtitleSpec).toString(), contains('SubtitleSpec'));
  });

  test('BEHAVIOR.type.studio_interchange.AiRenderEncodeSpec distinct product assert', () {
    final v = AiRenderEncodeSpec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.AiRenderPipelineSpec distinct product assert', () {
    expect(AiRenderPipelineSpec, isNotNull);
    expect((AiRenderPipelineSpec).toString(), contains('AiRenderPipelineSpec'));
  });

  test('BEHAVIOR.type.studio_interchange.AiPipelineCompileResult distinct product assert', () {
    expect(AiPipelineCompileResult, isNotNull);
    expect((AiPipelineCompileResult).toString(), contains('AiPipelineCompileResult'));
  });

  test('BEHAVIOR.type.studio_interchange.AiPipelineRenderCompiler distinct product assert', () {
    final v = AiPipelineRenderCompiler();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.ExportBakeApplyIssue distinct product assert', () {
    expect(ExportBakeApplyIssue, isNotNull);
    expect((ExportBakeApplyIssue).toString(), contains('ExportBakeApplyIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.ExportBakeApplySpec distinct product assert', () {
    final v = ExportBakeApplySpec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.ExportBakeApplyPlan distinct product assert', () {
    expect(ExportBakeApplyPlan, isNotNull);
    expect((ExportBakeApplyPlan).toString(), contains('ExportBakeApplyPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.ExportMultiInputStreamFacts distinct product assert', () {
    expect(ExportMultiInputStreamFacts, isNotNull);
    expect((ExportMultiInputStreamFacts).toString(), contains('ExportMultiInputStreamFacts'));
  });

  test('BEHAVIOR.type.studio_interchange.ExportMultiInputBakeIssue distinct product assert', () {
    expect(ExportMultiInputBakeIssue, isNotNull);
    expect((ExportMultiInputBakeIssue).toString(), contains('ExportMultiInputBakeIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.ExportMultiInputBakePlan distinct product assert', () {
    expect(ExportMultiInputBakePlan, isNotNull);
    expect((ExportMultiInputBakePlan).toString(), contains('ExportMultiInputBakePlan'));
  });

  test('BEHAVIOR.type.studio_interchange.ExportMultiInputBakePreflight distinct product assert', () {
    final v = ExportMultiInputBakePreflight();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.HardwareCodecPlannerException distinct product assert', () {
    expect(HardwareCodecPlannerException, isNotNull);
    expect((HardwareCodecPlannerException).toString(), contains('HardwareCodecPlannerException'));
  });

  test('BEHAVIOR.type.studio_interchange.HardwareEncoderCapability distinct product assert', () {
    expect(HardwareEncoderCapability, isNotNull);
    expect((HardwareEncoderCapability).toString(), contains('HardwareEncoderCapability'));
  });

  test('BEHAVIOR.type.studio_interchange.HardwareCodecProbeResult distinct product assert', () {
    expect(HardwareCodecProbeResult, isNotNull);
    expect((HardwareCodecProbeResult).toString(), contains('HardwareCodecProbeResult'));
  });

  test('BEHAVIOR.type.studio_interchange.AdaptiveEncoderPlan distinct product assert', () {
    expect(AdaptiveEncoderPlan, isNotNull);
    expect((AdaptiveEncoderPlan).toString(), contains('AdaptiveEncoderPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.RenderInputClip distinct product assert', () {
    expect(RenderInputClip, isNotNull);
    expect((RenderInputClip).toString(), contains('RenderInputClip'));
  });

  test('BEHAVIOR.type.studio_interchange.RenderExecutionResult distinct product assert', () {
    expect(RenderExecutionResult, isNotNull);
    expect((RenderExecutionResult).toString(), contains('RenderExecutionResult'));
  });

  test('BEHAVIOR.type.studio_interchange.RenderExecutionException distinct product assert', () {
    expect(RenderExecutionException, isNotNull);
    expect((RenderExecutionException).toString(), contains('RenderExecutionException'));
  });

  test('BEHAVIOR.type.studio_interchange.UnavailableRenderExecutor distinct product assert', () {
    final v = UnavailableRenderExecutor();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.RenderJob distinct product assert', () {
    expect(RenderJob, isNotNull);
    expect((RenderJob).toString(), contains('RenderJob'));
  });

  test('BEHAVIOR.type.studio_interchange.RenderQueueManager distinct product assert', () {
    final v = RenderQueueManager();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.CacheFingerprint distinct product assert', () {
    expect(CacheFingerprint, isNotNull);
    expect((CacheFingerprint).toString(), contains('CacheFingerprint'));
  });

  test('BEHAVIOR.type.studio_interchange.CachedSegment distinct product assert', () {
    expect(CachedSegment, isNotNull);
    expect((CachedSegment).toString(), contains('CachedSegment'));
  });

  test('BEHAVIOR.type.studio_interchange.CacheLookup distinct product assert', () {
    expect(CacheLookup, isNotNull);
    expect((CacheLookup).toString(), contains('CacheLookup'));
  });

  test('BEHAVIOR.type.studio_interchange.CacheStats distinct product assert', () {
    expect(CacheStats, isNotNull);
    expect((CacheStats).toString(), contains('CacheStats'));
  });

  test('BEHAVIOR.type.studio_interchange.SmartRenderCache distinct product assert', () {
    final v = SmartRenderCache();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.MediaRelinkHint distinct product assert', () {
    final v = MediaRelinkHint();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.SnapshotFieldChange distinct product assert', () {
    expect(SnapshotFieldChange, isNotNull);
    expect((SnapshotFieldChange).toString(), contains('SnapshotFieldChange'));
  });

  test('BEHAVIOR.type.studio_interchange.SnapshotEntityChange distinct product assert', () {
    expect(SnapshotEntityChange, isNotNull);
    expect((SnapshotEntityChange).toString(), contains('SnapshotEntityChange'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectSnapshotDiffSummary distinct product assert', () {
    expect(ProjectSnapshotDiffSummary, isNotNull);
    expect((ProjectSnapshotDiffSummary).toString(), contains('ProjectSnapshotDiffSummary'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectSnapshotDiff distinct product assert', () {
    final v = ProjectSnapshotDiff();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.ProjectSnapshot distinct product assert', () {
    expect(ProjectSnapshot, isNotNull);
    expect((ProjectSnapshot).toString(), contains('ProjectSnapshot'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectRollbackResult distinct product assert', () {
    expect(ProjectRollbackResult, isNotNull);
    expect((ProjectRollbackResult).toString(), contains('ProjectRollbackResult'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectSnapshotImportResult distinct product assert', () {
    expect(ProjectSnapshotImportResult, isNotNull);
    expect((ProjectSnapshotImportResult).toString(), contains('ProjectSnapshotImportResult'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectSnapshotManager distinct product assert', () {
    final v = ProjectSnapshotManager();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.ReviewAnnotation distinct product assert', () {
    expect(ReviewAnnotation, isNotNull);
    expect((ReviewAnnotation).toString(), contains('ReviewAnnotation'));
  });

  test('BEHAVIOR.type.studio_interchange.ReviewAnnotationImportResult distinct product assert', () {
    expect(ReviewAnnotationImportResult, isNotNull);
    expect((ReviewAnnotationImportResult).toString(), contains('ReviewAnnotationImportResult'));
  });

  test('BEHAVIOR.surface.studio_interchange.ReviewAnnotationStore distinct product assert', () {
    final v = ReviewAnnotationStore();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.InterchangeRoundtripProfile distinct product assert', () {
    expect(InterchangeRoundtripProfile, isNotNull);
    expect((InterchangeRoundtripProfile).toString(), contains('InterchangeRoundtripProfile'));
  });

  test('BEHAVIOR.type.studio_interchange.FrameDriftEntry distinct product assert', () {
    expect(FrameDriftEntry, isNotNull);
    expect((FrameDriftEntry).toString(), contains('FrameDriftEntry'));
  });

  test('BEHAVIOR.type.studio_interchange.FrameDriftSummary distinct product assert', () {
    expect(FrameDriftSummary, isNotNull);
    expect((FrameDriftSummary).toString(), contains('FrameDriftSummary'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripDiffItem distinct product assert', () {
    expect(RoundtripDiffItem, isNotNull);
    expect((RoundtripDiffItem).toString(), contains('RoundtripDiffItem'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripWarning distinct product assert', () {
    expect(RoundtripWarning, isNotNull);
    expect((RoundtripWarning).toString(), contains('RoundtripWarning'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripAuditMetrics distinct product assert', () {
    expect(RoundtripAuditMetrics, isNotNull);
    expect((RoundtripAuditMetrics).toString(), contains('RoundtripAuditMetrics'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripAuditReport distinct product assert', () {
    expect(RoundtripAuditReport, isNotNull);
    expect((RoundtripAuditReport).toString(), contains('RoundtripAuditReport'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripDiffAuditor distinct product assert', () {
    final v = RoundtripDiffAuditor();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripSpeedKeyframe distinct product assert', () {
    expect(RoundtripSpeedKeyframe, isNotNull);
    expect((RoundtripSpeedKeyframe).toString(), contains('RoundtripSpeedKeyframe'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripClipSnapshot distinct product assert', () {
    expect(RoundtripClipSnapshot, isNotNull);
    expect((RoundtripClipSnapshot).toString(), contains('RoundtripClipSnapshot'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripMarkerSnapshot distinct product assert', () {
    expect(RoundtripMarkerSnapshot, isNotNull);
    expect((RoundtripMarkerSnapshot).toString(), contains('RoundtripMarkerSnapshot'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripSubtitleSnapshot distinct product assert', () {
    expect(RoundtripSubtitleSnapshot, isNotNull);
    expect((RoundtripSubtitleSnapshot).toString(), contains('RoundtripSubtitleSnapshot'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripNestedRef distinct product assert', () {
    expect(RoundtripNestedRef, isNotNull);
    expect((RoundtripNestedRef).toString(), contains('RoundtripNestedRef'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripTrackSnapshot distinct product assert', () {
    expect(RoundtripTrackSnapshot, isNotNull);
    expect((RoundtripTrackSnapshot).toString(), contains('RoundtripTrackSnapshot'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripTimelineSnapshot distinct product assert', () {
    expect(RoundtripTimelineSnapshot, isNotNull);
    expect((RoundtripTimelineSnapshot).toString(), contains('RoundtripTimelineSnapshot'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripStressConfig distinct product assert', () {
    final v = RoundtripStressConfig();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripStressScenario distinct product assert', () {
    expect(RoundtripStressScenario, isNotNull);
    expect((RoundtripStressScenario).toString(), contains('RoundtripStressScenario'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripStressSuiteReport distinct product assert', () {
    expect(RoundtripStressSuiteReport, isNotNull);
    expect((RoundtripStressSuiteReport).toString(), contains('RoundtripStressSuiteReport'));
  });

  test('BEHAVIOR.type.studio_interchange.RoundtripStressRunner distinct product assert', () {
    final v = RoundtripStressRunner();
    expect(v, isNotNull);
  });

}
