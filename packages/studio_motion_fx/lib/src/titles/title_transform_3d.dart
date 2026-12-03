/// 3D title transform with documented numeric guard-rails.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'title_exceptions.dart';
import 'title_json.dart';

/// Immutable 3D render transform for a title or a single glyph/word unit.
///
/// Guard-rails (applied by the default clamping constructor):
///
/// * [translateX], [translateY], [translateZ] ∈ `[-100.0, 100.0]`
///   (normalized / logical canvas units).
/// * [rotateXDeg], [rotateYDeg], [rotateZDeg] ∈ `[-360.0, 360.0]`.
/// * [perspectiveDepth] ∈ `[100.0, 10000.0]` (strictly positive, so a
///   perspective divide can never use a zero or negative depth).
/// * [scaleX], [scaleY] ∈ `[0.0, 10.0]`.
/// * [opacity] ∈ `[0.0, 1.0]`.
/// * [blurRadius] ∈ `[0.0, 100.0]`.
///
/// `NaN` and `±Infinity` are always rejected. Negative zero is folded
/// to `0.0`. Use [TitleTransform3D.strict] to reject out-of-range
/// values instead of clamping them.
final class TitleTransform3D {
  /// Default constructor: finite components are clamped into guard-rails.
  factory TitleTransform3D({
    double translateX = 0.0,
    double translateY = 0.0,
    double translateZ = 0.0,
    double rotateXDeg = 0.0,
    double rotateYDeg = 0.0,
    double rotateZDeg = 0.0,
    double perspectiveDepth = TitleTransform3D.defaultPerspectiveDepth,
    double scaleX = 1.0,
    double scaleY = 1.0,
    double opacity = 1.0,
    double blurRadius = 0.0,
  }) => TitleTransform3D.clamped(
    translateX: translateX,
    translateY: translateY,
    translateZ: translateZ,
    rotateXDeg: rotateXDeg,
    rotateYDeg: rotateYDeg,
    rotateZDeg: rotateZDeg,
    perspectiveDepth: perspectiveDepth,
    scaleX: scaleX,
    scaleY: scaleY,
    opacity: opacity,
    blurRadius: blurRadius,
  );

  /// Uniform-scale convenience constructor. [scale] is applied to both
  /// axes after guard-rail clamping.
  factory TitleTransform3D.uniform({
    double translateX = 0.0,
    double translateY = 0.0,
    double translateZ = 0.0,
    double rotateXDeg = 0.0,
    double rotateYDeg = 0.0,
    double rotateZDeg = 0.0,
    double perspectiveDepth = TitleTransform3D.defaultPerspectiveDepth,
    double scale = 1.0,
    double opacity = 1.0,
    double blurRadius = 0.0,
  }) => TitleTransform3D(
    translateX: translateX,
    translateY: translateY,
    translateZ: translateZ,
    rotateXDeg: rotateXDeg,
    rotateYDeg: rotateYDeg,
    rotateZDeg: rotateZDeg,
    perspectiveDepth: perspectiveDepth,
    scaleX: scale,
    scaleY: scale,
    opacity: opacity,
    blurRadius: blurRadius,
  );

  /// Clamps finite components into the documented guard-rails.
  factory TitleTransform3D.clamped({
    double translateX = 0.0,
    double translateY = 0.0,
    double translateZ = 0.0,
    double rotateXDeg = 0.0,
    double rotateYDeg = 0.0,
    double rotateZDeg = 0.0,
    double perspectiveDepth = TitleTransform3D.defaultPerspectiveDepth,
    double scaleX = 1.0,
    double scaleY = 1.0,
    double opacity = 1.0,
    double blurRadius = 0.0,
  }) {
    return TitleTransform3D._(
      translateX: _clampComponent(
        translateX,
        'translateX',
        minTranslate,
        maxTranslate,
      ),
      translateY: _clampComponent(
        translateY,
        'translateY',
        minTranslate,
        maxTranslate,
      ),
      translateZ: _clampComponent(
        translateZ,
        'translateZ',
        minTranslate,
        maxTranslate,
      ),
      rotateXDeg: _clampComponent(
        rotateXDeg,
        'rotateXDeg',
        minRotationDeg,
        maxRotationDeg,
      ),
      rotateYDeg: _clampComponent(
        rotateYDeg,
        'rotateYDeg',
        minRotationDeg,
        maxRotationDeg,
      ),
      rotateZDeg: _clampComponent(
        rotateZDeg,
        'rotateZDeg',
        minRotationDeg,
        maxRotationDeg,
      ),
      perspectiveDepth: _clampComponent(
        perspectiveDepth,
        'perspectiveDepth',
        minPerspectiveDepth,
        maxPerspectiveDepth,
      ),
      scaleX: _clampComponent(scaleX, 'scaleX', minScale, maxScale),
      scaleY: _clampComponent(scaleY, 'scaleY', minScale, maxScale),
      opacity: _clampComponent(opacity, 'opacity', minOpacity, maxOpacity),
      blurRadius: _clampComponent(
        blurRadius,
        'blurRadius',
        minBlurRadius,
        maxBlurRadius,
      ),
    );
  }

  /// Rejects a non-finite or out-of-range component instead of clamping.
  factory TitleTransform3D.strict({
    double translateX = 0.0,
    double translateY = 0.0,
    double translateZ = 0.0,
    double rotateXDeg = 0.0,
    double rotateYDeg = 0.0,
    double rotateZDeg = 0.0,
    double perspectiveDepth = TitleTransform3D.defaultPerspectiveDepth,
    double scaleX = 1.0,
    double scaleY = 1.0,
    double opacity = 1.0,
    double blurRadius = 0.0,
  }) {
    return TitleTransform3D._(
      translateX: _requireComponent(
        translateX,
        'translateX',
        minTranslate,
        maxTranslate,
      ),
      translateY: _requireComponent(
        translateY,
        'translateY',
        minTranslate,
        maxTranslate,
      ),
      translateZ: _requireComponent(
        translateZ,
        'translateZ',
        minTranslate,
        maxTranslate,
      ),
      rotateXDeg: _requireComponent(
        rotateXDeg,
        'rotateXDeg',
        minRotationDeg,
        maxRotationDeg,
      ),
      rotateYDeg: _requireComponent(
        rotateYDeg,
        'rotateYDeg',
        minRotationDeg,
        maxRotationDeg,
      ),
      rotateZDeg: _requireComponent(
        rotateZDeg,
        'rotateZDeg',
        minRotationDeg,
        maxRotationDeg,
      ),
      perspectiveDepth: _requireComponent(
        perspectiveDepth,
        'perspectiveDepth',
        minPerspectiveDepth,
        maxPerspectiveDepth,
      ),
      scaleX: _requireComponent(scaleX, 'scaleX', minScale, maxScale),
      scaleY: _requireComponent(scaleY, 'scaleY', minScale, maxScale),
      opacity: _requireComponent(opacity, 'opacity', minOpacity, maxOpacity),
      blurRadius: _requireComponent(
        blurRadius,
        'blurRadius',
        minBlurRadius,
        maxBlurRadius,
      ),
    );
  }

  const TitleTransform3D._({
    required this.translateX,
    required this.translateY,
    required this.translateZ,
    required this.rotateXDeg,
    required this.rotateYDeg,
    required this.rotateZDeg,
    required this.perspectiveDepth,
    required this.scaleX,
    required this.scaleY,
    required this.opacity,
    required this.blurRadius,
  });

  /// Rest pose: no translation or rotation, unit scale, full opacity,
  /// no blur, and [defaultPerspectiveDepth].
  static const identity = TitleTransform3D._(
    translateX: 0.0,
    translateY: 0.0,
    translateZ: 0.0,
    rotateXDeg: 0.0,
    rotateYDeg: 0.0,
    rotateZDeg: 0.0,
    perspectiveDepth: defaultPerspectiveDepth,
    scaleX: 1.0,
    scaleY: 1.0,
    opacity: 1.0,
    blurRadius: 0.0,
  );

  /// Lower bound for translation components.
  static const minTranslate = -100.0;

  /// Upper bound for translation components.
  static const maxTranslate = 100.0;

  /// Lower bound for rotation components, in degrees.
  static const minRotationDeg = -360.0;

  /// Upper bound for rotation components, in degrees.
  static const maxRotationDeg = 360.0;

  /// Minimum (most dramatic / closest) perspective depth.
  static const minPerspectiveDepth = 100.0;

  /// Maximum (flattest / farthest) perspective depth.
  static const maxPerspectiveDepth = 10000.0;

  /// Default rest-pose perspective depth.
  static const defaultPerspectiveDepth = 1000.0;

  /// Minimum scale (inclusive; 0 is a valid fully-collapsed scale).
  static const minScale = 0.0;

  /// Maximum scale.
  static const maxScale = 10.0;

  /// Minimum opacity.
  static const minOpacity = 0.0;

  /// Maximum opacity.
  static const maxOpacity = 1.0;

  /// Minimum blur radius.
  static const minBlurRadius = 0.0;

  /// Maximum blur radius.
  static const maxBlurRadius = 100.0;

  /// Normalized / logical X translation.
  final double translateX;

  /// Normalized / logical Y translation (positive is downward).
  final double translateY;

  /// Normalized / logical Z translation (positive is toward the camera).
  final double translateZ;

  /// Rotation about the X axis, in degrees.
  final double rotateXDeg;

  /// Rotation about the Y axis, in degrees.
  final double rotateYDeg;

  /// Rotation about the Z axis, in degrees.
  final double rotateZDeg;

  /// Perspective depth. Always in `[100.0, 10000.0]`.
  final double perspectiveDepth;

  /// Horizontal scale. Always in `[0.0, 10.0]`.
  final double scaleX;

  /// Vertical scale. Always in `[0.0, 10.0]`.
  final double scaleY;

  /// Opacity. Always in `[0.0, 1.0]`.
  final double opacity;

  /// Blur radius. Always in `[0.0, 100.0]`.
  final double blurRadius;

  /// Convenience average of [scaleX] and [scaleY]. Equals either axis
  /// when the scale is uniform.
  double get scale => (scaleX + scaleY) / 2.0;

  /// Whether [scaleX] and [scaleY] are exactly equal.
  bool get isUniformScale => scaleX == scaleY;

  /// Linearly interpolates toward [other] by [t], clamped to `[0, 1]`.
  ///
  /// The result is constructed through the default clamping constructor
  /// so every component stays on its guard-rail.
  TitleTransform3D lerp(TitleTransform3D other, double t) {
    final u = _clamp01(canonicalDouble(t, 't'));
    return TitleTransform3D(
      translateX: _lerp(translateX, other.translateX, u),
      translateY: _lerp(translateY, other.translateY, u),
      translateZ: _lerp(translateZ, other.translateZ, u),
      rotateXDeg: _lerp(rotateXDeg, other.rotateXDeg, u),
      rotateYDeg: _lerp(rotateYDeg, other.rotateYDeg, u),
      rotateZDeg: _lerp(rotateZDeg, other.rotateZDeg, u),
      perspectiveDepth: _lerp(perspectiveDepth, other.perspectiveDepth, u),
      scaleX: _lerp(scaleX, other.scaleX, u),
      scaleY: _lerp(scaleY, other.scaleY, u),
      opacity: _lerp(opacity, other.opacity, u),
      blurRadius: _lerp(blurRadius, other.blurRadius, u),
    );
  }

  /// Returns a copy with the provided fields replaced (then re-clamped).
  TitleTransform3D copyWith({
    double? translateX,
    double? translateY,
    double? translateZ,
    double? rotateXDeg,
    double? rotateYDeg,
    double? rotateZDeg,
    double? perspectiveDepth,
    double? scaleX,
    double? scaleY,
    double? opacity,
    double? blurRadius,
  }) {
    return TitleTransform3D(
      translateX: translateX ?? this.translateX,
      translateY: translateY ?? this.translateY,
      translateZ: translateZ ?? this.translateZ,
      rotateXDeg: rotateXDeg ?? this.rotateXDeg,
      rotateYDeg: rotateYDeg ?? this.rotateYDeg,
      rotateZDeg: rotateZDeg ?? this.rotateZDeg,
      perspectiveDepth: perspectiveDepth ?? this.perspectiveDepth,
      scaleX: scaleX ?? this.scaleX,
      scaleY: scaleY ?? this.scaleY,
      opacity: opacity ?? this.opacity,
      blurRadius: blurRadius ?? this.blurRadius,
    );
  }

  /// Canonical JSON object. Keys are emitted in a stable documented
  /// order here; [toCanonicalJson] re-sorts them lexicographically.
  Map<String, dynamic> toJson() => {
    'blurRadius': blurRadius,
    'opacity': opacity,
    'perspectiveDepth': perspectiveDepth,
    'rotateXDeg': rotateXDeg,
    'rotateYDeg': rotateYDeg,
    'rotateZDeg': rotateZDeg,
    'scaleX': scaleX,
    'scaleY': scaleY,
    'translateX': translateX,
    'translateY': translateY,
    'translateZ': translateZ,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a transform object, clamping finite out-of-range values.
  factory TitleTransform3D.fromJson(Object? json) {
    final map = requireObject(json, 'transform');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw KineticTitleException(
        KineticTitleErrorCode.invalidField,
        'Unsupported transform version: $version',
      );
    }
    return TitleTransform3D(
      translateX: requireFinite(requireField(map, 'translateX'), 'translateX'),
      translateY: requireFinite(requireField(map, 'translateY'), 'translateY'),
      translateZ: requireFinite(requireField(map, 'translateZ'), 'translateZ'),
      rotateXDeg: requireFinite(requireField(map, 'rotateXDeg'), 'rotateXDeg'),
      rotateYDeg: requireFinite(requireField(map, 'rotateYDeg'), 'rotateYDeg'),
      rotateZDeg: requireFinite(requireField(map, 'rotateZDeg'), 'rotateZDeg'),
      perspectiveDepth: requireFinite(
        requireField(map, 'perspectiveDepth'),
        'perspectiveDepth',
      ),
      scaleX: requireFinite(requireField(map, 'scaleX'), 'scaleX'),
      scaleY: requireFinite(requireField(map, 'scaleY'), 'scaleY'),
      opacity: requireFinite(requireField(map, 'opacity'), 'opacity'),
      blurRadius: requireFinite(requireField(map, 'blurRadius'), 'blurRadius'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TitleTransform3D &&
      other.translateX == translateX &&
      other.translateY == translateY &&
      other.translateZ == translateZ &&
      other.rotateXDeg == rotateXDeg &&
      other.rotateYDeg == rotateYDeg &&
      other.rotateZDeg == rotateZDeg &&
      other.perspectiveDepth == perspectiveDepth &&
      other.scaleX == scaleX &&
      other.scaleY == scaleY &&
      other.opacity == opacity &&
      other.blurRadius == blurRadius;

  @override
  int get hashCode => Object.hash(
    translateX,
    translateY,
    translateZ,
    rotateXDeg,
    rotateYDeg,
    rotateZDeg,
    perspectiveDepth,
    scaleX,
    scaleY,
    opacity,
    blurRadius,
  );

  @override
  String toString() =>
      'TitleTransform3D(t=($translateX, $translateY, $translateZ), '
      'r=($rotateXDeg, $rotateYDeg, $rotateZDeg), '
      'p=$perspectiveDepth, s=($scaleX, $scaleY), '
      'o=$opacity, b=$blurRadius)';

  static double _clampComponent(
    double value,
    String name,
    double min,
    double max,
  ) {
    final finite = canonicalDouble(value, name);
    if (finite < min) {
      return min;
    }
    if (finite > max) {
      return max;
    }
    return finite;
  }

  static double _requireComponent(
    double value,
    String name,
    double min,
    double max,
  ) {
    final finite = canonicalDouble(value, name);
    if (finite < min || finite > max) {
      throw KineticTitleException(
        KineticTitleErrorCode.invalidTransform,
        '$name must be in [$min, $max], got $value',
      );
    }
    return finite;
  }
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

double _clamp01(double value) {
  if (value < 0.0) {
    return 0.0;
  }
  if (value > 1.0) {
    return 1.0;
  }
  return value;
}
