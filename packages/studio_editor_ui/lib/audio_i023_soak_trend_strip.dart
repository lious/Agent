// ignore_for_file: implementation_imports

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

/// Pure Flutter/Dart read-only inline strip for I-023 Slice 6 multi-run
/// PulseAudio soak trend comparison.
///
/// - Imports pure-Dart `studio_sdk/src/audio/*` sub-libraries directly without
///   importing the `studio_sdk.dart` barrel (zero platform I/O or FFI).
/// - Displays a permanent, non-dismissible 6-invariant honesty banner.
/// - Strictly read-only (zero write toggles/sliders), zero modal overlays,
///   all interactive touch targets `>= 48x48dp`.
class AudioI023SoakTrendStrip extends StatelessWidget {
  const AudioI023SoakTrendStrip({
    super.key,
    required this.baseline,
    required this.candidate,
    this.baselineLabel = 'baseline',
    this.candidateLabel = 'candidate',
    this.onRecheckRequested,
  });

  static const Key honestyBannerKey = Key('audio_i023_soak_trend_honesty_banner');
  static const Key verdictBadgeKey = Key('audio_i023_soak_trend_verdict_badge');
  static const Key recheckButtonKey = Key('audio_i023_soak_trend_recheck_button');
  static const Key failClosedBlockKey = Key('audio_i023_soak_trend_fail_closed');

  static const Color _surfaceBg = Color(EditingBayTokens.canvas);
  static const Color _cardBg = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentAmber = Color(EditingBayTokens.statusWarn);
  static const Color _accentGreen = Color(EditingBayTokens.statusOk);
  static const Color _accentRed = Color(EditingBayTokens.statusError);
  static const Color _accentBlue = Color(EditingBayTokens.statusInfo);

  final I023PulseMultiRunSoakReport baseline;
  final I023PulseMultiRunSoakReport candidate;
  final String baselineLabel;
  final String candidateLabel;
  final VoidCallback? onRecheckRequested;

  @override
  Widget build(BuildContext context) {
    I023PulseSoakTrendComparisonReport? report;
    String? failClosedError;
    try {
      report = I023PulseSoakTrendComparator.compare(
        baseline: baseline,
        candidate: candidate,
        baselineLabel: baselineLabel,
        candidateLabel: candidateLabel,
      );
    } on ArgumentError catch (e) {
      failClosedError = e.toString();
    } on StateError catch (e) {
      failClosedError = e.toString();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildHonestyBanner(report),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'I-023 多轮 Pulse Soak 趋势对比审计（只读）',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (onRecheckRequested != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: OutlinedButton.icon(
                    key: recheckButtonKey,
                    onPressed: onRecheckRequested,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _textPrimary,
                      side: const BorderSide(color: _borderColor),
                      backgroundColor: _cardBg,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('重新对比趋势'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (failClosedError != null)
            _buildFailClosedCard(failClosedError)
          else if (report != null)
            _buildReportBody(report),
        ],
      ),
    );
  }

  Widget _buildHonestyBanner(I023PulseSoakTrendComparisonReport? report) {
    final clockSource = report?.clockSource ?? i023ExpectedPulseClockSource;
    final physicalVerified = report?.physicalPresentationVerified ?? false;
    final closed = report?.i023Closed ?? false;
    final linuxOnly = report?.verifiedOnLinuxNullSinkOnly ?? true;
    final singleSufficient = report?.singleRunPassIsSufficient ?? false;
    final provesHw = report?.provesPhysicalHardwareFix ?? false;

    return Container(
      key: honestyBannerKey,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.statusWarn).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentAmber.withValues(alpha: 0.55)),
      ),
      child: Text(
        '不可关闭诚实口径（仅云端 Linux null-sink 趋势对比，绝非真机硬件修复或 I-023 关闭）：'
        'clockSource=$clockSource · '
        'physicalPresentationVerified=$physicalVerified · '
        'i023Closed=$closed · '
        'verifiedOnLinuxNullSinkOnly=$linuxOnly · '
        'singleRunPassIsSufficient=$singleSufficient · '
        'provesPhysicalHardwareFix=$provesHw',
        style: const TextStyle(
          color: _accentAmber,
          fontSize: 12,
          height: 1.4,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildFailClosedCard(String errorText) {
    return Container(
      key: failClosedBlockKey,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.statusError).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentRed.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Fail-Closed 拦截：趋势对比输入未通过完整性校验',
            style: TextStyle(
              color: _accentRed,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            errorText,
            style: const TextStyle(color: _textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Color _verdictColor(I023SoakTrendVerdict verdict) {
    return switch (verdict) {
      I023SoakTrendVerdict.improved => _accentGreen,
      I023SoakTrendVerdict.unchanged => _accentBlue,
      I023SoakTrendVerdict.regressed => _accentRed,
      I023SoakTrendVerdict.insufficientEvidence => _accentAmber,
    };
  }

  Widget _buildReportBody(I023PulseSoakTrendComparisonReport report) {
    final badgeColor = _verdictColor(report.verdict);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Container(
                    key: verdictBadgeKey,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: badgeColor),
                    ),
                    child: Text(
                      'verdict=${report.verdict.name}',
                      style: TextStyle(
                        color: badgeColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    'schema=${report.schema}',
                    style: const TextStyle(color: _textSecondary, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${report.baselineLabel} (${report.baselineTotalRuns} runs, 间歇率 '
                '${(report.baselineIntermittencyRate * 100).toStringAsFixed(1)}%) → '
                '${report.candidateLabel} (${report.candidateTotalRuns} runs, 间歇率 '
                '${(report.candidateIntermittencyRate * 100).toStringAsFixed(1)}%, '
                'Δ=${(report.deltaIntermittencyRate * 100).toStringAsFixed(1)}%)',
                style: const TextStyle(color: _textPrimary, fontSize: 13),
              ),
              if (report.regressedPhases.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  '退化阶段（不可被总和掩盖）：${report.regressedPhases.map((p) => p.name).join(', ')}',
                  style: const TextStyle(
                    color: _accentRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (report.improvedPhases.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  '改善阶段：${report.improvedPhases.map((p) => p.name).join(', ')}',
                  style: const TextStyle(color: _accentGreen, fontSize: 12),
                ),
              ],
              if (report.blockingReasons.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  '阻断原因：${report.blockingReasons.join(' | ')}',
                  style: const TextStyle(color: _accentAmber, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                '五阶段增量对照（I023PulseLifecyclePhase）',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              for (final delta in report.phaseDeltas) _buildPhaseRow(delta),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPhaseRow(I023PhaseTrendDelta delta) {
    final rowColor = delta.regressed
        ? _accentRed
        : (delta.improved ? _accentGreen : _textSecondary);
    final statusLabel = delta.regressed
        ? 'REGRESSED'
        : (delta.improved ? 'IMPROVED' : 'UNCHANGED');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 112,
            child: Text(
              delta.phase.name,
              style: TextStyle(
                color: rowColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '受影响轮次 ${delta.baselineAffectedRunCount}→${delta.candidateAffectedRunCount} '
              '(Δ${delta.deltaAffectedRunCount}) · '
              '总 underrun ${delta.baselineTotalUnderruns}→${delta.candidateTotalUnderruns} '
              '(Δ${delta.deltaTotalUnderruns}) · '
              '单轮峰值 ${delta.baselineMaxSingleRunUnderruns}→${delta.candidateMaxSingleRunUnderruns}',
              style: const TextStyle(color: _textSecondary, fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            statusLabel,
            style: TextStyle(
              color: rowColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
