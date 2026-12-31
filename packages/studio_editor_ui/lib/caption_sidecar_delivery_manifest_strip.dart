import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_document/caption_bilingual_sidecar_audit.dart';
import 'package:studio_document/caption_export_readiness_gate.dart';
import 'package:studio_document/caption_sidecar_delivery_manifest.dart';
import 'package:studio_editor_ui/caption_delivery_export_strips_i18n.dart';

enum _DeliveryEntryFilter { all, deliverable, warning, blocked }

/// Strictly read-only inline high-contrast dark workbench strip for Caption
/// Batch 15 sidecar delivery manifest
/// (`studio.captionSidecarDeliveryManifest.v1`).
///
/// Pure Flutter/Dart, Web-safe: zero platform I/O, zero FFI, zero modal
/// popups, zero write controls, zero `CaptionStore` writes, and zero burn-in.
class CaptionSidecarDeliveryManifestStrip extends StatefulWidget {
  const CaptionSidecarDeliveryManifestStrip({
    super.key,
    required this.deliveryLabel,
    required this.readinessGate,
    this.bilingualAudits = const [],
    this.asrMergePlan,
    this.onSummaryCopied,
  });

  static const Key statusBadgeKey = Key('caption_delivery_status_badge');
  static const Key copiedBadgeKey = Key('caption_delivery_copied_badge');
  static const Key copySummaryButtonKey = Key(
    'caption_delivery_copy_summary_btn',
  );
  static const Key filterAllKey = Key('caption_delivery_filter_all');
  static const Key filterDeliverableKey = Key(
    'caption_delivery_filter_deliverable',
  );
  static const Key filterWarningKey = Key('caption_delivery_filter_warning');
  static const Key filterBlockedKey = Key('caption_delivery_filter_blocked');
  static const Key filterEmptyKey = Key('caption_delivery_filter_empty');
  static const Key failClosedErrorKey = Key(
    'caption_delivery_fail_closed_error',
  );
  static const Key technicalLtrKey = Key('c46-manifest-technical-ltr');

  static Key entryCardKey(CaptionFormat format) =>
      Key('caption_delivery_entry_${format.name}');

  /// Permanent anti-greenwashing honesty locks embedded in deterministic
  /// delivery manifest summaries.
  static const List<String> permanentHonestyLocks = <String>[
    'burnedIntoMp4OrPreview=false',
    'claimsArbitraryAssLosslessRoundtrip=false',
    'asrNeverOverwritesManual=true',
    'hasAnyRealDeviceVerification=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
  ];

  /// Pure, deterministic, zero-timestamp plain-text summary of [manifest]
  /// suitable for clipboard export and offline audit logs.
  static String buildDeterministicManifestSummaryText(
    CaptionSidecarDeliveryManifest manifest,
  ) {
    final lines = <String>[
      'schema=${manifest.schema}',
      'deliveryLabel=${manifest.deliveryLabel}',
      'allRequestedDeliverable=${manifest.allRequestedDeliverable}',
      'deliverableFormats=${manifest.deliverableFormats.isEmpty ? "none" : manifest.deliverableFormats.map((f) => f.name).join(",")}',
      'blockedFormats=${manifest.blockedFormats.isEmpty ? "none" : manifest.blockedFormats.map((f) => f.name).join(",")}',
      'sourceReadinessSha256=${manifest.sourceReadinessSha256}',
      'manifestSha256=${manifest.manifestSha256 ?? "null"}',
    ];
    for (final entry in manifest.entries) {
      final warnings = entry.warningCodes.isEmpty
          ? 'none'
          : entry.warningCodes.join('|');
      final blocking = entry.blockingIssues.isEmpty
          ? 'none'
          : entry.blockingIssues.join('|');
      lines.add(
        'entry.${entry.format.name}='
        'verdict:${entry.verdict.name},'
        'deliverable:${entry.deliverable},'
        'bilingualAudited:${entry.bilingualAudited},'
        'hasRtl:${entry.hasRtl},'
        'hasEmoji:${entry.hasEmoji},'
        'fallbackFontUsed:${entry.fallbackFontUsed},'
        'asrProtectionApplied:${entry.asrProtectionApplied},'
        'protectedManualFieldCount:${entry.protectedManualFieldCount},'
        'warnings:$warnings,'
        'blocking:$blocking',
      );
    }
    lines.addAll(permanentHonestyLocks);
    return lines.join('\n');
  }

  final String deliveryLabel;
  final CaptionExportReadinessGateReport readinessGate;
  final List<BilingualCaptionSidecarAuditReport> bilingualAudits;
  final CaptionAsrFieldMergePlan? asrMergePlan;
  final ValueChanged<String>? onSummaryCopied;

  @override
  State<CaptionSidecarDeliveryManifestStrip> createState() =>
      _CaptionSidecarDeliveryManifestStripState();
}

class _CaptionSidecarDeliveryManifestStripState
    extends State<CaptionSidecarDeliveryManifestStrip> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CaptionDeliveryExportStripsStrings get _t =>
      CaptionDeliveryExportStripsStrings.of(context);

  Color get _surfaceColor => Color(_palette.canvas);
  Color get _cardColor => Color(_palette.surface);
  Color get _raisedColor => Color(_palette.surfaceRaised);
  Color get _borderColor => Color(_palette.hairline);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textSecondary => Color(_palette.textSecondary);
  Color get _accentColor => Color(_palette.accent);
  Color get _onAccentColor => Color(_palette.onAccent);
  Color get _accentReady => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlock => Color(_palette.statusError);

  _DeliveryEntryFilter _filter = _DeliveryEntryFilter.all;
  bool _copiedSummary = false;

  @override
  void didUpdateWidget(
    covariant CaptionSidecarDeliveryManifestStrip oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deliveryLabel != widget.deliveryLabel ||
        oldWidget.readinessGate != widget.readinessGate ||
        oldWidget.bilingualAudits != widget.bilingualAudits ||
        oldWidget.asrMergePlan != widget.asrMergePlan) {
      _copiedSummary = false;
    }
  }

  (CaptionSidecarDeliveryManifest?, String?) _computeManifest() {
    try {
      final manifest = buildCaptionSidecarDeliveryManifest(
        deliveryLabel: widget.deliveryLabel,
        readinessGate: widget.readinessGate,
        bilingualAudits: widget.bilingualAudits,
        asrMergePlan: widget.asrMergePlan,
      );
      return (manifest, null);
    } on ArgumentError catch (err) {
      return (null, err.toString());
    }
  }

  String _formatLabel(CaptionFormat format) {
    switch (format) {
      case CaptionFormat.srt:
        return 'SRT';
      case CaptionFormat.vtt:
        return 'WebVTT';
      case CaptionFormat.ass:
        return 'ASS';
    }
  }

  (String, Color) _verdictStyle(CaptionSidecarDeliveryVerdict verdict) {
    switch (verdict) {
      case CaptionSidecarDeliveryVerdict.ready:
        return (_t.verdictDeliverable, _accentReady);
      case CaptionSidecarDeliveryVerdict.readyWithWarnings:
        return (_t.verdictDeliverableWithWarnings, _accentWarn);
      case CaptionSidecarDeliveryVerdict.blocked:
        return (_t.verdictBlocked, _accentBlock);
    }
  }

  (String, Color) _headerStatusStyle(
    CaptionSidecarDeliveryManifest? manifest,
    String? error,
  ) {
    if (error != null || manifest == null) {
      return (_t.manifestStatusValidationBlocked, _accentBlock);
    }
    if (!manifest.allRequestedDeliverable) {
      return (_t.manifestStatusSomeBlocked, _accentBlock);
    }
    final hasWarnings = manifest.entries.any(
      (entry) =>
          entry.verdict == CaptionSidecarDeliveryVerdict.readyWithWarnings,
    );
    if (hasWarnings) {
      return (_t.verdictDeliverableWithWarnings, _accentWarn);
    }
    return (_t.manifestStatusAllReady, _accentReady);
  }

  bool _matchesFilter(CaptionSidecarDeliveryEntry entry) {
    switch (_filter) {
      case _DeliveryEntryFilter.all:
        return true;
      case _DeliveryEntryFilter.deliverable:
        return entry.deliverable;
      case _DeliveryEntryFilter.warning:
        return entry.verdict == CaptionSidecarDeliveryVerdict.readyWithWarnings;
      case _DeliveryEntryFilter.blocked:
        return entry.verdict == CaptionSidecarDeliveryVerdict.blocked;
    }
  }

  void _selectFilter(_DeliveryEntryFilter value) {
    setState(() {
      _filter = value;
      _copiedSummary = false;
    });
  }

  void _copySummary(CaptionSidecarDeliveryManifest manifest) {
    final text = CaptionSidecarDeliveryManifestStrip
        .buildDeterministicManifestSummaryText(manifest);
    Clipboard.setData(ClipboardData(text: text));
    widget.onSummaryCopied?.call(text);
    setState(() {
      _copiedSummary = true;
    });
  }

  Widget _buildHonestyBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: _textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildStatusPill({
    required Key key,
    required String text,
    required Color color,
    bool liveRegion = false,
  }) {
    final pill = Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    if (!liveRegion) return pill;
    return Semantics(liveRegion: true, child: pill);
  }

  Widget _buildCopyButton(CaptionSidecarDeliveryManifest manifest) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        label: _t.manifestCopySummary,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Material(
            color: _raisedColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(color: _accentColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: CaptionSidecarDeliveryManifestStrip.copySummaryButtonKey,
              onTap: () => _copySummary(manifest),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    _t.manifestCopySummary,
                    style: TextStyle(
                      color: _textPrimary,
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
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _DeliveryEntryFilter value,
  }) {
    final selected = _filter == value;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        label: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Material(
            color: selected ? _accentColor : _cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(
                color: selected ? _accentColor : _borderColor,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: key,
              onTap: () => _selectFilter(value),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: selected ? _onAccentColor : _textSecondary,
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
    );
  }

  Widget _buildEntryCard(CaptionSidecarDeliveryEntry entry) {
    final (verdictText, verdictColor) = _verdictStyle(entry.verdict);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        key: CaptionSidecarDeliveryManifestStrip.entryCardKey(entry.format),
        color: _cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: _borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _formatLabel(entry.format),
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: verdictColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: verdictColor),
                      ),
                      child: Text(
                        verdictText,
                        style: TextStyle(
                          color: verdictColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    Text(
                      _t.manifestBilingualChip(entry.bilingualAudited),
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    if (entry.hasRtl)
                      Text(
                        _t.manifestRtlYes,
                        style: TextStyle(color: _textSecondary, fontSize: 12),
                      ),
                    if (entry.hasEmoji)
                      Text(
                        _t.manifestEmojiYes,
                        style: TextStyle(color: _textSecondary, fontSize: 12),
                      ),
                    if (entry.fallbackFontUsed)
                      Text(
                        _t.manifestFallbackUsed,
                        style: TextStyle(color: _accentWarn, fontSize: 12),
                      ),
                    Text(
                      _t.manifestAsrProtection(entry.asrProtectionApplied),
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      _t.manifestAsrFieldCount(entry.protectedManualFieldCount),
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                if (entry.warningCodes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _t.manifestWarningsLine(entry.warningCodes.length, entry.warningCodes.join(', ')),
                    style: TextStyle(color: _accentWarn, fontSize: 12),
                  ),
                ],
                if (entry.blockingIssues.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    _t.manifestBlockingLine(entry.blockingIssues.length, entry.blockingIssues.join(' | ')),
                    style: TextStyle(color: _accentBlock, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (manifest, error) = _computeManifest();
    final (statusText, statusColor) = _headerStatusStyle(manifest, error);
    final filtered = manifest == null
        ? const <CaptionSidecarDeliveryEntry>[]
        : manifest.entries.where(_matchesFilter).toList(growable: false);
    final deliverableCount = manifest == null
        ? 0
        : manifest.entries.where((e) => e.deliverable).length;
    final warningCount = manifest == null
        ? 0
        : manifest.entries
            .where(
              (e) =>
                  e.verdict == CaptionSidecarDeliveryVerdict.readyWithWarnings,
            )
            .length;
    final blockedCount = manifest == null
        ? 0
        : manifest.entries
            .where((e) => e.verdict == CaptionSidecarDeliveryVerdict.blocked)
            .length;

    return Material(
      color: _surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _t.manifestTitle(manifest?.deliveryLabel ?? widget.deliveryLabel),
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                _buildStatusPill(
                  key: CaptionSidecarDeliveryManifestStrip.statusBadgeKey,
                  text: statusText,
                  color: statusColor,
                  liveRegion: true,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildHonestyBadge(_t.honestyNoBurnInShort),
                _buildHonestyBadge(_t.honestyNoAssLosslessShort),
                _buildHonestyBadge(_t.honestyAsrManualShort),
                _buildHonestyBadge(_t.honestyLinuxOnlyShort),
              ],
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Material(
                  key: CaptionSidecarDeliveryManifestStrip.failClosedErrorKey,
                  color: _accentBlock.withValues(alpha: 0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    side: BorderSide(color: _accentBlock),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        _t.manifestFailClosed(error),
                        style: TextStyle(
                          color: _accentBlock,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ] else if (manifest != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildCopyButton(manifest),
                  if (_copiedSummary)
                    _buildStatusPill(
                      key: CaptionSidecarDeliveryManifestStrip.copiedBadgeKey,
                      text: _t.manifestCopiedSummary,
                      color: _accentReady,
                      liveRegion: true,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Material(
                color: _cardColor,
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
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t.manifestCountsLine(manifest.deliverableFormats.length, manifest.blockedFormats.length),
                          style: TextStyle(
                            color: _textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'sourceReadinessSha256: ${manifest.sourceReadinessSha256}',
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 11,
                            fontFamily: 'monospace',
                          ),
                        ),
                        const SizedBox(height: 2),
                        Directionality(
                        key: CaptionSidecarDeliveryManifestStrip.technicalLtrKey,
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _t.manifestShaLine(manifest.manifestSha256),
                          style: TextStyle(
                            color: manifest.manifestSha256 == null
                                ? _accentBlock
                                : _textSecondary,
                            fontSize: 11,
                            fontFamily: 'monospace',
                          ),
                        ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildFilterChip(
                    key: CaptionSidecarDeliveryManifestStrip.filterAllKey,
                    label: _t.pkgFilterAll(manifest.entries.length),
                    value: _DeliveryEntryFilter.all,
                  ),
                  _buildFilterChip(
                    key: CaptionSidecarDeliveryManifestStrip
                        .filterDeliverableKey,
                    label: _t.manifestFilterDeliverable(deliverableCount),
                    value: _DeliveryEntryFilter.deliverable,
                  ),
                  _buildFilterChip(
                    key: CaptionSidecarDeliveryManifestStrip.filterWarningKey,
                    label: _t.manifestFilterWarning(warningCount),
                    value: _DeliveryEntryFilter.warning,
                  ),
                  _buildFilterChip(
                    key: CaptionSidecarDeliveryManifestStrip.filterBlockedKey,
                    label: _t.manifestFilterBlocked(blockedCount),
                    value: _DeliveryEntryFilter.blocked,
                  ),
                ],
              ),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Material(
                      key: CaptionSidecarDeliveryManifestStrip.filterEmptyKey,
                      color: _raisedColor,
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
                          padding: const EdgeInsets.all(10),
                          child: Text(
                            _t.filterEmptyFormats,
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                for (final entry in filtered) _buildEntryCard(entry),
            ],
          ],
        ),
      ),
    );
  }
}
