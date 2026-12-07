/// Facts and issue codes for multi-input bake preflight. Web-safe.
library;

/// Stable issue codes for Phase 38 multi-input bake preflight.
enum ExportMultiInputBakeIssueCode {
  /// Declared or probed stream parameters differ across inputs.
  inhomogeneous('EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS'),

  /// A required probe fact is missing or invalid.
  probeFailed('EXPORT_BAKE_MULTI_INPUT_PROBE_FAILED');

  const ExportMultiInputBakeIssueCode(this.id);
  final String id;

  static ExportMultiInputBakeIssueCode fromId(String id) {
    for (final value in ExportMultiInputBakeIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'code', 'unknown multi-input bake issue');
  }

  String toJson() => id;
}

/// Per-input stream facts used for homogeneity checks.
///
/// [width]/[height]/[pixFmt] are required when [hasVideo] is true.
/// [sampleRate]/[channels] are required when [hasAudio] is true or when
/// the bake plan carries an audio graph (caller decides).
final class ExportMultiInputStreamFacts {
  const ExportMultiInputStreamFacts({
    required this.hasVideo,
    required this.hasAudio,
    this.width,
    this.height,
    this.pixFmt,
    this.sampleRate,
    this.channels,
    this.path = '',
  });

  final bool hasVideo;
  final bool hasAudio;
  final int? width;
  final int? height;
  final String? pixFmt;
  final int? sampleRate;
  final int? channels;
  final String path;

  Map<String, Object?> toJson() => <String, Object?>{
        'hasVideo': hasVideo,
        'hasAudio': hasAudio,
        if (width != null) 'width': width,
        if (height != null) 'height': height,
        if (pixFmt != null) 'pixFmt': pixFmt,
        if (sampleRate != null) 'sampleRate': sampleRate,
        if (channels != null) 'channels': channels,
        if (path.isNotEmpty) 'path': path,
      };
}

/// Structured preflight issue.
final class ExportMultiInputBakeIssue {
  const ExportMultiInputBakeIssue({
    required this.code,
    required this.message,
    this.details = const <String, Object?>{},
  });

  final ExportMultiInputBakeIssueCode code;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
        'code': code.toJson(),
        'message': message,
        'details': details,
      };
}
