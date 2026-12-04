/// Phase 23.02 speaker-energy multicam auto-switch planner contracts,
/// suppressed-candidate records, and the FFmpeg `trim` / `atrim` /
/// `concat` command compiler.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals.
///
/// The planner compiles a validated [SpeakerEnergyAutoSwitchConfig]
/// plus per-angle energy envelopes into a deterministic
/// [SpeakerEnergyAutoSwitchPlan]. It does not run FFmpeg, does not
/// replace the Increment 19.01 multicam sync planner, and does not
/// replace the ADR 0427 manual switch session.
///
/// Public type names ([SpeakerEnergyAutoSwitchPlanner],
/// [SpeakerEnergyAutoSwitchPlan], [EnergyDrivenCutPoint],
/// [AutoSwitchShotSegment]) are chosen so they do not collide with
/// `MulticamSwitchPoint` / `MulticamAngleSwitcher` /
/// `MulticamSwitchSession`.
library;

export 'auto_switch_config.dart'
    hide
        alignTimestampMsAtOrAfter,
        alignTimestampMsAtOrBefore,
        alignTimestampMsToFps,
        canonicalizeFps,
        frameIndexAtMs,
        timestampMsAtFrame;
export 'auto_switch_models.dart';
export 'auto_switch_plan.dart';
export 'auto_switch_planner.dart';
