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
import 'workbench_editing_bay_theme.dart';
import 'workbench_motion_language.dart';
import 'workbench_state_view.dart';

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
    const surfaceColor = Color(EditingBayTokens.surface);
    const surfaceRaised = Color(EditingBayTokens.surfaceRaised);
    const hairline = Color(EditingBayTokens.hairline);
    const accent = Color(EditingBayTokens.accent);
    const textPrimary = Color(EditingBayTokens.textPrimary);
    const textSecondary = Color(EditingBayTokens.textSecondary);
    const statusError = Color(EditingBayTokens.statusError);
    const statusInfo = Color(EditingBayTokens.statusInfo);

    final String statusLabel;
    final Color statusColor;
    if (errorText != null && errorText!.isNotEmpty) {
      statusLabel = '异常';
      statusColor = statusError;
    } else if (items.isEmpty) {
      statusLabel = '空列表';
      statusColor = textSecondary;
    } else if (hoveredId != null) {
      statusLabel = '预览中';
      statusColor = statusInfo;
    } else if (selectedId != null && selectedId!.isNotEmpty) {
      statusLabel = '已应用';
      statusColor = accent;
    } else {
      statusLabel = '就绪';
      statusColor = const Color(EditingBayTokens.statusOk);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: surfaceColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: const BorderSide(color: hairline),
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
                  Text(
                    title,
                    style: const TextStyle(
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
                          label: '$title 状态：$statusLabel',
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
                        style: const TextStyle(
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
                    child: Text(
                      hoverStatusText!,
                      style: const TextStyle(
                        color: textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                return const WorkbenchStateView.empty(
                  title: '暂无可用预设',
                  detail: '当前分类没有可展示的缩略图预设',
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
                  style: const TextStyle(
                    color: statusError,
                    fontSize: 11,
                  ),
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
                    Text(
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
    label: '原片重置',
    exposureStops: 0.0,
    contrast: 1.0,
    saturation: 1.0,
  ),
  FilterThumbnailPreset(
    id: 'warm_film',
    label: '暖阳胶片',
    exposureStops: 0.25,
    contrast: 1.15,
    saturation: 1.18,
  ),
  FilterThumbnailPreset(
    id: 'cool_cinema',
    label: '冷冽青橙',
    exposureStops: -0.15,
    contrast: 1.22,
    saturation: 0.90,
  ),
  FilterThumbnailPreset(
    id: 'mono_high',
    label: '高对比黑白',
    exposureStops: 0.05,
    contrast: 1.35,
    saturation: 0.0,
  ),
  FilterThumbnailPreset(
    id: 'soft_daylight',
    label: '柔和日系',
    exposureStops: 0.35,
    contrast: 0.88,
    saturation: 0.82,
  ),
  FilterThumbnailPreset(
    id: 'vintage_lowkey',
    label: '复古暗调',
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
        _errorText = '未选中片段，无法写入滤镜预设；工程未改动';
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
    final hovered = _byId(_hoveredId);
    final hoverStatus = hovered == null
        ? null
        : '分屏预览：${hovered.label}（EV ${hovered.exposureStops.toStringAsFixed(2)} · 对比 ${hovered.contrast.toStringAsFixed(2)} · 饱和 ${hovered.saturation.toStringAsFixed(2)}）';

    return PresetThumbnailPreviewGrid<FilterThumbnailPreset>(
      title: '滤镜预设网格',
      honestyLabel: '参考色块预览（非解码像素）',
      items: kFilterThumbnailPresets,
      idOf: (p) => p.id,
      labelOf: (p) => p.label,
      cardKeyPrefix: FilterPresetThumbnailGrid.cardKeyPrefix,
      selectedId: _selectedId,
      hoveredId: _hoveredId,
      onHoverChanged: (id) => setState(() => _hoveredId = id),
      onSelect: _applyPreset,
      hoverBarKey: FilterPresetThumbnailGrid.hoverBarKey,
      hoverStatusText: hoverStatus,
      errorNoticeKey: FilterPresetThumbnailGrid.errorNoticeKey,
      errorText: _errorText,
      statusBadgeKey: FilterPresetThumbnailGrid.statusBadgeKey,
      thumbnailBuilder: (context, preset, isHovered) {
        return CustomPaint(
          painter: _FilterThumbnailPainter(
            preset: preset,
            splitCompare: isHovered,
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
  });

  final FilterThumbnailPreset preset;
  final bool splitCompare;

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
          ..color = const Color(EditingBayTokens.textPrimary)
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FilterThumbnailPainter oldDelegate) =>
      oldDelegate.preset.id != preset.id ||
      oldDelegate.splitCompare != splitCompare;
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
  TransitionThumbnailPreset(id: 'dissolve', label: '交叉叠化'),
  TransitionThumbnailPreset(id: 'lumaWipe', label: '亮度擦除'),
  TransitionThumbnailPreset(id: 'push', label: '推拉'),
  TransitionThumbnailPreset(id: 'slide', label: '滑动'),
  TransitionThumbnailPreset(id: 'wipe', label: '线性擦除'),
  TransitionThumbnailPreset(id: 'dipToColor', label: '闪黑'),
  TransitionThumbnailPreset(id: 'irisWipe', label: '光圈擦除'),
  TransitionThumbnailPreset(id: 'clockWipe', label: '时钟擦除'),
  TransitionThumbnailPreset(id: 'zoom', label: '缩放'),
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
        _errorText = '未选中片段，无法写入转场；工程未改动';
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
        '未准入转场类型；工程未改动',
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
    final hovered = _byId(_hoveredId);
    final reducedMotion = MotionLanguagePolicy.of(context).reducedMotion;

    return AnimatedBuilder(
      animation: _ticker,
      builder: (context, _) {
        final activeProgress = reducedMotion ? 0.5 : _ticker.value;
        final hoverStatus = hovered == null
            ? null
            : '预览：${hovered.label}（进度 ${(activeProgress * 100).round()}%）';

        return PresetThumbnailPreviewGrid<TransitionThumbnailPreset>(
          title: '转场预设网格（9 种已准入）',
          honestyLabel: '悬停动态预览 · 点击写入相邻切点',
          items: kTransitionThumbnailPresets,
          idOf: (p) => p.id,
          labelOf: (p) => p.label,
          cardKeyPrefix: TransitionPresetThumbnailGrid.cardKeyPrefix,
          selectedId: _selectedId,
          hoveredId: _hoveredId,
          onHoverChanged: _handleHoverChanged,
          onSelect: _applyTransition,
          hoverBarKey: TransitionPresetThumbnailGrid.hoverBarKey,
          hoverStatusText: hoverStatus,
          errorNoticeKey: TransitionPresetThumbnailGrid.errorNoticeKey,
          errorText: _errorText,
          statusBadgeKey: TransitionPresetThumbnailGrid.statusBadgeKey,
          thumbnailBuilder: (context, preset, isHovered) {
            return CustomPaint(
              painter: _TransitionThumbnailPainter(
                kind: preset.id,
                progress: isHovered ? activeProgress : 0.5,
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
  });

  final String kind;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    final rect = Offset.zero & size;
    const shotA = Color(EditingBayTokens.hairline);
    const shotB = Color(EditingBayTokens.accent);
    const canvasDark = Color(EditingBayTokens.canvas);
    const dividerColor = Color(EditingBayTokens.textPrimary);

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
            ..color = const Color(EditingBayTokens.statusWarn)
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
      oldDelegate.kind != kind || oldDelegate.progress != progress;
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
    label: '卡拉 OK',
    subtitle: '逐字高亮',
  ),
  CaptionThumbnailPreset(
    id: 'bounce',
    label: '弹跳强调',
    subtitle: '当前词放大',
  ),
  CaptionThumbnailPreset(
    id: 'typewriter',
    label: '打字机',
    subtitle: '逐字显现',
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

  List<String> _sampleWords() {
    final raw = widget.controller.text('primaryText', '').trim();
    if (raw.isEmpty) {
      return const ['示例', '字幕', '预览'];
    }
    final parts = raw.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (parts.length >= 2) {
      return parts.take(3).toList();
    }
    return [raw.length > 4 ? raw.substring(0, 4) : raw, '字幕', '预览'];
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
    final c = widget.controller;
    final currentStyle = c.text('captionStyle', 'karaoke');
    final reducedMotion = MotionLanguagePolicy.of(context).reducedMotion;
    final words = _sampleWords();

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
        final hoverStatus = hovered == null
            ? null
            : '样式预览：${hovered.label}（${hovered.subtitle}）';

        return PresetThumbnailPreviewGrid<CaptionThumbnailPreset>(
          title: '动态花字预设网格',
          honestyLabel: '仅样式预览，外挂字幕不烧录',
          items: kCaptionThumbnailPresets,
          idOf: (p) => p.id,
          labelOf: (p) => p.label,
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
              color: const Color(EditingBayTokens.canvas),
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
                                    ? const Color(EditingBayTokens.statusWarn)
                                    : const Color(EditingBayTokens.textPrimary),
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
