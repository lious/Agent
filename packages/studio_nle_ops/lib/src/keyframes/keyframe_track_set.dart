/// Ordered multi-property keyframe track set and evaluation snapshot.
/// Web-safe: this library does not import the dart IO library.
library;

import 'keyframe_curve_track.dart';
import 'keyframe_exceptions.dart';
import 'keyframe_json.dart';

/// Immutable evaluation of every property in a [KeyframeTrackSet]
/// at a single time.
final class KeyframeEvaluationSnapshot {
  /// Canonical schema token written into JSON documents.
  static const schemaId = 'studio.nle_ops.keyframe_eval_snapshot.v1';

  /// Creates a snapshot. [values] is copied, ordered by property id,
  /// and frozen. Every value must be finite.
  KeyframeEvaluationSnapshot({
    required this.timeUs,
    required Map<String, double> values,
  }) : values = _freezeValues(values) {
    if (timeUs < 0) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'timeUs must be >= 0, got $timeUs',
      );
    }
  }

  /// Evaluation time in microseconds.
  final int timeUs;

  /// Property values, ordered by ascending property id.
  final Map<String, double> values;

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'schema': schemaId,
    'timeUs': timeUs,
    'values': {for (final entry in values.entries) entry.key: entry.value},
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a snapshot object.
  factory KeyframeEvaluationSnapshot.fromJson(Object? json) {
    final map = requireObject(json, 'snapshot');
    final schema = requireString(requireField(map, 'schema'), 'schema');
    if (schema != schemaId) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'Unsupported evaluation snapshot schema: $schema',
      );
    }
    final raw = requireObject(requireField(map, 'values'), 'values');
    final values = <String, double>{};
    for (final entry in raw.entries) {
      values[entry.key] = requireFinite(entry.value, 'values.${entry.key}');
    }
    return KeyframeEvaluationSnapshot(
      timeUs: requireInt(requireField(map, 'timeUs'), 'timeUs'),
      values: values,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! KeyframeEvaluationSnapshot ||
        other.timeUs != timeUs ||
        other.values.length != values.length) {
      return false;
    }
    for (final entry in values.entries) {
      if (other.values[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    timeUs,
    Object.hashAll(values.keys),
    Object.hashAll(values.values),
  );

  @override
  String toString() =>
      'KeyframeEvaluationSnapshot(timeUs: $timeUs, ${values.length} values)';

  static Map<String, double> _freezeValues(Map<String, double> source) {
    final keys = source.keys.toList()..sort();
    final frozen = <String, double>{};
    for (final key in keys) {
      if (key.isEmpty) {
        throw const KeyframeCurveException(
          KeyframeErrorCode.emptyIdentifier,
          'snapshot property id must not be empty',
        );
      }
      frozen[key] = canonicalDouble(source[key]!, 'values.$key');
    }
    return Map<String, double>.unmodifiable(frozen);
  }
}

/// Ordered collection of [KeyframeCurveTrack]s, one per property id.
final class KeyframeTrackSet extends Iterable<KeyframeCurveTrack> {
  /// Canonical schema token written into JSON documents.
  static const schemaId = 'studio.nle_ops.keyframe_track_set.v1';

  /// Creates a set. Tracks are stored in ascending `propertyId` order.
  /// Duplicate property ids are rejected.
  KeyframeTrackSet(Iterable<KeyframeCurveTrack> tracks)
    : tracks = unmodifiableList(_validated(tracks));

  /// Empty set.
  const KeyframeTrackSet.empty() : tracks = const [];

  /// Tracks in ascending property-id order.
  final List<KeyframeCurveTrack> tracks;

  @override
  Iterator<KeyframeCurveTrack> get iterator => tracks.iterator;

  @override
  int get length => tracks.length;

  @override
  bool get isEmpty => tracks.isEmpty;

  /// The track for [propertyId], or `null`.
  KeyframeCurveTrack? operator [](String propertyId) {
    for (final track in tracks) {
      if (track.propertyId == propertyId) {
        return track;
      }
    }
    return null;
  }

  /// Inserts or replaces the track for [track.propertyId].
  KeyframeTrackSet upsertTrack(KeyframeCurveTrack track) {
    final next = [
      for (final existing in tracks)
        if (existing.propertyId != track.propertyId) existing,
      track,
    ];
    return KeyframeTrackSet(next);
  }

  /// Removes the track for [propertyId]. Throws if it is missing.
  KeyframeTrackSet removeTrack(String propertyId) {
    if (this[propertyId] == null) {
      throw KeyframeCurveException(
        KeyframeErrorCode.keyframeNotFound,
        'Track "$propertyId" was not found in the track set',
      );
    }
    return KeyframeTrackSet([
      for (final track in tracks)
        if (track.propertyId != propertyId) track,
    ]);
  }

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'schema': schemaId,
    'tracks': [for (final track in tracks) track.toJson()],
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a track-set object.
  factory KeyframeTrackSet.fromJson(Object? json) {
    final map = requireObject(json, 'trackSet');
    final schema = requireString(requireField(map, 'schema'), 'schema');
    if (schema != schemaId) {
      throw KeyframeCurveException(
        KeyframeErrorCode.invalidField,
        'Unsupported track set schema: $schema',
      );
    }
    final raw = requireList(requireField(map, 'tracks'), 'tracks');
    return KeyframeTrackSet([
      for (final item in raw) KeyframeCurveTrack.fromJson(item),
    ]);
  }

  @override
  bool operator ==(Object other) =>
      other is KeyframeTrackSet && listEquals(other.tracks, tracks);

  @override
  int get hashCode => Object.hashAll(tracks);

  @override
  String toString() => 'KeyframeTrackSet(${tracks.length} tracks)';

  static List<KeyframeCurveTrack> _validated(
    Iterable<KeyframeCurveTrack> source,
  ) {
    final list = List<KeyframeCurveTrack>.from(source);
    list.sort((a, b) => a.propertyId.compareTo(b.propertyId));
    final seen = <String>{};
    for (final track in list) {
      if (!seen.add(track.propertyId)) {
        throw KeyframeCurveException(
          KeyframeErrorCode.duplicateId,
          'Duplicate propertyId "${track.propertyId}" in track set',
        );
      }
    }
    return list;
  }
}
