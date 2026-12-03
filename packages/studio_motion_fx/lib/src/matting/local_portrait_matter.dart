import 'portrait_matte_request.dart';
import 'portrait_matte_result.dart';

/// Web-safe portrait-matting contract. Implementations must not import `dart:io`.
abstract interface class LocalPortraitMatter {
  String get runnerId;
  bool get isAvailable;
  bool get performsModelInference;
  String get availabilityNote;
  Future<PortraitMatteResult> matte(PortraitMatteRequest request);
}

/// Honest degradation when running on Web or when no local ONNX runner exists.
final class UnavailableLocalPortraitMatter implements LocalPortraitMatter {
  const UnavailableLocalPortraitMatter({
    this.reasonCode = PortraitMatteUnavailableReasons.runnerUnavailable,
    this.availabilityNote = defaultAvailabilityNote,
    this.runnerId = 'studio.local_matting.unavailable',
  });

  static const defaultAvailabilityNote =
      'No local portrait-matting runner is bound in this isolate. The Web-safe '
      'studio_motion_fx contract does not load ONNX models or touch the '
      'filesystem; callers may parse runner JSON separately or leave the '
      'source media unchanged.';

  @override
  final String runnerId;
  final String reasonCode;
  @override
  final String availabilityNote;
  @override
  bool get isAvailable => false;
  @override
  bool get performsModelInference => false;

  @override
  Future<PortraitMatteResult> matte(PortraitMatteRequest request) async =>
      PortraitMatteResult.unavailable(
        reasonCode: reasonCode,
        runnerId: runnerId,
        request: request,
        message: 'Local portrait matting is not available ($reasonCode).',
        honestyNote:
            '${PortraitMatteResult.unavailableHonesty} Reason: $reasonCode. '
            '$availabilityNote',
      );
}
