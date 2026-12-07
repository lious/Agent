/// Phase 37.01 export bake apply contracts and the pure Dart
/// validate / argv-assemble helper.
///
/// This module only validates and assembles already-baked Phase 36
/// `filter_complex` graphs for real export encode paths. It does
/// not hand-write a second set of `smartblur=` / `colorhold=` /
/// `tpad=` / `dynaudnorm=` / `apad=` semantics, does not modify
/// `ai_pipeline_render_compiler`, does not modify `freeze_hold`,
/// and never launches FFmpeg. Empty / report_only / all-skip graphs
/// are legal and mean "do not hang `-filter_complex`". Non-empty
/// video graphs must end at `[vout]`; non-empty audio graphs must
/// end at `[aout]`. Graphs that contain `stop_mode=clone`, a bare
/// `apad`, `loudnorm`, `enable=`, or unparseable pads return
/// [ExportBakeApplyIssueCode.invalidExportBakeSpec] or
/// [ExportBakeApplyIssueCode.insufficientExportBakeSpec] with empty
/// applied graphs — never a passthrough of the source as a
/// successful apply. [ExportPreset.isAudioOnly] ignores a supplied
/// video graph and records
/// [exportBakeApplyAudioOnlyIgnoredVideoNote].
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings
/// use `(1 << 53) - 1`.
///
/// Public type names ([ExportBakeApplyPlanner],
/// [ExportBakeApplyPlan], [ExportBakeApplyRequest],
/// [ExportBakeApplySpec], [ExportBakeApplyIssue],
/// [ExportBakeApplyIssueCode], [ExportBakeApplyIssueSeverity]) are
/// chosen so they do not collide with Master QC, deliverable
/// matrix, letterbox crop, privacy blur, delivery watermark,
/// delivery orientation, delivery flip, delivery photosensitivity,
/// delivery delogo, delivery fillborders, delivery scale, delivery
/// crop, delivery black pad, delivery finisher bake, freeze hold,
/// or interchange model types already exported by the package
/// barrel.
library;

export 'export_bake_apply_json.dart'
    show
        exportBakeApplyAudioOnlyIgnoredVideoNote,
        exportBakeApplyAudioTerminalPad,
        exportBakeApplyCombineFilterComplex,
        exportBakeApplyContainsForbiddenToken,
        exportBakeApplyEmitsBareApad,
        exportBakeApplyEncodeCanonicalJson,
        exportBakeApplyEndsAtTerminal,
        exportBakeApplyFilterComplexArgv,
        exportBakeApplyHasUnparseablePads,
        exportBakeApplyMaxSafeInt,
        exportBakeApplyNormalizeFilterComplex,
        exportBakeApplySchemaVersion,
        exportBakeApplyVideoTerminalPad;
export 'export_bake_apply_models.dart';
export 'export_bake_apply_plan.dart';
export 'export_bake_apply_planner.dart';
