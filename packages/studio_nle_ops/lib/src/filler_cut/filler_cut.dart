/// Phase 22.02 filler-word / disfluency cut planner contracts,
/// suppression records, and the FFmpeg `trim` / `atrim` / `concat`
/// command compiler.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals.
///
/// The planner consumes caller-supplied word-level timestamps and
/// compiles a deterministic [FillerCutPlan]. It does not run FFmpeg,
/// does not invent ASR, and does not fill room tone (Increment 22.01).
///
/// Public type names ([FillerRippleCutInterval], [FillerCutPlanner],
/// [FillerCutWordTimestamp]) are chosen so they do not collide with
/// `studio_document`'s `RippleDeleteInterval` / `TextBasedEditEngine` /
/// `WordLevelCaptionBinding`, or with `silence_jump_cut`'s
/// `FillerWordRegion`.
library;

export 'filler_cut_config.dart'
    hide
        alignTimestampMsAtOrAfter,
        alignTimestampMsAtOrBefore,
        alignTimestampMsToFps,
        canonicalizeFps,
        frameIndexAtMs,
        timestampMsAtFrame;
export 'filler_cut_models.dart';
export 'filler_cut_plan.dart';
export 'filler_cut_planner.dart';
