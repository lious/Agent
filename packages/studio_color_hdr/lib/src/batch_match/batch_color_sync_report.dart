import 'batch_color_sync_planner.dart';
import 'batch_match_codes.dart';
import 'batch_match_validate.dart';

/// Deterministic batch color-sync report: corrections sorted by
/// `shotId`, aggregate convergence metrics and canonical JSON with
/// a fixed lexicographic key order. Web-safe: no `dart:io`.
final class BatchColorSyncReport {
  factory BatchColorSyncReport({
    required String heroShotId,
    required BatchColorSyncConfig config,
    required List<ShotColorSyncCorrection> corrections,
  }) {
    final id = requireNonEmptyString(
      heroShotId,
      'heroShotId',
      code: batchColorSyncInvalid,
    );
    final sorted = [...corrections]
      ..sort((a, b) => a.shotId.compareTo(b.shotId));
    final seen = <String>{};
    for (final item in sorted) {
      if (!seen.add(item.shotId)) {
        throwInvalid(batchColorSyncInvalid, 'corrections.shotId');
      }
    }
    final total = sorted.length;
    var clampedShotCount = 0;
    var skinProtectedShotCount = 0;
    var warningShotCount = 0;
    var confidenceSum = 0.0;
    var beforeSum = 0.0;
    var afterSum = 0.0;
    var maxBefore = 0.0;
    var maxAfter = 0.0;
    for (final item in sorted) {
      if (item.wasClamped) {
        clampedShotCount += 1;
      }
      if (item.skinProtectionApplied) {
        skinProtectedShotCount += 1;
      }
      if (item.warnings.isNotEmpty) {
        warningShotCount += 1;
      }
      confidenceSum += item.confidenceScore;
      beforeSum += item.colorDeltaBefore;
      afterSum += item.colorDeltaAfter;
      if (item.colorDeltaBefore > maxBefore) {
        maxBefore = item.colorDeltaBefore;
      }
      if (item.colorDeltaAfter > maxAfter) {
        maxAfter = item.colorDeltaAfter;
      }
    }
    final averageConfidence = total == 0 ? 1.0 : confidenceSum / total;
    final meanColorDeltaBefore = total == 0 ? 0.0 : beforeSum / total;
    final meanColorDeltaAfter = total == 0 ? 0.0 : afterSum / total;
    final convergenceRatio = meanColorDeltaBefore <= 0.0
        ? 1.0
        : ((meanColorDeltaBefore - meanColorDeltaAfter) / meanColorDeltaBefore)
              .clamp(0.0, 1.0)
              .toDouble();
    return BatchColorSyncReport._(
      heroShotId: id,
      config: config,
      corrections: List<ShotColorSyncCorrection>.unmodifiable(sorted),
      totalShots: total,
      clampedShotCount: clampedShotCount,
      skinProtectedShotCount: skinProtectedShotCount,
      warningShotCount: warningShotCount,
      averageConfidence: canonicalizeFinite(
        averageConfidence,
        'averageConfidence',
        code: batchColorSyncInvalid,
      ),
      meanColorDeltaBefore: canonicalizeFinite(
        meanColorDeltaBefore,
        'meanColorDeltaBefore',
        code: batchColorSyncInvalid,
      ),
      meanColorDeltaAfter: canonicalizeFinite(
        meanColorDeltaAfter,
        'meanColorDeltaAfter',
        code: batchColorSyncInvalid,
      ),
      maxColorDeltaBefore: canonicalizeFinite(
        maxBefore,
        'maxColorDeltaBefore',
        code: batchColorSyncInvalid,
      ),
      maxColorDeltaAfter: canonicalizeFinite(
        maxAfter,
        'maxColorDeltaAfter',
        code: batchColorSyncInvalid,
      ),
      convergenceRatio: canonicalizeFinite(
        convergenceRatio,
        'convergenceRatio',
        code: batchColorSyncInvalid,
      ),
    );
  }

  const BatchColorSyncReport._({
    required this.heroShotId,
    required this.config,
    required this.corrections,
    required this.totalShots,
    required this.clampedShotCount,
    required this.skinProtectedShotCount,
    required this.warningShotCount,
    required this.averageConfidence,
    required this.meanColorDeltaBefore,
    required this.meanColorDeltaAfter,
    required this.maxColorDeltaBefore,
    required this.maxColorDeltaAfter,
    required this.convergenceRatio,
  });

  final String heroShotId;
  final BatchColorSyncConfig config;
  final List<ShotColorSyncCorrection> corrections;
  final int totalShots;
  final int clampedShotCount;
  final int skinProtectedShotCount;
  final int warningShotCount;
  final double averageConfidence;
  final double meanColorDeltaBefore;
  final double meanColorDeltaAfter;
  final double maxColorDeltaBefore;
  final double maxColorDeltaAfter;
  final double convergenceRatio;

  Map<String, dynamic> toJson() => {
    'averageConfidence': averageConfidence,
    'clampedShotCount': clampedShotCount,
    'config': config.toJson(),
    'convergenceRatio': convergenceRatio,
    'corrections': [for (final item in corrections) item.toJson()],
    'heroShotId': heroShotId,
    'maxColorDeltaAfter': maxColorDeltaAfter,
    'maxColorDeltaBefore': maxColorDeltaBefore,
    'meanColorDeltaAfter': meanColorDeltaAfter,
    'meanColorDeltaBefore': meanColorDeltaBefore,
    'skinProtectedShotCount': skinProtectedShotCount,
    'totalShots': totalShots,
    'warningShotCount': warningShotCount,
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory BatchColorSyncReport.fromJson(Map<String, dynamic> json) {
    final raw = json['corrections'];
    if (raw is! List) {
      throwInvalid(batchColorSyncInvalid, 'corrections');
    }
    // Aggregates are recomputed from the correction list so a
    // well-formed document always stays internally consistent.
    return BatchColorSyncReport(
      heroShotId: requireNonEmptyString(
        json['heroShotId'],
        'heroShotId',
        code: batchColorSyncInvalid,
      ),
      config: BatchColorSyncConfig.fromJson(
        requireObject(json['config'], 'config', code: batchColorSyncInvalid),
      ),
      corrections: [
        for (var i = 0; i < raw.length; i++)
          ShotColorSyncCorrection.fromJson(
            requireObject(
              raw[i],
              'corrections[$i]',
              code: batchColorSyncInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BatchColorSyncReport &&
      other.heroShotId == heroShotId &&
      other.config == config &&
      listEquals(other.corrections, corrections);

  @override
  int get hashCode =>
      Object.hash(heroShotId, config, Object.hashAll(corrections));
}
