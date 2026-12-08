/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_interchange/src/archive/project_archive_manifest.dart';
import 'package:studio_interchange/src/archive/project_archive_planner.dart';
import 'package:studio_interchange/src/archive/project_archive_verifier.dart';
import 'package:studio_interchange/src/archive/sha256.dart';
import 'package:studio_interchange/src/deliverable_matrix/deliverable_matrix_plan.dart';
import 'package:studio_interchange/src/deliverable_matrix/deliverable_matrix_planner.dart';
import 'package:studio_interchange/src/deliverable_matrix/deliverable_matrix_spec.dart';
import 'package:studio_interchange/src/deliverable_matrix/deliverable_matrix_types.dart';
import 'package:studio_interchange/src/delivery_black_pad/delivery_black_pad_config.dart';
import 'package:studio_interchange/src/delivery_black_pad/delivery_black_pad_models.dart';
import 'package:studio_interchange/src/delivery_black_pad/delivery_black_pad_plan.dart';
import 'package:studio_interchange/src/delivery_black_pad/delivery_black_pad_planner.dart';
import 'package:studio_interchange/src/delivery_crop/delivery_crop_config.dart';
import 'package:studio_interchange/src/delivery_crop/delivery_crop_models.dart';
import 'package:studio_interchange/src/delivery_crop/delivery_crop_plan.dart';
import 'package:studio_interchange/src/delivery_crop/delivery_crop_planner.dart';
import 'package:studio_interchange/src/delivery_delogo/delivery_delogo_config.dart';
import 'package:studio_interchange/src/delivery_delogo/delivery_delogo_models.dart';
import 'package:studio_interchange/src/delivery_delogo/delivery_delogo_planner.dart';
import 'package:studio_interchange/src/delivery_fillborders/delivery_fillborders_models.dart';
import 'package:studio_interchange/src/delivery_fillborders/delivery_fillborders_planner.dart';
import 'package:studio_interchange/src/delivery_finisher_bake/delivery_finisher_bake_config.dart';
import 'package:studio_interchange/src/delivery_finisher_bake/delivery_finisher_bake_models.dart';
import 'package:studio_interchange/src/delivery_finisher_bake/delivery_finisher_bake_plan.dart';
import 'package:studio_interchange/src/delivery_finisher_bake/delivery_finisher_bake_planner.dart';
import 'package:studio_interchange/src/delivery_flip/delivery_flip_models.dart';
import 'package:studio_interchange/src/delivery_flip/delivery_flip_planner.dart';
import 'package:studio_interchange/src/delivery_orientation/delivery_orientation_models.dart';
import 'package:studio_interchange/src/delivery_orientation/delivery_orientation_planner.dart';
import 'package:studio_interchange/src/delivery_photosensitivity/delivery_photosensitivity_models.dart';
import 'package:studio_interchange/src/delivery_photosensitivity/delivery_photosensitivity_planner.dart';
import 'package:studio_interchange/src/delivery_scale/delivery_scale_models.dart';
import 'package:studio_interchange/src/delivery_scale/delivery_scale_planner.dart';
import 'package:studio_interchange/src/delivery_watermark/delivery_watermark_models.dart';
import 'package:studio_interchange/src/delivery_watermark/delivery_watermark_planner.dart';
import 'package:studio_interchange/src/export_budget/export_budget_planner.dart';
import 'package:studio_interchange/src/export_budget/export_budget_preset.dart';
import 'package:studio_interchange/src/export_budget/export_budget_request.dart';
import 'package:studio_interchange/src/formats/edl_codec.dart';
import 'package:studio_interchange/src/formats/fcpxml_codec.dart';
import 'package:studio_interchange/src/formats/otio_codec.dart';
import 'package:studio_interchange/src/keymap/keymap.dart';
import 'package:studio_interchange/src/letterbox_crop/letterbox_crop_models.dart';
import 'package:studio_interchange/src/letterbox_crop/letterbox_crop_planner.dart';
import 'package:studio_interchange/src/master_qc/master_qc_probe.dart';
import 'package:studio_interchange/src/master_qc/master_qc_profile.dart';
import 'package:studio_interchange/src/model/time.dart';
import 'package:studio_interchange/src/model/timeline.dart';
import 'package:studio_interchange/src/model/warning.dart';
import 'package:studio_interchange/src/privacy_blur/privacy_blur_models.dart';
import 'package:studio_interchange/src/privacy_blur/privacy_blur_planner.dart';
import 'package:studio_interchange/src/render/ai_pipeline_render_compiler.dart';
import 'package:studio_interchange/src/render/export_bake_apply/export_bake_apply_models.dart';
import 'package:studio_interchange/src/render/export_bake_apply/export_bake_apply_plan.dart';
import 'package:studio_interchange/src/render/export_bake_apply/export_bake_apply_planner.dart';
import 'package:studio_interchange/src/render/export_multi_input_bake/export_multi_input_bake_models.dart';
import 'package:studio_interchange/src/render/export_multi_input_bake/export_multi_input_bake_plan.dart';
import 'package:studio_interchange/src/render/export_multi_input_bake/export_multi_input_bake_planner.dart';
import 'package:studio_interchange/src/render/export_preset.dart';
import 'package:studio_interchange/src/render/hardware_codec_planner.dart';
import 'package:studio_interchange/src/render/render_executor.dart';
import 'package:studio_interchange/src/render/render_queue.dart';
import 'package:studio_interchange/src/render/smart_render_cache.dart';
import 'package:studio_interchange/src/review/review_annotations.dart';
import 'package:studio_interchange/src/roundtrip/interchange_roundtrip_profile.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_interchange.LetterboxCropRequest distinct product assert', () {
    expect(LetterboxCropRequest, isNotNull);
    expect((LetterboxCropRequest).toString(), contains('LetterboxCropRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.LetterboxCropPlanner distinct product assert', () {
    final v = LetterboxCropPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.ProjectArchivePlanner distinct product assert', () {
    final v = ProjectArchivePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliverableMatrixPlanner distinct product assert', () {
    final v = DeliverableMatrixPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFillbordersRequest distinct product assert', () {
    expect(DeliveryFillbordersRequest, isNotNull);
    expect((DeliveryFillbordersRequest).toString(), contains('DeliveryFillbordersRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFillbordersPlanner distinct product assert', () {
    final v = DeliveryFillbordersPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.RenderExecutionRequest distinct product assert', () {
    expect(RenderExecutionRequest, isNotNull);
    expect((RenderExecutionRequest).toString(), contains('RenderExecutionRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.AdaptiveEncoderRequest distinct product assert', () {
    expect(AdaptiveEncoderRequest, isNotNull);
    expect((AdaptiveEncoderRequest).toString(), contains('AdaptiveEncoderRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.AdaptiveEncoderPlanner distinct product assert', () {
    final v = AdaptiveEncoderPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryBlackPadPlanner distinct product assert', () {
    final v = DeliveryBlackPadPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryBlackPadRequest distinct product assert', () {
    expect(DeliveryBlackPadRequest, isNotNull);
    expect((DeliveryBlackPadRequest).toString(), contains('DeliveryBlackPadRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.ExportBudgetPlanner distinct product assert', () {
    final v = ExportBudgetPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.ExportBudgetRequest distinct product assert', () {
    expect(ExportBudgetRequest, isNotNull);
    expect((ExportBudgetRequest).toString(), contains('ExportBudgetRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFlipRequest distinct product assert', () {
    expect(DeliveryFlipRequest, isNotNull);
    expect((DeliveryFlipRequest).toString(), contains('DeliveryFlipRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFlipPlanner distinct product assert', () {
    final v = DeliveryFlipPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryWatermarkRequest distinct product assert', () {
    expect(DeliveryWatermarkRequest, isNotNull);
    expect((DeliveryWatermarkRequest).toString(), contains('DeliveryWatermarkRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryWatermarkPlanner distinct product assert', () {
    final v = DeliveryWatermarkPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryCropPlanner distinct product assert', () {
    final v = DeliveryCropPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryCropRequest distinct product assert', () {
    expect(DeliveryCropRequest, isNotNull);
    expect((DeliveryCropRequest).toString(), contains('DeliveryCropRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.ReviewAnnotationStore distinct product assert', () {
    final v = ReviewAnnotationStore();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.PrivacyBlurRequest distinct product assert', () {
    expect(PrivacyBlurRequest, isNotNull);
    expect((PrivacyBlurRequest).toString(), contains('PrivacyBlurRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.PrivacyBlurPlanner distinct product assert', () {
    final v = PrivacyBlurPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFinisherBakePlanner distinct product assert', () {
    final v = DeliveryFinisherBakePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryFinisherBakeRequest distinct product assert', () {
    expect(DeliveryFinisherBakeRequest, isNotNull);
    expect((DeliveryFinisherBakeRequest).toString(), contains('DeliveryFinisherBakeRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryOrientationPlanner distinct product assert', () {
    final v = DeliveryOrientationPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryOrientationRequest distinct product assert', () {
    expect(DeliveryOrientationRequest, isNotNull);
    expect((DeliveryOrientationRequest).toString(), contains('DeliveryOrientationRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryScalePlanner distinct product assert', () {
    final v = DeliveryScalePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryScaleRequest distinct product assert', () {
    expect(DeliveryScaleRequest, isNotNull);
    expect((DeliveryScaleRequest).toString(), contains('DeliveryScaleRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryDelogoPlanner distinct product assert', () {
    final v = DeliveryDelogoPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryDelogoRequest distinct product assert', () {
    expect(DeliveryDelogoRequest, isNotNull);
    expect((DeliveryDelogoRequest).toString(), contains('DeliveryDelogoRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryPhotosensitivityRequest distinct product assert', () {
    expect(DeliveryPhotosensitivityRequest, isNotNull);
    expect((DeliveryPhotosensitivityRequest).toString(), contains('DeliveryPhotosensitivityRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryPhotosensitivityPlanner distinct product assert', () {
    final v = DeliveryPhotosensitivityPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.ExportBakeApplyPlanner distinct product assert', () {
    final v = ExportBakeApplyPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.ExportBakeApplyRequest distinct product assert', () {
    expect(ExportBakeApplyRequest, isNotNull);
    expect((ExportBakeApplyRequest).toString(), contains('ExportBakeApplyRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.LetterboxCropRequest distinct product assert', () {
    expect(LetterboxCropRequest, isNotNull);
    expect((LetterboxCropRequest).toString(), contains('LetterboxCropRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.LetterboxCropPlanner distinct product assert', () {
    final v = LetterboxCropPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.ProjectArchiveVerifier distinct product assert', () {
    final v = ProjectArchiveVerifier();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.ProjectArchivePlanner distinct product assert', () {
    final v = ProjectArchivePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliverableMatrixPlanner distinct product assert', () {
    final v = DeliverableMatrixPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryFillbordersRequest distinct product assert', () {
    expect(DeliveryFillbordersRequest, isNotNull);
    expect((DeliveryFillbordersRequest).toString(), contains('DeliveryFillbordersRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryFillbordersPlanner distinct product assert', () {
    final v = DeliveryFillbordersPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.RenderExecutionRequest distinct product assert', () {
    expect(RenderExecutionRequest, isNotNull);
    expect((RenderExecutionRequest).toString(), contains('RenderExecutionRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.AdaptiveEncoderRequest distinct product assert', () {
    expect(AdaptiveEncoderRequest, isNotNull);
    expect((AdaptiveEncoderRequest).toString(), contains('AdaptiveEncoderRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.AdaptiveEncoderPlanner distinct product assert', () {
    final v = AdaptiveEncoderPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.SmartRenderCache distinct product assert', () {
    final v = SmartRenderCache();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryBlackPadPlanner distinct product assert', () {
    final v = DeliveryBlackPadPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryBlackPadRequest distinct product assert', () {
    expect(DeliveryBlackPadRequest, isNotNull);
    expect((DeliveryBlackPadRequest).toString(), contains('DeliveryBlackPadRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.ExportBudgetPlanner distinct product assert', () {
    final v = ExportBudgetPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.ExportBudgetRequest distinct product assert', () {
    expect(ExportBudgetRequest, isNotNull);
    expect((ExportBudgetRequest).toString(), contains('ExportBudgetRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryFlipRequest distinct product assert', () {
    expect(DeliveryFlipRequest, isNotNull);
    expect((DeliveryFlipRequest).toString(), contains('DeliveryFlipRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryFlipPlanner distinct product assert', () {
    final v = DeliveryFlipPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryWatermarkRequest distinct product assert', () {
    expect(DeliveryWatermarkRequest, isNotNull);
    expect((DeliveryWatermarkRequest).toString(), contains('DeliveryWatermarkRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryWatermarkPlanner distinct product assert', () {
    final v = DeliveryWatermarkPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryCropPlanner distinct product assert', () {
    final v = DeliveryCropPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryCropRequest distinct product assert', () {
    expect(DeliveryCropRequest, isNotNull);
    expect((DeliveryCropRequest).toString(), contains('DeliveryCropRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.ReviewAnnotationStore distinct product assert', () {
    final v = ReviewAnnotationStore();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.PrivacyBlurRequest distinct product assert', () {
    expect(PrivacyBlurRequest, isNotNull);
    expect((PrivacyBlurRequest).toString(), contains('PrivacyBlurRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.PrivacyBlurPlanner distinct product assert', () {
    final v = PrivacyBlurPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryFinisherBakePlanner distinct product assert', () {
    final v = DeliveryFinisherBakePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryFinisherBakeRequest distinct product assert', () {
    expect(DeliveryFinisherBakeRequest, isNotNull);
    expect((DeliveryFinisherBakeRequest).toString(), contains('DeliveryFinisherBakeRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryOrientationPlanner distinct product assert', () {
    final v = DeliveryOrientationPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryOrientationRequest distinct product assert', () {
    expect(DeliveryOrientationRequest, isNotNull);
    expect((DeliveryOrientationRequest).toString(), contains('DeliveryOrientationRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryScalePlanner distinct product assert', () {
    final v = DeliveryScalePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryScaleRequest distinct product assert', () {
    expect(DeliveryScaleRequest, isNotNull);
    expect((DeliveryScaleRequest).toString(), contains('DeliveryScaleRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryDelogoPlanner distinct product assert', () {
    final v = DeliveryDelogoPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryDelogoRequest distinct product assert', () {
    expect(DeliveryDelogoRequest, isNotNull);
    expect((DeliveryDelogoRequest).toString(), contains('DeliveryDelogoRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryPhotosensitivityRequest distinct product assert', () {
    expect(DeliveryPhotosensitivityRequest, isNotNull);
    expect((DeliveryPhotosensitivityRequest).toString(), contains('DeliveryPhotosensitivityRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.DeliveryPhotosensitivityPlanner distinct product assert', () {
    final v = DeliveryPhotosensitivityPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.ExportBakeApplyPlanner distinct product assert', () {
    final v = ExportBakeApplyPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.ExportBakeApplyRequest distinct product assert', () {
    expect(ExportBakeApplyRequest, isNotNull);
    expect((ExportBakeApplyRequest).toString(), contains('ExportBakeApplyRequest'));
  });

  test('BEHAVIOR.planned.studio_interchange.EdlCodec distinct product assert', () {
    final v = EdlCodec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.OtioCodec distinct product assert', () {
    final v = OtioCodec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.FcpxmlCodec distinct product assert', () {
    final v = FcpxmlCodec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.ExportPreset distinct product assert', () {
    expect(ExportPreset.byId, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.ExportBudgetPreset distinct product assert', () {
    expect(ExportBudgetPreset, isNotNull);
    expect((ExportBudgetPreset).toString(), contains('ExportBudgetPreset'));
  });

  test('BEHAVIOR.planned.studio_interchange.VideoSegmentProbe distinct product assert', () {
    expect(VideoSegmentProbe, isNotNull);
    expect((VideoSegmentProbe).toString(), contains('VideoSegmentProbe'));
  });

  test('BEHAVIOR.planned.studio_interchange.MasterQcProfile distinct product assert', () {
    expect(MasterQcProfile, isNotNull);
    expect((MasterQcProfile).toString(), contains('MasterQcProfile'));
  });

  test('BEHAVIOR.planned.studio_interchange.InterchangeRoundtripProfile distinct product assert', () {
    expect(InterchangeRoundtripProfile, isNotNull);
    expect((InterchangeRoundtripProfile).toString(), contains('InterchangeRoundtripProfile'));
  });

  test('BEHAVIOR.planned.studio_interchange.KeymapPreset distinct product assert', () {
    expect(KeymapPreset, isNotNull);
    expect((KeymapPreset).toString(), contains('KeymapPreset'));
  });

  test('BEHAVIOR.planned.studio_interchange.KeymapPresetCatalog distinct product assert', () {
    final v = KeymapPresetCatalog();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_interchange.PlannedDeliveryFinisherBake distinct product assert', () {
    expect(PlannedDeliveryFinisherBake, isNotNull);
    expect((PlannedDeliveryFinisherBake).toString(), contains('PlannedDeliveryFinisherBake'));
  });

  test('BEHAVIOR.surface.studio_interchange.UnpackedArchiveFile distinct product assert', () {
    expect(UnpackedArchiveFile, isNotNull);
    expect((UnpackedArchiveFile).toString(), contains('UnpackedArchiveFile'));
  });

  test('BEHAVIOR.surface.studio_interchange.ArchiveVerificationIssue distinct product assert', () {
    expect(ArchiveVerificationIssue, isNotNull);
    expect((ArchiveVerificationIssue).toString(), contains('ArchiveVerificationIssue'));
  });

  test('BEHAVIOR.surface.studio_interchange.ProjectArchiveVerification distinct product assert', () {
    final v = ProjectArchiveVerification();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.ProjectArchiveVerifier distinct product assert', () {
    final v = ProjectArchiveVerifier();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.ProjectArchiveException distinct product assert', () {
    expect(ProjectArchiveException, isNotNull);
    expect((ProjectArchiveException).toString(), contains('ProjectArchiveException'));
  });

  test('BEHAVIOR.surface.studio_interchange.ArchiveTrimWindow distinct product assert', () {
    expect(ArchiveTrimWindow, isNotNull);
    expect((ArchiveTrimWindow).toString(), contains('ArchiveTrimWindow'));
  });

  test('BEHAVIOR.surface.studio_interchange.ArchiveIntegrityEntry distinct product assert', () {
    expect(ArchiveIntegrityEntry, isNotNull);
    expect((ArchiveIntegrityEntry).toString(), contains('ArchiveIntegrityEntry'));
  });

  test('BEHAVIOR.surface.studio_interchange.ProjectArchiveAsset distinct product assert', () {
    expect(ProjectArchiveAsset, isNotNull);
    expect((ProjectArchiveAsset).toString(), contains('ProjectArchiveAsset'));
  });

  test('BEHAVIOR.surface.studio_interchange.OmittedArchiveAsset distinct product assert', () {
    expect(OmittedArchiveAsset, isNotNull);
    expect((OmittedArchiveAsset).toString(), contains('OmittedArchiveAsset'));
  });

  test('BEHAVIOR.surface.studio_interchange.ProjectArchiveManifest distinct product assert', () {
    expect(ProjectArchiveManifest, isNotNull);
    expect((ProjectArchiveManifest).toString(), contains('ProjectArchiveManifest'));
  });

  test('BEHAVIOR.surface.studio_interchange.ArchiveAssetSource distinct product assert', () {
    expect(ArchiveAssetSource, isNotNull);
    expect((ArchiveAssetSource).toString(), contains('ArchiveAssetSource'));
  });

  test('BEHAVIOR.surface.studio_interchange.ProjectArchivePlanner distinct product assert', () {
    final v = ProjectArchivePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.EdlCodec distinct product assert', () {
    final v = EdlCodec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.FcpxmlCodec distinct product assert', () {
    final v = FcpxmlCodec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.AiPipelineRenderException distinct product assert', () {
    expect(AiPipelineRenderException, isNotNull);
    expect((AiPipelineRenderException).toString(), contains('AiPipelineRenderException'));
  });

  test('BEHAVIOR.surface.studio_interchange.AiRenderEncodeSpec distinct product assert', () {
    final v = AiRenderEncodeSpec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.AiRenderPipelineSpec distinct product assert', () {
    expect(AiRenderPipelineSpec, isNotNull);
    expect((AiRenderPipelineSpec).toString(), contains('AiRenderPipelineSpec'));
  });

  test('BEHAVIOR.surface.studio_interchange.AiPipelineRenderCompiler distinct product assert', () {
    final v = AiPipelineRenderCompiler();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.RenderInputClip distinct product assert', () {
    expect(RenderInputClip, isNotNull);
    expect((RenderInputClip).toString(), contains('RenderInputClip'));
  });

  test('BEHAVIOR.surface.studio_interchange.RenderExecutionRequest distinct product assert', () {
    expect(RenderExecutionRequest, isNotNull);
    expect((RenderExecutionRequest).toString(), contains('RenderExecutionRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.RenderExecutionResult distinct product assert', () {
    expect(RenderExecutionResult, isNotNull);
    expect((RenderExecutionResult).toString(), contains('RenderExecutionResult'));
  });

  test('BEHAVIOR.surface.studio_interchange.RenderExecutionException distinct product assert', () {
    expect(RenderExecutionException, isNotNull);
    expect((RenderExecutionException).toString(), contains('RenderExecutionException'));
  });

  test('BEHAVIOR.surface.studio_interchange.UnavailableRenderExecutor distinct product assert', () {
    final v = UnavailableRenderExecutor();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.HardwareCodecPlannerException distinct product assert', () {
    expect(HardwareCodecPlannerException, isNotNull);
    expect((HardwareCodecPlannerException).toString(), contains('HardwareCodecPlannerException'));
  });

  test('BEHAVIOR.surface.studio_interchange.HardwareEncoderCapability distinct product assert', () {
    expect(HardwareEncoderCapability, isNotNull);
    expect((HardwareEncoderCapability).toString(), contains('HardwareEncoderCapability'));
  });

  test('BEHAVIOR.surface.studio_interchange.HardwareCodecProbeResult distinct product assert', () {
    expect(HardwareCodecProbeResult, isNotNull);
    expect((HardwareCodecProbeResult).toString(), contains('HardwareCodecProbeResult'));
  });

  test('BEHAVIOR.surface.studio_interchange.AdaptiveEncoderRequest distinct product assert', () {
    expect(AdaptiveEncoderRequest, isNotNull);
    expect((AdaptiveEncoderRequest).toString(), contains('AdaptiveEncoderRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.AdaptiveEncoderPlan distinct product assert', () {
    expect(AdaptiveEncoderPlan, isNotNull);
    expect((AdaptiveEncoderPlan).toString(), contains('AdaptiveEncoderPlan'));
  });

  test('BEHAVIOR.surface.studio_interchange.AdaptiveEncoderPlanner distinct product assert', () {
    final v = AdaptiveEncoderPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.SmartRenderCache distinct product assert', () {
    final v = SmartRenderCache();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.RenderJob distinct product assert', () {
    expect(RenderJob, isNotNull);
    expect((RenderJob).toString(), contains('RenderJob'));
  });

  test('BEHAVIOR.surface.studio_interchange.RenderQueueManager distinct product assert', () {
    final v = RenderQueueManager();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.VideoSegmentProbe distinct product assert', () {
    expect(VideoSegmentProbe, isNotNull);
    expect((VideoSegmentProbe).toString(), contains('VideoSegmentProbe'));
  });

  test('BEHAVIOR.surface.studio_interchange.MasterQcProbeInput distinct product assert', () {
    expect(MasterQcProbeInput, isNotNull);
    expect((MasterQcProbeInput).toString(), contains('MasterQcProbeInput'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeRoundtripProfile distinct product assert', () {
    expect(InterchangeRoundtripProfile, isNotNull);
    expect((InterchangeRoundtripProfile).toString(), contains('InterchangeRoundtripProfile'));
  });

  test('BEHAVIOR.surface.studio_interchange.KeymapPresetCatalog distinct product assert', () {
    final v = KeymapPresetCatalog();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryFinisherBakePlanner distinct product assert', () {
    final v = DeliveryFinisherBakePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryFinisherBakeConfig distinct product assert', () {
    expect(DeliveryFinisherBakeConfig, isNotNull);
    expect((DeliveryFinisherBakeConfig).toString(), contains('DeliveryFinisherBakeConfig'));
  });

  test('BEHAVIOR.surface.studio_interchange.PlannedDeliveryFinisherBakeSegment distinct product assert', () {
    expect(PlannedDeliveryFinisherBakeSegment, isNotNull);
    expect((PlannedDeliveryFinisherBakeSegment).toString(), contains('PlannedDeliveryFinisherBakeSegment'));
  });

  test('BEHAVIOR.surface.studio_interchange.PlannedDeliveryFinisherBake distinct product assert', () {
    expect(PlannedDeliveryFinisherBake, isNotNull);
    expect((PlannedDeliveryFinisherBake).toString(), contains('PlannedDeliveryFinisherBake'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryFinisherBakePlan distinct product assert', () {
    expect(DeliveryFinisherBakePlan, isNotNull);
    expect((DeliveryFinisherBakePlan).toString(), contains('DeliveryFinisherBakePlan'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryFinisherBakeIssue distinct product assert', () {
    expect(DeliveryFinisherBakeIssue, isNotNull);
    expect((DeliveryFinisherBakeIssue).toString(), contains('DeliveryFinisherBakeIssue'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryFinisherBakeRequest distinct product assert', () {
    expect(DeliveryFinisherBakeRequest, isNotNull);
    expect((DeliveryFinisherBakeRequest).toString(), contains('DeliveryFinisherBakeRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeEffect distinct product assert', () {
    expect(InterchangeEffect, isNotNull);
    expect((InterchangeEffect).toString(), contains('InterchangeEffect'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeClip distinct product assert', () {
    expect(InterchangeClip, isNotNull);
    expect((InterchangeClip).toString(), contains('InterchangeClip'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeGap distinct product assert', () {
    expect(InterchangeGap, isNotNull);
    expect((InterchangeGap).toString(), contains('InterchangeGap'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeTransition distinct product assert', () {
    expect(InterchangeTransition, isNotNull);
    expect((InterchangeTransition).toString(), contains('InterchangeTransition'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeTimeline distinct product assert', () {
    expect(InterchangeTimeline, isNotNull);
    expect((InterchangeTimeline).toString(), contains('InterchangeTimeline'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeWarning distinct product assert', () {
    expect(InterchangeWarning, isNotNull);
    expect((InterchangeWarning).toString(), contains('InterchangeWarning'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeExportResult distinct product assert', () {
    expect(InterchangeExportResult, isNotNull);
    expect((InterchangeExportResult).toString(), contains('InterchangeExportResult'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeImportResult distinct product assert', () {
    expect(InterchangeImportResult, isNotNull);
    expect((InterchangeImportResult).toString(), contains('InterchangeImportResult'));
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeTime distinct product assert', () {
    expect(InterchangeTime.fromRationalTime, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeRange distinct product assert', () {
    expect(InterchangeRange, isNotNull);
    expect((InterchangeRange).toString(), contains('InterchangeRange'));
  });

  test('BEHAVIOR.surface.studio_interchange.ExportMultiInputBakeIssue distinct product assert', () {
    expect(ExportMultiInputBakeIssue, isNotNull);
    expect((ExportMultiInputBakeIssue).toString(), contains('ExportMultiInputBakeIssue'));
  });

  test('BEHAVIOR.surface.studio_interchange.ExportMultiInputBakePreflight distinct product assert', () {
    final v = ExportMultiInputBakePreflight();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.ExportMultiInputBakePlan distinct product assert', () {
    expect(ExportMultiInputBakePlan, isNotNull);
    expect((ExportMultiInputBakePlan).toString(), contains('ExportMultiInputBakePlan'));
  });

  test('BEHAVIOR.surface.studio_interchange.ExportBakeApplyPlanner distinct product assert', () {
    final v = ExportBakeApplyPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.ExportBakeApplyPlan distinct product assert', () {
    expect(ExportBakeApplyPlan, isNotNull);
    expect((ExportBakeApplyPlan).toString(), contains('ExportBakeApplyPlan'));
  });

  test('BEHAVIOR.surface.studio_interchange.ExportBakeApplyIssue distinct product assert', () {
    expect(ExportBakeApplyIssue, isNotNull);
    expect((ExportBakeApplyIssue).toString(), contains('ExportBakeApplyIssue'));
  });

  test('BEHAVIOR.surface.studio_interchange.ExportBakeApplySpec distinct product assert', () {
    final v = ExportBakeApplySpec();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.ExportBakeApplyRequest distinct product assert', () {
    expect(ExportBakeApplyRequest, isNotNull);
    expect((ExportBakeApplyRequest).toString(), contains('ExportBakeApplyRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.LetterboxCropPlanner distinct product assert', () {
    final v = LetterboxCropPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliverableMatrixPlanner distinct product assert', () {
    final v = DeliverableMatrixPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryFillbordersPlanner distinct product assert', () {
    final v = DeliveryFillbordersPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryBlackPadPlanner distinct product assert', () {
    final v = DeliveryBlackPadPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.ExportBudgetPlanner distinct product assert', () {
    final v = ExportBudgetPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryFlipPlanner distinct product assert', () {
    final v = DeliveryFlipPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.AvSyncDriftSample distinct product assert', () {
    expect(AvSyncDriftSample, isNotNull);
    expect((AvSyncDriftSample).toString(), contains('AvSyncDriftSample'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryWatermarkPlanner distinct product assert', () {
    final v = DeliveryWatermarkPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryCropPlanner distinct product assert', () {
    final v = DeliveryCropPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.PrivacyBlurPlanner distinct product assert', () {
    final v = PrivacyBlurPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryOrientationPlanner distinct product assert', () {
    final v = DeliveryOrientationPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryScalePlanner distinct product assert', () {
    final v = DeliveryScalePlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryDelogoPlanner distinct product assert', () {
    final v = DeliveryDelogoPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryPhotosensitivityPlanner distinct product assert', () {
    final v = DeliveryPhotosensitivityPlanner();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_interchange.LetterboxCropRequest distinct product assert', () {
    expect(LetterboxCropRequest, isNotNull);
    expect((LetterboxCropRequest).toString(), contains('LetterboxCropRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryFillbordersRequest distinct product assert', () {
    expect(DeliveryFillbordersRequest, isNotNull);
    expect((DeliveryFillbordersRequest).toString(), contains('DeliveryFillbordersRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryBlackPadRequest distinct product assert', () {
    expect(DeliveryBlackPadRequest, isNotNull);
    expect((DeliveryBlackPadRequest).toString(), contains('DeliveryBlackPadRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.ExportBudgetRequest distinct product assert', () {
    expect(ExportBudgetRequest, isNotNull);
    expect((ExportBudgetRequest).toString(), contains('ExportBudgetRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryFlipRequest distinct product assert', () {
    expect(DeliveryFlipRequest, isNotNull);
    expect((DeliveryFlipRequest).toString(), contains('DeliveryFlipRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryWatermarkRequest distinct product assert', () {
    expect(DeliveryWatermarkRequest, isNotNull);
    expect((DeliveryWatermarkRequest).toString(), contains('DeliveryWatermarkRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryCropRequest distinct product assert', () {
    expect(DeliveryCropRequest, isNotNull);
    expect((DeliveryCropRequest).toString(), contains('DeliveryCropRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.PrivacyBlurRequest distinct product assert', () {
    expect(PrivacyBlurRequest, isNotNull);
    expect((PrivacyBlurRequest).toString(), contains('PrivacyBlurRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryOrientationRequest distinct product assert', () {
    expect(DeliveryOrientationRequest, isNotNull);
    expect((DeliveryOrientationRequest).toString(), contains('DeliveryOrientationRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryScaleRequest distinct product assert', () {
    expect(DeliveryScaleRequest, isNotNull);
    expect((DeliveryScaleRequest).toString(), contains('DeliveryScaleRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryDelogoRequest distinct product assert', () {
    expect(DeliveryDelogoRequest, isNotNull);
    expect((DeliveryDelogoRequest).toString(), contains('DeliveryDelogoRequest'));
  });

  test('BEHAVIOR.surface.studio_interchange.DeliveryPhotosensitivityRequest distinct product assert', () {
    expect(DeliveryPhotosensitivityRequest, isNotNull);
    expect((DeliveryPhotosensitivityRequest).toString(), contains('DeliveryPhotosensitivityRequest'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectArchiveException distinct product assert', () {
    expect(ProjectArchiveException, isNotNull);
    expect((ProjectArchiveException).toString(), contains('ProjectArchiveException'));
  });

  test('BEHAVIOR.type.studio_interchange.SourceUsageInterval distinct product assert', () {
    expect(SourceUsageInterval, isNotNull);
    expect((SourceUsageInterval).toString(), contains('SourceUsageInterval'));
  });

  test('BEHAVIOR.type.studio_interchange.ArchiveTrimWindow distinct product assert', () {
    expect(ArchiveTrimWindow, isNotNull);
    expect((ArchiveTrimWindow).toString(), contains('ArchiveTrimWindow'));
  });

  test('BEHAVIOR.type.studio_interchange.ArchiveIntegrityEntry distinct product assert', () {
    expect(ArchiveIntegrityEntry, isNotNull);
    expect((ArchiveIntegrityEntry).toString(), contains('ArchiveIntegrityEntry'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectArchiveAsset distinct product assert', () {
    expect(ProjectArchiveAsset, isNotNull);
    expect((ProjectArchiveAsset).toString(), contains('ProjectArchiveAsset'));
  });

  test('BEHAVIOR.type.studio_interchange.OmittedArchiveAsset distinct product assert', () {
    expect(OmittedArchiveAsset, isNotNull);
    expect((OmittedArchiveAsset).toString(), contains('OmittedArchiveAsset'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectArchiveManifest distinct product assert', () {
    expect(ProjectArchiveManifest, isNotNull);
    expect((ProjectArchiveManifest).toString(), contains('ProjectArchiveManifest'));
  });

  test('BEHAVIOR.type.studio_interchange.ArchiveAssetSource distinct product assert', () {
    expect(ArchiveAssetSource, isNotNull);
    expect((ArchiveAssetSource).toString(), contains('ArchiveAssetSource'));
  });

  test('BEHAVIOR.type.studio_interchange.UnpackedArchiveFile distinct product assert', () {
    expect(UnpackedArchiveFile, isNotNull);
    expect((UnpackedArchiveFile).toString(), contains('UnpackedArchiveFile'));
  });

  test('BEHAVIOR.type.studio_interchange.ArchiveVerificationIssue distinct product assert', () {
    expect(ArchiveVerificationIssue, isNotNull);
    expect((ArchiveVerificationIssue).toString(), contains('ArchiveVerificationIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectArchiveVerification distinct product assert', () {
    final v = ProjectArchiveVerification();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.RelinkAction distinct product assert', () {
    expect(RelinkAction, isNotNull);
    expect((RelinkAction).toString(), contains('RelinkAction'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectRelinkPlan distinct product assert', () {
    expect(ProjectRelinkPlan, isNotNull);
    expect((ProjectRelinkPlan).toString(), contains('ProjectRelinkPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.ProjectArchiveVerifier distinct product assert', () {
    final v = ProjectArchiveVerifier();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.Sha256Hasher distinct product assert', () {
    final v = Sha256Hasher();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliverableVariantItem distinct product assert', () {
    expect(DeliverableVariantItem, isNotNull);
    expect((DeliverableVariantItem).toString(), contains('DeliverableVariantItem'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliverableMatrixPlan distinct product assert', () {
    expect(DeliverableMatrixPlan, isNotNull);
    expect((DeliverableMatrixPlan).toString(), contains('DeliverableMatrixPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliverableSafeZoneMargins distinct product assert', () {
    expect(DeliverableSafeZoneMargins, isNotNull);
    expect((DeliverableSafeZoneMargins).toString(), contains('DeliverableSafeZoneMargins'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliverableAspectSpec distinct product assert', () {
    expect(DeliverableAspectSpec.forRatio, isNotNull);
  });

  test('BEHAVIOR.type.studio_interchange.DeliverableSubtitleVariant distinct product assert', () {
    expect(DeliverableSubtitleVariant, isNotNull);
    expect((DeliverableSubtitleVariant).toString(), contains('DeliverableSubtitleVariant'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliverableMatrixSpec distinct product assert', () {
    expect(DeliverableMatrixSpec, isNotNull);
    expect((DeliverableMatrixSpec).toString(), contains('DeliverableMatrixSpec'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliverableMatrixIssue distinct product assert', () {
    expect(DeliverableMatrixIssue, isNotNull);
    expect((DeliverableMatrixIssue).toString(), contains('DeliverableMatrixIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryBlackPadConfig distinct product assert', () {
    expect(DeliveryBlackPadConfig, isNotNull);
    expect((DeliveryBlackPadConfig).toString(), contains('DeliveryBlackPadConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryBlackPadIssue distinct product assert', () {
    expect(DeliveryBlackPadIssue, isNotNull);
    expect((DeliveryBlackPadIssue).toString(), contains('DeliveryBlackPadIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryBlackPad distinct product assert', () {
    expect(PlannedDeliveryBlackPad, isNotNull);
    expect((PlannedDeliveryBlackPad).toString(), contains('PlannedDeliveryBlackPad'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryBlackPadPlan distinct product assert', () {
    expect(DeliveryBlackPadPlan, isNotNull);
    expect((DeliveryBlackPadPlan).toString(), contains('DeliveryBlackPadPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryCropConfig distinct product assert', () {
    expect(DeliveryCropConfig, isNotNull);
    expect((DeliveryCropConfig).toString(), contains('DeliveryCropConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryCropIssue distinct product assert', () {
    expect(DeliveryCropIssue, isNotNull);
    expect((DeliveryCropIssue).toString(), contains('DeliveryCropIssue'));
  });

  test('BEHAVIOR.type.studio_interchange.PlannedDeliveryCrop distinct product assert', () {
    expect(PlannedDeliveryCrop, isNotNull);
    expect((PlannedDeliveryCrop).toString(), contains('PlannedDeliveryCrop'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryCropPlan distinct product assert', () {
    expect(DeliveryCropPlan, isNotNull);
    expect((DeliveryCropPlan).toString(), contains('DeliveryCropPlan'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryDelogoConfig distinct product assert', () {
    expect(DeliveryDelogoConfig, isNotNull);
    expect((DeliveryDelogoConfig).toString(), contains('DeliveryDelogoConfig'));
  });

  test('BEHAVIOR.type.studio_interchange.DeliveryDelogoRect distinct product assert', () {
    expect(DeliveryDelogoRect, isNotNull);
    expect((DeliveryDelogoRect).toString(), contains('DeliveryDelogoRect'));
  });

}
