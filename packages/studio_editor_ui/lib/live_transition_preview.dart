/// Live dissolve and incomingLuma transition process preview.
/// This library is Web-safe with no native platform I/O dependencies.
/// Unadmitted techniques are refused with MOTION_TECHNIQUE_UNSUPPORTED
/// and never fall back to dissolve.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/live_preview_math.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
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

  Widget _sectionCard({required Key key, required Widget child}) {
    return Material(
      key: key,
      color: const Color(EditingBayTokens.surfaceRaised),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      ),
      child: Padding(padding: const EdgeInsets.all(10), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kind = controller.effectiveTransitionKind;
    final progress = controller.effectiveTransitionProgress.clamp(0.0, 1.0);
    final softness = controller.lumaSoftness.clamp(0.001, 0.5);
    final buttonStyle = TextButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      foregroundColor: const Color(EditingBayTokens.textPrimary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      ),
    );
    final primaryButtonStyle = TextButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      backgroundColor: const Color(EditingBayTokens.accent),
      foregroundColor: const Color(EditingBayTokens.onAccent),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
    );

    return Material(
      key: const Key('live-transition-controls-panel'),
      color: const Color(EditingBayTokens.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const EditingBaySectionTitle('Live transition preview'),
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Material(
                key: const Key('live-transition-honesty-badge'),
                color: const Color(EditingBayTokens.surfaceRaised),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  side: const BorderSide(
                    color: Color(EditingBayTokens.statusInfo),
                  ),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text(
                    '仅限已准入叠化与亮度转场实时预览；未准入技法显式拒绝且不回退。',
                    style: TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _sectionCard(
              key: const Key('live-transition-kind-card'),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('live-transition-kind-dissolve'),
                    label: const Text('Live dissolve'),
                    selected: kind == AdmittedTransitionKind.dissolve,
                    onSelected: (_) => controller.setPreviewTransitionKind(
                      AdmittedTransitionKind.dissolve,
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    visualDensity: VisualDensity.standard,
                    selectedColor: const Color(EditingBayTokens.accent),
                    backgroundColor: const Color(EditingBayTokens.surface),
                    side: const BorderSide(
                      color: Color(EditingBayTokens.hairline),
                    ),
                    labelStyle: TextStyle(
                      color: Color(
                        kind == AdmittedTransitionKind.dissolve
                            ? EditingBayTokens.onAccent
                            : EditingBayTokens.textPrimary,
                      ),
                    ),
                  ),
                  ChoiceChip(
                    key: const Key('live-transition-kind-incomingLuma'),
                    label: const Text('Live incomingLuma'),
                    selected: kind == AdmittedTransitionKind.incomingLuma,
                    onSelected: (_) => controller.setPreviewTransitionKind(
                      AdmittedTransitionKind.incomingLuma,
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    visualDensity: VisualDensity.standard,
                    selectedColor: const Color(EditingBayTokens.accent),
                    backgroundColor: const Color(EditingBayTokens.surface),
                    side: const BorderSide(
                      color: Color(EditingBayTokens.hairline),
                    ),
                    labelStyle: TextStyle(
                      color: Color(
                        kind == AdmittedTransitionKind.incomingLuma
                            ? EditingBayTokens.onAccent
                            : EditingBayTokens.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _sectionCard(
              key: const Key('live-transition-playback-card'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Progress',
                          style: TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        'p=${progress.toStringAsFixed(2)}',
                        key: const Key('live-transition-progress-label'),
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    key: const Key('live-transition-progress'),
                    value: progress,
                    min: 0,
                    max: 1,
                    activeColor: const Color(EditingBayTokens.accent),
                    inactiveColor: const Color(EditingBayTokens.hairline),
                    onChanged: controller.setTransitionProgress,
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        key: const Key('live-transition-play'),
                        style: primaryButtonStyle,
                        onPressed: () => controller.setTransitionPreviewPlaying(
                          !controller.transitionPreviewPlaying,
                        ),
                        child: Text(
                          controller.transitionPreviewPlaying
                              ? 'Pause'
                              : 'Play',
                        ),
                      ),
                      TextButton(
                        key: const Key('live-transition-reset'),
                        style: buttonStyle,
                        onPressed: controller.resetTransitionPreview,
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (kind == AdmittedTransitionKind.incomingLuma) ...[
              const SizedBox(height: 8),
              _sectionCard(
                key: const Key('live-transition-luma-card'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Softness',
                            style: TextStyle(
                              color: Color(EditingBayTokens.textPrimary),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          softness.toStringAsFixed(3),
                          key: const Key('live-transition-softness-label'),
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textSecondary),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      key: const Key('live-transition-softness'),
                      value: softness,
                      min: 0.001,
                      max: 0.5,
                      activeColor: const Color(EditingBayTokens.accent),
                      inactiveColor: const Color(EditingBayTokens.hairline),
                      onChanged: controller.setLumaSoftness,
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilterChip(
                          key: const Key('live-transition-invert'),
                          label: const Text('Invert luma'),
                          selected: controller.lumaInvert,
                          onSelected: controller.setLumaInvert,
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          visualDensity: VisualDensity.standard,
                          selectedColor: const Color(EditingBayTokens.accent),
                          backgroundColor: const Color(
                            EditingBayTokens.surface,
                          ),
                          side: const BorderSide(
                            color: Color(EditingBayTokens.hairline),
                          ),
                          labelStyle: TextStyle(
                            color: Color(
                              controller.lumaInvert
                                  ? EditingBayTokens.onAccent
                                  : EditingBayTokens.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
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
