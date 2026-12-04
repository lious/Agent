/// Planning request: frame size, rate, program duration and bookend fades.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'bookend_fade_enums.dart';
import 'bookend_fade_exceptions.dart';
import 'bookend_fade_json.dart';
import 'bookend_fade_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int bookendFadeMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int bookendFadeMinDimension = 2;

/// Minimum accepted frame rate, in frames per second.
const double bookendFadeMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double bookendFadeMaxFrameRate = 240.0;

/// Inclusive lower bound for a program duration, in seconds.
const double bookendFadeMinDurationSeconds = 0.001;

/// Inclusive upper bound for a program duration, in seconds (24 hours).
const double bookendFadeMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int bookendFadeMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// Optional [fadeInSeconds], [fadeOutSeconds] and [color] override the
/// preset defaults when non-null. The planner never invents a fade
/// detection timestamp.
final class BookendFadeRequest {
  /// Creates a request after applying geometry and override guard-rails.
  factory BookendFadeRequest({
    required BookendFadePreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? fadeInSeconds,
    double? fadeOutSeconds,
    String? color,
    BookendFadeOutputIntent intent = BookendFadeOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return BookendFadeRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        bookendFadeMinDurationSeconds,
        bookendFadeMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        bookendFadeMinFrameRate,
        bookendFadeMaxFrameRate,
      ),
      fadeInSeconds: fadeInSeconds == null
          ? null
          : requireRange(
              fadeInSeconds,
              'fadeInSeconds',
              0.0,
              bookendFadeMaxFadeSeconds,
            ),
      fadeOutSeconds: fadeOutSeconds == null
          ? null
          : requireRange(
              fadeOutSeconds,
              'fadeOutSeconds',
              0.0,
              bookendFadeMaxFadeSeconds,
            ),
      color: color == null ? null : _requireColorToken(color, 'color'),
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        bookendFadeMaxPreviewFrameIndex,
      ),
    );
  }

  const BookendFadeRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.fadeInSeconds,
    required this.fadeOutSeconds,
    required this.color,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom preset.
  final BookendFadePreset preset;

  /// Source / output width in pixels (even).
  final int width;

  /// Source / output height in pixels (even).
  final int height;

  /// Program duration in seconds (preserved by the plan).
  final double durationSeconds;

  /// Source frame rate in frames per second.
  final double frameRate;

  /// Optional fade-in override in seconds. When null the preset is used.
  final double? fadeInSeconds;

  /// Optional fade-out override in seconds. When null the preset is used.
  final double? fadeOutSeconds;

  /// Optional FFmpeg color override. When null the preset color is used.
  final String? color;

  /// Whether [BookendFadePlan.filterGraph] is export or preview.
  final BookendFadeOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Effective fade-in before planner clamping.
  double get requestedFadeInSeconds => fadeInSeconds ?? preset.fadeInSeconds;

  /// Effective fade-out before planner clamping.
  double get requestedFadeOutSeconds =>
      fadeOutSeconds ?? preset.fadeOutSeconds;

  /// Effective color before planner validation.
  String get requestedColor => color ?? preset.color;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'color': color,
        'durationSeconds': durationSeconds,
        'fadeInSeconds': fadeInSeconds,
        'fadeOutSeconds': fadeOutSeconds,
        'frameRate': frameRate,
        'generatePreviewFrame': generatePreviewFrame,
        'height': height,
        'intent': intent.id,
        'preset': preset.toJson(),
        'previewFrameIndex': previewFrameIndex,
        'width': width,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  factory BookendFadeRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final fadeInJson = object['fadeInSeconds'];
    final fadeOutJson = object['fadeOutSeconds'];
    final colorJson = object['color'];
    return BookendFadeRequest(
      preset: BookendFadePreset.fromJson(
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
      fadeInSeconds: fadeInJson == null
          ? null
          : requireFinite(fadeInJson, '$name.fadeInSeconds'),
      fadeOutSeconds: fadeOutJson == null
          ? null
          : requireFinite(fadeOutJson, '$name.fadeOutSeconds'),
      color: colorJson == null
          ? null
          : requireNonEmptyString(colorJson, '$name.color'),
      intent: BookendFadeOutputIntent.fromId(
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
      other is BookendFadeRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      other.fadeInSeconds == fadeInSeconds &&
      other.fadeOutSeconds == fadeOutSeconds &&
      other.color == color &&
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
        fadeInSeconds,
        fadeOutSeconds,
        color,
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
    bookendFadeMinDimension,
    bookendFadeMaxDimension,
  );
  if (value.isOdd) {
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}

String _requireColorToken(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  if (trimmed.contains(',') ||
      trimmed.contains(';') ||
      trimmed.contains('[') ||
      trimmed.contains(']') ||
      trimmed.contains(' ') ||
      trimmed.contains('\n') ||
      trimmed.contains('\r') ||
      trimmed.contains('\u0000')) {
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name must be a single FFmpeg color token without spaces or '
      'filter separators',
    );
  }
  return trimmed;
}
