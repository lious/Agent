/// Live `.cube` LUT split-compare monitor canvas.
/// This library does not import dart:io.
library;

import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/live_preview_math.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_prefab_assets/lut_cube.dart';

/// Deterministic CustomPainter LUT preview of the official reference
/// chart, mixed with [CubeLut] trilinear samples.
class LiveFilterPreviewCanvas extends StatelessWidget {
  const LiveFilterPreviewCanvas({
    super.key,
    required this.lut,
    this.strength = 1,
    this.split = 0.5,
    this.compareOriginal = false,
    this.sampleWidth = 96,
    this.sampleHeight = 54,
  });

  final CubeLut lut;
  final double strength, split;
  final bool compareOriginal;
  final int sampleWidth, sampleHeight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      key: const Key('live-filter-preview-canvas'),
      painter: LiveFilterPreviewPainter(
        lut: lut,
        strength: strength,
        split: split,
        compareOriginal: compareOriginal,
        sampleWidth: sampleWidth,
        sampleHeight: sampleHeight,
        splitLineColor: Color(EditingBayPalette.of(context).textPrimary),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class LiveFilterPreviewPainter extends CustomPainter {
  LiveFilterPreviewPainter({
    required this.lut,
    required this.strength,
    required this.split,
    required this.compareOriginal,
    required this.sampleWidth,
    required this.sampleHeight,
    Color? splitLineColor,
  }) : splitLineColor =
           splitLineColor ?? Color(EditingBayPalette.resolve(skinMode: EditingBaySkinMode.darkPro, accentPreset: EditingBayAccentPreset.iceBlue).textPrimary);

  final CubeLut lut;
  final double strength, split;
  final bool compareOriginal;
  final int sampleWidth, sampleHeight;
  final Color splitLineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final width = sampleWidth < 1 ? 1 : sampleWidth;
    final height = sampleHeight < 1 ? 1 : sampleHeight;
    final pixels = renderLutPreviewArgb(
      width: width,
      height: height,
      lut: lut,
      strength: strength,
      split: split,
      compareOriginal: compareOriginal,
    );
    final cellW = size.width / width;
    final cellH = size.height / height;
    final paint = Paint()..style = PaintingStyle.fill;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        paint.color = Color(pixels[y * width + x]);
        canvas.drawRect(
          Rect.fromLTWH(x * cellW, y * cellH, cellW + 0.5, cellH + 0.5),
          paint,
        );
      }
    }
    if (!compareOriginal && split > 0 && split < 1) {
      final x = (split.clamp(0.0, 1.0) * size.width).toDouble();
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = splitLineColor
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant LiveFilterPreviewPainter oldDelegate) =>
      oldDelegate.lut != lut ||
      oldDelegate.strength != strength ||
      oldDelegate.split != split ||
      oldDelegate.compareOriginal != compareOriginal ||
      oldDelegate.sampleWidth != sampleWidth ||
      oldDelegate.sampleHeight != sampleHeight ||
      oldDelegate.splitLineColor != splitLineColor;
}

/// Strength, split-wipe, compare-original, and LUT identity controls.
class LiveFilterPreviewControls extends StatelessWidget {
  const LiveFilterPreviewControls({super.key, required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final policy = MotionLanguagePolicy.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Live filter preview'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            controller.liveLutLabel == null
                ? 'Reference chart · identity LUT'
                : 'LUT ${controller.liveLutLabel}',
            key: const Key('live-filter-lut-label'),
          ),
        ),
        _LabeledSlider(
          keyName: 'live-filter-strength',
          label: 'Filter strength',
          value: controller.filterStrength,
          display: '${(controller.filterStrength * 100).round()}%',
          onChanged: controller.setFilterStrength,
        ),
        _LabeledSlider(
          keyName: 'live-filter-split',
          label: 'Before / after split',
          value: controller.splitCompare,
          display: '${(controller.splitCompare * 100).round()}%',
          onChanged: controller.setSplitCompare,
        ),
        FilterChip(
          key: const Key('live-filter-compare-original'),
          label: const Text('Compare original'),
          selected: controller.compareOriginal,
          onSelected: controller.setCompareOriginal,
          visualDensity: VisualDensity.compact,
        ),
        AnimatedContainer(
          duration: policy.chromeEmphasisDuration,
          curve: Curves.easeOut,
          margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            border: Border.all(
              color: Theme.of(context).colorScheme.primary.withValues(
                alpha: controller.liveLut == null ? 0.2 : 0.8,
              ),
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            StudioWorkbenchController.livePreviewHonestyCopy,
            key: const Key('live-preview-honesty'),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.keyName,
    required this.label,
    required this.value,
    required this.display,
    required this.onChanged,
  });

  final String keyName, label, display;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(display, key: Key('$keyName-label')),
            ],
          ),
          Slider(
            key: Key(keyName),
            value: value.clamp(0.0, 1.0),
            min: 0,
            max: 1,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
