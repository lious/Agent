/// Deterministic export bake apply plan (Increment 37.01).
/// Web-safe: no dart:io.
///
/// When [ok] is false, applied graphs and argv fragments are empty:
/// the helper never pretends the source was successfully baked.
/// When [ok] is true and both applied graphs are empty, callers must
/// not hang `-filter_complex` (empty / report_only / all-skip).
library;

import 'export_bake_apply_json.dart';
import 'export_bake_apply_models.dart';

/// Validated apply result plus optional argv fragments.
final class ExportBakeApplyPlan {
  factory ExportBakeApplyPlan({
    required bool ok,
    required ExportBakeApplyRequest request,
    required String appliedVideoFilterComplex,
    required String appliedAudioFilterComplex,
    required List<String> filterComplexArgv,
    required List<String> coverageNotes,
    required List<ExportBakeApplyIssue> issues,
    String schemaVersion = exportBakeApplySchemaVersion,
  }) {
    exportBakeApplyRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final notes = exportBakeApplyUnmodifiableList(coverageNotes);
    final issueList = exportBakeApplyUnmodifiableList(issues);
    final argv = exportBakeApplyUnmodifiableList(filterComplexArgv);
    final combined = exportBakeApplyCombineFilterComplex(
      videoFilterComplex: appliedVideoFilterComplex,
      audioFilterComplex: appliedAudioFilterComplex,
    );
    if (ok) {
      for (final issue in issueList) {
        if (issue.severity == ExportBakeApplyIssueSeverity.error) {
          throw ArgumentError(
            'an OK export bake apply plan must not include error issues',
          );
        }
      }
      if (combined.isEmpty) {
        if (argv.isNotEmpty) {
          throw ArgumentError(
            'an empty apply plan must not include filter_complex argv',
          );
        }
      } else {
        if (argv.length != 2 ||
            argv[0] != '-filter_complex' ||
            argv[1] != combined) {
          throw ArgumentError(
            'filterComplexArgv must be [-filter_complex, combined]',
          );
        }
        if (appliedVideoFilterComplex.isNotEmpty &&
            !exportBakeApplyEndsAtTerminal(
              appliedVideoFilterComplex,
              exportBakeApplyVideoTerminalPad,
            )) {
          throw ArgumentError(
            'an OK video apply graph must end at [vout]',
          );
        }
        if (appliedAudioFilterComplex.isNotEmpty &&
            !exportBakeApplyEndsAtTerminal(
              appliedAudioFilterComplex,
              exportBakeApplyAudioTerminalPad,
            )) {
          throw ArgumentError(
            'an OK audio apply graph must end at [aout]',
          );
        }
        if (exportBakeApplyContainsForbiddenToken(combined) ||
            exportBakeApplyHasUnparseablePads(combined)) {
          throw ArgumentError(
            'an OK export bake apply plan must not carry forbidden '
            'or unparseable graphs',
          );
        }
      }
    } else {
      if (appliedVideoFilterComplex.isNotEmpty ||
          appliedAudioFilterComplex.isNotEmpty ||
          argv.isNotEmpty) {
        throw ArgumentError(
          'a rejected export bake apply plan must use empty applied '
          'graphs and empty argv',
        );
      }
      final hasError = issueList.any(
        (issue) => issue.severity == ExportBakeApplyIssueSeverity.error,
      );
      if (!hasError) {
        throw ArgumentError(
          'a rejected export bake apply plan must include an error issue',
        );
      }
    }
    return ExportBakeApplyPlan._(
      ok: ok,
      request: request,
      appliedVideoFilterComplex: appliedVideoFilterComplex,
      appliedAudioFilterComplex: appliedAudioFilterComplex,
      combinedFilterComplex: combined,
      filterComplexArgv: argv,
      coverageNotes: notes,
      issues: issueList,
      schemaVersion: schemaVersion,
    );
  }

  const ExportBakeApplyPlan._({
    required this.ok,
    required this.request,
    required this.appliedVideoFilterComplex,
    required this.appliedAudioFilterComplex,
    required this.combinedFilterComplex,
    required this.filterComplexArgv,
    required this.coverageNotes,
    required this.issues,
    required this.schemaVersion,
  });

  factory ExportBakeApplyPlan.fromJson(Map<String, Object?> json) {
    final notesRaw = exportBakeApplyRequireJsonList(json, 'coverageNotes');
    final argvRaw = exportBakeApplyRequireJsonList(json, 'filterComplexArgv');
    final issuesRaw = exportBakeApplyRequireJsonList(json, 'issues');
    return ExportBakeApplyPlan(
      ok: exportBakeApplyRequireJsonBool(json, 'ok'),
      request: ExportBakeApplyRequest.fromJson(
        exportBakeApplyRequireJsonMap(json, 'request'),
      ),
      appliedVideoFilterComplex: exportBakeApplyRequireJsonString(
        json,
        'appliedVideoFilterComplex',
      ),
      appliedAudioFilterComplex: exportBakeApplyRequireJsonString(
        json,
        'appliedAudioFilterComplex',
      ),
      filterComplexArgv: [
        for (final item in argvRaw)
          item is String
              ? item
              : (throw ArgumentError.value(
                  item,
                  'filterComplexArgv[]',
                  'must be a string',
                )),
      ],
      coverageNotes: [
        for (final item in notesRaw)
          item is String
              ? item
              : (throw ArgumentError.value(
                  item,
                  'coverageNotes[]',
                  'must be a string',
                )),
      ],
      issues: [
        for (final item in issuesRaw)
          ExportBakeApplyIssue.fromJson(
            item is Map<String, Object?>
                ? item
                : (item is Map
                    ? {
                        for (final entry in item.entries)
                          entry.key.toString(): entry.value,
                      }
                    : (throw ArgumentError.value(
                        item,
                        'issues[]',
                        'must be an object',
                      ))),
          ),
      ],
      schemaVersion: json.containsKey('schemaVersion')
          ? exportBakeApplyRequireJsonString(json, 'schemaVersion')
          : exportBakeApplySchemaVersion,
    );
  }

  final bool ok;
  final ExportBakeApplyRequest request;
  final String appliedVideoFilterComplex;
  final String appliedAudioFilterComplex;
  final String combinedFilterComplex;
  final List<String> filterComplexArgv;
  final List<String> coverageNotes;
  final List<ExportBakeApplyIssue> issues;
  final String schemaVersion;

  /// True when the plan is OK and no `-filter_complex` should hang.
  bool get isNoOp => ok && combinedFilterComplex.isEmpty;

  ExportBakeApplyIssue? get invalidExportBakeIssue {
    for (final issue in issues) {
      if (issue.code == ExportBakeApplyIssueCode.invalidExportBakeSpec) {
        return issue;
      }
    }
    return null;
  }

  ExportBakeApplyIssue? get insufficientExportBakeIssue {
    for (final issue in issues) {
      if (issue.code == ExportBakeApplyIssueCode.insufficientExportBakeSpec) {
        return issue;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'appliedAudioFilterComplex': appliedAudioFilterComplex,
        'appliedVideoFilterComplex': appliedVideoFilterComplex,
        'combinedFilterComplex': combinedFilterComplex,
        'coverageNotes': coverageNotes,
        'filterComplexArgv': filterComplexArgv,
        'issues': [for (final issue in issues) issue.toJson()],
        'ok': ok,
        'request': request.toJson(),
        'schemaVersion': schemaVersion,
      };

  String toCanonicalJsonString() =>
      exportBakeApplyEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is ExportBakeApplyPlan &&
      other.ok == ok &&
      other.request == request &&
      other.appliedVideoFilterComplex == appliedVideoFilterComplex &&
      other.appliedAudioFilterComplex == appliedAudioFilterComplex &&
      other.combinedFilterComplex == combinedFilterComplex &&
      exportBakeApplyListEquals(other.filterComplexArgv, filterComplexArgv) &&
      exportBakeApplyListEquals(other.coverageNotes, coverageNotes) &&
      exportBakeApplyListEquals(other.issues, issues) &&
      other.schemaVersion == schemaVersion;

  @override
  int get hashCode => Object.hash(
        ok,
        request,
        appliedVideoFilterComplex,
        appliedAudioFilterComplex,
        combinedFilterComplex,
        filterComplexArgv.length,
        coverageNotes.length,
        issues.length,
        schemaVersion,
      );
}
