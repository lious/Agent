/// Enumerations for the editorial xfade transition planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'edit_transition_exceptions.dart';

/// FFmpeg 7.1.5 `xfade` transition names, excluding `custom` (which
/// requires a caller-supplied `expr`).
///
/// The identifiers were taken from `/usr/bin/ffmpeg -h filter=xfade`
/// on FFmpeg 7.1.5-0+deb13u1. Unknown ids are rejected so the planner
/// cannot emit a transition the local binary does not implement.
enum EditTransitionXfade {
  /// Linear cross-dissolve (`fade`).
  fade('fade'),

  /// Wipe from the right edge toward the left.
  wipeleft('wipeleft'),

  /// Wipe from the left edge toward the right.
  wiperight('wiperight'),

  /// Wipe from the bottom edge upward.
  wipeup('wipeup'),

  /// Wipe from the top edge downward.
  wipedown('wipedown'),

  /// Slide the outgoing clip left; the incoming clip follows.
  slideleft('slideleft'),

  /// Slide the outgoing clip right; the incoming clip follows.
  slideright('slideright'),

  /// Slide the outgoing clip up; the incoming clip follows.
  slideup('slideup'),

  /// Slide the outgoing clip down; the incoming clip follows.
  slidedown('slidedown'),

  /// Circular crop transition.
  circlecrop('circlecrop'),

  /// Rectangular crop transition.
  rectcrop('rectcrop'),

  /// Distance transition.
  distance('distance'),

  /// Fade through black (`fadeblack`).
  fadeblack('fadeblack'),

  /// Fade through white (`fadewhite`).
  fadewhite('fadewhite'),

  /// Radial transition.
  radial('radial'),

  /// Smooth wipe from the right edge toward the left.
  smoothleft('smoothleft'),

  /// Smooth wipe from the left edge toward the right.
  smoothright('smoothright'),

  /// Smooth wipe from the bottom edge upward.
  smoothup('smoothup'),

  /// Smooth wipe from the top edge downward.
  smoothdown('smoothdown'),

  /// Circle-open transition.
  circleopen('circleopen'),

  /// Circle-close transition.
  circleclose('circleclose'),

  /// Vertical open transition.
  vertopen('vertopen'),

  /// Vertical close transition.
  vertclose('vertclose'),

  /// Horizontal open transition.
  horzopen('horzopen'),

  /// Horizontal close transition.
  horzclose('horzclose'),

  /// FFmpeg noise-style `dissolve` (distinct from a linear fade).
  dissolve('dissolve'),

  /// Pixelize transition.
  pixelize('pixelize'),

  /// Diagonal wipe from the top-left.
  diagtl('diagtl'),

  /// Diagonal wipe from the top-right.
  diagtr('diagtr'),

  /// Diagonal wipe from the bottom-left.
  diagbl('diagbl'),

  /// Diagonal wipe from the bottom-right.
  diagbr('diagbr'),

  /// Horizontal left slice.
  hlslice('hlslice'),

  /// Horizontal right slice.
  hrslice('hrslice'),

  /// Vertical up slice.
  vuslice('vuslice'),

  /// Vertical down slice.
  vdslice('vdslice'),

  /// Horizontal blur transition.
  hblur('hblur'),

  /// Fade through grayscale.
  fadegrays('fadegrays'),

  /// Wipe from the top-left corner.
  wipetl('wipetl'),

  /// Wipe from the top-right corner.
  wipetr('wipetr'),

  /// Wipe from the bottom-left corner.
  wipebl('wipebl'),

  /// Wipe from the bottom-right corner.
  wipebr('wipebr'),

  /// Horizontal squeeze.
  squeezeh('squeezeh'),

  /// Vertical squeeze.
  squeezev('squeezev'),

  /// Zoom-in transition.
  zoomin('zoomin'),

  /// Fast-easing fade (`fadefast`).
  fadefast('fadefast'),

  /// Slow-easing fade (`fadeslow`).
  fadeslow('fadeslow'),

  /// Horizontal left wind.
  hlwind('hlwind'),

  /// Horizontal right wind.
  hrwind('hrwind'),

  /// Vertical up wind.
  vuwind('vuwind'),

  /// Vertical down wind.
  vdwind('vdwind'),

  /// Cover from the right toward the left.
  coverleft('coverleft'),

  /// Cover from the left toward the right.
  coverright('coverright'),

  /// Cover from the bottom upward.
  coverup('coverup'),

  /// Cover from the top downward.
  coverdown('coverdown'),

  /// Reveal toward the left.
  revealleft('revealleft'),

  /// Reveal toward the right.
  revealright('revealright'),

  /// Reveal upward.
  revealup('revealup'),

  /// Reveal downward.
  revealdown('revealdown');

  /// Creates a transition with a stable FFmpeg wire [id].
  const EditTransitionXfade(this.id);

  /// FFmpeg `xfade=transition=` identifier.
  final String id;

  /// Parses a transition from its wire [id].
  static EditTransitionXfade fromId(String id) {
    for (final value in EditTransitionXfade.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw EditTransitionException(
      EditTransitionErrorCode.invalidField,
      'Unknown xfade transition: $id',
    );
  }
}

/// FFmpeg 7.1.5 `acrossfade` curve names (`curve1` / `curve2`).
///
/// Taken from `/usr/bin/ffmpeg -h filter=acrossfade` on FFmpeg
/// 7.1.5-0+deb13u1.
enum EditTransitionAudioCurve {
  /// No fade; keep the stream as-is.
  nofade('nofade'),

  /// Linear slope (`tri`).
  tri('tri'),

  /// Quarter of a sine wave.
  qsin('qsin'),

  /// Exponential sine wave.
  esin('esin'),

  /// Half of a sine wave (near equal-power).
  hsin('hsin'),

  /// Logarithmic.
  log('log'),

  /// Inverted parabola.
  ipar('ipar'),

  /// Quadratic.
  qua('qua'),

  /// Cubic.
  cub('cub'),

  /// Square root.
  squ('squ'),

  /// Cubic root.
  cbr('cbr'),

  /// Parabola.
  par('par'),

  /// Exponential.
  exp('exp'),

  /// Inverted quarter sine.
  iqsin('iqsin'),

  /// Inverted half sine.
  ihsin('ihsin'),

  /// Double-exponential seat.
  dese('dese'),

  /// Double-exponential sigmoid.
  desi('desi'),

  /// Logistic sigmoid.
  losi('losi'),

  /// Sine cardinal.
  sinc('sinc'),

  /// Inverted sine cardinal.
  isinc('isinc'),

  /// Quartic.
  quat('quat'),

  /// Quartic root.
  quatr('quatr'),

  /// Squared quarter sine.
  qsin2('qsin2'),

  /// Squared half sine.
  hsin2('hsin2');

  /// Creates a curve with a stable FFmpeg wire [id].
  const EditTransitionAudioCurve(this.id);

  /// FFmpeg `acrossfade` curve identifier.
  final String id;

  /// Parses a curve from its wire [id].
  static EditTransitionAudioCurve fromId(String id) {
    for (final value in EditTransitionAudioCurve.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw EditTransitionException(
      EditTransitionErrorCode.invalidField,
      'Unknown acrossfade curve: $id',
    );
  }
}

/// Whether the compiled graph is a short RGB preview or a full export.
enum EditTransitionOutputIntent {
  /// RGB preview (`rgb24`), optionally a single `select` frame.
  preview('preview'),

  /// Delivery graph ending in `yuv420p`.
  export('export');

  /// Creates an intent with a stable wire [id].
  const EditTransitionOutputIntent(this.id);

  /// Stable JSON / wire identifier.
  final String id;

  /// Parses an intent from its wire [id].
  static EditTransitionOutputIntent fromId(String id) {
    for (final value in EditTransitionOutputIntent.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw EditTransitionException(
      EditTransitionErrorCode.invalidField,
      'Unknown edit-transition output intent: $id',
    );
  }
}

/// Stable warning codes emitted when a plan is still producible.
enum EditTransitionWarningCode {
  /// Requested duration was shortened so every seam still fits.
  transitionShortened('transition_shortened'),

  /// The applied duration consumes an entire first/last clip or half
  /// of a middle clip.
  transitionConsumesEntireClip('transition_consumes_entire_clip');

  /// Creates a warning code with a stable wire [id].
  const EditTransitionWarningCode(this.id);

  /// Stable JSON / wire identifier.
  final String id;

  /// Parses a warning code from its wire [id].
  static EditTransitionWarningCode fromId(String id) {
    for (final value in EditTransitionWarningCode.values) {
      if (value.id == id) {
        return value;
      }
    }
    throw EditTransitionException(
      EditTransitionErrorCode.invalidField,
      'Unknown edit-transition warning code: $id',
    );
  }
}
