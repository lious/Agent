/// Increment 7.03 cross-platform model runtime routing, official
/// catalog metadata, and disk-budget LRU eviction planning.
///
/// Web-safe: this library does not import the dart IO library.
/// Catalog entries are metadata only and do not bundle model weights
/// or claim that a converted inference runtime is shipped here.
library;

export 'src/cache_eviction.dart';
export 'src/canonical_json.dart';
export 'src/device_profile.dart';
export 'src/enums.dart';
export 'src/model_catalog.dart';
export 'src/model_manifest.dart';
export 'src/model_variant.dart';
export 'src/official_catalog.dart';
export 'src/platform_router.dart';
export 'src/route_decision.dart';
export 'src/validation.dart';

export 'src/download/download_chunk.dart';
export 'src/download/download_planner.dart';
export 'src/download/download_session.dart';
export 'src/download/integrity.dart';
export 'src/download/sha256.dart';
export 'src/offload/offload_coordinator.dart';

export 'src/handoff/handoff_coordinator.dart';
export 'src/handoff/handoff_enums.dart';
export 'src/handoff/job_checkpoint.dart';
export 'src/handoff/job_journal.dart';
