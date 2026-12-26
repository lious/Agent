// ignore_for_file: implementation_imports

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_sdk/src/audio/i023_pulse_closure_evidence_gate.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart';

enum _I023GateFilter { all, external, local }

/// Pure Flutter/Dart read-only inline strip for I-023 Slice 7 PulseAudio
/// closure-readiness evidence bundle & external blocking gate evaluation.
///
/// - Imports pure-Dart `studio_sdk/src/audio/*` sub-libraries directly without
///   importing the `studio_sdk.dart` barrel (zero platform I/O or FFI).
/// - Displays a permanent, non-dismissible 8-invariant honesty banner.
/// - Strictly read-only (zero write toggles/sliders), zero modal overlays,
///   all interactive touch targets `>= 48x48dp`.
class AudioI023ClosureEvidenceGateStrip extends StatefulWidget {
  const AudioI023ClosureEvidenceGateStrip({
    super.key,
    required this.soakReport,
    this.trendReport,
    this.releaseCandidateLabel = 'linux-null-sink-candidate',
    this.onRecheckRequested,
    this.onSummaryCopied,
  });

  static const Key honestyBannerKey = Key('audio_i023_closure_gate_honesty_banner');
  static const Key recheckButtonKey = Key('audio_i023_closure_gate_recheck_button');
  static const Key failClosedBlockKey = Key('audio_i023_closure_gate_fail_closed');

  static const Key statusBadgeKey = Key('a17-i023-gate-status-badge');
  static const Key copySummaryButtonKey = Key('a17-i023-copy-summary');
  static const Key copiedBadgeKey = Key('a17-i023-copied-badge');
  static const Key filterAllKey = Key('a17-i023-filter-all');
  static const Key filterExternalKey = Key('a17-i023-filter-external');
  static const Key filterLocalKey = Key('a17-i023-filter-local');
  static const Key filterEmptyKey = Key('a17-i023-filter-empty');

  static const List<String> permanentHonestyLocks = <String>[
    'clockSource == "pulse-service-noninterpolated"',
    'pumpPolicy == "pulse-event-poll-max2000us"',
    'physicalPresentationVerified == false',
    'i023Closed == false',
    'canCloseI023 == false',
    'verifiedOnLinuxNullSinkOnly == true',
    'singleRunPassIsSufficient == false',
    'provesPhysicalHardwareFix == false',
  ];

  static String buildDeterministicClosureSummary(
    I023PulseClosureEvidenceReport report,
  ) {
    final gates = report.remainingBlockingGates.join(',');
    final locks = permanentHonestyLocks.join('; ');
    return 'schema=${report.schema}; '
        'releaseCandidateLabel=${report.releaseCandidateLabel}; '
        'linuxNullSinkSoakPassed=${report.linuxNullSinkSoakPassed}; '
        'trendVerdict=${report.trendVerdict?.name ?? 'none'}; '
        'soakRuns=${report.soakPassedRuns}/${report.soakTotalRuns}; '
        'soakFailedRuns=${report.soakFailedRuns}; '
        'soakIntermittencyPct=${(report.soakIntermittencyRate * 100).toStringAsFixed(1)}; '
        'evidenceSha256=${report.evidenceSha256}; '
        'remainingBlockingGateCount=${report.remainingBlockingGates.length}; '
        'remainingBlockingGates=[$gates]; '
        '$locks; '
        'syncLockUntouched=true; '
        'sixPlatformVerified=false';
  }

  static bool _isLocalGate(String gate) {
    final lower = gate.toLowerCase();
    return lower.contains('null_sink') ||
        lower.contains('soak_trend') ||
        lower.contains('local');
  }

  final I023PulseMultiRunSoakReport soakReport;
  final I023PulseSoakTrendComparisonReport? trendReport;
  final String releaseCandidateLabel;
  final VoidCallback? onRecheckRequested;
  final VoidCallback? onSummaryCopied;

  @override
  State<AudioI023ClosureEvidenceGateStrip> createState() =>
      _AudioI023ClosureEvidenceGateStripState();
}

class _AudioI023ClosureEvidenceGateStripState
    extends State<AudioI023ClosureEvidenceGateStrip> {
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

  _I023GateFilter _filter = _I023GateFilter.all;
  bool _copiedSummary = false;

  @override
  void didUpdateWidget(covariant AudioI023ClosureEvidenceGateStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.soakReport, widget.soakReport) ||
        !identical(oldWidget.trendReport, widget.trendReport) ||
        oldWidget.releaseCandidateLabel != widget.releaseCandidateLabel) {
      _copiedSummary = false;
    }
  }

  void _selectFilter(_I023GateFilter next) {
    if (_filter == next && !_copiedSummary) {
      return;
    }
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

  Future<void> _handleCopySummary(I023PulseClosureEvidenceReport report) async {
    final text = AudioI023ClosureEvidenceGateStrip.buildDeterministicClosureSummary(
      report,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
    widget.onSummaryCopied?.call();
  }

  List<String> _filteredGates(List<String> gates) {
    switch (_filter) {
      case _I023GateFilter.all:
        return gates;
      case _I023GateFilter.local:
        return gates
            .where(AudioI023ClosureEvidenceGateStrip._isLocalGate)
            .toList(growable: false);
      case _I023GateFilter.external:
        return gates
            .where((g) => !AudioI023ClosureEvidenceGateStrip._isLocalGate(g))
            .toList(growable: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    I023PulseClosureEvidenceReport? report;
    String? failClosedError;
    try {
      report = I023PulseClosureEvidenceGate.evaluate(
        soakReport: widget.soakReport,
        trendReport: widget.trendReport,
        releaseCandidateLabel: widget.releaseCandidateLabel,
      );
    } on ArgumentError catch (e) {
      failClosedError = e.toString();
    } on StateError catch (e) {
      failClosedError = e.toString();
    }

    return Material(
      color: _surfaceBg,
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surfaceBg,
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildHonestyBanner(report),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Text(
                'I-023 关闭证据门禁与外部签核阻断审计（只读）',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _buildStatusBadge(
                failClosed: failClosedError != null,
                blockingCount: report?.remainingBlockingGates.length ?? 0,
              ),
              if (_copiedSummary)
                Semantics(
                  liveRegion: true,
                  child: Container(
                  key: AudioI023ClosureEvidenceGateStrip.copiedBadgeKey,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _accentGreen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
                    border: Border.all(color: _accentGreen.withValues(alpha: 0.7)),
                  ),
                  child: const Text(
                    '已复制确定性关闭证据摘要',
                    style: TextStyle(
                      color: _accentGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ),
              if (report != null)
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
                        key: AudioI023ClosureEvidenceGateStrip.copySummaryButtonKey,
                        onPressed: () => _handleCopySummary(report!),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textPrimary,
                          side: const BorderSide(color: _borderColor),
                          backgroundColor: _cardBg,
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        icon: const Icon(Icons.copy_all_outlined, size: 18),
                        label: const Text('复制证据摘要'),
                      ),
                    ),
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
                      key: AudioI023ClosureEvidenceGateStrip.recheckButtonKey,
                      onPressed: widget.onRecheckRequested != null
                          ? _handleRecheck
                          : null,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _textPrimary,
                        disabledForegroundColor: _textSecondary,
                        side: const BorderSide(color: _borderColor),
                        backgroundColor: _cardBg,
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      icon: const Icon(Icons.verified_outlined, size: 18),
                      label: const Text('重新校验关闭证据'),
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

  Widget _buildStatusBadge({
    required bool failClosed,
    required int blockingCount,
  }) {
    final label = failClosed
        ? 'Fail-Closed 拦截'
        : 'I-023 不可关闭 · 阻断 $blockingCount 项';
    return Semantics(
      liveRegion: true,
      child: Container(
      key: AudioI023ClosureEvidenceGateStrip.statusBadgeKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _accentRed.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _accentRed.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: _accentRed,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      ),
    );
  }

  Widget _buildHonestyBanner(I023PulseClosureEvidenceReport? report) {
    final clockSource = report?.clockSource ?? 'pulse-service-noninterpolated';
    const pumpPolicy = 'pulse-event-poll-max2000us';
    final canClose = report?.canCloseI023 ?? false;
    final i023Closed = report?.i023Closed ?? false;
    final physicalVerified = report?.physicalPresentationVerified ?? false;
    final nullSinkOnly = report?.verifiedOnLinuxNullSinkOnly ?? true;
    final singleRunSufficient = report?.singleRunPassIsSufficient ?? false;
    final provesHardware = report?.provesPhysicalHardwareFix ?? false;

    return Semantics(
      liveRegion: true,
      child: Container(
      key: AudioI023ClosureEvidenceGateStrip.honestyBannerKey,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.statusWarn).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentAmber.withValues(alpha: 0.7)),
      ),
      child: Text(
        '永久诚实锁：clockSource=$clockSource · pumpPolicy=$pumpPolicy · '
        'canCloseI023=$canClose · '
        'i023Closed=$i023Closed · '
        'physicalPresentationVerified=$physicalVerified · '
        'verifiedOnLinuxNullSinkOnly=$nullSinkOnly · '
        'singleRunPassIsSufficient=$singleRunSufficient · '
        'provesPhysicalHardwareFix=$provesHardware。'
        'Linux null-sink 证据包仅用于发布前门槛审计，绝不能代替真实物理音频硬件验收或关闭 I-023。',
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
      key: AudioI023ClosureEvidenceGateStrip.failClosedBlockKey,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardBg,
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
      ),
    );
  }

  Widget _buildFilterChip({
    required Key chipKey,
    required String label,
    required _I023GateFilter value,
  }) {
    final selected = _filter == value;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        child: Material(
      color: selected ? _accentColor : _surfaceBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: selected ? _accentColor : _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: chipKey,
        onTap: () => _selectFilter(value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _onAccentColor : _textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
        ),
      ),
    );
  }

  Widget _buildReportBody(I023PulseClosureEvidenceReport report) {
    final visibleGates = _filteredGates(report.remainingBlockingGates);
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
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _buildFilterChip(
                    chipKey: AudioI023ClosureEvidenceGateStrip.filterAllKey,
                    label: '全部 (${report.remainingBlockingGates.length})',
                    value: _I023GateFilter.all,
                  ),
                  _buildFilterChip(
                    chipKey: AudioI023ClosureEvidenceGateStrip.filterExternalKey,
                    label: '外部/真机阻断',
                    value: _I023GateFilter.external,
                  ),
                  _buildFilterChip(
                    chipKey: AudioI023ClosureEvidenceGateStrip.filterLocalKey,
                    label: '本地 Soak/趋势阻断',
                    value: _I023GateFilter.local,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (visibleGates.isEmpty)
                Semantics(
                  liveRegion: true,
                  child: Container(
                  key: AudioI023ClosureEvidenceGateStrip.filterEmptyKey,
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _surfaceBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _borderColor),
                  ),
                  child: const Text(
                    '当前筛选分类下暂无阻断门禁（仍不可关闭 I-023，请检查其他阻断分类）。',
                    style: TextStyle(color: _textSecondary, fontSize: 12),
                  ),
                ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final gate in visibleGates)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(EditingBayTokens.statusError)
                              .withValues(alpha: 0.12),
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
