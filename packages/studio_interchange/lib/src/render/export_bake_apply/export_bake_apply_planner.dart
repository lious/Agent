/// Export bake apply validator / argv assembler (Increment 37.01).
///
/// Consumes Phase 36 already-baked filter graphs, validates terminal
/// pads and forbidden tokens, applies [ExportPreset.isAudioOnly]
/// ignore rules, and optionally assembles a pending
/// `-filter_complex` argv fragment list. Never launches FFmpeg and
/// never hand-writes a second set of bake filter semantics.
/// Web-safe: no dart:io.
library;

import '../export_preset.dart';
import '../render_executor.dart';
import 'export_bake_apply_json.dart';
import 'export_bake_apply_models.dart';
import 'export_bake_apply_plan.dart';

/// Pure Dart helper that validates and assembles export bake apply
/// graphs for a [RenderExecutionRequest] / [ExportBakeApplyRequest].
final class ExportBakeApplyPlanner {
  const ExportBakeApplyPlanner();

  /// Validate [request] graphs and assemble argv fragments.
  ExportBakeApplyPlan plan(ExportBakeApplyRequest request) {
    final issues = <ExportBakeApplyIssue>[];
    final video = request.videoFilterComplex;
    final audio = request.audioFilterComplex;

    _validateGraph(
      graph: video,
      stream: 'video',
      terminalPad: exportBakeApplyVideoTerminalPad,
      issues: issues,
    );
    _validateGraph(
      graph: audio,
      stream: 'audio',
      terminalPad: exportBakeApplyAudioTerminalPad,
      issues: issues,
    );

    final hasError = issues.any(
      (issue) => issue.severity == ExportBakeApplyIssueSeverity.error,
    );
    if (hasError) {
      return ExportBakeApplyPlan(
        ok: false,
        request: request,
        appliedVideoFilterComplex: '',
        appliedAudioFilterComplex: '',
        filterComplexArgv: const <String>[],
        coverageNotes: const <String>[],
        issues: issues,
      );
    }

    var appliedVideo = video;
    var appliedAudio = audio;
    final coverageNotes = <String>[];

    if (request.preset.isAudioOnly && appliedVideo.isNotEmpty) {
      appliedVideo = '';
      coverageNotes.add(exportBakeApplyAudioOnlyIgnoredVideoNote);
    }

    final combined = exportBakeApplyCombineFilterComplex(
      videoFilterComplex: appliedVideo,
      audioFilterComplex: appliedAudio,
    );

    return ExportBakeApplyPlan(
      ok: true,
      request: request,
      appliedVideoFilterComplex: appliedVideo,
      appliedAudioFilterComplex: appliedAudio,
      filterComplexArgv: exportBakeApplyFilterComplexArgv(combined),
      coverageNotes: coverageNotes,
      issues: issues,
    );
  }

  /// Convenience: plan from the optional bake fields on a render
  /// execution request.
  ExportBakeApplyPlan planRequest(RenderExecutionRequest request) {
    return plan(
      ExportBakeApplyRequest(
        preset: request.preset,
        videoFilterComplex: request.videoFilterComplex,
        audioFilterComplex: request.audioFilterComplex,
      ),
    );
  }

  /// Convenience: plan from a preset plus flat filter fields.
  ExportBakeApplyPlan planGraphs({
    required ExportPreset preset,
    String videoFilterComplex = '',
    String audioFilterComplex = '',
  }) {
    return plan(
      ExportBakeApplyRequest(
        preset: preset,
        videoFilterComplex: videoFilterComplex,
        audioFilterComplex: audioFilterComplex,
      ),
    );
  }

  void _validateGraph({
    required String graph,
    required String stream,
    required String terminalPad,
    required List<ExportBakeApplyIssue> issues,
  }) {
    if (graph.isEmpty) {
      return;
    }

    if (exportBakeApplyHasUnparseablePads(graph)) {
      issues.add(
        ExportBakeApplyIssue(
          code: ExportBakeApplyIssueCode.insufficientExportBakeSpec,
          severity: ExportBakeApplyIssueSeverity.error,
          message:
              'Export bake $stream filter_complex has unparseable pad '
              'labels and cannot be applied.',
          details: <String, Object?>{
            'stream': stream,
            'reason': 'unparseablePads',
          },
        ),
      );
      return;
    }

    if (graph.contains('stop_mode=clone')) {
      issues.add(
        ExportBakeApplyIssue(
          code: ExportBakeApplyIssueCode.invalidExportBakeSpec,
          severity: ExportBakeApplyIssueSeverity.error,
          message:
              'Export bake $stream filter_complex contains '
              'stop_mode=clone, which is rejected for export apply.',
          details: <String, Object?>{
            'stream': stream,
            'token': 'stop_mode=clone',
          },
        ),
      );
      return;
    }

    if (graph.contains('loudnorm')) {
      issues.add(
        ExportBakeApplyIssue(
          code: ExportBakeApplyIssueCode.invalidExportBakeSpec,
          severity: ExportBakeApplyIssueSeverity.error,
          message:
              'Export bake $stream filter_complex contains loudnorm, '
              'which is rejected for export apply.',
          details: <String, Object?>{
            'stream': stream,
            'token': 'loudnorm',
          },
        ),
      );
      return;
    }

    if (graph.contains('enable=')) {
      issues.add(
        ExportBakeApplyIssue(
          code: ExportBakeApplyIssueCode.invalidExportBakeSpec,
          severity: ExportBakeApplyIssueSeverity.error,
          message:
              'Export bake $stream filter_complex contains enable=, '
              'which is rejected for export apply.',
          details: <String, Object?>{
            'stream': stream,
            'token': 'enable=',
          },
        ),
      );
      return;
    }

    if (exportBakeApplyEmitsBareApad(graph)) {
      issues.add(
        ExportBakeApplyIssue(
          code: ExportBakeApplyIssueCode.invalidExportBakeSpec,
          severity: ExportBakeApplyIssueSeverity.error,
          message:
              'Export bake $stream filter_complex contains a bare apad '
              'stage, which is rejected for export apply.',
          details: <String, Object?>{
            'stream': stream,
            'token': 'bareApad',
          },
        ),
      );
      return;
    }

    if (!exportBakeApplyEndsAtTerminal(graph, terminalPad)) {
      issues.add(
        ExportBakeApplyIssue(
          code: ExportBakeApplyIssueCode.insufficientExportBakeSpec,
          severity: ExportBakeApplyIssueSeverity.error,
          message:
              'Export bake $stream filter_complex must end at '
              '[$terminalPad].',
          details: <String, Object?>{
            'stream': stream,
            'requiredTerminal': terminalPad,
          },
        ),
      );
    }
  }
}
