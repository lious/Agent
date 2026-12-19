/// Center program monitor for the four-zone editing bay.
/// Product-shell program frames (Task 7 / S1) are hosted by
/// `program_compositor_monitor.dart` (`program-compositor-frame`), not
/// this schematic LUT/transition canvas.
/// This library does not import dart:io.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_live_preview.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

class WorkbenchProgramMonitor extends StatelessWidget {
  const WorkbenchProgramMonitor({super.key, required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highContrast = EditingBayTokens.looksLikeHighContrast(theme);
    final canvas = highContrast
        ? theme.colorScheme.surface
        : const Color(EditingBayTokens.canvas);
    return LiveTransitionPreviewTicker(
      controller: controller,
      child: Material(
        key: const Key('workbench-program-monitor'),
        color: canvas,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Center(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: controller.aspect.value,
                            child: Transform.scale(
                              scale: controller.monitorZoom,
                              child: _Frame(
                                controller: controller,
                                highContrast: highContrast,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            _LiveMonitorStrip(controller: controller),
            _MonitorTransport(controller: controller),
          ],
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.controller, required this.highContrast});

  final StudioWorkbenchController controller;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fill = highContrast
        ? theme.colorScheme.surface
        : const Color(EditingBayTokens.surface);
    final frame = controller.evaluatedFrame;
    final showTransition = controller.showTransitionLayer;
    final alignment = Alignment(
      ((frame.anchorX - 0.5) * 2).clamp(-1.0, 1.0),
      ((frame.anchorY - 0.5) * 2).clamp(-1.0, 1.0),
    );
    final program = WorkbenchChromeSwitcher(
      switchKey: showTransition ? 'transition' : 'filter',
      child: showTransition
          ? LiveTransitionPreviewCanvas(
              technique: controller.effectiveTransitionKind.id,
              progress: controller.effectiveTransitionProgress,
              softness: controller.lumaSoftness,
              invert: controller.lumaInvert,
            )
          : LiveFilterPreviewCanvas(
              lut: controller.effectiveLut,
              strength: controller.filterStrength,
              split: controller.splitCompare,
              compareOriginal: controller.compareOriginal,
            ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: theme.dividerColor),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Transform.translate(
                offset: Offset(frame.translateX, frame.translateY),
                child: Transform.rotate(
                  angle: frame.rotationDeg * math.pi / 180,
                  alignment: alignment,
                  child: Transform.scale(
                    scaleX: frame.scaleX,
                    scaleY: frame.scaleY,
                    alignment: alignment,
                    child: Opacity(opacity: frame.opacity, child: program),
                  ),
                ),
              ),
            ),
          ),
          if (controller.captionOverlayVisible &&
              controller.liveCaptionStyle != null)
            LiveCaptionOverlay(
              style: controller.liveCaptionStyle!,
              text: controller.captionPreviewText,
              audit: auditCaptionStyle(controller.liveCaptionStyle!),
            ),
          if (controller.actionSafe)
            const _SafeGuide(keyName: 'workbench-safe-action-guide', inset: 0.05),
          if (controller.titleSafe)
            const _SafeGuide(keyName: 'workbench-safe-title-guide', inset: 0.10),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                controller.overlayLabel,
                key: const Key('workbench-monitor-overlay'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          Positioned(
            left: 8,
            top: 8,
            bottom: 32,
            child: LiveGainMeter(gainDb: frame.gainDb),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Text(
              'Local preview',
              style: theme.textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveMonitorStrip extends StatelessWidget {
  const _LiveMonitorStrip({required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final layer in WorkbenchLiveMonitorLayer.values)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ChoiceChip(
                    key: Key(layer.keyName),
                    label: Text('Live ${layer.label}'),
                    selected: controller.monitorLayer == layer,
                    onSelected: (_) => controller.setMonitorLayer(layer),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              Text(
                StudioWorkbenchController.livePreviewHonestyCopy,
                key: const Key('live-preview-honesty-monitor'),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SafeGuide extends StatelessWidget {
  const _SafeGuide({required this.keyName, required this.inset});

  final String keyName;
  final double inset;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: CustomPaint(
        key: Key(keyName),
        painter: _GuidePainter(
          inset: inset,
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}

class _GuidePainter extends CustomPainter {
  const _GuidePainter({required this.inset, required this.color});

  final double inset;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      size.width * inset,
      size.height * inset,
      size.width * (1 - inset),
      size.height * (1 - inset),
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _GuidePainter oldDelegate) =>
      oldDelegate.inset != inset || oldDelegate.color != color;
}

class _MonitorTransport extends StatelessWidget {
  const _MonitorTransport({required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _Btn(
                keyName: 'workbench-frame-back',
                icon: Icons.skip_previous,
                tooltip: 'Previous frame',
                onPressed: () {
                  controller.stopPlaying();
                  controller.stepFrame(-1);
                },
              ),
              _Btn(
                keyName: 'workbench-play',
                icon: controller.playing
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
                tooltip: controller.playing
                    ? 'Pause local preview'
                    : 'Play local preview',
                onPressed: controller.togglePlaying,
              ),
              _Btn(
                keyName: 'workbench-frame-forward',
                icon: Icons.skip_next,
                tooltip: 'Next frame',
                onPressed: () {
                  controller.stopPlaying();
                  controller.stepFrame(1);
                },
              ),
              const SizedBox(width: 16),
              WorkbenchPulse(
                serial: controller.playheadStepSerial,
                child: Text(
                  controller.timecode,
                  key: const Key('workbench-timecode'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontFamily: 'monospace',
                    fontFeatures: const [FontFeature.tabularFigures()],
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              for (final aspect in WorkbenchAspectRatio.values)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ChoiceChip(
                    key: Key(aspect.keyName),
                    label: Text(aspect.label),
                    selected: controller.aspect == aspect,
                    onSelected: (_) => controller.setAspect(aspect),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              FilterChip(
                key: const Key('workbench-safe-title'),
                label: const Text('Title safe'),
                selected: controller.titleSafe,
                onSelected: controller.setTitleSafe,
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 4),
              FilterChip(
                key: const Key('workbench-safe-action'),
                label: const Text('Action safe'),
                selected: controller.actionSafe,
                onSelected: controller.setActionSafe,
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 12),
              Text(
                '${(controller.monitorZoom * 100).round()}%',
                key: const Key('workbench-monitor-zoom-label'),
              ),
              SizedBox(
                width: 120,
                child: Slider(
                  key: const Key('workbench-monitor-zoom'),
                  value: controller.monitorZoom,
                  min: 0.25,
                  max: 4,
                  onChanged: controller.setMonitorZoom,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  const _Btn({
    required this.keyName,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final String keyName;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: minTouchLogicalPx,
        minHeight: minTouchLogicalPx,
      ),
      child: IconButton(
        key: Key(keyName),
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }
}
