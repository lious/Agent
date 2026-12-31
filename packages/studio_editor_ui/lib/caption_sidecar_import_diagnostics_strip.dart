/// Pure-Flutter inline SRT / WebVTT / ASS sidecar pre-import diagnostics strip.
///
/// Wraps [doc.inspectCaptionSidecarImport] without touching `dart:io` or
/// `dart:ffi`, without opening modal dialogs, and without burning subtitles
/// into MP4 or preview frames. Blocks apply whenever
/// [doc.CaptionSidecarImportReport.importReady] is false or any manual-edit /
/// locked-track conflict exists.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'caption_import_roundtrip_asr_strips_i18n.dart';

class CaptionSidecarImportDiagnosticsStrip extends StatefulWidget {
  const CaptionSidecarImportDiagnosticsStrip({
    super.key,
    this.initialFormat = doc.CaptionFormat.srt,
    this.initialText = '',
    this.fontPolicy,
    this.targetDocument,
    this.targetTrackId,
    this.onApplyVerifiedReport,
    this.onSelectConflictCueId,
    this.onSummaryCopied,
  });

  static const Key stripKey = Key('caption-import-diagnostics-strip');
  static const Key statusBadgeKey = Key('caption-import-status-badge');
  static const Key copiedBadgeKey = Key('caption-import-copied-badge');
  static const Key textFieldKey = Key('caption-import-text-field');
  static const Key inspectButtonKey = Key('caption-import-inspect-button');
  static const Key applyButtonKey = Key('caption-import-apply-button');
  static const Key clearButtonKey = Key('caption-import-clear-button');
  static const Key copySummaryButtonKey = Key('caption-import-copy-summary');
  static const Key parseErrorKey = Key('caption-import-parse-error');
  static const Key internalOverlapsKey = Key('caption-internal-overlaps-list');
  static const Key manualConflictsKey = Key('caption-manual-conflicts-list');
  static const Key warningsListKey = Key('caption-import-warnings-list');
  static const Key technicalLtrKey = Key('c47-import-diag-technical-ltr');

  static Key formatChipKey(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => const Key('caption-format-srt'),
    doc.CaptionFormat.vtt => const Key('caption-format-vtt'),
    doc.CaptionFormat.ass => const Key('caption-format-ass'),
  };

  static Key manualConflictItemKey(
    int importedCueIndex,
    String existingCueId,
  ) => Key('caption-manual-conflict-$importedCueIndex-$existingCueId');

  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnly=true',
    'burnedIntoMp4=false',
    'burnedIntoPreview=false',
    'arbitraryAssLosslessClaimed=false',
    'previewExportConsistent=false',
    'silentOverwriteManualEdits=false',
  ];

  final doc.CaptionFormat initialFormat;
  final String initialText;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final doc.ProjectDocument? targetDocument;
  final String? targetTrackId;
  final ValueChanged<doc.CaptionSidecarImportReport>? onApplyVerifiedReport;
  final ValueChanged<String>? onSelectConflictCueId;
  final VoidCallback? onSummaryCopied;

  /// Pure deterministic single-line summary for clipboard / diagnostics export.
  /// Contains no wall-clock timestamps and preserves all permanent honesty locks.
  static String buildDeterministicImportSummaryText(
    doc.CaptionSidecarImportReport report,
  ) {
    final safeReady = report.importReady && report.manualConflicts.isEmpty;
    final sortedScripts = List<String>.from(report.detectedScripts)..sort();
    final scriptsText = sortedScripts.isEmpty ? 'none' : sortedScripts.join(',');
    final locksSuffix = permanentHonestyLocks.join('; ');
    return 'format=${report.format.name}; '
        'importReady=$safeReady; '
        'cues=${report.cues.length}; '
        'internalOverlaps=${report.internalOverlaps.length}; '
        'manualConflicts=${report.manualConflicts.length}; '
        'warnings=${report.warningDescriptions.length}; '
        'hasRtl=${report.hasRtl}; '
        'hasEmoji=${report.hasEmoji}; '
        'hasMultiline=${report.hasMultiline}; '
        'hasNonIntegerTimecodes=${report.hasNonIntegerTimecodes}; '
        'scripts=$scriptsText; '
        '$locksSuffix';
  }

  @override
  State<CaptionSidecarImportDiagnosticsStrip> createState() =>
      _CaptionSidecarImportDiagnosticsStripState();
}

class _CaptionSidecarImportDiagnosticsStripState
    extends State<CaptionSidecarImportDiagnosticsStrip> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CaptionImportRoundtripAsrStripsStrings get _t =>
      CaptionImportRoundtripAsrStripsStrings.of(context);

  late doc.CaptionFormat _format;
  late final TextEditingController _textController;
  doc.CaptionSidecarImportReport? _report;
  String? _parseError;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _format = widget.initialFormat;
    _textController = TextEditingController(text: widget.initialText);
    if (widget.initialText.trim().isNotEmpty) {
      _runInspection();
    }
  }

  @override
  void didUpdateWidget(
    covariant CaptionSidecarImportDiagnosticsStrip oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetDocument != widget.targetDocument ||
        oldWidget.targetTrackId != widget.targetTrackId ||
        oldWidget.fontPolicy != widget.fontPolicy) {
      if (_textController.text.trim().isNotEmpty) {
        _runInspection();
      } else if (_copiedSummary) {
        setState(() {
          _copiedSummary = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _runInspection() {
    final text = _textController.text;
    if (text.trim().isEmpty) {
      setState(() {
        _report = null;
        _parseError = mounted ? _t.importDiagEmptyError : '请先粘贴或传入 SRT / WebVTT / ASS 字幕边车文本。';
        _copiedSummary = false;
      });
      return;
    }
    try {
      final report = doc.inspectCaptionSidecarImport(
        text,
        _format,
        fontPolicy: widget.fontPolicy,
        targetDocument: widget.targetDocument,
        targetTrackId: widget.targetTrackId,
      );
      setState(() {
        _report = report;
        _parseError = null;
        _copiedSummary = false;
      });
    } on StudioException catch (e) {
      setState(() {
        _report = null;
        _parseError = mounted
            ? _t.importDiagRejected(e.code, e.path)
            : '预检拒绝 (${e.code})：${e.path.isNotEmpty ? e.path : '字幕格式或结构未通过校验'}';
        _copiedSummary = false;
      });
    } catch (e) {
      setState(() {
        _report = null;
        _parseError = mounted ? _t.importDiagFailed(e) : '预检失败：$e';
        _copiedSummary = false;
      });
    }
  }

  void _clearAll() {
    _textController.clear();
    setState(() {
      _report = null;
      _parseError = null;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary(doc.CaptionSidecarImportReport report) async {
    final summary =
        CaptionSidecarImportDiagnosticsStrip.buildDeterministicImportSummaryText(
          report,
        );
    widget.onSummaryCopied?.call();
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
  }

  String _formatLabel(doc.CaptionFormat format) => switch (format) {
    doc.CaptionFormat.srt => 'SRT',
    doc.CaptionFormat.vtt => 'WebVTT',
    doc.CaptionFormat.ass => 'ASS',
  };

  Widget _buildStatusPill({
    Key? key,
    required String label,
    required Color color,
    required ThemeData theme,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildInfoChip(String label, {Key? key, required ThemeData theme}) {
    final surfaceRaised = Color(_palette.surfaceRaised);
    final hairline = Color(_palette.hairline);
    final textPrimary = Color(_palette.textPrimary);
    return Chip(
      key: key,
      backgroundColor: surfaceRaised,
      side: BorderSide(color: hairline),
      label: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(color: textPrimary),
      ),
    );
  }

  Widget _wrapButtonSemantics({
    required bool enabled,
    bool? selected,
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

  Widget _buildAntiAliasCard({
    Key? key,
    required Color color,
    required Color borderColor,
    required EdgeInsetsGeometry padding,
    required Widget child,
  }) {
    return Material(
      key: key,
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(padding: padding, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = _report;
    final isSafeReady =
        report != null && report.importReady && report.manualConflicts.isEmpty;
    final canApply = isSafeReady && widget.onApplyVerifiedReport != null;

    final surface = Color(_palette.surface);
    final surfaceRaised = Color(_palette.surfaceRaised);
    final hairline = Color(_palette.hairline);
    final accent = Color(_palette.accent);
    final onAccent = Color(_palette.onAccent);
    final textPrimary = Color(_palette.textPrimary);
    final textSecondary = Color(_palette.textSecondary);
    final statusOk = Color(_palette.statusOk);
    final statusWarn = Color(_palette.statusWarn);
    final statusError = Color(_palette.statusError);

    final Widget statusBadgeContent;
    if (report != null) {
      statusBadgeContent = _buildStatusPill(
        key: isSafeReady
            ? const Key('caption-import-ready-badge')
            : const Key('caption-import-blocked-badge'),
        label: isSafeReady
            ? _t.importDiagStatusReady(report.cues.length)
            : _t.importDiagStatusBlocked,
        color: isSafeReady ? statusOk : statusError,
        theme: theme,
      );
    } else if (_parseError != null) {
      statusBadgeContent = _buildStatusPill(
        label: _t.importDiagStatusFailed,
        color: statusError,
        theme: theme,
      );
    } else {
      statusBadgeContent = _buildStatusPill(
        label: _t.importDiagStatusIdle,
        color: textSecondary,
        theme: theme,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: _buildAntiAliasCard(
        key: CaptionSidecarImportDiagnosticsStrip.stripKey,
        color: surface,
        borderColor: hairline,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.subtitles_outlined,
                      size: EditingBayTokens.iconSize,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _t.importDiagTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      key: CaptionSidecarImportDiagnosticsStrip.statusBadgeKey,
                      liveRegion: true,
                      child: statusBadgeContent,
                    ),
                    if (_copiedSummary)
                      Semantics(
                        liveRegion: true,
                        child: _buildStatusPill(
                          key: CaptionSidecarImportDiagnosticsStrip
                              .copiedBadgeKey,
                          label: _t.importDiagCopiedBadge,
                          color: statusOk,
                          theme: theme,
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
              children: [
                for (final fmt in doc.CaptionFormat.values)
                  _wrapButtonSemantics(
                    enabled: true,
                    selected: _format == fmt,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: OutlinedButton(
                        key: CaptionSidecarImportDiagnosticsStrip.formatChipKey(
                          fmt,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                          backgroundColor: _format == fmt
                              ? accent
                              : surfaceRaised,
                          foregroundColor: _format == fmt
                              ? onAccent
                              : textPrimary,
                          side: BorderSide(
                            color: _format == fmt ? accent : hairline,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _format = fmt;
                            _copiedSummary = false;
                          });
                          if (_textController.text.trim().isNotEmpty) {
                            _runInspection();
                          }
                        },
                        child: Text(_formatLabel(fmt)),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: CaptionSidecarImportDiagnosticsStrip.textFieldKey,
              controller: _textController,
              maxLines: 4,
              style: theme.textTheme.bodyMedium?.copyWith(color: textPrimary),
              onChanged: (_) {
                if (_copiedSummary) {
                  setState(() {
                    _copiedSummary = false;
                  });
                }
              },
              decoration: InputDecoration(
                filled: true,
                fillColor: surfaceRaised,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  borderSide: BorderSide(color: hairline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  borderSide: BorderSide(color: hairline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  borderSide: BorderSide(
                    color: Color(_palette.focusRing),
                  ),
                ),
                isDense: true,
                labelText: _t.importDiagFieldLabel,
                labelStyle: TextStyle(color: textSecondary),
                hintText: _t.importDiagFieldHint,
                hintStyle: TextStyle(color: textSecondary),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _wrapButtonSemantics(
                  enabled: true,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: OutlinedButton.icon(
                      key: CaptionSidecarImportDiagnosticsStrip
                          .inspectButtonKey,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        foregroundColor: textPrimary,
                        side: BorderSide(color: hairline),
                      ),
                      onPressed: _runInspection,
                      icon: Icon(
                        Icons.fact_check_outlined,
                        size: EditingBayTokens.iconSize,
                      ),
                      label: Text(_t.importDiagInspectBtn),
                    ),
                  ),
                ),
                _wrapButtonSemantics(
                  enabled: canApply,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: FilledButton.icon(
                      key: CaptionSidecarImportDiagnosticsStrip.applyButtonKey,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        backgroundColor: accent,
                        foregroundColor: onAccent,
                      ),
                      onPressed: canApply
                          ? () => widget.onApplyVerifiedReport!(report)
                          : null,
                      icon: Icon(
                        Icons.check_circle_outline,
                        size: EditingBayTokens.iconSize,
                      ),
                      label: Text(_t.importDiagApplyBtn),
                    ),
                  ),
                ),
                _wrapButtonSemantics(
                  enabled: true,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: OutlinedButton.icon(
                      key: CaptionSidecarImportDiagnosticsStrip.clearButtonKey,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                        foregroundColor: textSecondary,
                        side: BorderSide(color: hairline),
                      ),
                      onPressed: _clearAll,
                      icon: Icon(
                        Icons.delete_sweep_outlined,
                        size: EditingBayTokens.iconSize,
                      ),
                      label: Text(_t.importDiagClearBtn),
                    ),
                  ),
                ),
                if (report != null)
                  _wrapButtonSemantics(
                    enabled: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: OutlinedButton.icon(
                        key: CaptionSidecarImportDiagnosticsStrip
                            .copySummaryButtonKey,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                          foregroundColor: accent,
                          side: BorderSide(color: hairline),
                        ),
                        onPressed: () => _copySummary(report),
                        icon: Icon(
                          Icons.copy_all_outlined,
                          size: EditingBayTokens.iconSize,
                        ),
                        label: Text(_t.importDiagCopyBtn),
                      ),
                    ),
                  ),
              ],
            ),
            if (_parseError != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: _buildAntiAliasCard(
                  key: CaptionSidecarImportDiagnosticsStrip.parseErrorKey,
                  color: surfaceRaised,
                  borderColor: statusError.withValues(alpha: 0.6),
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    _parseError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: statusError,
                    ),
                  ),
                ),
              ),
            ],
            if (report != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildInfoChip(
                    _t.importDiagFormatChip(_formatLabel(report.format)),
                    theme: theme,
                  ),
                  _buildInfoChip(_t.importDiagCountChip(report.cues.length), theme: theme),
                  if (report.hasRtl)
                    _buildInfoChip(
                      'RTL',
                      key: const Key('caption-feature-rtl'),
                      theme: theme,
                    ),
                  if (report.hasEmoji)
                    _buildInfoChip(
                      'Emoji',
                      key: const Key('caption-feature-emoji'),
                      theme: theme,
                    ),
                  if (report.hasMultiline)
                    _buildInfoChip(
                      _t.importDiagMultilineChip,
                      key: const Key('caption-feature-multiline'),
                      theme: theme,
                    ),
                  if (report.hasNonIntegerTimecodes)
                    _buildInfoChip(
                      _t.importDiagNonIntegerChip,
                      key: const Key('caption-feature-non-integer-timecode'),
                      theme: theme,
                    ),
                  for (final script in report.detectedScripts)
                    _buildInfoChip(_t.importDiagScriptChip(script), theme: theme),
                ],
              ),
              if (report.internalOverlaps.isNotEmpty) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: _buildAntiAliasCard(
                    key: CaptionSidecarImportDiagnosticsStrip
                        .internalOverlapsKey,
                    color: surfaceRaised,
                    borderColor: statusError.withValues(alpha: 0.6),
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      _t.importDiagOverlapBanner(report.internalOverlaps.length),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: statusError,
                      ),
                    ),
                  ),
                ),
              ],
              if (report.manualConflicts.isNotEmpty) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: _buildAntiAliasCard(
                    key: CaptionSidecarImportDiagnosticsStrip
                        .manualConflictsKey,
                    color: surfaceRaised,
                    borderColor: statusError.withValues(alpha: 0.6),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _t.importDiagManualConflictsHeader(report.manualConflicts.length),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: statusError,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final conflict in report.manualConflicts) ...[
                          _wrapButtonSemantics(
                            enabled: widget.onSelectConflictCueId != null,
                            child: Material(
                              color: surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  EditingBayTokens.cardRadius,
                                ),
                                side: BorderSide(color: hairline),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                key: CaptionSidecarImportDiagnosticsStrip
                                    .manualConflictItemKey(
                                      conflict.importedCueIndex,
                                      conflict.existingCueId,
                                    ),
                                onTap: widget.onSelectConflictCueId == null
                                    ? null
                                    : () => widget.onSelectConflictCueId!(
                                        conflict.existingCueId,
                                      ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: EditingBayTokens.minTouch,
                                    minHeight: EditingBayTokens.minTouch,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            _t.importDiagManualConflictItem(
                                    indexOneBased: conflict.importedCueIndex + 1,
                                    existingCueId: conflict.existingCueId,
                                    trackLocked: conflict.trackLocked,
                                    manualFields: conflict.manualFields,
                                  ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(color: textPrimary),
                                          ),
                                        ),
                                        if (widget.onSelectConflictCueId !=
                                            null)
                                          Icon(
                                            Icons.my_location_outlined,
                                            size: EditingBayTokens.iconSize,
                                            color: accent,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              if (report.warningDescriptions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: _buildAntiAliasCard(
                    key: CaptionSidecarImportDiagnosticsStrip.warningsListKey,
                    color: surfaceRaised,
                    borderColor: statusWarn.withValues(alpha: 0.6),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t.importDiagWarningsHeader(report.warningDescriptions.length),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: statusWarn,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        for (final desc in report.warningDescriptions)
                          Text(
                            '• $desc',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: textPrimary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              if (widget.onApplyVerifiedReport == null) ...[
                const SizedBox(height: 8),
                Directionality(
                  key: CaptionSidecarImportDiagnosticsStrip.technicalLtrKey,
                  textDirection: TextDirection.ltr,
                  child: Text(
                    _t.importDiagReadOnlyNotice,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
