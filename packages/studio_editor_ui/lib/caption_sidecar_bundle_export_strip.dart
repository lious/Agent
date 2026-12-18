/// Pure-Flutter inline multi-format (SRT / WebVTT / ASS) caption sidecar bundle
/// export & ASS font fallback coverage audit strip.
///
/// Directly wires [doc.exportCaptionSidecarBundle] and
/// [doc.auditAssFontFallbackCoverage] with per-format blocking isolation,
/// touch targets >= 48x48dp, zero modal dialogs, and a permanent statement that
/// subtitles are never burned into MP4 or preview frames.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/studio_document.dart' as doc;

class CaptionSidecarBundleExportStrip extends StatefulWidget {
  const CaptionSidecarBundleExportStrip({
    super.key,
    required this.document,
    this.initialFormats = const <doc.CaptionFormat>{
      doc.CaptionFormat.srt,
      doc.CaptionFormat.vtt,
      doc.CaptionFormat.ass,
    },
    this.fontPolicy,
    this.includeMotion = true,
    this.onExportBundle,
  });

  final doc.ProjectDocument document;
  final Set<doc.CaptionFormat> initialFormats;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final bool includeMotion;
  final ValueChanged<doc.CaptionSidecarBundleResult>? onExportBundle;

  @override
  State<CaptionSidecarBundleExportStrip> createState() =>
      _CaptionSidecarBundleExportStripState();
}

class _CaptionSidecarBundleExportStripState
    extends State<CaptionSidecarBundleExportStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  late Set<doc.CaptionFormat> _selectedFormats;
  doc.CaptionSidecarBundleResult? _bundle;

  @override
  void initState() {
    super.initState();
    _selectedFormats = Set<doc.CaptionFormat>.from(widget.initialFormats);
    _recomputeBundle();
  }

  @override
  void didUpdateWidget(covariant CaptionSidecarBundleExportStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document != widget.document ||
        oldWidget.fontPolicy != widget.fontPolicy ||
        oldWidget.includeMotion != widget.includeMotion) {
      _recomputeBundle();
    }
  }

  void _recomputeBundle() {
    if (_selectedFormats.isEmpty) {
      setState(() {
        _bundle = null;
      });
      return;
    }
    final result = doc.exportCaptionSidecarBundle(
      widget.document,
      _selectedFormats,
      fontPolicy: widget.fontPolicy,
      includeMotion: widget.includeMotion,
    );
    setState(() {
      _bundle = result;
    });
  }

  void _toggleFormat(doc.CaptionFormat format) {
    setState(() {
      if (_selectedFormats.contains(format)) {
        _selectedFormats.remove(format);
      } else {
        _selectedFormats.add(format);
      }
      if (_selectedFormats.isEmpty) {
        _bundle = null;
      } else {
        _bundle = doc.exportCaptionSidecarBundle(
          widget.document,
          _selectedFormats,
          fontPolicy: widget.fontPolicy,
          includeMotion: widget.includeMotion,
        );
      }
    });
  }

  bool get _hasAnyExportReady {
    final bundle = _bundle;
    if (bundle == null) return false;
    return bundle.entries.values.any((entry) => entry.export != null);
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

  @override
  Widget build(BuildContext context) {
    final bundle = _bundle;
    final hasFormats = _selectedFormats.isNotEmpty;
    final canExport = hasFormats &&
        _hasAnyExportReady &&
        widget.onExportBundle != null &&
        bundle != null;

    return Container(
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text(
            '多格式字幕边车打包导出与字体审计',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (final format in doc.CaptionFormat.values)
                _buildFormatChip(format),
              SizedBox(
                key: const ValueKey<String>('caption_bundle_preview_button'),
                height: 48,
                child: ElevatedButton(
                  onPressed: hasFormats ? _recomputeBundle : null,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(128, 48),
                    backgroundColor: const Color(EditingBayTokens.accent),
                    foregroundColor: _textPrimary,
                  ),
                  child: const Text('生成打包预览'),
                ),
              ),
              SizedBox(
                key: const ValueKey<String>('caption_bundle_export_button'),
                height: 48,
                child: ElevatedButton(
                  onPressed: canExport
                      ? () => widget.onExportBundle!(bundle)
                      : null,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(128, 48),
                    backgroundColor: _accentReady,
                    foregroundColor: const Color(EditingBayTokens.onAccent),
                  ),
                  child: const Text('导出就绪边车'),
                ),
              ),
            ],
          ),
          if (!hasFormats) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _accentWarn),
              ),
              child: const Text(
                '请至少选择一种边车格式（SRT / WebVTT / ASS）。',
                style: TextStyle(color: _accentWarn, fontSize: 13),
              ),
            ),
          ],
          if (bundle != null) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (final format in bundle.requestedFormats)
                  _buildEntryCard(bundle.entries[format]!),
              ],
            ),
            if (bundle.assFontAudit != null) ...<Widget>[
              const SizedBox(height: 12),
              _buildAssFontAuditPanel(bundle.assFontAudit!),
            ],
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: _borderColor),
            ),
            child: const Text(
              '仅导出独立字幕边车文件，绝不烧录字幕进 MP4 或预览帧。',
              style: TextStyle(color: _textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormatChip(doc.CaptionFormat format) {
    final selected = _selectedFormats.contains(format);
    return SizedBox(
      key: ValueKey<String>('caption_bundle_chip_${format.name}'),
      height: 48,
      child: OutlinedButton(
        onPressed: () => _toggleFormat(format),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(84, 48),
          backgroundColor: selected ? const Color(EditingBayTokens.surfaceRaised) : _bgCard,
          foregroundColor: _textPrimary,
          side: BorderSide(
            color: selected ? _accentReady : _borderColor,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          selected ? '${_formatLabel(format)} ✓' : _formatLabel(format),
        ),
      ),
    );
  }

  Widget _buildEntryCard(doc.CaptionSidecarBundleEntry entry) {
    final ready = entry.export != null && entry.preflight.exportReady;
    final statusColor = ready ? _accentReady : _accentBlocked;
    final warnings = entry.preflight.warningDescriptions;
    final issues = entry.preflight.blockingIssues;

    return Container(
      width: 280,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: statusColor.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                _formatLabel(entry.format),
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                ready ? '可导出' : '已阻断',
                style: TextStyle(
                  color: statusColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '脚本数：${entry.preflight.detectedScripts.length} · 重叠：${entry.preflight.overlaps.length}',
            style: const TextStyle(color: _textMuted, fontSize: 12),
          ),
          for (final issue in issues) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '阻断：${issue.code} · ${issue.description}',
              style: const TextStyle(color: _accentBlocked, fontSize: 12),
            ),
          ],
          for (final desc in warnings) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '告警：$desc',
              style: const TextStyle(color: _accentWarn, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAssFontAuditPanel(doc.AssFontFallbackAuditReport audit) {
    final borderColor = audit.ready ? _accentReady : _accentBlocked;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Text(
                'ASS 字体回退覆盖审计',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (audit.fallbackUsed)
                _buildTag('已触发回退', _accentWarn),
              if (audit.hasRtl) _buildTag('RTL', const Color(EditingBayTokens.accent)),
              if (audit.hasEmoji) _buildTag('Emoji', const Color(EditingBayTokens.statusInfo)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '请求字体：${audit.requestedFamily ?? '未提供'} → 实际解析：${audit.resolvedFamily ?? '未解析'}',
            style: const TextStyle(color: _textPrimary, fontSize: 12),
          ),
          if (audit.blockingCode != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '阻断：${audit.blockingCode} · ${audit.blockingDescription ?? ''}',
              style: const TextStyle(color: _accentBlocked, fontSize: 12),
            ),
          ],
          if (audit.detectedScripts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final script in audit.detectedScripts)
                  _buildTag(
                    '脚本 $script',
                    audit.missingScripts.contains(script)
                        ? _accentBlocked
                        : _accentReady,
                  ),
              ],
            ),
          ],
          if (audit.missingScripts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '缺失脚本：${audit.missingScripts.join(', ')}',
              style: const TextStyle(color: _accentBlocked, fontSize: 12),
            ),
          ],
          for (final desc in audit.warningDescriptions) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '告警：$desc',
              style: const TextStyle(color: _accentWarn, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
