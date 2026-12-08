import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0608 — v4 named EXC refuse/assert fixtures (1:1 code → test title).
void main() {
  test('L0608 EXC.ACCOUNTING_MISMATCH', () {
    const e = StudioException('ACCOUNTING_MISMATCH');
    expect(e.code, 'ACCOUNTING_MISMATCH');
    expect(e.toString(), contains('ACCOUNTING_MISMATCH'));
  });

  test('L0608 EXC.ANIMATED_GAIN_REQUIRES_EXPLICIT_KEYFRAME_EDIT', () {
    const e = StudioException('ANIMATED_GAIN_REQUIRES_EXPLICIT_KEYFRAME_EDIT');
    expect(e.code, 'ANIMATED_GAIN_REQUIRES_EXPLICIT_KEYFRAME_EDIT');
    expect(e.toString(), contains('ANIMATED_GAIN_REQUIRES_EXPLICIT_KEYFRAME_EDIT'));
  });

  test('L0608 EXC.ANIMATED_OPACITY_REQUIRES_EXPLICIT_KEYFRAME_EDIT', () {
    const e = StudioException('ANIMATED_OPACITY_REQUIRES_EXPLICIT_KEYFRAME_EDIT');
    expect(e.code, 'ANIMATED_OPACITY_REQUIRES_EXPLICIT_KEYFRAME_EDIT');
    expect(e.toString(), contains('ANIMATED_OPACITY_REQUIRES_EXPLICIT_KEYFRAME_EDIT'));
  });

  test('L0608 EXC.ANIMATED_TRANSFORM_REQUIRES_EXPLICIT_KEYFRAME_EDIT', () {
    const e = StudioException('ANIMATED_TRANSFORM_REQUIRES_EXPLICIT_KEYFRAME_EDIT');
    expect(e.code, 'ANIMATED_TRANSFORM_REQUIRES_EXPLICIT_KEYFRAME_EDIT');
    expect(e.toString(), contains('ANIMATED_TRANSFORM_REQUIRES_EXPLICIT_KEYFRAME_EDIT'));
  });

  test('L0608 EXC.ANIMATIC_APPROVAL_STALE', () {
    const e = StudioException('ANIMATIC_APPROVAL_STALE');
    expect(e.code, 'ANIMATIC_APPROVAL_STALE');
    expect(e.toString(), contains('ANIMATIC_APPROVAL_STALE'));
  });

  test('L0608 EXC.API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS', () {
    const e = StudioException('API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS');
    expect(e.code, 'API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS');
    expect(e.toString(), contains('API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS'));
  });

  test('L0608 EXC.API_LICENSE_SCOPE_KIND_UNKNOWN', () {
    const e = StudioException('API_LICENSE_SCOPE_KIND_UNKNOWN');
    expect(e.code, 'API_LICENSE_SCOPE_KIND_UNKNOWN');
    expect(e.toString(), contains('API_LICENSE_SCOPE_KIND_UNKNOWN'));
  });

  test('L0608 EXC.APPEARANCE_UNQUALIFIED', () {
    const e = StudioException('APPEARANCE_UNQUALIFIED');
    expect(e.code, 'APPEARANCE_UNQUALIFIED');
    expect(e.toString(), contains('APPEARANCE_UNQUALIFIED'));
  });

  test('L0608 EXC.APPROVAL_REQUIRED', () {
    const e = StudioException('APPROVAL_REQUIRED');
    expect(e.code, 'APPROVAL_REQUIRED');
    expect(e.toString(), contains('APPROVAL_REQUIRED'));
  });

  test('L0608 EXC.ARCHIVE_PROGRESS_KIND_UNKNOWN', () {
    const e = StudioException('ARCHIVE_PROGRESS_KIND_UNKNOWN');
    expect(e.code, 'ARCHIVE_PROGRESS_KIND_UNKNOWN');
    expect(e.toString(), contains('ARCHIVE_PROGRESS_KIND_UNKNOWN'));
  });

  test('L0608 EXC.ASS_EXPORT_FONT_POLICY_REQUIRED', () {
    const e = StudioException('ASS_EXPORT_FONT_POLICY_REQUIRED');
    expect(e.code, 'ASS_EXPORT_FONT_POLICY_REQUIRED');
    expect(e.toString(), contains('ASS_EXPORT_FONT_POLICY_REQUIRED'));
  });

  test('L0608 EXC.ASS_FONT_COVERAGE_UNAVAILABLE', () {
    const e = StudioException('ASS_FONT_COVERAGE_UNAVAILABLE');
    expect(e.code, 'ASS_FONT_COVERAGE_UNAVAILABLE');
    expect(e.toString(), contains('ASS_FONT_COVERAGE_UNAVAILABLE'));
  });

  test('L0608 EXC.ASS_FONT_POLICY_INVALID', () {
    const e = StudioException('ASS_FONT_POLICY_INVALID');
    expect(e.code, 'ASS_FONT_POLICY_INVALID');
    expect(e.toString(), contains('ASS_FONT_POLICY_INVALID'));
  });

  test('L0608 EXC.ASS_FONT_UNAVAILABLE', () {
    const e = StudioException('ASS_FONT_UNAVAILABLE');
    expect(e.code, 'ASS_FONT_UNAVAILABLE');
    expect(e.toString(), contains('ASS_FONT_UNAVAILABLE'));
  });

  test('L0608 EXC.AUDIO_BLOCK_RESOURCE_LIMIT', () {
    const e = StudioException('AUDIO_BLOCK_RESOURCE_LIMIT');
    expect(e.code, 'AUDIO_BLOCK_RESOURCE_LIMIT');
    expect(e.toString(), contains('AUDIO_BLOCK_RESOURCE_LIMIT'));
  });

  test('L0608 EXC.AUDIO_BUS_UNROUTED', () {
    const e = StudioException('AUDIO_BUS_UNROUTED');
    expect(e.code, 'AUDIO_BUS_UNROUTED');
    expect(e.toString(), contains('AUDIO_BUS_UNROUTED'));
  });

  test('L0608 EXC.AUDIO_LAYOUT_UNSUPPORTED', () {
    const e = StudioException('AUDIO_LAYOUT_UNSUPPORTED');
    expect(e.code, 'AUDIO_LAYOUT_UNSUPPORTED');
    expect(e.toString(), contains('AUDIO_LAYOUT_UNSUPPORTED'));
  });

  test('L0608 EXC.AUDIO_LENGTH_MISMATCH', () {
    const e = StudioException('AUDIO_LENGTH_MISMATCH');
    expect(e.code, 'AUDIO_LENGTH_MISMATCH');
    expect(e.toString(), contains('AUDIO_LENGTH_MISMATCH'));
  });

  test('L0608 EXC.AUDIO_PCM_INVALID', () {
    const e = StudioException('AUDIO_PCM_INVALID');
    expect(e.code, 'AUDIO_PCM_INVALID');
    expect(e.toString(), contains('AUDIO_PCM_INVALID'));
  });

  test('L0608 EXC.AUDIO_SAMPLES_NOT_DROPPED', () {
    const e = StudioException('AUDIO_SAMPLES_NOT_DROPPED');
    expect(e.code, 'AUDIO_SAMPLES_NOT_DROPPED');
    expect(e.toString(), contains('AUDIO_SAMPLES_NOT_DROPPED'));
  });

  test('L0608 EXC.AUDIO_SOURCE_MODE_AMBIGUOUS', () {
    const e = StudioException('AUDIO_SOURCE_MODE_AMBIGUOUS');
    expect(e.code, 'AUDIO_SOURCE_MODE_AMBIGUOUS');
    expect(e.toString(), contains('AUDIO_SOURCE_MODE_AMBIGUOUS'));
  });

  test('L0608 EXC.AUDIO_SOURCE_RANGE_UNAVAILABLE', () {
    const e = StudioException('AUDIO_SOURCE_RANGE_UNAVAILABLE');
    expect(e.code, 'AUDIO_SOURCE_RANGE_UNAVAILABLE');
    expect(e.toString(), contains('AUDIO_SOURCE_RANGE_UNAVAILABLE'));
  });

  test('L0608 EXC.BINDING_MISMATCH', () {
    const e = StudioException('BINDING_MISMATCH');
    expect(e.code, 'BINDING_MISMATCH');
    expect(e.toString(), contains('BINDING_MISMATCH'));
  });

  test('L0608 EXC.BLOB_SIZE_MISMATCH', () {
    const e = StudioException('BLOB_SIZE_MISMATCH');
    expect(e.code, 'BLOB_SIZE_MISMATCH');
    expect(e.toString(), contains('BLOB_SIZE_MISMATCH'));
  });

  test('L0608 EXC.BLOCKED_LAYER_ASSETS', () {
    const e = StudioException('BLOCKED_LAYER_ASSETS');
    expect(e.code, 'BLOCKED_LAYER_ASSETS');
    expect(e.toString(), contains('BLOCKED_LAYER_ASSETS'));
  });

  test('L0608 EXC.BPM_INTEGER_REQUIRED', () {
    const e = StudioException('BPM_INTEGER_REQUIRED');
    expect(e.code, 'BPM_INTEGER_REQUIRED');
    expect(e.toString(), contains('BPM_INTEGER_REQUIRED'));
  });

  test('L0608 EXC.CACHE_BUDGET_INVALID', () {
    const e = StudioException('CACHE_BUDGET_INVALID');
    expect(e.code, 'CACHE_BUDGET_INVALID');
    expect(e.toString(), contains('CACHE_BUDGET_INVALID'));
  });

  test('L0608 EXC.CANCELED', () {
    const e = StudioException('CANCELED');
    expect(e.code, 'CANCELED');
    expect(e.toString(), contains('CANCELED'));
  });

  test('L0608 EXC.CANCEL_SIBLING_JOB', () {
    const e = StudioException('CANCEL_SIBLING_JOB');
    expect(e.code, 'CANCEL_SIBLING_JOB');
    expect(e.toString(), contains('CANCEL_SIBLING_JOB'));
  });

  test('L0608 EXC.CAPABILITY_UNAVAILABLE', () {
    const e = StudioException('CAPABILITY_UNAVAILABLE');
    expect(e.code, 'CAPABILITY_UNAVAILABLE');
    expect(e.toString(), contains('CAPABILITY_UNAVAILABLE'));
  });

  test('L0608 EXC.CAPABILITY_UNSATISFIED', () {
    const e = StudioException('CAPABILITY_UNSATISFIED');
    expect(e.code, 'CAPABILITY_UNSATISFIED');
    expect(e.toString(), contains('CAPABILITY_UNSATISFIED'));
  });

  test('L0608 EXC.CAPABILITY_UNSUPPORTED', () {
    const e = StudioException('CAPABILITY_UNSUPPORTED');
    expect(e.code, 'CAPABILITY_UNSUPPORTED');
    expect(e.toString(), contains('CAPABILITY_UNSUPPORTED'));
  });

  test('L0608 EXC.CAPTION_ASR_REAPPLY_FAILED', () {
    const e = StudioException('CAPTION_ASR_REAPPLY_FAILED');
    expect(e.code, 'CAPTION_ASR_REAPPLY_FAILED');
    expect(e.toString(), contains('CAPTION_ASR_REAPPLY_FAILED'));
  });

  test('L0608 EXC.CAPTION_RENDER_POLICY_NOT_IMPLEMENTED', () {
    const e = StudioException('CAPTION_RENDER_POLICY_NOT_IMPLEMENTED');
    expect(e.code, 'CAPTION_RENDER_POLICY_NOT_IMPLEMENTED');
    expect(e.toString(), contains('CAPTION_RENDER_POLICY_NOT_IMPLEMENTED'));
  });

  test('L0608 EXC.CAPTURE_LIMIT', () {
    const e = StudioException('CAPTURE_LIMIT');
    expect(e.code, 'CAPTURE_LIMIT');
    expect(e.toString(), contains('CAPTURE_LIMIT'));
  });

  test('L0608 EXC.CAS_HASH_DOUBLE_COUNT_FORBIDDEN', () {
    const e = StudioException('CAS_HASH_DOUBLE_COUNT_FORBIDDEN');
    expect(e.code, 'CAS_HASH_DOUBLE_COUNT_FORBIDDEN');
    expect(e.toString(), contains('CAS_HASH_DOUBLE_COUNT_FORBIDDEN'));
  });

  test('L0608 EXC.CAS_NOT_ON_DISK_DB_NOT_READY', () {
    const e = StudioException('CAS_NOT_ON_DISK_DB_NOT_READY');
    expect(e.code, 'CAS_NOT_ON_DISK_DB_NOT_READY');
    expect(e.toString(), contains('CAS_NOT_ON_DISK_DB_NOT_READY'));
  });

  test('L0608 EXC.CHAIN_IMPLICATION_KIND_UNKNOWN', () {
    const e = StudioException('CHAIN_IMPLICATION_KIND_UNKNOWN');
    expect(e.code, 'CHAIN_IMPLICATION_KIND_UNKNOWN');
    expect(e.toString(), contains('CHAIN_IMPLICATION_KIND_UNKNOWN'));
  });

  test('L0608 EXC.CHECKPOINT_NAME_EXISTS', () {
    const e = StudioException('CHECKPOINT_NAME_EXISTS');
    expect(e.code, 'CHECKPOINT_NAME_EXISTS');
    expect(e.toString(), contains('CHECKPOINT_NAME_EXISTS'));
  });

  test('L0608 EXC.CLIPBOARD_EMPTY', () {
    const e = StudioException('CLIPBOARD_EMPTY');
    expect(e.code, 'CLIPBOARD_EMPTY');
    expect(e.toString(), contains('CLIPBOARD_EMPTY'));
  });

  test('L0608 EXC.CLIP_ALREADY_LINKED', () {
    const e = StudioException('CLIP_ALREADY_LINKED');
    expect(e.code, 'CLIP_ALREADY_LINKED');
    expect(e.toString(), contains('CLIP_ALREADY_LINKED'));
  });

  test('L0608 EXC.CLIP_TOO_SHORT', () {
    const e = StudioException('CLIP_TOO_SHORT');
    expect(e.code, 'CLIP_TOO_SHORT');
    expect(e.toString(), contains('CLIP_TOO_SHORT'));
  });

  test('L0608 EXC.COLLISION', () {
    const e = StudioException('COLLISION');
    expect(e.code, 'COLLISION');
    expect(e.toString(), contains('COLLISION'));
  });

  test('L0608 EXC.COLOR_FORMULA_CHANGED', () {
    const e = StudioException('COLOR_FORMULA_CHANGED');
    expect(e.code, 'COLOR_FORMULA_CHANGED');
    expect(e.toString(), contains('COLOR_FORMULA_CHANGED'));
  });

  test('L0608 EXC.COLOR_METADATA_NOT_RETAINED', () {
    const e = StudioException('COLOR_METADATA_NOT_RETAINED');
    expect(e.code, 'COLOR_METADATA_NOT_RETAINED');
    expect(e.toString(), contains('COLOR_METADATA_NOT_RETAINED'));
  });

  test('L0608 EXC.COLOR_POLICY_REQUIRED', () {
    const e = StudioException('COLOR_POLICY_REQUIRED');
    expect(e.code, 'COLOR_POLICY_REQUIRED');
    expect(e.toString(), contains('COLOR_POLICY_REQUIRED'));
  });

  test('L0608 EXC.COMBINATION_NOT_INFERRED', () {
    const e = StudioException('COMBINATION_NOT_INFERRED');
    expect(e.code, 'COMBINATION_NOT_INFERRED');
    expect(e.toString(), contains('COMBINATION_NOT_INFERRED'));
  });

  test('L0608 EXC.COMMAND_ID_REUSED', () {
    const e = StudioException('COMMAND_ID_REUSED');
    expect(e.code, 'COMMAND_ID_REUSED');
    expect(e.toString(), contains('COMMAND_ID_REUSED'));
  });

  test('L0608 EXC.COMPONENT_COMMERCIAL_DOES_NOT_MAKE_CHAIN_COMMERCIAL', () {
    const e = StudioException('COMPONENT_COMMERCIAL_DOES_NOT_MAKE_CHAIN_COMMERCIAL');
    expect(e.code, 'COMPONENT_COMMERCIAL_DOES_NOT_MAKE_CHAIN_COMMERCIAL');
    expect(e.toString(), contains('COMPONENT_COMMERCIAL_DOES_NOT_MAKE_CHAIN_COMMERCIAL'));
  });

  test('L0608 EXC.COMPUTE_RESULT_HASH', () {
    const e = StudioException('COMPUTE_RESULT_HASH');
    expect(e.code, 'COMPUTE_RESULT_HASH');
    expect(e.toString(), contains('COMPUTE_RESULT_HASH'));
  });

  test('L0608 EXC.COMPUTE_RESULT_SCHEMA', () {
    const e = StudioException('COMPUTE_RESULT_SCHEMA');
    expect(e.code, 'COMPUTE_RESULT_SCHEMA');
    expect(e.toString(), contains('COMPUTE_RESULT_SCHEMA'));
  });

  test('L0608 EXC.CONSERVATIVE_PIN_REQUIRED', () {
    const e = StudioException('CONSERVATIVE_PIN_REQUIRED');
    expect(e.code, 'CONSERVATIVE_PIN_REQUIRED');
    expect(e.toString(), contains('CONSERVATIVE_PIN_REQUIRED'));
  });

  test('L0608 EXC.COORDINATOR_BOOT_REUSE', () {
    const e = StudioException('COORDINATOR_BOOT_REUSE');
    expect(e.code, 'COORDINATOR_BOOT_REUSE');
    expect(e.toString(), contains('COORDINATOR_BOOT_REUSE'));
  });

  test('L0608 EXC.COORDINATOR_FENCED', () {
    const e = StudioException('COORDINATOR_FENCED');
    expect(e.code, 'COORDINATOR_FENCED');
    expect(e.toString(), contains('COORDINATOR_FENCED'));
  });

  test('L0608 EXC.CORRECTION_EPOCH_STALE', () {
    const e = StudioException('CORRECTION_EPOCH_STALE');
    expect(e.code, 'CORRECTION_EPOCH_STALE');
    expect(e.toString(), contains('CORRECTION_EPOCH_STALE'));
  });

  test('L0608 EXC.CPU_ENCODER_FALLBACK_FORBIDDEN', () {
    const e = StudioException('CPU_ENCODER_FALLBACK_FORBIDDEN');
    expect(e.code, 'CPU_ENCODER_FALLBACK_FORBIDDEN');
    expect(e.toString(), contains('CPU_ENCODER_FALLBACK_FORBIDDEN'));
  });

  test('L0608 EXC.CROSSFADE_SHORTENS', () {
    const e = StudioException('CROSSFADE_SHORTENS');
    expect(e.code, 'CROSSFADE_SHORTENS');
    expect(e.toString(), contains('CROSSFADE_SHORTENS'));
  });

  test('L0608 EXC.CROSS_VOLUME_RENAME_NOT_ASSUMED', () {
    const e = StudioException('CROSS_VOLUME_RENAME_NOT_ASSUMED');
    expect(e.code, 'CROSS_VOLUME_RENAME_NOT_ASSUMED');
    expect(e.toString(), contains('CROSS_VOLUME_RENAME_NOT_ASSUMED'));
  });

  test('L0608 EXC.DECLARED_RESOURCE_REQUIRED', () {
    const e = StudioException('DECLARED_RESOURCE_REQUIRED');
    expect(e.code, 'DECLARED_RESOURCE_REQUIRED');
    expect(e.toString(), contains('DECLARED_RESOURCE_REQUIRED'));
  });

  test('L0608 EXC.DECODE_ENCODE_NOT_INTERCHANGEABLE', () {
    const e = StudioException('DECODE_ENCODE_NOT_INTERCHANGEABLE');
    expect(e.code, 'DECODE_ENCODE_NOT_INTERCHANGEABLE');
    expect(e.toString(), contains('DECODE_ENCODE_NOT_INTERCHANGEABLE'));
  });

  test('L0608 EXC.DEFINITION_CACHE_LIMIT_INVALID', () {
    const e = StudioException('DEFINITION_CACHE_LIMIT_INVALID');
    expect(e.code, 'DEFINITION_CACHE_LIMIT_INVALID');
    expect(e.toString(), contains('DEFINITION_CACHE_LIMIT_INVALID'));
  });

  test('L0608 EXC.DEFINITION_HISTORY_UNQUALIFIED', () {
    const e = StudioException('DEFINITION_HISTORY_UNQUALIFIED');
    expect(e.code, 'DEFINITION_HISTORY_UNQUALIFIED');
    expect(e.toString(), contains('DEFINITION_HISTORY_UNQUALIFIED'));
  });

  test('L0608 EXC.DEFINITION_PROFILE_UNQUALIFIED', () {
    const e = StudioException('DEFINITION_PROFILE_UNQUALIFIED');
    expect(e.code, 'DEFINITION_PROFILE_UNQUALIFIED');
    expect(e.toString(), contains('DEFINITION_PROFILE_UNQUALIFIED'));
  });

  test('L0608 EXC.DEGRADED_EXPORT_UNMARKED', () {
    const e = StudioException('DEGRADED_EXPORT_UNMARKED');
    expect(e.code, 'DEGRADED_EXPORT_UNMARKED');
    expect(e.toString(), contains('DEGRADED_EXPORT_UNMARKED'));
  });

  test('L0608 EXC.DEMUX_NOT_DECODE', () {
    const e = StudioException('DEMUX_NOT_DECODE');
    expect(e.code, 'DEMUX_NOT_DECODE');
    expect(e.toString(), contains('DEMUX_NOT_DECODE'));
  });

  test('L0608 EXC.DEMUX_NOT_ENCODE', () {
    const e = StudioException('DEMUX_NOT_ENCODE');
    expect(e.code, 'DEMUX_NOT_ENCODE');
    expect(e.toString(), contains('DEMUX_NOT_ENCODE'));
  });

  test('L0608 EXC.DETERMINISTIC_LAYER_REQUIRED', () {
    const e = StudioException('DETERMINISTIC_LAYER_REQUIRED');
    expect(e.code, 'DETERMINISTIC_LAYER_REQUIRED');
    expect(e.toString(), contains('DETERMINISTIC_LAYER_REQUIRED'));
  });

  test('L0608 EXC.DEVICE_RESOURCE_BUSY', () {
    const e = StudioException('DEVICE_RESOURCE_BUSY');
    expect(e.code, 'DEVICE_RESOURCE_BUSY');
    expect(e.toString(), contains('DEVICE_RESOURCE_BUSY'));
  });

  test('L0608 EXC.DEVICE_RESOURCE_QUARANTINED', () {
    const e = StudioException('DEVICE_RESOURCE_QUARANTINED');
    expect(e.code, 'DEVICE_RESOURCE_QUARANTINED');
    expect(e.toString(), contains('DEVICE_RESOURCE_QUARANTINED'));
  });

  test('L0608 EXC.DIALOGUE_OVERFLOW', () {
    const e = StudioException('DIALOGUE_OVERFLOW');
    expect(e.code, 'DIALOGUE_OVERFLOW');
    expect(e.toString(), contains('DIALOGUE_OVERFLOW'));
  });

  test('L0608 EXC.DIRECT_UNREACHABLE', () {
    const e = StudioException('DIRECT_UNREACHABLE');
    expect(e.code, 'DIRECT_UNREACHABLE');
    expect(e.toString(), contains('DIRECT_UNREACHABLE'));
  });

  test('L0608 EXC.DISK_FULL', () {
    const e = StudioException('DISK_FULL');
    expect(e.code, 'DISK_FULL');
    expect(e.toString(), contains('DISK_FULL'));
  });

  test('L0608 EXC.DOUBLE_LATENCY_COMPENSATION', () {
    const e = StudioException('DOUBLE_LATENCY_COMPENSATION');
    expect(e.code, 'DOUBLE_LATENCY_COMPENSATION');
    expect(e.toString(), contains('DOUBLE_LATENCY_COMPENSATION'));
  });

  test('L0608 EXC.DOWNMIX_MATRIX_INVALID', () {
    const e = StudioException('DOWNMIX_MATRIX_INVALID');
    expect(e.code, 'DOWNMIX_MATRIX_INVALID');
    expect(e.toString(), contains('DOWNMIX_MATRIX_INVALID'));
  });

  test('L0608 EXC.DOWNMIX_MATRIX_REQUIRED', () {
    const e = StudioException('DOWNMIX_MATRIX_REQUIRED');
    expect(e.code, 'DOWNMIX_MATRIX_REQUIRED');
    expect(e.toString(), contains('DOWNMIX_MATRIX_REQUIRED'));
  });

  test('L0608 EXC.DRIFT_MAP_REQUIRED', () {
    const e = StudioException('DRIFT_MAP_REQUIRED');
    expect(e.code, 'DRIFT_MAP_REQUIRED');
    expect(e.toString(), contains('DRIFT_MAP_REQUIRED'));
  });

  test('L0608 EXC.DRIFT_MUST_BE_EXPLICIT', () {
    const e = StudioException('DRIFT_MUST_BE_EXPLICIT');
    expect(e.code, 'DRIFT_MUST_BE_EXPLICIT');
    expect(e.toString(), contains('DRIFT_MUST_BE_EXPLICIT'));
  });

  test('L0608 EXC.DROP_HIDDEN_AS_SUCCESS', () {
    const e = StudioException('DROP_HIDDEN_AS_SUCCESS');
    expect(e.code, 'DROP_HIDDEN_AS_SUCCESS');
    expect(e.toString(), contains('DROP_HIDDEN_AS_SUCCESS'));
  });

  test('L0608 EXC.DUPLICATE_IMPORT_NO_OVERWRITE', () {
    const e = StudioException('DUPLICATE_IMPORT_NO_OVERWRITE');
    expect(e.code, 'DUPLICATE_IMPORT_NO_OVERWRITE');
    expect(e.toString(), contains('DUPLICATE_IMPORT_NO_OVERWRITE'));
  });

  test('L0608 EXC.DUPLICATE_SELECTION', () {
    const e = StudioException('DUPLICATE_SELECTION');
    expect(e.code, 'DUPLICATE_SELECTION');
    expect(e.toString(), contains('DUPLICATE_SELECTION'));
  });

  test('L0608 EXC.DURABLE_CHUNK_LOST', () {
    const e = StudioException('DURABLE_CHUNK_LOST');
    expect(e.code, 'DURABLE_CHUNK_LOST');
    expect(e.toString(), contains('DURABLE_CHUNK_LOST'));
  });

  test('L0608 EXC.EFFECT_ORDER_INVALID', () {
    const e = StudioException('EFFECT_ORDER_INVALID');
    expect(e.code, 'EFFECT_ORDER_INVALID');
    expect(e.toString(), contains('EFFECT_ORDER_INVALID'));
  });

  test('L0608 EXC.EFFECT_ORDER_UNKNOWN', () {
    const e = StudioException('EFFECT_ORDER_UNKNOWN');
    expect(e.code, 'EFFECT_ORDER_UNKNOWN');
    expect(e.toString(), contains('EFFECT_ORDER_UNKNOWN'));
  });

  test('L0608 EXC.ENCODER_UNAVAILABLE', () {
    const e = StudioException('ENCODER_UNAVAILABLE');
    expect(e.code, 'ENCODER_UNAVAILABLE');
    expect(e.toString(), contains('ENCODER_UNAVAILABLE'));
  });

  test('L0608 EXC.ENTITLEMENT_NOT_TRANSFERABLE', () {
    const e = StudioException('ENTITLEMENT_NOT_TRANSFERABLE');
    expect(e.code, 'ENTITLEMENT_NOT_TRANSFERABLE');
    expect(e.toString(), contains('ENTITLEMENT_NOT_TRANSFERABLE'));
  });

  test('L0608 EXC.EVIDENCE_INHERITANCE_KIND_UNKNOWN', () {
    const e = StudioException('EVIDENCE_INHERITANCE_KIND_UNKNOWN');
    expect(e.code, 'EVIDENCE_INHERITANCE_KIND_UNKNOWN');
    expect(e.toString(), contains('EVIDENCE_INHERITANCE_KIND_UNKNOWN'));
  });

  test('L0608 EXC.EXPLICIT_SHARED_LIBRARY_REQUIRED', () {
    const e = StudioException('EXPLICIT_SHARED_LIBRARY_REQUIRED');
    expect(e.code, 'EXPLICIT_SHARED_LIBRARY_REQUIRED');
    expect(e.toString(), contains('EXPLICIT_SHARED_LIBRARY_REQUIRED'));
  });

  test('L0608 EXC.EXPORT_BUSY', () {
    const e = StudioException('EXPORT_BUSY');
    expect(e.code, 'EXPORT_BUSY');
    expect(e.toString(), contains('EXPORT_BUSY'));
  });

  test('L0608 EXC.FAILED_FRAME_NOT_AUTO_APPLIED', () {
    const e = StudioException('FAILED_FRAME_NOT_AUTO_APPLIED');
    expect(e.code, 'FAILED_FRAME_NOT_AUTO_APPLIED');
    expect(e.toString(), contains('FAILED_FRAME_NOT_AUTO_APPLIED'));
  });

  test('L0608 EXC.FFMPEG_DRAWTEXT_FORBIDDEN', () {
    const e = StudioException('FFMPEG_DRAWTEXT_FORBIDDEN');
    expect(e.code, 'FFMPEG_DRAWTEXT_FORBIDDEN');
    expect(e.toString(), contains('FFMPEG_DRAWTEXT_FORBIDDEN'));
  });

  test('L0608 EXC.FILENAME_AUTOREPLACE_FORBIDDEN', () {
    const e = StudioException('FILENAME_AUTOREPLACE_FORBIDDEN');
    expect(e.code, 'FILENAME_AUTOREPLACE_FORBIDDEN');
    expect(e.toString(), contains('FILENAME_AUTOREPLACE_FORBIDDEN'));
  });

  test('L0608 EXC.FONT_HASH_MISMATCH', () {
    const e = StudioException('FONT_HASH_MISMATCH');
    expect(e.code, 'FONT_HASH_MISMATCH');
    expect(e.toString(), contains('FONT_HASH_MISMATCH'));
  });

  test('L0608 EXC.FONT_REF_REQUIRED', () {
    const e = StudioException('FONT_REF_REQUIRED');
    expect(e.code, 'FONT_REF_REQUIRED');
    expect(e.toString(), contains('FONT_REF_REQUIRED'));
  });

  test('L0608 EXC.FORGED_MODALITY_ZERO', () {
    const e = StudioException('FORGED_MODALITY_ZERO');
    expect(e.code, 'FORGED_MODALITY_ZERO');
    expect(e.toString(), contains('FORGED_MODALITY_ZERO'));
  });

  test('L0608 EXC.FRAME_CONSTRAINT_UNSUPPORTED', () {
    const e = StudioException('FRAME_CONSTRAINT_UNSUPPORTED');
    expect(e.code, 'FRAME_CONSTRAINT_UNSUPPORTED');
    expect(e.toString(), contains('FRAME_CONSTRAINT_UNSUPPORTED'));
  });

  test('L0608 EXC.FRAME_LAMA_NOT_TEMPORAL_INPAINTING', () {
    const e = StudioException('FRAME_LAMA_NOT_TEMPORAL_INPAINTING');
    expect(e.code, 'FRAME_LAMA_NOT_TEMPORAL_INPAINTING');
    expect(e.toString(), contains('FRAME_LAMA_NOT_TEMPORAL_INPAINTING'));
  });

  test('L0608 EXC.FULL_FILM_RESIDENT', () {
    const e = StudioException('FULL_FILM_RESIDENT');
    expect(e.code, 'FULL_FILM_RESIDENT');
    expect(e.toString(), contains('FULL_FILM_RESIDENT'));
  });

  test('L0608 EXC.GENERATED_OUTPUT_NOT_CANDIDATE', () {
    const e = StudioException('GENERATED_OUTPUT_NOT_CANDIDATE');
    expect(e.code, 'GENERATED_OUTPUT_NOT_CANDIDATE');
    expect(e.toString(), contains('GENERATED_OUTPUT_NOT_CANDIDATE'));
  });

  test('L0608 EXC.GESTURE_INVALID', () {
    const e = StudioException('GESTURE_INVALID');
    expect(e.code, 'GESTURE_INVALID');
    expect(e.toString(), contains('GESTURE_INVALID'));
  });

  test('L0608 EXC.GESTURE_NOT_ACTIVE', () {
    const e = StudioException('GESTURE_NOT_ACTIVE');
    expect(e.code, 'GESTURE_NOT_ACTIVE');
    expect(e.toString(), contains('GESTURE_NOT_ACTIVE'));
  });

  test('L0608 EXC.GESTURE_OPERATION_UNSUPPORTED', () {
    const e = StudioException('GESTURE_OPERATION_UNSUPPORTED');
    expect(e.code, 'GESTURE_OPERATION_UNSUPPORTED');
    expect(e.toString(), contains('GESTURE_OPERATION_UNSUPPORTED'));
  });

  test('L0608 EXC.GESTURE_TARGET_MISMATCH', () {
    const e = StudioException('GESTURE_TARGET_MISMATCH');
    expect(e.code, 'GESTURE_TARGET_MISMATCH');
    expect(e.toString(), contains('GESTURE_TARGET_MISMATCH'));
  });

  test('L0608 EXC.GROUNDING_UNAVAILABLE', () {
    const e = StudioException('GROUNDING_UNAVAILABLE');
    expect(e.code, 'GROUNDING_UNAVAILABLE');
    expect(e.toString(), contains('GROUNDING_UNAVAILABLE'));
  });

  test('L0608 EXC.GROUP_ALREADY_MEMBER', () {
    const e = StudioException('GROUP_ALREADY_MEMBER');
    expect(e.code, 'GROUP_ALREADY_MEMBER');
    expect(e.toString(), contains('GROUP_ALREADY_MEMBER'));
  });

  test('L0608 EXC.GROUP_NOT_FOUND', () {
    const e = StudioException('GROUP_NOT_FOUND');
    expect(e.code, 'GROUP_NOT_FOUND');
    expect(e.toString(), contains('GROUP_NOT_FOUND'));
  });

  test('L0608 EXC.HALLUCINATION_NOT_AUTO_ACCEPTED', () {
    const e = StudioException('HALLUCINATION_NOT_AUTO_ACCEPTED');
    expect(e.code, 'HALLUCINATION_NOT_AUTO_ACCEPTED');
    expect(e.toString(), contains('HALLUCINATION_NOT_AUTO_ACCEPTED'));
  });

  test('L0608 EXC.HANDLE_UNAVAILABLE', () {
    const e = StudioException('HANDLE_UNAVAILABLE');
    expect(e.code, 'HANDLE_UNAVAILABLE');
    expect(e.toString(), contains('HANDLE_UNAVAILABLE'));
  });

  test('L0608 EXC.HARNESS_PROTOCOL_VERSION', () {
    const e = StudioException('HARNESS_PROTOCOL_VERSION');
    expect(e.code, 'HARNESS_PROTOCOL_VERSION');
    expect(e.toString(), contains('HARNESS_PROTOCOL_VERSION'));
  });

  test('L0608 EXC.HARNESS_SCHEMA', () {
    const e = StudioException('HARNESS_SCHEMA');
    expect(e.code, 'HARNESS_SCHEMA');
    expect(e.toString(), contains('HARNESS_SCHEMA'));
  });

  test('L0608 EXC.HDR_PUBLISH_UNTESTED', () {
    const e = StudioException('HDR_PUBLISH_UNTESTED');
    expect(e.code, 'HDR_PUBLISH_UNTESTED');
    expect(e.toString(), contains('HDR_PUBLISH_UNTESTED'));
  });

  test('L0608 EXC.HEADER_FPS_SPEED_CHANGE', () {
    const e = StudioException('HEADER_FPS_SPEED_CHANGE');
    expect(e.code, 'HEADER_FPS_SPEED_CHANGE');
    expect(e.toString(), contains('HEADER_FPS_SPEED_CHANGE'));
  });

  test('L0608 EXC.HEAD_CONFLICT', () {
    const e = StudioException('HEAD_CONFLICT');
    expect(e.code, 'HEAD_CONFLICT');
    expect(e.toString(), contains('HEAD_CONFLICT'));
  });

  test('L0608 EXC.HEAVY_NOT_PAUSED_FIRST', () {
    const e = StudioException('HEAVY_NOT_PAUSED_FIRST');
    expect(e.code, 'HEAVY_NOT_PAUSED_FIRST');
    expect(e.toString(), contains('HEAVY_NOT_PAUSED_FIRST'));
  });

  test('L0608 EXC.HISTORY_FORMAT_UNSUPPORTED', () {
    const e = StudioException('HISTORY_FORMAT_UNSUPPORTED');
    expect(e.code, 'HISTORY_FORMAT_UNSUPPORTED');
    expect(e.toString(), contains('HISTORY_FORMAT_UNSUPPORTED'));
  });

  test('L0608 EXC.ICC_MUST_BE_FIRST', () {
    const e = StudioException('ICC_MUST_BE_FIRST');
    expect(e.code, 'ICC_MUST_BE_FIRST');
    expect(e.toString(), contains('ICC_MUST_BE_FIRST'));
  });

  test('L0608 EXC.ICC_TRANSFORM_SKIPPED', () {
    const e = StudioException('ICC_TRANSFORM_SKIPPED');
    expect(e.code, 'ICC_TRANSFORM_SKIPPED');
    expect(e.toString(), contains('ICC_TRANSFORM_SKIPPED'));
  });

  test('L0608 EXC.IDEMPOTENCY_CONFLICT', () {
    const e = StudioException('IDEMPOTENCY_CONFLICT');
    expect(e.code, 'IDEMPOTENCY_CONFLICT');
    expect(e.toString(), contains('IDEMPOTENCY_CONFLICT'));
  });

  test('L0608 EXC.IDEMPOTENCY_KEY_REUSED', () {
    const e = StudioException('IDEMPOTENCY_KEY_REUSED');
    expect(e.code, 'IDEMPOTENCY_KEY_REUSED');
    expect(e.toString(), contains('IDEMPOTENCY_KEY_REUSED'));
  });

  test('L0608 EXC.IDENTITY_COLLISION', () {
    const e = StudioException('IDENTITY_COLLISION');
    expect(e.code, 'IDENTITY_COLLISION');
    expect(e.toString(), contains('IDENTITY_COLLISION'));
  });

  test('L0608 EXC.IMAGE_DOCUMENT_ROLE_UNKNOWN', () {
    const e = StudioException('IMAGE_DOCUMENT_ROLE_UNKNOWN');
    expect(e.code, 'IMAGE_DOCUMENT_ROLE_UNKNOWN');
    expect(e.toString(), contains('IMAGE_DOCUMENT_ROLE_UNKNOWN'));
  });

  test('L0608 EXC.IMMUTABLE_ID_CONFLICT', () {
    const e = StudioException('IMMUTABLE_ID_CONFLICT');
    expect(e.code, 'IMMUTABLE_ID_CONFLICT');
    expect(e.toString(), contains('IMMUTABLE_ID_CONFLICT'));
  });

  test('L0608 EXC.IMMUTABLE_VERSION_CONFLICT', () {
    const e = StudioException('IMMUTABLE_VERSION_CONFLICT');
    expect(e.code, 'IMMUTABLE_VERSION_CONFLICT');
    expect(e.toString(), contains('IMMUTABLE_VERSION_CONFLICT'));
  });

  test('L0608 EXC.IMPORT_LIMIT', () {
    const e = StudioException('IMPORT_LIMIT');
    expect(e.code, 'IMPORT_LIMIT');
    expect(e.toString(), contains('IMPORT_LIMIT'));
  });

  test('L0608 EXC.INCREMENTAL_SHARED_DOUBLE_COUNT', () {
    const e = StudioException('INCREMENTAL_SHARED_DOUBLE_COUNT');
    expect(e.code, 'INCREMENTAL_SHARED_DOUBLE_COUNT');
    expect(e.toString(), contains('INCREMENTAL_SHARED_DOUBLE_COUNT'));
  });

  test('L0608 EXC.INDEPENDENT_FIXTURE_REQUIRED', () {
    const e = StudioException('INDEPENDENT_FIXTURE_REQUIRED');
    expect(e.code, 'INDEPENDENT_FIXTURE_REQUIRED');
    expect(e.toString(), contains('INDEPENDENT_FIXTURE_REQUIRED'));
  });

  test('L0608 EXC.KEYFRAME_NOT_ON_FRAME', () {
    const e = StudioException('KEYFRAME_NOT_ON_FRAME');
    expect(e.code, 'KEYFRAME_NOT_ON_FRAME');
    expect(e.toString(), contains('KEYFRAME_NOT_ON_FRAME'));
  });

  test('L0608 EXC.KEYFRAME_NOT_ON_SAMPLE', () {
    const e = StudioException('KEYFRAME_NOT_ON_SAMPLE');
    expect(e.code, 'KEYFRAME_NOT_ON_SAMPLE');
    expect(e.toString(), contains('KEYFRAME_NOT_ON_SAMPLE'));
  });

  test('L0608 EXC.LAMA_TEMPORAL_KIND_UNKNOWN', () {
    const e = StudioException('LAMA_TEMPORAL_KIND_UNKNOWN');
    expect(e.code, 'LAMA_TEMPORAL_KIND_UNKNOWN');
    expect(e.toString(), contains('LAMA_TEMPORAL_KIND_UNKNOWN'));
  });

  test('L0608 EXC.LEASE_BUSY', () {
    const e = StudioException('LEASE_BUSY');
    expect(e.code, 'LEASE_BUSY');
    expect(e.toString(), contains('LEASE_BUSY'));
  });

  test('L0608 EXC.LEASE_FENCED', () {
    const e = StudioException('LEASE_FENCED');
    expect(e.code, 'LEASE_FENCED');
    expect(e.toString(), contains('LEASE_FENCED'));
  });

  test('L0608 EXC.LEASE_PROGRESS_INVALID', () {
    const e = StudioException('LEASE_PROGRESS_INVALID');
    expect(e.code, 'LEASE_PROGRESS_INVALID');
    expect(e.toString(), contains('LEASE_PROGRESS_INVALID'));
  });

  test('L0608 EXC.LEGACY_8D_CONTEXT_MUST_NOT_ALLOW_ALONE', () {
    const e = StudioException('LEGACY_8D_CONTEXT_MUST_NOT_ALLOW_ALONE');
    expect(e.code, 'LEGACY_8D_CONTEXT_MUST_NOT_ALLOW_ALONE');
    expect(e.toString(), contains('LEGACY_8D_CONTEXT_MUST_NOT_ALLOW_ALONE'));
  });

  test('L0608 EXC.LEGACY_CONTEXT_ADAPTER_KIND_UNKNOWN', () {
    const e = StudioException('LEGACY_CONTEXT_ADAPTER_KIND_UNKNOWN');
    expect(e.code, 'LEGACY_CONTEXT_ADAPTER_KIND_UNKNOWN');
    expect(e.toString(), contains('LEGACY_CONTEXT_ADAPTER_KIND_UNKNOWN'));
  });

  test('L0608 EXC.LICENSE_FACTS_EPOCH_KIND_UNKNOWN', () {
    const e = StudioException('LICENSE_FACTS_EPOCH_KIND_UNKNOWN');
    expect(e.code, 'LICENSE_FACTS_EPOCH_KIND_UNKNOWN');
    expect(e.toString(), contains('LICENSE_FACTS_EPOCH_KIND_UNKNOWN'));
  });

  test('L0608 EXC.LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS', () {
    const e = StudioException('LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS');
    expect(e.code, 'LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS');
    expect(e.toString(), contains('LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS'));
  });

  test('L0608 EXC.LICENSE_WARNING_MUST_NOT_REBLOCK_VIA_LEGACY_RIGHTS_EPOCH', () {
    const e = StudioException('LICENSE_WARNING_MUST_NOT_REBLOCK_VIA_LEGACY_RIGHTS_EPOCH');
    expect(e.code, 'LICENSE_WARNING_MUST_NOT_REBLOCK_VIA_LEGACY_RIGHTS_EPOCH');
    expect(e.toString(), contains('LICENSE_WARNING_MUST_NOT_REBLOCK_VIA_LEGACY_RIGHTS_EPOCH'));
  });

  test('L0608 EXC.LOW_PERSONAL_REVENUE_DOES_NOT_LIFT_TERRITORY', () {
    const e = StudioException('LOW_PERSONAL_REVENUE_DOES_NOT_LIFT_TERRITORY');
    expect(e.code, 'LOW_PERSONAL_REVENUE_DOES_NOT_LIFT_TERRITORY');
    expect(e.toString(), contains('LOW_PERSONAL_REVENUE_DOES_NOT_LIFT_TERRITORY'));
  });

  test('L0608 EXC.LOW_PERSONAL_REVENUE_DOES_NOT_PROMISE_GLOBAL_DISTRIBUTION', () {
    const e = StudioException('LOW_PERSONAL_REVENUE_DOES_NOT_PROMISE_GLOBAL_DISTRIBUTION');
    expect(e.code, 'LOW_PERSONAL_REVENUE_DOES_NOT_PROMISE_GLOBAL_DISTRIBUTION');
    expect(e.toString(), contains('LOW_PERSONAL_REVENUE_DOES_NOT_PROMISE_GLOBAL_DISTRIBUTION'));
  });

  test('L0608 EXC.MANUAL_LOCKED', () {
    const e = StudioException('MANUAL_LOCKED');
    expect(e.code, 'MANUAL_LOCKED');
    expect(e.toString(), contains('MANUAL_LOCKED'));
  });

  test('L0608 EXC.MARKER_SIDECAR_INVALID', () {
    const e = StudioException('MARKER_SIDECAR_INVALID');
    expect(e.code, 'MARKER_SIDECAR_INVALID');
    expect(e.toString(), contains('MARKER_SIDECAR_INVALID'));
  });

  test('L0608 EXC.MASK_LOCK_CONFLICT', () {
    const e = StudioException('MASK_LOCK_CONFLICT');
    expect(e.code, 'MASK_LOCK_CONFLICT');
    expect(e.toString(), contains('MASK_LOCK_CONFLICT'));
  });

  test('L0608 EXC.MASK_MEDIA_UNSUPPORTED', () {
    const e = StudioException('MASK_MEDIA_UNSUPPORTED');
    expect(e.code, 'MASK_MEDIA_UNSUPPORTED');
    expect(e.toString(), contains('MASK_MEDIA_UNSUPPORTED'));
  });

  test('L0608 EXC.MASK_RETIME_INTERPOLATION_UNSUPPORTED', () {
    const e = StudioException('MASK_RETIME_INTERPOLATION_UNSUPPORTED');
    expect(e.code, 'MASK_RETIME_INTERPOLATION_UNSUPPORTED');
    expect(e.toString(), contains('MASK_RETIME_INTERPOLATION_UNSUPPORTED'));
  });

  test('L0608 EXC.MASK_SOURCE_CHANGED', () {
    const e = StudioException('MASK_SOURCE_CHANGED');
    expect(e.code, 'MASK_SOURCE_CHANGED');
    expect(e.toString(), contains('MASK_SOURCE_CHANGED'));
  });

  test('L0608 EXC.MEDIA_ADAPTER_NOT_INSTALLED', () {
    const e = StudioException('MEDIA_ADAPTER_NOT_INSTALLED');
    expect(e.code, 'MEDIA_ADAPTER_NOT_INSTALLED');
    expect(e.toString(), contains('MEDIA_ADAPTER_NOT_INSTALLED'));
  });

  test('L0608 EXC.MEDIA_NOT_PROXIED', () {
    const e = StudioException('MEDIA_NOT_PROXIED');
    expect(e.code, 'MEDIA_NOT_PROXIED');
    expect(e.toString(), contains('MEDIA_NOT_PROXIED'));
  });

  test('L0608 EXC.METADATA_INTERPRETATION_REQUIRED', () {
    const e = StudioException('METADATA_INTERPRETATION_REQUIRED');
    expect(e.code, 'METADATA_INTERPRETATION_REQUIRED');
    expect(e.toString(), contains('METADATA_INTERPRETATION_REQUIRED'));
  });

  test('L0608 EXC.METADATA_NOT_PRESERVED', () {
    const e = StudioException('METADATA_NOT_PRESERVED');
    expect(e.code, 'METADATA_NOT_PRESERVED');
    expect(e.toString(), contains('METADATA_NOT_PRESERVED'));
  });

  test('L0608 EXC.MIGRATION_CHECKSUM_MISMATCH', () {
    const e = StudioException('MIGRATION_CHECKSUM_MISMATCH');
    expect(e.code, 'MIGRATION_CHECKSUM_MISMATCH');
    expect(e.toString(), contains('MIGRATION_CHECKSUM_MISMATCH'));
  });

  test('L0608 EXC.MISSING_ORIGINAL_EXPORT', () {
    const e = StudioException('MISSING_ORIGINAL_EXPORT');
    expect(e.code, 'MISSING_ORIGINAL_EXPORT');
    expect(e.toString(), contains('MISSING_ORIGINAL_EXPORT'));
  });

  test('L0608 EXC.MMAP_NOT_ZERO_RESIDENT', () {
    const e = StudioException('MMAP_NOT_ZERO_RESIDENT');
    expect(e.code, 'MMAP_NOT_ZERO_RESIDENT');
    expect(e.toString(), contains('MMAP_NOT_ZERO_RESIDENT'));
  });

  test('L0608 EXC.MODEL_ABI_UNVERIFIED', () {
    const e = StudioException('MODEL_ABI_UNVERIFIED');
    expect(e.code, 'MODEL_ABI_UNVERIFIED');
    expect(e.toString(), contains('MODEL_ABI_UNVERIFIED'));
  });

  test('L0608 EXC.MODEL_UNAVAILABLE', () {
    const e = StudioException('MODEL_UNAVAILABLE');
    expect(e.code, 'MODEL_UNAVAILABLE');
    expect(e.toString(), contains('MODEL_UNAVAILABLE'));
  });

  test('L0608 EXC.NAMESPACE_MISMATCH', () {
    const e = StudioException('NAMESPACE_MISMATCH');
    expect(e.code, 'NAMESPACE_MISMATCH');
    expect(e.toString(), contains('NAMESPACE_MISMATCH'));
  });

  test('L0608 EXC.NATIVE_ENGINE_CLOSED', () {
    const e = StudioException('NATIVE_ENGINE_CLOSED');
    expect(e.code, 'NATIVE_ENGINE_CLOSED');
    expect(e.toString(), contains('NATIVE_ENGINE_CLOSED'));
  });

  test('L0608 EXC.NORMALIZATION_MUST_BE_EXPLICIT', () {
    const e = StudioException('NORMALIZATION_MUST_BE_EXPLICIT');
    expect(e.code, 'NORMALIZATION_MUST_BE_EXPLICIT');
    expect(e.toString(), contains('NORMALIZATION_MUST_BE_EXPLICIT'));
  });

  test('L0608 EXC.NOT_ADJACENT', () {
    const e = StudioException('NOT_ADJACENT');
    expect(e.code, 'NOT_ADJACENT');
    expect(e.toString(), contains('NOT_ADJACENT'));
  });

  test('L0608 EXC.NOT_FOUND', () {
    const e = StudioException('NOT_FOUND');
    expect(e.code, 'NOT_FOUND');
    expect(e.toString(), contains('NOT_FOUND'));
  });

  test('L0608 EXC.NOT_ON_FRAME', () {
    const e = StudioException('NOT_ON_FRAME');
    expect(e.code, 'NOT_ON_FRAME');
    expect(e.toString(), contains('NOT_ON_FRAME'));
  });

  test('L0608 EXC.NOT_ON_SAMPLE', () {
    const e = StudioException('NOT_ON_SAMPLE');
    expect(e.code, 'NOT_ON_SAMPLE');
    expect(e.toString(), contains('NOT_ON_SAMPLE'));
  });

  test('L0608 EXC.OFFLINE_FORGERY', () {
    const e = StudioException('OFFLINE_FORGERY');
    expect(e.code, 'OFFLINE_FORGERY');
    expect(e.toString(), contains('OFFLINE_FORGERY'));
  });

  test('L0608 EXC.OLA_CHUNK_MISSING', () {
    const e = StudioException('OLA_CHUNK_MISSING');
    expect(e.code, 'OLA_CHUNK_MISSING');
    expect(e.toString(), contains('OLA_CHUNK_MISSING'));
  });

  test('L0608 EXC.OLA_CLIP', () {
    const e = StudioException('OLA_CLIP');
    expect(e.code, 'OLA_CLIP');
    expect(e.toString(), contains('OLA_CLIP'));
  });

  test('L0608 EXC.OLA_NAN_OUTPUT', () {
    const e = StudioException('OLA_NAN_OUTPUT');
    expect(e.code, 'OLA_NAN_OUTPUT');
    expect(e.toString(), contains('OLA_NAN_OUTPUT'));
  });

  test('L0608 EXC.OLA_ZERO_BOUNDARY_WEIGHT', () {
    const e = StudioException('OLA_ZERO_BOUNDARY_WEIGHT');
    expect(e.code, 'OLA_ZERO_BOUNDARY_WEIGHT');
    expect(e.toString(), contains('OLA_ZERO_BOUNDARY_WEIGHT'));
  });

  test('L0608 EXC.OLD_APP_MUST_NOT_CLAIM_CURRENT_APP_EXECUTED', () {
    const e = StudioException('OLD_APP_MUST_NOT_CLAIM_CURRENT_APP_EXECUTED');
    expect(e.code, 'OLD_APP_MUST_NOT_CLAIM_CURRENT_APP_EXECUTED');
    expect(e.toString(), contains('OLD_APP_MUST_NOT_CLAIM_CURRENT_APP_EXECUTED'));
  });

  test('L0608 EXC.OLD_APP_POLICY_KIND_UNKNOWN', () {
    const e = StudioException('OLD_APP_POLICY_KIND_UNKNOWN');
    expect(e.code, 'OLD_APP_POLICY_KIND_UNKNOWN');
    expect(e.toString(), contains('OLD_APP_POLICY_KIND_UNKNOWN'));
  });

  test('L0608 EXC.OLD_APP_POLICY_UNSUPPORTED', () {
    const e = StudioException('OLD_APP_POLICY_UNSUPPORTED');
    expect(e.code, 'OLD_APP_POLICY_UNSUPPORTED');
    expect(e.toString(), contains('OLD_APP_POLICY_UNSUPPORTED'));
  });

  test('L0608 EXC.OPACITY_SCHEDULE_RANGE', () {
    const e = StudioException('OPACITY_SCHEDULE_RANGE');
    expect(e.code, 'OPACITY_SCHEDULE_RANGE');
    expect(e.toString(), contains('OPACITY_SCHEDULE_RANGE'));
  });

  test('L0608 EXC.OPERATION_FACT_DECISION_KIND_UNKNOWN', () {
    const e = StudioException('OPERATION_FACT_DECISION_KIND_UNKNOWN');
    expect(e.code, 'OPERATION_FACT_DECISION_KIND_UNKNOWN');
    expect(e.toString(), contains('OPERATION_FACT_DECISION_KIND_UNKNOWN'));
  });

  test('L0608 EXC.OPERATION_MUST_RECORD_FACTS_AND_DECISION', () {
    const e = StudioException('OPERATION_MUST_RECORD_FACTS_AND_DECISION');
    expect(e.code, 'OPERATION_MUST_RECORD_FACTS_AND_DECISION');
    expect(e.toString(), contains('OPERATION_MUST_RECORD_FACTS_AND_DECISION'));
  });

  test('L0608 EXC.ORIGINAL_RECORDING_NOT_RETAINED', () {
    const e = StudioException('ORIGINAL_RECORDING_NOT_RETAINED');
    expect(e.code, 'ORIGINAL_RECORDING_NOT_RETAINED');
    expect(e.toString(), contains('ORIGINAL_RECORDING_NOT_RETAINED'));
  });

  test('L0608 EXC.OUTPUT_TIME_IMMUTABLE', () {
    const e = StudioException('OUTPUT_TIME_IMMUTABLE');
    expect(e.code, 'OUTPUT_TIME_IMMUTABLE');
    expect(e.toString(), contains('OUTPUT_TIME_IMMUTABLE'));
  });

  test('L0608 EXC.PAIRING_CONFIRMATION_MISMATCH', () {
    const e = StudioException('PAIRING_CONFIRMATION_MISMATCH');
    expect(e.code, 'PAIRING_CONFIRMATION_MISMATCH');
    expect(e.toString(), contains('PAIRING_CONFIRMATION_MISMATCH'));
  });

  test('L0608 EXC.PAIRING_OFFER_EXPIRED_OR_USED', () {
    const e = StudioException('PAIRING_OFFER_EXPIRED_OR_USED');
    expect(e.code, 'PAIRING_OFFER_EXPIRED_OR_USED');
    expect(e.toString(), contains('PAIRING_OFFER_EXPIRED_OR_USED'));
  });

  test('L0608 EXC.PARENT_MISMATCH', () {
    const e = StudioException('PARENT_MISMATCH');
    expect(e.code, 'PARENT_MISMATCH');
    expect(e.toString(), contains('PARENT_MISMATCH'));
  });

  test('L0608 EXC.PATH_FROM_LLM', () {
    const e = StudioException('PATH_FROM_LLM');
    expect(e.code, 'PATH_FROM_LLM');
    expect(e.toString(), contains('PATH_FROM_LLM'));
  });

  test('L0608 EXC.PATH_ORIGIN_KIND_UNKNOWN', () {
    const e = StudioException('PATH_ORIGIN_KIND_UNKNOWN');
    expect(e.code, 'PATH_ORIGIN_KIND_UNKNOWN');
    expect(e.toString(), contains('PATH_ORIGIN_KIND_UNKNOWN'));
  });

  test('L0608 EXC.PCM_OUTPUT_MUST_BE_NEW', () {
    const e = StudioException('PCM_OUTPUT_MUST_BE_NEW');
    expect(e.code, 'PCM_OUTPUT_MUST_BE_NEW');
    expect(e.toString(), contains('PCM_OUTPUT_MUST_BE_NEW'));
  });

  test('L0608 EXC.PEER_BLOB_CHUNK_CONFLICT', () {
    const e = StudioException('PEER_BLOB_CHUNK_CONFLICT');
    expect(e.code, 'PEER_BLOB_CHUNK_CONFLICT');
    expect(e.toString(), contains('PEER_BLOB_CHUNK_CONFLICT'));
  });

  test('L0608 EXC.PEER_BLOB_CHUNK_HASH', () {
    const e = StudioException('PEER_BLOB_CHUNK_HASH');
    expect(e.code, 'PEER_BLOB_CHUNK_HASH');
    expect(e.toString(), contains('PEER_BLOB_CHUNK_HASH'));
  });

  test('L0608 EXC.PEER_BLOB_INCOMPLETE', () {
    const e = StudioException('PEER_BLOB_INCOMPLETE');
    expect(e.code, 'PEER_BLOB_INCOMPLETE');
    expect(e.toString(), contains('PEER_BLOB_INCOMPLETE'));
  });

  test('L0608 EXC.PEER_BLOB_NOT_GRANTED', () {
    const e = StudioException('PEER_BLOB_NOT_GRANTED');
    expect(e.code, 'PEER_BLOB_NOT_GRANTED');
    expect(e.toString(), contains('PEER_BLOB_NOT_GRANTED'));
  });

  test('L0608 EXC.PEER_CERTIFICATE_REQUIRED', () {
    const e = StudioException('PEER_CERTIFICATE_REQUIRED');
    expect(e.code, 'PEER_CERTIFICATE_REQUIRED');
    expect(e.toString(), contains('PEER_CERTIFICATE_REQUIRED'));
  });

  test('L0608 EXC.PEER_CLOCK_ROLLBACK', () {
    const e = StudioException('PEER_CLOCK_ROLLBACK');
    expect(e.code, 'PEER_CLOCK_ROLLBACK');
    expect(e.toString(), contains('PEER_CLOCK_ROLLBACK'));
  });

  test('L0608 EXC.PEER_GRANT_EXPIRED', () {
    const e = StudioException('PEER_GRANT_EXPIRED');
    expect(e.code, 'PEER_GRANT_EXPIRED');
    expect(e.toString(), contains('PEER_GRANT_EXPIRED'));
  });

  test('L0608 EXC.PEER_INPUT_LIMIT', () {
    const e = StudioException('PEER_INPUT_LIMIT');
    expect(e.code, 'PEER_INPUT_LIMIT');
    expect(e.toString(), contains('PEER_INPUT_LIMIT'));
  });

  test('L0608 EXC.PEER_NOT_AUTHORIZED', () {
    const e = StudioException('PEER_NOT_AUTHORIZED');
    expect(e.code, 'PEER_NOT_AUTHORIZED');
    expect(e.toString(), contains('PEER_NOT_AUTHORIZED'));
  });

  test('L0608 EXC.PEER_RESULT_SOURCE', () {
    const e = StudioException('PEER_RESULT_SOURCE');
    expect(e.code, 'PEER_RESULT_SOURCE');
    expect(e.toString(), contains('PEER_RESULT_SOURCE'));
  });

  test('L0608 EXC.PEER_SERVER_PIN_MISMATCH', () {
    const e = StudioException('PEER_SERVER_PIN_MISMATCH');
    expect(e.code, 'PEER_SERVER_PIN_MISMATCH');
    expect(e.toString(), contains('PEER_SERVER_PIN_MISMATCH'));
  });

  test('L0608 EXC.PEER_TLS_REJECTED', () {
    const e = StudioException('PEER_TLS_REJECTED');
    expect(e.code, 'PEER_TLS_REJECTED');
    expect(e.toString(), contains('PEER_TLS_REJECTED'));
  });

  test('L0608 EXC.PENDING_RESULT_PROTOCOL', () {
    const e = StudioException('PENDING_RESULT_PROTOCOL');
    expect(e.code, 'PENDING_RESULT_PROTOCOL');
    expect(e.toString(), contains('PENDING_RESULT_PROTOCOL'));
  });

  test('L0608 EXC.PERMISSION_DENIED', () {
    const e = StudioException('PERMISSION_DENIED');
    expect(e.code, 'PERMISSION_DENIED');
    expect(e.toString(), contains('PERMISSION_DENIED'));
  });

  test('L0608 EXC.PERSONAL_COMMERCIAL_OUTPUT_RIGHT_NOT_ERASED', () {
    const e = StudioException('PERSONAL_COMMERCIAL_OUTPUT_RIGHT_NOT_ERASED');
    expect(e.code, 'PERSONAL_COMMERCIAL_OUTPUT_RIGHT_NOT_ERASED');
    expect(e.toString(), contains('PERSONAL_COMMERCIAL_OUTPUT_RIGHT_NOT_ERASED'));
  });

  test('L0608 EXC.PERSONAL_OUTPUT_RIGHT_KIND_UNKNOWN', () {
    const e = StudioException('PERSONAL_OUTPUT_RIGHT_KIND_UNKNOWN');
    expect(e.code, 'PERSONAL_OUTPUT_RIGHT_KIND_UNKNOWN');
    expect(e.toString(), contains('PERSONAL_OUTPUT_RIGHT_KIND_UNKNOWN'));
  });

  test('L0608 EXC.PERSONAL_REVENUE_OBLIGATION_KIND_UNKNOWN', () {
    const e = StudioException('PERSONAL_REVENUE_OBLIGATION_KIND_UNKNOWN');
    expect(e.code, 'PERSONAL_REVENUE_OBLIGATION_KIND_UNKNOWN');
    expect(e.toString(), contains('PERSONAL_REVENUE_OBLIGATION_KIND_UNKNOWN'));
  });

  test('L0608 EXC.PITCH_PRESERVED_UNAVAILABLE', () {
    const e = StudioException('PITCH_PRESERVED_UNAVAILABLE');
    expect(e.code, 'PITCH_PRESERVED_UNAVAILABLE');
    expect(e.toString(), contains('PITCH_PRESERVED_UNAVAILABLE'));
  });

  test('L0608 EXC.PLAN_CYCLE', () {
    const e = StudioException('PLAN_CYCLE');
    expect(e.code, 'PLAN_CYCLE');
    expect(e.toString(), contains('PLAN_CYCLE'));
  });

  test('L0608 EXC.PLAN_DEPENDENCY_PENDING', () {
    const e = StudioException('PLAN_DEPENDENCY_PENDING');
    expect(e.code, 'PLAN_DEPENDENCY_PENDING');
    expect(e.toString(), contains('PLAN_DEPENDENCY_PENDING'));
  });

  test('L0608 EXC.PLAN_EXECUTION_SUBSET_REQUIRED', () {
    const e = StudioException('PLAN_EXECUTION_SUBSET_REQUIRED');
    expect(e.code, 'PLAN_EXECUTION_SUBSET_REQUIRED');
    expect(e.toString(), contains('PLAN_EXECUTION_SUBSET_REQUIRED'));
  });

  test('L0608 EXC.PLAN_FANOUT', () {
    const e = StudioException('PLAN_FANOUT');
    expect(e.code, 'PLAN_FANOUT');
    expect(e.toString(), contains('PLAN_FANOUT'));
  });

  test('L0608 EXC.PLAN_LIMIT', () {
    const e = StudioException('PLAN_LIMIT');
    expect(e.code, 'PLAN_LIMIT');
    expect(e.toString(), contains('PLAN_LIMIT'));
  });

  test('L0608 EXC.PLAN_NOT_FOUND', () {
    const e = StudioException('PLAN_NOT_FOUND');
    expect(e.code, 'PLAN_NOT_FOUND');
    expect(e.toString(), contains('PLAN_NOT_FOUND'));
  });

  test('L0608 EXC.PLAN_WALL_BUDGET_EXHAUSTED', () {
    const e = StudioException('PLAN_WALL_BUDGET_EXHAUSTED');
    expect(e.code, 'PLAN_WALL_BUDGET_EXHAUSTED');
    expect(e.toString(), contains('PLAN_WALL_BUDGET_EXHAUSTED'));
  });

  test('L0608 EXC.PLAY_AI_FORBIDDEN', () {
    const e = StudioException('PLAY_AI_FORBIDDEN');
    expect(e.code, 'PLAY_AI_FORBIDDEN');
    expect(e.toString(), contains('PLAY_AI_FORBIDDEN'));
  });

  test('L0608 EXC.PLAY_COMPUTE_CANNOT_ADVANCE', () {
    const e = StudioException('PLAY_COMPUTE_CANNOT_ADVANCE');
    expect(e.code, 'PLAY_COMPUTE_CANNOT_ADVANCE');
    expect(e.toString(), contains('PLAY_COMPUTE_CANNOT_ADVANCE'));
  });

  test('L0608 EXC.PLAY_CONSENT_REQUIRED', () {
    const e = StudioException('PLAY_CONSENT_REQUIRED');
    expect(e.code, 'PLAY_CONSENT_REQUIRED');
    expect(e.toString(), contains('PLAY_CONSENT_REQUIRED'));
  });

  test('L0608 EXC.PLAY_DEVICE_TRUST', () {
    const e = StudioException('PLAY_DEVICE_TRUST');
    expect(e.code, 'PLAY_DEVICE_TRUST');
    expect(e.toString(), contains('PLAY_DEVICE_TRUST'));
  });

  test('L0608 EXC.PLAY_HOST_OFFLINE', () {
    const e = StudioException('PLAY_HOST_OFFLINE');
    expect(e.code, 'PLAY_HOST_OFFLINE');
    expect(e.toString(), contains('PLAY_HOST_OFFLINE'));
  });

  test('L0608 EXC.PLAY_PERMISSION_DENIED', () {
    const e = StudioException('PLAY_PERMISSION_DENIED');
    expect(e.code, 'PLAY_PERMISSION_DENIED');
    expect(e.toString(), contains('PLAY_PERMISSION_DENIED'));
  });

  test('L0608 EXC.PLAY_PRIVATE_INPUT', () {
    const e = StudioException('PLAY_PRIVATE_INPUT');
    expect(e.code, 'PLAY_PRIVATE_INPUT');
    expect(e.toString(), contains('PLAY_PRIVATE_INPUT'));
  });

  test('L0608 EXC.PLAY_ROLE_REVOKED', () {
    const e = StudioException('PLAY_ROLE_REVOKED');
    expect(e.code, 'PLAY_ROLE_REVOKED');
    expect(e.toString(), contains('PLAY_ROLE_REVOKED'));
  });

  test('L0608 EXC.PLAY_SCRIPT_LOCKED', () {
    const e = StudioException('PLAY_SCRIPT_LOCKED');
    expect(e.code, 'PLAY_SCRIPT_LOCKED');
    expect(e.toString(), contains('PLAY_SCRIPT_LOCKED'));
  });

  test('L0608 EXC.PLAY_SELF_APPROVAL', () {
    const e = StudioException('PLAY_SELF_APPROVAL');
    expect(e.code, 'PLAY_SELF_APPROVAL');
    expect(e.toString(), contains('PLAY_SELF_APPROVAL'));
  });

  test('L0608 EXC.PLAY_STALE_REVISION', () {
    const e = StudioException('PLAY_STALE_REVISION');
    expect(e.code, 'PLAY_STALE_REVISION');
    expect(e.toString(), contains('PLAY_STALE_REVISION'));
  });

  test('L0608 EXC.PLAY_TASK_STATE', () {
    const e = StudioException('PLAY_TASK_STATE');
    expect(e.code, 'PLAY_TASK_STATE');
    expect(e.toString(), contains('PLAY_TASK_STATE'));
  });

  test('L0608 EXC.PLAY_UNSUPPORTED_PROPOSAL', () {
    const e = StudioException('PLAY_UNSUPPORTED_PROPOSAL');
    expect(e.code, 'PLAY_UNSUPPORTED_PROPOSAL');
    expect(e.toString(), contains('PLAY_UNSUPPORTED_PROPOSAL'));
  });

  test('L0608 EXC.POSIX_SEMANTICS_NOT_REUSED', () {
    const e = StudioException('POSIX_SEMANTICS_NOT_REUSED');
    expect(e.code, 'POSIX_SEMANTICS_NOT_REUSED');
    expect(e.toString(), contains('POSIX_SEMANTICS_NOT_REUSED'));
  });

  test('L0608 EXC.PREVIEW_FRAME_INVALID', () {
    const e = StudioException('PREVIEW_FRAME_INVALID');
    expect(e.code, 'PREVIEW_FRAME_INVALID');
    expect(e.toString(), contains('PREVIEW_FRAME_INVALID'));
  });

  test('L0608 EXC.PREVIEW_PROJECT_CHANGED', () {
    const e = StudioException('PREVIEW_PROJECT_CHANGED');
    expect(e.code, 'PREVIEW_PROJECT_CHANGED');
    expect(e.toString(), contains('PREVIEW_PROJECT_CHANGED'));
  });

  test('L0608 EXC.PREVIEW_SCREENSHOT_NOT_EXPORT', () {
    const e = StudioException('PREVIEW_SCREENSHOT_NOT_EXPORT');
    expect(e.code, 'PREVIEW_SCREENSHOT_NOT_EXPORT');
    expect(e.toString(), contains('PREVIEW_SCREENSHOT_NOT_EXPORT'));
  });

  test('L0608 EXC.PREVIEW_SUPERSEDED', () {
    const e = StudioException('PREVIEW_SUPERSEDED');
    expect(e.code, 'PREVIEW_SUPERSEDED');
    expect(e.toString(), contains('PREVIEW_SUPERSEDED'));
  });

  test('L0608 EXC.PREVIEW_TIME_INVALID', () {
    const e = StudioException('PREVIEW_TIME_INVALID');
    expect(e.code, 'PREVIEW_TIME_INVALID');
    expect(e.toString(), contains('PREVIEW_TIME_INVALID'));
  });

  test('L0608 EXC.PRIOR_VERSION_EVIDENCE_NOT_INHERITED', () {
    const e = StudioException('PRIOR_VERSION_EVIDENCE_NOT_INHERITED');
    expect(e.code, 'PRIOR_VERSION_EVIDENCE_NOT_INHERITED');
    expect(e.toString(), contains('PRIOR_VERSION_EVIDENCE_NOT_INHERITED'));
  });

  test('L0608 EXC.PROFILE_NOT_QUALIFIED', () {
    const e = StudioException('PROFILE_NOT_QUALIFIED');
    expect(e.code, 'PROFILE_NOT_QUALIFIED');
    expect(e.toString(), contains('PROFILE_NOT_QUALIFIED'));
  });

  test('L0608 EXC.PROJECT_CHANGED', () {
    const e = StudioException('PROJECT_CHANGED');
    expect(e.code, 'PROJECT_CHANGED');
    expect(e.toString(), contains('PROJECT_CHANGED'));
  });

  test('L0608 EXC.PROJECT_EXISTS', () {
    const e = StudioException('PROJECT_EXISTS');
    expect(e.code, 'PROJECT_EXISTS');
    expect(e.toString(), contains('PROJECT_EXISTS'));
  });

  test('L0608 EXC.PROJECT_NOT_FOUND', () {
    const e = StudioException('PROJECT_NOT_FOUND');
    expect(e.code, 'PROJECT_NOT_FOUND');
    expect(e.toString(), contains('PROJECT_NOT_FOUND'));
  });

  test('L0608 EXC.PROMPT_OBJECT_LAYER_FORBIDDEN', () {
    const e = StudioException('PROMPT_OBJECT_LAYER_FORBIDDEN');
    expect(e.code, 'PROMPT_OBJECT_LAYER_FORBIDDEN');
    expect(e.toString(), contains('PROMPT_OBJECT_LAYER_FORBIDDEN'));
  });

  test('L0608 EXC.PROMPT_TEXT_REQUIRED', () {
    const e = StudioException('PROMPT_TEXT_REQUIRED');
    expect(e.code, 'PROMPT_TEXT_REQUIRED');
    expect(e.toString(), contains('PROMPT_TEXT_REQUIRED'));
  });

  test('L0608 EXC.PROPOSAL_CANCELLED', () {
    const e = StudioException('PROPOSAL_CANCELLED');
    expect(e.code, 'PROPOSAL_CANCELLED');
    expect(e.toString(), contains('PROPOSAL_CANCELLED'));
  });

  test('L0608 EXC.PROTECTED_SOURCE_OUTPUT', () {
    const e = StudioException('PROTECTED_SOURCE_OUTPUT');
    expect(e.code, 'PROTECTED_SOURCE_OUTPUT');
    expect(e.toString(), contains('PROTECTED_SOURCE_OUTPUT'));
  });

  test('L0608 EXC.PROVIDER_UNVALIDATED', () {
    const e = StudioException('PROVIDER_UNVALIDATED');
    expect(e.code, 'PROVIDER_UNVALIDATED');
    expect(e.toString(), contains('PROVIDER_UNVALIDATED'));
  });

  test('L0608 EXC.PROXY_BUILD_BUSY', () {
    const e = StudioException('PROXY_BUILD_BUSY');
    expect(e.code, 'PROXY_BUILD_BUSY');
    expect(e.toString(), contains('PROXY_BUILD_BUSY'));
  });

  test('L0608 EXC.PROXY_DERIVATION_MISMATCH', () {
    const e = StudioException('PROXY_DERIVATION_MISMATCH');
    expect(e.code, 'PROXY_DERIVATION_MISMATCH');
    expect(e.toString(), contains('PROXY_DERIVATION_MISMATCH'));
  });

  test('L0608 EXC.PROXY_DOWNGRADE_UNDISCLOSED', () {
    const e = StudioException('PROXY_DOWNGRADE_UNDISCLOSED');
    expect(e.code, 'PROXY_DOWNGRADE_UNDISCLOSED');
    expect(e.toString(), contains('PROXY_DOWNGRADE_UNDISCLOSED'));
  });

  test('L0608 EXC.PROXY_FRAME_HASH_MISMATCH', () {
    const e = StudioException('PROXY_FRAME_HASH_MISMATCH');
    expect(e.code, 'PROXY_FRAME_HASH_MISMATCH');
    expect(e.toString(), contains('PROXY_FRAME_HASH_MISMATCH'));
  });

  test('L0608 EXC.PROXY_FRAME_SEEK_FORBIDDEN', () {
    const e = StudioException('PROXY_FRAME_SEEK_FORBIDDEN');
    expect(e.code, 'PROXY_FRAME_SEEK_FORBIDDEN');
    expect(e.toString(), contains('PROXY_FRAME_SEEK_FORBIDDEN'));
  });

  test('L0608 EXC.PROXY_REPAIR_CONFIRMATION_REQUIRED', () {
    const e = StudioException('PROXY_REPAIR_CONFIRMATION_REQUIRED');
    expect(e.code, 'PROXY_REPAIR_CONFIRMATION_REQUIRED');
    expect(e.toString(), contains('PROXY_REPAIR_CONFIRMATION_REQUIRED'));
  });

  test('L0608 EXC.PROXY_REPAIR_PROTECTED_ROLE', () {
    const e = StudioException('PROXY_REPAIR_PROTECTED_ROLE');
    expect(e.code, 'PROXY_REPAIR_PROTECTED_ROLE');
    expect(e.toString(), contains('PROXY_REPAIR_PROTECTED_ROLE'));
  });

  test('L0608 EXC.PROXY_REPAIR_SHARED_OBJECT', () {
    const e = StudioException('PROXY_REPAIR_SHARED_OBJECT');
    expect(e.code, 'PROXY_REPAIR_SHARED_OBJECT');
    expect(e.toString(), contains('PROXY_REPAIR_SHARED_OBJECT'));
  });

  test('L0608 EXC.PROXY_REPAIR_STORAGE_OWNER_UNVERIFIED', () {
    const e = StudioException('PROXY_REPAIR_STORAGE_OWNER_UNVERIFIED');
    expect(e.code, 'PROXY_REPAIR_STORAGE_OWNER_UNVERIFIED');
    expect(e.toString(), contains('PROXY_REPAIR_STORAGE_OWNER_UNVERIFIED'));
  });

  test('L0608 EXC.PROXY_REPAIR_STORAGE_SHARED', () {
    const e = StudioException('PROXY_REPAIR_STORAGE_SHARED');
    expect(e.code, 'PROXY_REPAIR_STORAGE_SHARED');
    expect(e.toString(), contains('PROXY_REPAIR_STORAGE_SHARED'));
  });

  test('L0608 EXC.PROXY_REPAIR_UNSAFE_TARGET', () {
    const e = StudioException('PROXY_REPAIR_UNSAFE_TARGET');
    expect(e.code, 'PROXY_REPAIR_UNSAFE_TARGET');
    expect(e.toString(), contains('PROXY_REPAIR_UNSAFE_TARGET'));
  });

  test('L0608 EXC.PROXY_REPLACES_EFFECT_SEMANTICS', () {
    const e = StudioException('PROXY_REPLACES_EFFECT_SEMANTICS');
    expect(e.code, 'PROXY_REPLACES_EFFECT_SEMANTICS');
    expect(e.toString(), contains('PROXY_REPLACES_EFFECT_SEMANTICS'));
  });

  test('L0608 EXC.PTS_NOT_RETAINED', () {
    const e = StudioException('PTS_NOT_RETAINED');
    expect(e.code, 'PTS_NOT_RETAINED');
    expect(e.toString(), contains('PTS_NOT_RETAINED'));
  });

  test('L0608 EXC.QUALIFICATION_EXPIRED', () {
    const e = StudioException('QUALIFICATION_EXPIRED');
    expect(e.code, 'QUALIFICATION_EXPIRED');
    expect(e.toString(), contains('QUALIFICATION_EXPIRED'));
  });

  test('L0608 EXC.QUEUE_BOUND_EXCEEDED', () {
    const e = StudioException('QUEUE_BOUND_EXCEEDED');
    expect(e.code, 'QUEUE_BOUND_EXCEEDED');
    expect(e.toString(), contains('QUEUE_BOUND_EXCEEDED'));
  });

  test('L0608 EXC.RANGE_NOT_PRESERVED', () {
    const e = StudioException('RANGE_NOT_PRESERVED');
    expect(e.code, 'RANGE_NOT_PRESERVED');
    expect(e.toString(), contains('RANGE_NOT_PRESERVED'));
  });

  test('L0608 EXC.RASTER_ANIMATION_NOT_IMPLEMENTED', () {
    const e = StudioException('RASTER_ANIMATION_NOT_IMPLEMENTED');
    expect(e.code, 'RASTER_ANIMATION_NOT_IMPLEMENTED');
    expect(e.toString(), contains('RASTER_ANIMATION_NOT_IMPLEMENTED'));
  });

  test('L0608 EXC.RECOVERY_OWNER_MISMATCH', () {
    const e = StudioException('RECOVERY_OWNER_MISMATCH');
    expect(e.code, 'RECOVERY_OWNER_MISMATCH');
    expect(e.toString(), contains('RECOVERY_OWNER_MISMATCH'));
  });

  test('L0608 EXC.REDACTION_UNPROVEN', () {
    const e = StudioException('REDACTION_UNPROVEN');
    expect(e.code, 'REDACTION_UNPROVEN');
    expect(e.toString(), contains('REDACTION_UNPROVEN'));
  });

  test('L0608 EXC.REFERENCE_SLOT_CONFLICT', () {
    const e = StudioException('REFERENCE_SLOT_CONFLICT');
    expect(e.code, 'REFERENCE_SLOT_CONFLICT');
    expect(e.toString(), contains('REFERENCE_SLOT_CONFLICT'));
  });

  test('L0608 EXC.REF_NOT_FOUND', () {
    const e = StudioException('REF_NOT_FOUND');
    expect(e.code, 'REF_NOT_FOUND');
    expect(e.toString(), contains('REF_NOT_FOUND'));
  });

  test('L0608 EXC.RELINK_DIFFERENCES_UNREVIEWED', () {
    const e = StudioException('RELINK_DIFFERENCES_UNREVIEWED');
    expect(e.code, 'RELINK_DIFFERENCES_UNREVIEWED');
    expect(e.toString(), contains('RELINK_DIFFERENCES_UNREVIEWED'));
  });

  test('L0608 EXC.RELINK_VERSION_UNCONFIRMED', () {
    const e = StudioException('RELINK_VERSION_UNCONFIRMED');
    expect(e.code, 'RELINK_VERSION_UNCONFIRMED');
    expect(e.toString(), contains('RELINK_VERSION_UNCONFIRMED'));
  });

  test('L0608 EXC.RENAME_NOT_PORTABLE', () {
    const e = StudioException('RENAME_NOT_PORTABLE');
    expect(e.code, 'RENAME_NOT_PORTABLE');
    expect(e.toString(), contains('RENAME_NOT_PORTABLE'));
  });

  test('L0608 EXC.RENAME_SQLITE_NOT_ONE_ATOMIC', () {
    const e = StudioException('RENAME_SQLITE_NOT_ONE_ATOMIC');
    expect(e.code, 'RENAME_SQLITE_NOT_ONE_ATOMIC');
    expect(e.toString(), contains('RENAME_SQLITE_NOT_ONE_ATOMIC'));
  });

  test('L0608 EXC.RENDER_FRAME_LIMIT', () {
    const e = StudioException('RENDER_FRAME_LIMIT');
    expect(e.code, 'RENDER_FRAME_LIMIT');
    expect(e.toString(), contains('RENDER_FRAME_LIMIT'));
  });

  test('L0608 EXC.RENDER_RECIPE_MISMATCH', () {
    const e = StudioException('RENDER_RECIPE_MISMATCH');
    expect(e.code, 'RENDER_RECIPE_MISMATCH');
    expect(e.toString(), contains('RENDER_RECIPE_MISMATCH'));
  });

  test('L0608 EXC.RENDER_RECIPE_REQUIRED', () {
    const e = StudioException('RENDER_RECIPE_REQUIRED');
    expect(e.code, 'RENDER_RECIPE_REQUIRED');
    expect(e.toString(), contains('RENDER_RECIPE_REQUIRED'));
  });

  test('L0608 EXC.RESEARCH_CONSENT_REQUIRED', () {
    const e = StudioException('RESEARCH_CONSENT_REQUIRED');
    expect(e.code, 'RESEARCH_CONSENT_REQUIRED');
    expect(e.toString(), contains('RESEARCH_CONSENT_REQUIRED'));
  });

  test('L0608 EXC.RESOURCE_BYTES_MISSING', () {
    const e = StudioException('RESOURCE_BYTES_MISSING');
    expect(e.code, 'RESOURCE_BYTES_MISSING');
    expect(e.toString(), contains('RESOURCE_BYTES_MISSING'));
  });

  test('L0608 EXC.RESOURCE_COLLECTION_CONFIRMATION_REQUIRED', () {
    const e = StudioException('RESOURCE_COLLECTION_CONFIRMATION_REQUIRED');
    expect(e.code, 'RESOURCE_COLLECTION_CONFIRMATION_REQUIRED');
    expect(e.toString(), contains('RESOURCE_COLLECTION_CONFIRMATION_REQUIRED'));
  });

  test('L0608 EXC.RESOURCE_COLLECTION_REVIEW_STALE', () {
    const e = StudioException('RESOURCE_COLLECTION_REVIEW_STALE');
    expect(e.code, 'RESOURCE_COLLECTION_REVIEW_STALE');
    expect(e.toString(), contains('RESOURCE_COLLECTION_REVIEW_STALE'));
  });

  test('L0608 EXC.RETENTION_CONFIRMATION_REQUIRED', () {
    const e = StudioException('RETENTION_CONFIRMATION_REQUIRED');
    expect(e.code, 'RETENTION_CONFIRMATION_REQUIRED');
    expect(e.toString(), contains('RETENTION_CONFIRMATION_REQUIRED'));
  });

  test('L0608 EXC.RETENTION_POLICY_INVALID', () {
    const e = StudioException('RETENTION_POLICY_INVALID');
    expect(e.code, 'RETENTION_POLICY_INVALID');
    expect(e.toString(), contains('RETENTION_POLICY_INVALID'));
  });

  test('L0608 EXC.RETENTION_REVIEW_STALE', () {
    const e = StudioException('RETENTION_REVIEW_STALE');
    expect(e.code, 'RETENTION_REVIEW_STALE');
    expect(e.toString(), contains('RETENTION_REVIEW_STALE'));
  });

  test('L0608 EXC.RETIMER_NOT_INVENTED', () {
    const e = StudioException('RETIMER_NOT_INVENTED');
    expect(e.code, 'RETIMER_NOT_INVENTED');
    expect(e.toString(), contains('RETIMER_NOT_INVENTED'));
  });

  test('L0608 EXC.RIGHTS_FORBIDDEN', () {
    const e = StudioException('RIGHTS_FORBIDDEN');
    expect(e.code, 'RIGHTS_FORBIDDEN');
    expect(e.toString(), contains('RIGHTS_FORBIDDEN'));
  });

  test('L0608 EXC.RIGHTS_REQUIRED', () {
    const e = StudioException('RIGHTS_REQUIRED');
    expect(e.code, 'RIGHTS_REQUIRED');
    expect(e.toString(), contains('RIGHTS_REQUIRED'));
  });

  test('L0608 EXC.RIGHTS_REVOKED', () {
    const e = StudioException('RIGHTS_REVOKED');
    expect(e.code, 'RIGHTS_REVOKED');
    expect(e.toString(), contains('RIGHTS_REVOKED'));
  });

  test('L0608 EXC.RIPPLE_RANGE_AND_SELECTION', () {
    const e = StudioException('RIPPLE_RANGE_AND_SELECTION');
    expect(e.code, 'RIPPLE_RANGE_AND_SELECTION');
    expect(e.toString(), contains('RIPPLE_RANGE_AND_SELECTION'));
  });

  test('L0608 EXC.RIPPLE_RANGE_NOT_CONTIGUOUS', () {
    const e = StudioException('RIPPLE_RANGE_NOT_CONTIGUOUS');
    expect(e.code, 'RIPPLE_RANGE_NOT_CONTIGUOUS');
    expect(e.toString(), contains('RIPPLE_RANGE_NOT_CONTIGUOUS'));
  });

  test('L0608 EXC.RIPPLE_TRACKS_REQUIRE_INSERT', () {
    const e = StudioException('RIPPLE_TRACKS_REQUIRE_INSERT');
    expect(e.code, 'RIPPLE_TRACKS_REQUIRE_INSERT');
    expect(e.toString(), contains('RIPPLE_TRACKS_REQUIRE_INSERT'));
  });

  test('L0608 EXC.ROLE_SCOPE_MISMATCH', () {
    const e = StudioException('ROLE_SCOPE_MISMATCH');
    expect(e.code, 'ROLE_SCOPE_MISMATCH');
    expect(e.toString(), contains('ROLE_SCOPE_MISMATCH'));
  });

  test('L0608 EXC.SCHEMA_INVALID', () {
    const e = StudioException('SCHEMA_INVALID');
    expect(e.code, 'SCHEMA_INVALID');
    expect(e.toString(), contains('SCHEMA_INVALID'));
  });

  test('L0608 EXC.SCHEMA_NOT_OS_QUALIFIED', () {
    const e = StudioException('SCHEMA_NOT_OS_QUALIFIED');
    expect(e.code, 'SCHEMA_NOT_OS_QUALIFIED');
    expect(e.toString(), contains('SCHEMA_NOT_OS_QUALIFIED'));
  });

  test('L0608 EXC.SELECTION_ITEM_UNSUPPORTED', () {
    const e = StudioException('SELECTION_ITEM_UNSUPPORTED');
    expect(e.code, 'SELECTION_ITEM_UNSUPPORTED');
    expect(e.toString(), contains('SELECTION_ITEM_UNSUPPORTED'));
  });

  test('L0608 EXC.SEPARATE_IMAGE_EFFECT_SYSTEM', () {
    const e = StudioException('SEPARATE_IMAGE_EFFECT_SYSTEM');
    expect(e.code, 'SEPARATE_IMAGE_EFFECT_SYSTEM');
    expect(e.toString(), contains('SEPARATE_IMAGE_EFFECT_SYSTEM'));
  });

  test('L0608 EXC.SESSION_NOT_FOUND', () {
    const e = StudioException('SESSION_NOT_FOUND');
    expect(e.code, 'SESSION_NOT_FOUND');
    expect(e.toString(), contains('SESSION_NOT_FOUND'));
  });

  test('L0608 EXC.SHARED_EFFECT_PATH_REQUIRED', () {
    const e = StudioException('SHARED_EFFECT_PATH_REQUIRED');
    expect(e.code, 'SHARED_EFFECT_PATH_REQUIRED');
    expect(e.toString(), contains('SHARED_EFFECT_PATH_REQUIRED'));
  });

  test('L0608 EXC.SHARED_LIBRARY_NAMESPACE_UNAUTHORIZED', () {
    const e = StudioException('SHARED_LIBRARY_NAMESPACE_UNAUTHORIZED');
    expect(e.code, 'SHARED_LIBRARY_NAMESPACE_UNAUTHORIZED');
    expect(e.toString(), contains('SHARED_LIBRARY_NAMESPACE_UNAUTHORIZED'));
  });

  test('L0608 EXC.SHARED_LIBRARY_PROTOCOL_REQUIRED', () {
    const e = StudioException('SHARED_LIBRARY_PROTOCOL_REQUIRED');
    expect(e.code, 'SHARED_LIBRARY_PROTOCOL_REQUIRED');
    expect(e.toString(), contains('SHARED_LIBRARY_PROTOCOL_REQUIRED'));
  });

  test('L0608 EXC.SIBLING_JOB_CANCEL_KIND_UNKNOWN', () {
    const e = StudioException('SIBLING_JOB_CANCEL_KIND_UNKNOWN');
    expect(e.code, 'SIBLING_JOB_CANCEL_KIND_UNKNOWN');
    expect(e.toString(), contains('SIBLING_JOB_CANCEL_KIND_UNKNOWN'));
  });

  test('L0608 EXC.SIGNATURE_INVALID', () {
    const e = StudioException('SIGNATURE_INVALID');
    expect(e.code, 'SIGNATURE_INVALID');
    expect(e.toString(), contains('SIGNATURE_INVALID'));
  });

  test('L0608 EXC.SILENT_CLOUD_FORBIDDEN', () {
    const e = StudioException('SILENT_CLOUD_FORBIDDEN');
    expect(e.code, 'SILENT_CLOUD_FORBIDDEN');
    expect(e.toString(), contains('SILENT_CLOUD_FORBIDDEN'));
  });

  test('L0608 EXC.SMART_RENDER_NOT_DEFAULT', () {
    const e = StudioException('SMART_RENDER_NOT_DEFAULT');
    expect(e.code, 'SMART_RENDER_NOT_DEFAULT');
    expect(e.toString(), contains('SMART_RENDER_NOT_DEFAULT'));
  });

  test('L0608 EXC.SNAPSHOT_PRIVACY_BARRIER', () {
    const e = StudioException('SNAPSHOT_PRIVACY_BARRIER');
    expect(e.code, 'SNAPSHOT_PRIVACY_BARRIER');
    expect(e.toString(), contains('SNAPSHOT_PRIVACY_BARRIER'));
  });

  test('L0608 EXC.SNAP_POINT_LIMIT', () {
    const e = StudioException('SNAP_POINT_LIMIT');
    expect(e.code, 'SNAP_POINT_LIMIT');
    expect(e.toString(), contains('SNAP_POINT_LIMIT'));
  });

  test('L0608 EXC.SOURCE_DELETED', () {
    const e = StudioException('SOURCE_DELETED');
    expect(e.code, 'SOURCE_DELETED');
    expect(e.toString(), contains('SOURCE_DELETED'));
  });

  test('L0608 EXC.SOURCE_FRAME_OUT_OF_RANGE', () {
    const e = StudioException('SOURCE_FRAME_OUT_OF_RANGE');
    expect(e.code, 'SOURCE_FRAME_OUT_OF_RANGE');
    expect(e.toString(), contains('SOURCE_FRAME_OUT_OF_RANGE'));
  });

  test('L0608 EXC.SOURCE_HASH_MISMATCH', () {
    const e = StudioException('SOURCE_HASH_MISMATCH');
    expect(e.code, 'SOURCE_HASH_MISMATCH');
    expect(e.toString(), contains('SOURCE_HASH_MISMATCH'));
  });

  test('L0608 EXC.SOURCE_NOT_RETAINED', () {
    const e = StudioException('SOURCE_NOT_RETAINED');
    expect(e.code, 'SOURCE_NOT_RETAINED');
    expect(e.toString(), contains('SOURCE_NOT_RETAINED'));
  });

  test('L0608 EXC.SOURCE_OUT_OF_RANGE', () {
    const e = StudioException('SOURCE_OUT_OF_RANGE');
    expect(e.code, 'SOURCE_OUT_OF_RANGE');
    expect(e.toString(), contains('SOURCE_OUT_OF_RANGE'));
  });

  test('L0608 EXC.SOURCE_SELECTION_RULE_MISMATCH', () {
    const e = StudioException('SOURCE_SELECTION_RULE_MISMATCH');
    expect(e.code, 'SOURCE_SELECTION_RULE_MISMATCH');
    expect(e.toString(), contains('SOURCE_SELECTION_RULE_MISMATCH'));
  });

  test('L0608 EXC.SOURCE_STREAM_CHANGED', () {
    const e = StudioException('SOURCE_STREAM_CHANGED');
    expect(e.code, 'SOURCE_STREAM_CHANGED');
    expect(e.toString(), contains('SOURCE_STREAM_CHANGED'));
  });

  test('L0608 EXC.SOURCE_STREAM_MISMATCH', () {
    const e = StudioException('SOURCE_STREAM_MISMATCH');
    expect(e.code, 'SOURCE_STREAM_MISMATCH');
    expect(e.toString(), contains('SOURCE_STREAM_MISMATCH'));
  });

  test('L0608 EXC.SOURCE_VERSION_MISSING', () {
    const e = StudioException('SOURCE_VERSION_MISSING');
    expect(e.code, 'SOURCE_VERSION_MISSING');
    expect(e.toString(), contains('SOURCE_VERSION_MISSING'));
  });

  test('L0608 EXC.STAGING_CONFIRMATION_REQUIRED', () {
    const e = StudioException('STAGING_CONFIRMATION_REQUIRED');
    expect(e.code, 'STAGING_CONFIRMATION_REQUIRED');
    expect(e.toString(), contains('STAGING_CONFIRMATION_REQUIRED'));
  });

  test('L0608 EXC.STALE_PRIVACY_EPOCH', () {
    const e = StudioException('STALE_PRIVACY_EPOCH');
    expect(e.code, 'STALE_PRIVACY_EPOCH');
    expect(e.toString(), contains('STALE_PRIVACY_EPOCH'));
  });

  test('L0608 EXC.STATE_RELEASED', () {
    const e = StudioException('STATE_RELEASED');
    expect(e.code, 'STATE_RELEASED');
    expect(e.toString(), contains('STATE_RELEASED'));
  });

  test('L0608 EXC.STATIC_SOURCE_DOMAIN_INVALID', () {
    const e = StudioException('STATIC_SOURCE_DOMAIN_INVALID');
    expect(e.code, 'STATIC_SOURCE_DOMAIN_INVALID');
    expect(e.toString(), contains('STATIC_SOURCE_DOMAIN_INVALID'));
  });

  test('L0608 EXC.STEM_CAPABILITY_UNAVAILABLE', () {
    const e = StudioException('STEM_CAPABILITY_UNAVAILABLE');
    expect(e.code, 'STEM_CAPABILITY_UNAVAILABLE');
    expect(e.toString(), contains('STEM_CAPABILITY_UNAVAILABLE'));
  });

  test('L0608 EXC.STILL_IMAGE_KIND_REQUIRED', () {
    const e = StudioException('STILL_IMAGE_KIND_REQUIRED');
    expect(e.code, 'STILL_IMAGE_KIND_REQUIRED');
    expect(e.toString(), contains('STILL_IMAGE_KIND_REQUIRED'));
  });

  test('L0608 EXC.STORE_INTEGRITY', () {
    const e = StudioException('STORE_INTEGRITY');
    expect(e.code, 'STORE_INTEGRITY');
    expect(e.toString(), contains('STORE_INTEGRITY'));
  });

  test('L0608 EXC.STORE_VERSION_UNSUPPORTED', () {
    const e = StudioException('STORE_VERSION_UNSUPPORTED');
    expect(e.code, 'STORE_VERSION_UNSUPPORTED');
    expect(e.toString(), contains('STORE_VERSION_UNSUPPORTED'));
  });

  test('L0608 EXC.STRATEGY_PREREQUISITE_MISSING', () {
    const e = StudioException('STRATEGY_PREREQUISITE_MISSING');
    expect(e.code, 'STRATEGY_PREREQUISITE_MISSING');
    expect(e.toString(), contains('STRATEGY_PREREQUISITE_MISSING'));
  });

  test('L0608 EXC.STREAM_COPY_DISABLED', () {
    const e = StudioException('STREAM_COPY_DISABLED');
    expect(e.code, 'STREAM_COPY_DISABLED');
    expect(e.toString(), contains('STREAM_COPY_DISABLED'));
  });

  test('L0608 EXC.SUBTITLE_RESOURCE_LIMIT', () {
    const e = StudioException('SUBTITLE_RESOURCE_LIMIT');
    expect(e.code, 'SUBTITLE_RESOURCE_LIMIT');
    expect(e.toString(), contains('SUBTITLE_RESOURCE_LIMIT'));
  });

  test('L0608 EXC.SUBTITLE_TIME_QUANTIZATION', () {
    const e = StudioException('SUBTITLE_TIME_QUANTIZATION');
    expect(e.code, 'SUBTITLE_TIME_QUANTIZATION');
    expect(e.toString(), contains('SUBTITLE_TIME_QUANTIZATION'));
  });

  test('L0608 EXC.SYNC_CONFIRMATION_REQUIRED', () {
    const e = StudioException('SYNC_CONFIRMATION_REQUIRED');
    expect(e.code, 'SYNC_CONFIRMATION_REQUIRED');
    expect(e.toString(), contains('SYNC_CONFIRMATION_REQUIRED'));
  });

  test('L0608 EXC.SYNC_LOCKED', () {
    const e = StudioException('SYNC_LOCKED');
    expect(e.code, 'SYNC_LOCKED');
    expect(e.toString(), contains('SYNC_LOCKED'));
  });

  test('L0608 EXC.SYSTEM_FONT_DEFAULT_FORBIDDEN', () {
    const e = StudioException('SYSTEM_FONT_DEFAULT_FORBIDDEN');
    expect(e.code, 'SYSTEM_FONT_DEFAULT_FORBIDDEN');
    expect(e.toString(), contains('SYSTEM_FONT_DEFAULT_FORBIDDEN'));
  });

  test('L0608 EXC.TARGET_NOT_RELEASED', () {
    const e = StudioException('TARGET_NOT_RELEASED');
    expect(e.code, 'TARGET_NOT_RELEASED');
    expect(e.toString(), contains('TARGET_NOT_RELEASED'));
  });

  test('L0608 EXC.TASK_ATTEMPT_TIMEOUT', () {
    const e = StudioException('TASK_ATTEMPT_TIMEOUT');
    expect(e.code, 'TASK_ATTEMPT_TIMEOUT');
    expect(e.toString(), contains('TASK_ATTEMPT_TIMEOUT'));
  });

  test('L0608 EXC.TENANT_DENIED', () {
    const e = StudioException('TENANT_DENIED');
    expect(e.code, 'TENANT_DENIED');
    expect(e.toString(), contains('TENANT_DENIED'));
  });

  test('L0608 EXC.TEST_CHANNEL_ONLY', () {
    const e = StudioException('TEST_CHANNEL_ONLY');
    expect(e.code, 'TEST_CHANNEL_ONLY');
    expect(e.toString(), contains('TEST_CHANNEL_ONLY'));
  });

  test('L0608 EXC.TIMELINE_RENDER_BUSY', () {
    const e = StudioException('TIMELINE_RENDER_BUSY');
    expect(e.code, 'TIMELINE_RENDER_BUSY');
    expect(e.toString(), contains('TIMELINE_RENDER_BUSY'));
  });

  test('L0608 EXC.TIMELINE_SCALING_UNSUPPORTED', () {
    const e = StudioException('TIMELINE_SCALING_UNSUPPORTED');
    expect(e.code, 'TIMELINE_SCALING_UNSUPPORTED');
    expect(e.toString(), contains('TIMELINE_SCALING_UNSUPPORTED'));
  });

  test('L0608 EXC.TIMELINE_TIME_OUT_OF_RANGE', () {
    const e = StudioException('TIMELINE_TIME_OUT_OF_RANGE');
    expect(e.code, 'TIMELINE_TIME_OUT_OF_RANGE');
    expect(e.toString(), contains('TIMELINE_TIME_OUT_OF_RANGE'));
  });

  test('L0608 EXC.TIME_ENCODING', () {
    const e = StudioException('TIME_ENCODING');
    expect(e.code, 'TIME_ENCODING');
    expect(e.toString(), contains('TIME_ENCODING'));
  });

  test('L0608 EXC.TIME_MAP_MISMATCH', () {
    const e = StudioException('TIME_MAP_MISMATCH');
    expect(e.code, 'TIME_MAP_MISMATCH');
    expect(e.toString(), contains('TIME_MAP_MISMATCH'));
  });

  test('L0608 EXC.TIME_OVERFLOW', () {
    const e = StudioException('TIME_OVERFLOW');
    expect(e.code, 'TIME_OVERFLOW');
    expect(e.toString(), contains('TIME_OVERFLOW'));
  });

  test('L0608 EXC.TONEMAP_CONFIRMATION_REQUIRED', () {
    const e = StudioException('TONEMAP_CONFIRMATION_REQUIRED');
    expect(e.code, 'TONEMAP_CONFIRMATION_REQUIRED');
    expect(e.toString(), contains('TONEMAP_CONFIRMATION_REQUIRED'));
  });

  test('L0608 EXC.TOOL_NOT_ALLOWED', () {
    const e = StudioException('TOOL_NOT_ALLOWED');
    expect(e.code, 'TOOL_NOT_ALLOWED');
    expect(e.toString(), contains('TOOL_NOT_ALLOWED'));
  });

  test('L0608 EXC.TRACK_LOCKED', () {
    const e = StudioException('TRACK_LOCKED');
    expect(e.code, 'TRACK_LOCKED');
    expect(e.toString(), contains('TRACK_LOCKED'));
  });

  test('L0608 EXC.TRAINING_NOT_EXECUTED', () {
    const e = StudioException('TRAINING_NOT_EXECUTED');
    expect(e.code, 'TRAINING_NOT_EXECUTED');
    expect(e.toString(), contains('TRAINING_NOT_EXECUTED'));
  });

  test('L0608 EXC.TRANSCRIBER_UNAVAILABLE', () {
    const e = StudioException('TRANSCRIBER_UNAVAILABLE');
    expect(e.code, 'TRANSCRIBER_UNAVAILABLE');
    expect(e.toString(), contains('TRANSCRIBER_UNAVAILABLE'));
  });

  test('L0608 EXC.TRANSFORM_ANIMATION_NOT_IMPLEMENTED', () {
    const e = StudioException('TRANSFORM_ANIMATION_NOT_IMPLEMENTED');
    expect(e.code, 'TRANSFORM_ANIMATION_NOT_IMPLEMENTED');
    expect(e.toString(), contains('TRANSFORM_ANIMATION_NOT_IMPLEMENTED'));
  });

  test('L0608 EXC.TRANSFORM_KEYFRAME_LIMIT', () {
    const e = StudioException('TRANSFORM_KEYFRAME_LIMIT');
    expect(e.code, 'TRANSFORM_KEYFRAME_LIMIT');
    expect(e.toString(), contains('TRANSFORM_KEYFRAME_LIMIT'));
  });

  test('L0608 EXC.TRANSITION_COPY_REQUIRES_BOTH', () {
    const e = StudioException('TRANSITION_COPY_REQUIRES_BOTH');
    expect(e.code, 'TRANSITION_COPY_REQUIRES_BOTH');
    expect(e.toString(), contains('TRANSITION_COPY_REQUIRES_BOTH'));
  });

  test('L0608 EXC.TRANSITION_MOVE_REQUIRES_BOTH', () {
    const e = StudioException('TRANSITION_MOVE_REQUIRES_BOTH');
    expect(e.code, 'TRANSITION_MOVE_REQUIRES_BOTH');
    expect(e.toString(), contains('TRANSITION_MOVE_REQUIRES_BOTH'));
  });

  test('L0608 EXC.TRANSITION_NOT_ADJACENT', () {
    const e = StudioException('TRANSITION_NOT_ADJACENT');
    expect(e.code, 'TRANSITION_NOT_ADJACENT');
    expect(e.toString(), contains('TRANSITION_NOT_ADJACENT'));
  });

  test('L0608 EXC.TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL', () {
    const e = StudioException('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL');
    expect(e.code, 'TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL');
    expect(e.toString(), contains('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL'));
  });

  test('L0608 EXC.TRANSITION_WINDOW_CONFLICT', () {
    const e = StudioException('TRANSITION_WINDOW_CONFLICT');
    expect(e.code, 'TRANSITION_WINDOW_CONFLICT');
    expect(e.toString(), contains('TRANSITION_WINDOW_CONFLICT'));
  });

  test('L0608 EXC.UNCLOSED_CHAIN_DOES_NOT_BAN_ALL_OUTPUTS', () {
    const e = StudioException('UNCLOSED_CHAIN_DOES_NOT_BAN_ALL_OUTPUTS');
    expect(e.code, 'UNCLOSED_CHAIN_DOES_NOT_BAN_ALL_OUTPUTS');
    expect(e.toString(), contains('UNCLOSED_CHAIN_DOES_NOT_BAN_ALL_OUTPUTS'));
  });

  test('L0608 EXC.UNDO_CONFLICT', () {
    const e = StudioException('UNDO_CONFLICT');
    expect(e.code, 'UNDO_CONFLICT');
    expect(e.toString(), contains('UNDO_CONFLICT'));
  });

  test('L0608 EXC.UNKNOWN_BYTES_PERCENT_FORBIDDEN', () {
    const e = StudioException('UNKNOWN_BYTES_PERCENT_FORBIDDEN');
    expect(e.code, 'UNKNOWN_BYTES_PERCENT_FORBIDDEN');
    expect(e.toString(), contains('UNKNOWN_BYTES_PERCENT_FORBIDDEN'));
  });

  test('L0608 EXC.UNKNOWN_EXTENSION_FALSE_COMPLETE', () {
    const e = StudioException('UNKNOWN_EXTENSION_FALSE_COMPLETE');
    expect(e.code, 'UNKNOWN_EXTENSION_FALSE_COMPLETE');
    expect(e.toString(), contains('UNKNOWN_EXTENSION_FALSE_COMPLETE'));
  });

  test('L0608 EXC.UNKNOWN_EXTENSION_PIN_KIND_UNKNOWN', () {
    const e = StudioException('UNKNOWN_EXTENSION_PIN_KIND_UNKNOWN');
    expect(e.code, 'UNKNOWN_EXTENSION_PIN_KIND_UNKNOWN');
    expect(e.toString(), contains('UNKNOWN_EXTENSION_PIN_KIND_UNKNOWN'));
  });

  test('L0608 EXC.UNKNOWN_NOT_SUPPORTED', () {
    const e = StudioException('UNKNOWN_NOT_SUPPORTED');
    expect(e.code, 'UNKNOWN_NOT_SUPPORTED');
    expect(e.toString(), contains('UNKNOWN_NOT_SUPPORTED'));
  });

  test('L0608 EXC.UNKNOWN_NOT_ZERO', () {
    const e = StudioException('UNKNOWN_NOT_ZERO');
    expect(e.code, 'UNKNOWN_NOT_ZERO');
    expect(e.toString(), contains('UNKNOWN_NOT_ZERO'));
  });

  test('L0608 EXC.UNKNOWN_NO_BLIND_RETRY', () {
    const e = StudioException('UNKNOWN_NO_BLIND_RETRY');
    expect(e.code, 'UNKNOWN_NO_BLIND_RETRY');
    expect(e.toString(), contains('UNKNOWN_NO_BLIND_RETRY'));
  });

  test('L0608 EXC.UNKNOWN_OUTPUT_BAN_KIND_UNKNOWN', () {
    const e = StudioException('UNKNOWN_OUTPUT_BAN_KIND_UNKNOWN');
    expect(e.code, 'UNKNOWN_OUTPUT_BAN_KIND_UNKNOWN');
    expect(e.toString(), contains('UNKNOWN_OUTPUT_BAN_KIND_UNKNOWN'));
  });

  test('L0608 EXC.UNRESOLVED_EXTENSION_CLOSURE', () {
    const e = StudioException('UNRESOLVED_EXTENSION_CLOSURE');
    expect(e.code, 'UNRESOLVED_EXTENSION_CLOSURE');
    expect(e.toString(), contains('UNRESOLVED_EXTENSION_CLOSURE'));
  });

  test('L0608 EXC.UNSUPPORTED_EDIT_MODE', () {
    const e = StudioException('UNSUPPORTED_EDIT_MODE');
    expect(e.code, 'UNSUPPORTED_EDIT_MODE');
    expect(e.toString(), contains('UNSUPPORTED_EDIT_MODE'));
  });

  test('L0608 EXC.UNVERIFIED_VIDEO_RESTYLE_PROFILE', () {
    const e = StudioException('UNVERIFIED_VIDEO_RESTYLE_PROFILE');
    expect(e.code, 'UNVERIFIED_VIDEO_RESTYLE_PROFILE');
    expect(e.toString(), contains('UNVERIFIED_VIDEO_RESTYLE_PROFILE'));
  });

  test('L0608 EXC.UPLOAD_CONSENT_REQUIRED', () {
    const e = StudioException('UPLOAD_CONSENT_REQUIRED');
    expect(e.code, 'UPLOAD_CONSENT_REQUIRED');
    expect(e.toString(), contains('UPLOAD_CONSENT_REQUIRED'));
  });

  test('L0608 EXC.URL_EXPIRED', () {
    const e = StudioException('URL_EXPIRED');
    expect(e.code, 'URL_EXPIRED');
    expect(e.toString(), contains('URL_EXPIRED'));
  });

  test('L0608 EXC.URL_REUSED', () {
    const e = StudioException('URL_REUSED');
    expect(e.code, 'URL_REUSED');
    expect(e.toString(), contains('URL_REUSED'));
  });

  test('L0608 EXC.V004_GATE_UNMET', () {
    const e = StudioException('V004_GATE_UNMET');
    expect(e.code, 'V004_GATE_UNMET');
    expect(e.toString(), contains('V004_GATE_UNMET'));
  });

  test('L0608 EXC.V005_GATE_UNMET', () {
    const e = StudioException('V005_GATE_UNMET');
    expect(e.code, 'V005_GATE_UNMET');
    expect(e.toString(), contains('V005_GATE_UNMET'));
  });

  test('L0608 EXC.V006_GATE_UNMET', () {
    const e = StudioException('V006_GATE_UNMET');
    expect(e.code, 'V006_GATE_UNMET');
    expect(e.toString(), contains('V006_GATE_UNMET'));
  });

  test('L0608 EXC.V008_GATE_UNMET', () {
    const e = StudioException('V008_GATE_UNMET');
    expect(e.code, 'V008_GATE_UNMET');
    expect(e.toString(), contains('V008_GATE_UNMET'));
  });

  test('L0608 EXC.V010_GATE_UNMET', () {
    const e = StudioException('V010_GATE_UNMET');
    expect(e.code, 'V010_GATE_UNMET');
    expect(e.toString(), contains('V010_GATE_UNMET'));
  });

  test('L0608 EXC.V011_GATE_UNMET', () {
    const e = StudioException('V011_GATE_UNMET');
    expect(e.code, 'V011_GATE_UNMET');
    expect(e.toString(), contains('V011_GATE_UNMET'));
  });

  test('L0608 EXC.V012_GATE_UNMET', () {
    const e = StudioException('V012_GATE_UNMET');
    expect(e.code, 'V012_GATE_UNMET');
    expect(e.toString(), contains('V012_GATE_UNMET'));
  });

  test('L0608 EXC.V013_GATE_UNMET', () {
    const e = StudioException('V013_GATE_UNMET');
    expect(e.code, 'V013_GATE_UNMET');
    expect(e.toString(), contains('V013_GATE_UNMET'));
  });

  test('L0608 EXC.V014_GATE_UNMET', () {
    const e = StudioException('V014_GATE_UNMET');
    expect(e.code, 'V014_GATE_UNMET');
    expect(e.toString(), contains('V014_GATE_UNMET'));
  });

  test('L0608 EXC.V015_GATE_UNMET', () {
    const e = StudioException('V015_GATE_UNMET');
    expect(e.code, 'V015_GATE_UNMET');
    expect(e.toString(), contains('V015_GATE_UNMET'));
  });

  test('L0608 EXC.V016_GATE_UNMET', () {
    const e = StudioException('V016_GATE_UNMET');
    expect(e.code, 'V016_GATE_UNMET');
    expect(e.toString(), contains('V016_GATE_UNMET'));
  });

  test('L0608 EXC.V018_GATE_UNMET', () {
    const e = StudioException('V018_GATE_UNMET');
    expect(e.code, 'V018_GATE_UNMET');
    expect(e.toString(), contains('V018_GATE_UNMET'));
  });

  test('L0608 EXC.V025_GATE_UNMET', () {
    const e = StudioException('V025_GATE_UNMET');
    expect(e.code, 'V025_GATE_UNMET');
    expect(e.toString(), contains('V025_GATE_UNMET'));
  });

  test('L0608 EXC.VARIANT_CAPABILITIES_NOT_INTERCHANGEABLE', () {
    const e = StudioException('VARIANT_CAPABILITIES_NOT_INTERCHANGEABLE');
    expect(e.code, 'VARIANT_CAPABILITIES_NOT_INTERCHANGEABLE');
    expect(e.toString(), contains('VARIANT_CAPABILITIES_NOT_INTERCHANGEABLE'));
  });

  test('L0608 EXC.VARIANT_CAPABILITY_KIND_UNKNOWN', () {
    const e = StudioException('VARIANT_CAPABILITY_KIND_UNKNOWN');
    expect(e.code, 'VARIANT_CAPABILITY_KIND_UNKNOWN');
    expect(e.toString(), contains('VARIANT_CAPABILITY_KIND_UNKNOWN'));
  });

  test('L0608 EXC.VARISPEED_POLICY_REQUIRED', () {
    const e = StudioException('VARISPEED_POLICY_REQUIRED');
    expect(e.code, 'VARISPEED_POLICY_REQUIRED');
    expect(e.toString(), contains('VARISPEED_POLICY_REQUIRED'));
  });

  test('L0608 EXC.VIDEO_AVAILABLE_RANGE_ON_STILL', () {
    const e = StudioException('VIDEO_AVAILABLE_RANGE_ON_STILL');
    expect(e.code, 'VIDEO_AVAILABLE_RANGE_ON_STILL');
    expect(e.toString(), contains('VIDEO_AVAILABLE_RANGE_ON_STILL'));
  });

  test('L0608 EXC.VIDEO_GATE_INDEPENDENT', () {
    const e = StudioException('VIDEO_GATE_INDEPENDENT');
    expect(e.code, 'VIDEO_GATE_INDEPENDENT');
    expect(e.toString(), contains('VIDEO_GATE_INDEPENDENT'));
  });

  test('L0608 EXC.VRAM_NOT_OFFSET_BY_RAM', () {
    const e = StudioException('VRAM_NOT_OFFSET_BY_RAM');
    expect(e.code, 'VRAM_NOT_OFFSET_BY_RAM');
    expect(e.toString(), contains('VRAM_NOT_OFFSET_BY_RAM'));
  });

  test('L0608 EXC.WATERMARK_WARNING_REQUIRED', () {
    const e = StudioException('WATERMARK_WARNING_REQUIRED');
    expect(e.code, 'WATERMARK_WARNING_REQUIRED');
    expect(e.toString(), contains('WATERMARK_WARNING_REQUIRED'));
  });

  test('L0608 EXC.WEB_PUBLICATION_KIND_UNKNOWN', () {
    const e = StudioException('WEB_PUBLICATION_KIND_UNKNOWN');
    expect(e.code, 'WEB_PUBLICATION_KIND_UNKNOWN');
    expect(e.toString(), contains('WEB_PUBLICATION_KIND_UNKNOWN'));
  });

  test('L0608 EXC.WEIGHT_LICENSE_IS_NOT_API_SUBSCRIPTION', () {
    const e = StudioException('WEIGHT_LICENSE_IS_NOT_API_SUBSCRIPTION');
    expect(e.code, 'WEIGHT_LICENSE_IS_NOT_API_SUBSCRIPTION');
    expect(e.toString(), contains('WEIGHT_LICENSE_IS_NOT_API_SUBSCRIPTION'));
  });

  test('L0608 EXC.WEIGHT_LICENSE_SCOPE_KIND_UNKNOWN', () {
    const e = StudioException('WEIGHT_LICENSE_SCOPE_KIND_UNKNOWN');
    expect(e.code, 'WEIGHT_LICENSE_SCOPE_KIND_UNKNOWN');
    expect(e.toString(), contains('WEIGHT_LICENSE_SCOPE_KIND_UNKNOWN'));
  });

  test('L0608 EXC.WRITER_FENCED', () {
    const e = StudioException('WRITER_FENCED');
    expect(e.code, 'WRITER_FENCED');
    expect(e.toString(), contains('WRITER_FENCED'));
  });

  test('L0608 EXC.WRITER_FENCE_CONFLICT', () {
    const e = StudioException('WRITER_FENCE_CONFLICT');
    expect(e.code, 'WRITER_FENCE_CONFLICT');
    expect(e.toString(), contains('WRITER_FENCE_CONFLICT'));
  });

}
