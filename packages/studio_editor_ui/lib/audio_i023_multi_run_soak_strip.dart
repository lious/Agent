/// Pure-Flutter read-only I-023 multi-run PulseAudio startup/resume underrun
/// soak-gate diagnostic strip.
///
/// Directly imports the pure-Dart Web-safe sub-libraries under
/// `package:studio_sdk/src/audio/` without importing the `studio_sdk.dart`
/// barrel, without modal dialogs, without write toggles, and with five
/// permanent non-dismissible honesty invariants.
library;

// ignore_for_file: implementation_imports
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

class AudioI023MultiRunSoakStrip extends StatefulWidget {
  const AudioI023MultiRunSoakStrip({
    super.key,
    required this.runs,
    this.minRequiredRuns = i023MinimumSoakRunsFloor,
    this.onReportUpdated,
    this.onEvaluationError,
  });

  final List<I023PulseSoakRunInput> runs;
  final int minRequiredRuns;
  final ValueChanged<I023PulseMultiRunSoakReport>? onReportUpdated;
  final ValueChanged<String>? onEvaluationError;

  @override
  State<AudioI023MultiRunSoakStrip> createState() =>
      _AudioI023MultiRunSoakStripState();
}

class _AudioI023MultiRunSoakStripState
    extends State<AudioI023MultiRunSoakStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentPass = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  I023PulseMultiRunSoakReport? _report;
  String? _evaluationError;

  @override
  void initState() {
    super.initState();
    _evaluate(notifyPostFrame: true);
  }

  @override
  void didUpdateWidget(covariant AudioI023MultiRunSoakStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.runs != widget.runs ||
        oldWidget.minRequiredRuns != widget.minRequiredRuns) {
      _evaluate(notifyPostFrame: false);
    }
  }

  void _evaluate({required bool notifyPostFrame}) {
    try {
      final nextReport = I023PulseMultiRunSoakEvaluator.evaluate(
        widget.runs,
        minRequiredRuns: widget.minRequiredRuns,
      );
      _report = nextReport;
      _evaluationError = null;
      if (notifyPostFrame) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onReportUpdated?.call(nextReport);
          }
        });
      } else {
        widget.onReportUpdated?.call(nextReport);
      }
    } on ArgumentError catch (e) {
      final message = e.toString();
      _report = null;
      _evaluationError = message;
      if (notifyPostFrame) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onEvaluationError?.call(message);
          }
        });
      } else {
        widget.onEvaluationError?.call(message);
      }
    }
  }

  void _rerunEvaluation() {
    setState(() {
      _evaluate(notifyPostFrame: false);
    });
  }

  String _phaseLabel(I023PulseLifecyclePhase phase) {
    switch (phase) {
      case I023PulseLifecyclePhase.startup:
        return 'startup（启动）';
      case I023PulseLifecyclePhase.resume:
        return 'resume（恢复）';
      case I023PulseLifecyclePhase.seek:
        return 'seek（定位）';
      case I023PulseLifecyclePhase.deviceRebind:
        return 'deviceRebind（设备重绑）';
      case I023PulseLifecyclePhase.steadyState:
        return 'steadyState（稳态）';
    }
  }

  Widget _buildBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildMetricTile(String label, String value, {Color? valueColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(color: _textMuted, fontSize: 11)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? _textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final error = _evaluationError;
    final clockSource = report?.clockSource ?? i023ExpectedPulseClockSource;
    final physicalVerified = report?.physicalPresentationVerified ?? false;
    final i023Closed = report?.i023Closed ?? false;
    final linuxNullSinkOnly = report?.verifiedOnLinuxNullSinkOnly ?? true;
    final singleRunSufficient = report?.singleRunPassIsSufficient ?? false;

    final statusColor = error != null
        ? _accentBlocked
        : (report!.soakGatePassed ? _accentPass : _accentBlocked);
    final statusLabel = error != null
        ? 'Fail-Closed 输入阻断'
        : (report!.soakGatePassed ? '多轮 Soak 门禁通过（仅 Linux 虚拟槽）' : '多轮 Soak 门禁未通过');

    return Container(
      key: const Key('audio_i023_multi_run_soak_strip'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: const Key('i023_soak_honesty_banner'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _accentWarn.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _accentWarn.withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '固定只读诚实口径声明（不可关闭）',
                  style: TextStyle(
                    color: _accentWarn,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'clockSource: $clockSource · '
                  'physicalPresentationVerified: $physicalVerified · '
                  'i023Closed: $i023Closed · '
                  'verifiedOnLinuxNullSinkOnly: $linuxNullSinkOnly · '
                  'singleRunPassIsSufficient: $singleRunSufficient',
                  style: const TextStyle(color: _textPrimary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'I-023 多轮 PulseAudio 启动/恢复 Underrun Soak 门禁诊断',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _buildBadge(statusLabel, statusColor),
            ],
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: ElevatedButton(
              key: const Key('i023_soak_rerun_btn'),
              onPressed: _rerunEvaluation,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: _bgCard,
                foregroundColor: _textPrimary,
                side: const BorderSide(color: _borderColor),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
              child: const Text('重新评估多轮 Soak'),
            ),
          ),
          const SizedBox(height: 12),
          if (error != null)
            Container(
              key: const Key('i023_soak_fail_closed_error_card'),
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _accentBlocked.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _accentBlocked.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Fail-Closed 评估阻断（ArgumentError）',
                    style: TextStyle(
                      color: _accentBlocked,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    error,
                    style: const TextStyle(color: _textPrimary, fontSize: 12),
                  ),
                ],
              ),
            )
          else if (report != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildMetricTile(
                  '门禁结果',
                  'soakGatePassed: ${report.soakGatePassed}',
                  valueColor: report.soakGatePassed
                      ? _accentPass
                      : _accentBlocked,
                ),
                _buildMetricTile(
                  '轮次进度',
                  '${report.totalRuns} / ${report.minRequiredRuns}',
                  valueColor: report.totalRuns >= report.minRequiredRuns
                      ? _accentPass
                      : _accentBlocked,
                ),
                _buildMetricTile('通过轮次', '${report.passedRuns}'),
                _buildMetricTile(
                  '失败轮次',
                  '${report.failedRuns}',
                  valueColor: report.failedRuns > 0
                      ? _accentBlocked
                      : _accentPass,
                ),
                _buildMetricTile(
                  '间歇失败率',
                  '${(report.intermittencyRate * 100).toStringAsFixed(1)}%',
                  valueColor: report.intermittencyRate > 0
                      ? _accentWarn
                      : _accentPass,
                ),
              ],
            ),
            if (report.failureReasons.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _accentBlocked.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _accentBlocked.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '失败与反粉饰阻断原因',
                      style: TextStyle(
                        color: _accentBlocked,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final reason in report.failureReasons)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '• $reason',
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '五阶段多轮 Underrun 汇总',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final phase in I023PulseLifecyclePhase.values)
                    Builder(
                      builder: (context) {
                        final summary = report.summaryFor(phase);
                        final hasIssue =
                            summary.affectedRunCount > 0 ||
                            summary.totalUnderruns > 0;
                        return Container(
                          key: Key('i023_soak_phase_${phase.name}'),
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _bgSurface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: hasIssue
                                  ? _accentBlocked.withValues(alpha: 0.5)
                                  : _borderColor,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  _phaseLabel(phase),
                                  style: const TextStyle(
                                    color: _textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: Text(
                                  '受影响轮次: ${summary.affectedRunCount}'
                                  '${summary.affectedRunIds.isEmpty ? '' : ' (${summary.affectedRunIds.join(', ')})'}',
                                  style: TextStyle(
                                    color: hasIssue
                                        ? _accentBlocked
                                        : _textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  '总欠载: ${summary.totalUnderruns} · 单轮峰值: ${summary.maxSingleRunUnderruns}',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: hasIssue
                                        ? _accentWarn
                                        : _textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
