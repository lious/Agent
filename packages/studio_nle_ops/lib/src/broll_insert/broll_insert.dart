/// Phase 21.02 dialogue-driven B-roll / insert placement planner
/// contracts, coverage statistics, and the FFmpeg `overlay` / `trim`
/// filter-graph compiler.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals.
///
/// The planner compiles a validated [BrollInsertConfig] plus dialogue
/// cues and a B-roll candidate library into a deterministic
/// [BrollInsertPlan]. It does not run FFmpeg.
///
/// Class names ([BrollInsertPlanner], [BrollInsertPlan],
/// [BrollInsertConfig]) were free in `studio_nle_ops` at the time of
/// this increment; no earlier export had to be aliased or renamed.
library;

export 'broll_insert_config.dart'
    hide
        alignTimestampMsAtOrAfter,
        alignTimestampMsAtOrBefore,
        alignTimestampMsToFps,
        canonicalizeFps,
        frameIndexAtMs,
        timestampMsAtFrame;
export 'broll_insert_models.dart';
export 'broll_insert_plan.dart';
export 'broll_insert_planner.dart';
