/// Barrel and chrome-motion helpers for the live preview system.
/// This library does not import dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';

export 'keyframe_curve_mini_graph.dart';
export 'live_caption_overlay.dart';
export 'live_filter_preview.dart';
export 'live_preview_math.dart';
export 'live_transition_preview.dart';

/// Reduced-motion-safe switcher for workbench chrome (rail pages, tabs,
/// overlay layers). Duration collapses to [Duration.zero] when
/// `MediaQuery.disableAnimations` is set.
class WorkbenchChromeSwitcher extends StatelessWidget {
  const WorkbenchChromeSwitcher({
    super.key,
    required this.switchKey,
    required this.child,
    this.emphasis = false,
  });

  final Object switchKey;
  final Widget child;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final policy = MotionLanguagePolicy.of(context);
    return AnimatedSwitcher(
      duration: emphasis
          ? policy.chromeEmphasisDuration
          : policy.chromeFeedbackDuration,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: KeyedSubtree(key: ValueKey(switchKey), child: child),
    );
  }
}

/// A brief scale pulse when [serial] increments (keyframe add/remove
/// or playhead step). Duration is zero under reduced motion.
class WorkbenchPulse extends StatelessWidget {
  const WorkbenchPulse({
    super.key,
    required this.serial,
    required this.child,
    this.emphasis = false,
  });

  final int serial;
  final Widget child;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final policy = MotionLanguagePolicy.of(context);
    return AnimatedScale(
      key: ValueKey(serial),
      scale: 1,
      duration: emphasis
          ? policy.chromeEmphasisDuration
          : policy.chromeFeedbackDuration,
      curve: Curves.easeOut,
      child: child,
    );
  }
}
