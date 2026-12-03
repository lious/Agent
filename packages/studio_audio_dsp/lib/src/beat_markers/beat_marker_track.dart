/// Ordered beat-marker track with snap and cut-point helpers.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'beat_marker_item.dart';
import 'beat_markers_units.dart';
import 'beat_time_signature.dart';

/// A time-ordered collection of [BeatMarkerItem]s plus the tempo and
/// meter estimated (or supplied) for the clip.
///
/// [markers] is strictly increasing in [BeatMarkerItem.timeMs].
/// [estimatedBpm] is `0` when the detector could not establish a
/// tempo (silence, a single pulse, or no clear periodicity).
final class BeatMarkerTrack {
  BeatMarkerTrack({
    required List<BeatMarkerItem> markers,
    required double durationMs,
    required double estimatedBpm,
    required this.timeSignature,
    required this.sampleRateHz,
  }) : markers = List<BeatMarkerItem>.unmodifiable(markers),
       durationMs = quantizeMs(durationMs, 'durationMs'),
       estimatedBpm = quantizeBpm(estimatedBpm, 'estimatedBpm') {
    _validate();
  }

  static const jsonKeys = <String>[
    'markers',
    'durationMs',
    'estimatedBpm',
    'timeSignature',
    'sampleRateHz',
  ];

  final List<BeatMarkerItem> markers;
  final double durationMs;
  final double estimatedBpm;
  final BeatTimeSignature timeSignature;
  final int sampleRateHz;

  void _validate() {
    if (durationMs < 0.0) {
      throw ArgumentError.value(
        durationMs,
        'durationMs',
        'must be non-negative',
      );
    }
    if (durationMs > beatMarkerDurationMsMax) {
      throw ArgumentError.value(
        durationMs,
        'durationMs',
        'must be <= $beatMarkerDurationMsMax',
      );
    }
    if (estimatedBpm < 0.0) {
      throw ArgumentError.value(
        estimatedBpm,
        'estimatedBpm',
        'must be non-negative',
      );
    }
    requirePositiveInt(sampleRateHz, 'sampleRateHz');
    if (sampleRateHz > beatMarkerSampleRateHzMax) {
      throw ArgumentError.value(
        sampleRateHz,
        'sampleRateHz',
        'must be <= $beatMarkerSampleRateHzMax',
      );
    }
    var previous = -1.0;
    for (var i = 0; i < markers.length; i++) {
      final time = markers[i].timeMs;
      if (time <= previous) {
        throw ArgumentError.value(
          time,
          'markers[$i].timeMs',
          'must be strictly increasing',
        );
      }
      if (time > durationMs + beatMarkerMsQuantum) {
        throw ArgumentError.value(
          time,
          'markers[$i].timeMs',
          'must be <= durationMs',
        );
      }
      previous = time;
    }
  }

  /// Closest marker whose timestamp is within [maxWindowMs] of
  /// [timeMs]. Returns `null` when the track is empty or no marker
  /// falls inside the window. Ties (equal distance) keep the earlier
  /// marker.
  BeatMarkerItem? snapToNearestBeat(double timeMs, double maxWindowMs) {
    requireFinite(timeMs, 'timeMs');
    requireFinite(maxWindowMs, 'maxWindowMs');
    if (maxWindowMs < 0.0) {
      throw ArgumentError.value(
        maxWindowMs,
        'maxWindowMs',
        'must be non-negative',
      );
    }
    if (markers.isEmpty) return null;
    BeatMarkerItem? best;
    var bestDistance = double.infinity;
    for (final marker in markers) {
      final distance = (marker.timeMs - timeMs).abs();
      if (distance < bestDistance - beatMarkerUnitEpsilon) {
        best = marker;
        bestDistance = distance;
      }
    }
    if (best == null || bestDistance > maxWindowMs) return null;
    return best;
  }

  /// Convenience wrapper around [snapToNearestBeat] that returns only
  /// the snapped timestamp, or `null` when the window misses.
  double? snapTimeToNearestBeatMs(double timeMs, double maxWindowMs) {
    return snapToNearestBeat(timeMs, maxWindowMs)?.timeMs;
  }

  /// Rhythm cut-point filter: drop markers below [minEnergy] /
  /// [minConfidence], optionally keep only downbeats, then enforce a
  /// minimum spacing by walking the survivors in time order and
  /// keeping the first marker of each pack.
  List<BeatMarkerItem> selectCutPoints({
    double minSpacingMs = 0.0,
    double minEnergy = 0.0,
    double minConfidence = 0.0,
    bool downbeatsOnly = false,
  }) {
    requireFinite(minSpacingMs, 'minSpacingMs');
    if (minSpacingMs < 0.0) {
      throw ArgumentError.value(
        minSpacingMs,
        'minSpacingMs',
        'must be non-negative',
      );
    }
    requireInRange(minEnergy, 'minEnergy', 0.0, 1.0);
    requireInRange(minConfidence, 'minConfidence', 0.0, 1.0);
    final filtered = <BeatMarkerItem>[];
    for (final marker in markers) {
      if (downbeatsOnly && !marker.isDownbeat) continue;
      if (marker.energy < minEnergy) continue;
      if (marker.confidence < minConfidence) continue;
      if (filtered.isNotEmpty &&
          marker.timeMs - filtered.last.timeMs < minSpacingMs) {
        continue;
      }
      filtered.add(marker);
    }
    return List<BeatMarkerItem>.unmodifiable(filtered);
  }

  Map<String, Object?> toJson() => {
    'markers': [for (final marker in markers) marker.toJson()],
    'durationMs': durationMs,
    'estimatedBpm': estimatedBpm,
    'timeSignature': timeSignature.id,
    'sampleRateHz': sampleRateHz,
  };

  String toCanonicalJsonString() => encodeCanonicalBeatJson(toJson());

  static BeatMarkerTrack fromJson(Map<String, Object?> json) {
    final rawMarkers = requireJsonListArg(json, 'markers');
    final markers = <BeatMarkerItem>[];
    for (var i = 0; i < rawMarkers.length; i++) {
      markers.add(
        BeatMarkerItem.fromJson(
          asStringKeyedMap(rawMarkers[i], 'markers[$i]'),
        ),
      );
    }
    return BeatMarkerTrack(
      markers: markers,
      durationMs: requireJsonFiniteArg(json, 'durationMs'),
      estimatedBpm: requireJsonFiniteArg(json, 'estimatedBpm'),
      timeSignature: BeatTimeSignature.fromId(
        requireJsonStringArg(json, 'timeSignature'),
      ),
      sampleRateHz: requireJsonPositiveIntArg(json, 'sampleRateHz'),
    );
  }

  static BeatMarkerTrack fromCanonicalJsonString(String encoded) {
    return BeatMarkerTrack.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'track'),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! BeatMarkerTrack) return false;
    if (other.durationMs != durationMs ||
        other.estimatedBpm != estimatedBpm ||
        other.timeSignature != timeSignature ||
        other.sampleRateHz != sampleRateHz ||
        other.markers.length != markers.length) {
      return false;
    }
    for (var i = 0; i < markers.length; i++) {
      if (other.markers[i] != markers[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    durationMs,
    estimatedBpm,
    timeSignature,
    sampleRateHz,
    Object.hashAll(markers),
  );
}
