/// Phase 5F project interchange, batch render queue, smart pre-render
/// cache, and cross-platform keymap presets, plus Phase 6.06
/// frame-accurate review annotations and project snapshot diff / rollback,
/// and Phase 10.03 project archive packing with lossless relink planning.
///
/// Web-safe: this library does not import the dart IO library. It is a code-layer
/// package and does not claim P-025, P-026, P-027, P-029, Increment
/// 5.11 / 5.12, or a complete OTIO collaboration / paid cloud review service.
library;

export 'src/formats/edl_codec.dart';
export 'src/formats/fcpxml_codec.dart';
export 'src/formats/otio_codec.dart';
export 'src/keymap/keymap.dart';
export 'src/model/time.dart';
export 'src/model/timeline.dart';
export 'src/model/warning.dart';
export 'src/render/export_preset.dart';
export 'src/render/export_parameter_options.dart';
export 'src/render/export_post_compose.dart';
export 'src/render/render_queue.dart';
export 'src/render/smart_render_cache.dart';
export 'src/render/render_executor.dart';
export 'src/render/ai_pipeline_render_compiler.dart';
export 'src/render/hardware_codec_planner.dart';
export 'src/review/project_snapshots.dart';
export 'src/review/review_annotations.dart';

export 'src/archive/project_archive_manifest.dart';
export 'src/archive/project_archive_planner.dart';
export 'src/archive/project_archive_verifier.dart';
export 'src/archive/sha256.dart';

export 'src/roundtrip/roundtrip.dart';

export 'src/master_qc/master_qc.dart';

export 'src/export_budget/export_budget.dart';

export 'src/deliverable_matrix/deliverable_matrix.dart';
export 'src/privacy_blur/privacy_blur.dart';
export 'src/letterbox_crop/letterbox_crop.dart';
export 'src/delivery_watermark/delivery_watermark.dart';
export 'src/delivery_orientation/delivery_orientation.dart';
export 'src/delivery_flip/delivery_flip.dart';
export 'src/delivery_photosensitivity/delivery_photosensitivity.dart';
export 'src/delivery_delogo/delivery_delogo.dart';
export 'src/delivery_fillborders/delivery_fillborders.dart';
export 'src/delivery_scale/delivery_scale.dart';
export 'src/delivery_crop/delivery_crop.dart';
export 'src/delivery_black_pad/delivery_black_pad.dart';
export 'src/delivery_finisher_bake/delivery_finisher_bake.dart';
export 'src/render/export_bake_apply/export_bake_apply.dart';
export 'src/render/export_multi_input_bake/export_multi_input_bake.dart';
