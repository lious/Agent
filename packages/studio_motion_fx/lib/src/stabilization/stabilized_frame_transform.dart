/// Immutable per-frame compensation transform produced by the planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'stabilization_enums.dart';
import 'stabilization_exceptions.dart';
import 'stabilization_json.dart';

/// Compensation applied to a single output frame.
final class StabilizedFrameTransform {
  /// Creates a transform after applying the documented guard-rails.
  factory StabilizedFrameTransform({
    required int frameIndex,
    double compensateDx = 0.0,
    double compensateDy = 0.0,
    double compensateRotationDeg = 0.0,
    double compensateScale = 1.0,
    double requiredZoomForFrame = 1.0,
    double appliedZoom = 1.0,
    double rollingShutterSkew = 0.0,
    bool wasBudgetClamped = false,
    double clampRatio = 1.0,
    required StabilizationBorderFillStrategy borderFillStrategy,
  }) {
    requireNonNegativeInt(frameIndex, 'frameIndex');
    final requiredZoom = requireRange(
      requiredZoomForFrame,
      'requiredZoomForFrame',
      1.0,
      8.0,
    );
    final zoom = requireRange(appliedZoom, 'appliedZoom', 1.0, 8.0);
    final ratio = requireRange(clampRatio, 'clampRatio', 0.0, 1.0);
    return StabilizedFrameTransform._(
      frameIndex: frameIndex,
      compensateDx: canonicalDouble(compensateDx, 'compensateDx'),
      compensateDy: canonicalDouble(compensateDy, 'compensateDy'),
      compensateRotationDeg: canonicalDouble(
        compensateRotationDeg,
        'compensateRotationDeg',
      ),
      compensateScale: requirePositive(compensateScale, 'compensateScale'),
      requiredZoomForFrame: requiredZoom,
      appliedZoom: zoom,
      rollingShutterSkew: canonicalDouble(
        rollingShutterSkew,
        'rollingShutterSkew',
      ),
      wasBudgetClamped: wasBudgetClamped,
      clampRatio: ratio,
      borderFillStrategy: borderFillStrategy,
    );
  }

  const StabilizedFrameTransform._({
    required this.frameIndex,
    required this.compensateDx,
    required this.compensateDy,
    required this.compensateRotationDeg,
    required this.compensateScale,
    required this.requiredZoomForFrame,
    required this.appliedZoom,
    required this.rollingShutterSkew,
    required this.wasBudgetClamped,
    required this.clampRatio,
    required this.borderFillStrategy,
  });

  /// Frame index copied from the corresponding input sample.
  final int frameIndex;

  /// Applied normalized horizontal translation compensation.
  final double compensateDx;

  /// Applied normalized vertical translation compensation.
  final double compensateDy;

  /// Applied rotation compensation, in degrees.
  final double compensateRotationDeg;

  /// Applied relative scale compensation, including stabilization zoom.
  final double compensateScale;

  /// Minimum zoom that would hide black borders under the *applied*
  /// (post-clamp) compensation. Always `>= 1.0`.
  final double requiredZoomForFrame;

  /// Zoom actually applied to this frame. Always `>= 1.0` and within
  /// the profile crop budget after planning.
  final double appliedZoom;

  /// Rolling-shutter shear compensation. `0.0` when disabled or when
  /// the frame has no instantaneous motion.
  final double rollingShutterSkew;

  /// Whether this frame's translational/rotational compensation was
  /// attenuated to stay inside the crop budget.
  final bool wasBudgetClamped;

  /// Attenuation applied to the raw compensation. `1.0` means
  /// unclamped; values in `[0.0, 1.0)` mean the motion was scaled
  /// down to honor [StabilizationProfile.maxCropScale].
  final double clampRatio;

  /// Border-fill strategy copied from the planning profile.
  final StabilizationBorderFillStrategy borderFillStrategy;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'appliedZoom': appliedZoom,
    'borderFillStrategy': borderFillStrategy.wireKey,
    'clampRatio': clampRatio,
    'compensateDx': compensateDx,
    'compensateDy': compensateDy,
    'compensateRotationDeg': compensateRotationDeg,
    'compensateScale': compensateScale,
    'frameIndex': frameIndex,
    'requiredZoomForFrame': requiredZoomForFrame,
    'rollingShutterSkew': rollingShutterSkew,
    'version': 1,
    'wasBudgetClamped': wasBudgetClamped,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned per-frame transform object.
  factory StabilizedFrameTransform.fromJson(Object? json) {
    final map = requireObject(json, 'frame');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'Unsupported frame transform version: $version',
      );
    }
    return StabilizedFrameTransform(
      frameIndex: requireInt(requireField(map, 'frameIndex'), 'frameIndex'),
      compensateDx: requireFinite(
        requireField(map, 'compensateDx'),
        'compensateDx',
      ),
      compensateDy: requireFinite(
        requireField(map, 'compensateDy'),
        'compensateDy',
      ),
      compensateRotationDeg: requireFinite(
        requireField(map, 'compensateRotationDeg'),
        'compensateRotationDeg',
      ),
      compensateScale: requireFinite(
        requireField(map, 'compensateScale'),
        'compensateScale',
      ),
      requiredZoomForFrame: requireFinite(
        requireField(map, 'requiredZoomForFrame'),
        'requiredZoomForFrame',
      ),
      appliedZoom: requireFinite(
        requireField(map, 'appliedZoom'),
        'appliedZoom',
      ),
      rollingShutterSkew: requireFinite(
        requireField(map, 'rollingShutterSkew'),
        'rollingShutterSkew',
      ),
      wasBudgetClamped: requireBool(
        requireField(map, 'wasBudgetClamped'),
        'wasBudgetClamped',
      ),
      clampRatio: requireFinite(requireField(map, 'clampRatio'), 'clampRatio'),
      borderFillStrategy: StabilizationBorderFillStrategy.parse(
        requireString(
          requireField(map, 'borderFillStrategy'),
          'borderFillStrategy',
        ),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StabilizedFrameTransform &&
      other.frameIndex == frameIndex &&
      other.compensateDx == compensateDx &&
      other.compensateDy == compensateDy &&
      other.compensateRotationDeg == compensateRotationDeg &&
      other.compensateScale == compensateScale &&
      other.requiredZoomForFrame == requiredZoomForFrame &&
      other.appliedZoom == appliedZoom &&
      other.rollingShutterSkew == rollingShutterSkew &&
      other.wasBudgetClamped == wasBudgetClamped &&
      other.clampRatio == clampRatio &&
      other.borderFillStrategy == borderFillStrategy;

  @override
  int get hashCode => Object.hash(
    frameIndex,
    compensateDx,
    compensateDy,
    compensateRotationDeg,
    compensateScale,
    requiredZoomForFrame,
    appliedZoom,
    rollingShutterSkew,
    wasBudgetClamped,
    clampRatio,
    borderFillStrategy,
  );

  @override
  String toString() =>
      'StabilizedFrameTransform(i=$frameIndex, '
      'd=($compensateDx, $compensateDy), r=$compensateRotationDeg, '
      'z=$appliedZoom, clamped=$wasBudgetClamped)';
}
