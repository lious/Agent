import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0607 — remaining EXC refuse fixtures (distinct failure modes).
void main() {
  test('L0607 EXC.ALPHA_POLICY_REQUIRED', () {
    const e = StudioException('ALPHA_POLICY_REQUIRED');
    expect(e.code, 'ALPHA_POLICY_REQUIRED');
    expect(e.toString(), contains('ALPHA_POLICY_REQUIRED'));
  });

  test('L0607 EXC.ALREADY_COMMITTED', () {
    const e = StudioException('ALREADY_COMMITTED');
    expect(e.code, 'ALREADY_COMMITTED');
    expect(e.toString(), contains('ALREADY_COMMITTED'));
  });

  test('L0607 EXC.ARCHIVE_DIRECTORY_MISMATCH', () {
    const e = StudioException('ARCHIVE_DIRECTORY_MISMATCH');
    expect(e.code, 'ARCHIVE_DIRECTORY_MISMATCH');
    expect(e.toString(), contains('ARCHIVE_DIRECTORY_MISMATCH'));
  });

  test('L0607 EXC.ARCHIVE_SIZE_MISMATCH', () {
    const e = StudioException('ARCHIVE_SIZE_MISMATCH');
    expect(e.code, 'ARCHIVE_SIZE_MISMATCH');
    expect(e.toString(), contains('ARCHIVE_SIZE_MISMATCH'));
  });

  test('L0607 EXC.ARCHIVE_UNSAFE_ENTRY', () {
    const e = StudioException('ARCHIVE_UNSAFE_ENTRY');
    expect(e.code, 'ARCHIVE_UNSAFE_ENTRY');
    expect(e.toString(), contains('ARCHIVE_UNSAFE_ENTRY'));
  });

  test('L0607 EXC.ASSET_FINGERPRINT_MISMATCH', () {
    const e = StudioException('ASSET_FINGERPRINT_MISMATCH');
    expect(e.code, 'ASSET_FINGERPRINT_MISMATCH');
    expect(e.toString(), contains('ASSET_FINGERPRINT_MISMATCH'));
  });

  test('L0607 EXC.ASSET_NOT_FOUND', () {
    const e = StudioException('ASSET_NOT_FOUND');
    expect(e.code, 'ASSET_NOT_FOUND');
    expect(e.toString(), contains('ASSET_NOT_FOUND'));
  });

  test('L0607 EXC.ATOMIC_STORAGE_PLATFORM_UNVALIDATED', () {
    const e = StudioException('ATOMIC_STORAGE_PLATFORM_UNVALIDATED');
    expect(e.code, 'ATOMIC_STORAGE_PLATFORM_UNVALIDATED');
    expect(e.toString(), contains('ATOMIC_STORAGE_PLATFORM_UNVALIDATED'));
  });

  test('L0607 EXC.AUDIO_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('AUDIO_ADAPTER_UNAVAILABLE');
    expect(e.code, 'AUDIO_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('AUDIO_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.AUDIO_EXPORT_DURATION_LIMIT', () {
    const e = StudioException('AUDIO_EXPORT_DURATION_LIMIT');
    expect(e.code, 'AUDIO_EXPORT_DURATION_LIMIT');
    expect(e.toString(), contains('AUDIO_EXPORT_DURATION_LIMIT'));
  });

  test('L0607 EXC.AUDIO_EXPORT_VERIFICATION_FAILED', () {
    const e = StudioException('AUDIO_EXPORT_VERIFICATION_FAILED');
    expect(e.code, 'AUDIO_EXPORT_VERIFICATION_FAILED');
    expect(e.toString(), contains('AUDIO_EXPORT_VERIFICATION_FAILED'));
  });

  test('L0607 EXC.AUDIO_EXTRACTION_TIME_MAP_UNSUPPORTED', () {
    const e = StudioException('AUDIO_EXTRACTION_TIME_MAP_UNSUPPORTED');
    expect(e.code, 'AUDIO_EXTRACTION_TIME_MAP_UNSUPPORTED');
    expect(e.toString(), contains('AUDIO_EXTRACTION_TIME_MAP_UNSUPPORTED'));
  });

  test('L0607 EXC.AUDIO_IMPORT_REQUIRES_VIDEO_ONLY_ACK', () {
    const e = StudioException('AUDIO_IMPORT_REQUIRES_VIDEO_ONLY_ACK');
    expect(e.code, 'AUDIO_IMPORT_REQUIRES_VIDEO_ONLY_ACK');
    expect(e.toString(), contains('AUDIO_IMPORT_REQUIRES_VIDEO_ONLY_ACK'));
  });

  test('L0607 EXC.AUDIO_SEGMENT_LIMIT', () {
    const e = StudioException('AUDIO_SEGMENT_LIMIT');
    expect(e.code, 'AUDIO_SEGMENT_LIMIT');
    expect(e.toString(), contains('AUDIO_SEGMENT_LIMIT'));
  });

  test('L0607 EXC.AUDIO_SEGMENT_RANGE', () {
    const e = StudioException('AUDIO_SEGMENT_RANGE');
    expect(e.code, 'AUDIO_SEGMENT_RANGE');
    expect(e.toString(), contains('AUDIO_SEGMENT_RANGE'));
  });

  test('L0607 EXC.AUDIO_SINK_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('AUDIO_SINK_ADAPTER_UNAVAILABLE');
    expect(e.code, 'AUDIO_SINK_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('AUDIO_SINK_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.AUDIO_STREAM_REQUIRED', () {
    const e = StudioException('AUDIO_STREAM_REQUIRED');
    expect(e.code, 'AUDIO_STREAM_REQUIRED');
    expect(e.toString(), contains('AUDIO_STREAM_REQUIRED'));
  });

  test('L0607 EXC.AUDIO_STREAM_SELECTION_REQUIRED', () {
    const e = StudioException('AUDIO_STREAM_SELECTION_REQUIRED');
    expect(e.code, 'AUDIO_STREAM_SELECTION_REQUIRED');
    expect(e.toString(), contains('AUDIO_STREAM_SELECTION_REQUIRED'));
  });

  test('L0607 EXC.AUDIO_TIMELINE_EDIT_MODE_NOT_IMPLEMENTED', () {
    const e = StudioException('AUDIO_TIMELINE_EDIT_MODE_NOT_IMPLEMENTED');
    expect(e.code, 'AUDIO_TIMELINE_EDIT_MODE_NOT_IMPLEMENTED');
    expect(e.toString(), contains('AUDIO_TIMELINE_EDIT_MODE_NOT_IMPLEMENTED'));
  });

  test('L0607 EXC.BACKUP_HASH_MISMATCH', () {
    const e = StudioException('BACKUP_HASH_MISMATCH');
    expect(e.code, 'BACKUP_HASH_MISMATCH');
    expect(e.toString(), contains('BACKUP_HASH_MISMATCH'));
  });

  test('L0607 EXC.BLOB_METADATA_INVALID', () {
    const e = StudioException('BLOB_METADATA_INVALID');
    expect(e.code, 'BLOB_METADATA_INVALID');
    expect(e.toString(), contains('BLOB_METADATA_INVALID'));
  });

  test('L0607 EXC.BODY_NOT_FOUND', () {
    const e = StudioException('BODY_NOT_FOUND');
    expect(e.code, 'BODY_NOT_FOUND');
    expect(e.toString(), contains('BODY_NOT_FOUND'));
  });

  test('L0607 EXC.BRANCH_NOT_FOUND', () {
    const e = StudioException('BRANCH_NOT_FOUND');
    expect(e.code, 'BRANCH_NOT_FOUND');
    expect(e.toString(), contains('BRANCH_NOT_FOUND'));
  });

  test('L0607 EXC.BUDGET_EXCEEDED', () {
    const e = StudioException('BUDGET_EXCEEDED');
    expect(e.code, 'BUDGET_EXCEEDED');
    expect(e.toString(), contains('BUDGET_EXCEEDED'));
  });

  test('L0607 EXC.CANCELLED_BEFORE_PUBLICATION', () {
    const e = StudioException('CANCELLED_BEFORE_PUBLICATION');
    expect(e.code, 'CANCELLED_BEFORE_PUBLICATION');
    expect(e.toString(), contains('CANCELLED_BEFORE_PUBLICATION'));
  });

  test('L0607 EXC.CANVAS_RENDER_POLICY_NOT_IMPLEMENTED', () {
    const e = StudioException('CANVAS_RENDER_POLICY_NOT_IMPLEMENTED');
    expect(e.code, 'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED');
    expect(e.toString(), contains('CANVAS_RENDER_POLICY_NOT_IMPLEMENTED'));
  });

  test('L0607 EXC.CAPTION_MANUAL_FIELDS_INVALID', () {
    const e = StudioException('CAPTION_MANUAL_FIELDS_INVALID');
    expect(e.code, 'CAPTION_MANUAL_FIELDS_INVALID');
    expect(e.toString(), contains('CAPTION_MANUAL_FIELDS_INVALID'));
  });

  test('L0607 EXC.CAPTION_SYNC_EDIT_NOT_IMPLEMENTED', () {
    const e = StudioException('CAPTION_SYNC_EDIT_NOT_IMPLEMENTED');
    expect(e.code, 'CAPTION_SYNC_EDIT_NOT_IMPLEMENTED');
    expect(e.toString(), contains('CAPTION_SYNC_EDIT_NOT_IMPLEMENTED'));
  });

  test('L0607 EXC.CAPTION_TIME_REQUIRED', () {
    const e = StudioException('CAPTION_TIME_REQUIRED');
    expect(e.code, 'CAPTION_TIME_REQUIRED');
    expect(e.toString(), contains('CAPTION_TIME_REQUIRED'));
  });

  test('L0607 EXC.CAPTION_TRACK_MISMATCH', () {
    const e = StudioException('CAPTION_TRACK_MISMATCH');
    expect(e.code, 'CAPTION_TRACK_MISMATCH');
    expect(e.toString(), contains('CAPTION_TRACK_MISMATCH'));
  });

  test('L0607 EXC.CAPTURE_RANGE', () {
    const e = StudioException('CAPTURE_RANGE');
    expect(e.code, 'CAPTURE_RANGE');
    expect(e.toString(), contains('CAPTURE_RANGE'));
  });

  test('L0607 EXC.CHECKPOINT_NAME_INVALID', () {
    const e = StudioException('CHECKPOINT_NAME_INVALID');
    expect(e.code, 'CHECKPOINT_NAME_INVALID');
    expect(e.toString(), contains('CHECKPOINT_NAME_INVALID'));
  });

  test('L0607 EXC.CHECKPOINT_SCOPE_MISMATCH', () {
    const e = StudioException('CHECKPOINT_SCOPE_MISMATCH');
    expect(e.code, 'CHECKPOINT_SCOPE_MISMATCH');
    expect(e.toString(), contains('CHECKPOINT_SCOPE_MISMATCH'));
  });

  test('L0607 EXC.COMPOUND_CROSS_SEQUENCE', () {
    const e = StudioException('COMPOUND_CROSS_SEQUENCE');
    expect(e.code, 'COMPOUND_CROSS_SEQUENCE');
    expect(e.toString(), contains('COMPOUND_CROSS_SEQUENCE'));
  });

  test('L0607 EXC.COMPUTE_INPUT_HASH', () {
    const e = StudioException('COMPUTE_INPUT_HASH');
    expect(e.code, 'COMPUTE_INPUT_HASH');
    expect(e.toString(), contains('COMPUTE_INPUT_HASH'));
  });

  test('L0607 EXC.COMPUTE_INPUT_INVALID', () {
    const e = StudioException('COMPUTE_INPUT_INVALID');
    expect(e.code, 'COMPUTE_INPUT_INVALID');
    expect(e.toString(), contains('COMPUTE_INPUT_INVALID'));
  });

  test('L0607 EXC.COMPUTE_INPUT_LIMIT', () {
    const e = StudioException('COMPUTE_INPUT_LIMIT');
    expect(e.code, 'COMPUTE_INPUT_LIMIT');
    expect(e.toString(), contains('COMPUTE_INPUT_LIMIT'));
  });

  test('L0607 EXC.COMPUTE_OUTPUT_SCHEMA_PIN', () {
    const e = StudioException('COMPUTE_OUTPUT_SCHEMA_PIN');
    expect(e.code, 'COMPUTE_OUTPUT_SCHEMA_PIN');
    expect(e.toString(), contains('COMPUTE_OUTPUT_SCHEMA_PIN'));
  });

  test('L0607 EXC.COMPUTE_RESULT_LIMIT', () {
    const e = StudioException('COMPUTE_RESULT_LIMIT');
    expect(e.code, 'COMPUTE_RESULT_LIMIT');
    expect(e.toString(), contains('COMPUTE_RESULT_LIMIT'));
  });

  test('L0607 EXC.CONTEXT_BUDGET_EXCEEDED', () {
    const e = StudioException('CONTEXT_BUDGET_EXCEEDED');
    expect(e.code, 'CONTEXT_BUDGET_EXCEEDED');
    expect(e.toString(), contains('CONTEXT_BUDGET_EXCEEDED'));
  });

  test('L0607 EXC.CONTROLLED_IMPORT_REQUIRED', () {
    const e = StudioException('CONTROLLED_IMPORT_REQUIRED');
    expect(e.code, 'CONTROLLED_IMPORT_REQUIRED');
    expect(e.toString(), contains('CONTROLLED_IMPORT_REQUIRED'));
  });

  test('L0607 EXC.COORDINATOR_TAKEOVER_INVALID', () {
    const e = StudioException('COORDINATOR_TAKEOVER_INVALID');
    expect(e.code, 'COORDINATOR_TAKEOVER_INVALID');
    expect(e.toString(), contains('COORDINATOR_TAKEOVER_INVALID'));
  });

  test('L0607 EXC.DEMO_REQUIRES_EMPTY_PROJECT', () {
    const e = StudioException('DEMO_REQUIRES_EMPTY_PROJECT');
    expect(e.code, 'DEMO_REQUIRES_EMPTY_PROJECT');
    expect(e.toString(), contains('DEMO_REQUIRES_EMPTY_PROJECT'));
  });

  test('L0607 EXC.DEVICE_CAPABILITY_INVALID', () {
    const e = StudioException('DEVICE_CAPABILITY_INVALID');
    expect(e.code, 'DEVICE_CAPABILITY_INVALID');
    expect(e.toString(), contains('DEVICE_CAPABILITY_INVALID'));
  });

  test('L0607 EXC.DEVICE_NOT_ELIGIBLE', () {
    const e = StudioException('DEVICE_NOT_ELIGIBLE');
    expect(e.code, 'DEVICE_NOT_ELIGIBLE');
    expect(e.toString(), contains('DEVICE_NOT_ELIGIBLE'));
  });

  test('L0607 EXC.DEVICE_RESOURCE_LIMIT', () {
    const e = StudioException('DEVICE_RESOURCE_LIMIT');
    expect(e.code, 'DEVICE_RESOURCE_LIMIT');
    expect(e.toString(), contains('DEVICE_RESOURCE_LIMIT'));
  });

  test('L0607 EXC.DISSOLVE_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('DISSOLVE_ADAPTER_UNAVAILABLE');
    expect(e.code, 'DISSOLVE_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('DISSOLVE_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.DISSOLVE_POINT_INVALID', () {
    const e = StudioException('DISSOLVE_POINT_INVALID');
    expect(e.code, 'DISSOLVE_POINT_INVALID');
    expect(e.toString(), contains('DISSOLVE_POINT_INVALID'));
  });

  test('L0607 EXC.DOCUMENT_LIMIT', () {
    const e = StudioException('DOCUMENT_LIMIT');
    expect(e.code, 'DOCUMENT_LIMIT');
    expect(e.toString(), contains('DOCUMENT_LIMIT'));
  });

  test('L0607 EXC.DUPLICATE_BLOB', () {
    const e = StudioException('DUPLICATE_BLOB');
    expect(e.code, 'DUPLICATE_BLOB');
    expect(e.toString(), contains('DUPLICATE_BLOB'));
  });

  test('L0607 EXC.DUPLICATE_ORDER', () {
    const e = StudioException('DUPLICATE_ORDER');
    expect(e.code, 'DUPLICATE_ORDER');
    expect(e.toString(), contains('DUPLICATE_ORDER'));
  });

  test('L0607 EXC.EMBEDDED_AUDIO_REQUIRED', () {
    const e = StudioException('EMBEDDED_AUDIO_REQUIRED');
    expect(e.code, 'EMBEDDED_AUDIO_REQUIRED');
    expect(e.toString(), contains('EMBEDDED_AUDIO_REQUIRED'));
  });

  test('L0607 EXC.EMBEDDING_LOG_FORBIDDEN', () {
    const e = StudioException('EMBEDDING_LOG_FORBIDDEN');
    expect(e.code, 'EMBEDDING_LOG_FORBIDDEN');
    expect(e.toString(), contains('EMBEDDING_LOG_FORBIDDEN'));
  });

  test('L0607 EXC.EMPTY_SEQUENCE', () {
    const e = StudioException('EMPTY_SEQUENCE');
    expect(e.code, 'EMPTY_SEQUENCE');
    expect(e.toString(), contains('EMPTY_SEQUENCE'));
  });

  test('L0607 EXC.ENGINE_BACKEND_UNAVAILABLE', () {
    const e = StudioException('ENGINE_BACKEND_UNAVAILABLE');
    expect(e.code, 'ENGINE_BACKEND_UNAVAILABLE');
    expect(e.toString(), contains('ENGINE_BACKEND_UNAVAILABLE'));
  });

  test('L0607 EXC.EXPORT_VERIFICATION_FAILED', () {
    const e = StudioException('EXPORT_VERIFICATION_FAILED');
    expect(e.code, 'EXPORT_VERIFICATION_FAILED');
    expect(e.toString(), contains('EXPORT_VERIFICATION_FAILED'));
  });

  test('L0607 EXC.FENCE_OVERFLOW', () {
    const e = StudioException('FENCE_OVERFLOW');
    expect(e.code, 'FENCE_OVERFLOW');
    expect(e.toString(), contains('FENCE_OVERFLOW'));
  });

  test('L0607 EXC.FFMPEG_EXTRACTION_FAILED', () {
    const e = StudioException('FFMPEG_EXTRACTION_FAILED');
    expect(e.code, 'FFMPEG_EXTRACTION_FAILED');
    expect(e.toString(), contains('FFMPEG_EXTRACTION_FAILED'));
  });

  test('L0607 EXC.FFMPEG_OUTPUT_LIMIT', () {
    const e = StudioException('FFMPEG_OUTPUT_LIMIT');
    expect(e.code, 'FFMPEG_OUTPUT_LIMIT');
    expect(e.toString(), contains('FFMPEG_OUTPUT_LIMIT'));
  });

  test('L0607 EXC.FFMPEG_TIMEOUT', () {
    const e = StudioException('FFMPEG_TIMEOUT');
    expect(e.code, 'FFMPEG_TIMEOUT');
    expect(e.toString(), contains('FFMPEG_TIMEOUT'));
  });

  test('L0607 EXC.FFMPEG_UNAVAILABLE', () {
    const e = StudioException('FFMPEG_UNAVAILABLE');
    expect(e.code, 'FFMPEG_UNAVAILABLE');
    expect(e.toString(), contains('FFMPEG_UNAVAILABLE'));
  });

  test('L0607 EXC.FIXTURE_BLOB_LIMIT', () {
    const e = StudioException('FIXTURE_BLOB_LIMIT');
    expect(e.code, 'FIXTURE_BLOB_LIMIT');
    expect(e.toString(), contains('FIXTURE_BLOB_LIMIT'));
  });

  test('L0607 EXC.FONT_BYTES_INVALID', () {
    const e = StudioException('FONT_BYTES_INVALID');
    expect(e.code, 'FONT_BYTES_INVALID');
    expect(e.toString(), contains('FONT_BYTES_INVALID'));
  });

  test('L0607 EXC.FONT_HASH_COLLISION', () {
    const e = StudioException('FONT_HASH_COLLISION');
    expect(e.code, 'FONT_HASH_COLLISION');
    expect(e.toString(), contains('FONT_HASH_COLLISION'));
  });

  test('L0607 EXC.FONT_NOT_REGISTERED', () {
    const e = StudioException('FONT_NOT_REGISTERED');
    expect(e.code, 'FONT_NOT_REGISTERED');
    expect(e.toString(), contains('FONT_NOT_REGISTERED'));
  });

  test('L0607 EXC.FONT_REF_DUPLICATE', () {
    const e = StudioException('FONT_REF_DUPLICATE');
    expect(e.code, 'FONT_REF_DUPLICATE');
    expect(e.toString(), contains('FONT_REF_DUPLICATE'));
  });

  test('L0607 EXC.GC_EXPLICIT_CONSENT_REQUIRED', () {
    const e = StudioException('GC_EXPLICIT_CONSENT_REQUIRED');
    expect(e.code, 'GC_EXPLICIT_CONSENT_REQUIRED');
    expect(e.toString(), contains('GC_EXPLICIT_CONSENT_REQUIRED'));
  });

  test('L0607 EXC.GESTURE_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('GESTURE_ADAPTER_UNAVAILABLE');
    expect(e.code, 'GESTURE_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('GESTURE_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.GESTURE_IN_PROGRESS', () {
    const e = StudioException('GESTURE_IN_PROGRESS');
    expect(e.code, 'GESTURE_IN_PROGRESS');
    expect(e.toString(), contains('GESTURE_IN_PROGRESS'));
  });

  test('L0607 EXC.GPU_CONTEXT_UNAVAILABLE', () {
    const e = StudioException('GPU_CONTEXT_UNAVAILABLE');
    expect(e.code, 'GPU_CONTEXT_UNAVAILABLE');
    expect(e.toString(), contains('GPU_CONTEXT_UNAVAILABLE'));
  });

  test('L0607 EXC.GRAPH_SOURCE_REQUIRED', () {
    const e = StudioException('GRAPH_SOURCE_REQUIRED');
    expect(e.code, 'GRAPH_SOURCE_REQUIRED');
    expect(e.toString(), contains('GRAPH_SOURCE_REQUIRED'));
  });

  test('L0607 EXC.GROUP_MEMBERSHIP_MISMATCH', () {
    const e = StudioException('GROUP_MEMBERSHIP_MISMATCH');
    expect(e.code, 'GROUP_MEMBERSHIP_MISMATCH');
    expect(e.toString(), contains('GROUP_MEMBERSHIP_MISMATCH'));
  });

  test('L0607 EXC.HANDLER_NOT_INSTALLED', () {
    const e = StudioException('HANDLER_NOT_INSTALLED');
    expect(e.code, 'HANDLER_NOT_INSTALLED');
    expect(e.toString(), contains('HANDLER_NOT_INSTALLED'));
  });

  test('L0607 EXC.HANDLER_PIN_MISMATCH', () {
    const e = StudioException('HANDLER_PIN_MISMATCH');
    expect(e.code, 'HANDLER_PIN_MISMATCH');
    expect(e.toString(), contains('HANDLER_PIN_MISMATCH'));
  });

  test('L0607 EXC.HARNESS_HASH', () {
    const e = StudioException('HARNESS_HASH');
    expect(e.code, 'HARNESS_HASH');
    expect(e.toString(), contains('HARNESS_HASH'));
  });

  test('L0607 EXC.HARNESS_ID', () {
    const e = StudioException('HARNESS_ID');
    expect(e.code, 'HARNESS_ID');
    expect(e.toString(), contains('HARNESS_ID'));
  });

  test('L0607 EXC.HARNESS_PIN', () {
    const e = StudioException('HARNESS_PIN');
    expect(e.code, 'HARNESS_PIN');
    expect(e.toString(), contains('HARNESS_PIN'));
  });

  test('L0607 EXC.HARNESS_U63', () {
    const e = StudioException('HARNESS_U63');
    expect(e.code, 'HARNESS_U63');
    expect(e.toString(), contains('HARNESS_U63'));
  });

  test('L0607 EXC.HASH_COLLISION', () {
    const e = StudioException('HASH_COLLISION');
    expect(e.code, 'HASH_COLLISION');
    expect(e.toString(), contains('HASH_COLLISION'));
  });

  test('L0607 EXC.HISTORY_INTEGRITY', () {
    const e = StudioException('HISTORY_INTEGRITY');
    expect(e.code, 'HISTORY_INTEGRITY');
    expect(e.toString(), contains('HISTORY_INTEGRITY'));
  });

  test('L0607 EXC.HTTP_SIDE_EFFECT_REPLAY', () {
    const e = StudioException('HTTP_SIDE_EFFECT_REPLAY');
    expect(e.code, 'HTTP_SIDE_EFFECT_REPLAY');
    expect(e.toString(), contains('HTTP_SIDE_EFFECT_REPLAY'));
  });

  test('L0607 EXC.HW_HANDLE_LEAK', () {
    const e = StudioException('HW_HANDLE_LEAK');
    expect(e.code, 'HW_HANDLE_LEAK');
    expect(e.toString(), contains('HW_HANDLE_LEAK'));
  });

  test('L0607 EXC.IDENTITY_CERTIFICATE_INVALID', () {
    const e = StudioException('IDENTITY_CERTIFICATE_INVALID');
    expect(e.code, 'IDENTITY_CERTIFICATE_INVALID');
    expect(e.toString(), contains('IDENTITY_CERTIFICATE_INVALID'));
  });

  test('L0607 EXC.IDENTITY_GENERATION_FAILED', () {
    const e = StudioException('IDENTITY_GENERATION_FAILED');
    expect(e.code, 'IDENTITY_GENERATION_FAILED');
    expect(e.toString(), contains('IDENTITY_GENERATION_FAILED'));
  });

  test('L0607 EXC.IDENTITY_PLATFORM_NOT_QUALIFIED', () {
    const e = StudioException('IDENTITY_PLATFORM_NOT_QUALIFIED');
    expect(e.code, 'IDENTITY_PLATFORM_NOT_QUALIFIED');
    expect(e.toString(), contains('IDENTITY_PLATFORM_NOT_QUALIFIED'));
  });

  test('L0607 EXC.IDENTITY_REQUIRED', () {
    const e = StudioException('IDENTITY_REQUIRED');
    expect(e.code, 'IDENTITY_REQUIRED');
    expect(e.toString(), contains('IDENTITY_REQUIRED'));
  });

  test('L0607 EXC.IDENTITY_SCOPE_INVALID', () {
    const e = StudioException('IDENTITY_SCOPE_INVALID');
    expect(e.code, 'IDENTITY_SCOPE_INVALID');
    expect(e.toString(), contains('IDENTITY_SCOPE_INVALID'));
  });

  test('L0607 EXC.IDENTITY_SCOPE_OR_ADDRESS_CHANGED', () {
    const e = StudioException('IDENTITY_SCOPE_OR_ADDRESS_CHANGED');
    expect(e.code, 'IDENTITY_SCOPE_OR_ADDRESS_CHANGED');
    expect(e.toString(), contains('IDENTITY_SCOPE_OR_ADDRESS_CHANGED'));
  });

  test('L0607 EXC.IDENTITY_STORE_OR_GENERATION_UNAVAILABLE', () {
    const e = StudioException('IDENTITY_STORE_OR_GENERATION_UNAVAILABLE');
    expect(e.code, 'IDENTITY_STORE_OR_GENERATION_UNAVAILABLE');
    expect(e.toString(), contains('IDENTITY_STORE_OR_GENERATION_UNAVAILABLE'));
  });

  test('L0607 EXC.IDENTITY_STORE_WRITE_FAILED', () {
    const e = StudioException('IDENTITY_STORE_WRITE_FAILED');
    expect(e.code, 'IDENTITY_STORE_WRITE_FAILED');
    expect(e.toString(), contains('IDENTITY_STORE_WRITE_FAILED'));
  });

  test('L0607 EXC.IMPORT_LOSS_CONFIRMATION_REQUIRED', () {
    const e = StudioException('IMPORT_LOSS_CONFIRMATION_REQUIRED');
    expect(e.code, 'IMPORT_LOSS_CONFIRMATION_REQUIRED');
    expect(e.toString(), contains('IMPORT_LOSS_CONFIRMATION_REQUIRED'));
  });

  test('L0607 EXC.INITIAL_REVISION_REQUIRED', () {
    const e = StudioException('INITIAL_REVISION_REQUIRED');
    expect(e.code, 'INITIAL_REVISION_REQUIRED');
    expect(e.toString(), contains('INITIAL_REVISION_REQUIRED'));
  });

  test('L0607 EXC.INTENT_NOT_FOUND', () {
    const e = StudioException('INTENT_NOT_FOUND');
    expect(e.code, 'INTENT_NOT_FOUND');
    expect(e.toString(), contains('INTENT_NOT_FOUND'));
  });

  test('L0607 EXC.INVALID_EDGE', () {
    const e = StudioException('INVALID_EDGE');
    expect(e.code, 'INVALID_EDGE');
    expect(e.toString(), contains('INVALID_EDGE'));
  });

  test('L0607 EXC.INVALID_FRAME_RATE', () {
    const e = StudioException('INVALID_FRAME_RATE');
    expect(e.code, 'INVALID_FRAME_RATE');
    expect(e.toString(), contains('INVALID_FRAME_RATE'));
  });

  test('L0607 EXC.INVALID_KEYFRAME', () {
    const e = StudioException('INVALID_KEYFRAME');
    expect(e.code, 'INVALID_KEYFRAME');
    expect(e.toString(), contains('INVALID_KEYFRAME'));
  });

  test('L0607 EXC.INVALID_SAMPLE_RATE', () {
    const e = StudioException('INVALID_SAMPLE_RATE');
    expect(e.code, 'INVALID_SAMPLE_RATE');
    expect(e.toString(), contains('INVALID_SAMPLE_RATE'));
  });

  test('L0607 EXC.INVALID_SESSION_TITLE', () {
    const e = StudioException('INVALID_SESSION_TITLE');
    expect(e.code, 'INVALID_SESSION_TITLE');
    expect(e.toString(), contains('INVALID_SESSION_TITLE'));
  });

  test('L0607 EXC.INVALID_SPLIT', () {
    const e = StudioException('INVALID_SPLIT');
    expect(e.code, 'INVALID_SPLIT');
    expect(e.toString(), contains('INVALID_SPLIT'));
  });

  test('L0607 EXC.INVALID_TIME_RANGE', () {
    const e = StudioException('INVALID_TIME_RANGE');
    expect(e.code, 'INVALID_TIME_RANGE');
    expect(e.toString(), contains('INVALID_TIME_RANGE'));
  });

  test('L0607 EXC.JSON_UTF8', () {
    const e = StudioException('JSON_UTF8');
    expect(e.code, 'JSON_UTF8');
    expect(e.toString(), contains('JSON_UTF8'));
  });

  test('L0607 EXC.KERNEL_CLOCK_UNAVAILABLE', () {
    const e = StudioException('KERNEL_CLOCK_UNAVAILABLE');
    expect(e.code, 'KERNEL_CLOCK_UNAVAILABLE');
    expect(e.toString(), contains('KERNEL_CLOCK_UNAVAILABLE'));
  });

  test('L0607 EXC.KEYFRAME_ENDPOINT_NOT_RENDERED', () {
    const e = StudioException('KEYFRAME_ENDPOINT_NOT_RENDERED');
    expect(e.code, 'KEYFRAME_ENDPOINT_NOT_RENDERED');
    expect(e.toString(), contains('KEYFRAME_ENDPOINT_NOT_RENDERED'));
  });

  test('L0607 EXC.LEASE_CLOCK_RANGE', () {
    const e = StudioException('LEASE_CLOCK_RANGE');
    expect(e.code, 'LEASE_CLOCK_RANGE');
    expect(e.toString(), contains('LEASE_CLOCK_RANGE'));
  });

  test('L0607 EXC.LEASE_STATE_INVALID', () {
    const e = StudioException('LEASE_STATE_INVALID');
    expect(e.code, 'LEASE_STATE_INVALID');
    expect(e.toString(), contains('LEASE_STATE_INVALID'));
  });

  test('L0607 EXC.LIBRARY_DDL_MISSING', () {
    const e = StudioException('LIBRARY_DDL_MISSING');
    expect(e.code, 'LIBRARY_DDL_MISSING');
    expect(e.toString(), contains('LIBRARY_DDL_MISSING'));
  });

  test('L0607 EXC.LICENSE_POLICY', () {
    const e = StudioException('LICENSE_POLICY');
    expect(e.code, 'LICENSE_POLICY');
    expect(e.toString(), contains('LICENSE_POLICY'));
  });

  test('L0607 EXC.LINKED_RIPPLE_NOT_IMPLEMENTED', () {
    const e = StudioException('LINKED_RIPPLE_NOT_IMPLEMENTED');
    expect(e.code, 'LINKED_RIPPLE_NOT_IMPLEMENTED');
    expect(e.toString(), contains('LINKED_RIPPLE_NOT_IMPLEMENTED'));
  });

  test('L0607 EXC.LINKED_SPLIT_RANGE', () {
    const e = StudioException('LINKED_SPLIT_RANGE');
    expect(e.code, 'LINKED_SPLIT_RANGE');
    expect(e.toString(), contains('LINKED_SPLIT_RANGE'));
  });

  test('L0607 EXC.LINK_GROUP_NOT_FOUND', () {
    const e = StudioException('LINK_GROUP_NOT_FOUND');
    expect(e.code, 'LINK_GROUP_NOT_FOUND');
    expect(e.toString(), contains('LINK_GROUP_NOT_FOUND'));
  });

  test('L0607 EXC.LINK_MEMBERSHIP_MISMATCH', () {
    const e = StudioException('LINK_MEMBERSHIP_MISMATCH');
    expect(e.code, 'LINK_MEMBERSHIP_MISMATCH');
    expect(e.toString(), contains('LINK_MEMBERSHIP_MISMATCH'));
  });

  test('L0607 EXC.LINK_MODE_NOT_IMPLEMENTED', () {
    const e = StudioException('LINK_MODE_NOT_IMPLEMENTED');
    expect(e.code, 'LINK_MODE_NOT_IMPLEMENTED');
    expect(e.toString(), contains('LINK_MODE_NOT_IMPLEMENTED'));
  });

  test('L0607 EXC.LINK_TRACK_MISMATCH', () {
    const e = StudioException('LINK_TRACK_MISMATCH');
    expect(e.code, 'LINK_TRACK_MISMATCH');
    expect(e.toString(), contains('LINK_TRACK_MISMATCH'));
  });

  test('L0607 EXC.LIP_SYNC_UNSUPPORTED', () {
    const e = StudioException('LIP_SYNC_UNSUPPORTED');
    expect(e.code, 'LIP_SYNC_UNSUPPORTED');
    expect(e.toString(), contains('LIP_SYNC_UNSUPPORTED'));
  });

  test('L0607 EXC.LOOPBACK_HASH_MISMATCH', () {
    const e = StudioException('LOOPBACK_HASH_MISMATCH');
    expect(e.code, 'LOOPBACK_HASH_MISMATCH');
    expect(e.toString(), contains('LOOPBACK_HASH_MISMATCH'));
  });

  test('L0607 EXC.LOOPBACK_REPLY', () {
    const e = StudioException('LOOPBACK_REPLY');
    expect(e.code, 'LOOPBACK_REPLY');
    expect(e.toString(), contains('LOOPBACK_REPLY'));
  });

  test('L0607 EXC.MANIFEST_SNAPSHOT_MISMATCH', () {
    const e = StudioException('MANIFEST_SNAPSHOT_MISMATCH');
    expect(e.code, 'MANIFEST_SNAPSHOT_MISMATCH');
    expect(e.toString(), contains('MANIFEST_SNAPSHOT_MISMATCH'));
  });

  test('L0607 EXC.MARKER_IDS_MISMATCH', () {
    const e = StudioException('MARKER_IDS_MISMATCH');
    expect(e.code, 'MARKER_IDS_MISMATCH');
    expect(e.toString(), contains('MARKER_IDS_MISMATCH'));
  });

  test('L0607 EXC.MARKER_RESOURCE_LIMIT', () {
    const e = StudioException('MARKER_RESOURCE_LIMIT');
    expect(e.code, 'MARKER_RESOURCE_LIMIT');
    expect(e.toString(), contains('MARKER_RESOURCE_LIMIT'));
  });

  test('L0607 EXC.MASK_OUT_OF_BOUNDS', () {
    const e = StudioException('MASK_OUT_OF_BOUNDS');
    expect(e.code, 'MASK_OUT_OF_BOUNDS');
    expect(e.toString(), contains('MASK_OUT_OF_BOUNDS'));
  });

  test('L0607 EXC.MEDIA_CONFIGURATION_INCOMPLETE', () {
    const e = StudioException('MEDIA_CONFIGURATION_INCOMPLETE');
    expect(e.code, 'MEDIA_CONFIGURATION_INCOMPLETE');
    expect(e.toString(), contains('MEDIA_CONFIGURATION_INCOMPLETE'));
  });

  test('L0607 EXC.MEDIA_DURATION_UNKNOWN', () {
    const e = StudioException('MEDIA_DURATION_UNKNOWN');
    expect(e.code, 'MEDIA_DURATION_UNKNOWN');
    expect(e.toString(), contains('MEDIA_DURATION_UNKNOWN'));
  });

  test('L0607 EXC.MEDIA_TYPE_UNSUPPORTED', () {
    const e = StudioException('MEDIA_TYPE_UNSUPPORTED');
    expect(e.code, 'MEDIA_TYPE_UNSUPPORTED');
    expect(e.toString(), contains('MEDIA_TYPE_UNSUPPORTED'));
  });

  test('L0607 EXC.MESSAGE_NOT_FOUND', () {
    const e = StudioException('MESSAGE_NOT_FOUND');
    expect(e.code, 'MESSAGE_NOT_FOUND');
    expect(e.toString(), contains('MESSAGE_NOT_FOUND'));
  });

  test('L0607 EXC.MISSING_MEDIA', () {
    const e = StudioException('MISSING_MEDIA');
    expect(e.code, 'MISSING_MEDIA');
    expect(e.toString(), contains('MISSING_MEDIA'));
  });

  test('L0607 EXC.MISSING_RESOURCE_DECLARATION', () {
    const e = StudioException('MISSING_RESOURCE_DECLARATION');
    expect(e.code, 'MISSING_RESOURCE_DECLARATION');
    expect(e.toString(), contains('MISSING_RESOURCE_DECLARATION'));
  });

  test('L0607 EXC.NAMESPACE_DISK_RESERVATION_EXCEEDED', () {
    const e = StudioException('NAMESPACE_DISK_RESERVATION_EXCEEDED');
    expect(e.code, 'NAMESPACE_DISK_RESERVATION_EXCEEDED');
    expect(e.toString(), contains('NAMESPACE_DISK_RESERVATION_EXCEEDED'));
  });

  test('L0607 EXC.NATIVE_ABI_MISMATCH', () {
    const e = StudioException('NATIVE_ABI_MISMATCH');
    expect(e.code, 'NATIVE_ABI_MISMATCH');
    expect(e.toString(), contains('NATIVE_ABI_MISMATCH'));
  });

  test('L0607 EXC.NATIVE_ALLOCATION_FAILED', () {
    const e = StudioException('NATIVE_ALLOCATION_FAILED');
    expect(e.code, 'NATIVE_ALLOCATION_FAILED');
    expect(e.toString(), contains('NATIVE_ALLOCATION_FAILED'));
  });

  test('L0607 EXC.NATIVE_ENGINE_CREATE', () {
    const e = StudioException('NATIVE_ENGINE_CREATE');
    expect(e.code, 'NATIVE_ENGINE_CREATE');
    expect(e.toString(), contains('NATIVE_ENGINE_CREATE'));
  });

  test('L0607 EXC.NATIVE_HANDLE_REJECTED', () {
    const e = StudioException('NATIVE_HANDLE_REJECTED');
    expect(e.code, 'NATIVE_HANDLE_REJECTED');
    expect(e.toString(), contains('NATIVE_HANDLE_REJECTED'));
  });

  test('L0607 EXC.OPACITY_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('OPACITY_ADAPTER_UNAVAILABLE');
    expect(e.code, 'OPACITY_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('OPACITY_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.OPACITY_KEYFRAMES_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('OPACITY_KEYFRAMES_ADAPTER_UNAVAILABLE');
    expect(e.code, 'OPACITY_KEYFRAMES_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('OPACITY_KEYFRAMES_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.OUTPUT_NOT_PUBLISHED', () {
    const e = StudioException('OUTPUT_NOT_PUBLISHED');
    expect(e.code, 'OUTPUT_NOT_PUBLISHED');
    expect(e.toString(), contains('OUTPUT_NOT_PUBLISHED'));
  });

  test('L0607 EXC.OVERWRITE_INTERVAL_INVALID', () {
    const e = StudioException('OVERWRITE_INTERVAL_INVALID');
    expect(e.code, 'OVERWRITE_INTERVAL_INVALID');
    expect(e.toString(), contains('OVERWRITE_INTERVAL_INVALID'));
  });

  test('L0607 EXC.PAIRING_SCOPE_INVALID', () {
    const e = StudioException('PAIRING_SCOPE_INVALID');
    expect(e.code, 'PAIRING_SCOPE_INVALID');
    expect(e.toString(), contains('PAIRING_SCOPE_INVALID'));
  });

  test('L0607 EXC.PARAMETER_RANGE', () {
    const e = StudioException('PARAMETER_RANGE');
    expect(e.code, 'PARAMETER_RANGE');
    expect(e.toString(), contains('PARAMETER_RANGE'));
  });

  test('L0607 EXC.PCM_ENDIAN_UNSUPPORTED', () {
    const e = StudioException('PCM_ENDIAN_UNSUPPORTED');
    expect(e.code, 'PCM_ENDIAN_UNSUPPORTED');
    expect(e.toString(), contains('PCM_ENDIAN_UNSUPPORTED'));
  });

  test('L0607 EXC.PCM_EXTRACTION_LIMIT', () {
    const e = StudioException('PCM_EXTRACTION_LIMIT');
    expect(e.code, 'PCM_EXTRACTION_LIMIT');
    expect(e.toString(), contains('PCM_EXTRACTION_LIMIT'));
  });

  test('L0607 EXC.PCM_INVALID', () {
    const e = StudioException('PCM_INVALID');
    expect(e.code, 'PCM_INVALID');
    expect(e.toString(), contains('PCM_INVALID'));
  });

  test('L0607 EXC.PCM_READ_FAILED', () {
    const e = StudioException('PCM_READ_FAILED');
    expect(e.code, 'PCM_READ_FAILED');
    expect(e.toString(), contains('PCM_READ_FAILED'));
  });

  test('L0607 EXC.PEER_BLOB_ALREADY_COMMITTED', () {
    const e = StudioException('PEER_BLOB_ALREADY_COMMITTED');
    expect(e.code, 'PEER_BLOB_ALREADY_COMMITTED');
    expect(e.toString(), contains('PEER_BLOB_ALREADY_COMMITTED'));
  });

  test('L0607 EXC.PEER_BLOB_EXPLICIT_SOURCE_REQUIRED', () {
    const e = StudioException('PEER_BLOB_EXPLICIT_SOURCE_REQUIRED');
    expect(e.code, 'PEER_BLOB_EXPLICIT_SOURCE_REQUIRED');
    expect(e.toString(), contains('PEER_BLOB_EXPLICIT_SOURCE_REQUIRED'));
  });

  test('L0607 EXC.PEER_BLOB_FINAL_HASH', () {
    const e = StudioException('PEER_BLOB_FINAL_HASH');
    expect(e.code, 'PEER_BLOB_FINAL_HASH');
    expect(e.toString(), contains('PEER_BLOB_FINAL_HASH'));
  });

  test('L0607 EXC.PEER_BLOB_NOT_RECEIVED', () {
    const e = StudioException('PEER_BLOB_NOT_RECEIVED');
    expect(e.code, 'PEER_BLOB_NOT_RECEIVED');
    expect(e.toString(), contains('PEER_BLOB_NOT_RECEIVED'));
  });

  test('L0607 EXC.PEER_BLOB_NOT_STARTED', () {
    const e = StudioException('PEER_BLOB_NOT_STARTED');
    expect(e.code, 'PEER_BLOB_NOT_STARTED');
    expect(e.toString(), contains('PEER_BLOB_NOT_STARTED'));
  });

  test('L0607 EXC.PEER_BLOB_QUOTA', () {
    const e = StudioException('PEER_BLOB_QUOTA');
    expect(e.code, 'PEER_BLOB_QUOTA');
    expect(e.toString(), contains('PEER_BLOB_QUOTA'));
  });

  test('L0607 EXC.PEER_BLOB_SCHEMA', () {
    const e = StudioException('PEER_BLOB_SCHEMA');
    expect(e.code, 'PEER_BLOB_SCHEMA');
    expect(e.toString(), contains('PEER_BLOB_SCHEMA'));
  });

  test('L0607 EXC.PEER_BLOB_SIZE', () {
    const e = StudioException('PEER_BLOB_SIZE');
    expect(e.code, 'PEER_BLOB_SIZE');
    expect(e.toString(), contains('PEER_BLOB_SIZE'));
  });

  test('L0607 EXC.PEER_BUSY', () {
    const e = StudioException('PEER_BUSY');
    expect(e.code, 'PEER_BUSY');
    expect(e.toString(), contains('PEER_BUSY'));
  });

  test('L0607 EXC.PEER_CLOCK_RANGE', () {
    const e = StudioException('PEER_CLOCK_RANGE');
    expect(e.code, 'PEER_CLOCK_RANGE');
    expect(e.toString(), contains('PEER_CLOCK_RANGE'));
  });

  test('L0607 EXC.PEER_CONTENT_TYPE', () {
    const e = StudioException('PEER_CONTENT_TYPE');
    expect(e.code, 'PEER_CONTENT_TYPE');
    expect(e.toString(), contains('PEER_CONTENT_TYPE'));
  });

  test('L0607 EXC.PEER_ENDPOINT_INVALID', () {
    const e = StudioException('PEER_ENDPOINT_INVALID');
    expect(e.code, 'PEER_ENDPOINT_INVALID');
    expect(e.toString(), contains('PEER_ENDPOINT_INVALID'));
  });

  test('L0607 EXC.PEER_EPOCH_EXHAUSTED', () {
    const e = StudioException('PEER_EPOCH_EXHAUSTED');
    expect(e.code, 'PEER_EPOCH_EXHAUSTED');
    expect(e.toString(), contains('PEER_EPOCH_EXHAUSTED'));
  });

  test('L0607 EXC.PEER_EXPLICIT_CONSENT_REQUIRED', () {
    const e = StudioException('PEER_EXPLICIT_CONSENT_REQUIRED');
    expect(e.code, 'PEER_EXPLICIT_CONSENT_REQUIRED');
    expect(e.toString(), contains('PEER_EXPLICIT_CONSENT_REQUIRED'));
  });

  test('L0607 EXC.PEER_FINGERPRINT_INVALID', () {
    const e = StudioException('PEER_FINGERPRINT_INVALID');
    expect(e.code, 'PEER_FINGERPRINT_INVALID');
    expect(e.toString(), contains('PEER_FINGERPRINT_INVALID'));
  });

  test('L0607 EXC.PEER_LAN_NOT_ENABLED', () {
    const e = StudioException('PEER_LAN_NOT_ENABLED');
    expect(e.code, 'PEER_LAN_NOT_ENABLED');
    expect(e.toString(), contains('PEER_LAN_NOT_ENABLED'));
  });

  test('L0607 EXC.PEER_OPERATION_NOT_ALLOWED', () {
    const e = StudioException('PEER_OPERATION_NOT_ALLOWED');
    expect(e.code, 'PEER_OPERATION_NOT_ALLOWED');
    expect(e.toString(), contains('PEER_OPERATION_NOT_ALLOWED'));
  });

  test('L0607 EXC.PEER_OPERATION_UNSUPPORTED', () {
    const e = StudioException('PEER_OPERATION_UNSUPPORTED');
    expect(e.code, 'PEER_OPERATION_UNSUPPORTED');
    expect(e.toString(), contains('PEER_OPERATION_UNSUPPORTED'));
  });

  test('L0607 EXC.PEER_PROTOCOL_VERSION', () {
    const e = StudioException('PEER_PROTOCOL_VERSION');
    expect(e.code, 'PEER_PROTOCOL_VERSION');
    expect(e.toString(), contains('PEER_PROTOCOL_VERSION'));
  });

  test('L0607 EXC.PEER_REQUEST_QUOTA', () {
    const e = StudioException('PEER_REQUEST_QUOTA');
    expect(e.code, 'PEER_REQUEST_QUOTA');
    expect(e.toString(), contains('PEER_REQUEST_QUOTA'));
  });

  test('L0607 EXC.PEER_ROUTE_NOT_ALLOWED', () {
    const e = StudioException('PEER_ROUTE_NOT_ALLOWED');
    expect(e.code, 'PEER_ROUTE_NOT_ALLOWED');
    expect(e.toString(), contains('PEER_ROUTE_NOT_ALLOWED'));
  });

  test('L0607 EXC.PEER_RUNTIME_NOT_QUALIFIED', () {
    const e = StudioException('PEER_RUNTIME_NOT_QUALIFIED');
    expect(e.code, 'PEER_RUNTIME_NOT_QUALIFIED');
    expect(e.toString(), contains('PEER_RUNTIME_NOT_QUALIFIED'));
  });

  test('L0607 EXC.PEER_SCHEMA', () {
    const e = StudioException('PEER_SCHEMA');
    expect(e.code, 'PEER_SCHEMA');
    expect(e.toString(), contains('PEER_SCHEMA'));
  });

  test('L0607 EXC.PENDING_RESULT_INTEGRITY', () {
    const e = StudioException('PENDING_RESULT_INTEGRITY');
    expect(e.code, 'PENDING_RESULT_INTEGRITY');
    expect(e.toString(), contains('PENDING_RESULT_INTEGRITY'));
  });

  test('L0607 EXC.PENDING_RESULT_LIMIT', () {
    const e = StudioException('PENDING_RESULT_LIMIT');
    expect(e.code, 'PENDING_RESULT_LIMIT');
    expect(e.toString(), contains('PENDING_RESULT_LIMIT'));
  });

  test('L0607 EXC.PENDING_RESULT_QUOTA', () {
    const e = StudioException('PENDING_RESULT_QUOTA');
    expect(e.code, 'PENDING_RESULT_QUOTA');
    expect(e.toString(), contains('PENDING_RESULT_QUOTA'));
  });

  test('L0607 EXC.PERSISTENT_AUDIO_REQUIRED', () {
    const e = StudioException('PERSISTENT_AUDIO_REQUIRED');
    expect(e.code, 'PERSISTENT_AUDIO_REQUIRED');
    expect(e.toString(), contains('PERSISTENT_AUDIO_REQUIRED'));
  });

  test('L0607 EXC.PLAN_DEPENDENCY_MISSING', () {
    const e = StudioException('PLAN_DEPENDENCY_MISSING');
    expect(e.code, 'PLAN_DEPENDENCY_MISSING');
    expect(e.toString(), contains('PLAN_DEPENDENCY_MISSING'));
  });

  test('L0607 EXC.PLAN_DUPLICATE_NODE', () {
    const e = StudioException('PLAN_DUPLICATE_NODE');
    expect(e.code, 'PLAN_DUPLICATE_NODE');
    expect(e.toString(), contains('PLAN_DUPLICATE_NODE'));
  });

  test('L0607 EXC.PLAN_GUARD_NOT_IMPLEMENTED', () {
    const e = StudioException('PLAN_GUARD_NOT_IMPLEMENTED');
    expect(e.code, 'PLAN_GUARD_NOT_IMPLEMENTED');
    expect(e.toString(), contains('PLAN_GUARD_NOT_IMPLEMENTED'));
  });

  test('L0607 EXC.PLAN_NODE_LIMIT', () {
    const e = StudioException('PLAN_NODE_LIMIT');
    expect(e.code, 'PLAN_NODE_LIMIT');
    expect(e.toString(), contains('PLAN_NODE_LIMIT'));
  });

  test('L0607 EXC.PLAN_NODE_MISSING', () {
    const e = StudioException('PLAN_NODE_MISSING');
    expect(e.code, 'PLAN_NODE_MISSING');
    expect(e.toString(), contains('PLAN_NODE_MISSING'));
  });

  test('L0607 EXC.PLAN_NODE_NOT_RUNNING', () {
    const e = StudioException('PLAN_NODE_NOT_RUNNING');
    expect(e.code, 'PLAN_NODE_NOT_RUNNING');
    expect(e.toString(), contains('PLAN_NODE_NOT_RUNNING'));
  });

  test('L0607 EXC.PLAN_REPLAN_NOT_IMPLEMENTED', () {
    const e = StudioException('PLAN_REPLAN_NOT_IMPLEMENTED');
    expect(e.code, 'PLAN_REPLAN_NOT_IMPLEMENTED');
    expect(e.toString(), contains('PLAN_REPLAN_NOT_IMPLEMENTED'));
  });

  test('L0607 EXC.PLAYBACK_COMMAND_UNKNOWN', () {
    const e = StudioException('PLAYBACK_COMMAND_UNKNOWN');
    expect(e.code, 'PLAYBACK_COMMAND_UNKNOWN');
    expect(e.toString(), contains('PLAYBACK_COMMAND_UNKNOWN'));
  });

  test('L0607 EXC.PLAYBACK_NOT_OPEN', () {
    const e = StudioException('PLAYBACK_NOT_OPEN');
    expect(e.code, 'PLAYBACK_NOT_OPEN');
    expect(e.toString(), contains('PLAYBACK_NOT_OPEN'));
  });

  test('L0607 EXC.PLAYBACK_REVISION_CHANGED', () {
    const e = StudioException('PLAYBACK_REVISION_CHANGED');
    expect(e.code, 'PLAYBACK_REVISION_CHANGED');
    expect(e.toString(), contains('PLAYBACK_REVISION_CHANGED'));
  });

  test('L0607 EXC.PLAY_FROZEN', () {
    const e = StudioException('PLAY_FROZEN');
    expect(e.code, 'PLAY_FROZEN');
    expect(e.toString(), contains('PLAY_FROZEN'));
  });

  test('L0607 EXC.PLAY_MODE', () {
    const e = StudioException('PLAY_MODE');
    expect(e.code, 'PLAY_MODE');
    expect(e.toString(), contains('PLAY_MODE'));
  });

  test('L0607 EXC.PLAY_VISIBILITY_DENIED', () {
    const e = StudioException('PLAY_VISIBILITY_DENIED');
    expect(e.code, 'PLAY_VISIBILITY_DENIED');
    expect(e.toString(), contains('PLAY_VISIBILITY_DENIED'));
  });

  test('L0607 EXC.POINTER_PREVIEW_TIMEOUT', () {
    const e = StudioException('POINTER_PREVIEW_TIMEOUT');
    expect(e.code, 'POINTER_PREVIEW_TIMEOUT');
    expect(e.toString(), contains('POINTER_PREVIEW_TIMEOUT'));
  });

  test('L0607 EXC.POSITIVE_FRAME_COUNT_REQUIRED', () {
    const e = StudioException('POSITIVE_FRAME_COUNT_REQUIRED');
    expect(e.code, 'POSITIVE_FRAME_COUNT_REQUIRED');
    expect(e.toString(), contains('POSITIVE_FRAME_COUNT_REQUIRED'));
  });

  test('L0607 EXC.PREVIEW_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('PREVIEW_ADAPTER_UNAVAILABLE');
    expect(e.code, 'PREVIEW_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('PREVIEW_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.PROJECT_NOT_OPEN', () {
    const e = StudioException('PROJECT_NOT_OPEN');
    expect(e.code, 'PROJECT_NOT_OPEN');
    expect(e.toString(), contains('PROJECT_NOT_OPEN'));
  });

  test('L0607 EXC.PROJECT_OBJECT_REQUIRED', () {
    const e = StudioException('PROJECT_OBJECT_REQUIRED');
    expect(e.code, 'PROJECT_OBJECT_REQUIRED');
    expect(e.toString(), contains('PROJECT_OBJECT_REQUIRED'));
  });

  test('L0607 EXC.PROXY_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('PROXY_ADAPTER_UNAVAILABLE');
    expect(e.code, 'PROXY_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('PROXY_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.PROXY_ADOPTION_CONFLICT', () {
    const e = StudioException('PROXY_ADOPTION_CONFLICT');
    expect(e.code, 'PROXY_ADOPTION_CONFLICT');
    expect(e.toString(), contains('PROXY_ADOPTION_CONFLICT'));
  });

  test('L0607 EXC.PROXY_BLOB_HASH_MISMATCH', () {
    const e = StudioException('PROXY_BLOB_HASH_MISMATCH');
    expect(e.code, 'PROXY_BLOB_HASH_MISMATCH');
    expect(e.toString(), contains('PROXY_BLOB_HASH_MISMATCH'));
  });

  test('L0607 EXC.PROXY_CACHE_QUOTA', () {
    const e = StudioException('PROXY_CACHE_QUOTA');
    expect(e.code, 'PROXY_CACHE_QUOTA');
    expect(e.toString(), contains('PROXY_CACHE_QUOTA'));
  });

  test('L0607 EXC.PROXY_DISCARD_CONFIRMATION_REQUIRED', () {
    const e = StudioException('PROXY_DISCARD_CONFIRMATION_REQUIRED');
    expect(e.code, 'PROXY_DISCARD_CONFIRMATION_REQUIRED');
    expect(e.toString(), contains('PROXY_DISCARD_CONFIRMATION_REQUIRED'));
  });

  test('L0607 EXC.PROXY_DISPOSED', () {
    const e = StudioException('PROXY_DISPOSED');
    expect(e.code, 'PROXY_DISPOSED');
    expect(e.toString(), contains('PROXY_DISPOSED'));
  });

  test('L0607 EXC.PROXY_FILE_INVALID', () {
    const e = StudioException('PROXY_FILE_INVALID');
    expect(e.code, 'PROXY_FILE_INVALID');
    expect(e.toString(), contains('PROXY_FILE_INVALID'));
  });

  test('L0607 EXC.PROXY_LENGTH_MISMATCH', () {
    const e = StudioException('PROXY_LENGTH_MISMATCH');
    expect(e.code, 'PROXY_LENGTH_MISMATCH');
    expect(e.toString(), contains('PROXY_LENGTH_MISMATCH'));
  });

  test('L0607 EXC.PROXY_MANIFEST_INVALID', () {
    const e = StudioException('PROXY_MANIFEST_INVALID');
    expect(e.code, 'PROXY_MANIFEST_INVALID');
    expect(e.toString(), contains('PROXY_MANIFEST_INVALID'));
  });

  test('L0607 EXC.PROXY_MAP_HASH_MISMATCH', () {
    const e = StudioException('PROXY_MAP_HASH_MISMATCH');
    expect(e.code, 'PROXY_MAP_HASH_MISMATCH');
    expect(e.toString(), contains('PROXY_MAP_HASH_MISMATCH'));
  });

  test('L0607 EXC.PROXY_MODE_INVALID', () {
    const e = StudioException('PROXY_MODE_INVALID');
    expect(e.code, 'PROXY_MODE_INVALID');
    expect(e.toString(), contains('PROXY_MODE_INVALID'));
  });

  test('L0607 EXC.PROXY_ORPHAN_UNSAFE_ENTRY', () {
    const e = StudioException('PROXY_ORPHAN_UNSAFE_ENTRY');
    expect(e.code, 'PROXY_ORPHAN_UNSAFE_ENTRY');
    expect(e.toString(), contains('PROXY_ORPHAN_UNSAFE_ENTRY'));
  });

  test('L0607 EXC.PROXY_PROOF_INVALID', () {
    const e = StudioException('PROXY_PROOF_INVALID');
    expect(e.code, 'PROXY_PROOF_INVALID');
    expect(e.toString(), contains('PROXY_PROOF_INVALID'));
  });

  test('L0607 EXC.PROXY_PROOF_UNSAFE', () {
    const e = StudioException('PROXY_PROOF_UNSAFE');
    expect(e.code, 'PROXY_PROOF_UNSAFE');
    expect(e.toString(), contains('PROXY_PROOF_UNSAFE'));
  });

  test('L0607 EXC.PROXY_REPAIR_AUDIT_LIMIT', () {
    const e = StudioException('PROXY_REPAIR_AUDIT_LIMIT');
    expect(e.code, 'PROXY_REPAIR_AUDIT_LIMIT');
    expect(e.toString(), contains('PROXY_REPAIR_AUDIT_LIMIT'));
  });

  test('L0607 EXC.PROXY_REPAIR_AUTHORITY_INVALID', () {
    const e = StudioException('PROXY_REPAIR_AUTHORITY_INVALID');
    expect(e.code, 'PROXY_REPAIR_AUTHORITY_INVALID');
    expect(e.toString(), contains('PROXY_REPAIR_AUTHORITY_INVALID'));
  });

  test('L0607 EXC.PROXY_REPAIR_DERIVATION_MISMATCH', () {
    const e = StudioException('PROXY_REPAIR_DERIVATION_MISMATCH');
    expect(e.code, 'PROXY_REPAIR_DERIVATION_MISMATCH');
    expect(e.toString(), contains('PROXY_REPAIR_DERIVATION_MISMATCH'));
  });

  test('L0607 EXC.PROXY_REPAIR_HISTORY_LIMIT', () {
    const e = StudioException('PROXY_REPAIR_HISTORY_LIMIT');
    expect(e.code, 'PROXY_REPAIR_HISTORY_LIMIT');
    expect(e.toString(), contains('PROXY_REPAIR_HISTORY_LIMIT'));
  });

  test('L0607 EXC.PROXY_REPAIR_POSTCHECK_FAILED', () {
    const e = StudioException('PROXY_REPAIR_POSTCHECK_FAILED');
    expect(e.code, 'PROXY_REPAIR_POSTCHECK_FAILED');
    expect(e.toString(), contains('PROXY_REPAIR_POSTCHECK_FAILED'));
  });

  test('L0607 EXC.PROXY_REPAIR_SOURCE_CONFLICT', () {
    const e = StudioException('PROXY_REPAIR_SOURCE_CONFLICT');
    expect(e.code, 'PROXY_REPAIR_SOURCE_CONFLICT');
    expect(e.toString(), contains('PROXY_REPAIR_SOURCE_CONFLICT'));
  });

  test('L0607 EXC.PROXY_REPAIR_STAGE_INVALID', () {
    const e = StudioException('PROXY_REPAIR_STAGE_INVALID');
    expect(e.code, 'PROXY_REPAIR_STAGE_INVALID');
    expect(e.toString(), contains('PROXY_REPAIR_STAGE_INVALID'));
  });

  test('L0607 EXC.PROXY_REPAIR_TARGET_LIMIT', () {
    const e = StudioException('PROXY_REPAIR_TARGET_LIMIT');
    expect(e.code, 'PROXY_REPAIR_TARGET_LIMIT');
    expect(e.toString(), contains('PROXY_REPAIR_TARGET_LIMIT'));
  });

  test('L0607 EXC.PROXY_REPAIR_UNKNOWN_OWNER', () {
    const e = StudioException('PROXY_REPAIR_UNKNOWN_OWNER');
    expect(e.code, 'PROXY_REPAIR_UNKNOWN_OWNER');
    expect(e.toString(), contains('PROXY_REPAIR_UNKNOWN_OWNER'));
  });

  test('L0607 EXC.PROXY_RESOURCE_UNREFERENCED', () {
    const e = StudioException('PROXY_RESOURCE_UNREFERENCED');
    expect(e.code, 'PROXY_RESOURCE_UNREFERENCED');
    expect(e.toString(), contains('PROXY_RESOURCE_UNREFERENCED'));
  });

  test('L0607 EXC.PROXY_SOURCE_FACTS_MISMATCH', () {
    const e = StudioException('PROXY_SOURCE_FACTS_MISMATCH');
    expect(e.code, 'PROXY_SOURCE_FACTS_MISMATCH');
    expect(e.toString(), contains('PROXY_SOURCE_FACTS_MISMATCH'));
  });

  test('L0607 EXC.PROXY_SOURCE_MISMATCH', () {
    const e = StudioException('PROXY_SOURCE_MISMATCH');
    expect(e.code, 'PROXY_SOURCE_MISMATCH');
    expect(e.toString(), contains('PROXY_SOURCE_MISMATCH'));
  });

  test('L0607 EXC.PROXY_STAGE_INVALID', () {
    const e = StudioException('PROXY_STAGE_INVALID');
    expect(e.code, 'PROXY_STAGE_INVALID');
    expect(e.toString(), contains('PROXY_STAGE_INVALID'));
  });

  test('L0607 EXC.PROXY_TIME_OUT_OF_RANGE', () {
    const e = StudioException('PROXY_TIME_OUT_OF_RANGE');
    expect(e.code, 'PROXY_TIME_OUT_OF_RANGE');
    expect(e.toString(), contains('PROXY_TIME_OUT_OF_RANGE'));
  });

  test('L0607 EXC.PUBLISH_DURABILITY_UNKNOWN', () {
    const e = StudioException('PUBLISH_DURABILITY_UNKNOWN');
    expect(e.code, 'PUBLISH_DURABILITY_UNKNOWN');
    expect(e.toString(), contains('PUBLISH_DURABILITY_UNKNOWN'));
  });

  test('L0607 EXC.RASTER_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('RASTER_ADAPTER_UNAVAILABLE');
    expect(e.code, 'RASTER_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('RASTER_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.RECOVERY_CHOICE_INVALID', () {
    const e = StudioException('RECOVERY_CHOICE_INVALID');
    expect(e.code, 'RECOVERY_CHOICE_INVALID');
    expect(e.toString(), contains('RECOVERY_CHOICE_INVALID'));
  });

  test('L0607 EXC.RECOVERY_EXPLICIT_CONSENT_REQUIRED', () {
    const e = StudioException('RECOVERY_EXPLICIT_CONSENT_REQUIRED');
    expect(e.code, 'RECOVERY_EXPLICIT_CONSENT_REQUIRED');
    expect(e.toString(), contains('RECOVERY_EXPLICIT_CONSENT_REQUIRED'));
  });

  test('L0607 EXC.RECOVERY_INTEGRITY', () {
    const e = StudioException('RECOVERY_INTEGRITY');
    expect(e.code, 'RECOVERY_INTEGRITY');
    expect(e.toString(), contains('RECOVERY_INTEGRITY'));
  });

  test('L0607 EXC.RECOVERY_NOT_REGISTERED', () {
    const e = StudioException('RECOVERY_NOT_REGISTERED');
    expect(e.code, 'RECOVERY_NOT_REGISTERED');
    expect(e.toString(), contains('RECOVERY_NOT_REGISTERED'));
  });

  test('L0607 EXC.REF_CYCLE', () {
    const e = StudioException('REF_CYCLE');
    expect(e.code, 'REF_CYCLE');
    expect(e.toString(), contains('REF_CYCLE'));
  });

  test('L0607 EXC.REF_DEPTH_LIMIT', () {
    const e = StudioException('REF_DEPTH_LIMIT');
    expect(e.code, 'REF_DEPTH_LIMIT');
    expect(e.toString(), contains('REF_DEPTH_LIMIT'));
  });

  test('L0607 EXC.REGULAR_JSON_FILE_REQUIRED', () {
    const e = StudioException('REGULAR_JSON_FILE_REQUIRED');
    expect(e.code, 'REGULAR_JSON_FILE_REQUIRED');
    expect(e.toString(), contains('REGULAR_JSON_FILE_REQUIRED'));
  });

  test('L0607 EXC.RELINK_HASH_MISMATCH', () {
    const e = StudioException('RELINK_HASH_MISMATCH');
    expect(e.code, 'RELINK_HASH_MISMATCH');
    expect(e.toString(), contains('RELINK_HASH_MISMATCH'));
  });

  test('L0607 EXC.REOPEN_HASH_MISMATCH', () {
    const e = StudioException('REOPEN_HASH_MISMATCH');
    expect(e.code, 'REOPEN_HASH_MISMATCH');
    expect(e.toString(), contains('REOPEN_HASH_MISMATCH'));
  });

  test('L0607 EXC.RESOURCE_CLOSURE_NOT_QUALIFIED', () {
    const e = StudioException('RESOURCE_CLOSURE_NOT_QUALIFIED');
    expect(e.code, 'RESOURCE_CLOSURE_NOT_QUALIFIED');
    expect(e.toString(), contains('RESOURCE_CLOSURE_NOT_QUALIFIED'));
  });

  test('L0607 EXC.RESOURCE_EFFECT_QUALIFICATION_LIMIT', () {
    const e = StudioException('RESOURCE_EFFECT_QUALIFICATION_LIMIT');
    expect(e.code, 'RESOURCE_EFFECT_QUALIFICATION_LIMIT');
    expect(e.toString(), contains('RESOURCE_EFFECT_QUALIFICATION_LIMIT'));
  });

  test('L0607 EXC.RESOURCE_FORK_PROFILE_NOT_IMPLEMENTED', () {
    const e = StudioException('RESOURCE_FORK_PROFILE_NOT_IMPLEMENTED');
    expect(e.code, 'RESOURCE_FORK_PROFILE_NOT_IMPLEMENTED');
    expect(e.toString(), contains('RESOURCE_FORK_PROFILE_NOT_IMPLEMENTED'));
  });

  test('L0607 EXC.RESOURCE_FORK_REFERENCE_UNREGISTERED', () {
    const e = StudioException('RESOURCE_FORK_REFERENCE_UNREGISTERED');
    expect(e.code, 'RESOURCE_FORK_REFERENCE_UNREGISTERED');
    expect(e.toString(), contains('RESOURCE_FORK_REFERENCE_UNREGISTERED'));
  });

  test('L0607 EXC.RESOURCE_IMPORT_BUSY', () {
    const e = StudioException('RESOURCE_IMPORT_BUSY');
    expect(e.code, 'RESOURCE_IMPORT_BUSY');
    expect(e.toString(), contains('RESOURCE_IMPORT_BUSY'));
  });

  test('L0607 EXC.RESOURCE_IMPORT_DURATION_LIMIT', () {
    const e = StudioException('RESOURCE_IMPORT_DURATION_LIMIT');
    expect(e.code, 'RESOURCE_IMPORT_DURATION_LIMIT');
    expect(e.toString(), contains('RESOURCE_IMPORT_DURATION_LIMIT'));
  });

  test('L0607 EXC.RESOURCE_LIMIT', () {
    const e = StudioException('RESOURCE_LIMIT');
    expect(e.code, 'RESOURCE_LIMIT');
    expect(e.toString(), contains('RESOURCE_LIMIT'));
  });

  test('L0607 EXC.RETAINED_CLOSURE_LIMIT', () {
    const e = StudioException('RETAINED_CLOSURE_LIMIT');
    expect(e.code, 'RETAINED_CLOSURE_LIMIT');
    expect(e.toString(), contains('RETAINED_CLOSURE_LIMIT'));
  });

  test('L0607 EXC.RETAINED_ORIGIN_MISMATCH', () {
    const e = StudioException('RETAINED_ORIGIN_MISMATCH');
    expect(e.code, 'RETAINED_ORIGIN_MISMATCH');
    expect(e.toString(), contains('RETAINED_ORIGIN_MISMATCH'));
  });

  test('L0607 EXC.RETAINED_SNAPSHOT_INVALID', () {
    const e = StudioException('RETAINED_SNAPSHOT_INVALID');
    expect(e.code, 'RETAINED_SNAPSHOT_INVALID');
    expect(e.toString(), contains('RETAINED_SNAPSHOT_INVALID'));
  });

  test('L0607 EXC.RETENTION_HISTORY_LIMIT', () {
    const e = StudioException('RETENTION_HISTORY_LIMIT');
    expect(e.code, 'RETENTION_HISTORY_LIMIT');
    expect(e.toString(), contains('RETENTION_HISTORY_LIMIT'));
  });

  test('L0607 EXC.RETIME_RENDER_NOT_IMPLEMENTED', () {
    const e = StudioException('RETIME_RENDER_NOT_IMPLEMENTED');
    expect(e.code, 'RETIME_RENDER_NOT_IMPLEMENTED');
    expect(e.toString(), contains('RETIME_RENDER_NOT_IMPLEMENTED'));
  });

  test('L0607 EXC.REVISION_OVERFLOW', () {
    const e = StudioException('REVISION_OVERFLOW');
    expect(e.code, 'REVISION_OVERFLOW');
    expect(e.toString(), contains('REVISION_OVERFLOW'));
  });

  test('L0607 EXC.RIGHTS_OUTPUT_BLOCKED', () {
    const e = StudioException('RIGHTS_OUTPUT_BLOCKED');
    expect(e.code, 'RIGHTS_OUTPUT_BLOCKED');
    expect(e.toString(), contains('RIGHTS_OUTPUT_BLOCKED'));
  });

  test('L0607 EXC.RIGHTS_OUTPUT_REVIEW_REQUIRED', () {
    const e = StudioException('RIGHTS_OUTPUT_REVIEW_REQUIRED');
    expect(e.code, 'RIGHTS_OUTPUT_REVIEW_REQUIRED');
    expect(e.toString(), contains('RIGHTS_OUTPUT_REVIEW_REQUIRED'));
  });

  test('L0607 EXC.RIGHTS_REFERENCE_MISMATCH', () {
    const e = StudioException('RIGHTS_REFERENCE_MISMATCH');
    expect(e.code, 'RIGHTS_REFERENCE_MISMATCH');
    expect(e.toString(), contains('RIGHTS_REFERENCE_MISMATCH'));
  });

  test('L0607 EXC.ROTATION_POLICY_REQUIRED', () {
    const e = StudioException('ROTATION_POLICY_REQUIRED');
    expect(e.code, 'ROTATION_POLICY_REQUIRED');
    expect(e.toString(), contains('ROTATION_POLICY_REQUIRED'));
  });

  test('L0607 EXC.RTC_BACKPRESSURE', () {
    const e = StudioException('RTC_BACKPRESSURE');
    expect(e.code, 'RTC_BACKPRESSURE');
    expect(e.toString(), contains('RTC_BACKPRESSURE'));
  });

  test('L0607 EXC.RTC_CLOSED', () {
    const e = StudioException('RTC_CLOSED');
    expect(e.code, 'RTC_CLOSED');
    expect(e.toString(), contains('RTC_CLOSED'));
  });

  test('L0607 EXC.RTC_DIRECT_CANDIDATES_UNAVAILABLE', () {
    const e = StudioException('RTC_DIRECT_CANDIDATES_UNAVAILABLE');
    expect(e.code, 'RTC_DIRECT_CANDIDATES_UNAVAILABLE');
    expect(e.toString(), contains('RTC_DIRECT_CANDIDATES_UNAVAILABLE'));
  });

  test('L0607 EXC.RTC_DIRECT_ONLY_REQUIRED', () {
    const e = StudioException('RTC_DIRECT_ONLY_REQUIRED');
    expect(e.code, 'RTC_DIRECT_ONLY_REQUIRED');
    expect(e.toString(), contains('RTC_DIRECT_ONLY_REQUIRED'));
  });

  test('L0607 EXC.RTC_FINGERPRINT_INVALID', () {
    const e = StudioException('RTC_FINGERPRINT_INVALID');
    expect(e.code, 'RTC_FINGERPRINT_INVALID');
    expect(e.toString(), contains('RTC_FINGERPRINT_INVALID'));
  });

  test('L0607 EXC.RTC_FINGERPRINT_MISMATCH', () {
    const e = StudioException('RTC_FINGERPRINT_MISMATCH');
    expect(e.code, 'RTC_FINGERPRINT_MISMATCH');
    expect(e.toString(), contains('RTC_FINGERPRINT_MISMATCH'));
  });

  test('L0607 EXC.RTC_FRAME_LIMIT', () {
    const e = StudioException('RTC_FRAME_LIMIT');
    expect(e.code, 'RTC_FRAME_LIMIT');
    expect(e.toString(), contains('RTC_FRAME_LIMIT'));
  });

  test('L0607 EXC.RTC_ICE_DIRECT_UNREACHABLE', () {
    const e = StudioException('RTC_ICE_DIRECT_UNREACHABLE');
    expect(e.code, 'RTC_ICE_DIRECT_UNREACHABLE');
    expect(e.toString(), contains('RTC_ICE_DIRECT_UNREACHABLE'));
  });

  test('L0607 EXC.RTC_IDENTITY_EXPIRED', () {
    const e = StudioException('RTC_IDENTITY_EXPIRED');
    expect(e.code, 'RTC_IDENTITY_EXPIRED');
    expect(e.toString(), contains('RTC_IDENTITY_EXPIRED'));
  });

  test('L0607 EXC.RTC_IDENTITY_STORAGE_BLOCKED', () {
    const e = StudioException('RTC_IDENTITY_STORAGE_BLOCKED');
    expect(e.code, 'RTC_IDENTITY_STORAGE_BLOCKED');
    expect(e.toString(), contains('RTC_IDENTITY_STORAGE_BLOCKED'));
  });

  test('L0607 EXC.RTC_IDENTITY_STORAGE_FAILED', () {
    const e = StudioException('RTC_IDENTITY_STORAGE_FAILED');
    expect(e.code, 'RTC_IDENTITY_STORAGE_FAILED');
    expect(e.toString(), contains('RTC_IDENTITY_STORAGE_FAILED'));
  });

  test('L0607 EXC.RTC_NOT_AUTHORIZED', () {
    const e = StudioException('RTC_NOT_AUTHORIZED');
    expect(e.code, 'RTC_NOT_AUTHORIZED');
    expect(e.toString(), contains('RTC_NOT_AUTHORIZED'));
  });

  test('L0607 EXC.RTC_PROTOCOL', () {
    const e = StudioException('RTC_PROTOCOL');
    expect(e.code, 'RTC_PROTOCOL');
    expect(e.toString(), contains('RTC_PROTOCOL'));
  });

  test('L0607 EXC.RTC_QUEUE_LIMIT', () {
    const e = StudioException('RTC_QUEUE_LIMIT');
    expect(e.code, 'RTC_QUEUE_LIMIT');
    expect(e.toString(), contains('RTC_QUEUE_LIMIT'));
  });

  test('L0607 EXC.RTC_REQUEST_BUSY', () {
    const e = StudioException('RTC_REQUEST_BUSY');
    expect(e.code, 'RTC_REQUEST_BUSY');
    expect(e.toString(), contains('RTC_REQUEST_BUSY'));
  });

  test('L0607 EXC.RTC_SDP_LIMIT', () {
    const e = StudioException('RTC_SDP_LIMIT');
    expect(e.code, 'RTC_SDP_LIMIT');
    expect(e.toString(), contains('RTC_SDP_LIMIT'));
  });

  test('L0607 EXC.RTC_SHA256_UNAVAILABLE', () {
    const e = StudioException('RTC_SHA256_UNAVAILABLE');
    expect(e.code, 'RTC_SHA256_UNAVAILABLE');
    expect(e.toString(), contains('RTC_SHA256_UNAVAILABLE'));
  });

  test('L0607 EXC.RTC_SIGNALING_STATE', () {
    const e = StudioException('RTC_SIGNALING_STATE');
    expect(e.code, 'RTC_SIGNALING_STATE');
    expect(e.toString(), contains('RTC_SIGNALING_STATE'));
  });

  test('L0607 EXC.RUNTIME_PIN_MISMATCH', () {
    const e = StudioException('RUNTIME_PIN_MISMATCH');
    expect(e.code, 'RUNTIME_PIN_MISMATCH');
    expect(e.toString(), contains('RUNTIME_PIN_MISMATCH'));
  });

  test('L0607 EXC.SAVE_HASH_MISMATCH', () {
    const e = StudioException('SAVE_HASH_MISMATCH');
    expect(e.code, 'SAVE_HASH_MISMATCH');
    expect(e.toString(), contains('SAVE_HASH_MISMATCH'));
  });

  test('L0607 EXC.SAVE_IN_PROGRESS', () {
    const e = StudioException('SAVE_IN_PROGRESS');
    expect(e.code, 'SAVE_IN_PROGRESS');
    expect(e.toString(), contains('SAVE_IN_PROGRESS'));
  });

  test('L0607 EXC.SAVE_OPERATION_NOT_FOUND', () {
    const e = StudioException('SAVE_OPERATION_NOT_FOUND');
    expect(e.code, 'SAVE_OPERATION_NOT_FOUND');
    expect(e.toString(), contains('SAVE_OPERATION_NOT_FOUND'));
  });

  test('L0607 EXC.SAVE_PLAN_STALE', () {
    const e = StudioException('SAVE_PLAN_STALE');
    expect(e.code, 'SAVE_PLAN_STALE');
    expect(e.toString(), contains('SAVE_PLAN_STALE'));
  });

  test('L0607 EXC.SAVE_RECONCILIATION_REQUIRED', () {
    const e = StudioException('SAVE_RECONCILIATION_REQUIRED');
    expect(e.code, 'SAVE_RECONCILIATION_REQUIRED');
    expect(e.toString(), contains('SAVE_RECONCILIATION_REQUIRED'));
  });

  test('L0607 EXC.SAVE_STATE_CONFLICT', () {
    const e = StudioException('SAVE_STATE_CONFLICT');
    expect(e.code, 'SAVE_STATE_CONFLICT');
    expect(e.toString(), contains('SAVE_STATE_CONFLICT'));
  });

  test('L0607 EXC.SESSION_ALREADY_LISTENING', () {
    const e = StudioException('SESSION_ALREADY_LISTENING');
    expect(e.code, 'SESSION_ALREADY_LISTENING');
    expect(e.toString(), contains('SESSION_ALREADY_LISTENING'));
  });

  test('L0607 EXC.SESSION_ARCHIVED', () {
    const e = StudioException('SESSION_ARCHIVED');
    expect(e.code, 'SESSION_ARCHIVED');
    expect(e.toString(), contains('SESSION_ARCHIVED'));
  });

  test('L0607 EXC.SESSION_CLOSED', () {
    const e = StudioException('SESSION_CLOSED');
    expect(e.code, 'SESSION_CLOSED');
    expect(e.toString(), contains('SESSION_CLOSED'));
  });

  test('L0607 EXC.SESSION_CLOSE_BEFORE_RECOVERY', () {
    const e = StudioException('SESSION_CLOSE_BEFORE_RECOVERY');
    expect(e.code, 'SESSION_CLOSE_BEFORE_RECOVERY');
    expect(e.toString(), contains('SESSION_CLOSE_BEFORE_RECOVERY'));
  });

  test('L0607 EXC.SESSION_METADATA_LIMIT', () {
    const e = StudioException('SESSION_METADATA_LIMIT');
    expect(e.code, 'SESSION_METADATA_LIMIT');
    expect(e.toString(), contains('SESSION_METADATA_LIMIT'));
  });

  test('L0607 EXC.SESSION_NOT_STARTED', () {
    const e = StudioException('SESSION_NOT_STARTED');
    expect(e.code, 'SESSION_NOT_STARTED');
    expect(e.toString(), contains('SESSION_NOT_STARTED'));
  });

  test('L0607 EXC.SESSION_PAIRING_ALREADY_FIXED', () {
    const e = StudioException('SESSION_PAIRING_ALREADY_FIXED');
    expect(e.code, 'SESSION_PAIRING_ALREADY_FIXED');
    expect(e.toString(), contains('SESSION_PAIRING_ALREADY_FIXED'));
  });

  test('L0607 EXC.SKILL_IMPORT_POLICY', () {
    const e = StudioException('SKILL_IMPORT_POLICY');
    expect(e.code, 'SKILL_IMPORT_POLICY');
    expect(e.toString(), contains('SKILL_IMPORT_POLICY'));
  });

  test('L0607 EXC.SNAP_FRAME_INVALID', () {
    const e = StudioException('SNAP_FRAME_INVALID');
    expect(e.code, 'SNAP_FRAME_INVALID');
    expect(e.toString(), contains('SNAP_FRAME_INVALID'));
  });

  test('L0607 EXC.SNAP_NUMBER_INVALID', () {
    const e = StudioException('SNAP_NUMBER_INVALID');
    expect(e.code, 'SNAP_NUMBER_INVALID');
    expect(e.toString(), contains('SNAP_NUMBER_INVALID'));
  });

  test('L0607 EXC.SOURCE_CHANGED_DURING_IMPORT', () {
    const e = StudioException('SOURCE_CHANGED_DURING_IMPORT');
    expect(e.code, 'SOURCE_CHANGED_DURING_IMPORT');
    expect(e.toString(), contains('SOURCE_CHANGED_DURING_IMPORT'));
  });

  test('L0607 EXC.SPLIT_BOUNDARY', () {
    const e = StudioException('SPLIT_BOUNDARY');
    expect(e.code, 'SPLIT_BOUNDARY');
    expect(e.toString(), contains('SPLIT_BOUNDARY'));
  });

  test('L0607 EXC.SQLITE_RUNTIME_NOT_APPROVED', () {
    const e = StudioException('SQLITE_RUNTIME_NOT_APPROVED');
    expect(e.code, 'SQLITE_RUNTIME_NOT_APPROVED');
    expect(e.toString(), contains('SQLITE_RUNTIME_NOT_APPROVED'));
  });

  test('L0607 EXC.STORAGE_INVENTORY_LIMIT', () {
    const e = StudioException('STORAGE_INVENTORY_LIMIT');
    expect(e.code, 'STORAGE_INVENTORY_LIMIT');
    expect(e.toString(), contains('STORAGE_INVENTORY_LIMIT'));
  });

  test('L0607 EXC.STORAGE_POLICY_CONFIRMATION_REQUIRED', () {
    const e = StudioException('STORAGE_POLICY_CONFIRMATION_REQUIRED');
    expect(e.code, 'STORAGE_POLICY_CONFIRMATION_REQUIRED');
    expect(e.toString(), contains('STORAGE_POLICY_CONFIRMATION_REQUIRED'));
  });

  test('L0607 EXC.SUBTITLE_BLANK_LINE_UNREPRESENTABLE', () {
    const e = StudioException('SUBTITLE_BLANK_LINE_UNREPRESENTABLE');
    expect(e.code, 'SUBTITLE_BLANK_LINE_UNREPRESENTABLE');
    expect(e.toString(), contains('SUBTITLE_BLANK_LINE_UNREPRESENTABLE'));
  });

  test('L0607 EXC.SUBTITLE_CUE_INVALID', () {
    const e = StudioException('SUBTITLE_CUE_INVALID');
    expect(e.code, 'SUBTITLE_CUE_INVALID');
    expect(e.toString(), contains('SUBTITLE_CUE_INVALID'));
  });

  test('L0607 EXC.SUBTITLE_TIMECODE_RANGE', () {
    const e = StudioException('SUBTITLE_TIMECODE_RANGE');
    expect(e.code, 'SUBTITLE_TIMECODE_RANGE');
    expect(e.toString(), contains('SUBTITLE_TIMECODE_RANGE'));
  });

  test('L0607 EXC.SYMLINK_REFUSED', () {
    const e = StudioException('SYMLINK_REFUSED');
    expect(e.code, 'SYMLINK_REFUSED');
    expect(e.toString(), contains('SYMLINK_REFUSED'));
  });

  test('L0607 EXC.TARGET_VERSION_CONFLICT', () {
    const e = StudioException('TARGET_VERSION_CONFLICT');
    expect(e.code, 'TARGET_VERSION_CONFLICT');
    expect(e.toString(), contains('TARGET_VERSION_CONFLICT'));
  });

  test('L0607 EXC.TASK_ATTEMPTS_EXHAUSTED', () {
    const e = StudioException('TASK_ATTEMPTS_EXHAUSTED');
    expect(e.code, 'TASK_ATTEMPTS_EXHAUSTED');
    expect(e.toString(), contains('TASK_ATTEMPTS_EXHAUSTED'));
  });

  test('L0607 EXC.TASK_CANCELLED', () {
    const e = StudioException('TASK_CANCELLED');
    expect(e.code, 'TASK_CANCELLED');
    expect(e.toString(), contains('TASK_CANCELLED'));
  });

  test('L0607 EXC.TEXT_STYLE_INVALID', () {
    const e = StudioException('TEXT_STYLE_INVALID');
    expect(e.code, 'TEXT_STYLE_INVALID');
    expect(e.toString(), contains('TEXT_STYLE_INVALID'));
  });

  test('L0607 EXC.TIMELINE_BACKGROUND_UNSUPPORTED', () {
    const e = StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');
    expect(e.code, 'TIMELINE_BACKGROUND_UNSUPPORTED');
    expect(e.toString(), contains('TIMELINE_BACKGROUND_UNSUPPORTED'));
  });

  test('L0607 EXC.TIMELINE_FRAME_GRID_UNSUPPORTED', () {
    const e = StudioException('TIMELINE_FRAME_GRID_UNSUPPORTED');
    expect(e.code, 'TIMELINE_FRAME_GRID_UNSUPPORTED');
    expect(e.toString(), contains('TIMELINE_FRAME_GRID_UNSUPPORTED'));
  });

  test('L0607 EXC.TIMELINE_FRAME_STALE', () {
    const e = StudioException('TIMELINE_FRAME_STALE');
    expect(e.code, 'TIMELINE_FRAME_STALE');
    expect(e.toString(), contains('TIMELINE_FRAME_STALE'));
  });

  test('L0607 EXC.TIMELINE_IMAGE_DECODE_TIMEOUT', () {
    const e = StudioException('TIMELINE_IMAGE_DECODE_TIMEOUT');
    expect(e.code, 'TIMELINE_IMAGE_DECODE_TIMEOUT');
    expect(e.toString(), contains('TIMELINE_IMAGE_DECODE_TIMEOUT'));
  });

  test('L0607 EXC.TIMELINE_PIXEL_ASPECT_UNSUPPORTED', () {
    const e = StudioException('TIMELINE_PIXEL_ASPECT_UNSUPPORTED');
    expect(e.code, 'TIMELINE_PIXEL_ASPECT_UNSUPPORTED');
    expect(e.toString(), contains('TIMELINE_PIXEL_ASPECT_UNSUPPORTED'));
  });

  test('L0607 EXC.TIMELINE_PROXY_REQUIRED', () {
    const e = StudioException('TIMELINE_PROXY_REQUIRED');
    expect(e.code, 'TIMELINE_PROXY_REQUIRED');
    expect(e.toString(), contains('TIMELINE_PROXY_REQUIRED'));
  });

  test('L0607 EXC.TIME_DIVIDE_BY_ZERO', () {
    const e = StudioException('TIME_DIVIDE_BY_ZERO');
    expect(e.code, 'TIME_DIVIDE_BY_ZERO');
    expect(e.toString(), contains('TIME_DIVIDE_BY_ZERO'));
  });

  test('L0607 EXC.TIME_NON_CANONICAL', () {
    const e = StudioException('TIME_NON_CANONICAL');
    expect(e.code, 'TIME_NON_CANONICAL');
    expect(e.toString(), contains('TIME_NON_CANONICAL'));
  });

  test('L0607 EXC.TRACK_KIND_MISMATCH', () {
    const e = StudioException('TRACK_KIND_MISMATCH');
    expect(e.code, 'TRACK_KIND_MISMATCH');
    expect(e.toString(), contains('TRACK_KIND_MISMATCH'));
  });

  test('L0607 EXC.TRANSFORM_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('TRANSFORM_ADAPTER_UNAVAILABLE');
    expect(e.code, 'TRANSFORM_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('TRANSFORM_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.TRANSFORM_SCHEDULE_RANGE', () {
    const e = StudioException('TRANSFORM_SCHEDULE_RANGE');
    expect(e.code, 'TRANSFORM_SCHEDULE_RANGE');
    expect(e.toString(), contains('TRANSFORM_SCHEDULE_RANGE'));
  });

  test('L0607 EXC.TRANSITION_NOT_ON_FRAME', () {
    const e = StudioException('TRANSITION_NOT_ON_FRAME');
    expect(e.code, 'TRANSITION_NOT_ON_FRAME');
    expect(e.toString(), contains('TRANSITION_NOT_ON_FRAME'));
  });

  test('L0607 EXC.TRANSITION_PROFILE_UNSUPPORTED', () {
    const e = StudioException('TRANSITION_PROFILE_UNSUPPORTED');
    expect(e.code, 'TRANSITION_PROFILE_UNSUPPORTED');
    expect(e.toString(), contains('TRANSITION_PROFILE_UNSUPPORTED'));
  });

  test('L0607 EXC.TRANSITION_RANGE', () {
    const e = StudioException('TRANSITION_RANGE');
    expect(e.code, 'TRANSITION_RANGE');
    expect(e.toString(), contains('TRANSITION_RANGE'));
  });

  test('L0607 EXC.UNSUPPORTED', () {
    const e = StudioException('UNSUPPORTED');
    expect(e.code, 'UNSUPPORTED');
    expect(e.toString(), contains('UNSUPPORTED'));
  });

  test('L0607 EXC.UNSUPPORTED_COLLISION_POLICY', () {
    const e = StudioException('UNSUPPORTED_COLLISION_POLICY');
    expect(e.code, 'UNSUPPORTED_COLLISION_POLICY');
    expect(e.toString(), contains('UNSUPPORTED_COLLISION_POLICY'));
  });

  test('L0607 EXC.UNSUPPORTED_LIBRARY_WORKSPACE', () {
    const e = StudioException('UNSUPPORTED_LIBRARY_WORKSPACE');
    expect(e.code, 'UNSUPPORTED_LIBRARY_WORKSPACE');
    expect(e.toString(), contains('UNSUPPORTED_LIBRARY_WORKSPACE'));
  });

  test('L0607 EXC.VERSION_OVERFLOW', () {
    const e = StudioException('VERSION_OVERFLOW');
    expect(e.code, 'VERSION_OVERFLOW');
    expect(e.toString(), contains('VERSION_OVERFLOW'));
  });

  test('L0607 EXC.VFR_RENDER_NOT_VALIDATED', () {
    const e = StudioException('VFR_RENDER_NOT_VALIDATED');
    expect(e.code, 'VFR_RENDER_NOT_VALIDATED');
    expect(e.toString(), contains('VFR_RENDER_NOT_VALIDATED'));
  });

  test('L0607 EXC.VIDEO_STREAM_REQUIRED', () {
    const e = StudioException('VIDEO_STREAM_REQUIRED');
    expect(e.code, 'VIDEO_STREAM_REQUIRED');
    expect(e.toString(), contains('VIDEO_STREAM_REQUIRED'));
  });

  test('L0607 EXC.WEB_MEDIA_ADAPTER_UNAVAILABLE', () {
    const e = StudioException('WEB_MEDIA_ADAPTER_UNAVAILABLE');
    expect(e.code, 'WEB_MEDIA_ADAPTER_UNAVAILABLE');
    expect(e.toString(), contains('WEB_MEDIA_ADAPTER_UNAVAILABLE'));
  });

  test('L0607 EXC.WEB_METADATA_LIMIT', () {
    const e = StudioException('WEB_METADATA_LIMIT');
    expect(e.code, 'WEB_METADATA_LIMIT');
    expect(e.toString(), contains('WEB_METADATA_LIMIT'));
  });

  test('L0607 EXC.WEB_PEER_INTEGRITY', () {
    const e = StudioException('WEB_PEER_INTEGRITY');
    expect(e.code, 'WEB_PEER_INTEGRITY');
    expect(e.toString(), contains('WEB_PEER_INTEGRITY'));
  });

  test('L0607 EXC.WEB_PEER_STORAGE_LIMIT', () {
    const e = StudioException('WEB_PEER_STORAGE_LIMIT');
    expect(e.code, 'WEB_PEER_STORAGE_LIMIT');
    expect(e.toString(), contains('WEB_PEER_STORAGE_LIMIT'));
  });

  test('L0607 EXC.WEB_PROJECT_RESOURCE_LIMIT', () {
    const e = StudioException('WEB_PROJECT_RESOURCE_LIMIT');
    expect(e.code, 'WEB_PROJECT_RESOURCE_LIMIT');
    expect(e.toString(), contains('WEB_PROJECT_RESOURCE_LIMIT'));
  });

  test('L0607 EXC.WEB_RECEIPT_RETENTION_LIMIT', () {
    const e = StudioException('WEB_RECEIPT_RETENTION_LIMIT');
    expect(e.code, 'WEB_RECEIPT_RETENTION_LIMIT');
    expect(e.toString(), contains('WEB_RECEIPT_RETENTION_LIMIT'));
  });

  test('L0607 EXC.WEB_SESSION_RETENTION_LIMIT', () {
    const e = StudioException('WEB_SESSION_RETENTION_LIMIT');
    expect(e.code, 'WEB_SESSION_RETENTION_LIMIT');
    expect(e.toString(), contains('WEB_SESSION_RETENTION_LIMIT'));
  });

  test('L0607 EXC.WEB_SESSION_SUSPENDED', () {
    const e = StudioException('WEB_SESSION_SUSPENDED');
    expect(e.code, 'WEB_SESSION_SUSPENDED');
    expect(e.toString(), contains('WEB_SESSION_SUSPENDED'));
  });

  test('L0607 EXC.WEB_STORAGE_BLOCKED', () {
    const e = StudioException('WEB_STORAGE_BLOCKED');
    expect(e.code, 'WEB_STORAGE_BLOCKED');
    expect(e.toString(), contains('WEB_STORAGE_BLOCKED'));
  });

  test('L0607 EXC.WEB_STORAGE_INTEGRITY', () {
    const e = StudioException('WEB_STORAGE_INTEGRITY');
    expect(e.code, 'WEB_STORAGE_INTEGRITY');
    expect(e.toString(), contains('WEB_STORAGE_INTEGRITY'));
  });

  test('L0607 EXC.WEB_STORAGE_OPEN_FAILED', () {
    const e = StudioException('WEB_STORAGE_OPEN_FAILED');
    expect(e.code, 'WEB_STORAGE_OPEN_FAILED');
    expect(e.toString(), contains('WEB_STORAGE_OPEN_FAILED'));
  });

  test('L0607 EXC.WEB_STORAGE_READ_FAILED', () {
    const e = StudioException('WEB_STORAGE_READ_FAILED');
    expect(e.code, 'WEB_STORAGE_READ_FAILED');
    expect(e.toString(), contains('WEB_STORAGE_READ_FAILED'));
  });

  test('L0607 EXC.WEB_STORAGE_TRANSACTION_FAILED', () {
    const e = StudioException('WEB_STORAGE_TRANSACTION_FAILED');
    expect(e.code, 'WEB_STORAGE_TRANSACTION_FAILED');
    expect(e.toString(), contains('WEB_STORAGE_TRANSACTION_FAILED'));
  });

  test('L0607 EXC.WFPEAK_SOURCE_MISMATCH', () {
    const e = StudioException('WFPEAK_SOURCE_MISMATCH');
    expect(e.code, 'WFPEAK_SOURCE_MISMATCH');
    expect(e.toString(), contains('WFPEAK_SOURCE_MISMATCH'));
  });

  test('L0607 EXC.WORKSPACE_CLOSED', () {
    const e = StudioException('WORKSPACE_CLOSED');
    expect(e.code, 'WORKSPACE_CLOSED');
    expect(e.toString(), contains('WORKSPACE_CLOSED'));
  });

}
