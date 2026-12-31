import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_sidecar_bundle.dart';
import 'package:studio_document/caption_sidecar_delivery_manifest.dart';
import 'package:studio_document/caption_sidecar_delivery_package.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

enum _PackageViewFilter { all, included, excluded }

/// Strictly read-only inline high-contrast dark workbench strip for Caption
/// Batch 16 sidecar delivery package & integrity verifier
/// (`studio.captionSidecarDeliveryPackage.v1` /
/// `studio.captionSidecarPackageVerification.v1`).
///
/// Pure Flutter/Dart, Web-safe: zero platform I/O, zero FFI, zero modal
/// popups, zero write/export controls, zero `CaptionStore` writes, and zero
/// MP4 or preview caption burn-in.
class CaptionSidecarDeliveryPackageStrip extends StatefulWidget {
  const CaptionSidecarDeliveryPackageStrip({
    super.key,
    required String this.baseFileName,
    required CaptionSidecarDeliveryManifest this.manifest,
    required CaptionSidecarBundleResult this.bundle,
    this.onSummaryCopied,
  }) : preassembledPackage = null;

  const CaptionSidecarDeliveryPackageStrip.verifyOnly({
    super.key,
    required CaptionSidecarDeliveryPackage package,
    this.onSummaryCopied,
  }) : baseFileName = null,
       manifest = null,
       bundle = null,
       preassembledPackage = package;

  static const Key stripKey = Key('caption_sidecar_delivery_package_strip');
  static const Key honestyBannerKey = Key('caption_package_honesty_banner');
  static const Key errorCardKey = Key('caption_package_error_card');
  static const Key verificationBadgeKey = Key(
    'caption_package_verification_badge',
  );
  static const Key copySummaryButtonKey = Key(
    'caption_package_copy_summary_btn',
  );
  static const Key copiedBadgeKey = Key('caption_package_copied_badge');
  static const Key integrityAlertCardKey = Key(
    'caption_package_integrity_alert_card',
  );
  static const Key filterAllKey = Key('caption_package_filter_all');
  static const Key filterIncludedKey = Key('caption_package_filter_included');
  static const Key filterExcludedKey = Key('caption_package_filter_excluded');
  static const Key filterEmptyKey = Key('caption_package_filter_empty');

  static Key includedCardKey(CaptionFormat format) =>
      Key('caption_package_included_${format.name}');

  static Key previewToggleKey(CaptionFormat format) =>
      Key('caption_package_preview_toggle_${format.name}');

  static Key previewContentKey(CaptionFormat format) =>
      Key('caption_package_preview_content_${format.name}');

  static Key excludedCardKey(CaptionFormat format) =>
      Key('caption_package_excluded_${format.name}');

  static const List<String> permanentHonestyLocks = <String>[
    'burnedIntoMp4OrPreview=false',
    'claimsArbitraryAssLosslessRoundtrip=false',
    'asrNeverOverwritesManual=true',
    'hasAnyRealDeviceVerification=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
  ];

  /// Pure static, zero-timestamp deterministic summary of a delivery package
  /// and its SHA-256 verification result.
  static String buildDeterministicPackageSummaryText(
    CaptionSidecarDeliveryPackage package,
    CaptionSidecarPackageVerificationResult verification,
  ) {
    final totalBytes = package.includedFiles.fold<int>(
      0,
      (sum, f) => sum + f.byteLength,
    );
    final lines = <String>[
      'schema=studio.captionSidecarDeliveryPackage.v1',
      'verificationSchema=studio.captionSidecarPackageVerification.v1',
      'deliveryLabel=${package.deliveryLabel}',
      'baseFileName=${package.baseFileName}',
      'integrityValid=${verification.valid}',
      'mismatchCount=${verification.mismatchReasons.length}',
      if (!verification.valid) ...<String>[
        'expectedPackageSha256=${verification.expectedPackageSha256}',
        'actualPackageSha256=${verification.actualPackageSha256}',
        for (final reason in verification.mismatchReasons) 'mismatch=$reason',
      ],
      'includedCount=${package.includedFiles.length}',
      'excludedCount=${package.excludedFormats.length}',
      'totalUtf8Bytes=$totalBytes',
      'packageSha256=${package.packageSha256}',
      'manifestSha256=${package.manifestSha256}',
      'sourceReadinessSha256=${package.sourceReadinessSha256}',
      for (final file in package.includedFiles)
        'included.${file.format.name}=fileName:${file.fileName}|verdict:${file.verdict.name}|bytes:${file.byteLength}|sha256:${file.contentSha256}|warnings:${file.warningCodes.join(",")}',
      for (final excluded in package.excludedFormats)
        'excluded.${excluded.format.name}=blocking:${excluded.blockingIssues.join(",")}',
      ...permanentHonestyLocks,
    ];
    return lines.join('\n');
  }

  final String? baseFileName;
  final CaptionSidecarDeliveryManifest? manifest;
  final CaptionSidecarBundleResult? bundle;
  final CaptionSidecarDeliveryPackage? preassembledPackage;
  final ValueChanged<String>? onSummaryCopied;

  @override
  State<CaptionSidecarDeliveryPackageStrip> createState() =>
      _CaptionSidecarDeliveryPackageStripState();
}

class _CaptionSidecarDeliveryPackageStripState
    extends State<CaptionSidecarDeliveryPackageStrip> {
  static const Color _surfaceColor = Color(EditingBayTokens.canvas);
  static const Color _cardColor = Color(EditingBayTokens.surface);
  static const Color _borderColor = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _accentColor = Color(EditingBayTokens.accent);
  static const Color _onAccentColor = Color(EditingBayTokens.onAccent);
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);

  _PackageViewFilter _filter = _PackageViewFilter.all;
  final Set<CaptionFormat> _expandedPreviews = <CaptionFormat>{};
  bool _copiedSummary = false;

  @override
  void didUpdateWidget(covariant CaptionSidecarDeliveryPackageStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.baseFileName != widget.baseFileName ||
        oldWidget.manifest != widget.manifest ||
        oldWidget.bundle != widget.bundle ||
        oldWidget.preassembledPackage != widget.preassembledPackage) {
      _copiedSummary = false;
    }
  }

  (CaptionSidecarDeliveryPackage?, CaptionSidecarPackageVerificationResult?, String?)
  _resolvePackage() {
    final preassembled = widget.preassembledPackage;
    if (preassembled != null) {
      final verification = verifyCaptionSidecarDeliveryPackage(preassembled);
      return (preassembled, verification, null);
    }
    try {
      final pkg = assembleCaptionSidecarDeliveryPackage(
        baseFileName: widget.baseFileName!,
        manifest: widget.manifest!,
        bundle: widget.bundle!,
      );
      final verification = verifyCaptionSidecarDeliveryPackage(pkg);
      return (pkg, verification, null);
    } on ArgumentError catch (err) {
      return (null, null, err.toString());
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

  Widget _buildFourHonestyBadges() {
    return Semantics(
      liveRegion: true,
      child: KeyedSubtree(
        key: CaptionSidecarDeliveryPackageStrip.honestyBannerKey,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildHonestyBadge('永不烧录字幕进 MP4 或预览'),
            _buildHonestyBadge('不宣称任意 ASS 无损往返'),
            _buildHonestyBadge('ASR 永不覆盖人工字幕修改'),
            _buildHonestyBadge('仅云端 Linux 验证，不宣称六端真机验收'),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, {Color? valueColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _PackageViewFilter value,
  }) {
    final selected = _filter == value;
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
          child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            setState(() {
              _filter = value;
              _copiedSummary = false;
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? _accentColor : _cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? _accentColor : _borderColor,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? _onAccentColor : _textSecondary,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildIncludedFileCard(CaptionSidecarPackagedFile file) {
    final (verdictText, verdictColor) = _verdictStyle(file.verdict);
    final expanded = _expandedPreviews.contains(file.format);

    return Container(
      key: CaptionSidecarDeliveryPackageStrip.includedCardKey(file.format),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${file.fileName}（${_formatLabel(file.format)}）',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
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
          const SizedBox(height: 6),
          Text(
            'UTF-8 字节数：${file.byteLength} bytes',
            style: const TextStyle(color: _textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            'contentSha256: ${file.contentSha256}',
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 11,
              fontFamily: 'monospace',
            ),
          ),
          if (file.warningCodes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final code in file.warningCodes)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _accentWarn.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: _accentWarn),
                    ),
                    child: Text(
                      code,
                      style: const TextStyle(
                        color: _accentWarn,
                        fontSize: 11,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          MergeSemantics(
            child: Semantics(
              button: true,
              enabled: true,
              selected: expanded,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: InkWell(
                  key: CaptionSidecarDeliveryPackageStrip.previewToggleKey(
                    file.format,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    setState(() {
                      if (expanded) {
                        _expandedPreviews.remove(file.format);
                      } else {
                        _expandedPreviews.add(file.format);
                      }
                      _copiedSummary = false;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _surfaceColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Text(
                      expanded ? '收起只读预览' : '展开只读预览',
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 8),
            Container(
              key: CaptionSidecarDeliveryPackageStrip.previewContentKey(file.format),
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _surfaceColor,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: _borderColor),
              ),
              child: SelectableText(
                file.content,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 12,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExcludedFormatCard(CaptionSidecarExcludedFormat excluded) {
    return Container(
      key: CaptionSidecarDeliveryPackageStrip.excludedCardKey(excluded.format),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentBlock.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _formatLabel(excluded.format),
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _accentBlock.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _accentBlock),
                ),
                child: const Text(
                  '已排除（未打包）',
                  style: TextStyle(
                    color: _accentBlock,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (excluded.blockingIssues.isEmpty)
            const Text(
              '未提供阻断明细（按清单门控排除，不输出正文）。',
              style: TextStyle(color: _textSecondary, fontSize: 12),
            )
          else
            for (final issue in excluded.blockingIssues)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '• $issue',
                  style: const TextStyle(
                    color: _accentBlock,
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (pkg, verification, errorMessage) = _resolvePackage();
    final showIncluded =
        _filter == _PackageViewFilter.all ||
        _filter == _PackageViewFilter.included;
    final showExcluded =
        _filter == _PackageViewFilter.all ||
        _filter == _PackageViewFilter.excluded;
    final visibleCount = pkg == null
        ? 0
        : (showIncluded ? pkg.includedFiles.length : 0) +
              (showExcluded ? pkg.excludedFormats.length : 0);

    return KeyedSubtree(
      key: CaptionSidecarDeliveryPackageStrip.stripKey,
      child: Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _surfaceColor,
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: _borderColor),
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '字幕外挂交付包与完整性校验',
            style: TextStyle(
              color: _textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '严格只读视图：仅展示已通过清单门控的外挂字幕文件与 SHA-256 完整性结果，不写盘、不烧录。',
            style: TextStyle(color: _textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 12),
          if (errorMessage != null || pkg == null || verification == null) ...[
            Semantics(
              liveRegion: true,
              child: Container(
                key: CaptionSidecarDeliveryPackageStrip.errorCardKey,
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _accentBlock.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _accentBlock),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '交付包组装已 fail-closed 拦截',
                    style: TextStyle(
                      color: _accentBlock,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    errorMessage ?? '未知组装错误',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
              ),
            ),
            const SizedBox(height: 12),
            _buildFourHonestyBadges(),
          ] else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${pkg.deliveryLabel} · ${pkg.baseFileName}',
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: CaptionSidecarDeliveryPackageStrip.verificationBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: (verification.valid ? _accentReady : _accentBlock)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: verification.valid ? _accentReady : _accentBlock,
                    ),
                  ),
                  child: Text(
                    verification.valid ? '完整性校验通过' : '完整性校验失败',
                    style: TextStyle(
                      color: verification.valid ? _accentReady : _accentBlock,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  ),
                ),
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    enabled: true,
                    selected: _copiedSummary,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: InkWell(
                        key: CaptionSidecarDeliveryPackageStrip
                            .copySummaryButtonKey,
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          final summary =
                              CaptionSidecarDeliveryPackageStrip.buildDeterministicPackageSummaryText(
                                pkg,
                                verification,
                              );
                          Clipboard.setData(ClipboardData(text: summary));
                          widget.onSummaryCopied?.call(summary);
                          setState(() {
                            _copiedSummary = true;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _cardColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _borderColor),
                          ),
                          child: const Text(
                            '复制校验摘要',
                            style: TextStyle(
                              color: _textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_copiedSummary)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: CaptionSidecarDeliveryPackageStrip.copiedBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _accentReady.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _accentReady),
                      ),
                      child: const Text(
                        '已复制校验摘要',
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
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _buildStatCard(
                  '已打包文件',
                  '${pkg.includedFiles.length}',
                  valueColor: _accentReady,
                ),
                _buildStatCard(
                  '已排除格式',
                  '${pkg.excludedFormats.length}',
                  valueColor: pkg.excludedFormats.isEmpty
                      ? _textSecondary
                      : _accentBlock,
                ),
                _buildStatCard(
                  '总 UTF-8 字节',
                  '${pkg.includedFiles.fold<int>(0, (sum, f) => sum + f.byteLength)} B',
                ),
              ],
            ),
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
                    'packageSha256: ${pkg.packageSha256}',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'manifestSha256: ${pkg.manifestSha256}',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'sourceReadinessSha256: ${pkg.sourceReadinessSha256}',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
            if (!verification.valid) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: CaptionSidecarDeliveryPackageStrip.integrityAlertCardKey,
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _accentBlock.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _accentBlock),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '检测到交付包完整性失配（fail-closed 告警）',
                      style: TextStyle(
                        color: _accentBlock,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final reason in verification.mismatchReasons)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '• $reason',
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 12,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      'expectedPackageSha256: ${verification.expectedPackageSha256}',
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 11,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'actualPackageSha256: ${verification.actualPackageSha256}',
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 11,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildFilterChip(
                  key: CaptionSidecarDeliveryPackageStrip.filterAllKey,
                  label:
                      '全部 (${pkg.includedFiles.length + pkg.excludedFormats.length})',
                  value: _PackageViewFilter.all,
                ),
                _buildFilterChip(
                  key: CaptionSidecarDeliveryPackageStrip.filterIncludedKey,
                  label: '已打包文件 (${pkg.includedFiles.length})',
                  value: _PackageViewFilter.included,
                ),
                _buildFilterChip(
                  key: CaptionSidecarDeliveryPackageStrip.filterExcludedKey,
                  label: '已排除格式 (${pkg.excludedFormats.length})',
                  value: _PackageViewFilter.excluded,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (visibleCount == 0)
              Semantics(
                liveRegion: true,
                child: Container(
                  key: CaptionSidecarDeliveryPackageStrip.filterEmptyKey,
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: const Text(
                    '当前筛选条件下无匹配文件或格式',
                    style: TextStyle(color: _textSecondary, fontSize: 12),
                  ),
                ),
              )
            else ...[
              if (showIncluded)
                for (final file in pkg.includedFiles)
                  _buildIncludedFileCard(file),
              if (showExcluded)
                for (final excluded in pkg.excludedFormats)
                  _buildExcludedFormatCard(excluded),
            ],
            const SizedBox(height: 8),
            _buildFourHonestyBadges(),
          ],
        ],
      ),
        ),
      ),
    );
  }
}
