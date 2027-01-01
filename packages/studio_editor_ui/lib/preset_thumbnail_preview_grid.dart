/// P2-1 UI Batch 32 (#8): Filter, transition, and caption-style thumbnail
/// preview grids with read-only hover/long-press preview and reversible
/// one-tap application.
///
/// Pure Flutter/Dart using EditingBayTokens exclusively.
/// Filter thumbnails render a deterministic reference swatch (not decoded
/// video pixels); caption previews are style-only with zero burn-in.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_archive_preset_crop_theme_4panels_i18n.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_motion_language.dart';
import 'workbench_locale.dart';
import 'workbench_state_view.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

const CreativeLibraryCatalog _creativeCatalog = CreativeLibraryCatalog();

/// Locale-aware host: reuses an ancestor [WorkbenchLocaleScope] when present,
/// otherwise falls back to the shared process store.
Widget _creativeLocaleHost(BuildContext context, WidgetBuilder body) {
  final scoped = WorkbenchLocaleScope.maybeOf(context);
  if (scoped == null) {
    return WorkbenchLocaleHost(
      store: WorkbenchLocaleStore.shared,
      builder: (inner) => _creativeLocaleBody(inner, body),
    );
  }
  return ListenableBuilder(
    listenable: scoped,
    builder: (inner, _) => Directionality(
      textDirection: scoped.chromeDirection,
      child: Builder(builder: (below) => _creativeLocaleBody(below, body)),
    ),
  );
}

Widget _creativeLocaleBody(BuildContext context, WidgetBuilder body) {
  final palette = EditingBayPalette.of(context);
  return DefaultTextStyle.merge(
    style: TextStyle(color: Color(palette.textPrimary)),
    child: IconTheme.merge(
      data: IconThemeData(color: Color(palette.textPrimary)),
      child: Builder(builder: body),
    ),
  );
}

StudioUiLocale _creativeLocale(BuildContext context) =>
    (WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared)
        .locale;

bool _creativeIsRtl(BuildContext context) =>
    (WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared)
        .chromeDirection ==
    TextDirection.rtl;

String _creativeText(
  StudioUiLocale locale,
  CreativeLibraryKey key, [
  Map<String, Object> args = const {},
]) => _creativeCatalog.text(locale, key, args);

/// Localized preset label by preset id; unknown ids keep [fallback].
String _presetLabel(StudioUiLocale locale, String id, String fallback) {
  if (locale == StudioUiLocale.zhHans) return fallback;
  final key = switch (id) {
    'original' => CreativeLibraryKey.filterOriginal,
    'warm_film' => CreativeLibraryKey.filterWarmFilm,
    'cool_cinema' => CreativeLibraryKey.filterCoolCinema,
    'mono_high' => CreativeLibraryKey.filterMonoHigh,
    'soft_daylight' => CreativeLibraryKey.filterSoftDaylight,
    'vintage_lowkey' => CreativeLibraryKey.filterVintageLowkey,
    'dissolve' => CreativeLibraryKey.transitionDissolve,
    'lumaWipe' => CreativeLibraryKey.transitionLumaWipe,
    'push' => CreativeLibraryKey.transitionPush,
    'slide' => CreativeLibraryKey.transitionSlide,
    'wipe' => CreativeLibraryKey.transitionWipe,
    'dipToColor' => CreativeLibraryKey.transitionDipToColor,
    'irisWipe' => CreativeLibraryKey.transitionIrisWipe,
    'clockWipe' => CreativeLibraryKey.transitionClockWipe,
    'zoom' => CreativeLibraryKey.transitionZoom,
    'karaoke' => CreativeLibraryKey.captionKaraoke,
    'bounce' => CreativeLibraryKey.captionBounce,
    'typewriter' => CreativeLibraryKey.captionTypewriter,
    _ => null,
  };
  if (key == null) return fallback;
  return _creativeCatalog.text(locale, key);
}

String _captionSubtitle(
  StudioUiLocale locale,
  String id,
  String fallback,
) {
  if (locale == StudioUiLocale.zhHans) return fallback;
  final key = switch (id) {
    'karaoke' => CreativeLibraryKey.captionKaraokeSubtitle,
    'bounce' => CreativeLibraryKey.captionBounceSubtitle,
    'typewriter' => CreativeLibraryKey.captionTypewriterSubtitle,
    _ => null,
  };
  if (key == null) return fallback;
  return _creativeCatalog.text(locale, key);
}

/// Renders a stored raw error message for display. zh-CN shows it verbatim;
/// other locales translate exact known messages, otherwise prefix a localized
/// "cannot apply" label and keep the original detail.
String _localizedError(StudioUiLocale locale, String raw, {bool rtl = false}) {
  if (locale == StudioUiLocale.zhHans) return raw;
  final fixed = CreativeLibraryCatalog.fixedTextKeys[raw];
  if (fixed != null) return _creativeCatalog.text(locale, fixed);
  final detail = rtl ? CreativeLibraryCatalog.isolateLtr(raw) : raw;
  return _creativeCatalog.text(
    locale,
    CreativeLibraryKey.presetCannotApplyDetail,
    {'detail': detail},
  );
}

/// Generic responsive dark-workbench thumbnail grid with hover & long-press
/// read-only preview and >= 48x48dp touch targets.
class PresetThumbnailPreviewGrid<T> extends StatelessWidget {
  const PresetThumbnailPreviewGrid({
    super.key,
    required this.title,
    required this.honestyLabel,
    required this.items,
    required this.idOf,
    required this.labelOf,
    required this.cardKeyPrefix,
    required this.selectedId,
    required this.hoveredId,
    required this.onHoverChanged,
    required this.onSelect,
    required this.thumbnailBuilder,
    this.hoverBarKey,
    this.hoverStatusText,
    this.errorNoticeKey,
    this.errorText,
    this.statusBadgeKey,
  });

  static const List<String> permanentHonestyLocks = <String>[
    'decodedVideoPixelsInThumbnail=false',
    'captionBurnedIntoMp4OrPreview=false',
    'directRtcAvailable=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
  ];

  static String buildDeterministicSummaryText({
    required String title,
    required int itemCount,
    String? selectedId,
    String? hoveredId,
    String? errorText,
  }) {
    final buffer = StringBuffer()
      ..writeln('PresetThumbnailPreviewGrid Summary')
      ..writeln('title=$title')
      ..writeln('itemCount=$itemCount')
      ..writeln('selectedId=${selectedId ?? 'none'}')
      ..writeln('hoveredId=${hoveredId ?? 'none'}')
      ..writeln(
        'errorText=${(errorText == null || errorText.isEmpty) ? 'none' : errorText}',
      );
    for (final lock in permanentHonestyLocks) {
      buffer.writeln(lock);
    }
    return buffer.toString().trimRight();
  }

  final String title;
  final String honestyLabel;
  final List<T> items;
  final String Function(T item) idOf;
  final String Function(T item) labelOf;
  final String cardKeyPrefix;
  final String? selectedId;
  final String? hoveredId;
  final ValueChanged<String?> onHoverChanged;
  final ValueChanged<T> onSelect;
  final Widget Function(BuildContext context, T item, bool hovered)
      thumbnailBuilder;
  final Key? hoverBarKey;
  final String? hoverStatusText;
  final Key? errorNoticeKey;
  final String? errorText;
  final Key? statusBadgeKey;

  @override
  Widget build(BuildContext context) {
    return _creativeLocaleHost(context, _buildBody);
  }

  Widget _buildBody(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final locale = _creativeLocale(context);
    final rtl = _creativeIsRtl(context);
    final surfaceColor = Color(palette.surface);
    final surfaceRaised = Color(palette.surfaceRaised);
    final hairline = Color(palette.hairline);
    final accent = Color(palette.accent);
    final textPrimary = Color(palette.textPrimary);
    final textSecondary = Color(palette.textSecondary);
    final statusError = Color(palette.statusError);
    final statusInfo = Color(palette.statusInfo);

    final String statusLabel;
    final Color statusColor;
    if (errorText != null && errorText!.isNotEmpty) {
      statusLabel = _creativeText(locale, CreativeLibraryKey.presetStatusError);
      statusColor = statusError;
    } else if (items.isEmpty) {
      statusLabel = _creativeText(locale, CreativeLibraryKey.presetStatusEmpty);
      statusColor = textSecondary;
    } else if (hoveredId != null) {
      statusLabel = _creativeText(
        locale,
        CreativeLibraryKey.presetStatusPreviewing,
      );
      statusColor = statusInfo;
    } else if (selectedId != null && selectedId!.isNotEmpty) {
      statusLabel = _creativeText(
        locale,
        CreativeLibraryKey.presetStatusApplied,
      );
      statusColor = accent;
    } else {
      statusLabel = _creativeText(locale, CreativeLibraryKey.presetStatusReady);
      statusColor = Color(palette.statusOk);
    }
    final statusSemantics = _creativeText(
      locale,
      CreativeLibraryKey.presetStatusSemantics,
      {'title': title, 'status': statusLabel},
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: surfaceColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Directionality(
                    key: const Key('m65_preset_thumbnail_technical_ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      cardKeyPrefix,
                      style: TextStyle(
                        color: textSecondary,
                        fontSize: 9,
                      ),
                    ),
                  ),
                  Text(
                    title,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (statusBadgeKey != null)
                        Semantics(
                          liveRegion: true,
                          label: statusSemantics,
                          child: Container(
                            key: statusBadgeKey,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: surfaceRaised,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: statusColor),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      Text(
                        honestyLabel,
                        style: TextStyle(
                          color: textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (hoverStatusText != null) ...[
                const SizedBox(height: 6),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: hoverBarKey,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: surfaceRaised,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: statusInfo),
                    ),
                    child: _HoverStatusText(
                      text: hoverStatusText!,
                      isolateTechnical: rtl && locale != StudioUiLocale.zhHans,
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 8.0;
              final available = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : 320.0;
              final columns = available < 240.0 ? 2 : 3;
              final itemWidth = math.max(
                72.0,
                (available - spacing * (columns - 1)) / columns,
              );
              if (items.isEmpty) {
                return WorkbenchStateView.empty(
                  title: _creativeText(locale, CreativeLibraryKey.presetEmpty),
                  detail: _creativeText(
                    locale,
                    CreativeLibraryKey.presetEmptyDetail,
                  ),
                  compact: true,
                );
              }
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final item in items)
                    _buildCard(
                      context: context,
                      item: item,
                      width: itemWidth,
                      surfaceRaised: surfaceRaised,
                      hairline: hairline,
                      accent: accent,
                      textPrimary: textPrimary,
                    ),
                ],
              );
            },
          ),
          if (errorText != null && errorText!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Container(
                key: errorNoticeKey,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: surfaceRaised,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: statusError),
                ),
                child: Text(
                  errorText!,
                  style: TextStyle(color: statusError, fontSize: 11),
                ),
              ),
            ),
          ],
        ],
      ),
        ),
      ),
    );
  }

  Widget _buildCard({
    required BuildContext context,
    required T item,
    required double width,
    required Color surfaceRaised,
    required Color hairline,
    required Color accent,
    required Color textPrimary,
  }) {
    final id = idOf(item);
    final label = labelOf(item);
    final selected = selectedId == id;
    final hovered = hoveredId == id;

    return SizedBox(
      width: width,
      child: MouseRegion(
        onEnter: (_) => onHoverChanged(id),
        onExit: (_) {
          if (hoveredId == id) {
            onHoverChanged(null);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (_) => onHoverChanged(id),
          onLongPressEnd: (_) {
            if (hoveredId == id) {
              onHoverChanged(null);
            }
          },
          child: MergeSemantics(
            child: Semantics(
              button: true,
              enabled: true,
              selected: selected,
              label: label,
              child: Material(
                color: surfaceRaised,
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                child: InkWell(
                  key: Key('$cardKeyPrefix-$id'),
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              onTap: () => onSelect(item),
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: 76.0,
                ),
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(
                    color: selected || hovered ? accent : hairline,
                    width: selected ? 2.0 : 1.0,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 44,
                        child: thumbnailBuilder(context, item, hovered),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Tooltip(
                      message: label,
                      child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: selected ? accent : textPrimary,
                        fontSize: 11,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                      ),
                    ),
                  ],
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
}

// ---------------------------------------------------------------------------
// 1. Filter presets (ColorBasic) thumbnail grid
// ---------------------------------------------------------------------------

final class FilterThumbnailPreset {
  const FilterThumbnailPreset({
    required this.id,
    required this.label,
    required this.exposureStops,
    required this.contrast,
    required this.saturation,
  });

  final String id;
  final String label;
  final double exposureStops;
  final double contrast;
  final double saturation;
}

const List<FilterThumbnailPreset> kFilterThumbnailPresets = [
  FilterThumbnailPreset(
    id: 'original',
    label: M65PresetGridStrings.filterNeutralZh,
    exposureStops: 0.0,
    contrast: 1.0,
    saturation: 1.0,
  ),
  FilterThumbnailPreset(
    id: 'warm_film',
    label: M65PresetGridStrings.filterWarmFilmZh,
    exposureStops: 0.25,
    contrast: 1.15,
    saturation: 1.18,
  ),
  FilterThumbnailPreset(
    id: 'cool_cinema',
    label: M65PresetGridStrings.filterCoolTealZh,
    exposureStops: -0.15,
    contrast: 1.22,
    saturation: 0.90,
  ),
  FilterThumbnailPreset(
    id: 'mono_high',
    label: M65PresetGridStrings.filterNoirBwZh,
    exposureStops: 0.05,
    contrast: 1.35,
    saturation: 0.0,
  ),
  FilterThumbnailPreset(
    id: 'soft_daylight',
    label: M65PresetGridStrings.filterSoftPastelZh,
    exposureStops: 0.35,
    contrast: 0.88,
    saturation: 0.82,
  ),
  FilterThumbnailPreset(
    id: 'vintage_lowkey',
    label: M65PresetGridStrings.filterVintageDarkZh,
    exposureStops: -0.35,
    contrast: 1.10,
    saturation: 0.72,
  ),
];

class FilterPresetThumbnailGrid extends StatefulWidget {
  const FilterPresetThumbnailGrid({super.key, required this.controller});

  static const String cardKeyPrefix = 'filter-preset-card';
  static const Key hoverBarKey = Key('filter-preset-hover-bar');
  static const Key errorNoticeKey = Key('filter-preset-error-notice');
  static const Key statusBadgeKey = Key('filter-preset-status-badge');

  final ProfessionalWorkbenchController controller;

  @override
  State<FilterPresetThumbnailGrid> createState() =>
      _FilterPresetThumbnailGridState();
}

class _FilterPresetThumbnailGridState extends State<FilterPresetThumbnailGrid> {
  String? _hoveredId;
  String? _selectedId;
  String? _errorText;

  FilterThumbnailPreset? _byId(String? id) {
    if (id == null) return null;
    for (final p in kFilterThumbnailPresets) {
      if (p.id == id) return p;
    }
    return null;
  }

  void _applyPreset(FilterThumbnailPreset preset) {
    final c = widget.controller;
    final clipId = c.session.selected.firstOrNull?.id;
    if (clipId == null || clipId.isEmpty) {
      setState(() {
        _errorText = '__m65_filter_no_clip__';
      });
      return;
    }
    final outcome = c.applyInspectorClipColorBasic(
      clipId,
      exposureStops: preset.exposureStops,
      contrast: preset.contrast,
      saturation: preset.saturation,
    );
    setState(() {
      if (outcome.ok) {
        _selectedId = preset.id;
        _errorText = null;
      } else {
        _errorText = outcome.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return _creativeLocaleHost(context, _buildBody);
  }

  Widget _buildBody(BuildContext context) {
    final locale = _creativeLocale(context);
    final rtl = _creativeIsRtl(context);
    final palette = EditingBayPalette.of(context);
    final hovered = _byId(_hoveredId);
    final hoverStatus = hovered == null
        ? null
        : locale == StudioUiLocale.zhHans
        ? M65PresetGridStrings.filterHoverZh(
            label: hovered.label,
            ev: hovered.exposureStops.toStringAsFixed(2),
            contrast: hovered.contrast.toStringAsFixed(2),
            saturation: hovered.saturation.toStringAsFixed(2),
          )
        : _creativeText(locale, CreativeLibraryKey.filterHover, {
            'label': _presetLabel(locale, hovered.id, hovered.label),
            'ev': hovered.exposureStops.toStringAsFixed(2),
            'contrast': hovered.contrast.toStringAsFixed(2),
            'saturation': hovered.saturation.toStringAsFixed(2),
          });
    final rawError = _errorText == '__m65_filter_no_clip__' ? M65PresetGridStrings.filterNoSelectionError(locale) : _errorText;

    return PresetThumbnailPreviewGrid<FilterThumbnailPreset>(
      title: _creativeText(locale, CreativeLibraryKey.filterTitle),
      honestyLabel: _creativeText(locale, CreativeLibraryKey.filterHonesty),
      items: kFilterThumbnailPresets,
      idOf: (p) => p.id,
      labelOf: (p) => _presetLabel(locale, p.id, p.label),
      cardKeyPrefix: FilterPresetThumbnailGrid.cardKeyPrefix,
      selectedId: _selectedId,
      hoveredId: _hoveredId,
      onHoverChanged: (id) => setState(() => _hoveredId = id),
      onSelect: _applyPreset,
      hoverBarKey: FilterPresetThumbnailGrid.hoverBarKey,
      hoverStatusText: hoverStatus,
      errorNoticeKey: FilterPresetThumbnailGrid.errorNoticeKey,
      errorText: rawError == null
          ? null
          : _localizedError(locale, rawError, rtl: rtl),
      statusBadgeKey: FilterPresetThumbnailGrid.statusBadgeKey,
      thumbnailBuilder: (context, preset, isHovered) {
        return CustomPaint(
          painter: _FilterThumbnailPainter(
            preset: preset,
            splitCompare: isHovered,
            dividerColor: Color(palette.textPrimary),
          ),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}

class _FilterThumbnailPainter extends CustomPainter {
  const _FilterThumbnailPainter({
    required this.preset,
    required this.splitCompare,
    required this.dividerColor,
  });

  final FilterThumbnailPreset preset;
  final bool splitCompare;
  final Color dividerColor;

  // 6-band deterministic reference chart in linear-ish 0..1 RGB.
  static const List<(double, double, double)> _referenceBands = [
    (0.16, 0.28, 0.56),
    (0.24, 0.58, 0.62),
    (0.36, 0.66, 0.34),
    (0.84, 0.66, 0.26),
    (0.82, 0.36, 0.30),
    (0.76, 0.72, 0.68),
  ];

  Color _grade(double r, double g, double b, bool apply) {
    var rr = r;
    var gg = g;
    var bb = b;
    if (apply) {
      final expGain = math.pow(2.0, preset.exposureStops).toDouble();
      rr = (rr * expGain - 0.18) * preset.contrast + 0.18;
      gg = (gg * expGain - 0.18) * preset.contrast + 0.18;
      bb = (bb * expGain - 0.18) * preset.contrast + 0.18;
      final luma = 0.2126 * rr + 0.7152 * gg + 0.0722 * bb;
      rr = luma + preset.saturation * (rr - luma);
      gg = luma + preset.saturation * (gg - luma);
      bb = luma + preset.saturation * (bb - luma);
    }
    int toByte(double v) => (v.clamp(0.0, 1.0) * 255.0).round();
    return Color.fromARGB(255, toByte(rr), toByte(gg), toByte(bb));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bandCount = _referenceBands.length;
    final bandW = size.width / bandCount;
    final halfX = size.width * 0.5;
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < bandCount; i++) {
      final (r, g, b) = _referenceBands[i];
      final left = i * bandW;
      final right = (i + 1) * bandW;
      if (!splitCompare) {
        paint.color = _grade(r, g, b, true);
        canvas.drawRect(
          Rect.fromLTRB(left, 0, right + 0.5, size.height),
          paint,
        );
      } else {
        if (left < halfX) {
          paint.color = _grade(r, g, b, false);
          canvas.drawRect(
            Rect.fromLTRB(left, 0, math.min(right, halfX) + 0.5, size.height),
            paint,
          );
        }
        if (right > halfX) {
          paint.color = _grade(r, g, b, true);
          canvas.drawRect(
            Rect.fromLTRB(math.max(left, halfX), 0, right + 0.5, size.height),
            paint,
          );
        }
      }
    }

    if (splitCompare) {
      canvas.drawLine(
        Offset(halfX, 0),
        Offset(halfX, size.height),
        Paint()
          ..color = dividerColor
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FilterThumbnailPainter oldDelegate) =>
      oldDelegate.preset.id != preset.id ||
      oldDelegate.splitCompare != splitCompare ||
      oldDelegate.dividerColor != dividerColor;
}

// ---------------------------------------------------------------------------
// 2. Transition presets (all 9 admitted transitions) thumbnail grid
// ---------------------------------------------------------------------------

final class TransitionThumbnailPreset {
  const TransitionThumbnailPreset({required this.id, required this.label});

  final String id;
  final String label;
}

const List<TransitionThumbnailPreset> kTransitionThumbnailPresets = [
  TransitionThumbnailPreset(id: 'dissolve', label: M65PresetGridStrings.transitionDissolveZh),
  TransitionThumbnailPreset(id: 'lumaWipe', label: M65PresetGridStrings.transitionLumaWipeZh),
  TransitionThumbnailPreset(id: 'push', label: M65PresetGridStrings.transitionPushZh),
  TransitionThumbnailPreset(id: 'slide', label: M65PresetGridStrings.transitionSlideZh),
  TransitionThumbnailPreset(id: 'wipe', label: M65PresetGridStrings.transitionWipeZh),
  TransitionThumbnailPreset(id: 'dipToColor', label: M65PresetGridStrings.transitionDipToColorZh),
  TransitionThumbnailPreset(id: 'irisWipe', label: M65PresetGridStrings.transitionIrisWipeZh),
  TransitionThumbnailPreset(id: 'clockWipe', label: M65PresetGridStrings.transitionClockWipeZh),
  TransitionThumbnailPreset(id: 'zoom', label: M65PresetGridStrings.transitionZoomZh),
];

class TransitionPresetThumbnailGrid extends StatefulWidget {
  const TransitionPresetThumbnailGrid({super.key, required this.controller});

  static const String cardKeyPrefix = 'transition-preset-card';
  static const Key hoverBarKey = Key('transition-preset-hover-bar');
  static const Key errorNoticeKey = Key('transition-preset-error-notice');
  static const Key statusBadgeKey = Key('transition-preset-status-badge');

  final ProfessionalWorkbenchController controller;

  @override
  State<TransitionPresetThumbnailGrid> createState() =>
      _TransitionPresetThumbnailGridState();
}

class _TransitionPresetThumbnailGridState
    extends State<TransitionPresetThumbnailGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  String? _hoveredId;
  String? _selectedId;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 0.5,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  TransitionThumbnailPreset? _byId(String? id) {
    if (id == null) return null;
    for (final p in kTransitionThumbnailPresets) {
      if (p.id == id) return p;
    }
    return null;
  }

  void _handleHoverChanged(String? id) {
    final reducedMotion = MotionLanguagePolicy.of(context).reducedMotion;
    setState(() => _hoveredId = id);
    if (id == null || reducedMotion) {
      _ticker.stop();
      _ticker.value = 0.5;
    } else {
      _ticker.repeat();
    }
  }

  void _applyTransition(TransitionThumbnailPreset preset) {
    final c = widget.controller;
    final clipId = c.session.selected.firstOrNull?.id;
    if (clipId == null || clipId.isEmpty) {
      setState(() {
        _errorText = '__m65_transition_no_clip__';
      });
      return;
    }
    final outcome = switch (preset.id) {
      'dissolve' => c.applyInspectorDissolve(
        clipId,
        beforeFrames: 6,
        afterFrames: 6,
      ),
      'lumaWipe' => c.applyInspectorLumaWipe(
        clipId,
        beforeFrames: 6,
        afterFrames: 6,
      ),
      'push' => c.applyInspectorPushTransition(
        clipId,
        direction: doc.pushTransitionDefaultDirection,
        beforeFrames: 6,
        afterFrames: 6,
      ),
      'slide' => c.applyInspectorSlideTransition(
        clipId,
        beforeFrames: 6,
        afterFrames: 6,
      ),
      'wipe' => c.applyInspectorWipeTransition(
        clipId,
        beforeFrames: 6,
        afterFrames: 6,
      ),
      'dipToColor' => c.applyInspectorDipToColorTransition(
        clipId,
        beforeFrames: 6,
        afterFrames: 6,
      ),
      'irisWipe' => c.applyInspectorIrisWipeTransition(
        clipId,
        beforeFrames: 6,
        afterFrames: 6,
      ),
      'clockWipe' => c.applyInspectorClockWipeTransition(
        clipId,
        beforeFrames: 6,
        afterFrames: 6,
      ),
      'zoom' => c.applyInspectorZoomTransition(
        clipId,
        beforeFrames: 6,
        afterFrames: 6,
      ),
      _ => const InspectorEditOutcome.refused(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        M65PresetGridStrings.unsupportedTransitionZh,
      ),
    };
    setState(() {
      if (outcome.ok) {
        _selectedId = preset.id;
        _errorText = null;
      } else {
        _errorText = outcome.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return _creativeLocaleHost(context, _buildBody);
  }

  Widget _buildBody(BuildContext context) {
    final hovered = _byId(_hoveredId);
    final reducedMotion = MotionLanguagePolicy.of(context).reducedMotion;
    final locale = _creativeLocale(context);
    final rtl = _creativeIsRtl(context);
    final palette = EditingBayPalette.of(context);

    return AnimatedBuilder(
      animation: _ticker,
      builder: (context, _) {
        final activeProgress = reducedMotion ? 0.5 : _ticker.value;
        final hoverStatus = hovered == null
            ? null
            : locale == StudioUiLocale.zhHans
            ? M65PresetGridStrings.transitionHoverZh(
                label: hovered.label,
                percent: (activeProgress * 100).round(),
              )
            : _creativeText(locale, CreativeLibraryKey.transitionHover, {
                'label': _presetLabel(locale, hovered.id, hovered.label),
                'percent': (activeProgress * 100).round(),
              });
        final rawError = _errorText == '__m65_transition_no_clip__' ? M65PresetGridStrings.transitionNoSelectionError(locale) : (_errorText == M65PresetGridStrings.unsupportedTransitionZh ? M65PresetGridStrings.unsupportedTransitionError(locale) : _errorText);

        return PresetThumbnailPreviewGrid<TransitionThumbnailPreset>(
          title: _creativeText(locale, CreativeLibraryKey.transitionTitle),
          honestyLabel: _creativeText(
            locale,
            CreativeLibraryKey.transitionHonesty,
          ),
          items: kTransitionThumbnailPresets,
          idOf: (p) => p.id,
          labelOf: (p) => _presetLabel(locale, p.id, p.label),
          cardKeyPrefix: TransitionPresetThumbnailGrid.cardKeyPrefix,
          selectedId: _selectedId,
          hoveredId: _hoveredId,
          onHoverChanged: _handleHoverChanged,
          onSelect: _applyTransition,
          hoverBarKey: TransitionPresetThumbnailGrid.hoverBarKey,
          hoverStatusText: hoverStatus,
          errorNoticeKey: TransitionPresetThumbnailGrid.errorNoticeKey,
          errorText: rawError == null
              ? null
              : _localizedError(locale, rawError, rtl: rtl),
          statusBadgeKey: TransitionPresetThumbnailGrid.statusBadgeKey,
          thumbnailBuilder: (context, preset, isHovered) {
            return CustomPaint(
              painter: _TransitionThumbnailPainter(
                kind: preset.id,
                progress: isHovered ? activeProgress : 0.5,
                shotA: Color(palette.hairline),
                shotB: Color(palette.accent),
                canvasColor: Color(palette.canvas),
                dividerColor: Color(palette.textPrimary),
                markerColor: Color(palette.statusWarn),
              ),
              child: const SizedBox.expand(),
            );
          },
        );
      },
    );
  }
}

class _TransitionThumbnailPainter extends CustomPainter {
  const _TransitionThumbnailPainter({
    required this.kind,
    required this.progress,
    required this.shotA,
    required this.shotB,
    required this.canvasColor,
    required this.dividerColor,
    required this.markerColor,
  });

  final String kind;
  final double progress;
  final Color shotA;
  final Color shotB;
  final Color canvasColor;
  final Color dividerColor;
  final Color markerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    final rect = Offset.zero & size;
    final canvasDark = canvasColor;

    final paintA = Paint()..color = shotA;
    final paintB = Paint()..color = shotB;

    switch (kind) {
      case 'dissolve':
        canvas.drawRect(rect, paintA);
        canvas.drawRect(
          rect,
          Paint()..color = shotB.withValues(alpha: p),
        );
      case 'lumaWipe':
        canvas.drawRect(rect, paintA);
        final bandW = size.width * p;
        canvas.drawRect(
          Rect.fromLTWH(0, 0, bandW, size.height),
          Paint()..color = shotB.withValues(alpha: 0.85),
        );
        canvas.drawLine(
          Offset(bandW, 0),
          Offset(bandW, size.height),
          Paint()
            ..color = markerColor
            ..strokeWidth = 2.0,
        );
      case 'push':
        final offset = size.width * p;
        canvas.drawRect(
          Rect.fromLTWH(-offset, 0, size.width, size.height),
          paintA,
        );
        canvas.drawRect(
          Rect.fromLTWH(size.width - offset, 0, size.width, size.height),
          paintB,
        );
      case 'slide':
        canvas.drawRect(rect, paintA);
        final x = size.width * (1.0 - p);
        canvas.drawRect(
          Rect.fromLTWH(x, 0, size.width, size.height),
          paintB,
        );
      case 'wipe':
        canvas.drawRect(rect, paintA);
        final splitX = size.width * p;
        canvas.drawRect(Rect.fromLTWH(0, 0, splitX, size.height), paintB);
        canvas.drawLine(
          Offset(splitX, 0),
          Offset(splitX, size.height),
          Paint()
            ..color = dividerColor
            ..strokeWidth = 1.5,
        );
      case 'dipToColor':
        if (p < 0.5) {
          canvas.drawRect(rect, paintA);
          canvas.drawRect(
            rect,
            Paint()..color = canvasDark.withValues(alpha: p * 2.0),
          );
        } else {
          canvas.drawRect(rect, paintB);
          canvas.drawRect(
            rect,
            Paint()..color = canvasDark.withValues(alpha: (1.0 - p) * 2.0),
          );
        }
      case 'irisWipe':
        canvas.drawRect(rect, paintA);
        final maxR = math.sqrt(
          size.width * size.width + size.height * size.height,
        ) * 0.5;
        canvas.drawCircle(
          Offset(size.width * 0.5, size.height * 0.5),
          maxR * p,
          paintB,
        );
      case 'clockWipe':
        canvas.drawRect(rect, paintA);
        final maxR = math.sqrt(
          size.width * size.width + size.height * size.height,
        );
        final sweepRect = Rect.fromCircle(
          center: Offset(size.width * 0.5, size.height * 0.5),
          radius: maxR,
        );
        canvas.drawArc(sweepRect, -math.pi / 2, math.pi * 2 * p, true, paintB);
      case 'zoom':
        canvas.drawRect(rect, paintA);
        final w = size.width * p;
        final h = size.height * p;
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(size.width * 0.5, size.height * 0.5),
            width: w,
            height: h,
          ),
          paintB,
        );
      default:
        canvas.drawRect(rect, paintA);
    }
  }

  @override
  bool shouldRepaint(covariant _TransitionThumbnailPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.progress != progress ||
      oldDelegate.shotA != shotA ||
      oldDelegate.shotB != shotB ||
      oldDelegate.canvasColor != canvasColor ||
      oldDelegate.dividerColor != dividerColor ||
      oldDelegate.markerColor != markerColor;
}

// ---------------------------------------------------------------------------
// 3. Caption style (花字) thumbnail grid (style-only, zero burn-in)
// ---------------------------------------------------------------------------

final class CaptionThumbnailPreset {
  const CaptionThumbnailPreset({
    required this.id,
    required this.label,
    required this.subtitle,
  });

  final String id;
  final String label;
  final String subtitle;
}

const List<CaptionThumbnailPreset> kCaptionThumbnailPresets = [
  CaptionThumbnailPreset(
    id: 'karaoke',
    label: M65PresetGridStrings.captionKaraokeZh,
    subtitle: M65PresetGridStrings.captionKaraokeSubZh,
  ),
  CaptionThumbnailPreset(
    id: 'bounce',
    label: M65PresetGridStrings.captionBounceZh,
    subtitle: M65PresetGridStrings.captionBounceSubZh,
  ),
  CaptionThumbnailPreset(
    id: 'typewriter',
    label: M65PresetGridStrings.captionTypewriterZh,
    subtitle: M65PresetGridStrings.captionTypewriterSubZh,
  ),
];

class CaptionStyleThumbnailGrid extends StatefulWidget {
  const CaptionStyleThumbnailGrid({super.key, required this.controller});

  static const String cardKeyPrefix = 'caption-preset-card';
  static const Key hoverBarKey = Key('caption-preset-hover-bar');
  static const Key statusBadgeKey = Key('caption-preset-status-badge');

  final ProfessionalWorkbenchController controller;

  @override
  State<CaptionStyleThumbnailGrid> createState() =>
      _CaptionStyleThumbnailGridState();
}

class _CaptionStyleThumbnailGridState extends State<CaptionStyleThumbnailGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  String? _hoveredId;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
      value: 0.34,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  List<String> _sampleWords(StudioUiLocale locale) {
    final sampleCaption = _creativeText(
      locale,
      CreativeLibraryKey.captionSampleCaption,
    );
    final samplePreview = _creativeText(
      locale,
      CreativeLibraryKey.captionSamplePreview,
    );
    final raw = widget.controller.text('primaryText', '').trim();
    if (raw.isEmpty) {
      return [
        _creativeText(locale, CreativeLibraryKey.captionSampleExample),
        sampleCaption,
        samplePreview,
      ];
    }
    final parts = raw.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (parts.length >= 2) {
      return parts.take(3).toList();
    }
    return [
      raw.length > 4 ? raw.substring(0, 4) : raw,
      sampleCaption,
      samplePreview,
    ];
  }

  void _handleHoverChanged(String? id) {
    final reducedMotion = MotionLanguagePolicy.of(context).reducedMotion;
    setState(() => _hoveredId = id);
    if (id == null || reducedMotion) {
      _ticker.stop();
      _ticker.value = 0.34;
    } else {
      _ticker.repeat();
    }
  }

  @override
  Widget build(BuildContext context) {
    return _creativeLocaleHost(context, _buildBody);
  }

  Widget _buildBody(BuildContext context) {
    final c = widget.controller;
    final currentStyle = c.text('captionStyle', 'karaoke');
    final reducedMotion = MotionLanguagePolicy.of(context).reducedMotion;
    final locale = _creativeLocale(context);
    final palette = EditingBayPalette.of(context);
    final words = _sampleWords(locale);

    CaptionThumbnailPreset? hovered;
    for (final p in kCaptionThumbnailPresets) {
      if (p.id == _hoveredId) {
        hovered = p;
        break;
      }
    }

    return AnimatedBuilder(
      animation: _ticker,
      builder: (context, _) {
        final activeWord = reducedMotion
            ? 1
            : (_ticker.value * words.length).floor().clamp(0, words.length - 1);
        final hoveredPreset = hovered;
        final hoverStatus = hoveredPreset == null
            ? null
            : locale == StudioUiLocale.zhHans
            ? M65PresetGridStrings.captionHoverZh(
                label: hoveredPreset.label,
                subtitle: hoveredPreset.subtitle,
              )
            : _creativeText(locale, CreativeLibraryKey.captionHover, {
                'label': _presetLabel(
                  locale,
                  hoveredPreset.id,
                  hoveredPreset.label,
                ),
                'subtitle': _captionSubtitle(
                  locale,
                  hoveredPreset.id,
                  hoveredPreset.subtitle,
                ),
              });

        return PresetThumbnailPreviewGrid<CaptionThumbnailPreset>(
          title: _creativeText(locale, CreativeLibraryKey.captionTitle),
          honestyLabel: _creativeText(locale, CreativeLibraryKey.captionHonesty),
          items: kCaptionThumbnailPresets,
          idOf: (p) => p.id,
          labelOf: (p) => _presetLabel(locale, p.id, p.label),
          cardKeyPrefix: CaptionStyleThumbnailGrid.cardKeyPrefix,
          selectedId: currentStyle,
          hoveredId: _hoveredId,
          onHoverChanged: _handleHoverChanged,
          onSelect: (preset) => c.set('captionStyle', preset.id),
          hoverBarKey: CaptionStyleThumbnailGrid.hoverBarKey,
          hoverStatusText: hoverStatus,
          statusBadgeKey: CaptionStyleThumbnailGrid.statusBadgeKey,
          thumbnailBuilder: (context, preset, isHovered) {
            final idx = isHovered ? activeWord : 1;
            return Container(
              color: Color(palette.canvas),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < words.length; i++)
                      if (preset.id != 'typewriter' || i <= idx)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Transform.scale(
                            scale: preset.id == 'bounce' && i == idx
                                ? 1.18
                                : 1.0,
                            child: Text(
                              words[i],
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: i == idx
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: i == idx
                                    ? Color(palette.statusWarn)
                                    : Color(palette.textPrimary),
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Hover/preview status line. In RTL the technical numeric tokens (EV values,
/// percentages) are isolated in LTR spans; otherwise a plain [Text].
class _HoverStatusText extends StatelessWidget {
  const _HoverStatusText({
    required this.text,
    required this.isolateTechnical,
    required this.style,
  });

  final String text;
  final bool isolateTechnical;
  final TextStyle style;

  static final RegExp _technical = RegExp(r'-?\d+(?:\.\d+)?%?');

  @override
  Widget build(BuildContext context) {
    if (!isolateTechnical) {
      return Text(
        text,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _technical.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(match.group(0)!, style: style),
          ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
