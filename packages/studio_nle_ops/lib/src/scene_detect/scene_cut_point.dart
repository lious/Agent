import 'json_values.dart';

/// A single detected (or planner-supplied) scene cut.
final class SceneCutPoint {
  SceneCutPoint({
    required this.timestampMs,
    required this.confidence,
    this.frameIndex,
    this.score,
    this.histDiff,
    this.frameDiff,
    this.reason,
  }) {
    if (timestampMs < 0) {
      throw ArgumentError('timestampMs must be >= 0');
    }
    finite(confidence, 'confidence');
    if (confidence < 0 || confidence > 1) {
      throw ArgumentError('confidence must be in [0, 1]');
    }
    if (frameIndex != null && frameIndex! < 0) {
      throw ArgumentError('frameIndex must be >= 0');
    }
    if (score != null) {
      finite(score!, 'score');
      if (score! < 0) throw ArgumentError('score must be >= 0');
    }
    if (histDiff != null) {
      finite(histDiff!, 'histDiff');
      if (histDiff! < 0 || histDiff! > 1) {
        throw ArgumentError('histDiff must be in [0, 1]');
      }
    }
    if (frameDiff != null) {
      finite(frameDiff!, 'frameDiff');
      if (frameDiff! < 0 || frameDiff! > 1) {
        throw ArgumentError('frameDiff must be in [0, 1]');
      }
    }
  }

  final int timestampMs;
  final double confidence;
  final int? frameIndex;
  final double? score;
  final double? histDiff;
  final double? frameDiff;
  final String? reason;

  Map<String, dynamic> toJson() => {
    'timestampMs': timestampMs,
    'confidence': confidence,
    if (frameIndex != null) 'frameIndex': frameIndex,
    if (score != null) 'score': score,
    if (histDiff != null) 'histDiff': histDiff,
    if (frameDiff != null) 'frameDiff': frameDiff,
    if (reason != null) 'reason': reason,
  };

  factory SceneCutPoint.fromJson(Map<String, dynamic> j) {
    final scoreRaw = j['score'];
    final confidenceRaw = j['confidence'] ?? scoreRaw ?? 1;
    return SceneCutPoint(
      timestampMs: number(j['timestampMs'] ?? j['timestamp_ms']).round(),
      confidence: number(confidenceRaw).clamp(0, 1).toDouble(),
      frameIndex: j['frameIndex'] == null && j['frame_index'] == null
          ? null
          : number(j['frameIndex'] ?? j['frame_index']).round(),
      score: scoreRaw == null ? null : number(scoreRaw),
      histDiff: j['histDiff'] == null && j['hist_diff'] == null
          ? null
          : number(j['histDiff'] ?? j['hist_diff']),
      frameDiff: j['frameDiff'] == null && j['frame_diff'] == null
          ? null
          : number(j['frameDiff'] ?? j['frame_diff']),
      reason: j['reason'] as String?,
    );
  }

  SceneCutPoint.fromTimestamp(int timestampMs, {double confidence = 1})
    : this(timestampMs: timestampMs, confidence: confidence);

  @override
  bool operator ==(Object other) =>
      other is SceneCutPoint &&
      other.timestampMs == timestampMs &&
      other.confidence == confidence &&
      other.frameIndex == frameIndex &&
      other.score == score &&
      other.histDiff == histDiff &&
      other.frameDiff == frameDiff &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(
    timestampMs,
    confidence,
    frameIndex,
    score,
    histDiff,
    frameDiff,
    reason,
  );
}
