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
import 'package:studio_editor_ui/caption_delivery_export_strips_i18n.dart';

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
  static const Key technicalLtrKey = Key('c46-bundle-technical-ltr');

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
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CaptionDeliveryExportStripsStrings get _t =>
      CaptionDeliveryExportStripsStrings.of(context);

  Color get _bgSurface => Color(_palette.canvas);
  Color get _bgCard => Color(_palette.surface);
  Color get _borderColor => Color(_palette.hairline);
  Color get _accentColor => Color(_palette.accent);
  Color get _onAccentColor => Color(_palette.onAccent);
  Color get _accentReady => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlocked => Color(_palette.statusError);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textMuted => Color(_palette.textSecondary);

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
      return (_t.bundleStatusNone, _accentWarn);
    }
    final total = bundle.requestedFormats.length;
    final ready = _readyCount;
    if (ready == total) {
      return (_t.bundleStatusAllReady(ready, total), _accentReady);
    }
    if (ready == 0) {
      return (_t.bundleStatusAllBlocked(total), _accentBlocked);
    }
    return (_t.bundleStatusPartial(ready, total), _accentWarn);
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
        side: BorderSide(color: _borderColor),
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
                Text(
                  _t.bundleTitle,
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
                        style: TextStyle(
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
                      child: Text(_t.bundlePreviewBtn),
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
                      child: Text(_t.bundleExportBtn),
                    ),
                  ),
                ),
                if (bundle != null)
                  _wrapButtonSemantics(
                    enabled: true,
                    selected: _copiedNotice == _t.bundleCopiedSummaryNotice,
                    child: SizedBox(
                      key: CaptionSidecarBundleExportStrip.copySummaryButtonKey,
                      height: EditingBayTokens.minTouch,
                      child: OutlinedButton.icon(
                        onPressed: () => _copyText(
                          CaptionSidecarBundleExportStrip
                              .buildDeterministicBundleSummaryText(bundle),
                          _t.bundleCopiedSummaryNotice,
                          isSummary: true,
                        ),
                        icon: const Icon(Icons.copy_all_outlined, size: 16),
                        label: Text(_t.bundleCopySummaryBtn),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            148,
                            EditingBayTokens.minTouch,
                          ),
                          foregroundColor: _textPrimary,
                          backgroundColor: _bgCard,
                          side: BorderSide(color: _borderColor),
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
                  child: Text(
                    _t.bundleSelectFormatHint,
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
              child: Directionality(
                key: CaptionSidecarBundleExportStrip.technicalLtrKey,
                textDirection: TextDirection.ltr,
                child: Text(
                  _t.bundleSidecarOnlyNotice,
                  style: TextStyle(color: _textMuted, fontSize: 12),
                ),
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
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _t.bundleEntryStatus(ready),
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
                _t.bundleScriptsOverlaps(entry.preflight.detectedScripts.length, entry.preflight.overlaps.length),
                style: TextStyle(color: _textMuted, fontSize: 12),
              ),
              for (final issue in issues) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  _t.bundleBlockingLine(issue.code, issue.description),
                  style: TextStyle(color: _accentBlocked, fontSize: 12),
                ),
              ],
              for (final desc in warnings) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  _t.bundleWarningLine(desc),
                  style: TextStyle(color: _accentWarn, fontSize: 12),
                ),
              ],
              const SizedBox(height: 8),
              _wrapButtonSemantics(
                enabled: ready,
                selected: _copiedNotice == _t.bundleCopiedEntryNotice(formatLabel),
                child: SizedBox(
                  key: CaptionSidecarBundleExportStrip.copyEntryButtonKey(
                    entry.format,
                  ),
                  height: EditingBayTokens.minTouch,
                  child: OutlinedButton.icon(
                    onPressed: ready
                        ? () => _copyText(
                              entry.export!.text,
                              _t.bundleCopiedEntryNotice(formatLabel),
                            )
                        : null,
                    icon: const Icon(Icons.content_copy_outlined, size: 16),
                    label: Text(_t.bundleCopyEntryBtn(formatLabel)),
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
                  Text(
                    _t.bundleAssAuditTitle,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (audit.fallbackUsed) _buildTag(_t.bundleFallbackTriggered, _accentWarn),
                  if (audit.hasRtl)
                    _buildTag('RTL', _accentColor),
                  if (audit.hasEmoji)
                    _buildTag(
                      'Emoji',
                      Color(_palette.statusInfo),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _t.bundleAssFontResolution(audit.requestedFamily, audit.resolvedFamily),
                style: TextStyle(color: _textPrimary, fontSize: 12),
              ),
              if (audit.blockingCode != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  _t.bundleBlockingLine(audit.blockingCode ?? '', audit.blockingDescription ?? ''),
                  style: TextStyle(color: _accentBlocked, fontSize: 12),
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
                        _t.bundleScriptTag(script),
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
                  _t.bundleMissingScripts(audit.missingScripts.join(', ')),
                  style: TextStyle(color: _accentBlocked, fontSize: 12),
                ),
              ],
              for (final desc in audit.warningDescriptions) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  _t.bundleWarningLine(desc),
                  style: TextStyle(color: _accentWarn, fontSize: 12),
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
