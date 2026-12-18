/// Pure-Flutter read-only inline diagnostics strip for V-024 / I-060 Slice 3
/// automation + I-009 manual gain parity.
///
/// Directly wires [dsp.V024AutomationManualGainParityHarness] without touching
/// platform I/O or FFI, without opening modal dialogs, and without exposing
/// any Limiter official gate switch, `syncLock` toggle, or audio-path mutation.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;

class AudioV024ParityDiagnosticsStrip extends StatefulWidget {
  const AudioV024ParityDiagnosticsStrip({
    super.key,
    this.initialReport,
    this.sampleRate = 48000,
    this.durationSeconds = 1.5,
    this.runDiagnostics,
  });

  final dsp.V024AutomationManualGainParityReport? initialReport;
  final int sampleRate;
  final double durationSeconds;
  final dsp.V024AutomationManualGainParityReport Function()? runDiagnostics;

  @override
  State<AudioV024ParityDiagnosticsStrip> createState() =>
      _AudioV024ParityDiagnosticsStripState();
}

class _AudioV024ParityDiagnosticsStripState
    extends State<AudioV024ParityDiagnosticsStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentPass = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentFail = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  dsp.V024AutomationManualGainParityReport? _report;
  String? _error;

  @override
  void initState() {
    super.initState();
    _report = widget.initialReport;
  }

  @override
  void didUpdateWidget(covariant AudioV024ParityDiagnosticsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialReport != widget.initialReport &&
        widget.initialReport != null) {
      _report = widget.initialReport;
    }
  }

  void _runHarness() {
    try {
      final report = widget.runDiagnostics != null
          ? widget.runDiagnostics!()
          : dsp.V024AutomationManualGainParityHarness.run(
              sampleRate: widget.sampleRate,
              durationSeconds: widget.durationSeconds,
            );
      setState(() {
        _report = report;
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = '本地纯 Dart 诊断运行失败：$e';
      });
    }
  }

  Widget _buildHonestyChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _accentWarn.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _accentWarn.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: _accentWarn,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildScenarioCard(dsp.V024AutomationParityScenarioResult s) {
    final badgeColor = s.passed ? _accentPass : _accentFail;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: s.passed ? _borderColor : _accentFail.withValues(alpha: 0.8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.scenarioId,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  s.passed ? '通过' : '未通过',
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                '上限 ${s.ceilingDb.toStringAsFixed(2)} dB · 实测真峰值 ${s.measuredTruePeakDbtp.toStringAsFixed(2)} dBTP',
                style: const TextStyle(color: _textMuted, fontSize: 11),
              ),
              Text(
                'preview512 最大差 ${s.preview512VsExportMaxDiff.toStringAsExponential(2)}',
                style: const TextStyle(color: _textPrimary, fontSize: 11),
              ),
              Text(
                'preview1024 最大差 ${s.preview1024VsExportMaxDiff.toStringAsExponential(2)}',
                style: const TextStyle(color: _textPrimary, fontSize: 11),
              ),
              Text(
                '默认导出旁路差 ${s.defaultExportBypassMaxDiff.toStringAsExponential(2)}',
                style: const TextStyle(color: _textPrimary, fontSize: 11),
              ),
              Text(
                'I-009 手动增益保留：${s.manualGainPreserved ? "是" : "否"}',
                style: TextStyle(
                  color: s.manualGainPreserved ? _accentPass : _accentFail,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final defaultExportUsesLimiter = report?.defaultExportUsesLimiter ?? false;
    final v024OfficialGateFlipped = report?.v024OfficialGateFlipped ?? false;
    final verifiedOnLinuxCpuOnly = report?.verifiedOnLinuxCpuOnly ?? true;

    return Container(
      key: const Key('audio-v024-parity-diagnostics-strip'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '音频 V-024 自动化与手动增益一致度只读诊断',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            key: const Key('v024-parity-honesty-banner'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _accentWarn.withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '固定诚实口径（只读，不提供 Limiter 门禁或 syncLock 开关）',
                  style: TextStyle(
                    color: _accentWarn,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildHonestyChip(
                      'defaultExportUsesLimiter: $defaultExportUsesLimiter',
                    ),
                    _buildHonestyChip(
                      'v024OfficialGateFlipped: $v024OfficialGateFlipped',
                    ),
                    _buildHonestyChip(
                      'verifiedOnLinuxCpuOnly: $verifiedOnLinuxCpuOnly',
                    ),
                    _buildHonestyChip('I-023 仍开放'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: FilledButton(
                key: const Key('v024-parity-run-button'),
                onPressed: _runHarness,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                child: const Text('运行本地纯 Dart 诊断'),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(color: _accentFail, fontSize: 12),
            ),
          ],
          if (report != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (report.allPassed ? _accentPass : _accentFail)
                        .withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    report.allPassed ? '本地纯 Dart 场景全部通过' : '存在未通过场景',
                    style: TextStyle(
                      color: report.allPassed ? _accentPass : _accentFail,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${report.sampleRate} Hz · ${report.durationSeconds.toStringAsFixed(2)}s · 共 ${report.scenarios.length} 组场景',
                    style: const TextStyle(color: _textMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Column(
              key: const Key('v024-parity-scenario-list'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final scenario in report.scenarios)
                  _buildScenarioCard(scenario),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
