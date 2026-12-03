import 'json_values.dart';
import 'keyframes.dart';
import 'masks.dart';

final class AdjustmentEffect {
  AdjustmentEffect({
    required this.id,
    Map<String, double> parameters = const {},
  }) : parameters = Map.unmodifiable(parameters) {
    if (id.isEmpty) throw ArgumentError('Empty effect id');
    for (final value in parameters.values) {
      finite(value, 'effect parameter');
    }
  }
  final String id;
  final Map<String, double> parameters;
  Map<String, dynamic> toJson() => {'id': id, 'parameters': parameters};
  factory AdjustmentEffect.fromJson(Map<String, dynamic> j) => AdjustmentEffect(
    id: j['id'] as String,
    parameters: object(j['parameters']).map((k, v) => MapEntry(k, number(v))),
  );
}

/// Higher trackIndex means above. Intervals are start-inclusive/end-exclusive.
final class AdjustmentLayerClip {
  AdjustmentLayerClip({
    required this.id,
    required this.start,
    required this.end,
    required this.trackIndex,
    required List<AdjustmentEffect> effects,
    this.intensity = 1,
    this.intensityTrack,
    this.masks,
    this.enabled = true,
  }) : effects = List.unmodifiable(effects) {
    finite(start, 'start');
    finite(end, 'end');
    finite(intensity, 'intensity');
    if (id.isEmpty ||
        start < 0 ||
        end <= start ||
        trackIndex < 0 ||
        intensity < 0 ||
        intensity > 1) {
      throw ArgumentError('Invalid adjustment layer');
    }
    if (intensityTrack != null &&
        intensityTrack!.keys.any((k) => k.value < 0 || k.value > 1)) {
      throw ArgumentError('Intensity keys outside 0..1');
    }
  }
  final String id;
  final double start, end, intensity;
  final int trackIndex;
  final List<AdjustmentEffect> effects;
  final KeyframeTrack? intensityTrack;
  final MaskStack? masks;
  final bool enabled;
  Map<String, dynamic> toJson() => {
    'version': 1,
    'id': id,
    'start': start,
    'end': end,
    'trackIndex': trackIndex,
    'effects': effects.map((e) => e.toJson()).toList(),
    'intensity': intensity,
    'intensityTrack': intensityTrack?.toJson(),
    'masks': masks?.toJson(),
    'enabled': enabled,
  };
  factory AdjustmentLayerClip.fromJson(Map<String, dynamic> j) {
    version(j);
    return AdjustmentLayerClip(
      id: j['id'] as String,
      start: number(j['start']),
      end: number(j['end']),
      trackIndex: j['trackIndex'] as int,
      effects: (j['effects'] as List)
          .map((e) => AdjustmentEffect.fromJson(object(e)))
          .toList(),
      intensity: number(j['intensity']),
      intensityTrack: j['intensityTrack'] == null
          ? null
          : KeyframeTrack.fromJson(object(j['intensityTrack'])),
      masks: j['masks'] == null ? null : MaskStack.fromJson(object(j['masks'])),
      enabled: j['enabled'] as bool,
    );
  }
}

final class ResolvedAdjustment {
  const ResolvedAdjustment({
    required this.layer,
    required this.intensity,
    required this.maskCoverage,
  });
  final AdjustmentLayerClip layer;
  final double intensity;

  /// Null means mask remains to be sampled by renderer; never implies full frame.
  final double? maskCoverage;
  bool get requiresMaskSampling => layer.masks != null && maskCoverage == null;
}

final class AdjustmentStackResolver {
  const AdjustmentStackResolver();
  List<ResolvedAdjustment> resolve(
    List<AdjustmentLayerClip> layers, {
    required double time,
    required int videoTrackIndex,
    bool isVideo = true,
    double? x,
    double? y,
  }) {
    finite(time, 'time');
    if (videoTrackIndex < 0 || (x == null) != (y == null)) {
      throw ArgumentError('Invalid track/partial coordinate');
    }
    if (x != null) {
      finite(x, 'x');
      finite(y!, 'y');
    }
    if (layers.map((l) => l.id).toSet().length != layers.length) {
      throw ArgumentError('Duplicate layer ids');
    }
    if (!isVideo) return const [];
    final active =
        layers
            .where(
              (l) =>
                  l.enabled &&
                  l.trackIndex > videoTrackIndex &&
                  time >= l.start &&
                  time < l.end,
            )
            .toList()
          ..sort((a, b) {
            final order = a.trackIndex.compareTo(b.trackIndex);
            return order != 0 ? order : a.id.compareTo(b.id);
          });
    return List.unmodifiable([
      for (final layer in active)
        ResolvedAdjustment(
          layer: layer,
          intensity:
              (layer.intensity *
                      (layer.intensityTrack == null
                          ? 1
                          : const KeyframeEvaluator().evaluate(
                              layer.intensityTrack!,
                              time - layer.start,
                            )))
                  .clamp(0.0, 1.0),
          maskCoverage: layer.masks == null
              ? 1
              : x == null
              ? null
              : layer.masks!.coverageAt(x, y!, time: time - layer.start),
        ),
    ]);
  }
}
