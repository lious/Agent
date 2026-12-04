/// Planning request: frame size, rate, duration and declared 2:3 IVTC.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'inverse_telecine_enums.dart';
import 'inverse_telecine_exceptions.dart';
import 'inverse_telecine_json.dart';
import 'inverse_telecine_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int inverseTelecineMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int inverseTelecineMinDimension = 2;

/// Minimum accepted source frame rate, in frames per second.
const double inverseTelecineMinFrameRate = 0.1;

/// Maximum accepted source frame rate, in frames per second.
const double inverseTelecineMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double inverseTelecineMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source duration, in seconds (24 hours).
const double inverseTelecineMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int inverseTelecineMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// [telecineDeclared] is the caller's honesty flag that the source is
/// 2:3 telecine material. A built-in apply preset is itself an
/// equivalent flag ([InverseTelecinePreset.telecineDeclared]). The
/// planner never invents telecine or field-order detection and never
/// reads a container `field_order`.
///
/// [fieldOrder] is a typed `tff` / `bff` declaration or override.
/// [declaredFieldOrder] is the raw caller token when the caller
/// handed a string; an illegal token such as `auto` is preserved so
/// the planner can return `invalidIvtcSpec` and an empty graph
/// instead of guessing.
final class InverseTelecineRequest {
  /// Creates a request after applying geometry and declaration guard-rails.
  factory InverseTelecineRequest({
    required InverseTelecinePreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    bool telecineDeclared = false,
    InverseTelecineFieldOrder? fieldOrder,
    String? declaredFieldOrder,
    InverseTelecineOutputIntent intent = InverseTelecineOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    InverseTelecineFieldOrder? resolved = fieldOrder;
    String? illegalToken;
    if (declaredFieldOrder != null) {
      final trimmed = declaredFieldOrder.trim();
      final parsed = InverseTelecineFieldOrder.tryFromId(trimmed);
      if (parsed == null) {
        illegalToken = trimmed.isEmpty ? declaredFieldOrder : trimmed;
        resolved = null;
      } else {
        resolved = parsed;
      }
    }
    return InverseTelecineRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        inverseTelecineMinDurationSeconds,
        inverseTelecineMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        inverseTelecineMinFrameRate,
        inverseTelecineMaxFrameRate,
      ),
      telecineDeclared: telecineDeclared,
      fieldOrder: resolved,
      illegalFieldOrderToken: illegalToken,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        inverseTelecineMaxPreviewFrameIndex,
      ),
    );
  }

  const InverseTelecineRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.telecineDeclared,
    required this.fieldOrder,
    required this.illegalFieldOrderToken,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom preset.
  final InverseTelecinePreset preset;

  /// Source / output width in pixels (even).
  final int width;

  /// Source / output height in pixels (even).
  final int height;

  /// Source duration in seconds (preserved by the plan).
  final double durationSeconds;

  /// Source frame rate in frames per second (telecine plate rate).
  final double frameRate;

  /// Whether the caller declared the source as 2:3 telecine material.
  final bool telecineDeclared;

  /// Optional typed field-order declaration or override.
  ///
  /// Null when the caller did not declare a legal `tff` / `bff`, or
  /// when [illegalFieldOrderToken] is set.
  final InverseTelecineFieldOrder? fieldOrder;

  /// Illegal raw field-order token (for example `auto`). Null when
  /// the caller omitted the token or supplied `tff` / `bff`.
  final String? illegalFieldOrderToken;

  /// Whether [InverseTelecinePlan.filterGraph] is export or preview.
  final InverseTelecineOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Whether the request or the preset declared 2:3 telecine material.
  bool get effectiveTelecineDeclared =>
      telecineDeclared || preset.telecineDeclared;

  /// Effective legal field order after applying [fieldOrder] over the
  /// preset. Null when missing or when [illegalFieldOrderToken] is set.
  InverseTelecineFieldOrder? get effectiveFieldOrder {
    if (illegalFieldOrderToken != null) {
      return null;
    }
    return fieldOrder ?? preset.fieldOrder;
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'declaredFieldOrder': illegalFieldOrderToken ?? fieldOrder?.id,
    'durationSeconds': durationSeconds,
    'fieldOrder': fieldOrder?.id,
    'frameRate': frameRate,
    'generatePreviewFrame': generatePreviewFrame,
    'height': height,
    'illegalFieldOrderToken': illegalFieldOrderToken,
    'intent': intent.id,
    'preset': preset.toJson(),
    'previewFrameIndex': previewFrameIndex,
    'telecineDeclared': telecineDeclared,
    'width': width,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  ///
  /// An illegal `fieldOrder` / `declaredFieldOrder` token is preserved
  /// rather than thrown, so the planner can emit `invalidIvtcSpec`
  /// and an empty graph instead of guessing `order=auto`.
  factory InverseTelecineRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final declaredJson = object['declaredFieldOrder'] ?? object['fieldOrder'];
    String? declared;
    if (declaredJson != null) {
      declared = requireString(declaredJson, '$name.declaredFieldOrder');
    }
    final illegalJson = object['illegalFieldOrderToken'];
    if (illegalJson != null) {
      declared = requireString(illegalJson, '$name.illegalFieldOrderToken');
    }
    return InverseTelecineRequest(
      preset: InverseTelecinePreset.fromJson(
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
      telecineDeclared: requireBool(
        requireField(object, 'telecineDeclared'),
        '$name.telecineDeclared',
      ),
      declaredFieldOrder: declared,
      intent: InverseTelecineOutputIntent.fromId(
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
      other is InverseTelecineRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      other.telecineDeclared == telecineDeclared &&
      other.fieldOrder == fieldOrder &&
      other.illegalFieldOrderToken == illegalFieldOrderToken &&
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
    telecineDeclared,
    fieldOrder,
    illegalFieldOrderToken,
    intent,
    generatePreviewFrame,
    previewFrameIndex,
  );
}

int _requireEvenDimension(int value, String name) {
  requireIntRange(
    value,
    name,
    inverseTelecineMinDimension,
    inverseTelecineMaxDimension,
  );
  if (value.isOdd) {
    throw InverseTelecineException(
      InverseTelecineErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}
