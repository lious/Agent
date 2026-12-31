/// Visual language for already-admitted keyframes, transitions, and
/// reduced-motion-safe panel chrome feedback.
///
/// Admitted channels are opacity, transform2d, and clip gain keyframes,
/// plus dissolve and incomingLuma (lumaWipe) transitions. This library
/// does not invent edit algebra, render backends, maskWipe, assetLuma,
/// assetAlpha, colorBasic animation, NeRF/3DGS, or GPU FrameLease.
/// It does not import dart:io and can be used by Linux and Web.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

const motionTechniqueUnsupported = 'MOTION_TECHNIQUE_UNSUPPORTED';

/// Already-admitted interpolation. bezier and other curves are refused.
enum AdmittedKeyframeInterpolation {
  hold('hold', 'Hold'),
  linear('linear', 'Linear');

  const AdmittedKeyframeInterpolation(this.id, this.label);
  final String id;
  final String label;

  static AdmittedKeyframeInterpolation parse(String name) {
    return switch (name) {
      'hold' => AdmittedKeyframeInterpolation.hold,
      'linear' => AdmittedKeyframeInterpolation.linear,
      _ => throw StudioException(motionTechniqueUnsupported, name),
    };
  }
}

/// Already-admitted transform2d components. No other transform channel
/// is opened here.
enum Transform2dParam {
  translateX('translateX', 'Translate X', -200, 200),
  translateY('translateY', 'Translate Y', -200, 200),
  scaleX('scaleX', 'Scale X', 0.1, 4),
  scaleY('scaleY', 'Scale Y', 0.1, 4),
  rotationDeg('rotationDeg', 'Rotation', -180, 180),
  anchorX('anchorX', 'Anchor X', 0, 1),
  anchorY('anchorY', 'Anchor Y', 0, 1);

  const Transform2dParam(this.id, this.label, this.min, this.max);
  final String id;
  final String label;
  final double min, max;
}

/// Already-admitted keyframe channels. No other channel is opened here.
enum AdmittedKeyframeChannel {
  opacity('opacity', 'Opacity keyframe'),
  transform2d('transform2d', 'Transform 2D keyframe'),
  gain('gain', 'Clip gain keyframe');

  const AdmittedKeyframeChannel(this.id, this.label);
  final String id;
  final String label;
}

/// Already-admitted transition kinds. incomingLuma is lumaWipe only.
enum AdmittedTransitionKind {
  dissolve('dissolve', 'Dissolve'),
  incomingLuma('incomingLuma', 'Luma wipe (incomingLuma)');

  const AdmittedTransitionKind(this.id, this.label);
  final String id;
  final String label;
}

final class AdmittedKeyframeMark {
  const AdmittedKeyframeMark({
    required this.channel,
    required this.timeSeconds,
    required this.value,
    this.interpolation = AdmittedKeyframeInterpolation.linear,
    this.transformParam,
  });

  final AdmittedKeyframeChannel channel;
  final double timeSeconds;
  final double value;
  final AdmittedKeyframeInterpolation interpolation;
  final Transform2dParam? transformParam;

  /// Legacy marks that only store a single transform2d value are treated
  /// as scaleX (and, when no scaleY keys exist, as uniform scale).
  Transform2dParam get resolvedTransformParam =>
      transformParam ?? Transform2dParam.scaleX;
}

final class AdmittedTransitionMark {
  const AdmittedTransitionMark({
    required this.kind,
    required this.startSeconds,
    required this.endSeconds,
  });

  final AdmittedTransitionKind kind;
  final double startSeconds;
  final double endSeconds;
}

/// Chrome-animation policy. Reduced motion zeroes UI chrome duration but
/// must not strip authored program-motion marks from the lane.
final class MotionLanguagePolicy {
  const MotionLanguagePolicy({required this.reducedMotion});

  final bool reducedMotion;

  Duration get chromeFeedbackDuration => reducedMotion
      ? Duration.zero
      : const Duration(milliseconds: EditingBayTokens.chromeFeedbackMs);

  /// Slightly longer emphasis used for selection highlights. Still
  /// collapses to zero when animations are disabled.
  Duration get chromeEmphasisDuration => reducedMotion
      ? Duration.zero
      : const Duration(milliseconds: EditingBayTokens.chromeEmphasisMs);

  bool get retainProgramMotion => true;

  bool get autoplay => !reducedMotion;
  bool get flickerPreview => !reducedMotion;

  static MotionLanguagePolicy of(BuildContext context) {
    final disable = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return MotionLanguagePolicy(reducedMotion: disable);
  }

  static void refuseUnsupported(String technique) {
    throw StudioException(motionTechniqueUnsupported, technique);
  }

  static void admitOrThrow(String technique) {
    const admitted = {
      'opacity',
      'transform2d',
      'gain',
      'dissolve',
      'incomingLuma',
      'lumaWipe',
    };
    if (!admitted.contains(technique)) {
      refuseUnsupported(technique);
    }
  }
}

/// Color + shape + text legend so marks are not color-only (12D).
final class MotionLanguageLegend {
  const MotionLanguageLegend._();

  static int colorForChannel(
    AdmittedKeyframeChannel channel, {
    EditingBayPalette? palette,
  }) {
    final resolved =
        palette ??
        EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
    return switch (channel) {
      AdmittedKeyframeChannel.opacity => resolved.accent,
      AdmittedKeyframeChannel.transform2d => resolved.statusOk,
      AdmittedKeyframeChannel.gain => resolved.statusWarn,
    };
  }

  static int colorForTransition(
    AdmittedTransitionKind kind, {
    EditingBayPalette? palette,
  }) {
    final resolved =
        palette ??
        EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
    return switch (kind) {
      AdmittedTransitionKind.dissolve => resolved.statusInfo,
      AdmittedTransitionKind.incomingLuma => 0xFFD4A0FF,
    };
  }

  /// incomingLuma purple on the dark surface still needs AA text nearby;
  /// the legend always prints [AdmittedTransitionKind.label].
  static String shapeForChannel(AdmittedKeyframeChannel channel) =>
      switch (channel) {
        AdmittedKeyframeChannel.opacity => 'diamond',
        AdmittedKeyframeChannel.transform2d => 'square',
        AdmittedKeyframeChannel.gain => 'triangle',
      };

  static String shapeForTransition(AdmittedTransitionKind kind) =>
      switch (kind) {
        AdmittedTransitionKind.dissolve => 'crossfade-hatch',
        AdmittedTransitionKind.incomingLuma => 'threshold-bar',
      };
}

/// Reduced-motion-safe status / panel feedback. Duration is zero when
/// animations are disabled. A late result must not steal focus.
class EditingBayStatusFeedback extends StatelessWidget {
  const EditingBayStatusFeedback({
    super.key,
    required this.child,
    this.switchKey,
  });

  final Widget child;
  final Object? switchKey;

  @override
  Widget build(BuildContext context) {
    final policy = MotionLanguagePolicy.of(context);
    return AnimatedSwitcher(
      duration: policy.chromeFeedbackDuration,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: KeyedSubtree(
        key: ValueKey(switchKey ?? child.runtimeType),
        child: child,
      ),
    );
  }
}

/// Timeline / inspector visualization of admitted keyframes and
/// transitions. Program-motion marks stay visible under reduced motion.
class AdmittedMotionLane extends StatelessWidget {
  const AdmittedMotionLane({
    super.key,
    required this.startSeconds,
    required this.endSeconds,
    this.keyframes = const [],
    this.transitions = const [],
    this.height = 64,
  });

  final double startSeconds;
  final double endSeconds;
  final List<AdmittedKeyframeMark> keyframes;
  final List<AdmittedTransitionMark> transitions;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: _legendText(),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _MotionLanePainter(
                startSeconds: startSeconds,
                endSeconds: endSeconds,
                keyframes: keyframes,
                transitions: transitions,
                trackColor: theme.colorScheme.outline,
                background: theme.colorScheme.surface,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Text(_legendText(), style: theme.textTheme.bodySmall),
        ),
      ],
    );
  }

  static String _formatSeconds(double seconds) {
    if (seconds == seconds.roundToDouble()) {
      return '${seconds.toInt()}s';
    }
    return '${seconds}s';
  }

  String _legendText() {
    final keyParts = <String>[
      for (final mark in keyframes)
        '${mark.channel.label} (${MotionLanguageLegend.shapeForChannel(mark.channel)}) at ${_formatSeconds(mark.timeSeconds)}',
    ];
    final transParts = <String>[
      for (final mark in transitions)
        '${mark.kind.label} (${MotionLanguageLegend.shapeForTransition(mark.kind)}) ${_formatSeconds(mark.startSeconds)}–${_formatSeconds(mark.endSeconds)}',
    ];
    final body = [...keyParts, ...transParts].join('; ');
    return body.isEmpty ? 'No admitted keyframes or transitions' : body;
  }
}

class _MotionLanePainter extends CustomPainter {
  const _MotionLanePainter({
    required this.startSeconds,
    required this.endSeconds,
    required this.keyframes,
    required this.transitions,
    required this.trackColor,
    required this.background,
  });

  final double startSeconds;
  final double endSeconds;
  final List<AdmittedKeyframeMark> keyframes;
  final List<AdmittedTransitionMark> transitions;
  final Color trackColor;
  final Color background;

  double _x(double time, Size size) {
    final span = endSeconds - startSeconds;
    if (span <= 0) return 0;
    final t = ((time - startSeconds) / span).clamp(0.0, 1.0);
    return t * size.width;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    final axis = Paint()
      ..color = trackColor
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), axis);

    for (final transition in transitions) {
      final left = _x(transition.startSeconds, size);
      final right = _x(transition.endSeconds, size);
      final color = Color(
        MotionLanguageLegend.colorForTransition(transition.kind),
      ).withValues(alpha: 0.35);
      final rect = Rect.fromLTRB(left, mid - 14, right, mid + 14);
      if (transition.kind == AdmittedTransitionKind.dissolve) {
        final hatch = Paint()
          ..color = color
          ..strokeWidth = 1;
        canvas.drawRect(rect, Paint()..color = color.withValues(alpha: 0.2));
        for (var x = rect.left; x < rect.right; x += 4) {
          canvas.drawLine(
            Offset(x, rect.top),
            Offset(x + 8, rect.bottom),
            hatch,
          );
        }
      } else {
        canvas.drawRect(rect, Paint()..color = color);
        final bar = Paint()
          ..color = Color(
            MotionLanguageLegend.colorForTransition(transition.kind),
          )
          ..strokeWidth = 2;
        canvas.drawLine(
          Offset(rect.left, rect.top),
          Offset(rect.right, rect.top),
          bar,
        );
      }
    }

    for (final mark in keyframes) {
      final x = _x(mark.timeSeconds, size);
      final color = Color(MotionLanguageLegend.colorForChannel(mark.channel));
      final paint = Paint()..color = color;
      const r = 5.0;
      switch (MotionLanguageLegend.shapeForChannel(mark.channel)) {
        case 'diamond':
          final path = Path()
            ..moveTo(x, mid - r)
            ..lineTo(x + r, mid)
            ..lineTo(x, mid + r)
            ..lineTo(x - r, mid)
            ..close();
          canvas.drawPath(path, paint);
        case 'square':
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(x, mid),
              width: r * 2,
              height: r * 2,
            ),
            paint,
          );
        case 'triangle':
          final path = Path()
            ..moveTo(x, mid - r)
            ..lineTo(x + r, mid + r)
            ..lineTo(x - r, mid + r)
            ..close();
          canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MotionLanePainter oldDelegate) =>
      oldDelegate.startSeconds != startSeconds ||
      oldDelegate.endSeconds != endSeconds ||
      oldDelegate.keyframes != keyframes ||
      oldDelegate.transitions != transitions;
}
