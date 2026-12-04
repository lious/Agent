import 'grade_recipe.dart';
import 'look_match_codes.dart';
import 'look_match_planner.dart';
import 'look_match_stats.dart';
import 'look_match_validate.dart';

/// Deterministic look-match plan: transfers sorted by `shotId`,
/// aggregate metrics, canonical JSON with a fixed lexicographic key
/// order, and a byte-stable Markdown comparison table. Web-safe: no
/// `dart:io`.
final class LookMatchPlan {
  factory LookMatchPlan({
    required GradeRecipe referenceRecipe,
    LookMatchShotStats? referenceStats,
    required double transferStrength,
    required LookMatchConfig config,
    required List<LookMatchTransfer> transfers,
  }) {
    final strength = canonicalizeFinite(
      transferStrength,
      'transferStrength',
      code: lookMatchInvalid,
    );
    requireUnitRange(strength, 'transferStrength', code: lookMatchInvalid);
    if (referenceStats != null &&
        referenceStats.shotId != referenceRecipe.shotId) {
      throwInvalid(lookMatchInvalid, 'referenceStats.shotId');
    }
    final sorted = [...transfers]..sort((a, b) => a.shotId.compareTo(b.shotId));
    final seen = <String>{};
    for (final item in sorted) {
      if (!seen.add(item.shotId)) {
        throwInvalid(lookMatchInvalid, 'transfers.shotId');
      }
    }
    final total = sorted.length;
    var clampedShotCount = 0;
    var warningShotCount = 0;
    var lutTransferredCount = 0;
    var confidenceSum = 0.0;
    var exposureAbsSum = 0.0;
    var saturationAbsSum = 0.0;
    var maxExposureAbs = 0.0;
    var gradeMaxSaturationAbs = 0.0;
    for (final item in sorted) {
      if (item.wasClamped) {
        clampedShotCount += 1;
      }
      if (item.warnings.isNotEmpty) {
        warningShotCount += 1;
      }
      if (strength > 0.0 &&
          referenceRecipe.lutId != null &&
          item.transferredRecipe.lutId == referenceRecipe.lutId &&
          item.transferredRecipe.lutMix > 0.0) {
        lutTransferredCount += 1;
      }
      confidenceSum += item.confidenceScore;
      final evAbs = item.deltaVsCurrent.exposureEv.abs();
      final satAbs = item.deltaVsCurrent.saturation.abs();
      exposureAbsSum += evAbs;
      saturationAbsSum += satAbs;
      if (evAbs > maxExposureAbs) {
        maxExposureAbs = evAbs;
      }
      if (satAbs > gradeMaxSaturationAbs) {
        gradeMaxSaturationAbs = satAbs;
      }
    }
    final averageConfidence = total == 0 ? 1.0 : confidenceSum / total;
    final meanAbsExposureDelta = total == 0 ? 0.0 : exposureAbsSum / total;
    final meanAbsSaturationDelta = total == 0 ? 0.0 : saturationAbsSum / total;
    return LookMatchPlan._(
      referenceRecipe: referenceRecipe,
      referenceStats: referenceStats,
      transferStrength: strength,
      config: config,
      transfers: List<LookMatchTransfer>.unmodifiable(sorted),
      totalShots: total,
      clampedShotCount: clampedShotCount,
      warningShotCount: warningShotCount,
      lutTransferredCount: lutTransferredCount,
      averageConfidence: canonicalizeFinite(
        averageConfidence,
        'averageConfidence',
        code: lookMatchInvalid,
      ),
      meanAbsExposureDelta: canonicalizeFinite(
        meanAbsExposureDelta,
        'meanAbsExposureDelta',
        code: lookMatchInvalid,
      ),
      maxAbsExposureDelta: canonicalizeFinite(
        maxExposureAbs,
        'maxAbsExposureDelta',
        code: lookMatchInvalid,
      ),
      meanAbsSaturationDelta: canonicalizeFinite(
        meanAbsSaturationDelta,
        'meanAbsSaturationDelta',
        code: lookMatchInvalid,
      ),
      maxAbsSaturationDelta: canonicalizeFinite(
        gradeMaxSaturationAbs,
        'maxAbsSaturationDelta',
        code: lookMatchInvalid,
      ),
    );
  }

  const LookMatchPlan._({
    required this.referenceRecipe,
    required this.referenceStats,
    required this.transferStrength,
    required this.config,
    required this.transfers,
    required this.totalShots,
    required this.clampedShotCount,
    required this.warningShotCount,
    required this.lutTransferredCount,
    required this.averageConfidence,
    required this.meanAbsExposureDelta,
    required this.maxAbsExposureDelta,
    required this.meanAbsSaturationDelta,
    required this.maxAbsSaturationDelta,
  });

  final GradeRecipe referenceRecipe;
  final LookMatchShotStats? referenceStats;
  final double transferStrength;
  final LookMatchConfig config;
  final List<LookMatchTransfer> transfers;
  final int totalShots;
  final int clampedShotCount;
  final int warningShotCount;
  final int lutTransferredCount;
  final double averageConfidence;
  final double meanAbsExposureDelta;
  final double maxAbsExposureDelta;
  final double meanAbsSaturationDelta;
  final double maxAbsSaturationDelta;

  Map<String, dynamic> toJson() => {
    'averageConfidence': averageConfidence,
    'clampedShotCount': clampedShotCount,
    'config': config.toJson(),
    'lutTransferredCount': lutTransferredCount,
    'maxAbsExposureDelta': maxAbsExposureDelta,
    'maxAbsSaturationDelta': maxAbsSaturationDelta,
    'meanAbsExposureDelta': meanAbsExposureDelta,
    'meanAbsSaturationDelta': meanAbsSaturationDelta,
    'referenceRecipe': referenceRecipe.toJson(),
    'referenceStats': referenceStats?.toJson(),
    'totalShots': totalShots,
    'transferStrength': transferStrength,
    'transfers': [for (final item in transfers) item.toJson()],
    'warningShotCount': warningShotCount,
  };

  Map<String, dynamic> toCanonicalJson() => toJson();

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  factory LookMatchPlan.fromJson(Map<String, dynamic> json) {
    final raw = json['transfers'];
    if (raw is! List) {
      throwInvalid(lookMatchInvalid, 'transfers');
    }
    // Aggregates are recomputed from the transfer list so a
    // well-formed document always stays internally consistent.
    return LookMatchPlan(
      referenceRecipe: GradeRecipe.fromJson(
        requireObject(
          json['referenceRecipe'],
          'referenceRecipe',
          code: lookMatchInvalid,
        ),
      ),
      referenceStats: json['referenceStats'] == null
          ? null
          : LookMatchShotStats.fromJson(
              requireObject(
                json['referenceStats'],
                'referenceStats',
                code: lookMatchInvalid,
              ),
            ),
      transferStrength: requireFinite(
        json['transferStrength'],
        'transferStrength',
        code: lookMatchInvalid,
      ),
      config: LookMatchConfig.fromJson(
        requireObject(json['config'], 'config', code: lookMatchInvalid),
      ),
      transfers: [
        for (var i = 0; i < raw.length; i++)
          LookMatchTransfer.fromJson(
            requireObject(raw[i], 'transfers[$i]', code: lookMatchInvalid),
          ),
      ],
    );
  }

  /// Byte-stable Markdown comparison table: reference summary,
  /// transfer strength, per-shot target parameters, residuals versus
  /// the current and reference recipes, warnings and confidence.
  String toMarkdown() {
    final buffer = StringBuffer();
    final refId = referenceRecipe.shotId;
    final refRecipeId = referenceRecipe.recipeId;
    buffer.writeln('# Look-Match / Grade Recipe Transfer Plan');
    buffer.writeln();
    buffer.writeln('## Overview');
    buffer.writeln();
    buffer.writeln(
      '- Reference shot: `$refId`'
      '${refRecipeId == null ? '' : ' (recipe `$refRecipeId`)'}',
    );
    buffer.writeln(
      '- Transfer strength: ${formatCanonicalDouble(transferStrength)}',
    );
    buffer.writeln('- Target shots: $totalShots');
    buffer.writeln(
      '- Average confidence: ${formatCanonicalDouble(averageConfidence)}',
    );
    buffer.writeln('- Warning shots: $warningShotCount');
    buffer.writeln('- Clamped shots: $clampedShotCount');
    buffer.writeln('- LUT transferred: $lutTransferredCount');
    buffer.writeln(
      '- Mean / max exposure delta (vs current): '
      '${formatCanonicalDouble(meanAbsExposureDelta)} / '
      '${formatCanonicalDouble(maxAbsExposureDelta)} EV',
    );
    buffer.writeln(
      '- Mean / max saturation delta (vs current): '
      '${formatCanonicalDouble(meanAbsSaturationDelta)} / '
      '${formatCanonicalDouble(maxAbsSaturationDelta)}',
    );
    buffer.writeln();
    buffer.writeln('## Reference Recipe');
    buffer.writeln();
    _writeRecipeTable(buffer, referenceRecipe);
    buffer.writeln();
    buffer.writeln('## Transfers');
    buffer.writeln();
    buffer.writeln(
      '| Shot | Exposure EV | Temp (K) | Tint | Contrast | Saturation | '
      'Highlights | Shadows | LUT | vs Current EV | vs Ref EV | '
      'vs Current Sat | vs Ref Sat | Confidence | Skin prot. | '
      'Clamped | Warnings |',
    );
    buffer.writeln(
      '|---|---:|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|---:|'
      '---:|---|---|---|',
    );
    if (transfers.isEmpty) {
      buffer.writeln('| *(no transfers)* | | | | | | | | | | | | | | | | |');
    } else {
      for (final item in transfers) {
        final recipe = item.transferredRecipe;
        final lutLabel = recipe.lutId == null
            ? '(none)'
            : '${recipe.lutId} @ ${formatCanonicalDouble(recipe.lutMix)}';
        final warningCodes = item.warnings.isEmpty
            ? '(none)'
            : item.warnings.map((w) => w.code).join(', ');
        final clamped = item.clampedDimensions.isEmpty
            ? '(none)'
            : item.clampedDimensions.join(', ');
        buffer.writeln(
          '| `${item.shotId}` | '
          '${formatCanonicalDouble(recipe.exposureEv)} | '
          '${formatCanonicalDouble(recipe.temperatureKelvin)} | '
          '${formatCanonicalDouble(recipe.tint)} | '
          '${formatCanonicalDouble(recipe.contrast)} | '
          '${formatCanonicalDouble(recipe.saturation)} | '
          '${formatCanonicalDouble(recipe.highlights)} | '
          '${formatCanonicalDouble(recipe.shadows)} | '
          '$lutLabel | '
          '${formatCanonicalDouble(item.deltaVsCurrent.exposureEv)} | '
          '${formatCanonicalDouble(item.deltaVsReference.exposureEv)} | '
          '${formatCanonicalDouble(item.deltaVsCurrent.saturation)} | '
          '${formatCanonicalDouble(item.deltaVsReference.saturation)} | '
          '${formatCanonicalDouble(item.confidenceScore)} | '
          '${item.skinProtectionApplied ? 'yes' : 'no'} | '
          '$clamped | '
          '$warningCodes |',
        );
      }
    }
    if (transfers.isNotEmpty) {
      buffer.writeln();
      for (var i = 0; i < transfers.length; i++) {
        final item = transfers[i];
        buffer.writeln('### `${item.shotId}`');
        buffer.writeln();
        buffer.writeln(
          '- Confidence: ${formatCanonicalDouble(item.confidenceScore)}',
        );
        buffer.writeln(
          '- Skin protection: ${item.skinProtectionApplied ? 'yes' : 'no'}',
        );
        buffer.writeln(
          '- Clamped dimensions: '
          '${item.clampedDimensions.isEmpty ? '(none)' : item.clampedDimensions.map((n) => '`$n`').join(', ')}',
        );
        buffer.writeln('- Transferred recipe:');
        buffer.writeln();
        _writeRecipeTable(buffer, item.transferredRecipe);
        buffer.writeln();
        buffer.writeln('- Delta versus current / source recipe:');
        buffer.writeln();
        _writeDeltaTable(buffer, item.deltaVsCurrent);
        buffer.writeln();
        buffer.writeln('- Residual versus reference recipe:');
        buffer.writeln();
        _writeDeltaTable(buffer, item.deltaVsReference);
        if (item.warnings.isNotEmpty) {
          buffer.writeln();
          buffer.writeln('- Warnings:');
          for (final warning in item.warnings) {
            buffer.writeln(
              '  - `${warning.code}`: ${warning.messageEn} / ${warning.messageZh}',
            );
          }
        }
        if (i != transfers.length - 1) {
          buffer.writeln();
        }
      }
    }
    return buffer.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is LookMatchPlan &&
      other.referenceRecipe == referenceRecipe &&
      other.referenceStats == referenceStats &&
      other.transferStrength == transferStrength &&
      other.config == config &&
      listEquals(other.transfers, transfers);

  @override
  int get hashCode => Object.hash(
    referenceRecipe,
    referenceStats,
    transferStrength,
    config,
    Object.hashAll(transfers),
  );
}

void _writeRecipeTable(StringBuffer buffer, GradeRecipe recipe) {
  buffer.writeln('| Parameter | Value |');
  buffer.writeln('|---|---|');
  buffer.writeln(
    '| Shot | `${recipe.shotId}`'
    '${recipe.recipeId == null ? '' : ' (recipe `${recipe.recipeId}`)'} |',
  );
  buffer.writeln(
    '| Exposure EV | ${formatCanonicalDouble(recipe.exposureEv)} |',
  );
  buffer.writeln(
    '| Temperature (K) | ${formatCanonicalDouble(recipe.temperatureKelvin)} |',
  );
  buffer.writeln('| Tint | ${formatCanonicalDouble(recipe.tint)} |');
  buffer.writeln('| Contrast | ${formatCanonicalDouble(recipe.contrast)} |');
  buffer.writeln(
    '| Saturation | ${formatCanonicalDouble(recipe.saturation)} |',
  );
  buffer.writeln(
    '| Highlights | ${formatCanonicalDouble(recipe.highlights)} |',
  );
  buffer.writeln('| Shadows | ${formatCanonicalDouble(recipe.shadows)} |');
  buffer.writeln('| Lift RGB | ${_rgb(recipe.colorBalance.lift)} |');
  buffer.writeln('| Gamma RGB | ${_rgb(recipe.colorBalance.gamma)} |');
  buffer.writeln('| Gain RGB | ${_rgb(recipe.colorBalance.gain)} |');
  final lut = recipe.lutId == null
      ? '(none)'
      : '`${recipe.lutId}` @ ${formatCanonicalDouble(recipe.lutMix)}';
  buffer.writeln('| LUT | $lut |');
}

void _writeDeltaTable(StringBuffer buffer, GradeRecipeDelta delta) {
  buffer.writeln('| Parameter | Delta |');
  buffer.writeln('|---|---:|');
  buffer.writeln(
    '| Exposure EV | ${formatCanonicalDouble(delta.exposureEv)} |',
  );
  buffer.writeln(
    '| Temperature (K) | ${formatCanonicalDouble(delta.temperatureKelvin)} |',
  );
  buffer.writeln('| Tint | ${formatCanonicalDouble(delta.tint)} |');
  buffer.writeln('| Contrast | ${formatCanonicalDouble(delta.contrast)} |');
  buffer.writeln('| Saturation | ${formatCanonicalDouble(delta.saturation)} |');
  buffer.writeln('| Highlights | ${formatCanonicalDouble(delta.highlights)} |');
  buffer.writeln('| Shadows | ${formatCanonicalDouble(delta.shadows)} |');
  buffer.writeln('| Lift RGB | ${_rgb(delta.lift)} |');
  buffer.writeln('| Gamma RGB | ${_rgb(delta.gamma)} |');
  buffer.writeln('| Gain RGB | ${_rgb(delta.gain)} |');
  buffer.writeln('| LUT mix | ${formatCanonicalDouble(delta.lutMix)} |');
  buffer.writeln('| LUT id changed | ${delta.lutIdChanged ? 'yes' : 'no'} |');
}

String _rgb(BalanceRgb rgb) =>
    '${formatCanonicalDouble(rgb.r)}, '
    '${formatCanonicalDouble(rgb.g)}, '
    '${formatCanonicalDouble(rgb.b)}';
