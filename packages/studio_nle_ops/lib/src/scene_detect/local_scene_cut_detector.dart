import 'scene_cut_detect_request.dart';
import 'scene_cut_detect_result.dart';

/// Web-safe scene-cut detection contract. Implementations must not import
/// `dart:io`. Real inference / OpenCV work happens in the Linux runner
/// (`tools/local_scene/detect_scenes.py`); this isolate only carries the
/// result or an honest unavailable fallback.
abstract interface class LocalSceneCutDetector {
  String get engineId;
  bool get isAvailable;
  bool get performsModelInference;
  String get availabilityNote;
  Future<SceneCutDetectResult> detect(SceneCutDetectRequest request);
}

/// Honest degradation when running on Web or when no local runner is bound.
final class UnavailableLocalSceneCutDetector implements LocalSceneCutDetector {
  const UnavailableLocalSceneCutDetector({
    this.reasonCode = SceneCutUnavailableReasons.runnerUnavailable,
    this.availabilityNote = defaultAvailabilityNote,
    this.engineId = 'studio.local_scene.unavailable',
  });

  static const defaultAvailabilityNote =
      'No local scene-cut detector is bound in this isolate. The Web-safe '
      'studio_nle_ops contract does not inspect video files or touch the '
      'filesystem; callers may parse runner JSON separately or leave the '
      'source clip unsplit.';

  @override
  final String engineId;
  final String reasonCode;
  @override
  final String availabilityNote;
  @override
  bool get isAvailable => false;
  @override
  bool get performsModelInference => false;

  @override
  Future<SceneCutDetectResult> detect(SceneCutDetectRequest request) async {
    request.validate();
    return SceneCutDetectResult.unavailable(
      reasonCode: reasonCode,
      engineId: engineId,
      message: 'Local scene-cut detection is not available ($reasonCode).',
      honestyNote:
          '${SceneCutDetectResult.unavailableHonesty} Reason: $reasonCode. '
          '$availabilityNote',
      mediaRef: request.mediaRef,
      threshold: request.sensitivityThreshold,
      minSceneDurationMs: request.minSceneDurationMs,
    );
  }
}
