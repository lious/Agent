/// Beat-sync cut plan, cut points, shot segments, and duration stats.
/// Pure Dart, web-safe: no dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import '../codes.dart';
import 'policy.dart';

/// One planned cut (including the timeline start and end sentinels).
final class BeatSyncCutPoint {
  const BeatSyncCutPoint({
    required this.timeSeconds,
    required this.reason,
    required this.recommendedTransition,
    this.isStrongBeat = false,
    this.strength,
    this.confidence,
    this.sourceSampleIndex,
  });

  final double timeSeconds;
  final BeatSyncCutReason reason;
  final BeatSyncTransitionType recommendedTransition;
  final bool isStrongBeat;
  final double? strength;
  final double? confidence;
  final int? sourceSampleIndex;

  Map<String, Object?> toJson() => {
    'timeSeconds': timeSeconds,
    'reason': reason.wireName,
    'recommendedTransition': recommendedTransition.wireName,
    'isStrongBeat': isStrongBeat,
    if (strength != null) 'strength': strength,
    if (confidence != null) 'confidence': confidence,
    if (sourceSampleIndex != null) 'sourceSampleIndex': sourceSampleIndex,
  };

  factory BeatSyncCutPoint.fromJson(Map<String, Object?> json) {
    return BeatSyncCutPoint(
      timeSeconds: _asDouble(json['timeSeconds'], 'beatSync.cut.timeSeconds'),
      reason: BeatSyncCutReasonWire.parse(
        _asString(json['reason'], 'beatSync.cut.reason'),
      ),
      recommendedTransition: BeatSyncTransitionTypeWire.parse(
        _asString(
          json['recommendedTransition'],
          'beatSync.cut.recommendedTransition',
        ),
        path: 'beatSync.cut.recommendedTransition',
      ),
      isStrongBeat: json['isStrongBeat'] == true,
      strength: json['strength'] == null
          ? null
          : _asDouble(json['strength'], 'beatSync.cut.strength'),
      confidence: json['confidence'] == null
          ? null
          : _asDouble(json['confidence'], 'beatSync.cut.confidence'),
      sourceSampleIndex: json['sourceSampleIndex'] == null
          ? null
          : _asInt(json['sourceSampleIndex'], 'beatSync.cut.sourceSampleIndex'),
    );
  }
}

/// One kept shot between two consecutive [BeatSyncCutPoint]s.
final class BeatSyncShotSegment {
  const BeatSyncShotSegment({
    required this.index,
    required this.startSeconds,
    required this.endSeconds,
    required this.startReason,
    required this.endReason,
    required this.entryTransition,
    this.startsOnStrongBeat = false,
  });

  final int index;
  final double startSeconds;
  final double endSeconds;
  final BeatSyncCutReason startReason;
  final BeatSyncCutReason endReason;
  final BeatSyncTransitionType entryTransition;
  final bool startsOnStrongBeat;

  double get durationSeconds => endSeconds - startSeconds;

  Map<String, Object?> toJson() => {
    'index': index,
    'startSeconds': startSeconds,
    'endSeconds': endSeconds,
    'durationSeconds': durationSeconds,
    'startReason': startReason.wireName,
    'endReason': endReason.wireName,
    'entryTransition': entryTransition.wireName,
    'startsOnStrongBeat': startsOnStrongBeat,
  };

  factory BeatSyncShotSegment.fromJson(Map<String, Object?> json) {
    final start = _asDouble(json['startSeconds'], 'beatSync.shot.startSeconds');
    final end = _asDouble(json['endSeconds'], 'beatSync.shot.endSeconds');
    return BeatSyncShotSegment(
      index: _asInt(json['index'], 'beatSync.shot.index'),
      startSeconds: start,
      endSeconds: end,
      startReason: BeatSyncCutReasonWire.parse(
        _asString(json['startReason'], 'beatSync.shot.startReason'),
        path: 'beatSync.shot.startReason',
      ),
      endReason: BeatSyncCutReasonWire.parse(
        _asString(json['endReason'], 'beatSync.shot.endReason'),
        path: 'beatSync.shot.endReason',
      ),
      entryTransition: BeatSyncTransitionTypeWire.parse(
        _asString(json['entryTransition'], 'beatSync.shot.entryTransition'),
        path: 'beatSync.shot.entryTransition',
      ),
      startsOnStrongBeat: json['startsOnStrongBeat'] == true,
    );
  }
}

/// Aggregate duration statistics for a [BeatSyncCutPlan].
final class BeatSyncCutPlanStats {
  const BeatSyncCutPlanStats({
    required this.markerCount,
    required this.cutPointCount,
    required this.interiorCutCount,
    required this.shotCount,
    required this.totalDurationSec,
    required this.minShotDurationSec,
    required this.maxShotDurationSec,
    required this.meanShotDurationSec,
  });

  final int markerCount;
  final int cutPointCount;
  final int interiorCutCount;
  final int shotCount;
  final double totalDurationSec;
  final double minShotDurationSec;
  final double maxShotDurationSec;
  final double meanShotDurationSec;

  Map<String, Object?> toJson() => {
    'markerCount': markerCount,
    'cutPointCount': cutPointCount,
    'interiorCutCount': interiorCutCount,
    'shotCount': shotCount,
    'totalDurationSec': totalDurationSec,
    'minShotDurationSec': minShotDurationSec,
    'maxShotDurationSec': maxShotDurationSec,
    'meanShotDurationSec': meanShotDurationSec,
  };

  factory BeatSyncCutPlanStats.fromJson(Map<String, Object?> json) {
    return BeatSyncCutPlanStats(
      markerCount: _asInt(json['markerCount'], 'beatSync.stats.markerCount'),
      cutPointCount: _asInt(
        json['cutPointCount'],
        'beatSync.stats.cutPointCount',
      ),
      interiorCutCount: _asInt(
        json['interiorCutCount'],
        'beatSync.stats.interiorCutCount',
      ),
      shotCount: _asInt(json['shotCount'], 'beatSync.stats.shotCount'),
      totalDurationSec: _asDouble(
        json['totalDurationSec'],
        'beatSync.stats.totalDurationSec',
      ),
      minShotDurationSec: _asDouble(
        json['minShotDurationSec'],
        'beatSync.stats.minShotDurationSec',
      ),
      maxShotDurationSec: _asDouble(
        json['maxShotDurationSec'],
        'beatSync.stats.maxShotDurationSec',
      ),
      meanShotDurationSec: _asDouble(
        json['meanShotDurationSec'],
        'beatSync.stats.meanShotDurationSec',
      ),
    );
  }
}

/// Deterministically ordered beat-sync cut plan.
final class BeatSyncCutPlan {
  BeatSyncCutPlan({
    required List<BeatSyncCutPoint> points,
    required List<BeatSyncShotSegment> segments,
    required this.stats,
    required this.policy,
    required this.totalDurationSec,
  }) : points = _sortedPoints(points),
       segments = List<BeatSyncShotSegment>.unmodifiable(
         List<BeatSyncShotSegment>.from(segments)
           ..sort((a, b) => a.index.compareTo(b.index)),
       ) {
    if (!totalDurationSec.isFinite || totalDurationSec <= 0) {
      throw const StudioException(
        dspUnsupportedLayout,
        'beatSync.totalDurationSec',
      );
    }
  }

  final List<BeatSyncCutPoint> points;
  final List<BeatSyncShotSegment> segments;
  final BeatSyncCutPlanStats stats;
  final BeatSyncCutPolicy policy;
  final double totalDurationSec;

  int get shotCount => segments.length;
  int get interiorCutCount => points.length >= 2 ? points.length - 2 : 0;

  Map<String, Object?> toJson() => {
    'totalDurationSec': totalDurationSec,
    'policy': policy.toJson(),
    'points': [for (final point in points) point.toJson()],
    'segments': [for (final segment in segments) segment.toJson()],
    'stats': stats.toJson(),
  };

  factory BeatSyncCutPlan.fromJson(Map<String, Object?> json) {
    final policy = BeatSyncCutPolicy.fromJson(
      _asMap(json['policy'], 'beatSync.policy'),
    );
    final points = [
      for (final item in _asList(json['points'], 'beatSync.points'))
        BeatSyncCutPoint.fromJson(_asMap(item, 'beatSync.cut')),
    ];
    final segments = [
      for (final item in _asList(json['segments'], 'beatSync.segments'))
        BeatSyncShotSegment.fromJson(_asMap(item, 'beatSync.shot')),
    ];
    return BeatSyncCutPlan(
      points: points,
      segments: segments,
      stats: BeatSyncCutPlanStats.fromJson(
        _asMap(json['stats'], 'beatSync.stats'),
      ),
      policy: policy,
      totalDurationSec: _asDouble(
        json['totalDurationSec'],
        'beatSync.totalDurationSec',
      ),
    );
  }

  static List<BeatSyncCutPoint> _sortedPoints(List<BeatSyncCutPoint> points) {
    final copy = List<BeatSyncCutPoint>.from(points);
    copy.sort((a, b) {
      final time = a.timeSeconds.compareTo(b.timeSeconds);
      if (time != 0) return time;
      return a.reason.index.compareTo(b.reason.index);
    });
    return List<BeatSyncCutPoint>.unmodifiable(copy);
  }
}

String _asString(Object? raw, String path) {
  if (raw is String && raw.isNotEmpty) return raw;
  throw StudioException(dspUnsupportedLayout, path);
}

int _asInt(Object? raw, String path) {
  if (raw is int) return raw;
  if (raw is num && raw == raw.roundToDouble()) return raw.toInt();
  throw StudioException(dspUnsupportedLayout, path);
}

double _asDouble(Object? raw, String path) {
  if (raw is num) return raw.toDouble();
  throw StudioException(dspUnsupportedLayout, path);
}

Map<String, Object?> _asMap(Object? raw, String path) {
  if (raw is Map<String, Object?>) return raw;
  if (raw is Map) {
    return {for (final entry in raw.entries) entry.key.toString(): entry.value};
  }
  throw StudioException(dspUnsupportedLayout, path);
}

List<Object?> _asList(Object? raw, String path) {
  if (raw is List) return [for (final item in raw) item];
  throw StudioException(dspUnsupportedLayout, path);
}
