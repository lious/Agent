/// Named easing presets and their default cubic-bezier handles.
/// Web-safe: this library does not import the dart IO library.
library;

import 'keyframe_exceptions.dart';
import 'keyframe_handle.dart';

/// Seven easing presets used by a keyframe segment.
///
/// Wire keys are the enum names (`linear`, `hold`, `easeIn`, `easeOut`,
/// `easeInOut`, `overshoot`, `customCubicBezier`).
enum KeyframeEasingPreset {
  /// Straight unit ramp. Default handles `(0, 0)` / `(1, 1)`.
  linear,

  /// Step hold: the left value is kept on `[t0, t1)` and jumps to the
  /// right value at `t1`. The unit-curve derivative is identically `0`.
  hold,

  /// Ease-in. Default handles `(0.42, 0.0)` / `(1.0, 1.0)`.
  easeIn,

  /// Ease-out. Default handles `(0.0, 0.0)` / `(0.58, 1.0)`.
  easeOut,

  /// Ease-in-out. Default handles `(0.42, 0.0)` / `(0.58, 1.0)`.
  easeInOut,

  /// Classic overshoot. Default handles `(0.34, 1.56)` / `(0.64, 1.0)`.
  /// The `y` coordinate is allowed to exceed `1.0`.
  overshoot,

  /// Caller-supplied handle pair. Defaults to the linear handles
  /// `(0, 0)` / `(1, 1)` when a keyframe omits them.
  customCubicBezier;

  /// Stable JSON / wire token.
  String get wireName => name;

  /// Default outgoing handle (`P1`) for this preset.
  KeyframeHandle get defaultOutHandle => switch (this) {
    KeyframeEasingPreset.linear ||
    KeyframeEasingPreset.hold ||
    KeyframeEasingPreset.customCubicBezier ||
    KeyframeEasingPreset.easeOut => KeyframeHandle.strict(0.0, 0.0),
    KeyframeEasingPreset.easeIn ||
    KeyframeEasingPreset.easeInOut => KeyframeHandle.strict(0.42, 0.0),
    KeyframeEasingPreset.overshoot => KeyframeHandle.strict(0.34, 1.56),
  };

  /// Default incoming handle (`P2`) for this preset.
  KeyframeHandle get defaultInHandle => switch (this) {
    KeyframeEasingPreset.linear ||
    KeyframeEasingPreset.hold ||
    KeyframeEasingPreset.customCubicBezier ||
    KeyframeEasingPreset.easeIn => KeyframeHandle.strict(1.0, 1.0),
    KeyframeEasingPreset.easeOut ||
    KeyframeEasingPreset.easeInOut => KeyframeHandle.strict(0.58, 1.0),
    KeyframeEasingPreset.overshoot => KeyframeHandle.strict(0.64, 1.0),
  };

  /// Parses a wire token and rejects unknown values.
  static KeyframeEasingPreset fromWire(String raw) {
    for (final value in KeyframeEasingPreset.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw KeyframeCurveException(
      KeyframeErrorCode.invalidField,
      'Unknown KeyframeEasingPreset: $raw',
    );
  }

  /// Parses a required JSON string field as a preset.
  static KeyframeEasingPreset fromJson(Object? json) {
    if (json is! String) {
      throw KeyframeCurveException(
        json == null
            ? KeyframeErrorCode.missingField
            : KeyframeErrorCode.invalidJson,
        'Field "easing" must be a string wire key',
      );
    }
    return fromWire(json);
  }
}
