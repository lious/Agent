/// Deterministic loudness compliance auditor with bilingual remediation
/// and a two-pass FFmpeg `loudnorm` correction plan. Web-safe: no dart:io.
///
/// The report is a planning aid. It is not a claim that a platform or
/// broadcast authority has reviewed or accepted the programme.
library;

import 'package:studio_contracts/studio_contracts.dart';

import '../codes.dart';
import '../platform_loudness.dart';
import 'canonical_json.dart';
import 'standard_preset.dart';

/// Structured violation codes emitted by [LoudnessComplianceAuditor].
abstract final class LoudnessViolationCode {
  static const integratedTooHigh = 'integrated_too_high';
  static const integratedTooLow = 'integrated_too_low';
  static const truePeakExceeded = 'true_peak_exceeded';
  static const lraTooWide = 'lra_too_wide';
}

final class LoudnessViolation {
  const LoudnessViolation({
    required this.code,
    required this.messageZh,
    required this.messageEn,
  });

  final String code;
  final String messageZh;
  final String messageEn;

  Map<String, Object?> toJson() => {
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  static LoudnessViolation fromJson(Map<String, Object?> json) {
    return LoudnessViolation(
      code: requireJsonString(json, 'code'),
      messageZh: requireJsonString(json, 'messageZh'),
      messageEn: requireJsonString(json, 'messageEn'),
    );
  }
}

final class LoudnessGainCorrectionPlan {
  const LoudnessGainCorrectionPlan({
    required this.gainAdjustmentDb,
    required this.predictedTruePeakDbtp,
    required this.limiterRequired,
    required this.limiterCeilingDbtp,
    required this.loudnorm,
  });

  /// Target Integrated LUFS minus the measured value (positive means
  /// make the programme louder).
  final double gainAdjustmentDb;
  final double predictedTruePeakDbtp;
  final bool limiterRequired;
  final double limiterCeilingDbtp;
  final LoudnormParameters loudnorm;

  Map<String, Object?> toJson() => {
    'gainAdjustmentDb': gainAdjustmentDb,
    'predictedTruePeakDbtp': predictedTruePeakDbtp,
    'limiterRequired': limiterRequired,
    'limiterCeilingDbtp': limiterCeilingDbtp,
    'loudnorm': loudnorm.toJson(),
  };

  static LoudnessGainCorrectionPlan fromJson(Map<String, Object?> json) {
    final loudnormJson = requireJsonMap(json, 'loudnorm');
    final fieldsJson = requireJsonMap(loudnormJson, 'fields');
    final fields = <String, String>{
      for (final key in LoudnormParameters.keyOrder)
        key: fieldsJson[key] is String
            ? fieldsJson[key]! as String
            : fieldsJson[key].toString(),
    };
    return LoudnessGainCorrectionPlan(
      gainAdjustmentDb: requireJsonFinite(json, 'gainAdjustmentDb'),
      predictedTruePeakDbtp: requireJsonFinite(json, 'predictedTruePeakDbtp'),
      limiterRequired: requireJsonBool(json, 'limiterRequired'),
      limiterCeilingDbtp: requireJsonFinite(json, 'limiterCeilingDbtp'),
      loudnorm: LoudnormParameters(fields: Map.unmodifiable(fields)),
    );
  }
}

final class LoudnessComplianceReport {
  const LoudnessComplianceReport({
    required this.preset,
    required this.integratedLufs,
    required this.loudnessRangeLu,
    required this.truePeakDbtp,
    required this.compliant,
    required this.status,
    required this.violations,
    required this.remediationZh,
    required this.remediationEn,
    required this.correction,
  });

  static const schemaVersion = '1';
  static const kind = 'loudness-compliance-audit';
  static const platformReviewClaimed = false;

  final LoudnessStandardPreset preset;
  final double integratedLufs;
  final double loudnessRangeLu;
  final double truePeakDbtp;
  final bool compliant;
  final String status;
  final List<LoudnessViolation> violations;
  final String remediationZh;
  final String remediationEn;
  final LoudnessGainCorrectionPlan correction;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'schemaVersion': schemaVersion,
    'platformReviewClaimed': platformReviewClaimed,
    'preset': preset.toJson(),
    'integratedLufs': integratedLufs,
    'loudnessRangeLu': loudnessRangeLu,
    'truePeakDbtp': truePeakDbtp,
    'compliant': compliant,
    'status': status,
    'violations': [for (final item in violations) item.toJson()],
    'remediationZh': remediationZh,
    'remediationEn': remediationEn,
    'correction': correction.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  static LoudnessComplianceReport fromJson(Map<String, Object?> json) {
    return LoudnessComplianceReport(
      preset: LoudnessStandardPreset.fromJson(requireJsonMap(json, 'preset')),
      integratedLufs: requireJsonFinite(json, 'integratedLufs'),
      loudnessRangeLu: requireJsonFinite(json, 'loudnessRangeLu'),
      truePeakDbtp: requireJsonFinite(json, 'truePeakDbtp'),
      compliant: requireJsonBool(json, 'compliant'),
      status: requireJsonString(json, 'status'),
      violations: [
        for (final item in requireJsonList(json, 'violations'))
          LoudnessViolation.fromJson(
            item is Map<String, Object?>
                ? item
                : {
                    for (final entry in (item as Map).entries)
                      entry.key.toString(): entry.value,
                  },
          ),
      ],
      remediationZh: requireJsonString(json, 'remediationZh'),
      remediationEn: requireJsonString(json, 'remediationEn'),
      correction: LoudnessGainCorrectionPlan.fromJson(
        requireJsonMap(json, 'correction'),
      ),
    );
  }
}

/// Audits Integrated LUFS, LRA and True-Peak against a standard preset.
final class LoudnessComplianceAuditor {
  const LoudnessComplianceAuditor();

  static const truePeakEpsilonDb = 1e-6;
  static const defaultRelativeGateOffsetLu = 10.0;

  LoudnessComplianceReport audit({
    required double integratedLufs,
    required double loudnessRangeLu,
    required double truePeakDbtp,
    required LoudnessStandardPreset preset,
    double? measuredThreshLufs,
    double? targetOffset,
  }) {
    if (!integratedLufs.isFinite) {
      throw const StudioException(dspNonFiniteInput, 'audit.integratedLufs');
    }
    if (!truePeakDbtp.isFinite) {
      throw const StudioException(dspNonFiniteInput, 'audit.truePeakDbtp');
    }
    if (!loudnessRangeLu.isFinite) {
      throw const StudioException(dspNonFiniteInput, 'audit.loudnessRangeLu');
    }
    if (loudnessRangeLu < 0) {
      throw const StudioException(
        dspUnsupportedLayout,
        'audit.loudnessRangeLu',
      );
    }
    if (measuredThreshLufs != null && !measuredThreshLufs.isFinite) {
      throw const StudioException(
        dspNonFiniteInput,
        'audit.measuredThreshLufs',
      );
    }
    if (targetOffset != null && !targetOffset.isFinite) {
      throw const StudioException(dspNonFiniteInput, 'audit.targetOffset');
    }

    final violations = <LoudnessViolation>[];
    final delta = integratedLufs - preset.targetLufs;
    if (delta > preset.lufsToleranceLu + truePeakEpsilonDb) {
      final over = _fmt(delta, 2);
      violations.add(
        LoudnessViolation(
          code: LoudnessViolationCode.integratedTooHigh,
          messageZh:
              '综合响度 ${preset.nameZh} 目标为 ${_fmt(preset.targetLufs, 1)} LUFS'
              '（容差 ±${_fmt(preset.lufsToleranceLu, 1)} LU），实测 ${_fmt(integratedLufs, 2)} LUFS，偏高 $over LU。',
          messageEn:
              'Integrated loudness for ${preset.nameEn} should be '
              '${_fmt(preset.targetLufs, 1)} LUFS (±${_fmt(preset.lufsToleranceLu, 1)} LU); '
              'measured ${_fmt(integratedLufs, 2)} LUFS, $over LU too high.',
        ),
      );
    } else if (delta < -(preset.lufsToleranceLu + truePeakEpsilonDb)) {
      final under = _fmt(-delta, 2);
      violations.add(
        LoudnessViolation(
          code: LoudnessViolationCode.integratedTooLow,
          messageZh:
              '综合响度 ${preset.nameZh} 目标为 ${_fmt(preset.targetLufs, 1)} LUFS'
              '（容差 ±${_fmt(preset.lufsToleranceLu, 1)} LU），实测 ${_fmt(integratedLufs, 2)} LUFS，偏低 $under LU。',
          messageEn:
              'Integrated loudness for ${preset.nameEn} should be '
              '${_fmt(preset.targetLufs, 1)} LUFS (±${_fmt(preset.lufsToleranceLu, 1)} LU); '
              'measured ${_fmt(integratedLufs, 2)} LUFS, $under LU too low.',
        ),
      );
    }
    if (truePeakDbtp > preset.truePeakCeilingDbtp + truePeakEpsilonDb) {
      violations.add(
        LoudnessViolation(
          code: LoudnessViolationCode.truePeakExceeded,
          messageZh:
              '真峰值 ${_fmt(truePeakDbtp, 2)} dBTP 超过 ${_fmt(preset.truePeakCeilingDbtp, 1)} dBTP 上限。',
          messageEn:
              'True-Peak ${_fmt(truePeakDbtp, 2)} dBTP exceeds the '
              '${_fmt(preset.truePeakCeilingDbtp, 1)} dBTP ceiling.',
        ),
      );
    }
    if (loudnessRangeLu > preset.maxLoudnessRangeLu + truePeakEpsilonDb) {
      violations.add(
        LoudnessViolation(
          code: LoudnessViolationCode.lraTooWide,
          messageZh:
              '响度范围 LRA ${_fmt(loudnessRangeLu, 2)} LU 超过推荐上限 ${_fmt(preset.maxLoudnessRangeLu, 1)} LU。',
          messageEn:
              'Loudness range LRA ${_fmt(loudnessRangeLu, 2)} LU exceeds the '
              'recommended maximum of ${_fmt(preset.maxLoudnessRangeLu, 1)} LU.',
        ),
      );
    }

    final gain = preset.targetLufs - integratedLufs;
    final predicted = truePeakDbtp + gain;
    final limiterRequired =
        predicted > preset.truePeakCeilingDbtp + truePeakEpsilonDb;
    final thresh =
        measuredThreshLufs ?? (integratedLufs - defaultRelativeGateOffsetLu);
    final offset = targetOffset ?? 0.0;
    final loudnorm = LoudnormParameters(
      fields: Map.unmodifiable({
        'I': _fmt(preset.targetLufs, 1),
        'TP': _fmt(preset.truePeakCeilingDbtp, 1),
        'LRA': _fmt(preset.loudnormTargetLra, 1),
        'measured_I': _fmt(integratedLufs, 2),
        'measured_LRA': _fmt(loudnessRangeLu, 2),
        'measured_TP': _fmt(truePeakDbtp, 2),
        'measured_thresh': _fmt(thresh, 2),
        'offset': _fmt(offset, 2),
        'linear': 'true',
        'print_format': 'json',
      }),
    );
    final correction = LoudnessGainCorrectionPlan(
      gainAdjustmentDb: gain,
      predictedTruePeakDbtp: predicted,
      limiterRequired: limiterRequired,
      limiterCeilingDbtp: preset.truePeakCeilingDbtp,
      loudnorm: loudnorm,
    );

    final compliant = violations.isEmpty;
    final remediation = _remediation(
      preset: preset,
      compliant: compliant,
      violations: violations,
      correction: correction,
    );

    return LoudnessComplianceReport(
      preset: preset,
      integratedLufs: integratedLufs,
      loudnessRangeLu: loudnessRangeLu,
      truePeakDbtp: truePeakDbtp,
      compliant: compliant,
      status: compliant ? 'compliant' : 'noncompliant',
      violations: List<LoudnessViolation>.unmodifiable(violations),
      remediationZh: remediation.$1,
      remediationEn: remediation.$2,
      correction: correction,
    );
  }

  static (String, String) _remediation({
    required LoudnessStandardPreset preset,
    required bool compliant,
    required List<LoudnessViolation> violations,
    required LoudnessGainCorrectionPlan correction,
  }) {
    if (compliant) {
      return (
        '已符合${preset.nameZh}（${_fmt(preset.targetLufs, 1)} LUFS / ${_fmt(preset.truePeakCeilingDbtp, 1)} dBTP），无需校正。',
        'Programme already complies with ${preset.nameEn} '
            '(${_fmt(preset.targetLufs, 1)} LUFS / ${_fmt(preset.truePeakCeilingDbtp, 1)} dBTP); no correction is required.',
      );
    }
    final zhParts = <String>[for (final item in violations) item.messageZh];
    final enParts = <String>[for (final item in violations) item.messageEn];
    final gain = correction.gainAdjustmentDb;
    if (gain.abs() > truePeakEpsilonDb) {
      final verbZh = gain > 0 ? '提升' : '衰减';
      final verbEn = gain > 0 ? 'boost' : 'attenuate';
      zhParts.add(
        '精确增益校正：$verbZh ${_fmt(gain.abs(), 2)} dB（gainAdjustmentDb=${_fmt(gain, 2)}）。',
      );
      enParts.add(
        'Exact gain correction: $verbEn by ${_fmt(gain.abs(), 2)} dB '
        '(gainAdjustmentDb=${_fmt(gain, 2)}).',
      );
    }
    if (correction.limiterRequired) {
      zhParts.add(
        '增益后预估真峰值为 ${_fmt(correction.predictedTruePeakDbtp, 2)} dBTP，'
        '需启用 True-Peak 限幅器，ceiling=${_fmt(correction.limiterCeilingDbtp, 1)} dBTP。',
      );
      enParts.add(
        'Predicted True-Peak after gain is '
        '${_fmt(correction.predictedTruePeakDbtp, 2)} dBTP; enable a True-Peak '
        'limiter with ceiling ${_fmt(correction.limiterCeilingDbtp, 1)} dBTP.',
      );
    } else {
      zhParts.add(
        '增益后预估真峰值为 ${_fmt(correction.predictedTruePeakDbtp, 2)} dBTP，不超过上限，可不启用限幅器。',
      );
      enParts.add(
        'Predicted True-Peak after gain is '
        '${_fmt(correction.predictedTruePeakDbtp, 2)} dBTP, within the ceiling; '
        'a limiter is not required.',
      );
    }
    zhParts.add('可用两阶段 FFmpeg 滤镜：${correction.loudnorm.filterString}。');
    enParts.add(
      'Apply the two-pass FFmpeg filter ${correction.loudnorm.filterString}.',
    );
    return (zhParts.join(' '), enParts.join(' '));
  }

  static String _fmt(double value, int digits) {
    final normalized = value.abs() < 1e-12 ? 0.0 : value;
    return normalized.toStringAsFixed(digits);
  }
}
