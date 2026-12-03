import '../json_values.dart';
import 'normalized_box.dart';
import 'vector_mask_shape.dart';

/// Boolean combination applied when a layer is composited onto the
/// accumulator of a [VectorMaskStack].
///
/// Documented compositing (all results are clamped to `[0, 1]`):
/// - [add]: `clamp(acc + layerAlpha, 0, 1)`
/// - [subtract]: `clamp(acc - layerAlpha, 0, 1)`
/// - [intersect]: `min(acc, layerAlpha)`
///
/// The accumulator starts at `0`. A first layer that is not [add] therefore
/// contributes nothing (subtract/intersect against zero). Disabled layers
/// are skipped. This is a deterministic coverage contract, not a GPU
/// compositing backend.
enum MaskBooleanOp { add, subtract, intersect }

/// One entry in a [VectorMaskStack].
final class VectorMaskLayer {
  VectorMaskLayer({
    required this.shape,
    this.op = MaskBooleanOp.add,
    this.enabled = true,
  });

  final VectorMaskShape shape;
  final MaskBooleanOp op;
  final bool enabled;

  VectorMaskLayer transformed({
    required double originX,
    required double originY,
    required double newCenterX,
    required double newCenterY,
    required double scaleX,
    required double scaleY,
    double rotationDeg = 0,
  }) => VectorMaskLayer(
    shape: shape.transformed(
      originX: originX,
      originY: originY,
      newCenterX: newCenterX,
      newCenterY: newCenterY,
      scaleX: scaleX,
      scaleY: scaleY,
      rotationDeg: rotationDeg,
    ),
    op: op,
    enabled: enabled,
  );

  VectorMaskLayer clampedToUnitFrame() => VectorMaskLayer(
    shape: shape.clampedToUnitFrame(),
    op: op,
    enabled: enabled,
  );

  Map<String, dynamic> toJson() => {
    'op': op.name,
    'enabled': enabled,
    'shape': shape.toJson(),
  };

  factory VectorMaskLayer.fromJson(Map<String, dynamic> json) =>
      VectorMaskLayer(
        shape: VectorMaskShape.fromJson(object(json['shape'])),
        op: MaskBooleanOp.values.byName(json['op'] as String),
        enabled: json['enabled'] as bool? ?? true,
      );

  @override
  bool operator ==(Object other) =>
      other is VectorMaskLayer &&
      shape == other.shape &&
      op == other.op &&
      enabled == other.enabled;

  @override
  int get hashCode => Object.hash(shape, op, enabled);
}

/// Ordered, immutable boolean stack of [VectorMaskLayer]s.
final class VectorMaskStack {
  VectorMaskStack(List<VectorMaskLayer> layers)
    : layers = List.unmodifiable(layers);

  final List<VectorMaskLayer> layers;

  bool get isEmpty => layers.isEmpty;

  /// Combined coverage in `[0.0, 1.0]` using the documented operators.
  double sampleAlpha(double x, double y) {
    var acc = 0.0;
    for (final layer in layers) {
      if (!layer.enabled) continue;
      final alpha = layer.shape.sampleAlpha(x, y);
      acc = switch (layer.op) {
        MaskBooleanOp.add => (acc + alpha).clamp(0.0, 1.0).toDouble(),
        MaskBooleanOp.subtract => (acc - alpha).clamp(0.0, 1.0).toDouble(),
        MaskBooleanOp.intersect => acc < alpha ? acc : alpha,
      };
    }
    return acc;
  }

  bool containsPoint(double x, double y, {double threshold = 0.5}) {
    finite(threshold, 'threshold');
    if (threshold < 0 || threshold > 1) {
      throw ArgumentError('threshold must be in [0.0, 1.0]');
    }
    return sampleAlpha(x, y) >= threshold;
  }

  /// Combined non-zero coverage AABB, always clamped to the unit frame.
  ///
  /// - [MaskBooleanOp.add] takes the union of layer boxes.
  /// - [MaskBooleanOp.intersect] takes the intersection (an inverted layer
  ///   is treated conservatively as the full frame, so the accumulator box
  ///   is kept).
  /// - [MaskBooleanOp.subtract] keeps the accumulator box as a conservative
  ///   envelope (holes are not subtracted from the AABB).
  ///
  /// An inverted add that can paint the whole frame reports
  /// [NormalizedBox.fullFrame]. Empty or fully subtracted stacks report
  /// [NormalizedBox.empty].
  NormalizedBox computeBoundingBox() {
    var acc = NormalizedBox.empty;
    var hasCoverage = false;
    for (final layer in layers) {
      if (!layer.enabled) continue;
      final box = layer.shape.computeBoundingBox();
      switch (layer.op) {
        case MaskBooleanOp.add:
          acc = acc.union(box);
          hasCoverage = !acc.isEmpty;
        case MaskBooleanOp.subtract:
          // Conservative envelope: subtracting can only punch holes.
          break;
        case MaskBooleanOp.intersect:
          if (!hasCoverage) {
            acc = NormalizedBox.empty;
          } else if (layer.shape.invert || box.isEmpty) {
            if (box.isEmpty && !layer.shape.invert) {
              acc = NormalizedBox.empty;
              hasCoverage = false;
            }
          } else {
            acc = acc.intersect(box);
            hasCoverage = !acc.isEmpty;
          }
      }
    }
    return acc;
  }

  VectorMaskStack transformed({
    required double originX,
    required double originY,
    required double newCenterX,
    required double newCenterY,
    required double scaleX,
    required double scaleY,
    double rotationDeg = 0,
  }) => VectorMaskStack([
    for (final layer in layers)
      layer.transformed(
        originX: originX,
        originY: originY,
        newCenterX: newCenterX,
        newCenterY: newCenterY,
        scaleX: scaleX,
        scaleY: scaleY,
        rotationDeg: rotationDeg,
      ),
  ]);

  VectorMaskStack clampedToUnitFrame() =>
      VectorMaskStack([for (final layer in layers) layer.clampedToUnitFrame()]);

  /// True when any enabled layer (or its clamp result) reports a clamp.
  bool get clampedToFrame =>
      layers.any((layer) => layer.enabled && layer.shape.clampedToFrame);

  Map<String, dynamic> toJson() => {
    'version': 1,
    'layers': [for (final layer in layers) layer.toJson()],
  };

  factory VectorMaskStack.fromJson(Map<String, dynamic> json) {
    version(json);
    return VectorMaskStack(
      (json['layers'] as List)
          .map((e) => VectorMaskLayer.fromJson(object(e)))
          .toList(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! VectorMaskStack || other.layers.length != layers.length) {
      return false;
    }
    for (var i = 0; i < layers.length; i++) {
      if (layers[i] != other.layers[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(layers);
}
