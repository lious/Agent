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
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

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
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _bgRaised = Color(EditingBayTokens.surfaceRaised);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentPrimary = Color(EditingBayTokens.accent);
  static const Color _onAccent = Color(EditingBayTokens.onAccent);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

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
      return '已阻断（不可导出）';
    }
    if (report.lossless) {
      return '可导出（精确无损）';
    }
    return '可导出（非无损）';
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
        side: const BorderSide(color: _borderColor),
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
                const Text(
                  '字幕边车往返保真度审计',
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
                          child: const Text(
                            '已复制往返审计摘要',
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
                          side: const BorderSide(color: _borderColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                        ),
                        child: const Text('重新审计往返保真度'),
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
                          side: const BorderSide(color: _borderColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                        ),
                        child: const Text('复制审计摘要'),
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
                side: const BorderSide(color: _borderColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    Text(
                      '条目：源 ${report.sourceCueCount} / 往返 ${report.roundtrippedCueCount}',
                      style: const TextStyle(color: _textPrimary, fontSize: 12),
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
                      '文本一致：${report.exactTextMatch ? "是" : "否"}',
                      style: const TextStyle(color: _textMuted, fontSize: 12),
                    ),
                    Text(
                      '时间码一致：${report.exactTimingMatch ? "是" : "否"}',
                      style: const TextStyle(color: _textMuted, fontSize: 12),
                    ),
                    Text(
                      '最大漂移：起 ${report.maxStartDriftMs.toStringAsFixed(3)}ms / 止 ${report.maxEndDriftMs.toStringAsFixed(3)}ms',
                      style: const TextStyle(color: _textPrimary, fontSize: 12),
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
                    side: const BorderSide(color: _accentBlocked),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '阻断项（fail-closed）',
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
                              style: const TextStyle(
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
                  side: const BorderSide(color: _borderColor),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '逐条往返漂移明细（量化受影响：${report.quantizedCueIds.length} 条）',
                        style: const TextStyle(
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
                            label: '全部 (${report.cueDiffs.length})',
                            filter: _RoundtripCueDiffFilter.all,
                          ),
                          _buildFilterChip(
                            key: CaptionSidecarRoundtripAuditStrip
                                .filterDriftedKey,
                            label: '仅漂移/差异 (${driftedDiffs.length})',
                            filter: _RoundtripCueDiffFilter.drifted,
                          ),
                          _buildFilterChip(
                            key: CaptionSidecarRoundtripAuditStrip
                                .filterExactKey,
                            label: '精确无损 (${exactDiffs.length})',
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
                              side: const BorderSide(color: _borderColor),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: const SizedBox(
                              width: double.infinity,
                              child: Padding(
                                padding: EdgeInsets.all(10),
                                child: Text(
                                  '当前筛选条件下无匹配字幕条目。',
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
                                        '${diff.cueId} · 文本${diff.textExact ? "一致" : "差异"} · 时间${diff.timingExact ? "一致" : "量化漂移"}',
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
                                        '起 ${diff.startDriftMs.toStringAsFixed(3)}ms / 止 ${diff.endDriftMs.toStringAsFixed(3)}ms',
                                        style: const TextStyle(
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
                          '边车告警（导出 ${report.exportWarnings.length} / 导入 ${report.importWarnings.length}）',
                          style: const TextStyle(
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
                              style: const TextStyle(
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
            const Text(
              '仅审计独立字幕边车往返，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。',
              key: CaptionSidecarRoundtripAuditStrip.honestyNoticeKey,
              style: TextStyle(color: _textMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
