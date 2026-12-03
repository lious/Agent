/// Immutable single-property keyframe curve track and deterministic edits.
/// Web-safe: this library does not import the dart IO library.
library;

import 'keyframe_exceptions.dart';
import 'keyframe_json.dart';
import 'keyframe_point.dart';

/// How [KeyframeCurveTrack.scaleTimeRange] reacts to a time collision.
enum KeyframeScaleConflictPolicy {
  /// Reject the scale and throw [KeyframeErrorCode.timeConflict].
  reject,

  /// Keep original order and push later keys forward by a 1 microsecond
  /// minimum step until every time is unique and unoccupied. Still
  /// throws when a packed time would be negative (should not happen
  /// once times are advanced) or would exceed [maxPackedTimeUs].
  separateMinStep,
}

/// Immutable, strictly time-ordered curve for one animated property.
///
/// Keyframes are stored in ascending [KeyframePoint.timeUs] order.
/// Duplicate times and duplicate ids are rejected. Every edit returns
/// a new track; this object is never mutated.
final class KeyframeCurveTrack {
  /// Canonical schema token written into JSON documents.
  static const schemaId = 'studio.nle_ops.keyframe_curve.v1';

  /// Exclusive upper bound used by
  /// [KeyframeScaleConflictPolicy.separateMinStep] to detect runaway
  /// packing (one microsecond past 1000 hours).
  static const maxPackedTimeUs = 1000 * 3600 * 1000000;

  /// Creates a track. [keyframes] are copied, sorted by time, and
  /// validated for unique ids and unique times. [propertyId] must be
  /// non-empty and [defaultValue] must be finite.
  KeyframeCurveTrack({
    required String propertyId,
    required double defaultValue,
    Iterable<KeyframePoint> keyframes = const [],
  }) : propertyId = _requirePropertyId(propertyId),
       defaultValue = canonicalDouble(defaultValue, 'defaultValue'),
       keyframes = unmodifiableList(_validated(keyframes));

  /// Property path, for example `transform.opacity` or `audio.gain`.
  final String propertyId;

  /// Value returned when the track has no keyframes.
  final double defaultValue;

  /// Keyframes in strictly increasing `timeUs` order.
  final List<KeyframePoint> keyframes;

  /// Whether the track has no keyframes.
  bool get isEmpty => keyframes.isEmpty;

  /// Number of keyframes.
  int get length => keyframes.length;

  /// The first keyframe, or `null` when empty.
  KeyframePoint? get firstOrNull => isEmpty ? null : keyframes.first;

  /// The last keyframe, or `null` when empty.
  KeyframePoint? get lastOrNull => isEmpty ? null : keyframes.last;

  /// Index of the keyframe with [id], or `-1` when missing.
  int indexOfId(String id) {
    for (var i = 0; i < keyframes.length; i++) {
      if (keyframes[i].id == id) {
        return i;
      }
    }
    return -1;
  }

  /// Index of the keyframe at exactly [timeUs], or `-1` when missing.
  int indexOfTime(int timeUs) {
    var lo = 0;
    var hi = keyframes.length - 1;
    while (lo <= hi) {
      final mid = lo + (hi - lo) ~/ 2;
      final midTime = keyframes[mid].timeUs;
      if (midTime == timeUs) {
        return mid;
      }
      if (midTime < timeUs) {
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return -1;
  }

  /// Looks up a keyframe by [id].
  KeyframePoint? keyframeById(String id) {
    final index = indexOfId(id);
    return index < 0 ? null : keyframes[index];
  }

  /// Inserts [keyframe]. Rejects a duplicate id or a duplicate time.
  KeyframeCurveTrack addKeyframe(KeyframePoint keyframe) {
    if (indexOfId(keyframe.id) >= 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.duplicateId,
        'Keyframe id "${keyframe.id}" already exists on "$propertyId"',
      );
    }
    if (indexOfTime(keyframe.timeUs) >= 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.duplicateTime,
        'A keyframe already exists at timeUs=${keyframe.timeUs} on '
        '"$propertyId"',
      );
    }
    return KeyframeCurveTrack(
      propertyId: propertyId,
      defaultValue: defaultValue,
      keyframes: [...keyframes, keyframe],
    );
  }

  /// Replaces the keyframe with the same id, or inserts it.
  ///
  /// If the id is new but [keyframe.timeUs] collides with a different
  /// id, the edit is rejected. If the id exists and the new time
  /// collides with a different key, the edit is rejected.
  KeyframeCurveTrack upsertKeyframe(KeyframePoint keyframe) {
    final existingIndex = indexOfId(keyframe.id);
    final timeIndex = indexOfTime(keyframe.timeUs);
    if (timeIndex >= 0 &&
        keyframes[timeIndex].id != keyframe.id &&
        existingIndex != timeIndex) {
      throw KeyframeCurveException(
        KeyframeErrorCode.timeConflict,
        'Cannot upsert keyframe "${keyframe.id}" at timeUs='
        '${keyframe.timeUs}: time is occupied by '
        '"${keyframes[timeIndex].id}"',
      );
    }
    if (existingIndex < 0) {
      return KeyframeCurveTrack(
        propertyId: propertyId,
        defaultValue: defaultValue,
        keyframes: [...keyframes, keyframe],
      );
    }
    final next = [...keyframes];
    next[existingIndex] = keyframe;
    return KeyframeCurveTrack(
      propertyId: propertyId,
      defaultValue: defaultValue,
      keyframes: next,
    );
  }

  /// Removes the keyframe with [id]. Throws if it does not exist.
  KeyframeCurveTrack removeKeyframeById(String id) {
    final index = indexOfId(id);
    if (index < 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.keyframeNotFound,
        'Keyframe id "$id" was not found on "$propertyId"',
      );
    }
    return removeKeyframeAt(index);
  }

  /// Removes the keyframe at [index]. Throws if [index] is out of range.
  KeyframeCurveTrack removeKeyframeAt(int index) {
    if (index < 0 || index >= keyframes.length) {
      throw KeyframeCurveException(
        KeyframeErrorCode.keyframeNotFound,
        'Keyframe index $index is out of range on "$propertyId" '
        '(length=${keyframes.length})',
      );
    }
    return KeyframeCurveTrack(
      propertyId: propertyId,
      defaultValue: defaultValue,
      keyframes: [
        for (var i = 0; i < keyframes.length; i++)
          if (i != index) keyframes[i],
      ],
    );
  }

  /// Replaces the keyframe identified by [id] (or by [keyframe.id] when
  /// [id] is omitted). Time collisions with a different key are
  /// rejected.
  KeyframeCurveTrack updateKeyframe(KeyframePoint keyframe, {String? id}) {
    final targetId = id ?? keyframe.id;
    final index = indexOfId(targetId);
    if (index < 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.keyframeNotFound,
        'Keyframe id "$targetId" was not found on "$propertyId"',
      );
    }
    final updated = keyframe.id == targetId
        ? keyframe
        : keyframe.copyWith(id: targetId);
    final timeIndex = indexOfTime(updated.timeUs);
    if (timeIndex >= 0 && timeIndex != index) {
      throw KeyframeCurveException(
        KeyframeErrorCode.timeConflict,
        'Cannot update keyframe "$targetId" to timeUs=${updated.timeUs}: '
        'time is occupied by "${keyframes[timeIndex].id}"',
      );
    }
    if (updated.id != targetId && indexOfId(updated.id) >= 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.duplicateId,
        'Cannot rename keyframe "$targetId" to "${updated.id}": id '
        'already exists on "$propertyId"',
      );
    }
    final next = [...keyframes];
    next[index] = updated;
    return KeyframeCurveTrack(
      propertyId: propertyId,
      defaultValue: defaultValue,
      keyframes: next,
    );
  }

  /// Moves the keyframe [id] to [timeUs]. Rejects a collision with any
  /// other keyframe and rejects a negative time (enforced by
  /// [KeyframePoint]).
  KeyframeCurveTrack moveKeyframe(String id, int timeUs) {
    final index = indexOfId(id);
    if (index < 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.keyframeNotFound,
        'Keyframe id "$id" was not found on "$propertyId"',
      );
    }
    if (timeUs == keyframes[index].timeUs) {
      return this;
    }
    final timeIndex = indexOfTime(timeUs);
    if (timeIndex >= 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.timeConflict,
        'Cannot move keyframe "$id" to timeUs=$timeUs: time is '
        'occupied by "${keyframes[timeIndex].id}"',
      );
    }
    return updateKeyframe(keyframes[index].copyWith(timeUs: timeUs));
  }

  /// Scales the time of every keyframe in the closed interval
  /// `[rangeStartUs, rangeEndUs]`.
  ///
  /// Each inside key is mapped to
  /// `anchorUs + ((timeUs - anchorUs) * scaleFactor).round()`,
  /// where [num.round] is Dart's half-away-from-zero rule. [anchorUs]
  /// defaults to [rangeStartUs]. Keyframes outside the interval keep
  /// their times.
  ///
  /// With [KeyframeScaleConflictPolicy.reject] (the default), any
  /// collision among scaled keys, any collision with a key outside the
  /// interval, or a negative resulting time throws
  /// [KeyframeErrorCode.timeConflict] and leaves the original track
  /// unchanged.
  ///
  /// With [KeyframeScaleConflictPolicy.separateMinStep], colliding
  /// inside keys are packed forward (original order preserved) by a
  /// 1 µs minimum step, skipping times already occupied by outside
  /// keys. The operation still throws when packing would exceed
  /// [maxPackedTimeUs].
  KeyframeCurveTrack scaleTimeRange({
    required int rangeStartUs,
    required int rangeEndUs,
    required double scaleFactor,
    int? anchorUs,
    KeyframeScaleConflictPolicy policy = KeyframeScaleConflictPolicy.reject,
  }) {
    if (rangeStartUs < 0 || rangeEndUs < 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidTimeRange,
        'scaleTimeRange bounds must be >= 0, got '
        '[$rangeStartUs, $rangeEndUs]',
      );
    }
    if (rangeEndUs < rangeStartUs) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidTimeRange,
        'scaleTimeRange requires rangeStartUs <= rangeEndUs, got '
        '[$rangeStartUs, $rangeEndUs]',
      );
    }
    if (!scaleFactor.isFinite || scaleFactor <= 0.0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidScale,
        'scaleFactor must be finite and > 0, got $scaleFactor',
      );
    }
    final anchor = anchorUs ?? rangeStartUs;
    final newTimes = <String, int>{};
    final outsideTimes = <int>{};
    final inside = <KeyframePoint>[];
    for (final key in keyframes) {
      final insideRange =
          key.timeUs >= rangeStartUs && key.timeUs <= rangeEndUs;
      if (!insideRange) {
        outsideTimes.add(key.timeUs);
        newTimes[key.id] = key.timeUs;
      } else {
        inside.add(key);
        newTimes[key.id] = _scaleTime(key.timeUs, anchor, scaleFactor);
      }
    }
    if (inside.isEmpty) {
      return this;
    }
    switch (policy) {
      case KeyframeScaleConflictPolicy.reject:
        _rejectConflicts(newTimes, outsideTimes);
      case KeyframeScaleConflictPolicy.separateMinStep:
        _packConflicts(inside, newTimes, outsideTimes);
    }
    return KeyframeCurveTrack(
      propertyId: propertyId,
      defaultValue: defaultValue,
      keyframes: [
        for (final key in keyframes)
          key.timeUs == newTimes[key.id]
              ? key
              : key.copyWith(timeUs: newTimes[key.id]),
      ],
    );
  }

  void _rejectConflicts(Map<String, int> newTimes, Set<int> outsideTimes) {
    final seen = <int, String>{};
    for (final entry in newTimes.entries) {
      final time = entry.value;
      if (time < 0) {
        throw KeyframeCurveException(
          KeyframeErrorCode.timeConflict,
          'Scaling keyframe "${entry.key}" on "$propertyId" would '
          'produce a negative timeUs ($time)',
        );
      }
      final previous = seen[time];
      if (previous != null) {
        throw KeyframeCurveException(
          KeyframeErrorCode.timeConflict,
          'Scaling keyframes "$previous" and "${entry.key}" on '
          '"$propertyId" would both land on timeUs=$time',
        );
      }
      seen[time] = entry.key;
    }
    // `seen` already covers collisions between two inside keys and
    // between an inside key and an outside key because outside keys
    // are also in [newTimes]. [outsideTimes] is retained so the
    // packing policy can skip those slots; the reject path does not
    // need a second pass.
    assert(outsideTimes.length <= seen.length);
  }

  void _packConflicts(
    List<KeyframePoint> inside,
    Map<String, int> newTimes,
    Set<int> outsideTimes,
  ) {
    final used = {...outsideTimes};
    var previous = -1;
    for (final key in inside) {
      var time = newTimes[key.id]!;
      if (time < 0) {
        time = 0;
      }
      if (previous >= 0 && time <= previous) {
        time = previous + 1;
      }
      while (used.contains(time)) {
        time += 1;
        if (time > maxPackedTimeUs) {
          throw KeyframeCurveException(
            KeyframeErrorCode.timeConflict,
            'Cannot pack keyframe "${key.id}" on "$propertyId" without '
            'exceeding $maxPackedTimeUs microseconds',
          );
        }
      }
      used.add(time);
      newTimes[key.id] = time;
      previous = time;
    }
  }

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'defaultValue': defaultValue,
    'keyframes': [for (final key in keyframes) key.toJson()],
    'propertyId': propertyId,
    'schema': schemaId,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a track object. Unknown schema values are rejected.
  factory KeyframeCurveTrack.fromJson(Object? json) {
    final map = requireObject(json, 'track');
    final schema = requireString(requireField(map, 'schema'), 'schema');
    if (schema != schemaId) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'Unsupported keyframe track schema: $schema',
      );
    }
    final rawKeys = requireList(requireField(map, 'keyframes'), 'keyframes');
    return KeyframeCurveTrack(
      propertyId: requireString(requireField(map, 'propertyId'), 'propertyId'),
      defaultValue: requireFinite(
        requireField(map, 'defaultValue'),
        'defaultValue',
      ),
      keyframes: [for (final item in rawKeys) KeyframePoint.fromJson(item)],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeyframeCurveTrack &&
      other.propertyId == propertyId &&
      other.defaultValue == defaultValue &&
      listEquals(other.keyframes, keyframes);

  @override
  int get hashCode =>
      Object.hash(propertyId, defaultValue, Object.hashAll(keyframes));

  @override
  String toString() =>
      'KeyframeCurveTrack($propertyId, ${keyframes.length} keys, '
      'defaultValue: $defaultValue)';

  static String _requirePropertyId(String propertyId) {
    if (propertyId.isEmpty) {
      throw const KeyframeCurveException(
        KeyframeErrorCode.emptyIdentifier,
        'propertyId must not be empty',
      );
    }
    return propertyId;
  }

  static List<KeyframePoint> _validated(Iterable<KeyframePoint> source) {
    final list = List<KeyframePoint>.from(source);
    list.sort((a, b) => a.timeUs.compareTo(b.timeUs));
    final ids = <String>{};
    for (var i = 0; i < list.length; i++) {
      final key = list[i];
      if (!ids.add(key.id)) {
        throw KeyframeCurveException(
          KeyframeErrorCode.duplicateId,
          'Duplicate keyframe id "${key.id}"',
        );
      }
      if (i > 0 && key.timeUs == list[i - 1].timeUs) {
        throw KeyframeCurveException(
          KeyframeErrorCode.duplicateTime,
          'Duplicate keyframe timeUs=${key.timeUs}',
        );
      }
    }
    return list;
  }

  static int _scaleTime(int timeUs, int anchorUs, double scaleFactor) {
    final delta = timeUs - anchorUs;
    return anchorUs + (delta * scaleFactor).round();
  }
}
