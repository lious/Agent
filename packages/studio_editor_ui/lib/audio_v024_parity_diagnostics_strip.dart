/// Pure-Flutter read-only inline diagnostics strip for V-024 / I-060 Slice 3
/// automation + I-009 manual gain parity.
///
/// Directly wires [dsp.V024AutomationManualGainParityHarness] without touching
/// platform I/O or FFI, without opening modal dialogs, and without exposing
/// any Limiter official gate switch, `syncLock` toggle, or audio-path mutation.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

enum _V024ParityFilter { all, failed, passed }

class AudioV024ParityDiagnosticsStrip extends StatefulWidget {
  const AudioV024ParityDiagnosticsStrip({
    super.key,
    this.initialReport,
    this.sampleRate = 48000,
    this.durationSeconds = 1.5,
    this.runDiagnostics,
    this.onSummaryCopied,
  });

  static const Key stripKey = Key('audio-v024-parity-diagnostics-strip');
  static const Key honestyBannerKey = Key('v024-parity-honesty-banner');
  static const Key runButtonKey = Key('v024-parity-run-button');
  static const Key copySummaryButtonKey = Key('a22-v024-parity-copy-summary');
  static const Key copiedBadgeKey = Key('a22-v024-parity-copied-badge');
  static const Key statusBadgeKey = Key('a22-v024-parity-status-badge');
  static const Key errorBannerKey = Key('a22-v024-parity-error-banner');
  static const Key filterAllKey = Key('a22-v024-parity-filter-all');
  static const Key filterFailedKey = Key('a22-v024-parity-filter-failed');
  static const Key filterPassedKey = Key('a22-v024-parity-filter-passed');
  static const Key filterEmptyKey = Key('a22-v024-parity-filter-empty');

  /// Fixed read-only honesty invariants locked into both the UI banner and the
  /// deterministic clipboard summary. Local Linux CPU parity evidence never
  /// enables the default-export limiter, flips the official V-024 gate, or
  /// closes I-023.
  static const List<String> permanentHonestyLocks = <String>[
    'defaultExportUsesLimiter=false',
    'v024OfficialGateFlipped=false',
    'verifiedOnLinuxCpuOnly=true',
    'canFlipOfficialExportGate=false',
    'i023Closed=false',
  ];

  /// Pure deterministic, zero-timestamp plain-text summary suitable for
  /// read-only clipboard export.
  static String buildDeterministicParitySummary(
    dsp.V024AutomationManualGainParityReport report,
  ) {
    final int passedCount =
        report.scenarios.where((s) => s.passed).length;
    final int failedCount = report.scenarios.length - passedCount;
    final StringBuffer buffer = StringBuffer()
      ..writeln('Audio V-024 Parity Diagnostics Summary (Read-Only)')
      ..writeln(
        'sampleRate=${report.sampleRate} '
        'durationSeconds=${report.durationSeconds.toStringAsFixed(2)} '
        'allPassed=${report.allPassed} '
        'i009ManualGainPreserved=${report.i009ManualGainPreserved}',
      )
      ..writeln(
        'scenariosTotal=${report.scenarios.length} '
        'scenariosPassed=$passedCount '
        'scenariosFailed=$failedCount',
      )
      ..writeln('honestyLocks=${permanentHonestyLocks.join(', ')}');

    for (final s in report.scenarios) {
      buffer.writeln(
        'scenario=${s.scenarioId} '
        'passed=${s.passed} '
        'ceilingDb=${s.ceilingDb.toStringAsFixed(2)} '
        'truePeakDbtp=${s.measuredTruePeakDbtp.toStringAsFixed(2)} '
        'preview512MaxDiff=${s.preview512VsExportMaxDiff.toStringAsExponential(2)} '
        'preview1024MaxDiff=${s.preview1024VsExportMaxDiff.toStringAsExponential(2)} '
        'defaultBypassMaxDiff=${s.defaultExportBypassMaxDiff.toStringAsExponential(2)} '
        'manualGainPreserved=${s.manualGainPreserved}',
      );
    }

    return buffer.toString().trimRight();
  }

  final dsp.V024AutomationManualGainParityReport? initialReport;
  final int sampleRate;
  final double durationSeconds;
  final dsp.V024AutomationManualGainParityReport Function()? runDiagnostics;
  final VoidCallback? onSummaryCopied;

  @override
  State<AudioV024ParityDiagnosticsStrip> createState() =>
      _AudioV024ParityDiagnosticsStripState();
}

class _AudioV024ParityDiagnosticsStripState
    extends State<AudioV024ParityDiagnosticsStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _bgRaised = Color(EditingBayTokens.surfaceRaised);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accent = Color(EditingBayTokens.accent);
  static const Color _onAccent = Color(EditingBayTokens.onAccent);
  static const Color _accentPass = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentFail = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  dsp.V024AutomationManualGainParityReport? _report;
  String? _error;
  _V024ParityFilter _filter = _V024ParityFilter.all;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _report = widget.initialReport;
  }

  @override
  void didUpdateWidget(covariant AudioV024ParityDiagnosticsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialReport != widget.initialReport) {
      if (widget.initialReport != null) {
        _report = widget.initialReport;
      }
      _copiedSummary = false;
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
        _copiedSummary = false;
      });
    } catch (e) {
      setState(() {
        _error = '本地纯 Dart 诊断运行失败：$e';
        _copiedSummary = false;
      });
    }
  }

  void _selectFilter(_V024ParityFilter next) {
    if (_filter == next && !_copiedSummary) {
      return;
    }
    setState(() {
      _filter = next;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary(
    dsp.V024AutomationManualGainParityReport report,
  ) async {
    final String summary =
        AudioV024ParityDiagnosticsStrip.buildDeterministicParitySummary(report);
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
    widget.onSummaryCopied?.call();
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

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _V024ParityFilter value,
  }) {
    final bool selected = _filter == value;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        label: label,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(8),
          onTap: () => _selectFilter(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? _accent.withValues(alpha: 0.18) : _bgRaised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected ? _accent : _borderColor,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _accent : _textPrimary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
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
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                s.scenarioId,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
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
    final bool canCopySummary = report != null && _error == null;

    final int totalCount = report?.scenarios.length ?? 0;
    final int passedCount =
        report?.scenarios.where((s) => s.passed).length ?? 0;
    final int failedCount = totalCount - passedCount;

    final List<dsp.V024AutomationParityScenarioResult> visibleScenarios =
        report == null
            ? const <dsp.V024AutomationParityScenarioResult>[]
            : report.scenarios.where((s) {
                switch (_filter) {
                  case _V024ParityFilter.all:
                    return true;
                  case _V024ParityFilter.failed:
                    return !s.passed;
                  case _V024ParityFilter.passed:
                    return s.passed;
                }
              }).toList(growable: false);

    return Material(
      color: _bgSurface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Container(
        key: AudioV024ParityDiagnosticsStrip.stripKey,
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
            Semantics(
              liveRegion: true,
              child: Container(
                key: AudioV024ParityDiagnosticsStrip.honestyBannerKey,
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
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    enabled: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: FilledButton(
                        key: AudioV024ParityDiagnosticsStrip.runButtonKey,
                        onPressed: _runHarness,
                        style: FilledButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: _onAccent,
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                        ),
                        child: const Text('运行本地纯 Dart 诊断'),
                      ),
                    ),
                  ),
                ),
                if (canCopySummary)
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: EditingBayTokens.minTouch,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        child: OutlinedButton(
                          key: AudioV024ParityDiagnosticsStrip
                              .copySummaryButtonKey,
                          onPressed: () => _copySummary(report),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _textPrimary,
                            side: const BorderSide(color: _borderColor),
                            minimumSize: const Size(
                              EditingBayTokens.minTouch,
                              EditingBayTokens.minTouch,
                            ),
                          ),
                          child: const Text('复制只读摘要'),
                        ),
                      ),
                    ),
                  ),
                if (canCopySummary && _copiedSummary)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: AudioV024ParityDiagnosticsStrip.copiedBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _accentPass.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _accentPass.withValues(alpha: 0.5),
                        ),
                      ),
                      child: const Text(
                        '已复制只读摘要',
                        style: TextStyle(
                          color: _accentPass,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: AudioV024ParityDiagnosticsStrip.errorBannerKey,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _bgCard,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _accentFail),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: _accentFail, fontSize: 12),
                  ),
                ),
              ),
            ],
            if (report != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: AudioV024ParityDiagnosticsStrip.statusBadgeKey,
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
                  ),
                  Text(
                    '${report.sampleRate} Hz · ${report.durationSeconds.toStringAsFixed(2)}s · 共 ${report.scenarios.length} 组场景',
                    style: const TextStyle(color: _textMuted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildFilterChip(
                    key: AudioV024ParityDiagnosticsStrip.filterAllKey,
                    label: '全部场景 ($totalCount)',
                    value: _V024ParityFilter.all,
                  ),
                  _buildFilterChip(
                    key: AudioV024ParityDiagnosticsStrip.filterFailedKey,
                    label: '仅未通过 ($failedCount)',
                    value: _V024ParityFilter.failed,
                  ),
                  _buildFilterChip(
                    key: AudioV024ParityDiagnosticsStrip.filterPassedKey,
                    label: '仅通过 ($passedCount)',
                    value: _V024ParityFilter.passed,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (visibleScenarios.isEmpty)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: AudioV024ParityDiagnosticsStrip.filterEmptyKey,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _bgCard,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: const Text(
                      '当前筛选条件下无匹配场景。',
                      style: TextStyle(color: _textMuted, fontSize: 12),
                    ),
                  ),
                )
              else
                Column(
                  key: const Key('v024-parity-scenario-list'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final scenario in visibleScenarios)
                      _buildScenarioCard(scenario),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
