/// Planning request: frame size, rate, duration, interlaced declaration
/// and optional parity / deint overrides.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'deinterlace_enums.dart';
import 'deinterlace_exceptions.dart';
import 'deinterlace_json.dart';
import 'deinterlace_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int deinterlaceMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int deinterlaceMinDimension = 2;

/// Minimum accepted frame rate, in frames per second.
const double deinterlaceMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double deinterlaceMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double deinterlaceMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source duration, in seconds (24 hours).
const double deinterlaceMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int deinterlaceMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// [interlacedDeclared] is the caller's honesty flag that the source is
/// interlaced. The planner never invents a field-order detection
/// timestamp. [fieldParity] overrides the preset parity when non-null.
/// [deintMarkedOnly] forces `deint=interlaced` instead of the preset
/// scope.
final class DeinterlaceRequest {
  /// Creates a request after applying geometry and override guard-rails.
  factory DeinterlaceRequest({
    required DeinterlacePreset preset,
    required int width,
    required int height,
    double durationSeconds = 1.0,
    double frameRate = 30.0,
    bool interlacedDeclared = false,
    DeinterlaceParity? fieldParity,
    bool deintMarkedOnly = false,
    DeinterlaceOutputIntent intent = DeinterlaceOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return DeinterlaceRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        deinterlaceMinDurationSeconds,
        deinterlaceMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        deinterlaceMinFrameRate,
        deinterlaceMaxFrameRate,
      ),
      interlacedDeclared: interlacedDeclared,
      fieldParity: fieldParity,
      deintMarkedOnly: deintMarkedOnly,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        deinterlaceMaxPreviewFrameIndex,
      ),
    );
  }

  const DeinterlaceRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.interlacedDeclared,
    required this.fieldParity,
    required this.deintMarkedOnly,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom preset.
  final DeinterlacePreset preset;

  /// Source / output width in pixels (even).
  final int width;

  /// Source / output height in pixels (even).
  final int height;

  /// Source duration in seconds (preserved by the plan).
  final double durationSeconds;

  /// Source frame rate in frames per second.
  final double frameRate;

  /// Whether the caller declared the source as interlaced.
  ///
  /// The planner never forges a field-order detection clock reading.
  final bool interlacedDeclared;

  /// Optional parity override. When null the preset parity is used.
  final DeinterlaceParity? fieldParity;

  /// When true, force `deint=interlaced` even if the preset uses `all`.
  final bool deintMarkedOnly;

  /// Whether [DeinterlacePlan.filterGraph] is export or preview.
  final DeinterlaceOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Effective parity after applying [fieldParity].
  DeinterlaceParity get effectiveParity => fieldParity ?? preset.parity;

  /// Effective deint scope after applying [deintMarkedOnly].
  DeinterlaceDeint get effectiveDeint =>
      deintMarkedOnly ? DeinterlaceDeint.interlaced : preset.deint;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'deintMarkedOnly': deintMarkedOnly,
        'durationSeconds': durationSeconds,
        'fieldParity': fieldParity?.id,
        'frameRate': frameRate,
        'generatePreviewFrame': generatePreviewFrame,
        'height': height,
        'intent': intent.id,
        'interlacedDeclared': interlacedDeclared,
        'preset': preset.toJson(),
        'previewFrameIndex': previewFrameIndex,
        'width': width,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  factory DeinterlaceRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final parityJson = object['fieldParity'];
    return DeinterlaceRequest(
      preset: DeinterlacePreset.fromJson(
        requireField(object, 'preset'),
        '$name.preset',
      ),
      width: requireInt(requireField(object, 'width'), '$name.width'),
      height: requireInt(requireField(object, 'height'), '$name.height'),
      durationSeconds: requireFinite(
        requireField(object, 'durationSeconds'),
        '$name.durationSeconds',
      ),
      frameRate: requireFinite(
        requireField(object, 'frameRate'),
        '$name.frameRate',
      ),
      interlacedDeclared: requireBool(
        requireField(object, 'interlacedDeclared'),
        '$name.interlacedDeclared',
      ),
      fieldParity: parityJson == null
          ? null
          : DeinterlaceParity.fromId(
              requireNonEmptyString(parityJson, '$name.fieldParity'),
              '$name.fieldParity',
            ),
      deintMarkedOnly: requireBool(
        requireField(object, 'deintMarkedOnly'),
        '$name.deintMarkedOnly',
      ),
      intent: DeinterlaceOutputIntent.fromId(
        requireNonEmptyString(requireField(object, 'intent'), '$name.intent'),
        '$name.intent',
      ),
      generatePreviewFrame: requireBool(
        requireField(object, 'generatePreviewFrame'),
        '$name.generatePreviewFrame',
      ),
      previewFrameIndex: requireInt(
        requireField(object, 'previewFrameIndex'),
        '$name.previewFrameIndex',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeinterlaceRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      other.interlacedDeclared == interlacedDeclared &&
      other.fieldParity == fieldParity &&
      other.deintMarkedOnly == deintMarkedOnly &&
      other.intent == intent &&
      other.generatePreviewFrame == generatePreviewFrame &&
      other.previewFrameIndex == previewFrameIndex;

  @override
  int get hashCode => Object.hash(
        preset,
        width,
        height,
        durationSeconds,
        frameRate,
        interlacedDeclared,
        fieldParity,
        deintMarkedOnly,
        intent,
        generatePreviewFrame,
        previewFrameIndex,
      );
}

/// Rejects a non-even dimension outside `[2, 7680]`.
int _requireEvenDimension(int value, String name) {
  requireIntRange(
    value,
    name,
    deinterlaceMinDimension,
    deinterlaceMaxDimension,
  );
  if (value.isOdd) {
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}
