import '../json_values.dart';
import 'background_replacement.dart';

/// Request sent to a [LocalPortraitMatter]. Identifiers are opaque strings;
/// this contract never opens files or imports `dart:io`.
final class PortraitMatteRequest {
  PortraitMatteRequest({
    required this.mediaRef,
    required this.background,
    this.featherRadius = 0,
    this.targetFps,
    this.maxFrames,
    this.preferredModelId,
  }) {
    validate();
  }

  final String mediaRef;
  final BackgroundReplacementSpec background;
  final double featherRadius;
  final double? targetFps;
  final int? maxFrames;
  final String? preferredModelId;

  /// Re-check constructor invariants. Newly constructed requests are valid.
  void validate() {
    if (mediaRef.isEmpty) {
      throw ArgumentError('mediaRef must not be empty');
    }
    finite(featherRadius, 'featherRadius');
    if (featherRadius < 0) {
      throw ArgumentError('featherRadius must be >= 0');
    }
    if (targetFps != null) {
      finite(targetFps!, 'targetFps');
      if (targetFps! <= 0) throw ArgumentError('targetFps must be > 0');
    }
    if (maxFrames != null && maxFrames! <= 0) {
      throw ArgumentError('maxFrames must be >= 1');
    }
  }

  Map<String, dynamic> toJson() => {
    'mediaRef': mediaRef,
    'background': background.toJson(),
    'featherRadius': featherRadius,
    if (targetFps != null) 'targetFps': targetFps,
    if (maxFrames != null) 'maxFrames': maxFrames,
    if (preferredModelId != null) 'preferredModelId': preferredModelId,
  };

  factory PortraitMatteRequest.fromJson(Map<String, dynamic> j) =>
      PortraitMatteRequest(
        mediaRef: (j['mediaRef'] as String?) ?? '',
        background: BackgroundReplacementSpec.fromJson(
          object(j['background'] ?? j['backgroundReplacement']),
        ),
        featherRadius: j['featherRadius'] == null && j['feather_radius'] == null
            ? 0
            : number(j['featherRadius'] ?? j['feather_radius']),
        targetFps: j['targetFps'] == null && j['target_fps'] == null
            ? null
            : number(j['targetFps'] ?? j['target_fps']),
        maxFrames: _optionalPositiveInt(j['maxFrames'] ?? j['max_frames']),
        preferredModelId:
            j['preferredModelId'] as String? ??
            j['preferred_model_id'] as String?,
      );
}

int? _optionalPositiveInt(Object? value) {
  if (value == null) return null;
  return number(value).round();
}
