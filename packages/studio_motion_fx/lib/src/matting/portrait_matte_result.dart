import 'dart:convert';

import '../json_values.dart';
import 'background_replacement.dart';
import 'portrait_matte_request.dart';

/// Version id for the external local-portrait-matting runner JSON contract.
const String localPortraitMatteSchemaVersion = 'studio.localPortraitMatte.v1';

enum PortraitMatteStatus { available, unavailable, degraded }

/// Honest reason codes used when a matter cannot produce a matte.
abstract final class PortraitMatteUnavailableReasons {
  static const runnerUnavailable = 'runnerUnavailable';
  static const webUnsupported = 'webUnsupported';
  static const runnerMissing = 'runnerMissing';
  static const modelMissing = 'modelMissing';
  static const invalidRequest = 'invalidRequest';
  static const inferenceFailed = 'inferenceFailed';
  static const noForeground = 'noForeground';
}

/// Optional per-frame summary emitted by the Linux runner.
final class PortraitMatteFrameStat {
  PortraitMatteFrameStat({
    required this.index,
    required this.foregroundRatio,
    this.timeMs,
  }) {
    if (index < 0) throw ArgumentError('index must be >= 0');
    if (timeMs != null && timeMs! < 0) {
      throw ArgumentError('timeMs must be >= 0');
    }
    finite(foregroundRatio, 'foregroundRatio');
    if (foregroundRatio < 0 || foregroundRatio > 1) {
      throw ArgumentError('foregroundRatio must be in [0, 1]');
    }
  }

  final int index;
  final int? timeMs;
  final double foregroundRatio;

  Map<String, dynamic> toJson() => {
    'index': index,
    'foregroundRatio': foregroundRatio,
    if (timeMs != null) 'timeMs': timeMs,
  };

  factory PortraitMatteFrameStat.fromJson(Map<String, dynamic> j) =>
      PortraitMatteFrameStat(
        index: number(j['index'] ?? j['frameIndex']).round(),
        foregroundRatio: number(
          j['foregroundRatio'] ?? j['foreground_ratio'] ?? 0,
        ),
        timeMs: j['timeMs'] == null && j['time_ms'] == null
            ? null
            : number(j['timeMs'] ?? j['time_ms']).round(),
      );
}

/// Parsed (or runner-produced) portrait-matting report.
final class PortraitMatteResult {
  PortraitMatteResult({
    required this.available,
    required this.status,
    required this.runnerId,
    required this.modelId,
    required this.performsModelInference,
    required this.frameCount,
    required this.meanForegroundRatio,
    required this.featherRadius,
    required this.backgroundReplacement,
    this.modelLicense = '',
    this.backend = '',
    this.outputRef = '',
    this.reasonCode,
    this.message = '',
    this.honestyNote = defaultHonesty,
    this.mediaRef = '',
    this.width,
    this.height,
    this.fps,
    this.schemaVersion = localPortraitMatteSchemaVersion,
    List<PortraitMatteFrameStat> frames = const [],
  }) : frames = List.unmodifiable(frames) {
    if (schemaVersion != localPortraitMatteSchemaVersion) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion');
    }
    finite(meanForegroundRatio, 'meanForegroundRatio');
    if (meanForegroundRatio < 0 || meanForegroundRatio > 1) {
      throw ArgumentError('meanForegroundRatio must be in [0, 1]');
    }
    finite(featherRadius, 'featherRadius');
    if (featherRadius < 0) {
      throw ArgumentError('featherRadius must be >= 0');
    }
    if (frameCount < 0) throw ArgumentError('frameCount must be >= 0');
    if (fps != null) {
      finite(fps!, 'fps');
      if (fps! < 0) throw ArgumentError('fps must be >= 0');
    }
    if (width != null && width! <= 0) {
      throw ArgumentError('width must be > 0');
    }
    if (height != null && height! <= 0) {
      throw ArgumentError('height must be > 0');
    }
    if (performsModelInference &&
        (!available ||
            runnerId.isEmpty ||
            modelId.isEmpty ||
            frameCount <= 0)) {
      throw ArgumentError(
        'A portrait-matte result must not claim model inference unless '
        'available is true, runnerId and modelId are non-empty, and '
        'frameCount is > 0',
      );
    }
    if (available && status == PortraitMatteStatus.unavailable) {
      throw ArgumentError('Available results cannot use status=unavailable');
    }
    if (!available && status == PortraitMatteStatus.available) {
      throw ArgumentError('Unavailable results cannot use status=available');
    }
  }

  factory PortraitMatteResult.unavailable({
    required String reasonCode,
    String honestyNote = unavailableHonesty,
    String runnerId = 'studio.local_matting.unavailable',
    String modelId = '',
    String modelLicense = '',
    String backend = '',
    String mediaRef = '',
    String message = '',
    String outputRef = '',
    double featherRadius = 0,
    BackgroundReplacementSpec? backgroundReplacement,
    PortraitMatteRequest? request,
  }) => PortraitMatteResult(
    available: false,
    status: PortraitMatteStatus.unavailable,
    runnerId: runnerId,
    modelId: modelId,
    modelLicense: modelLicense,
    backend: backend,
    performsModelInference: false,
    frameCount: 0,
    meanForegroundRatio: 0,
    featherRadius: request?.featherRadius ?? featherRadius,
    backgroundReplacement:
        backgroundReplacement ??
        request?.background ??
        BackgroundReplacementSpec.solidColor('#000000'),
    outputRef: outputRef,
    reasonCode: reasonCode,
    message: message,
    honestyNote: honestyNote,
    mediaRef: mediaRef.isNotEmpty ? mediaRef : (request?.mediaRef ?? ''),
  );

  final bool available;
  final PortraitMatteStatus status;
  final String runnerId, modelId, modelLicense, backend;
  final bool performsModelInference;
  final int frameCount;
  final double meanForegroundRatio;
  final double featherRadius;
  final BackgroundReplacementSpec backgroundReplacement;
  final String outputRef;
  final String? reasonCode;
  final String message, honestyNote, mediaRef;
  final int? width, height;
  final double? fps;
  final String schemaVersion;
  final List<PortraitMatteFrameStat> frames;

  static const defaultHonesty =
      'Local open-source portrait matte produced by an explicit runner. '
      'This is not a cloud AI service and is not a claim of production-grade '
      'studio keying on every subject or lighting condition.';

  static const unavailableHonesty =
      'Local portrait matting is unavailable. No alpha mask or background '
      'replacement was invented. Callers should leave the source media unchanged.';

  static const inferenceHonesty =
      'The alpha mask came from a real local open-source ONNX human-'
      'segmentation runner that executed model inference. This is not a cloud '
      'AI service, not Adobe/RVM/MODNet binary compatibility, and not official '
      'platform portrait segmentation.';

  /// True only when a named runner actually performed inference on ≥1 frame.
  bool get canClaimModelInference =>
      available &&
      performsModelInference &&
      runnerId.isNotEmpty &&
      modelId.isNotEmpty &&
      frameCount > 0;

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'available': available,
    'status': status.name,
    'runnerId': runnerId,
    'modelId': modelId,
    'modelLicense': modelLicense,
    'backend': backend,
    'performsModelInference': performsModelInference,
    'frameCount': frameCount,
    'meanForegroundRatio': meanForegroundRatio,
    'featherRadius': featherRadius,
    'backgroundReplacement': backgroundReplacement.toJson(),
    'outputRef': outputRef,
    'honestyNote': honestyNote,
    'message': message,
    if (reasonCode != null) 'reasonCode': reasonCode,
    if (mediaRef.isNotEmpty) 'mediaRef': mediaRef,
    if (width != null) 'width': width,
    if (height != null) 'height': height,
    if (fps != null) 'fps': fps,
    if (frames.isNotEmpty) 'frames': frames.map((f) => f.toJson()).toList(),
  };

  factory PortraitMatteResult.fromJson(Map<String, dynamic> j) =>
      LocalPortraitMatteJsonParser.parse(j);
}

/// Deterministic parser for `studio.localPortraitMatte.v1` runner output.
abstract final class LocalPortraitMatteJsonParser {
  static PortraitMatteResult parse(Object? raw) {
    final j = object(raw);
    final schema =
        j['schemaVersion'] as String? ??
        (j['version'] == 1 ? localPortraitMatteSchemaVersion : null);
    if (schema != localPortraitMatteSchemaVersion) {
      throw FormatException(
        'Expected schemaVersion $localPortraitMatteSchemaVersion',
      );
    }
    final frames = <PortraitMatteFrameStat>[
      for (final item in (j['frames'] as List? ?? const []))
        PortraitMatteFrameStat.fromJson(object(item)),
    ];
    final available = j['available'] as bool? ?? false;
    final statusName = j['status'] as String?;
    final status = statusName == null
        ? (available
              ? PortraitMatteStatus.available
              : PortraitMatteStatus.unavailable)
        : PortraitMatteStatus.values.byName(statusName);
    final backgroundRaw =
        j['backgroundReplacement'] ??
        j['background_replacement'] ??
        j['background'];
    if (backgroundRaw == null) {
      throw const FormatException(
        'Portrait matte report is missing backgroundReplacement',
      );
    }
    return PortraitMatteResult(
      available: available,
      status: status,
      runnerId: j['runnerId'] as String? ?? j['runner_id'] as String? ?? '',
      modelId: j['modelId'] as String? ?? j['model_id'] as String? ?? '',
      modelLicense:
          j['modelLicense'] as String? ?? j['model_license'] as String? ?? '',
      backend: j['backend'] as String? ?? '',
      performsModelInference:
          j['performsModelInference'] as bool? ??
          j['performs_model_inference'] as bool? ??
          false,
      frameCount: number(j['frameCount'] ?? j['frame_count'] ?? 0).round(),
      meanForegroundRatio: number(
        j['meanForegroundRatio'] ?? j['mean_foreground_ratio'] ?? 0,
      ),
      featherRadius: number(j['featherRadius'] ?? j['feather_radius'] ?? 0),
      backgroundReplacement: BackgroundReplacementSpec.fromJson(
        object(backgroundRaw),
      ),
      outputRef: j['outputRef'] as String? ?? j['output_ref'] as String? ?? '',
      reasonCode:
          j['reasonCode'] as String? ??
          j['reason_code'] as String? ??
          j['unavailableReasonCode'] as String?,
      message: j['message'] as String? ?? '',
      honestyNote:
          j['honestyNote'] as String? ??
          j['honesty_note'] as String? ??
          j['honesty'] as String? ??
          PortraitMatteResult.defaultHonesty,
      mediaRef: j['mediaRef'] as String? ?? j['media_ref'] as String? ?? '',
      width: _optionalInt(j['width']),
      height: _optionalInt(j['height']),
      fps: j['fps'] == null ? null : number(j['fps']),
      schemaVersion: localPortraitMatteSchemaVersion,
      frames: frames,
    );
  }

  static PortraitMatteResult parseString(String jsonText) =>
      parse(jsonDecode(jsonText));
}

int? _optionalInt(Object? value) {
  if (value == null) return null;
  return number(value).round();
}
