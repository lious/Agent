/// Pure-Flutter inline bilingual subtitle sidecar preflight, dual-script ASS
/// font coverage, safe-area layout, and roundtrip fidelity audit strip.
///
/// Directly wires [doc.auditBilingualCaptionSidecar] and
/// [doc.BilingualCaptionSidecarAuditReport] without modal dialogs, without
/// native bindings, without burning bilingual subtitles into MP4 or preview
/// frames, and without claiming arbitrary ASS lossless roundtrip.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/studio_document.dart' as doc;

class CaptionBilingualSidecarAuditStrip extends StatefulWidget {
  const CaptionBilingualSidecarAuditStrip({
    super.key,
    required this.track,
    this.initialFormat = doc.CaptionFormat.srt,
    this.initialStack = doc.BilingualStack.secondaryBelow,
    this.fontPolicy,
    this.layoutRequest,
    this.onReportUpdated,
  });

  final doc.BilingualSubtitleTrack track;
  final doc.CaptionFormat initialFormat;
  final doc.BilingualStack initialStack;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final doc.BilingualLayoutRequest? layoutRequest;
  final ValueChanged<doc.BilingualCaptionSidecarAuditReport>? onReportUpdated;

  @override
  State<CaptionBilingualSidecarAuditStrip> createState() =>
      _CaptionBilingualSidecarAuditStripState();
}

class _CaptionBilingualSidecarAuditStripState
    extends State<CaptionBilingualSidecarAuditStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _accentInfo = Color(EditingBayTokens.accent);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  late doc.CaptionFormat _format;
  late doc.BilingualStack _stack;
  late doc.BilingualCaptionSidecarAuditReport _report;

  @override
  void initState() {
    super.initState();
    _format = widget.initialFormat;
    _stack = widget.initialStack;
    _report = _evaluate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onReportUpdated?.call(_report);
      }
    });
  }

  @override
  void didUpdateWidget(
    covariant CaptionBilingualSidecarAuditStrip oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track != widget.track ||
        oldWidget.fontPolicy != widget.fontPolicy ||
        oldWidget.layoutRequest != widget.layoutRequest) {
      _report = _evaluate();
      widget.onReportUpdated?.call(_report);
    }
  }

  doc.BilingualCaptionSidecarAuditReport _evaluate() {
    return doc.auditBilingualCaptionSidecar(
      widget.track,
      _format,
      stack: _stack,
      fontPolicy: widget.fontPolicy,
      layoutRequest: widget.layoutRequest,
    );
  }

  void _selectFormat(doc.CaptionFormat next) {
    setState(() {
      _format = next;
      _report = _evaluate();
    });
    widget.onReportUpdated?.call(_report);
  }

  void _selectStack(doc.BilingualStack next) {
    setState(() {
      _stack = next;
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

  String _stackLabel(doc.BilingualStack stack) {
    switch (stack) {
      case doc.BilingualStack.secondaryBelow:
        return '主上副下';
      case doc.BilingualStack.primaryBelow:
        return '副上主下';
    }
  }

  String _stackKeySuffix(doc.BilingualStack stack) {
    switch (stack) {
      case doc.BilingualStack.secondaryBelow:
        return 'secondary_below';
      case doc.BilingualStack.primaryBelow:
        return 'primary_below';
    }
  }

  String _statusHeadline(doc.BilingualCaptionSidecarAuditReport report) {
    if (!report.ready) {
      return '已阻断（不可导出）';
    }
    if (report.lossless) {
      return '可导出（无损）';
    }
    return '可导出（有损/降级）';
  }

  Color _statusAccent(doc.BilingualCaptionSidecarAuditReport report) {
    if (!report.ready) {
      return _accentBlocked;
    }
    if (report.lossless) {
      return _accentReady;
    }
    return _accentWarn;
  }

  Widget _buildToggleButton({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: OutlinedButton(
        key: key,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: selected
              ? _accentReady.withValues(alpha: 0.16)
              : _bgCard,
          foregroundColor: selected ? _accentReady : _textPrimary,
          side: BorderSide(
            color: selected ? _accentReady : _borderColor,
            width: selected ? 1.5 : 1,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        child: Text(label),
      ),
    );
  }

  Widget _buildBadge(String text, Color color) {
    return Container(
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
          Text(label, style: const TextStyle(color: _textMuted, fontSize: 11)),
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

  String _joinScripts(List<String> scripts) =>
      scripts.isEmpty ? '无' : scripts.join(', ');

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final accent = _statusAccent(report);

    return Container(
      key: const Key('bilingual_caption_audit_strip'),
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
          Row(
            children: [
              const Expanded(
                child: Text(
                  '双语字幕边车预检与字形/安全区/往返审计',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _buildBadge(_statusHeadline(report), accent),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final format in doc.CaptionFormat.values)
                _buildToggleButton(
                  key: Key(
                    'bilingual_caption_format_${_formatKeySuffix(format)}',
                  ),
                  label: _formatLabel(format),
                  selected: _format == format,
                  onPressed: () => _selectFormat(format),
                ),
              for (final stack in doc.BilingualStack.values)
                _buildToggleButton(
                  key: Key(
                    'bilingual_caption_stack_${_stackKeySuffix(stack)}',
                  ),
                  label: _stackLabel(stack),
                  selected: _stack == stack,
                  onPressed: () => _selectStack(stack),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: ElevatedButton(
                  key: const Key('bilingual_caption_rerun_audit_btn'),
                  onPressed: _rerunAudit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: _bgCard,
                    foregroundColor: _textPrimary,
                    side: const BorderSide(color: _borderColor),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  child: const Text('重新审计双语边车'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildBadge('ready: ${report.ready}', accent),
              _buildBadge(
                'lossless: ${report.lossless}',
                report.lossless ? _accentReady : _accentWarn,
              ),
              if (report.hasRtl) _buildBadge('含 RTL 双向脚本', _accentInfo),
              if (report.hasEmoji) _buildBadge('含 Emoji 字形', _accentInfo),
              if (report.fallbackFontUsed)
                _buildBadge('ASS 字体已回退', _accentWarn),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildMetricTile(
                '往返条数',
                '${report.roundtrippedCueCount} / ${report.cueCount}',
              ),
              _buildMetricTile('主轨脚本', _joinScripts(report.primaryScripts)),
              _buildMetricTile('副轨脚本', _joinScripts(report.secondaryScripts)),
              _buildMetricTile('合并脚本', _joinScripts(report.combinedScripts)),
              _buildMetricTile(
                '缺失脚本',
                _joinScripts(report.missingScripts),
                valueColor: report.missingScripts.isNotEmpty
                    ? _accentBlocked
                    : _accentReady,
              ),
              _buildMetricTile(
                'ASS 选用字体',
                report.resolvedAssFontFamily ?? '未解析/不适用',
              ),
              _buildMetricTile(
                '安全区布局',
                !report.layoutChecked
                    ? '未校验'
                    : '压缩:${report.layoutCompressed} / 下限钳制:${report.layoutClamped}',
                valueColor: (report.layoutCompressed || report.layoutClamped)
                    ? _accentWarn
                    : _accentReady,
              ),
              _buildMetricTile(
                '文本/时码匹配',
                '文本:${report.exactTextMatch} / 时码:${report.exactTimingMatch}',
              ),
              _buildMetricTile(
                '最大起止漂移',
                '起 ${report.maxStartDriftMs.toStringAsFixed(2)}ms · 止 ${report.maxEndDriftMs.toStringAsFixed(2)}ms',
              ),
              _buildMetricTile(
                '量化受影响条',
                report.quantizedCueIds.isEmpty
                    ? '无'
                    : report.quantizedCueIds.join(', '),
              ),
            ],
          ),
          if (report.blockingIssues.isNotEmpty) ...[
            const SizedBox(height: 12),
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
                  const Text(
                    'Fail-Closed 阻断项',
                    style: TextStyle(
                      color: _accentBlocked,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final issue in report.blockingIssues)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '• ${issue.code}: ${issue.description}',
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
          if (report.warningDescriptions.isNotEmpty) ...[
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
                    '导出/导入告警（导出 ${report.exportWarnings.length} · 导入 ${report.importWarnings.length}）',
                    style: const TextStyle(
                      color: _accentWarn,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final warning in report.warningDescriptions)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '• $warning',
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
            child: const Text(
              '仅审计双语独立字幕边车，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。',
              style: TextStyle(color: _textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
