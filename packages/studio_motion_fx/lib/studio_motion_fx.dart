/// Deterministic motion data/evaluation only; no media decoding, GPU or in-package AI.
/// Local vision contracts parse external runner JSON and never import `dart:io`.
library;

export 'src/keyframes.dart';
export 'src/speed_ramp.dart';
export 'src/masks.dart';
export 'src/tracking.dart';
export 'src/adjustments.dart';
export 'src/platform_safe_zone.dart';
export 'src/auto_reframe.dart';
export 'src/local_vision_tracker.dart';
export 'src/matting/background_replacement.dart';
export 'src/matting/portrait_matte_request.dart';
export 'src/matting/portrait_matte_result.dart';
export 'src/matting/local_portrait_matter.dart';
export 'src/delivery/social_delivery_preset.dart';
export 'src/delivery/batch_delivery_matrix.dart';
export 'src/delivery/delivery_preflight.dart';
export 'src/masking/normalized_box.dart';
export 'src/masking/vector_mask_shape.dart';
export 'src/masking/vector_mask_stack.dart';
export 'src/masking/tracked_mask_planner.dart';
export 'src/titles/titles.dart';
export 'src/camera/camera.dart';
export 'src/thumbnail/thumbnail.dart';
export 'src/data_graphics/data_graphics.dart';
export 'src/stabilization/stabilization.dart';
export 'src/chroma_key/chroma_key.dart';
export 'src/caption_burnin/caption_burnin.dart';
export 'src/delivery_bumpers/delivery_bumpers.dart';
export 'src/edit_transitions/edit_transitions.dart';
export 'src/social_fit/social_fit.dart';
export 'src/deinterlace/deinterlace.dart';
export 'src/bookend_fade/bookend_fade.dart';
export 'src/freeze_hold/freeze_hold.dart';
export 'src/deskew_rotate/deskew_rotate.dart';
export 'src/expand_rotate/expand_rotate.dart';
export 'src/keystone_perspective/keystone_perspective.dart';
