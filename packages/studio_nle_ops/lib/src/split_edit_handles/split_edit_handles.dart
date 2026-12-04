/// Phase 24.01 dialogue-driven J/L-cut handle planner contracts,
/// suppression records, payloads for the existing `SplitEditJLCutOp`,
/// and the FFmpeg `trim` / `atrim` / `concat` / `acrossfade` command
/// compiler.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals.
///
/// This module only plans J-cut / L-cut audio handles. It can emit
/// payloads that can be passed to the existing `SplitEditJLCutOp`,
/// but it does not re-declare that op, does not subclass `NleOp`, and
/// does not replace the manual apply path in `editorial_apply.dart`.
/// It never invents ASR when word-level timestamps are missing.
///
/// Public type names ([SplitEditHandlePlanner], [SplitEditHandlePlan],
/// [PlannedSplitEditHandle], [SplitEditJlCutOpPayload],
/// [SplitEditHandleKind]) are chosen so they do not collide with
/// `SplitEditJLCutOp`, `AudioLeadKind`, or `DialogueCue`.
library;

export 'split_edit_handles_config.dart'
    hide
        alignTimestampMsAtOrAfter,
        alignTimestampMsAtOrBefore,
        alignTimestampMsToFps,
        canonicalizeFps,
        frameIndexAtMs,
        timestampMsAtFrame;
export 'split_edit_handles_models.dart';
export 'split_edit_handles_plan.dart';
export 'split_edit_handles_planner.dart';
