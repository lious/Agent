/// Homogeneity preflight for multi-input finisher-bake apply. Web-safe.
library;

import 'export_multi_input_bake_models.dart';
import 'export_multi_input_bake_plan.dart';

/// Decides whether a non-empty bake may hang on multi-input concat.
final class ExportMultiInputBakePreflight {
  const ExportMultiInputBakePreflight();

  /// [inputCount] is the number of [RenderInputClip]s.
  /// [bakeIsNoOp] true when export bake plan is empty / skipped.
  /// [requireAudioParams] true when an audio bake graph is present.
  ExportMultiInputBakePlan plan({
    required int inputCount,
    required bool bakeIsNoOp,
    required List<ExportMultiInputStreamFacts> facts,
    bool requireAudioParams = false,
  }) {
    if (bakeIsNoOp || inputCount <= 1) {
      return const ExportMultiInputBakePlan(
        ok: true,
        isNoOp: true,
        issues: <ExportMultiInputBakeIssue>[],
        coverageNotes: <String>['multiInputBakePreflightNoOp'],
      );
    }
    if (facts.length != inputCount) {
      return ExportMultiInputBakePlan(
        ok: false,
        isNoOp: false,
        issues: <ExportMultiInputBakeIssue>[
          ExportMultiInputBakeIssue(
            code: ExportMultiInputBakeIssueCode.probeFailed,
            message:
                'multi-input bake preflight expected $inputCount fact rows, '
                'got ${facts.length}',
            details: <String, Object?>{
              'inputCount': inputCount,
              'factCount': facts.length,
            },
          ),
        ],
      );
    }
    if (facts.isEmpty) {
      return const ExportMultiInputBakePlan(
        ok: false,
        isNoOp: false,
        issues: <ExportMultiInputBakeIssue>[
          ExportMultiInputBakeIssue(
            code: ExportMultiInputBakeIssueCode.probeFailed,
            message: 'multi-input bake preflight received no stream facts',
          ),
        ],
      );
    }

    final issues = <ExportMultiInputBakeIssue>[];
    final first = facts.first;

    for (var i = 0; i < facts.length; i++) {
      final f = facts[i];
      if (f.hasVideo) {
        if (f.width == null ||
            f.height == null ||
            f.width! <= 0 ||
            f.height! <= 0 ||
            f.pixFmt == null ||
            f.pixFmt!.trim().isEmpty) {
          issues.add(
            ExportMultiInputBakeIssue(
              code: ExportMultiInputBakeIssueCode.probeFailed,
              message:
                  'input[$i] hasVideo but width/height/pixFmt probe is missing',
              details: <String, Object?>{'index': i, 'path': f.path},
            ),
          );
        }
      }
      final needAudio = f.hasAudio || requireAudioParams;
      if (needAudio) {
        if (f.sampleRate == null ||
            f.channels == null ||
            f.sampleRate! <= 0 ||
            f.channels! <= 0) {
          issues.add(
            ExportMultiInputBakeIssue(
              code: ExportMultiInputBakeIssueCode.probeFailed,
              message:
                  'input[$i] requires audio params but sampleRate/channels '
                  'probe is missing',
              details: <String, Object?>{'index': i, 'path': f.path},
            ),
          );
        }
      }
    }
    if (issues.isNotEmpty) {
      return ExportMultiInputBakePlan(
        ok: false,
        isNoOp: false,
        issues: List<ExportMultiInputBakeIssue>.unmodifiable(issues),
      );
    }

    for (var i = 1; i < facts.length; i++) {
      final f = facts[i];
      if (f.hasVideo != first.hasVideo || f.hasAudio != first.hasAudio) {
        issues.add(
          ExportMultiInputBakeIssue(
            code: ExportMultiInputBakeIssueCode.inhomogeneous,
            message:
                'input[$i] hasVideo/hasAudio differs from input[0] '
                '(${first.hasVideo}/${first.hasAudio} vs '
                '${f.hasVideo}/${f.hasAudio})',
            details: <String, Object?>{'index': i, 'path': f.path},
          ),
        );
        continue;
      }
      if (first.hasVideo) {
        if (f.width != first.width ||
            f.height != first.height ||
            f.pixFmt != first.pixFmt) {
          issues.add(
            ExportMultiInputBakeIssue(
              code: ExportMultiInputBakeIssueCode.inhomogeneous,
              message:
                  'input[$i] video geometry/pixFmt differs from input[0] '
                  '(${first.width}x${first.height}/${first.pixFmt} vs '
                  '${f.width}x${f.height}/${f.pixFmt})',
              details: <String, Object?>{
                'index': i,
                'path': f.path,
                'expectedWidth': first.width,
                'expectedHeight': first.height,
                'expectedPixFmt': first.pixFmt,
                'width': f.width,
                'height': f.height,
                'pixFmt': f.pixFmt,
              },
            ),
          );
        }
      }
      final needAudio = first.hasAudio || requireAudioParams;
      if (needAudio) {
        if (f.sampleRate != first.sampleRate || f.channels != first.channels) {
          issues.add(
            ExportMultiInputBakeIssue(
              code: ExportMultiInputBakeIssueCode.inhomogeneous,
              message:
                  'input[$i] audio sampleRate/channels differs from input[0] '
                  '(${first.sampleRate}/${first.channels} vs '
                  '${f.sampleRate}/${f.channels})',
              details: <String, Object?>{
                'index': i,
                'path': f.path,
                'expectedSampleRate': first.sampleRate,
                'expectedChannels': first.channels,
                'sampleRate': f.sampleRate,
                'channels': f.channels,
              },
            ),
          );
        }
      }
    }

    if (issues.isNotEmpty) {
      return ExportMultiInputBakePlan(
        ok: false,
        isNoOp: false,
        issues: List<ExportMultiInputBakeIssue>.unmodifiable(issues),
      );
    }

    return ExportMultiInputBakePlan(
      ok: true,
      isNoOp: false,
      issues: const <ExportMultiInputBakeIssue>[],
      coverageNotes: const <String>['multiInputBakeHomogeneous'],
      canonical: first,
    );
  }
}
