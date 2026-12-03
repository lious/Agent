/// Deterministic error codes thrown by the multicam sync planner and
/// angle switcher. Callers must branch on these codes, not message text.
const multicamSyncInvalid = 'MULTICAM_SYNC_INVALID';
const multicamSwitchOutOfRange = 'MULTICAM_SWITCH_OUT_OF_RANGE';
const multicamSwitchConflict = 'MULTICAM_SWITCH_CONFLICT';
const multicamSwitchInvalid = 'MULTICAM_SWITCH_INVALID';

/// How a finished sync plan should be graded for the quality report.
enum MulticamSyncQualityGrade { excellent, good, warning, failed }

/// Per-angle alignment status recorded on the quality report.
enum MulticamAngleSyncStatus { ok, warning, failed }
