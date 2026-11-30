import 'package:studio_contracts/studio_contracts.dart';

import 'qa_baseline.dart';

/// DEV I-035 QAService. This is not a real QA model runtime and not
/// V-020 qualification. Finding rules stay those of QaBaselineCompiler.
final class QaEvaluation {
  QaEvaluation({
    required this.profilePin,
    required this.report,
    required this.needsHumanIds,
  });

  final String profilePin;
  final QaBaselineReport report;
  final List<String> needsHumanIds;

  List<QaFinding> get findings => report.findings;
  Map<String, QaStatus> get humanLabels => report.humanLabels;
  Map<String, double> get modelScores => report.modelScores;

  bool get unknownAutoPassed => false;
  bool get lowConfidenceAutoPassed => false;
  bool get precisionRecallClaimed => false;
  bool get paidGenerationStarted => false;
  bool get submitted => false;
  int get documentWrites => 0;
  bool get v020Passed => false;
}

final class QaService {
  QaService({QaBaselineCompiler? baseline})
    : _baseline = baseline ?? QaBaselineCompiler();

  final QaBaselineCompiler _baseline;
  int documentWrites = 0;

  /// s10f QAEvaluator.evaluate. [profilePin] selects a QA profile;
  /// this slice records the pin and does not load a real model.
  QaEvaluation evaluate({
    required List<QaSubject> subjects,
    required String profilePin,
    int evidenceBudget = 0,
  }) {
    requireId(profilePin);
    if (evidenceBudget < 0) {
      throw const StudioException('PARAMETER_RANGE', 'evidenceBudget');
    }
    final report = _baseline.evaluate(subjects);
    final needsHuman = <String>[];
    for (final finding in report.findings) {
      final locationUnclear =
          (finding.status == QaStatus.fail ||
              finding.status == QaStatus.unknown) &&
          finding.evidenceRefs.isEmpty;
      final hardUnknown =
          finding.severity == QaSeverity.hard &&
          finding.status == QaStatus.unknown;
      final uncalibratedModel =
          finding.mode == QaMode.model && finding.calibrationHash == null;
      if (locationUnclear ||
          hardUnknown ||
          uncalibratedModel ||
          finding.status == QaStatus.unknown) {
        needsHuman.add(finding.subjectId);
      }
    }
    documentWrites = 0;
    return QaEvaluation(
      profilePin: profilePin,
      report: report,
      needsHumanIds: List.unmodifiable(needsHuman.toSet()),
    );
  }
}
