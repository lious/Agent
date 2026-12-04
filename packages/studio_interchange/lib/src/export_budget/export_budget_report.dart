/// Multi-codec export quality comparison report.
/// Web-safe: this library does not import the dart IO library.
library;

import 'export_budget_json.dart';
import 'export_budget_plan.dart';
import 'export_budget_request.dart';
import 'export_budget_types.dart';
import 'export_budget_validate.dart';

/// Side-by-side comparison of candidate codec plans for one request.
final class ExportQualityComparisonReport {
  factory ExportQualityComparisonReport({
    required ExportBudgetRequest request,
    required List<ExportBudgetPlan> plans,
    required int recommendedPlanIndex,
    required String recommendationReason,
  }) {
    if (plans.isEmpty) {
      throw ArgumentError.value(plans, 'plans', 'must not be empty');
    }
    final copied = List<ExportBudgetPlan>.unmodifiable(plans);
    final index = requireIntArg(
      recommendedPlanIndex,
      'recommendedPlanIndex',
      min: 0,
      max: copied.length - 1,
    );
    final reason = requireNonEmptyString(
      recommendationReason,
      'recommendationReason',
    );
    return ExportQualityComparisonReport._(
      request: request,
      plans: copied,
      recommendedPlanIndex: index,
      recommendationReason: reason,
    );
  }

  const ExportQualityComparisonReport._({
    required this.request,
    required this.plans,
    required this.recommendedPlanIndex,
    required this.recommendationReason,
  });

  /// Snapshot of the planning inputs, including the resolved preset.
  final ExportBudgetRequest request;

  /// Candidate plans in canonical codec order.
  final List<ExportBudgetPlan> plans;
  final int recommendedPlanIndex;
  final String recommendationReason;

  ExportBudgetPlan get recommendedPlan => plans[recommendedPlanIndex];

  ExportVideoCodec get recommendedCodec => recommendedPlan.codec;

  factory ExportQualityComparisonReport.fromJson(
    Object? json, {
    String path = 'report',
  }) {
    final map = asJsonMap(json, path);
    return ExportQualityComparisonReport(
      request: ExportBudgetRequest.fromJson(
        map['request'],
        path: '$path.request',
      ),
      plans: [
        for (final item in requireJsonList(map['plans'], '$path.plans'))
          ExportBudgetPlan.fromJson(item, path: '$path.plans[]'),
      ],
      recommendedPlanIndex: requireJsonInt(
        map['recommendedPlanIndex'],
        '$path.recommendedPlanIndex',
        min: 0,
      ),
      recommendationReason: requireJsonString(
        map['recommendationReason'],
        '$path.recommendationReason',
      ),
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'plans': [for (final plan in plans) plan.toCanonicalJson()],
    'recommendationReason': recommendationReason,
    'recommendedCodec': recommendedCodec.id,
    'recommendedPlanIndex': recommendedPlanIndex,
    'request': request.toCanonicalJson(),
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  /// Deterministic Markdown summary with a side-by-side codec table.
  /// Repeated calls return a byte-identical string.
  String toMarkdown() {
    final buffer = StringBuffer();
    final preset = request.preset;
    final recommended = recommendedPlan;
    buffer.writeln('# Export Quality Comparison');
    buffer.writeln();
    buffer.writeln('## Input');
    buffer.writeln();
    buffer.writeln('- Preset: ${preset.displayName} (`${preset.presetId}`)');
    buffer.writeln(
      '- Duration: ${formatCanonicalDouble(request.durationSeconds)} s '
      '(${request.durationMs} ms)',
    );
    buffer.writeln(
      '- Source: ${request.sourceWidth}x${request.sourceHeight} @ '
      '${formatCanonicalDouble(request.sourceFps)} fps',
    );
    buffer.writeln(
      '- Scene: ${request.sceneComplexity.displayName} '
      '(`${request.sceneComplexity.id}`)',
    );
    buffer.writeln(
      '- Target budget: ${formatCanonicalDouble(request.targetFileSizeMb)} MB',
    );
    buffer.writeln('- Preferred audio: ${request.audioBitrateKbps} kbps');
    buffer.writeln(
      '- Candidates: ${[for (final codec in request.candidateCodecs) codec.displayName].join(', ')}',
    );
    buffer.writeln();
    buffer.writeln('## Recommendation');
    buffer.writeln();
    buffer.writeln(
      '**${recommended.codec.displayName}** (plan index '
      '$recommendedPlanIndex) in ${recommended.container.displayName}.',
    );
    buffer.writeln();
    buffer.writeln(recommendationReason);
    buffer.writeln();
    buffer.writeln('## Codec comparison');
    buffer.writeln();
    buffer.writeln(
      '| Codec | Container | Resolution | Frame rate | Video kbps | '
      'Audio kbps | Est. size (MB) | Effective BPP | Quality | '
      'VMAF proxy | 2-pass |',
    );
    buffer.writeln('|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|');
    for (final plan in plans) {
      final marker = identical(plan, recommended) || plan == recommended
          ? ' ✓'
          : '';
      buffer.writeln(
        '| ${plan.codec.displayName}$marker | '
        '${plan.container.displayName} | '
        '${plan.outputResolutionLabel} | '
        '${formatCanonicalDouble(plan.outputFps)} | '
        '${plan.videoBitrateKbps} | '
        '${plan.audioBitrateKbps} | '
        '${formatCanonicalDouble(plan.estimatedTotalSizeMb)} | '
        '${formatCanonicalDouble(plan.effectiveBpp)} | '
        '${formatCanonicalDouble(plan.qualityScore)} | '
        '${formatCanonicalDouble(plan.estimatedVmafLow)}–'
        '${formatCanonicalDouble(plan.estimatedVmafHigh)} | '
        '${plan.recommendTwoPass ? 'yes' : 'no'} |',
      );
    }
    buffer.writeln();
    buffer.writeln('## Notes');
    buffer.writeln();
    buffer.writeln(
      '- The VMAF proxy interval is a deterministic model estimate, '
      'not a measured VMAF run.',
    );
    buffer.writeln(
      '- Effective BPP already includes the codec efficiency factor '
      '(H.264 = 1.0, H.265 ≈ 1.45, AV1 ≈ 1.75).',
    );
    buffer.writeln(
      '- Estimated size uses mebibytes (1024 × 1024 bytes) and includes '
      'audio plus container muxing overhead.',
    );
    final notes = <String>{};
    for (final plan in plans) {
      for (final warning in plan.warnings) {
        notes.add(warning);
      }
    }
    final orderedNotes = notes.toList()..sort();
    for (final note in orderedNotes) {
      buffer.writeln('- $note');
    }
    return buffer.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is ExportQualityComparisonReport &&
      other.request == request &&
      listEquals(other.plans, plans) &&
      other.recommendedPlanIndex == recommendedPlanIndex &&
      other.recommendationReason == recommendationReason;

  @override
  int get hashCode => Object.hash(
    request,
    Object.hashAll(plans),
    recommendedPlanIndex,
    recommendationReason,
  );
}
