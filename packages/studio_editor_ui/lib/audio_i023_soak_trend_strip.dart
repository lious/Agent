// ignore_for_file: implementation_imports

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

enum _TrendPhaseFilter { all, regressed, improved, unchanged }

/// Pure Flutter/Dart read-only inline strip for I-023 Slice 6 multi-run
/// PulseAudio soak trend comparison (polished in Slice A20).
///
/// - Imports pure-Dart `studio_sdk/src/audio/*` sub-libraries directly without
///   importing the `studio_sdk.dart` barrel (zero platform I/O or FFI).
/// - Displays a permanent, non-dismissible 6-invariant honesty banner.
/// - Strictly read-only (zero write toggles/sliders), zero modal overlays,
///   all interactive touch targets `>= 48x48dp`.
class AudioI023SoakTrendStrip extends StatefulWidget {
  const AudioI023SoakTrendStrip({
    super.key,
    required this.baseline,
    required this.candidate,
    this.baselineLabel = 'baseline',
    this.candidateLabel = 'candidate',
    this.onRecheckRequested,
    this.onSummaryCopied,
  });

  static const Key stripKey = Key('audio_i023_soak_trend_strip');
  static const Key honestyBannerKey = Key('audio_i023_soak_trend_honesty_banner');
  static const Key verdictBadgeKey = Key('audio_i023_soak_trend_verdict_badge');
  static const Key recheckButtonKey = Key('audio_i023_soak_trend_recheck_button');
  static const Key failClosedBlockKey = Key('audio_i023_soak_trend_fail_closed');

  static const Key copySummaryButtonKey = Key('a20-i023-trend-copy-summary');
  static const Key copiedBadgeKey = Key('a20-i023-trend-copied-badge');
  static const Key filterAllKey = Key('a20-i023-trend-filter-all');
  static const Key filterRegressedKey = Key('a20-i023-trend-filter-regressed');
  static const Key filterImprovedKey = Key('a20-i023-trend-filter-improved');
  static const Key filterUnchangedKey = Key('a20-i023-trend-filter-unchanged');
  static const Key filterEmptyKey = Key('a20-i023-trend-filter-empty');

  static Key phaseItemKey(I023PulseLifecyclePhase phase) =>
      Key('a20-i023-trend-phase-${phase.name}');

  static const List<String> permanentHonestyLocks = <String>[
    'clockSource=pulse-service-noninterpolated',
    'physicalPresentationVerified=false',
    'i023Closed=false',
    'verifiedOnLinuxNullSinkOnly=true',
    'singleRunPassIsSufficient=false',
    'provesPhysicalHardwareFix=false',
  ];

  static String buildDeterministicTrendSummary(
    I023PulseSoakTrendComparisonReport report,
  ) {
    final buffer = StringBuffer()
      ..writeln('I-023 PulseAudio Multi-Run Soak Trend Summary (Read-Only)')
      ..writeln('schema=${report.schema}')
      ..writeln('verdict=${report.verdict.name}')
      ..writeln(
        'comparison=${report.baselineLabel}(${report.baselineTotalRuns} runs, '
        '${(report.baselineIntermittencyRate * 100).toStringAsFixed(1)}%) -> '
        '${report.candidateLabel}(${report.candidateTotalRuns} runs, '
        '${(report.candidateIntermittencyRate * 100).toStringAsFixed(1)}%, '
        'delta=${(report.deltaIntermittencyRate * 100).toStringAsFixed(1)}%)',
      )
      ..writeln(
        'regressedPhases=${report.regressedPhases.isEmpty ? 'none' : report.regressedPhases.map((p) => p.name).join(',')}',
      )
      ..writeln(
        'improvedPhases=${report.improvedPhases.isEmpty ? 'none' : report.improvedPhases.map((p) => p.name).join(',')}',
      )
      ..writeln(
        'blockingReasons=${report.blockingReasons.isEmpty ? 'none' : report.blockingReasons.join('|')}',
      );
    for (final delta in report.phaseDeltas) {
      final status = delta.regressed
          ? 'REGRESSED'
          : (delta.improved ? 'IMPROVED' : 'UNCHANGED');
      buffer.writeln(
        'phase.${delta.phase.name}: status=$status, '
        'affectedRuns=${delta.baselineAffectedRunCount}->${delta.candidateAffectedRunCount}(delta=${delta.deltaAffectedRunCount}), '
        'totalUnderruns=${delta.baselineTotalUnderruns}->${delta.candidateTotalUnderruns}(delta=${delta.deltaTotalUnderruns}), '
        'maxSingleRun=${delta.baselineMaxSingleRunUnderruns}->${delta.candidateMaxSingleRunUnderruns}',
      );
    }
    buffer
      ..writeln('pumpPolicy=pulse-event-poll-max2000us')
      ..writeln('honestyLocks=${permanentHonestyLocks.join('; ')}');
    return buffer.toString().trimRight();
  }

  final I023PulseMultiRunSoakReport baseline;
  final I023PulseMultiRunSoakReport candidate;
  final String baselineLabel;
  final String candidateLabel;
  final VoidCallback? onRecheckRequested;
  final VoidCallback? onSummaryCopied;

  @override
  State<AudioI023SoakTrendStrip> createState() => _AudioI023SoakTrendStripState();
}

class _AudioI023SoakTrendStripState extends State<AudioI023SoakTrendStrip> {
  static const Color _surfaceBg = Color(EditingBayTokens.canvas);
  static const Color _cardBg = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentColor = Color(EditingBayTokens.accent);
  static const Color _onAccentColor = Color(EditingBayTokens.onAccent);
  static const Color _accentAmber = Color(EditingBayTokens.statusWarn);
  static const Color _accentGreen = Color(EditingBayTokens.statusOk);
  static const Color _accentRed = Color(EditingBayTokens.statusError);
  static const Color _accentBlue = Color(EditingBayTokens.statusInfo);

  _TrendPhaseFilter _filter = _TrendPhaseFilter.all;
  bool _copiedSummary = false;

  @override
  void didUpdateWidget(covariant AudioI023SoakTrendStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.baseline != widget.baseline ||
        oldWidget.candidate != widget.candidate ||
        oldWidget.baselineLabel != widget.baselineLabel ||
        oldWidget.candidateLabel != widget.candidateLabel) {
      _copiedSummary = false;
    }
  }

  void _selectFilter(_TrendPhaseFilter next) {
    setState(() {
      _filter = next;
      _copiedSummary = false;
    });
  }

  void _handleRecheck() {
    if (_copiedSummary) {
      setState(() {
        _copiedSummary = false;
      });
    }
    widget.onRecheckRequested?.call();
  }

  Future<void> _copySummary(I023PulseSoakTrendComparisonReport report) async {
    final text = AudioI023SoakTrendStrip.buildDeterministicTrendSummary(report);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
    widget.onSummaryCopied?.call();
  }

  @override
  Widget build(BuildContext context) {
    I023PulseSoakTrendComparisonReport? report;
    String? failClosedError;
    try {
      report = I023PulseSoakTrendComparator.compare(
        baseline: widget.baseline,
        candidate: widget.candidate,
        baselineLabel: widget.baselineLabel,
        candidateLabel: widget.candidateLabel,
      );
    } on ArgumentError catch (e) {
      failClosedError = e.toString();
    } on StateError catch (e) {
      failClosedError = e.toString();
    }

    return Material(
      color: _surfaceBg,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Container(
        key: AudioI023SoakTrendStrip.stripKey,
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
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Text(
                'I-023 多轮 Pulse Soak 趋势对比审计（只读）',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              MergeSemantics(
                child: Semantics(
                  button: true,
                  enabled: widget.onRecheckRequested != null,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: OutlinedButton.icon(
                      key: AudioI023SoakTrendStrip.recheckButtonKey,
                      onPressed: widget.onRecheckRequested != null
                          ? _handleRecheck
                          : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _textPrimary,
                      side: const BorderSide(color: _borderColor),
                      backgroundColor: _cardBg,
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('重新对比趋势'),
                    ),
                  ),
                ),
              ),
              if (failClosedError == null && report != null)
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    enabled: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: OutlinedButton.icon(
                        key: AudioI023SoakTrendStrip.copySummaryButtonKey,
                    onPressed: () => _copySummary(report!),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _textPrimary,
                      side: const BorderSide(color: _borderColor),
                      backgroundColor: _cardBg,
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                        icon: const Icon(Icons.copy_all_outlined, size: 18),
                        label: const Text('复制趋势证据摘要'),
                      ),
                    ),
                  ),
                ),
              if (failClosedError == null && report != null && _copiedSummary)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: AudioI023SoakTrendStrip.copiedBadgeKey,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _accentGreen.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _accentGreen),
                  ),
                  child: const Text(
                    '已复制趋势摘要',
                    style: TextStyle(
                      color: _accentGreen,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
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

    return Semantics(
      liveRegion: true,
      child: Container(
        key: AudioI023SoakTrendStrip.honestyBannerKey,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _accentAmber.withValues(alpha: 0.12),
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
      ),
    );
  }

  Widget _buildFailClosedCard(String errorText) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: AudioI023SoakTrendStrip.failClosedBlockKey,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _accentRed.withValues(alpha: 0.12),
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

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _TrendPhaseFilter value,
  }) {
    final selected = _filter == value;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
        ),
        child: OutlinedButton(
          key: key,
          onPressed: () => _selectFilter(value),
          style: OutlinedButton.styleFrom(
            foregroundColor: selected ? _onAccentColor : _textPrimary,
            backgroundColor: selected ? _accentColor : _cardBg,
            side: BorderSide(color: selected ? _accentColor : _borderColor),
            minimumSize: const Size(
              EditingBayTokens.minTouch,
              EditingBayTokens.minTouch,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildReportBody(I023PulseSoakTrendComparisonReport report) {
    final badgeColor = _verdictColor(report.verdict);
    final totalCount = report.phaseDeltas.length;
    final regressedCount = report.phaseDeltas.where((d) => d.regressed).length;
    final improvedCount = report.phaseDeltas.where((d) => !d.regressed && d.improved).length;
    final unchangedCount = totalCount - regressedCount - improvedCount;

    final visibleDeltas = report.phaseDeltas.where((delta) {
      return switch (_filter) {
        _TrendPhaseFilter.all => true,
        _TrendPhaseFilter.regressed => delta.regressed,
        _TrendPhaseFilter.improved => !delta.regressed && delta.improved,
        _TrendPhaseFilter.unchanged => !delta.regressed && !delta.improved,
      };
    }).toList(growable: false);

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
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: AudioI023SoakTrendStrip.verdictBadgeKey,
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _buildFilterChip(
                    key: AudioI023SoakTrendStrip.filterAllKey,
                    label: '全部阶段 ($totalCount)',
                    value: _TrendPhaseFilter.all,
                  ),
                  _buildFilterChip(
                    key: AudioI023SoakTrendStrip.filterRegressedKey,
                    label: '仅退化 ($regressedCount)',
                    value: _TrendPhaseFilter.regressed,
                  ),
                  _buildFilterChip(
                    key: AudioI023SoakTrendStrip.filterImprovedKey,
                    label: '仅改善 ($improvedCount)',
                    value: _TrendPhaseFilter.improved,
                  ),
                  _buildFilterChip(
                    key: AudioI023SoakTrendStrip.filterUnchangedKey,
                    label: '仅持平 ($unchangedCount)',
                    value: _TrendPhaseFilter.unchanged,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (visibleDeltas.isEmpty)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: AudioI023SoakTrendStrip.filterEmptyKey,
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _surfaceBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _borderColor),
                  ),
                  child: const Text(
                    '当前筛选条件下无匹配阶段',
                    style: TextStyle(color: _textSecondary, fontSize: 12),
                  ),
                  ),
                )
              else
                for (final delta in visibleDeltas) _buildPhaseCard(delta),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPhaseCard(I023PhaseTrendDelta delta) {
    final rowColor = delta.regressed
        ? _accentRed
        : (delta.improved ? _accentGreen : _textSecondary);
    final statusLabel = delta.regressed
        ? 'REGRESSED'
        : (delta.improved ? 'IMPROVED' : 'UNCHANGED');
    return Container(
      key: AudioI023SoakTrendStrip.phaseItemKey(delta.phase),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: _surfaceBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 4,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            delta.phase.name,
            style: TextStyle(
              color: rowColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '受影响轮次 ${delta.baselineAffectedRunCount}→${delta.candidateAffectedRunCount} '
            '(Δ${delta.deltaAffectedRunCount}) · '
            '总 underrun ${delta.baselineTotalUnderruns}→${delta.candidateTotalUnderruns} '
            '(Δ${delta.deltaTotalUnderruns}) · '
            '单轮峰值 ${delta.baselineMaxSingleRunUnderruns}→${delta.candidateMaxSingleRunUnderruns}',
            style: const TextStyle(color: _textSecondary, fontSize: 12),
          ),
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
