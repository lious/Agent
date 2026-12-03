import 'dart:convert';

import 'json_values.dart';
import 'tracking.dart';

/// Version id for the external local-vision runner JSON contract.
const String localVisionTrackSchemaVersion = 'studio.localVisionTrack.v1';

enum VisionSubjectPreference { auto, face, person, salient }

enum VisionTrackStatus { available, unavailable, degraded }

/// Documented detection-source labels written by the Linux runner.
abstract final class VisionDetectionSources {
  static const yunet = 'yunet';
  static const hog = 'hog';
  static const salient = 'salient';
  static const motion = 'motion';
  static const kalmanHold = 'kalman_hold';

  static bool isModelSource(String source) => source == yunet || source == hog;
}

/// Honest reason codes used when a tracker cannot produce detections.
abstract final class VisionUnavailableReasons {
  static const runnerUnavailable = 'runnerUnavailable';
  static const webUnsupported = 'webUnsupported';
  static const runnerMissing = 'runnerMissing';
  static const modelMissing = 'modelMissing';
  static const noDetections = 'noDetections';
  static const invalidRequest = 'invalidRequest';
}

/// Request sent to a [LocalVisionTracker]. Identifiers are opaque strings;
/// this contract never opens files or imports `dart:io`.
final class VisionTrackRequest {
  VisionTrackRequest({
    required this.mediaRef,
    this.startTimeMs,
    this.endTimeMs,
    this.sampleFps,
    this.subjectPreference = VisionSubjectPreference.auto,
    this.confidenceThreshold = 0.5,
    this.preferredRunnerId,
    this.preferredModelId,
  }) {
    if (mediaRef.isEmpty) {
      throw ArgumentError('mediaRef must not be empty');
    }
    if (startTimeMs != null && startTimeMs! < 0) {
      throw ArgumentError('startTimeMs must be >= 0');
    }
    if (endTimeMs != null && endTimeMs! < 0) {
      throw ArgumentError('endTimeMs must be >= 0');
    }
    if (startTimeMs != null && endTimeMs != null && endTimeMs! < startTimeMs!) {
      throw ArgumentError('endTimeMs must be >= startTimeMs');
    }
    if (sampleFps != null) {
      finite(sampleFps!, 'sampleFps');
      if (sampleFps! <= 0) throw ArgumentError('sampleFps must be > 0');
    }
    finite(confidenceThreshold, 'confidenceThreshold');
    if (confidenceThreshold < 0 || confidenceThreshold > 1) {
      throw ArgumentError('confidenceThreshold must be in [0, 1]');
    }
  }

  final String mediaRef;
  final int? startTimeMs, endTimeMs;
  final double? sampleFps;
  final VisionSubjectPreference subjectPreference;
  final double confidenceThreshold;
  final String? preferredRunnerId, preferredModelId;

  Map<String, dynamic> toJson() => {
    'mediaRef': mediaRef,
    if (startTimeMs != null) 'startTimeMs': startTimeMs,
    if (endTimeMs != null) 'endTimeMs': endTimeMs,
    if (sampleFps != null) 'sampleFps': sampleFps,
    'subjectPreference': subjectPreference.name,
    'confidenceThreshold': confidenceThreshold,
    if (preferredRunnerId != null) 'preferredRunnerId': preferredRunnerId,
    if (preferredModelId != null) 'preferredModelId': preferredModelId,
  };

  factory VisionTrackRequest.fromJson(Map<String, dynamic> j) =>
      VisionTrackRequest(
        mediaRef: j['mediaRef'] as String,
        startTimeMs: _optionalInt(j['startTimeMs']),
        endTimeMs: _optionalInt(j['endTimeMs']),
        sampleFps: j['sampleFps'] == null ? null : number(j['sampleFps']),
        subjectPreference: VisionSubjectPreference.values.byName(
          j['subjectPreference'] as String? ?? 'auto',
        ),
        confidenceThreshold: j['confidenceThreshold'] == null
            ? 0.5
            : number(j['confidenceThreshold']),
        preferredRunnerId: j['preferredRunnerId'] as String?,
        preferredModelId: j['preferredModelId'] as String?,
      );
}

/// Normalized axis-aligned box in the unit frame. Values are clamped to `[0, 1]`.
final class VisionDetectionBox {
  VisionDetectionBox(this.x, this.y, this.width, this.height) {
    finite(x, 'x');
    finite(y, 'y');
    finite(width, 'width');
    finite(height, 'height');
    if (x < 0 ||
        y < 0 ||
        width <= 0 ||
        height <= 0 ||
        x + width > 1 + 1e-12 ||
        y + height > 1 + 1e-12) {
      throw ArgumentError('Detection box escapes the unit frame');
    }
  }

  /// Clamp a possibly-unnormalized box into the unit frame.
  factory VisionDetectionBox.clamped(
    double x,
    double y,
    double width,
    double height,
  ) {
    finite(x, 'x');
    finite(y, 'y');
    finite(width, 'width');
    finite(height, 'height');
    var left = x, top = y, w = width, h = height;
    if (w < 0) {
      left += w;
      w = -w;
    }
    if (h < 0) {
      top += h;
      h = -h;
    }
    final right = (left + w).clamp(0.0, 1.0).toDouble();
    final bottom = (top + h).clamp(0.0, 1.0).toDouble();
    left = left.clamp(0.0, 1.0).toDouble();
    top = top.clamp(0.0, 1.0).toDouble();
    w = right - left;
    h = bottom - top;
    if (w <= 1e-12 || h <= 1e-12) {
      throw ArgumentError('Detection box collapsed inside the unit frame');
    }
    return VisionDetectionBox(left, top, w, h);
  }

  final double x, y, width, height;
  double get centerX => x + width / 2;
  double get centerY => y + height / 2;
  List<double> toJson() => [x, y, width, height];

  factory VisionDetectionBox.fromJson(Object? j) {
    if (j is Map) {
      final m = object(j);
      return VisionDetectionBox.clamped(
        number(m['x']),
        number(m['y']),
        number(m['width']),
        number(m['height']),
      );
    }
    final l = j as List;
    if (l.length != 4) throw const FormatException('Invalid detection box');
    return VisionDetectionBox.clamped(
      number(l[0]),
      number(l[1]),
      number(l[2]),
      number(l[3]),
    );
  }
}

/// One sampled frame of a local vision track.
final class VisionTrackFrame {
  VisionTrackFrame({
    required this.timeMs,
    int? ptsUs,
    this.box,
    this.confidence = 0,
    this.label = '',
    this.source = '',
    this.available = true,
  }) : ptsUs = ptsUs ?? timeMs * 1000 {
    if (timeMs < 0) throw ArgumentError('timeMs must be >= 0');
    if (this.ptsUs < 0) throw ArgumentError('ptsUs must be >= 0');
    finite(confidence, 'confidence');
    if (confidence < 0 || confidence > 1) {
      throw ArgumentError('confidence must be in [0, 1]');
    }
    if (available && box == null) {
      throw ArgumentError('Available frames must include a detection box');
    }
  }

  final int timeMs, ptsUs;
  final VisionDetectionBox? box;
  final double confidence;
  final String label, source;
  final bool available;

  /// Seconds, matching [MotionTrackSample.time] used by 6.03 auto-reframe.
  double get timeSeconds => timeMs / 1000.0;

  bool get isUsable => available && box != null && confidence > 0;

  Map<String, dynamic> toJson() => {
    'timeMs': timeMs,
    'ptsUs': ptsUs,
    if (box != null) 'box': box!.toJson(),
    'confidence': confidence,
    'label': label,
    'source': source,
    'available': available,
  };

  factory VisionTrackFrame.fromJson(Map<String, dynamic> j) {
    final timeMs = _frameTimeMs(j);
    final rawBox =
        j['box'] ??
        (j.containsKey('x') ? [j['x'], j['y'], j['width'], j['height']] : null);
    VisionDetectionBox? box;
    if (rawBox != null) {
      box = VisionDetectionBox.fromJson(rawBox);
    }
    return VisionTrackFrame(
      timeMs: timeMs,
      ptsUs: _optionalInt(j['ptsUs']),
      box: box,
      confidence: j['confidence'] == null ? 0 : number(j['confidence']),
      label: j['label'] as String? ?? '',
      source: j['source'] as String? ?? '',
      available: j['available'] as bool? ?? box != null,
    );
  }
}

/// Parsed (or runner-produced) subject track, convertible to [MotionTrackPath].
final class VisionTrackResult {
  VisionTrackResult({
    required this.available,
    required this.status,
    required this.runnerId,
    required this.modelId,
    required this.performsModelInference,
    required List<VisionTrackFrame> frames,
    this.modelLicense = '',
    this.backend = '',
    this.honesty = defaultHonesty,
    this.unavailableReasonCode,
    this.mediaRef = '',
    this.sourceWidth,
    this.sourceHeight,
    this.schemaVersion = localVisionTrackSchemaVersion,
    double? averageConfidence,
  }) : frames = List.unmodifiable(frames),
       averageConfidence = averageConfidence ?? _meanConfidence(frames) {
    if (schemaVersion != localVisionTrackSchemaVersion) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion');
    }
    finite(this.averageConfidence, 'averageConfidence');
    if (this.averageConfidence < 0 || this.averageConfidence > 1) {
      throw ArgumentError('averageConfidence must be in [0, 1]');
    }
    for (var i = 0; i < frames.length; i++) {
      if (i > 0 && frames[i].timeMs <= frames[i - 1].timeMs) {
        throw ArgumentError(
          'Vision frames must be strictly increasing in time',
        );
      }
    }
    if (performsModelInference && (runnerId.isEmpty || modelId.isEmpty)) {
      throw ArgumentError(
        'A vision result must not claim model inference without runnerId and modelId',
      );
    }
    if (available && status == VisionTrackStatus.unavailable) {
      throw ArgumentError('Available results cannot use status=unavailable');
    }
    if (!available && status == VisionTrackStatus.available) {
      throw ArgumentError('Unavailable results cannot use status=available');
    }
  }

  factory VisionTrackResult.unavailable({
    required String reasonCode,
    String honesty = unavailableHonesty,
    String runnerId = 'studio.local_vision.unavailable',
    String modelId = '',
    String modelLicense = '',
    String backend = '',
    String mediaRef = '',
    VisionTrackRequest? request,
  }) => VisionTrackResult(
    available: false,
    status: VisionTrackStatus.unavailable,
    runnerId: runnerId,
    modelId: modelId,
    modelLicense: modelLicense,
    backend: backend,
    performsModelInference: false,
    frames: const [],
    honesty: honesty,
    unavailableReasonCode: reasonCode,
    mediaRef: mediaRef.isNotEmpty ? mediaRef : (request?.mediaRef ?? ''),
    averageConfidence: 0,
  );

  final bool available;
  final VisionTrackStatus status;
  final String runnerId, modelId, modelLicense, backend, honesty;
  final bool performsModelInference;
  final List<VisionTrackFrame> frames;
  final String? unavailableReasonCode;
  final String mediaRef;
  final int? sourceWidth, sourceHeight;
  final String schemaVersion;
  final double averageConfidence;

  static const defaultHonesty =
      'Local open-source vision track produced by an explicit runner. '
      'Boxes are normalized detections or honest holds, not a claim of '
      'general-purpose cloud AI or official platform subject detection.';

  static const unavailableHonesty =
      'Local vision tracking is unavailable. No detection boxes were invented. '
      'Callers should fall back to rule-based AutoReframePlanner centering.';

  static const inferenceHonesty =
      'Subject boxes came from a real local open-source vision runner that '
      'executed model or detector inference. This is not a cloud AI service '
      'and is not official platform subject detection.';

  int get usableFrameCount => frames.where((f) => f.isUsable).length;

  /// True only when a named runner actually performed inference and returned
  /// at least one usable detection frame.
  bool get canClaimModelInference =>
      available &&
      performsModelInference &&
      runnerId.isNotEmpty &&
      modelId.isNotEmpty &&
      usableFrameCount > 0;

  MotionTrackPath toMotionTrackPath() {
    final samples = <MotionTrackSample>[];
    for (final frame in frames) {
      final box = frame.box;
      if (box == null) continue;
      samples.add(
        MotionTrackSample(
          time: frame.timeSeconds,
          position: MotionPoint(box.centerX, box.centerY),
          scale: box.width.clamp(1e-6, 1.0).toDouble(),
          confidence: frame.confidence,
          occluded: !frame.isUsable,
        ),
      );
    }
    if (samples.isEmpty) {
      throw ArgumentError(
        'VisionTrackResult has no boxed frames to convert into a MotionTrackPath',
      );
    }
    return MotionTrackPath(
      samples: samples,
      provenance: TrackingProvenance.localVision,
    );
  }

  MotionTrackPath? tryToMotionTrackPath() {
    try {
      return toMotionTrackPath();
    } on ArgumentError {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'available': available,
    'status': status.name,
    'runnerId': runnerId,
    'modelId': modelId,
    'modelLicense': modelLicense,
    'backend': backend,
    'performsModelInference': performsModelInference,
    'honesty': honesty,
    'averageConfidence': averageConfidence,
    'frames': frames.map((f) => f.toJson()).toList(),
    if (unavailableReasonCode != null)
      'unavailableReasonCode': unavailableReasonCode,
    if (mediaRef.isNotEmpty) 'mediaRef': mediaRef,
    if (sourceWidth != null) 'sourceWidth': sourceWidth,
    if (sourceHeight != null) 'sourceHeight': sourceHeight,
  };

  factory VisionTrackResult.fromJson(Map<String, dynamic> j) =>
      LocalVisionTrackJsonParser.parse(j);
}

/// Web-safe tracker contract. Implementations must not import `dart:io`.
abstract interface class LocalVisionTracker {
  String get runnerId;
  bool get isAvailable;
  bool get performsModelInference;
  String get availabilityNote;
  Future<VisionTrackResult> track(VisionTrackRequest request);
}

/// Honest degradation when running on Web or when no local runner/model exists.
final class UnavailableLocalVisionTracker implements LocalVisionTracker {
  const UnavailableLocalVisionTracker({
    this.reasonCode = VisionUnavailableReasons.runnerUnavailable,
    this.availabilityNote = defaultAvailabilityNote,
    this.runnerId = 'studio.local_vision.unavailable',
  });

  static const defaultAvailabilityNote =
      'No local vision runner is bound in this isolate. The Web-safe '
      'studio_motion_fx contract does not load models or touch the filesystem; '
      'callers may parse runner JSON separately or fall back to rule-based reframe.';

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
  Future<VisionTrackResult> track(VisionTrackRequest request) async =>
      VisionTrackResult.unavailable(
        reasonCode: reasonCode,
        runnerId: runnerId,
        request: request,
        honesty:
            '${VisionTrackResult.unavailableHonesty} Reason: $reasonCode. '
            '$availabilityNote',
      );
}

/// Deterministic parser for `studio.localVisionTrack.v1` runner output.
abstract final class LocalVisionTrackJsonParser {
  static VisionTrackResult parse(Object? raw) {
    final j = object(raw);
    final schema =
        j['schemaVersion'] as String? ??
        (j['version'] == 1 ? localVisionTrackSchemaVersion : null);
    if (schema != localVisionTrackSchemaVersion) {
      throw FormatException(
        'Expected schemaVersion $localVisionTrackSchemaVersion',
      );
    }
    final frames = <VisionTrackFrame>[
      for (final item in (j['frames'] as List? ?? const []))
        VisionTrackFrame.fromJson(object(item)),
    ];
    final available = j['available'] as bool? ?? frames.isNotEmpty;
    final statusName = j['status'] as String?;
    final status = statusName == null
        ? (available
              ? VisionTrackStatus.available
              : VisionTrackStatus.unavailable)
        : VisionTrackStatus.values.byName(statusName);
    return VisionTrackResult(
      available: available,
      status: status,
      runnerId: j['runnerId'] as String? ?? '',
      modelId: j['modelId'] as String? ?? '',
      modelLicense: j['modelLicense'] as String? ?? '',
      backend: j['backend'] as String? ?? '',
      performsModelInference: j['performsModelInference'] as bool? ?? false,
      frames: frames,
      honesty: j['honesty'] as String? ?? VisionTrackResult.defaultHonesty,
      unavailableReasonCode: j['unavailableReasonCode'] as String?,
      mediaRef: j['mediaRef'] as String? ?? '',
      sourceWidth: _optionalInt(j['sourceWidth']),
      sourceHeight: _optionalInt(j['sourceHeight']),
      schemaVersion: localVisionTrackSchemaVersion,
      averageConfidence: j['averageConfidence'] == null
          ? null
          : number(j['averageConfidence']),
    );
  }

  static VisionTrackResult parseString(String jsonText) =>
      parse(jsonDecode(jsonText));
}

int? _optionalInt(Object? value) {
  if (value == null) return null;
  return number(value).round();
}

int _frameTimeMs(Map<String, dynamic> j) {
  if (j['timeMs'] != null) return number(j['timeMs']).round();
  if (j['ptsUs'] != null) return (number(j['ptsUs']) / 1000).round();
  if (j['time'] != null) return (number(j['time']) * 1000).round();
  throw const FormatException('Vision frame is missing timeMs, ptsUs or time');
}

double _meanConfidence(List<VisionTrackFrame> frames) {
  if (frames.isEmpty) return 0;
  var sum = 0.0;
  for (final frame in frames) {
    sum += frame.confidence;
  }
  return sum / frames.length;
}
