/// Pure-Flutter inline multi-format (SRT / WebVTT / ASS) caption sidecar bundle
/// export & ASS font fallback coverage audit strip.
///
/// Directly wires [doc.exportCaptionSidecarBundle] and
/// [doc.auditAssFontFallbackCoverage] with per-format blocking isolation,
/// touch targets >= 48x48dp, zero modal dialogs, and a permanent statement that
/// subtitles are never burned into MP4 or preview frames.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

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
    this.onSummaryCopied,
  });

  static const Key statusBadgeKey = ValueKey<String>(
    'caption_bundle_status_badge',
  );
  static const Key copiedBadgeKey = ValueKey<String>(
    'caption_bundle_copied_badge',
  );
  static const Key previewButtonKey = ValueKey<String>(
    'caption_bundle_preview_button',
  );
  static const Key exportButtonKey = ValueKey<String>(
    'caption_bundle_export_button',
  );
  static const Key copySummaryButtonKey = ValueKey<String>(
    'caption_bundle_copy_summary',
  );
  static const Key emptyFormatHintKey = ValueKey<String>(
    'caption_bundle_empty_format_hint',
  );

  static Key formatChipKey(doc.CaptionFormat format) =>
      ValueKey<String>('caption_bundle_chip_${format.name}');

  static Key copyEntryButtonKey(doc.CaptionFormat format) =>
      ValueKey<String>('caption_bundle_copy_entry_${format.name}');

  /// Six permanent honesty locks carried by every deterministic bundle summary.
  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnly=true',
    'burnedIntoMp4=false',
    'burnedIntoPreview=false',
    'arbitraryAssLosslessClaimed=false',
    'previewExportConsistent=false',
    'silentOverwriteManualEdits=false',
  ];

  final doc.ProjectDocument document;
  final Set<doc.CaptionFormat> initialFormats;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final bool includeMotion;
  final ValueChanged<doc.CaptionSidecarBundleResult>? onExportBundle;
  final ValueChanged<String>? onSummaryCopied;

  /// Builds a deterministic, timestamp-free plain-text audit summary for a
  /// multi-format caption sidecar bundle, carrying all permanent honesty locks.
  static String buildDeterministicBundleSummaryText(
    doc.CaptionSidecarBundleResult bundle,
  ) {
    final orderedFormats = <doc.CaptionFormat>[
      for (final f in doc.CaptionFormat.values)
        if (bundle.entries.containsKey(f)) f,
    ];
    final requested = orderedFormats.map((f) => f.name).join(',');
    final blocking = <String>[
      for (final f in orderedFormats)
        if (bundle.blockingFormats.contains(f)) f.name,
    ].join(',');
    final perFormat = <String>[
      for (final f in orderedFormats)
        () {
          final e = bundle.entries[f]!;
          final ready = e.export != null && e.preflight.exportReady;
          return '${f.name}(ready=$ready,blocking=${e.preflight.blockingIssues.length},warnings=${e.preflight.warningDescriptions.length},overlaps=${e.preflight.overlaps.length})';
        }(),
    ].join('; ');

    final audit = bundle.assFontAudit;
    final assPart = audit == null
        ? 'assFontAudit=none'
        : 'assFontReady=${audit.ready}; '
            'assRequested=${audit.requestedFamily ?? 'none'}; '
            'assResolved=${audit.resolvedFamily ?? 'none'}; '
            'assFallbackUsed=${audit.fallbackUsed}; '
            'assMissingScripts=${audit.missingScripts.isEmpty ? 'none' : audit.missingScripts.join(',')}';

    return 'schema=studio.captionSidecarBundle.v1; '
        'allReady=${bundle.allReady}; '
        'requested=${requested.isEmpty ? 'none' : requested}; '
        'blocking=${blocking.isEmpty ? 'none' : blocking}; '
        'entries=[$perFormat]; '
        '$assPart; '
        '${permanentHonestyLocks.join('; ')}';
  }

  @override
  State<CaptionSidecarBundleExportStrip> createState() =>
      _CaptionSidecarBundleExportStripState();
}

class _CaptionSidecarBundleExportStripState
    extends State<CaptionSidecarBundleExportStrip> {
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _accentColor = Color(EditingBayTokens.accent);
  static const Color _onAccentColor = Color(EditingBayTokens.onAccent);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlocked = Color(EditingBayTokens.statusError);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textMuted = Color(EditingBayTokens.textSecondary);

  late Set<doc.CaptionFormat> _selectedFormats;
  doc.CaptionSidecarBundleResult? _bundle;
  String? _copiedNotice;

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
        _copiedNotice = null;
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
      _copiedNotice = null;
    });
  }

  void _toggleFormat(doc.CaptionFormat format) {
    setState(() {
      _copiedNotice = null;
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

  Future<void> _copyText(
    String text,
    String notice, {
    bool isSummary = false,
  }) async {
    if (isSummary) {
      widget.onSummaryCopied?.call(text);
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() {
      _copiedNotice = notice;
    });
  }

  bool get _hasAnyExportReady {
    final bundle = _bundle;
    if (bundle == null) return false;
    return bundle.entries.values.any((entry) => entry.export != null);
  }

  int get _readyCount {
    final bundle = _bundle;
    if (bundle == null) return 0;
    var count = 0;
    for (final entry in bundle.entries.values) {
      if (entry.export != null && entry.preflight.exportReady) {
        count++;
      }
    }
    return count;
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

  (String, Color) _statusBadgeSpec() {
    final bundle = _bundle;
    if (_selectedFormats.isEmpty || bundle == null) {
      return ('未选格式', _accentWarn);
    }
    final total = bundle.requestedFormats.length;
    final ready = _readyCount;
    if (ready == total) {
      return ('全就绪 $ready/$total', _accentReady);
    }
    if (ready == 0) {
      return ('全部阻断 0/$total', _accentBlocked);
    }
    return ('部分就绪 $ready/$total', _accentWarn);
  }

  Widget _wrapButtonSemantics({
    required bool enabled,
    bool selected = false,
    required Widget child,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: selected,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bundle = _bundle;
    final hasFormats = _selectedFormats.isNotEmpty;
    final canExport = hasFormats &&
        _hasAnyExportReady &&
        widget.onExportBundle != null &&
        bundle != null;
    final (statusLabel, statusColor) = _statusBadgeSpec();
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);

    return Material(
      color: _bgSurface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                const Text(
                  '多格式字幕边车打包导出与字体审计',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: CaptionSidecarBundleExportStrip.statusBadgeKey,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (_copiedNotice != null)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: CaptionSidecarBundleExportStrip.copiedBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _accentReady.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: _accentReady.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Text(
                        _copiedNotice!,
                        style: const TextStyle(
                          color: _accentReady,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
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
              children: <Widget>[
                for (final format in doc.CaptionFormat.values)
                  _buildFormatChip(format),
                _wrapButtonSemantics(
                  enabled: hasFormats,
                  child: SizedBox(
                    key: CaptionSidecarBundleExportStrip.previewButtonKey,
                    height: EditingBayTokens.minTouch,
                    child: ElevatedButton(
                      onPressed: hasFormats ? _recomputeBundle : null,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(128, EditingBayTokens.minTouch),
                        backgroundColor: _accentColor,
                        foregroundColor: _onAccentColor,
                        shape: RoundedRectangleBorder(borderRadius: radius),
                      ),
                      child: const Text('生成打包预览'),
                    ),
                  ),
                ),
                _wrapButtonSemantics(
                  enabled: canExport,
                  child: SizedBox(
                    key: CaptionSidecarBundleExportStrip.exportButtonKey,
                    height: EditingBayTokens.minTouch,
                    child: ElevatedButton(
                      onPressed: canExport
                          ? () {
                              setState(() => _copiedNotice = null);
                              widget.onExportBundle!(bundle);
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(128, EditingBayTokens.minTouch),
                        backgroundColor: _accentReady,
                        foregroundColor: _onAccentColor,
                        shape: RoundedRectangleBorder(borderRadius: radius),
                      ),
                      child: const Text('导出就绪边车'),
                    ),
                  ),
                ),
                if (bundle != null)
                  _wrapButtonSemantics(
                    enabled: true,
                    selected: _copiedNotice == '已复制打包审计摘要',
                    child: SizedBox(
                      key: CaptionSidecarBundleExportStrip.copySummaryButtonKey,
                      height: EditingBayTokens.minTouch,
                      child: OutlinedButton.icon(
                        onPressed: () => _copyText(
                          CaptionSidecarBundleExportStrip
                              .buildDeterministicBundleSummaryText(bundle),
                          '已复制打包审计摘要',
                          isSummary: true,
                        ),
                        icon: const Icon(Icons.copy_all_outlined, size: 16),
                        label: const Text('复制打包审计摘要'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            148,
                            EditingBayTokens.minTouch,
                          ),
                          foregroundColor: _textPrimary,
                          backgroundColor: _bgCard,
                          side: const BorderSide(color: _borderColor),
                          shape: RoundedRectangleBorder(borderRadius: radius),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (!hasFormats) ...<Widget>[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: CaptionSidecarBundleExportStrip.emptyFormatHintKey,
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _bgCard,
                    borderRadius: radius,
                    border: Border.all(color: _accentWarn),
                  ),
                  child: const Text(
                    '请至少选择一种边车格式（SRT / WebVTT / ASS）。',
                    style: TextStyle(color: _accentWarn, fontSize: 13),
                  ),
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
      ),
    );
  }

  Widget _buildFormatChip(doc.CaptionFormat format) {
    final selected = _selectedFormats.contains(format);
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return _wrapButtonSemantics(
      enabled: true,
      selected: selected,
      child: SizedBox(
        key: CaptionSidecarBundleExportStrip.formatChipKey(format),
        height: EditingBayTokens.minTouch,
        child: OutlinedButton(
          onPressed: () => _toggleFormat(format),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(84, EditingBayTokens.minTouch),
            backgroundColor: selected ? _accentColor : _bgCard,
            foregroundColor: selected ? _onAccentColor : _textPrimary,
            side: BorderSide(
              color: selected ? _accentColor : _borderColor,
              width: selected ? 1.5 : 1,
            ),
            shape: RoundedRectangleBorder(borderRadius: radius),
          ),
          child: Text(
            selected ? '${_formatLabel(format)} ✓' : _formatLabel(format),
          ),
        ),
      ),
    );
  }

  Widget _buildEntryCard(doc.CaptionSidecarBundleEntry entry) {
    final ready = entry.export != null && entry.preflight.exportReady;
    final statusColor = ready ? _accentReady : _accentBlocked;
    final warnings = entry.preflight.warningDescriptions;
    final issues = entry.preflight.blockingIssues;
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    final formatLabel = _formatLabel(entry.format);

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 320),
      child: Material(
        color: _bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: statusColor.withValues(alpha: 0.7)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    formatLabel,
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
              const SizedBox(height: 8),
              _wrapButtonSemantics(
                enabled: ready,
                selected: _copiedNotice == '已复制 $formatLabel 边车',
                child: SizedBox(
                  key: CaptionSidecarBundleExportStrip.copyEntryButtonKey(
                    entry.format,
                  ),
                  height: EditingBayTokens.minTouch,
                  child: OutlinedButton.icon(
                    onPressed: ready
                        ? () => _copyText(
                              entry.export!.text,
                              '已复制 $formatLabel 边车',
                            )
                        : null,
                    icon: const Icon(Icons.content_copy_outlined, size: 16),
                    label: Text('复制 $formatLabel 边车'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(140, EditingBayTokens.minTouch),
                      foregroundColor: _textPrimary,
                      side: BorderSide(
                        color: ready
                            ? _accentReady.withValues(alpha: 0.7)
                            : _borderColor,
                      ),
                      shape: RoundedRectangleBorder(borderRadius: radius),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAssFontAuditPanel(doc.AssFontFallbackAuditReport audit) {
    final borderColor = audit.ready ? _accentReady : _accentBlocked;
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return Material(
      color: _bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor.withValues(alpha: 0.7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(12),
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
                  if (audit.fallbackUsed) _buildTag('已触发回退', _accentWarn),
                  if (audit.hasRtl)
                    _buildTag('RTL', const Color(EditingBayTokens.accent)),
                  if (audit.hasEmoji)
                    _buildTag(
                      'Emoji',
                      const Color(EditingBayTokens.statusInfo),
                    ),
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
        ),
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
