/// Failure path for V-024 / I-060: keep basic gain, surface a clear
/// clip warning, and do not enable the advanced limiter.
library;

import 'dart:math' as math;

import 'buffer.dart';
import 'codes.dart';
import 'true_peak.dart';

final class LimiterClipWarning {
  const LimiterClipWarning({
    required this.code,
    required this.measuredTruePeakDbTp,
    required this.ceilingDbTp,
    required this.detailZh,
    required this.detailEn,
  });

  final String code;
  final double measuredTruePeakDbTp;
  final double ceilingDbTp;
  final String detailZh;
  final String detailEn;

  Map<String, Object?> toJson() => {
        'code': code,
        'measuredTruePeakDbTp':
            measuredTruePeakDbTp.isFinite ? measuredTruePeakDbTp : null,
        'ceilingDbTp': ceilingDbTp,
        'detailZh': detailZh,
        'detailEn': detailEn,
      };
}

final class LimiterFallbackResult {
  const LimiterFallbackResult({
    required this.output,
    required this.appliedBasicGainDb,
    required this.manualGainDb,
    required this.advancedLimiterEnabled,
    required this.warning,
  });

  final AudioBuffer output;
  final double appliedBasicGainDb;
  final double manualGainDb;
  final bool advancedLimiterEnabled;
  final LimiterClipWarning? warning;

  Map<String, Object?> toJson() => {
        'appliedBasicGainDb': appliedBasicGainDb,
        'manualGainDb': manualGainDb,
        'advancedLimiterEnabled': advancedLimiterEnabled,
        'warning': warning?.toJson(),
        'outputFrames': output.frames,
      };
}

/// Applies only basic (manual + optional makeup) gain. Never starts the
/// advanced lookahead limiter. When the result still exceeds the
/// ceiling, emits [limiterClipWarning] instead of silently limiting.
final class LimiterFallbackProcessor {
  LimiterFallbackProcessor({TruePeakEstimator? truePeak})
      : truePeak = truePeak ?? TruePeakEstimator();

  final TruePeakEstimator truePeak;

  LimiterFallbackResult applyBasicGain(
    AudioBuffer input, {
    required double manualGainDb,
    double makeupGainDb = 0.0,
    double ceilingDbTp = -1.0,
  }) {
    final totalDb = manualGainDb + makeupGainDb;
    final linear = math.pow(10, totalDb / 20).toDouble();
    final planes = [
      for (final plane in input.planes)
        [for (final sample in plane) sample * linear],
    ];
    final output = AudioBuffer(sampleRate: input.sampleRate, planes: planes);
    final tp = truePeak.peakLinearBuffer(output.planes);
    final tpDb = TruePeakEstimator.toDbTp(tp);
    LimiterClipWarning? warning;
    if (tpDb.isFinite && tpDb > ceilingDbTp + 0.1) {
      warning = LimiterClipWarning(
        code: limiterClipWarning,
        measuredTruePeakDbTp: tpDb,
        ceilingDbTp: ceilingDbTp,
        detailZh:
            '高级 limiter 未启用；输出 true-peak ${tpDb.toStringAsFixed(2)} dBTP 超过 ceiling ${ceilingDbTp.toStringAsFixed(2)} dBTP。已保留基础 gain，请降低手调音量或等待 V-024 资格化后的可选 limiter。',
        detailEn:
            'Advanced limiter is not enabled; output true-peak ${tpDb.toStringAsFixed(2)} dBTP exceeds ceiling ${ceilingDbTp.toStringAsFixed(2)} dBTP. Basic gain was kept. Lower manual gain or wait for the optional post-V-024 limiter.',
      );
    }
    return LimiterFallbackResult(
      output: output,
      appliedBasicGainDb: makeupGainDb,
      manualGainDb: manualGainDb,
      advancedLimiterEnabled: false,
      warning: warning,
    );
  }
}
