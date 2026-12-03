/// Live dissolve and incomingLuma transition process preview.
/// This library does not import dart:io. Unadmitted techniques are
/// refused with MOTION_TECHNIQUE_UNSUPPORTED and never fall back to
/// dissolve.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/live_preview_math.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';

class LiveTransitionPreviewCanvas extends StatelessWidget {
  const LiveTransitionPreviewCanvas({
    super.key,
    required this.technique,
    required this.progress,
    this.softness = 0.1,
    this.invert = false,
    this.sampleWidth = 96,
    this.sampleHeight = 54,
  });

  final String technique;
  final double progress, softness;
  final bool invert;
  final int sampleWidth, sampleHeight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      key: const Key('live-transition-preview-canvas'),
      painter: LiveTransitionPreviewPainter(
        technique: technique,
        progress: progress,
        softness: softness,
        invert: invert,
        sampleWidth: sampleWidth,
        sampleHeight: sampleHeight,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class LiveTransitionPreviewPainter extends CustomPainter {
  LiveTransitionPreviewPainter({
    required this.technique,
    required this.progress,
    required this.softness,
    required this.invert,
    required this.sampleWidth,
    required this.sampleHeight,
  });

  final String technique;
  final double progress, softness;
  final bool invert;
  final int sampleWidth, sampleHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final width = sampleWidth < 1 ? 1 : sampleWidth;
    final height = sampleHeight < 1 ? 1 : sampleHeight;
    final pixels = renderTransitionPreviewArgb(
      technique: technique,
      width: width,
      height: height,
      p: progress,
      softness: softness,
      invert: invert,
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
  }

  @override
  bool shouldRepaint(covariant LiveTransitionPreviewPainter oldDelegate) =>
      oldDelegate.technique != technique ||
      oldDelegate.progress != progress ||
      oldDelegate.softness != softness ||
      oldDelegate.invert != invert ||
      oldDelegate.sampleWidth != sampleWidth ||
      oldDelegate.sampleHeight != sampleHeight;
}

class LiveTransitionPreviewControls extends StatelessWidget {
  const LiveTransitionPreviewControls({super.key, required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final kind = controller.effectiveTransitionKind;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Live transition preview'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Wrap(
            spacing: 4,
            children: [
              ChoiceChip(
                key: const Key('live-transition-kind-dissolve'),
                label: const Text('Live dissolve'),
                selected: kind == AdmittedTransitionKind.dissolve,
                onSelected: (_) => controller.setPreviewTransitionKind(
                  AdmittedTransitionKind.dissolve,
                ),
                visualDensity: VisualDensity.compact,
              ),
              ChoiceChip(
                key: const Key('live-transition-kind-incomingLuma'),
                label: const Text('Live incomingLuma'),
                selected: kind == AdmittedTransitionKind.incomingLuma,
                onSelected: (_) => controller.setPreviewTransitionKind(
                  AdmittedTransitionKind.incomingLuma,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Row(
            children: [
              const Expanded(child: Text('Progress')),
              Text(
                'p=${controller.effectiveTransitionProgress.toStringAsFixed(2)}',
                key: const Key('live-transition-progress-label'),
              ),
            ],
          ),
        ),
        Slider(
          key: const Key('live-transition-progress'),
          value: controller.effectiveTransitionProgress.clamp(0.0, 1.0),
          min: 0,
          max: 1,
          onChanged: controller.setTransitionProgress,
        ),
        Row(
          children: [
            TextButton(
              key: const Key('live-transition-play'),
              onPressed: () => controller.setTransitionPreviewPlaying(
                !controller.transitionPreviewPlaying,
              ),
              child: Text(
                controller.transitionPreviewPlaying ? 'Pause' : 'Play',
              ),
            ),
            TextButton(
              key: const Key('live-transition-reset'),
              onPressed: controller.resetTransitionPreview,
              child: const Text('Reset'),
            ),
          ],
        ),
        if (kind == AdmittedTransitionKind.incomingLuma) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
            child: Row(
              children: [
                const Expanded(child: Text('Softness')),
                Text(
                  controller.lumaSoftness.toStringAsFixed(3),
                  key: const Key('live-transition-softness-label'),
                ),
              ],
            ),
          ),
          Slider(
            key: const Key('live-transition-softness'),
            value: controller.lumaSoftness.clamp(0.001, 0.5),
            min: 0.001,
            max: 0.5,
            onChanged: controller.setLumaSoftness,
          ),
          FilterChip(
            key: const Key('live-transition-invert'),
            label: const Text('Invert luma'),
            selected: controller.lumaInvert,
            onSelected: controller.setLumaInvert,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ],
    );
  }
}

/// Advances [StudioWorkbenchController.transitionProgress] while play
/// is armed. This is program-motion preview, so it continues under
/// reduced motion; it never auto-starts.
class LiveTransitionPreviewTicker extends StatefulWidget {
  const LiveTransitionPreviewTicker({
    super.key,
    required this.controller,
    required this.child,
    this.period = const Duration(milliseconds: 800),
  });

  final StudioWorkbenchController controller;
  final Widget child;
  final Duration period;

  @override
  State<LiveTransitionPreviewTicker> createState() =>
      _LiveTransitionPreviewTickerState();
}

class _LiveTransitionPreviewTickerState
    extends State<LiveTransitionPreviewTicker>
    with SingleTickerProviderStateMixin {
  AnimationController? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(vsync: this, duration: widget.period)
      ..addListener(_onTick);
    widget.controller.addListener(_sync);
    _sync();
  }

  void _sync() {
    final playing = widget.controller.transitionPreviewPlaying;
    if (playing && _ticker?.isAnimating != true) {
      _ticker?.repeat();
    } else if (!playing && _ticker?.isAnimating == true) {
      _ticker?.stop();
    }
  }

  void _onTick() {
    if (!widget.controller.transitionPreviewPlaying) return;
    final delta = widget.period.inMilliseconds == 0
        ? 1.0
        : (1 / 60) / (widget.period.inMilliseconds / 1000);
    final next = widget.controller.transitionProgress + delta;
    if (next >= 1) {
      widget.controller.setTransitionProgress(1);
      widget.controller.setTransitionPreviewPlaying(false);
    } else {
      widget.controller.setTransitionProgress(next);
    }
  }

  @override
  void didUpdateWidget(covariant LiveTransitionPreviewTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
