/// A single immutable keyframe on a curve track.
/// Web-safe: this library does not import the dart IO library.
library;

import 'keyframe_easing_preset.dart';
import 'keyframe_exceptions.dart';
import 'keyframe_handle.dart';
import 'keyframe_json.dart';

/// One keyframe: identity, time in microseconds, value, and easing.
///
/// [outHandle] controls the cubic segment leaving this key. [inHandle]
/// is the arriving handle of that same leaving segment (the segment's
/// `P2`). When omitted, both handles are taken from [easing]'s defaults.
final class KeyframePoint {
  /// Creates a keyframe. [id] must be non-empty, [timeUs] must be
  /// `>= 0`, and [value] must be finite. Negative zero is folded to
  /// `0.0`.
  KeyframePoint({
    required String id,
    required int timeUs,
    required double value,
    this.easing = KeyframeEasingPreset.linear,
    KeyframeHandle? outHandle,
    KeyframeHandle? inHandle,
  }) : id = _requireId(id),
       timeUs = _requireTime(timeUs),
       value = canonicalDouble(value, 'value'),
       outHandle = outHandle ?? easing.defaultOutHandle,
       inHandle = inHandle ?? easing.defaultInHandle;

  /// Stable non-empty identifier.
  final String id;

  /// Timeline position in microseconds (`>= 0`).
  final int timeUs;

  /// Finite scalar value at [timeUs].
  final double value;

  /// Easing applied to the segment that leaves this key.
  final KeyframeEasingPreset easing;

  /// Outgoing handle (`P1`) of the leaving segment.
  final KeyframeHandle outHandle;

  /// Incoming handle (`P2`) of the leaving segment.
  final KeyframeHandle inHandle;

  /// Copy with selected fields replaced.
  KeyframePoint copyWith({
    String? id,
    int? timeUs,
    double? value,
    KeyframeEasingPreset? easing,
    KeyframeHandle? outHandle,
    KeyframeHandle? inHandle,
  }) {
    return KeyframePoint(
      id: id ?? this.id,
      timeUs: timeUs ?? this.timeUs,
      value: value ?? this.value,
      easing: easing ?? this.easing,
      outHandle: outHandle ?? this.outHandle,
      inHandle: inHandle ?? this.inHandle,
    );
  }

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'easing': easing.wireName,
    'id': id,
    'inHandle': inHandle.toJson(),
    'outHandle': outHandle.toJson(),
    'timeUs': timeUs,
    'value': value,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a keyframe object. Missing handles fall back to the preset
  /// defaults. Handle `x` values are clamped.
  factory KeyframePoint.fromJson(Object? json) {
    final map = requireObject(json, 'keyframe');
    final easing = KeyframeEasingPreset.fromJson(requireField(map, 'easing'));
    return KeyframePoint(
      id: requireString(requireField(map, 'id'), 'id'),
      timeUs: requireInt(requireField(map, 'timeUs'), 'timeUs'),
      value: requireFinite(requireField(map, 'value'), 'value'),
      easing: easing,
      outHandle: map['outHandle'] == null
          ? null
          : KeyframeHandle.fromJson(map['outHandle']),
      inHandle: map['inHandle'] == null
          ? null
          : KeyframeHandle.fromJson(map['inHandle']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeyframePoint &&
      other.id == id &&
      other.timeUs == timeUs &&
      other.value == value &&
      other.easing == easing &&
      other.outHandle == outHandle &&
      other.inHandle == inHandle;

  @override
  int get hashCode =>
      Object.hash(id, timeUs, value, easing, outHandle, inHandle);

  @override
  String toString() =>
      'KeyframePoint(id: $id, timeUs: $timeUs, value: $value, '
      'easing: ${easing.wireName})';

  static String _requireId(String id) {
    if (id.isEmpty) {
      throw const KeyframeCurveException(
        KeyframeErrorCode.emptyIdentifier,
        'keyframe id must not be empty',
      );
    }
    return id;
  }

  static int _requireTime(int timeUs) {
    if (timeUs < 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'timeUs must be >= 0, got $timeUs',
      );
    }
    return timeUs;
  }
}
