/// Pure-Flutter inline SRT / WebVTT / ASS caption sidecar roundtrip fidelity
/// and non-integer frame timecode drift audit strip.
///
/// Directly wires [doc.auditCaptionSidecarRoundtrip],
/// [doc.CaptionSidecarRoundtripAuditReport], and [doc.CaptionRoundtripCueDiff]
/// without modal dialogs, without platform I/O or native bindings, without
/// burning subtitles into MP4 or preview frames, and without claiming
/// arbitrary ASS lossless roundtrip.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_import_roundtrip_asr_strips_i18n.dart';

enum _RoundtripCueDiffFilter { all, drifted, exact }

class CaptionSidecarRoundtripAuditStrip extends StatefulWidget {
  const CaptionSidecarRoundtripAuditStrip({
    super.key,
    required this.document,
    this.initialFormat = doc.CaptionFormat.srt,
    this.fontPolicy,
    this.includeMotion = true,
    this.onReportUpdated,
    this.onSummaryCopied,
  });

  static const Key statusBadgeKey = Key('roundtrip-status-badge');
  static const Key copiedBadgeKey = Key('roundtrip-copied-badge');
  static const Key rerunButtonKey = Key('roundtrip-rerun-btn');
  static const Key copySummaryButtonKey = Key('roundtrip-copy-summary-btn');
  static const Key filterAllKey = Key('roundtrip-filter-all');
  static const Key filterDriftedKey = Key('roundtrip-filter-drifted');
  static const Key filterExactKey = Key('roundtrip-filter-exact');
  static const Key filterEmptyKey = Key('roundtrip-filter-empty');
  static const Key blockingIssuesKey = Key('roundtrip-blocking-issues');
  static const Key warningsListKey = Key('roundtrip-warnings-list');
  static const Key honestyNoticeKey = Key('roundtrip-honesty-notice');
  static const Key technicalLtrKey = Key('c47-roundtrip-technical-ltr');

  static Key formatChipKey(doc.CaptionFormat format) {
    switch (format) {
      case doc.CaptionFormat.srt:
        return const Key('roundtrip-format-chip-srt');
      case doc.CaptionFormat.vtt:
        return const Key('roundtrip-format-chip-vtt');
      case doc.CaptionFormat.ass:
        return const Key('roundtrip-format-chip-ass');
    }
  }

  static Key cueDiffItemKey(String cueId) => Key('roundtrip-cue-diff-$cueId');

  /// Permanent 6 honesty locks enforced on every audit summary and UI state.
  static const Map<String, bool> permanentHonestyLocks = <String, bool>{
    'burnedIntoMp4OrPreview': false,
    'claimsArbitraryAssLosslessRoundtrip': false,
    'hasAnyRealDeviceVerification': false,
    'sixPlatformVerified': false,
    'previewExportConsistent': false,
    'i023Closed': false,
  };

  final doc.ProjectDocument document;
  final doc.CaptionFormat initialFormat;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final bool includeMotion;
  final ValueChanged<doc.CaptionSidecarRoundtripAuditReport>? onReportUpdated;
  final ValueChanged<String>? onSummaryCopied;

  /// Pure deterministic audit summary text (zero timestamps, zero side effects)
  /// carrying all 6 permanent honesty locks.
  static String buildDeterministicAuditSummaryText(
    doc.CaptionSidecarRoundtripAuditReport report,
  ) {
    final blockingCodes = report.blockingIssues.isEmpty
        ? 'none'
        : report.blockingIssues.map((e) => e.code).join(',');
    return <String>[
      'caption_sidecar_roundtrip_audit_summary',
      'format=${report.format.name}',
      'ready=${report.ready}',
      'lossless=${report.lossless}',
      'sourceCueCount=${report.sourceCueCount}',
      'roundtrippedCueCount=${report.roundtrippedCueCount}',
      'exactTextMatch=${report.exactTextMatch}',
      'exactTimingMatch=${report.exactTimingMatch}',
      'maxStartDriftMs=${report.maxStartDriftMs.toStringAsFixed(3)}',
      'maxEndDriftMs=${report.maxEndDriftMs.toStringAsFixed(3)}',
      'quantizedCueCount=${report.quantizedCueIds.length}',
      'blockingIssueCodes=$blockingCodes',
      'exportWarningCount=${report.exportWarnings.length}',
      'importWarningCount=${report.importWarnings.length}',
      for (final entry in permanentHonestyLocks.entries)
        '${entry.key}=${entry.value}',
    ].join('\n');
  }

  @override
  State<CaptionSidecarRoundtripAuditStrip> createState() =>
      _CaptionSidecarRoundtripAuditStripState();
}

class _CaptionSidecarRoundtripAuditStripState
    extends State<CaptionSidecarRoundtripAuditStrip> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CaptionImportRoundtripAsrStripsStrings get _t =>
      CaptionImportRoundtripAsrStripsStrings.of(context);
  Color get _bgSurface => Color(_palette.canvas);
  Color get _bgCard => Color(_palette.surface);
  Color get _bgRaised => Color(_palette.surfaceRaised);
  Color get _borderColor => Color(_palette.hairline);
  Color get _accentPrimary => Color(_palette.accent);
  Color get _onAccent => Color(_palette.onAccent);
  Color get _accentReady => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlocked => Color(_palette.statusError);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textMuted => Color(_palette.textSecondary);

  late doc.CaptionFormat _format;
  late doc.CaptionSidecarRoundtripAuditReport _report;
  _RoundtripCueDiffFilter _diffFilter = _RoundtripCueDiffFilter.all;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _format = widget.initialFormat;
    _report = _evaluate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onReportUpdated?.call(_report);
      }
    });
  }

  @override
  void didUpdateWidget(covariant CaptionSidecarRoundtripAuditStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document != widget.document ||
        oldWidget.fontPolicy != widget.fontPolicy ||
        oldWidget.includeMotion != widget.includeMotion) {
      _report = _evaluate();
      _copiedSummary = false;
      widget.onReportUpdated?.call(_report);
    }
  }

  doc.CaptionSidecarRoundtripAuditReport _evaluate() {
    return doc.auditCaptionSidecarRoundtrip(
      widget.document,
      _format,
      fontPolicy: widget.fontPolicy,
      includeMotion: widget.includeMotion,
    );
  }

  void _selectFormat(doc.CaptionFormat next) {
    setState(() {
      _format = next;
      _report = _evaluate();
      _copiedSummary = false;
    });
    widget.onReportUpdated?.call(_report);
  }

  void _rerunAudit() {
    setState(() {
      _report = _evaluate();
      _copiedSummary = false;
    });
    widget.onReportUpdated?.call(_report);
  }

  Future<void> _copyDeterministicSummary() async {
    final summary =
        CaptionSidecarRoundtripAuditStrip.buildDeterministicAuditSummaryText(
      _report,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    widget.onSummaryCopied?.call(summary);
    if (!mounted) return;
    setState(() {
      _copiedSummary = true;
    });
  }

  void _selectFilter(_RoundtripCueDiffFilter next) {
    setState(() {
      _diffFilter = next;
      _copiedSummary = false;
    });
  }

  bool _isDrifted(doc.CaptionRoundtripCueDiff diff, Set<String> quantizedSet) {
    return !diff.textExact ||
        !diff.timingExact ||
        quantizedSet.contains(diff.cueId);
  }

  String _formatLabel(doc.CaptionFormat format) {
    switch (format) {
      case doc.CaptionFormat.srt:
        return 'SRT';
      case doc.CaptionFormat.vtt:
        return 'WebVTT';
      case doc.CaptionFormat.ass:
        return 'ASS';
    }
  }

  String _statusHeadline(doc.CaptionSidecarRoundtripAuditReport report) {
    if (!report.ready) {
      return _t.roundtripStatusBlocked;
    }
    if (report.lossless) {
      return _t.roundtripStatusExact;
    }
    return _t.roundtripStatusLossy;
  }

  Color _statusColor(doc.CaptionSidecarRoundtripAuditReport report) {
    if (!report.ready) return _accentBlocked;
    if (report.lossless) return _accentReady;
    return _accentWarn;
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _RoundtripCueDiffFilter filter,
  }) {
    final selected = _diffFilter == filter;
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
          child: Material(
            color: selected ? _accentPrimary : _bgRaised,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(
                color: selected ? _accentPrimary : _borderColor,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: key,
              onTap: () => _selectFilter(filter),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Center(
                  widthFactor: 1,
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
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final statusColor = _statusColor(report);
    final quantizedSet = report.quantizedCueIds.toSet();
    final driftedDiffs = report.cueDiffs
        .where((d) => _isDrifted(d, quantizedSet))
        .toList(growable: false);
    final exactDiffs = report.cueDiffs
        .where((d) => !_isDrifted(d, quantizedSet))
        .toList(growable: false);
    final List<doc.CaptionRoundtripCueDiff> visibleDiffs;
    switch (_diffFilter) {
      case _RoundtripCueDiffFilter.all:
        visibleDiffs = report.cueDiffs;
      case _RoundtripCueDiffFilter.drifted:
        visibleDiffs = driftedDiffs;
      case _RoundtripCueDiffFilter.exact:
        visibleDiffs = exactDiffs;
    }

    return Material(
      color: _bgSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  _t.roundtripTitle,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: CaptionSidecarRoundtripAuditStrip.statusBadgeKey,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: statusColor),
                        ),
                        child: Text(
                          _statusHeadline(report),
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    if (_copiedSummary)
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          key: CaptionSidecarRoundtripAuditStrip.copiedBadgeKey,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _accentReady.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: _accentReady),
                          ),
                          child: Text(
                            _t.roundtripCopiedBadge,
                            style: TextStyle(
                              color: _accentReady,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final format in doc.CaptionFormat.values)
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      selected: _format == format,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 64,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        child: Material(
                          color: _format == format ? _accentPrimary : _bgCard,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            side: BorderSide(
                              color: _format == format
                                  ? _accentPrimary
                                  : _borderColor,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: CaptionSidecarRoundtripAuditStrip.formatChipKey(
                              format,
                            ),
                            onTap: () => _selectFormat(format),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Center(
                                widthFactor: 1,
                                child: Text(
                                  _formatLabel(format),
                                  style: TextStyle(
                                    color: _format == format
                                        ? _onAccent
                                        : _textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    enabled: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 120,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: ElevatedButton(
                        key: CaptionSidecarRoundtripAuditStrip.rerunButtonKey,
                        onPressed: _rerunAudit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _bgCard,
                          foregroundColor: _textPrimary,
                          minimumSize: const Size(
                            120,
                            EditingBayTokens.minTouch,
                          ),
                          side: BorderSide(color: _borderColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                        ),
                        child: Text(_t.roundtripRerunBtn),
                      ),
                    ),
                  ),
                ),
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    enabled: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 120,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: OutlinedButton(
                        key: CaptionSidecarRoundtripAuditStrip
                            .copySummaryButtonKey,
                        onPressed: _copyDeterministicSummary,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _bgRaised,
                          foregroundColor: _textPrimary,
                          minimumSize: const Size(
                            120,
                            EditingBayTokens.minTouch,
                          ),
                          side: BorderSide(color: _borderColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                        ),
                        child: Text(_t.roundtripCopyBtn),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Material(
              color: _bgCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                side: BorderSide(color: _borderColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    Text(
                      _t.roundtripCueCount(report.sourceCueCount, report.roundtrippedCueCount),
                      style: TextStyle(color: _textPrimary, fontSize: 12),
                    ),
                    Text(
                      'ready=${report.ready}',
                      style: TextStyle(
                        color: report.ready ? _accentReady : _accentBlocked,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'lossless=${report.lossless}',
                      style: TextStyle(
                        color: report.lossless ? _accentReady : _accentWarn,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _t.roundtripTextMatch(report.exactTextMatch),
                      style: TextStyle(color: _textMuted, fontSize: 12),
                    ),
                    Text(
                      _t.roundtripTimingMatch(report.exactTimingMatch),
                      style: TextStyle(color: _textMuted, fontSize: 12),
                    ),
                    Text(
                      _t.roundtripMaxDrift(report.maxStartDriftMs.toStringAsFixed(3), report.maxEndDriftMs.toStringAsFixed(3)),
                      style: TextStyle(color: _textPrimary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            if (report.blockingIssues.isNotEmpty) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Material(
                  key: CaptionSidecarRoundtripAuditStrip.blockingIssuesKey,
                  color: _accentBlocked.withValues(alpha: 0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    side: BorderSide(color: _accentBlocked),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t.roundtripBlockingTitle,
                          style: TextStyle(
                            color: _accentBlocked,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        for (final issue in report.blockingIssues)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${issue.code}: ${issue.description}',
                              style: TextStyle(
                                color: _textPrimary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (report.cueDiffs.isNotEmpty) ...[
              const SizedBox(height: 10),
              Material(
                color: _bgCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  side: BorderSide(color: _borderColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t.roundtripDriftSectionTitle(report.quantizedCueIds.length),
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterChip(
                            key: CaptionSidecarRoundtripAuditStrip.filterAllKey,
                            label: _t.filterAllCount(report.cueDiffs.length),
                            filter: _RoundtripCueDiffFilter.all,
                          ),
                          _buildFilterChip(
                            key: CaptionSidecarRoundtripAuditStrip
                                .filterDriftedKey,
                            label: _t.roundtripFilterDrifted(driftedDiffs.length),
                            filter: _RoundtripCueDiffFilter.drifted,
                          ),
                          _buildFilterChip(
                            key: CaptionSidecarRoundtripAuditStrip
                                .filterExactKey,
                            label: _t.roundtripFilterExact(exactDiffs.length),
                            filter: _RoundtripCueDiffFilter.exact,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (visibleDiffs.isEmpty)
                        Semantics(
                          liveRegion: true,
                          child: Material(
                            key: CaptionSidecarRoundtripAuditStrip
                                .filterEmptyKey,
                            color: _bgRaised,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                              side: BorderSide(color: _borderColor),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: SizedBox(
                              width: double.infinity,
                              child: Padding(
                                padding: EdgeInsets.all(10),
                                child: Text(
                                  _t.roundtripFilterEmpty,
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        for (final diff in visibleDiffs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Material(
                              key: CaptionSidecarRoundtripAuditStrip
                                  .cueDiffItemKey(diff.cueId),
                              color: _bgRaised,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  EditingBayTokens.cardRadius,
                                ),
                                side: BorderSide(
                                  color: _isDrifted(diff, quantizedSet)
                                      ? _accentWarn.withValues(alpha: 0.55)
                                      : _borderColor,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: SizedBox(
                                width: double.infinity,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Wrap(
                                    spacing: 10,
                                    runSpacing: 4,
                                    alignment: WrapAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        _t.roundtripCueRowHeader(cueId: diff.cueId, textExact: diff.textExact, timingExact: diff.timingExact),
                                        style: TextStyle(
                                          color: quantizedSet.contains(
                                            diff.cueId,
                                          )
                                              ? _accentWarn
                                              : _textPrimary,
                                          fontSize: 12,
                                          fontWeight: quantizedSet.contains(
                                            diff.cueId,
                                          )
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                      ),
                                      Text(
                                        _t.roundtripCueRowDrift(diff.startDriftMs.toStringAsFixed(3), diff.endDriftMs.toStringAsFixed(3)),
                                        style: TextStyle(
                                          color: _textMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
            if (report.warningDescriptions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Material(
                  key: CaptionSidecarRoundtripAuditStrip.warningsListKey,
                  color: _accentWarn.withValues(alpha: 0.1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    side: BorderSide(
                      color: _accentWarn.withValues(alpha: 0.6),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t.roundtripWarningsHeader(report.exportWarnings.length, report.importWarnings.length),
                          style: TextStyle(
                            color: _accentWarn,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        for (final desc in report.warningDescriptions)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              desc,
                              style: TextStyle(
                                color: _textPrimary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Directionality(
              key: CaptionSidecarRoundtripAuditStrip.technicalLtrKey,
              textDirection: TextDirection.ltr,
              child: Text(
                _t.roundtripHonestyNotice,
                key: CaptionSidecarRoundtripAuditStrip.honestyNoticeKey,
                style: TextStyle(color: _textMuted, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
