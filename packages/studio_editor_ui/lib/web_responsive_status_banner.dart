/// Inline Web responsive status banner (UI Batch 33 / #9).
/// Pure Flutter + EditingBayTokens; web-safe without native OS imports.
/// Only renders when [StudioPlatformUxProfile.showWebBrowserDraftBanner] is true.
library;

import 'package:material_ui/material_ui.dart';

import 'studio_platform_ux.dart';
import 'multidevice_4panels_i18n.dart';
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



  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = Multidevice4PanelsI18n.of(context);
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
      decoration: BoxDecoration(
        color: Color(palette.surface),
        border: Border(
          bottom: BorderSide(color: Color(palette.hairline)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.language,
                size: 16,
                color: Color(palette.accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      i18n.webPlatformLabel(widget.profile),
                      style: TextStyle(
                        color: Color(palette.textPrimary),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      i18n.webDraftStorageText(widget.profile),
                      style: TextStyle(
                        color: Color(palette.accent),
                        fontSize: 12,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          i18n.webBreakpointName(layout),
                          style: TextStyle(
                            color: Color(palette.textSecondary),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Directionality(
                          key: const Key('x52_web_banner_technical_ltr'),
                          textDirection: TextDirection.ltr,
                          child: Text(
                            i18n.webBreakpointRangeToken(layout),
                            style: TextStyle(
                              color: Color(palette.textSecondary),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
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
                          i18n.webToggleDetails(_expanded),
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _expanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 18,
                          color: Color(palette.textSecondary),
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
                children: [
                  for (final label in i18n.webHonestyChips)
                    _HonestyChip(label: label),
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
    final palette = EditingBayPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Color(palette.textSecondary),
          fontSize: 11,
        ),
      ),
    );
  }
}
