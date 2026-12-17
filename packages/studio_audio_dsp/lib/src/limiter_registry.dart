/// I-060 execution-node registry: one shared true-peak limiter node
/// for preview and export, with delay metadata. Does not enable the
/// node on the default export path and does not claim V-024 / I-060.
library;

import 'limiter.dart';
import 'limiter_export_policy.dart';
import 'normalizer.dart';

final class AudioDspNodeDescriptor {
  const AudioDspNodeDescriptor({
    required this.id,
    required this.kind,
    required this.lookaheadSamples,
    required this.releaseSeconds,
    required this.ceilingDbTp,
    required this.previewUsesExportAlgorithm,
    required this.defaultExportUsesLimiter,
    required this.v024Claimed,
    required this.i060Claimed,
    required this.advancedDspQualified,
  });

  final String id;
  final String kind;
  final int lookaheadSamples;
  final double releaseSeconds;
  final double ceilingDbTp;
  final bool previewUsesExportAlgorithm;
  final bool defaultExportUsesLimiter;
  final bool v024Claimed;
  final bool i060Claimed;
  final bool advancedDspQualified;

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind,
        'lookaheadSamples': lookaheadSamples,
        'releaseSeconds': releaseSeconds,
        'ceilingDbTp': ceilingDbTp,
        'previewUsesExportAlgorithm': previewUsesExportAlgorithm,
        'defaultExportUsesLimiter': defaultExportUsesLimiter,
        'v024Claimed': v024Claimed,
        'i060Claimed': i060Claimed,
        'advancedDspQualified': advancedDspQualified,
      };
}

/// Registers the conditional limiter / loudness DSP execution node.
final class AudioDspRegistry {
  factory AudioDspRegistry({
    TruePeakLimiterNode? limiter,
    LoudnessNormalizer? normalizer,
    LimiterAdvancedDspGate gate = const OfficialLimiterAdvancedDspGate(),
  }) {
    final shared = limiter ?? TruePeakLimiterNode();
    final sharedNormalizer = normalizer ??
        LoudnessNormalizer(limiter: shared);
    final admission = LimiterExportAdmission(
      node: shared,
      normalizer: sharedNormalizer,
      gate: gate,
    );
    return AudioDspRegistry._(shared, sharedNormalizer, admission);
  }

  AudioDspRegistry._(this.limiter, this.normalizer, this.admission);

  final TruePeakLimiterNode limiter;
  final LoudnessNormalizer normalizer;
  final LimiterExportAdmission admission;

  static const truePeakLimiterNodeId = 'true-peak-limiter';

  /// Preview and export both resolve to this descriptor / node.
  AudioDspNodeDescriptor descriptorFor(String role) {
    if (role != 'preview' && role != 'export') {
      throw ArgumentError.value(role, 'role', 'must be preview or export');
    }
    return AudioDspNodeDescriptor(
      id: truePeakLimiterNodeId,
      kind: 'TruePeakLimiterNode',
      lookaheadSamples: limiter.lookaheadSamples,
      releaseSeconds: limiter.releaseSeconds,
      ceilingDbTp: limiter.ceilingDbTp,
      previewUsesExportAlgorithm: limiter.previewUsesExportAlgorithm,
      defaultExportUsesLimiter: limiter.defaultExportUsesLimiter,
      v024Claimed: limiter.v024Claimed,
      i060Claimed: limiter.i060Claimed,
      advancedDspQualified: limiter.advancedDspQualified,
    );
  }

  TruePeakLimiterNode nodeFor(String role) {
    descriptorFor(role);
    return limiter;
  }

  bool get samePreviewExportNode =>
      identical(nodeFor('preview'), nodeFor('export'));
}
