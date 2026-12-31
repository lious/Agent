/// Pure-Flutter inline bilingual subtitle sidecar preflight, dual-script ASS
/// font coverage, safe-area layout, and roundtrip fidelity audit strip.
///
/// Directly wires [doc.auditBilingualCaptionSidecar] and
/// [doc.BilingualCaptionSidecarAuditReport] without modal dialogs, without
/// native bindings, without burning bilingual subtitles into MP4 or preview
/// frames, and without claiming arbitrary ASS lossless roundtrip.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_import_roundtrip_asr_strips_i18n.dart';

enum _BilingualIssueFilter { all, blocking, warnings }

class CaptionBilingualSidecarAuditStrip extends StatefulWidget {
  const CaptionBilingualSidecarAuditStrip({
    super.key,
    required this.track,
    this.initialFormat = doc.CaptionFormat.srt,
    this.initialStack = doc.BilingualStack.secondaryBelow,
    this.fontPolicy,
    this.layoutRequest,
    this.onReportUpdated,
    this.onSummaryCopied,
  });

  static const Key stripKey = Key('bilingual_caption_audit_strip');
  static const Key statusBadgeKey = Key('bilingual_caption_status_badge');
  static const Key copiedBadgeKey = Key('bilingual_caption_copied_badge');
  static const Key rerunAuditButtonKey =
      Key('bilingual_caption_rerun_audit_btn');
  static const Key copySummaryButtonKey =
      Key('bilingual_caption_copy_summary_btn');
  static const Key filterAllKey = Key('bilingual_caption_filter_all');
  static const Key filterBlockingKey = Key('bilingual_caption_filter_blocking');
  static const Key filterWarningsKey = Key('bilingual_caption_filter_warnings');
  static const Key filterEmptyKey = Key('bilingual_caption_filter_empty');
  static const Key separateFeaturesNoteKey =
      Key('bilingual_caption_separate_features_note');
  static const Key technicalLtrKey = Key('c47-bilingual-technical-ltr');

  static Key formatToggleKey(doc.CaptionFormat format) {
    switch (format) {
      case doc.CaptionFormat.srt:
        return const Key('bilingual_caption_format_srt');
      case doc.CaptionFormat.vtt:
        return const Key('bilingual_caption_format_vtt');
      case doc.CaptionFormat.ass:
        return const Key('bilingual_caption_format_ass');
    }
  }

  static Key stackToggleKey(doc.BilingualStack stack) {
    switch (stack) {
      case doc.BilingualStack.secondaryBelow:
        return const Key('bilingual_caption_stack_secondary_below');
      case doc.BilingualStack.primaryBelow:
        return const Key('bilingual_caption_stack_primary_below');
    }
  }

  /// Current scope: captionBurnInEnabled and sourceCaptionCropClosed only mean
  /// that this sidecar strip neither burns in captions nor crops source captions;
  /// other entry points are described in [honestyScopeNotes].
  static const List<String> permanentHonestyLocks = <String>[
    'captionBurnInEnabled=false',
    'arbitraryAssLosslessRoundtrip=false',
    'asrCanOverwriteManualEdits=false',
    'sourceCaptionCropClosed=true',
    'previewExportConsistent=false',
    'sixPlatformVerified=false',
    'verifiedOnLinuxCpuOnly=true',
  ];

  /// Scope clarification appended to copied summaries. Legacy lock values are unchanged.
  static const List<String> honestyScopeNotes = <String>[
    'captionBurnInEnabled.scope=thisSidecarStrip',
    'sourceCaptionCropClosed.scope=thisSidecarStrip',
    'separateSourceCaptionCrop=professionalSmartCaptionsExplicitConfirmation;nonExplicitSourceCaptionPaths=ANCHOR_OUT_OF_RANGE',
    'separateCaptionBurnIn=exportOptInDefaultOffDesktopWhenWiredWebUnsupported;webCaptionBurnIn=CAPTION_BURN_WEB_EXPORT_UNSUPPORTED',
  ];

  static const String separateFeaturesNotice =
      '本条带不执行字幕烧录或源字幕区间裁切。'
      '专业工作台「动态字幕」可对源锚定字幕经确认后裁切；'
      '非显式路径仍拒绝源锚定字幕的区间编辑（ANCHOR_OUT_OF_RANGE）。'
      '导出栏可单独开启字幕烧录（默认关闭，仅桌面端已接通时可选，'
      'Web 导出不支持并拒绝：CAPTION_BURN_WEB_EXPORT_UNSUPPORTED）。';

  static String buildDeterministicBilingualAuditSummaryText(
    doc.BilingualCaptionSidecarAuditReport report,
  ) {
    String joinList(List<String> items) =>
        items.isEmpty ? 'none' : items.join(',');

    final lines = <String>[
      'schema=studio.bilingualCaptionSidecarAuditSummary.v1',
      'format=${report.format.name}',
      'stack=${report.stack.name}',
      'ready=${report.ready}',
      'lossless=${report.lossless}',
      'roundtrippedCues=${report.roundtrippedCueCount}/${report.cueCount}',
      'primaryScripts=${joinList(report.primaryScripts)}',
      'secondaryScripts=${joinList(report.secondaryScripts)}',
      'combinedScripts=${joinList(report.combinedScripts)}',
      'missingScripts=${joinList(report.missingScripts)}',
      'resolvedAssFontFamily=${report.resolvedAssFontFamily ?? 'none'}',
      'fallbackFontUsed=${report.fallbackFontUsed}',
      'hasRtl=${report.hasRtl}',
      'hasEmoji=${report.hasEmoji}',
      'layoutChecked=${report.layoutChecked}',
      'layoutCompressed=${report.layoutCompressed}',
      'layoutClamped=${report.layoutClamped}',
      'exactTextMatch=${report.exactTextMatch}',
      'exactTimingMatch=${report.exactTimingMatch}',
      'maxStartDriftMs=${report.maxStartDriftMs.toStringAsFixed(2)}',
      'maxEndDriftMs=${report.maxEndDriftMs.toStringAsFixed(2)}',
      'quantizedCueIds=${joinList(report.quantizedCueIds)}',
      'blockingIssueCount=${report.blockingIssues.length}',
      'warningCount=${report.warningDescriptions.length}',
      for (final issue in report.blockingIssues)
        'blocking=${issue.code}:${issue.description}',
      for (final warning in report.warningDescriptions) 'warning=$warning',
      ...permanentHonestyLocks,
      ...honestyScopeNotes,
    ];
    return lines.join('\n');
  }

  final doc.BilingualSubtitleTrack track;
  final doc.CaptionFormat initialFormat;
  final doc.BilingualStack initialStack;
  final doc.AssFontLayoutPolicy? fontPolicy;
  final doc.BilingualLayoutRequest? layoutRequest;
  final ValueChanged<doc.BilingualCaptionSidecarAuditReport>? onReportUpdated;
  final ValueChanged<String>? onSummaryCopied;

  @override
  State<CaptionBilingualSidecarAuditStrip> createState() =>
      _CaptionBilingualSidecarAuditStripState();
}

class _CaptionBilingualSidecarAuditStripState
    extends State<CaptionBilingualSidecarAuditStrip> {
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
  late doc.BilingualStack _stack;
  late doc.BilingualCaptionSidecarAuditReport _report;
  _BilingualIssueFilter _issueFilter = _BilingualIssueFilter.all;
  bool _copiedSummary = false;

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
      _copiedSummary = false;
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
      _copiedSummary = false;
    });
    widget.onReportUpdated?.call(_report);
  }

  void _selectStack(doc.BilingualStack next) {
    setState(() {
      _stack = next;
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

  void _selectIssueFilter(_BilingualIssueFilter next) {
    setState(() {
      _issueFilter = next;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary() async {
    final summary = CaptionBilingualSidecarAuditStrip
        .buildDeterministicBilingualAuditSummaryText(_report);
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
    widget.onSummaryCopied?.call(summary);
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

  String _stackLabel(doc.BilingualStack stack) {
    switch (stack) {
      case doc.BilingualStack.secondaryBelow:
        return _t.bilingualStackSecondaryBelow;
      case doc.BilingualStack.primaryBelow:
        return _t.bilingualStackPrimaryBelow;
    }
  }

  String _statusHeadline(doc.BilingualCaptionSidecarAuditReport report) {
    if (!report.ready) {
      return _t.roundtripStatusBlocked;
    }
    if (report.lossless) {
      return _t.bilingualStatusExact;
    }
    return _t.bilingualStatusLossy;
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
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(
              EditingBayTokens.minTouch,
              EditingBayTokens.minTouch,
            ),
            backgroundColor: selected ? _accentPrimary : _bgCard,
            foregroundColor: selected ? _onAccent : _textPrimary,
            side: BorderSide(
              color: selected ? _accentPrimary : _borderColor,
              width: selected ? 1.5 : 1,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
          child: Text(label),
        ),
      ),
    ),
    );
  }

  Widget _buildBadge(String text, Color color, {Key? key}) {
    return Container(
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
  }

  Widget _buildMetricTile(String label, String value, {Color? valueColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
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

  String _joinScripts(List<String> scripts) =>
      scripts.isEmpty ? _t.noneWord : scripts.join(', ');

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final accent = _statusAccent(report);
    final blockingCount = report.blockingIssues.length;
    final warningCount = report.warningDescriptions.length;
    final totalIssueCount = blockingCount + warningCount;

    final showBlocking =
        (_issueFilter == _BilingualIssueFilter.all ||
            _issueFilter == _BilingualIssueFilter.blocking) &&
        blockingCount > 0;
    final showWarnings =
        (_issueFilter == _BilingualIssueFilter.all ||
            _issueFilter == _BilingualIssueFilter.warnings) &&
        warningCount > 0;
    final showEmptyFilterState = !showBlocking && !showWarnings;

    return Material(
      type: MaterialType.transparency,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      child: Container(
      key: CaptionBilingualSidecarAuditStrip.stripKey,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _t.bilingualTitle,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Semantics(
                liveRegion: true,
                child: _buildBadge(
                  _statusHeadline(report),
                  accent,
                  key: CaptionBilingualSidecarAuditStrip.statusBadgeKey,
                ),
              ),
              if (_copiedSummary)
                Semantics(
                  liveRegion: true,
                  child: _buildBadge(
                    _t.bilingualCopiedBadge,
                    _accentReady,
                    key: CaptionBilingualSidecarAuditStrip.copiedBadgeKey,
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
                _buildToggleButton(
                  key: CaptionBilingualSidecarAuditStrip.formatToggleKey(
                    format,
                  ),
                  label: _formatLabel(format),
                  selected: _format == format,
                  onPressed: () => _selectFormat(format),
                ),
              for (final stack in doc.BilingualStack.values)
                _buildToggleButton(
                  key: CaptionBilingualSidecarAuditStrip.stackToggleKey(stack),
                  label: _stackLabel(stack),
                  selected: _stack == stack,
                  onPressed: () => _selectStack(stack),
                ),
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
                  key: CaptionBilingualSidecarAuditStrip.rerunAuditButtonKey,
                  onPressed: _rerunAudit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    backgroundColor: _accentPrimary,
                    foregroundColor: _onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  child: Text(_t.bilingualRerunBtn),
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
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: OutlinedButton(
                  key: CaptionBilingualSidecarAuditStrip.copySummaryButtonKey,
                  onPressed: _copySummary,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    backgroundColor: _bgRaised,
                    foregroundColor: _textPrimary,
                    side: BorderSide(color: _borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  child: Text(_t.bilingualCopyBtn),
                ),
              ),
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
              if (report.hasRtl) _buildBadge(_t.bilingualBadgeRtl, _accentPrimary),
              if (report.hasEmoji) _buildBadge(_t.bilingualBadgeEmoji, _accentPrimary),
              if (report.fallbackFontUsed)
                _buildBadge(_t.bilingualBadgeFallback, _accentWarn),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildMetricTile(
                _t.bilingualMetricRoundtripCount,
                '${report.roundtrippedCueCount} / ${report.cueCount}',
              ),
              _buildMetricTile(_t.bilingualMetricPrimaryScripts, _joinScripts(report.primaryScripts)),
              _buildMetricTile(_t.bilingualMetricSecondaryScripts, _joinScripts(report.secondaryScripts)),
              _buildMetricTile(_t.bilingualMetricCombinedScripts, _joinScripts(report.combinedScripts)),
              _buildMetricTile(
                _t.bilingualMetricMissingScripts,
                _joinScripts(report.missingScripts),
                valueColor: report.missingScripts.isNotEmpty
                    ? _accentBlocked
                    : _accentReady,
              ),
              _buildMetricTile(
                _t.bilingualMetricAssFont,
                report.resolvedAssFontFamily ?? _t.bilingualMetricAssFontNa,
              ),
              _buildMetricTile(
                _t.bilingualMetricSafeArea,
                !report.layoutChecked
                    ? _t.bilingualSafeAreaUnchecked
                    : _t.bilingualSafeAreaValue(report.layoutCompressed, report.layoutClamped),
                valueColor: (report.layoutCompressed || report.layoutClamped)
                    ? _accentWarn
                    : _accentReady,
              ),
              _buildMetricTile(
                _t.bilingualMetricMatch,
                _t.bilingualMatchValue(report.exactTextMatch, report.exactTimingMatch),
              ),
              _buildMetricTile(
                _t.bilingualMetricMaxDrift,
                _t.bilingualDriftValue(report.maxStartDriftMs.toStringAsFixed(2), report.maxEndDriftMs.toStringAsFixed(2)),
              ),
              _buildMetricTile(
                _t.bilingualMetricQuantized,
                report.quantizedCueIds.isEmpty
                    ? _t.noneWord
                    : report.quantizedCueIds.join(', '),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildToggleButton(
                key: CaptionBilingualSidecarAuditStrip.filterAllKey,
                label: _t.filterAllIssues(totalIssueCount),
                selected: _issueFilter == _BilingualIssueFilter.all,
                onPressed: () => _selectIssueFilter(_BilingualIssueFilter.all),
              ),
              _buildToggleButton(
                key: CaptionBilingualSidecarAuditStrip.filterBlockingKey,
                label: _t.filterBlockingOnly(blockingCount),
                selected: _issueFilter == _BilingualIssueFilter.blocking,
                onPressed: () =>
                    _selectIssueFilter(_BilingualIssueFilter.blocking),
              ),
              _buildToggleButton(
                key: CaptionBilingualSidecarAuditStrip.filterWarningsKey,
                label: _t.filterWarningsOnly(warningCount),
                selected: _issueFilter == _BilingualIssueFilter.warnings,
                onPressed: () =>
                    _selectIssueFilter(_BilingualIssueFilter.warnings),
              ),
            ],
          ),
          if (showEmptyFilterState) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Container(
                key: CaptionBilingualSidecarAuditStrip.filterEmptyKey,
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _bgRaised,
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(color: _borderColor),
                ),
                child: Text(
                  _issueFilter == _BilingualIssueFilter.blocking
                      ? _t.bilingualEmptyBlocking
                      : _issueFilter == _BilingualIssueFilter.warnings
                          ? _t.bilingualEmptyWarnings
                          : _t.bilingualEmptyAll,
                  style: TextStyle(color: _textMuted, fontSize: 12),
                ),
              ),
            ),
          ],
          if (showBlocking) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _accentBlocked.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: _accentBlocked.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t.bilingualBlockingTitle,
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
          if (showWarnings) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t.bilingualWarningsTitle(report.exportWarnings.length, report.importWarnings.length),
                    style: TextStyle(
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
                        style: TextStyle(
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
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Directionality(
                  key: CaptionBilingualSidecarAuditStrip.technicalLtrKey,
                  textDirection: TextDirection.ltr,
                  child: Text(
                    _t.bilingualHonestyNotice,
                    style: TextStyle(color: _textMuted, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 4),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _t.separateFeaturesNotice,
                    key: CaptionBilingualSidecarAuditStrip
                        .separateFeaturesNoteKey,
                    style: TextStyle(color: _textMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}
