// ignore_for_file: implementation_imports

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_sdk/src/audio/i023_pulse_closure_evidence_gate.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

/// Pure Flutter/Dart read-only inline strip for I-023 Slice 7 PulseAudio
/// closure-readiness evidence bundle & external blocking gate evaluation.
///
/// - Imports pure-Dart `studio_sdk/src/audio/*` sub-libraries directly without
///   importing the `studio_sdk.dart` barrel (zero platform I/O or FFI).
/// - Displays a permanent, non-dismissible 7-invariant honesty banner.
/// - Strictly read-only (zero write toggles/sliders), zero modal overlays,
///   all interactive touch targets `>= 48x48dp`.
class AudioI023ClosureEvidenceGateStrip extends StatelessWidget {
  const AudioI023ClosureEvidenceGateStrip({
    super.key,
    required this.soakReport,
    this.trendReport,
    this.releaseCandidateLabel = 'linux-null-sink-candidate',
    this.onRecheckRequested,
  });

  static const Key honestyBannerKey = Key('audio_i023_closure_gate_honesty_banner');
  static const Key recheckButtonKey = Key('audio_i023_closure_gate_recheck_button');
  static const Key failClosedBlockKey = Key('audio_i023_closure_gate_fail_closed');

  static const Color _surfaceBg = Color(EditingBayTokens.canvas);
  static const Color _cardBg = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentAmber = Color(EditingBayTokens.statusWarn);
  static const Color _accentGreen = Color(EditingBayTokens.statusOk);
  static const Color _accentRed = Color(EditingBayTokens.statusError);

  final I023PulseMultiRunSoakReport soakReport;
  final I023PulseSoakTrendComparisonReport? trendReport;
  final String releaseCandidateLabel;
  final VoidCallback? onRecheckRequested;

  @override
  Widget build(BuildContext context) {
    I023PulseClosureEvidenceReport? report;
    String? failClosedError;
    try {
      report = I023PulseClosureEvidenceGate.evaluate(
        soakReport: soakReport,
        trendReport: trendReport,
        releaseCandidateLabel: releaseCandidateLabel,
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
                  'I-023 关闭证据门禁与外部签核阻断审计（只读）',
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
                    icon: const Icon(Icons.verified_outlined, size: 18),
                    label: const Text('重新校验关闭证据'),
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

  Widget _buildHonestyBanner(I023PulseClosureEvidenceReport? report) {
    final canClose = report?.canCloseI023 ?? false;
    final closed = report?.i023Closed ?? false;
    final physicalVerified = report?.physicalPresentationVerified ?? false;
    final linuxOnly = report?.verifiedOnLinuxNullSinkOnly ?? true;
    final singleSufficient = report?.singleRunPassIsSufficient ?? false;
    final provesHw = report?.provesPhysicalHardwareFix ?? false;
    final clockSource = report?.clockSource ?? i023ExpectedPulseClockSource;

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
        '不可关闭诚实口径（仅云端 Linux null-sink 证据汇总，绝不关闭 I-023）：'
        'canCloseI023=$canClose · '
        'i023Closed=$closed · '
        'physicalPresentationVerified=$physicalVerified · '
        'verifiedOnLinuxNullSinkOnly=$linuxOnly · '
        'singleRunPassIsSufficient=$singleSufficient · '
        'provesPhysicalHardwareFix=$provesHw · '
        'clockSource=$clockSource',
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
            'Fail-Closed 拦截：关闭证据输入未通过完整性校验',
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

  Widget _buildReportBody(I023PulseClosureEvidenceReport report) {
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
              Text(
                '候选版本：${report.releaseCandidateLabel} · '
                'linuxNullSinkSoakPassed=${report.linuxNullSinkSoakPassed} · '
                'trendVerdict=${report.trendVerdict?.name ?? 'none'}',
                style: TextStyle(
                  color: report.linuxNullSinkSoakPassed ? _accentGreen : _accentAmber,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Soak 轮次：通过 ${report.soakPassedRuns} / 总计 ${report.soakTotalRuns} '
                '（失败 ${report.soakFailedRuns}，间歇率 '
                '${(report.soakIntermittencyRate * 100).toStringAsFixed(1)}%） · '
                'schema=${report.schema}',
                style: const TextStyle(color: _textPrimary, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Text(
                'evidenceSha256=${report.evidenceSha256}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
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
              Text(
                '剩余外部与本地阻断门禁（${report.remainingBlockingGates.length} 项，禁止跳过）：',
                style: const TextStyle(
                  color: _accentRed,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final gate in report.remainingBlockingGates)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.statusError).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _accentRed.withValues(alpha: 0.65)),
                      ),
                      child: Text(
                        gate,
                        style: const TextStyle(
                          color: _accentRed,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
