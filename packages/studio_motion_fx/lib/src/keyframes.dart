import 'dart:math' as math;

import 'json_values.dart';

enum KeyframeInterpolation { linear, hold, bezier }

enum EasingPreset { linear, easeIn, easeOut, easeInOut, overshoot }

/// Normalized segment handle. x must stay in [0,1]; y may overshoot.
final class BezierHandle {
  BezierHandle(this.x, this.y) {
    finite(x, 'x');
    finite(y, 'y');
    if (x < 0 || x > 1) throw ArgumentError('Handle time outside segment');
  }
  final double x, y;
  List<double> toJson() => [x, y];
  factory BezierHandle.fromJson(Object? json) {
    final values = json as List;
    if (values.length != 2) throw const FormatException('Invalid handle');
    return BezierHandle(number(values[0]), number(values[1]));
  }
}

final class CubicBezierEasing {
  CubicBezierEasing(this.outHandle, this.inHandle);
  factory CubicBezierEasing.preset(EasingPreset preset) => switch (preset) {
    EasingPreset.linear => CubicBezierEasing(
      BezierHandle(0, 0),
      BezierHandle(1, 1),
    ),
    EasingPreset.easeIn => CubicBezierEasing(
      BezierHandle(.42, 0),
      BezierHandle(1, 1),
    ),
    EasingPreset.easeOut => CubicBezierEasing(
      BezierHandle(0, 0),
      BezierHandle(.58, 1),
    ),
    EasingPreset.easeInOut => CubicBezierEasing(
      BezierHandle(.42, 0),
      BezierHandle(.58, 1),
    ),
    EasingPreset.overshoot => CubicBezierEasing(
      BezierHandle(.34, 1.56),
      BezierHandle(.64, 1),
    ),
  };
  final BezierHandle outHandle, inHandle;
  double _coordinate(double t, double a, double b) =>
      3 * (1 - t) * (1 - t) * t * a + 3 * (1 - t) * t * t * b + t * t * t;
  double _derivative(double t, double a, double b) =>
      3 * (1 - t) * (1 - t) * a +
      6 * (1 - t) * t * (b - a) +
      3 * t * t * (1 - b);

  /// Safeguarded Newton-Raphson followed by bisection. Time stays monotone.
  double parameterAt(double x) {
    finite(x, 'x');
    if (x <= 0) return 0;
    if (x >= 1) return 1;
    var t = x, low = 0.0, high = 1.0;
    for (var i = 0; i < 50; i++) {
      final error = _coordinate(t, outHandle.x, inHandle.x) - x;
      if (error.abs() < 1e-13) return t;
      if (error < 0) {
        low = t;
      } else {
        high = t;
      }
      final d = _derivative(t, outHandle.x, inHandle.x);
      final next = d.abs() > 1e-12 ? t - error / d : double.nan;
      t = next.isFinite && next > low && next < high ? next : (low + high) / 2;
    }
    return t;
  }

  double evaluate(double x) =>
      _coordinate(parameterAt(x), outHandle.y, inHandle.y);

  /// Finite one-sided limit approximation at vertical endpoint tangents.
  double derivative(double x) {
    final t = parameterAt(x);
    final dx = _derivative(t, outHandle.x, inHandle.x);
    if (dx.abs() < 1e-10) {
      final a = math.max(0.0, x - 1e-6), b = math.min(1.0, x + 1e-6);
      return (evaluate(b) - evaluate(a)) / (b - a);
    }
    return _derivative(t, outHandle.y, inHandle.y) / dx;
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'out': outHandle.toJson(),
    'in': inHandle.toJson(),
  };
  factory CubicBezierEasing.fromJson(Map<String, dynamic> json) {
    version(json);
    return CubicBezierEasing(
      BezierHandle.fromJson(json['out']),
      BezierHandle.fromJson(json['in']),
    );
  }
}

/// Explicit property registration, not arbitrary document-path access.
final class AnimatedPropertySchema {
  AnimatedPropertySchema({
    required this.id,
    this.unit = 'scalar',
    this.minimum,
    this.maximum,
  }) {
    if (id.isEmpty) throw ArgumentError('Empty property');
    if (minimum != null) finite(minimum!, 'minimum');
    if (maximum != null) finite(maximum!, 'maximum');
    if (minimum != null && maximum != null && minimum! > maximum!) {
      throw ArgumentError('Invalid range');
    }
  }
  final String id, unit;
  final double? minimum, maximum;
  double constrain(double value) => value
      .clamp(minimum ?? -double.maxFinite, maximum ?? double.maxFinite)
      .toDouble();
  static AnimatedPropertySchema registered(String id) {
    const normalized = {
      'opacity',
      'crop.left',
      'crop.right',
      'crop.top',
      'crop.bottom',
    };
    if (normalized.contains(id)) {
      return AnimatedPropertySchema(id: id, minimum: 0, maximum: 1);
    }
    const transform = {
      'position.x',
      'position.y',
      'anchor.x',
      'anchor.y',
      'scale.x',
      'scale.y',
      'rotation',
      'audio.gainDb',
    };
    if (!transform.contains(id)) {
      throw ArgumentError(
        'Unregistered property: $id; supply an explicit schema',
      );
    }
    return AnimatedPropertySchema(
      id: id,
      unit: id == 'rotation'
          ? 'degrees'
          : id == 'audio.gainDb'
          ? 'dB'
          : 'scalar',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'unit': unit,
    'minimum': minimum,
    'maximum': maximum,
  };
  factory AnimatedPropertySchema.fromJson(Map<String, dynamic> j) =>
      AnimatedPropertySchema(
        id: j['id'] as String,
        unit: j['unit'] as String,
        minimum: j['minimum'] == null ? null : number(j['minimum']),
        maximum: j['maximum'] == null ? null : number(j['maximum']),
      );
}

final class BezierKeyframe {
  BezierKeyframe({
    required this.time,
    required this.value,
    this.interpolation = KeyframeInterpolation.linear,
    this.preset = EasingPreset.linear,
    this.inHandle,
    this.outHandle,
  }) {
    finite(time, 'time');
    finite(value, 'value');
    if (time < 0) throw ArgumentError('Negative time');
  }
  final double time, value;
  final KeyframeInterpolation interpolation;
  final EasingPreset preset;
  final BezierHandle? inHandle, outHandle;
  BezierKeyframe copyWith({
    double? time,
    double? value,
    KeyframeInterpolation? interpolation,
    EasingPreset? preset,
    BezierHandle? inHandle,
    BezierHandle? outHandle,
  }) => BezierKeyframe(
    time: time ?? this.time,
    value: value ?? this.value,
    interpolation: interpolation ?? this.interpolation,
    preset: preset ?? this.preset,
    inHandle: inHandle ?? this.inHandle,
    outHandle: outHandle ?? this.outHandle,
  );
  Map<String, dynamic> toJson() => {
    'time': time,
    'value': value,
    'interpolation': interpolation.name,
    'preset': preset.name,
    'in': inHandle?.toJson(),
    'out': outHandle?.toJson(),
  };
  factory BezierKeyframe.fromJson(Map<String, dynamic> j) => BezierKeyframe(
    time: number(j['time']),
    value: number(j['value']),
    interpolation: KeyframeInterpolation.values.byName(
      j['interpolation'] as String,
    ),
    preset: EasingPreset.values.byName(j['preset'] as String),
    inHandle: j['in'] == null ? null : BezierHandle.fromJson(j['in']),
    outHandle: j['out'] == null ? null : BezierHandle.fromJson(j['out']),
  );
}

final class KeyframeTrack {
  KeyframeTrack({
    required this.property,
    required List<BezierKeyframe> keys,
    AnimatedPropertySchema? schema,
  }) : schema = schema ?? AnimatedPropertySchema.registered(property),
       keys = List.unmodifiable(keys) {
    if (this.schema.id != property || keys.isEmpty) {
      throw ArgumentError('Property mismatch or empty keys');
    }
    for (var i = 0; i < keys.length; i++) {
      if (i > 0 && keys[i].time <= keys[i - 1].time) {
        throw ArgumentError('Times must increase strictly');
      }
      if (this.schema.constrain(keys[i].value) != keys[i].value) {
        throw ArgumentError('Key outside property range');
      }
    }
  }
  final String property;
  final AnimatedPropertySchema schema;
  final List<BezierKeyframe> keys;
  KeyframeTrack replaceKey(int index, BezierKeyframe key) => KeyframeTrack(
    property: property,
    schema: schema,
    keys: [for (var i = 0; i < keys.length; i++) i == index ? key : keys[i]],
  );
  Map<String, dynamic> toJson() => {
    'version': 1,
    'property': property,
    'schema': schema.toJson(),
    'keys': keys.map((k) => k.toJson()).toList(),
  };
  factory KeyframeTrack.fromJson(Map<String, dynamic> j) {
    version(j);
    return KeyframeTrack(
      property: j['property'] as String,
      schema: AnimatedPropertySchema.fromJson(object(j['schema'])),
      keys: (j['keys'] as List)
          .map((k) => BezierKeyframe.fromJson(object(k)))
          .toList(),
    );
  }
}

final class KeyframeEvaluator {
  const KeyframeEvaluator();
  int _segment(KeyframeTrack track, double time) {
    for (var i = 0; i < track.keys.length - 1; i++) {
      if (time < track.keys[i + 1].time) return i;
    }
    return track.keys.length - 2;
  }

  CubicBezierEasing _curve(BezierKeyframe a, BezierKeyframe b) {
    final preset = CubicBezierEasing.preset(a.preset);
    return CubicBezierEasing(
      a.outHandle ?? preset.outHandle,
      b.inHandle ?? preset.inHandle,
    );
  }

  double evaluate(KeyframeTrack track, double time) {
    finite(time, 'time');
    final keys = track.keys;
    if (time <= keys.first.time) return keys.first.value;
    if (time >= keys.last.time) return keys.last.value;
    final i = _segment(track, time), a = keys[i], b = keys[i + 1];
    final x = (time - a.time) / (b.time - a.time);
    final y = switch (a.interpolation) {
      KeyframeInterpolation.hold => 0.0,
      KeyframeInterpolation.linear => x,
      KeyframeInterpolation.bezier => _curve(a, b).evaluate(x),
    };
    return track.schema.constrain(a.value + (b.value - a.value) * y);
  }

  /// Units/second, right-continuous at interior keys. Hold jumps have speed 0.
  double speed(KeyframeTrack track, double time) {
    finite(time, 'time');
    if (track.keys.length < 2 ||
        time < track.keys.first.time ||
        time >= track.keys.last.time) {
      return 0;
    }
    final i = _segment(track, time), a = track.keys[i], b = track.keys[i + 1];
    if (a.interpolation == KeyframeInterpolation.hold) return 0;
    final x = (time - a.time) / (b.time - a.time), curve = _curve(a, b);
    final y = a.interpolation == KeyframeInterpolation.bezier
        ? curve.evaluate(x)
        : x;
    final raw = a.value + (b.value - a.value) * y;
    if (raw != track.schema.constrain(raw)) return 0;
    return (b.value - a.value) /
        (b.time - a.time) *
        (a.interpolation == KeyframeInterpolation.linear
            ? 1
            : curve.derivative(x));
  }
}
