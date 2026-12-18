import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_document/caption_bilingual_sidecar_audit.dart';
import 'package:studio_document/caption_export_readiness_gate.dart';
import 'package:studio_document/caption_sidecar_delivery_manifest.dart';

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
  });

  final String deliveryLabel;
  final CaptionExportReadinessGateReport readinessGate;
  final List<BilingualCaptionSidecarAuditReport> bilingualAudits;
  final CaptionAsrFieldMergePlan? asrMergePlan;

  @override
  State<CaptionSidecarDeliveryManifestStrip> createState() =>
      _CaptionSidecarDeliveryManifestStripState();
}

class _CaptionSidecarDeliveryManifestStripState
    extends State<CaptionSidecarDeliveryManifestStrip> {
  static const Color _surfaceColor = Color(EditingBayTokens.canvas);
  static const Color _cardColor = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);

  _DeliveryEntryFilter _filter = _DeliveryEntryFilter.all;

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
        return ('可交付', _accentReady);
      case CaptionSidecarDeliveryVerdict.readyWithWarnings:
        return ('含警告可交付', _accentWarn);
      case CaptionSidecarDeliveryVerdict.blocked:
        return ('已阻塞', _accentBlock);
    }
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
        style: const TextStyle(
          color: _textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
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
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: key,
        onTap: () => setState(() => _filter = value),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? const Color(EditingBayTokens.surfaceRaised) : _cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? const Color(EditingBayTokens.statusInfo) : _borderColor,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? _textPrimary : _textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntryCard(CaptionSidecarDeliveryEntry entry) {
    final (verdictText, verdictColor) = _verdictStyle(entry.verdict);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _formatLabel(entry.format),
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                '双语审计: ${entry.bilingualAudited ? "已审" : "未附加"}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              if (entry.hasRtl)
                const Text(
                  'RTL: 是',
                  style: TextStyle(color: _textSecondary, fontSize: 12),
                ),
              if (entry.hasEmoji)
                const Text(
                  'Emoji: 是',
                  style: TextStyle(color: _textSecondary, fontSize: 12),
                ),
              if (entry.fallbackFontUsed)
                const Text(
                  '回退字体: 已启用',
                  style: TextStyle(color: _accentWarn, fontSize: 12),
                ),
              Text(
                'ASR 保护: ${entry.asrProtectionApplied ? "已应用" : "未附加"}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
              Text(
                'ASR 保护字段: ${entry.protectedManualFieldCount}',
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
            ],
          ),
          if (entry.warningCodes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '警告码 (${entry.warningCodes.length}): ${entry.warningCodes.join(", ")}',
              style: const TextStyle(color: _accentWarn, fontSize: 12),
            ),
          ],
          if (entry.blockingIssues.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '阻塞项 (${entry.blockingIssues.length}): ${entry.blockingIssues.join(" | ")}',
              style: const TextStyle(color: _accentBlock, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (manifest, error) = _computeManifest();
    final filtered = manifest == null
        ? const <CaptionSidecarDeliveryEntry>[]
        : manifest.entries.where(_matchesFilter).toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '外挂字幕交付清单 (只读) · ${manifest?.deliveryLabel ?? widget.deliveryLabel}',
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (manifest != null)
                Text(
                  manifest.allRequestedDeliverable ? '全格式可交付' : '部分/全部阻塞',
                  style: TextStyle(
                    color: manifest.allRequestedDeliverable
                        ? _accentReady
                        : _accentBlock,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildHonestyBadge('绝不烧录字幕'),
              _buildHonestyBadge('不宣称任意 ASS 无损'),
              _buildHonestyBadge('ASR 绝不覆盖手改'),
              _buildHonestyBadge('仅云端 Linux 验证'),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(
              '校验失败 (fail-closed): $error',
              style: const TextStyle(color: _accentBlock, fontSize: 12),
            ),
          ] else if (manifest != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '可交付 ${manifest.deliverableFormats.length} · 已阻塞 ${manifest.blockedFormats.length}',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'sourceReadinessSha256: ${manifest.sourceReadinessSha256}',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'manifestSha256: ${manifest.manifestSha256 ?? "未签发 (null)"}',
                    style: TextStyle(
                      color: manifest.manifestSha256 == null
                          ? _accentBlock
                          : _textSecondary,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildFilterChip(
                  key: const Key('caption_delivery_filter_all'),
                  label: '全部',
                  value: _DeliveryEntryFilter.all,
                ),
                _buildFilterChip(
                  key: const Key('caption_delivery_filter_deliverable'),
                  label: '可交付',
                  value: _DeliveryEntryFilter.deliverable,
                ),
                _buildFilterChip(
                  key: const Key('caption_delivery_filter_warning'),
                  label: '含警告',
                  value: _DeliveryEntryFilter.warning,
                ),
                _buildFilterChip(
                  key: const Key('caption_delivery_filter_blocked'),
                  label: '已阻塞',
                  value: _DeliveryEntryFilter.blocked,
                ),
              ],
            ),
            if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  '当前筛选条件下无匹配格式',
                  style: TextStyle(color: _textSecondary, fontSize: 13),
                ),
              )
            else
              for (final entry in filtered) _buildEntryCard(entry),
          ],
        ],
      ),
    );
  }
}
