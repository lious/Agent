import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_document/caption.dart';
import 'package:studio_document/caption_sidecar_bundle.dart';
import 'package:studio_document/caption_sidecar_delivery_manifest.dart';
import 'package:studio_document/caption_sidecar_delivery_package.dart';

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
  }) : preassembledPackage = null;

  const CaptionSidecarDeliveryPackageStrip.verifyOnly({
    super.key,
    required CaptionSidecarDeliveryPackage package,
  }) : baseFileName = null,
       manifest = null,
       bundle = null,
       preassembledPackage = package;

  final String? baseFileName;
  final CaptionSidecarDeliveryManifest? manifest;
  final CaptionSidecarBundleResult? bundle;
  final CaptionSidecarDeliveryPackage? preassembledPackage;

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
  static const Color _accentReady = Color(EditingBayTokens.statusOk);
  static const Color _accentWarn = Color(EditingBayTokens.statusWarn);
  static const Color _accentBlock = Color(EditingBayTokens.statusError);

  _PackageViewFilter _filter = _PackageViewFilter.all;
  final Set<CaptionFormat> _expandedPreviews = <CaptionFormat>{};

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
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _buildHonestyBadge('永不烧录字幕进 MP4 或预览'),
        _buildHonestyBadge('不宣称任意 ASS 无损往返'),
        _buildHonestyBadge('ASR 永不覆盖人工字幕修改'),
        _buildHonestyBadge('仅云端 Linux 验证，不宣称六端真机验收'),
      ],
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
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          setState(() {
            _filter = value;
          });
        },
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
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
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
      key: Key('caption_package_included_${file.format.name}'),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  '${file.fileName}（${_formatLabel(file.format)}）',
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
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
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: InkWell(
              key: Key('caption_package_preview_toggle_${file.format.name}'),
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                setState(() {
                  if (expanded) {
                    _expandedPreviews.remove(file.format);
                  } else {
                    _expandedPreviews.add(file.format);
                  }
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
          if (expanded) ...[
            const SizedBox(height: 8),
            Container(
              key: Key('caption_package_preview_content_${file.format.name}'),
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
      key: Key('caption_package_excluded_${excluded.format.name}'),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  _formatLabel(excluded.format),
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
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

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(12),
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
            Container(
              key: const Key('caption_package_error_card'),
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
            const SizedBox(height: 12),
            _buildFourHonestyBadges(),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${pkg.deliveryLabel} · ${pkg.baseFileName}',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  key: const Key('caption_package_verification_badge'),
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
              Container(
                key: const Key('caption_package_integrity_alert_card'),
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
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildFilterChip(
                  key: const Key('caption_package_filter_all'),
                  label: '全部 (${pkg.includedFiles.length + pkg.excludedFormats.length})',
                  value: _PackageViewFilter.all,
                ),
                _buildFilterChip(
                  key: const Key('caption_package_filter_included'),
                  label: '已打包文件 (${pkg.includedFiles.length})',
                  value: _PackageViewFilter.included,
                ),
                _buildFilterChip(
                  key: const Key('caption_package_filter_excluded'),
                  label: '已排除格式 (${pkg.excludedFormats.length})',
                  value: _PackageViewFilter.excluded,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_filter == _PackageViewFilter.all ||
                _filter == _PackageViewFilter.included) ...[
              for (final file in pkg.includedFiles)
                _buildIncludedFileCard(file),
            ],
            if (_filter == _PackageViewFilter.all ||
                _filter == _PackageViewFilter.excluded) ...[
              for (final excluded in pkg.excludedFormats)
                _buildExcludedFormatCard(excluded),
            ],
            const SizedBox(height: 8),
            _buildFourHonestyBadges(),
          ],
        ],
      ),
    );
  }
}
