/// Pure-Flutter read-only I-023 PulseAudio underrun lifecycle-phase diagnostic
/// strip.
///
/// Directly imports the pure-Dart [I023PulseUnderrunPhaseClassifier] without
/// pulling in native runtime barrels, keeps a non-dismissible honesty banner
/// pinned at the top, provides zero write toggles or switches, and fails closed
/// on forged telemetry samples.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
// Intentional direct pure-Dart subpath import to keep Web-safety without pulling native runtime barrels.
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

class AudioI023UnderrunPhaseStrip extends StatefulWidget {
  const AudioI023UnderrunPhaseStrip({
    super.key,
    required this.samples,
    this.maxRecoveryWindowMs = 250,
  });

  final List<I023PulsePhaseSample> samples;
  final int maxRecoveryWindowMs;

  @override
  State<AudioI023UnderrunPhaseStrip> createState() =>
      _AudioI023UnderrunPhaseStripState();
}

class _AudioI023UnderrunPhaseStripState
    extends State<AudioI023UnderrunPhaseStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  I023PulseUnderrunPhaseReport? _report;
  String? _rejectionMessage;

  @override
  void initState() {
    super.initState();
    _evaluateSamples();
  }

  @override
  void didUpdateWidget(covariant AudioI023UnderrunPhaseStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.samples != widget.samples ||
        oldWidget.maxRecoveryWindowMs != widget.maxRecoveryWindowMs) {
      _evaluateSamples();
    }
  }

  void _evaluateSamples() {
    try {
      final report = I023PulseUnderrunPhaseClassifier.evaluate(
        widget.samples,
        maxRecoveryWindowMs: widget.maxRecoveryWindowMs,
      );
      setState(() {
        _report = report;
        _rejectionMessage = null;
      });
    } on ArgumentError catch (e) {
      setState(() {
        _report = null;
        _rejectionMessage = '样本校验已拒绝：${e.message ?? e.toString()}';
      });
    } on StateError catch (e) {
      setState(() {
        _report = null;
        _rejectionMessage = '样本状态已拒绝：${e.message}';
      });
    }
  }

  String _phaseLabel(I023PulseLifecyclePhase phase) {
    switch (phase) {
      case I023PulseLifecyclePhase.startup:
        return 'startup · 启动';
      case I023PulseLifecyclePhase.resume:
        return 'resume · 恢复';
      case I023PulseLifecyclePhase.seek:
        return 'seek · 跳转';
      case I023PulseLifecyclePhase.deviceRebind:
        return 'deviceRebind · 设备重绑';
      case I023PulseLifecyclePhase.steadyState:
        return 'steadyState · 稳态';
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final rejection = _rejectionMessage;

    return Container(
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text(
            '音频 I-023 Underrun 分阶段只读诊断',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            key: const ValueKey<String>('i023_phase_honesty_banner'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _accentWarn.withValues(alpha: 0.7)),
            ),
            child: const Wrap(
              spacing: 12,
              runSpacing: 6,
              children: <Widget>[
                Text(
                  'clockSource: pulse-service-noninterpolated',
                  style: TextStyle(color: _textPrimary, fontSize: 12),
                ),
                Text(
                  'physicalPresentationVerified: false',
                  style: TextStyle(color: _accentWarn, fontSize: 12),
                ),
                Text(
                  'i023Closed: false',
                  style: TextStyle(color: _accentWarn, fontSize: 12),
                ),
                Text(
                  'verifiedOnLinuxNullSinkOnly: true',
                  style: TextStyle(color: _textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                key: const ValueKey<String>('i023_phase_reevaluate_button'),
                height: 48,
                child: ElevatedButton(
                  onPressed: _evaluateSamples,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(152, 48),
                    backgroundColor: const Color(EditingBayTokens.accent),
                    foregroundColor: _textPrimary,
                  ),
                  child: const Text('重新评估分阶段样本'),
                ),
              ),
              if (report != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: (report.passed ? _accentReady : _accentBlocked)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: report.passed ? _accentReady : _accentBlocked,
                    ),
                  ),
                  child: Text(
                    report.passed
                        ? '样本评估通过（共 ${report.totalSamples} 条，新增 underrun ${report.totalNewUnderruns}）'
                        : '检测到未恢复卡顿或超窗（新增 underrun ${report.totalNewUnderruns}）',
                    style: TextStyle(
                      color: report.passed ? _accentReady : _accentBlocked,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          if (rejection != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const ValueKey<String>('i023_phase_rejection_banner'),
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _accentBlocked),
              ),
              child: Text(
                rejection,
                style: const TextStyle(color: _accentBlocked, fontSize: 12),
              ),
            ),
          ],
          if (report != null) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (final phase in I023PulseLifecyclePhase.values)
                  _buildBucketCard(report.bucketFor(phase)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBucketCard(I023PulsePhaseBucket bucket) {
    final hasIssue = bucket.unrecoveredStalls > 0 || bucket.underrunEvents > 0;
    final accent = bucket.unrecoveredStalls > 0
        ? _accentBlocked
        : (hasIssue ? _accentWarn : _accentReady);

    return Container(
      key: ValueKey<String>('i023_phase_bucket_${bucket.phase.name}'),
      width: 176,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            _phaseLabel(bucket.phase),
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '样本数：${bucket.sampleCount}',
            style: const TextStyle(color: _textMuted, fontSize: 12),
          ),
          Text(
            'Underrun：${bucket.underrunEvents}',
            style: TextStyle(color: accent, fontSize: 12),
          ),
          Text(
            '最大恢复：${bucket.maxRecoveryMs} ms',
            style: const TextStyle(color: _textMuted, fontSize: 12),
          ),
          Text(
            '未恢复卡顿：${bucket.unrecoveredStalls}',
            style: TextStyle(
              color: bucket.unrecoveredStalls > 0
                  ? _accentBlocked
                  : _textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
