/// Pure-Flutter inline SRT / WebVTT / ASS caption sidecar roundtrip fidelity
/// and non-integer frame timecode drift audit strip.
///
/// Directly wires [doc.auditCaptionSidecarRoundtrip],
/// [doc.CaptionSidecarRoundtripAuditReport], and [doc.CaptionRoundtripCueDiff]
/// without modal dialogs, without platform I/O or native bindings, without
/// burning subtitles into MP4 or preview frames, and without claiming
/// arbitrary ASS lossless roundtrip.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/studio_document.dart' as doc;

class CaptionSidecarRoundtripAuditStrip extends StatefulWidget {
  const CaptionSidecarRoundtripAuditStrip({
    super.key,
    required this.document,
    this.initialFormat = doc.CaptionFormat.srt,
    this.fontPolicy,
    this.includeMotion = true,
    this.onReportUpdated,
  });

  final doc.ProjectDocument document;
  final doc.CaptionFormat initialFormat;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final bool includeMotion;
  final ValueChanged<doc.CaptionSidecarRoundtripAuditReport>? onReportUpdated;

  @override
  State<CaptionSidecarRoundtripAuditStrip> createState() =>
      _CaptionSidecarRoundtripAuditStripState();
}

class _CaptionSidecarRoundtripAuditStripState
    extends State<CaptionSidecarRoundtripAuditStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  late doc.CaptionFormat _format;
  late doc.CaptionSidecarRoundtripAuditReport _report;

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
    });
    widget.onReportUpdated?.call(_report);
  }

  void _rerunAudit() {
    setState(() {
      _report = _evaluate();
    });
    widget.onReportUpdated?.call(_report);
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

  String _formatKeySuffix(doc.CaptionFormat format) {
    switch (format) {
      case doc.CaptionFormat.srt:
        return 'srt';
      case doc.CaptionFormat.vtt:
        return 'vtt';
      case doc.CaptionFormat.ass:
        return 'ass';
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

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final statusColor = _statusColor(report);
    final quantizedSet = report.quantizedCueIds.toSet();

    return Container(
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '字幕边车往返保真度审计',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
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
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final format in doc.CaptionFormat.values)
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 64,
                    minHeight: 48,
                  ),
                  child: InkWell(
                    key: Key('roundtrip-format-chip-${_formatKeySuffix(format)}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _selectFormat(format),
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _format == format
                            ? _accentReady.withValues(alpha: 0.18)
                            : _bgCard,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _format == format ? _accentReady : _borderColor,
                        ),
                      ),
                      child: Text(
                        _formatLabel(format),
                        style: TextStyle(
                          color: _format == format ? _accentReady : _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 120, minHeight: 48),
                child: ElevatedButton(
                  key: const Key('roundtrip-rerun-btn'),
                  onPressed: _rerunAudit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _bgCard,
                    foregroundColor: _textPrimary,
                    minimumSize: const Size(120, 48),
                    side: const BorderSide(color: _borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('重新审计往返保真度'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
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
          if (report.blockingIssues.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _accentBlocked.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _accentBlocked),
              ),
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
          ],
          if (report.cueDiffs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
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
                    '逐条往返漂移明细（量化受影响：${report.quantizedCueIds.length} 条）',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final diff in report.cueDiffs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${diff.cueId} · 文本${diff.textExact ? "一致" : "差异"} · 时间${diff.timingExact ? "一致" : "量化漂移"}',
                              style: TextStyle(
                                color: quantizedSet.contains(diff.cueId)
                                    ? _accentWarn
                                    : _textPrimary,
                                fontSize: 12,
                                fontWeight: quantizedSet.contains(diff.cueId)
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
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
                ],
              ),
            ),
          ],
          if (report.warningDescriptions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _accentWarn.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _accentWarn.withValues(alpha: 0.6)),
              ),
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
          ],
          const SizedBox(height: 10),
          const Text(
            '仅审计独立字幕边车往返，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。',
            style: TextStyle(color: _textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
