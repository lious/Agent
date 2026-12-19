/// Inline Web responsive status banner (UI Batch 33 / #9).
/// Pure Flutter + EditingBayTokens; web-safe without native OS imports.
/// Only renders when [StudioPlatformUxProfile.showWebBrowserDraftBanner] is true.
library;

import 'package:material_ui/material_ui.dart';

import 'studio_platform_ux.dart';
import 'workbench_editing_bay_theme.dart';

/// Compact inline banner for Web desktop and Web narrow/compact viewports.
/// Surfaces the browser draft storage label and honest verification scope
/// without opening any modal or interrupting desktop native platforms.
final class WebResponsiveStatusBanner extends StatefulWidget {
  const WebResponsiveStatusBanner({
    required this.profile,
    required this.viewportWidth,
    super.key,
  });

  final StudioPlatformUxProfile profile;
  final double viewportWidth;

  @override
  State<WebResponsiveStatusBanner> createState() =>
      _WebResponsiveStatusBannerState();
}

final class _WebResponsiveStatusBannerState
    extends State<WebResponsiveStatusBanner> {
  bool _expanded = false;

  String _breakpointLabel(WorkbenchLayoutWidth layout) => switch (layout) {
    WorkbenchLayoutWidth.wide => '宽屏视口 (>=1280)',
    WorkbenchLayoutWidth.medium => '中等视口 (960-1279)',
    WorkbenchLayoutWidth.narrow => '窄屏视口 (720-959)',
    WorkbenchLayoutWidth.compact => '紧凑视口 (<720)',
  };

  @override
  Widget build(BuildContext context) {
    if (!widget.profile.showWebBrowserDraftBanner) {
      return const SizedBox.shrink();
    }
    final layout = layoutWidthFor(widget.viewportWidth);
    final compact = layout == WorkbenchLayoutWidth.compact;

    return Container(
      key: const Key('web-responsive-status-banner'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: 4,
      ),
      decoration: const BoxDecoration(
        color: Color(EditingBayTokens.surface),
        border: Border(
          bottom: BorderSide(color: Color(EditingBayTokens.hairline)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.language,
                size: 16,
                color: Color(EditingBayTokens.accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      widget.profile.platformDisplayLabel,
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '存储：${widget.profile.draftStorageLabel}',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.accent),
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      _breakpointLabel(layout),
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textSecondary),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: InkWell(
                  key: const Key('web-responsive-banner-toggle'),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _expanded ? '收起说明' : '展开说明',
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _expanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 18,
                          color: const Color(EditingBayTokens.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_expanded)
            Padding(
              key: const Key('web-responsive-banner-details'),
              padding: const EdgeInsets.only(top: 6, bottom: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: const [
                  _HonestyChip(label: '直接 RTC 不可用（托管网络策略）'),
                  _HonestyChip(label: '仅限云端 Linux 本机验证'),
                  _HonestyChip(label: '未完成六端真机验收'),
                  _HonestyChip(
                    label: 'Web 端仅使用浏览器 IndexedDB 草稿，不含本机目录与硬件编解码',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

final class _HonestyChip extends StatelessWidget {
  const _HonestyChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(EditingBayTokens.textSecondary),
          fontSize: 11,
        ),
      ),
    );
  }
}
