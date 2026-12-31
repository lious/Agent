// ignore_for_file: implementation_imports

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_i023_strips_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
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
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  AudioI023StripsStrings get _strings => AudioI023StripsStrings.of(context);
  Color get _surfaceBg => Color(_palette.canvas);
  Color get _cardBg => Color(_palette.surface);
  Color get _borderColor => Color(_palette.hairline);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textSecondary => Color(_palette.textSecondary);
  Color get _accentColor => Color(_palette.accent);
  Color get _onAccentColor => Color(_palette.onAccent);
  Color get _accentAmber => Color(_palette.statusWarn);
  Color get _accentGreen => Color(_palette.statusOk);
  Color get _accentRed => Color(_palette.statusError);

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
              Text(
                _strings.gateTitle,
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
                  child: Text(
                    _strings.gateCopiedNotice,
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
                          side: BorderSide(color: _borderColor),
                          backgroundColor: _cardBg,
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        icon: Icon(Icons.copy_all_outlined, size: 18),
                        label: Text(_strings.gateCopyBtn),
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
                        side: BorderSide(color: _borderColor),
                        backgroundColor: _cardBg,
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      icon: Icon(Icons.verified_outlined, size: 18),
                      label: Text(_strings.gateRecheckBtn),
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
        ? _strings.gateFailClosedBadge
        : _strings.gateBlockingBadge(blockingCount);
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
        style: TextStyle(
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
        color: _accentAmber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentAmber.withValues(alpha: 0.7)),
      ),
      child: Directionality(
        key: const Key('a44-gate-technical-ltr'),
        textDirection: TextDirection.ltr,
        child: Text(
          '${_strings.gateHonestyPrefix}clockSource=$clockSource · pumpPolicy=$pumpPolicy · '
          'canCloseI023=$canClose · '
          'i023Closed=$i023Closed · '
          'physicalPresentationVerified=$physicalVerified · '
          'verifiedOnLinuxNullSinkOnly=$nullSinkOnly · '
          'singleRunPassIsSufficient=$singleRunSufficient · '
          'provesPhysicalHardwareFix=$provesHardware'
          '${_strings.locale == StudioUiLocale.zhHans ? '。' : '. '}'
          '${_strings.gateHonestySuffix}',
          style: TextStyle(
            color: _accentAmber,
            fontSize: 12,
            height: 1.4,
            fontWeight: FontWeight.w500,
          ),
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
          Text(
            _strings.gateFailClosedHeader,
            style: TextStyle(
              color: _accentRed,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            errorText,
            style: TextStyle(color: _textSecondary, fontSize: 12),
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
                '${_strings.gateCandidatePrefix(report.releaseCandidateLabel)}'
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
                '${_strings.gateSoakRunsLine(report.soakPassedRuns, report.soakTotalRuns, report.soakFailedRuns, (report.soakIntermittencyRate * 100).toStringAsFixed(1))} · '
                'schema=${report.schema}',
                style: TextStyle(color: _textPrimary, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Text(
                'evidenceSha256=${report.evidenceSha256}',
                style: TextStyle(color: _textSecondary, fontSize: 12),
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
                _strings.gateRemainingGatesHeader(report.remainingBlockingGates.length),
                style: TextStyle(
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
                    label: _strings.gateFilterAll(report.remainingBlockingGates.length),
                    value: _I023GateFilter.all,
                  ),
                  _buildFilterChip(
                    chipKey: AudioI023ClosureEvidenceGateStrip.filterExternalKey,
                    label: _strings.gateFilterExternal,
                    value: _I023GateFilter.external,
                  ),
                  _buildFilterChip(
                    chipKey: AudioI023ClosureEvidenceGateStrip.filterLocalKey,
                    label: _strings.gateFilterLocal,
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
                  child: Text(
                    _strings.gateFilterEmpty,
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
                          color: _accentRed
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: _accentRed.withValues(alpha: 0.65)),
                        ),
                        child: Text(
                          gate,
                          style: TextStyle(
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
