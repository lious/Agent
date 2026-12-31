/// Pure-Flutter read-only I-023 multi-run PulseAudio startup/resume underrun
/// soak-gate diagnostic strip.
///
/// Directly imports the pure-Dart Web-safe sub-libraries under
/// `package:studio_sdk/src/audio/` without importing the `studio_sdk.dart`
/// barrel, without modal dialogs, without write toggles, and with five
/// permanent non-dismissible honesty invariants.
library;

// ignore_for_file: implementation_imports
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_strips_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

enum _I023SoakPhaseFilter { all, issues, clean }

class AudioI023MultiRunSoakStrip extends StatefulWidget {
  const AudioI023MultiRunSoakStrip({
    super.key,
    required this.runs,
    this.minRequiredRuns = i023MinimumSoakRunsFloor,
    this.onReportUpdated,
    this.onEvaluationError,
    this.onSummaryCopied,
  });

  static const Key stripKey = Key('audio_i023_multi_run_soak_strip');
  static const Key honestyBannerKey = Key('i023_soak_honesty_banner');
  static const Key statusBadgeKey = Key('a19-i023-soak-status-badge');
  static const Key rerunButtonKey = Key('i023_soak_rerun_btn');
  static const Key copySummaryButtonKey = Key('a19-i023-soak-copy-summary');
  static const Key copiedBadgeKey = Key('a19-i023-soak-copied-badge');
  static const Key failClosedCardKey = Key('i023_soak_fail_closed_error_card');
  static const Key filterAllKey = Key('a19-i023-soak-filter-all');
  static const Key filterIssuesKey = Key('a19-i023-soak-filter-issues');
  static const Key filterCleanKey = Key('a19-i023-soak-filter-clean');
  static const Key filterEmptyKey = Key('a19-i023-soak-filter-empty');

  static Key phaseItemKey(I023PulseLifecyclePhase phase) =>
      Key('i023_soak_phase_${phase.name}');

  /// Five permanent non-dismissible I-023 honesty locks.
  static const List<String> permanentHonestyLocks = <String>[
    'clockSource=pulse-service-noninterpolated',
    'physicalPresentationVerified=false',
    'i023Closed=false',
    'verifiedOnLinuxNullSinkOnly=true',
    'singleRunPassIsSufficient=false',
  ];

  /// Pure deterministic, timestamp-free evidence summary for clipboard export.
  static String buildDeterministicSoakSummary(
    I023PulseMultiRunSoakReport report,
  ) {
    final buf = StringBuffer()
      ..writeln('I-023 Multi-Run PulseAudio Soak Evidence Summary')
      ..writeln('soakGatePassed=${report.soakGatePassed}')
      ..writeln(
        'runs=${report.totalRuns}/${report.minRequiredRuns} '
        'passed=${report.passedRuns} '
        'failed=${report.failedRuns} '
        'intermittencyRate=${(report.intermittencyRate * 100).toStringAsFixed(1)}%',
      )
      ..writeln(
        'failureReasons=${report.failureReasons.isEmpty ? 'none' : report.failureReasons.join(',')}',
      )
      ..writeln('phases:');
    for (final phase in I023PulseLifecyclePhase.values) {
      final s = report.summaryFor(phase);
      final ids = s.affectedRunIds.isEmpty ? 'none' : s.affectedRunIds.join(',');
      buf.writeln(
        '  - ${phase.name}: affectedRuns=${s.affectedRunCount} '
        'totalUnderruns=${s.totalUnderruns} '
        'maxSingleRunUnderruns=${s.maxSingleRunUnderruns} '
        'affectedRunIds=$ids',
      );
    }
    buf
      ..writeln('honestyLocks:')
      ..writeln('  - pumpPolicy=pulse-event-poll-max2000us')
      ..writeln('  - provesPhysicalHardwareFix=false');
    for (final lock in permanentHonestyLocks) {
      buf.writeln('  - $lock');
    }
    return buf.toString().trimRight();
  }

  final List<I023PulseSoakRunInput> runs;
  final int minRequiredRuns;
  final ValueChanged<I023PulseMultiRunSoakReport>? onReportUpdated;
  final ValueChanged<String>? onEvaluationError;
  final VoidCallback? onSummaryCopied;

  @override
  State<AudioI023MultiRunSoakStrip> createState() =>
      _AudioI023MultiRunSoakStripState();
}

class _AudioI023MultiRunSoakStripState
    extends State<AudioI023MultiRunSoakStrip> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  AudioI023StripsStrings get _strings => AudioI023StripsStrings.of(context);
  Color get _bgSurface => Color(_palette.canvas);
  Color get _bgCard => Color(_palette.surface);
  Color get _borderColor => Color(_palette.hairline);
  Color get _accentPrimary => Color(_palette.accent);
  Color get _onAccent => Color(_palette.onAccent);
  Color get _accentPass => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlocked => Color(_palette.statusError);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textMuted => Color(_palette.textSecondary);

  I023PulseMultiRunSoakReport? _report;
  String? _evaluationError;
  _I023SoakPhaseFilter _phaseFilter = _I023SoakPhaseFilter.all;
  bool _copiedSummary = false;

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
      _copiedSummary = false;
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
      _copiedSummary = false;
      _evaluate(notifyPostFrame: false);
    });
  }

  void _selectFilter(_I023SoakPhaseFilter filter) {
    setState(() {
      _phaseFilter = filter;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary(I023PulseMultiRunSoakReport report) async {
    final text = AudioI023MultiRunSoakStrip.buildDeterministicSoakSummary(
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

  bool _phaseHasIssue(
    I023PulseMultiRunSoakReport report,
    I023PulseLifecyclePhase phase,
  ) {
    final s = report.summaryFor(phase);
    return s.affectedRunCount > 0 || s.totalUnderruns > 0;
  }

  String _phaseLabel(I023PulseLifecyclePhase phase) =>
      _strings.soakPhaseLabel(phase);

  Widget _buildBadge(
    String text,
    Color color, {
    Key? key,
    bool liveRegion = false,
  }) {
    final badge = Container(
      key: key,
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
    if (liveRegion) {
      return Semantics(liveRegion: true, child: badge);
    }
    return badge;
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _I023SoakPhaseFilter filter,
  }) {
    final selected = _phaseFilter == filter;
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
          onPressed: () => _selectFilter(filter),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(
              EditingBayTokens.minTouch,
              EditingBayTokens.minTouch,
            ),
            backgroundColor: selected ? _accentPrimary : _bgCard,
            foregroundColor: selected ? _onAccent : _textPrimary,
            side: BorderSide(
              color: selected ? _accentPrimary : _borderColor,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? _onAccent : _textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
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
          Text(label, style: TextStyle(color: _textMuted, fontSize: 11)),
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
        ? _strings.soakFailClosedBadge
        : (report!.soakGatePassed ? _strings.soakPassedBadge : _strings.soakFailedBadge);

    final allPhases = I023PulseLifecyclePhase.values;
    final issueCount = report == null
        ? 0
        : allPhases.where((p) => _phaseHasIssue(report, p)).length;
    final cleanCount = report == null ? 0 : allPhases.length - issueCount;
    final visiblePhases = report == null
        ? const <I023PulseLifecyclePhase>[]
        : allPhases.where((phase) {
            final hasIssue = _phaseHasIssue(report, phase);
            switch (_phaseFilter) {
              case _I023SoakPhaseFilter.all:
                return true;
              case _I023SoakPhaseFilter.issues:
                return hasIssue;
              case _I023SoakPhaseFilter.clean:
                return !hasIssue;
            }
          }).toList();

    return Material(
      color: _bgSurface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Container(
        key: AudioI023MultiRunSoakStrip.stripKey,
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
            Semantics(
              liveRegion: true,
              child: Container(
                key: AudioI023MultiRunSoakStrip.honestyBannerKey,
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
                Text(
                  _strings.soakHonestyTitle,
                  style: TextStyle(
                    color: _accentWarn,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Directionality(
                  key: const Key('a44-soak-technical-ltr'),
                  textDirection: TextDirection.ltr,
                  child: Text(
                    'clockSource: $clockSource · '
                    'physicalPresentationVerified: $physicalVerified · '
                    'i023Closed: $i023Closed · '
                    'verifiedOnLinuxNullSinkOnly: $linuxNullSinkOnly · '
                    'singleRunPassIsSufficient: $singleRunSufficient',
                    style: TextStyle(color: _textPrimary, fontSize: 12),
                  ),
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
              Text(
                _strings.soakTitle,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              _buildBadge(
                statusLabel,
                statusColor,
                key: AudioI023MultiRunSoakStrip.statusBadgeKey,
                liveRegion: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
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
                    child: ElevatedButton(
                      key: AudioI023MultiRunSoakStrip.rerunButtonKey,
                  onPressed: _rerunEvaluation,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    backgroundColor: _bgCard,
                    foregroundColor: _textPrimary,
                    side: BorderSide(color: _borderColor),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                      child: Text(_strings.soakRerunBtn),
                    ),
                  ),
                ),
              ),
              if (error == null && report != null)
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
                        key: AudioI023MultiRunSoakStrip.copySummaryButtonKey,
                    onPressed: () => _copySummary(report),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        EditingBayTokens.minTouch,
                        EditingBayTokens.minTouch,
                      ),
                      backgroundColor: _bgCard,
                      foregroundColor: _textPrimary,
                      side: BorderSide(color: _borderColor),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                        child: Text(_strings.soakCopyBtn),
                      ),
                    ),
                  ),
                ),
              if (error == null && report != null && _copiedSummary)
                _buildBadge(
                  _strings.soakCopiedNotice,
                  _accentPass,
                  key: AudioI023MultiRunSoakStrip.copiedBadgeKey,
                  liveRegion: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Container(
                key: AudioI023MultiRunSoakStrip.failClosedCardKey,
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
                  Text(
                    _strings.soakFailClosedHeader,
                    style: TextStyle(
                      color: _accentBlocked,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    error,
                    style: TextStyle(color: _textPrimary, fontSize: 12),
                  ),
                ],
              ),
              ),
            )
          else if (report != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildMetricTile(
                  _strings.soakMetricGate,
                  'soakGatePassed: ${report.soakGatePassed}',
                  valueColor: report.soakGatePassed
                      ? _accentPass
                      : _accentBlocked,
                ),
                _buildMetricTile(
                  _strings.soakMetricProgress,
                  '${report.totalRuns} / ${report.minRequiredRuns}',
                  valueColor: report.totalRuns >= report.minRequiredRuns
                      ? _accentPass
                      : _accentBlocked,
                ),
                _buildMetricTile(_strings.soakMetricPassed, '${report.passedRuns}'),
                _buildMetricTile(
                  _strings.soakMetricFailed,
                  '${report.failedRuns}',
                  valueColor: report.failedRuns > 0
                      ? _accentBlocked
                      : _accentPass,
                ),
                _buildMetricTile(
                  _strings.soakMetricIntermittency,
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
                    Text(
                      _strings.soakBlockingReasonsTitle,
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
                          style: TextStyle(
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
                  Text(
                    _strings.soakPhaseSummaryTitle,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildFilterChip(
                        key: AudioI023MultiRunSoakStrip.filterAllKey,
                        label: _strings.soakFilterAll(allPhases.length),
                        filter: _I023SoakPhaseFilter.all,
                      ),
                      _buildFilterChip(
                        key: AudioI023MultiRunSoakStrip.filterIssuesKey,
                        label: _strings.soakFilterIssues(issueCount),
                        filter: _I023SoakPhaseFilter.issues,
                      ),
                      _buildFilterChip(
                        key: AudioI023MultiRunSoakStrip.filterCleanKey,
                        label: _strings.soakFilterClean(cleanCount),
                        filter: _I023SoakPhaseFilter.clean,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (visiblePhases.isEmpty)
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: AudioI023MultiRunSoakStrip.filterEmptyKey,
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _bgSurface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Text(
                        _strings.soakFilterEmpty,
                        style: TextStyle(color: _textMuted, fontSize: 12),
                      ),
                      ),
                    )
                  else
                    for (final phase in visiblePhases)
                      Builder(
                        builder: (context) {
                          final summary = report.summaryFor(phase);
                          final hasIssue =
                              summary.affectedRunCount > 0 ||
                              summary.totalUnderruns > 0;
                          return Container(
                            key: AudioI023MultiRunSoakStrip.phaseItemKey(phase),
                            width: double.infinity,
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
                            child: Wrap(
                              spacing: 10,
                              runSpacing: 4,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  _phaseLabel(phase),
                                  style: TextStyle(
                                    color: _textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${_strings.soakPhaseMetricsLine(summary.affectedRunCount, summary.totalUnderruns, summary.maxSingleRunUnderruns)}'
                                  '${summary.affectedRunIds.isEmpty ? '' : ' (${summary.affectedRunIds.join(', ')})'}',
                                  style: TextStyle(
                                    color: hasIssue
                                        ? _accentBlocked
                                        : _textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  '(${summary.affectedRunCount}/${report.totalRuns})',
                                  style: TextStyle(
                                    color: hasIssue ? _accentWarn : _textMuted,
                                    fontSize: 12,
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
      ),
    );
  }
}
