/// Planning request: preset, replacement background and output geometry.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'chroma_key_color.dart';
import 'chroma_key_enums.dart';
import 'chroma_key_exceptions.dart';
import 'chroma_key_json.dart';
import 'chroma_key_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int chromaKeyMaxDimension = 7680;

/// Minimum accepted frame rate, in frames per second.
const double chromaKeyMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double chromaKeyMaxFrameRate = 240.0;

/// Maximum accepted preview frame index.
const int chromaKeyMaxPreviewFrameIndex = 1000000;

/// Replacement background: a solid color or a second FFmpeg input.
///
/// For [ChromaKeyBackgroundKind.secondInput] the compiled graph always
/// reads FFmpeg input `[1:v]`; [secondInputId] is a stable metadata
/// label (for example `background` or `plate_02`). Web-safe: no
/// `dart:io`.
final class ChromaKeyBackground {
  /// Solid-color replacement.
  factory ChromaKeyBackground.solid(ChromaKeyRgb color) {
    return ChromaKeyBackground._(
      kind: ChromaKeyBackgroundKind.solid,
      solidColor: color,
      secondInputId: null,
    );
  }

  /// Second-input replacement. [secondInputId] must be non-empty.
  factory ChromaKeyBackground.secondInput(String secondInputId) {
    final trimmed = secondInputId.trim();
    if (trimmed.isEmpty) {
      throw const ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'secondInputId must be a non-empty string',
      );
    }
    return ChromaKeyBackground._(
      kind: ChromaKeyBackgroundKind.secondInput,
      solidColor: null,
      secondInputId: trimmed,
    );
  }

  const ChromaKeyBackground._({
    required this.kind,
    required this.solidColor,
    required this.secondInputId,
  });

  /// Default solid indigo replacement.
  static const defaultSolid = ChromaKeyBackground._(
    kind: ChromaKeyBackgroundKind.solid,
    solidColor: ChromaKeyRgb.defaultReplacement,
    secondInputId: null,
  );

  /// Background kind.
  final ChromaKeyBackgroundKind kind;

  /// Solid replacement color; non-null iff [kind] is solid.
  final ChromaKeyRgb? solidColor;

  /// Logical id of the second input; non-null iff [kind] is second input.
  final String? secondInputId;

  /// Whether this background needs FFmpeg input `[1:v]`.
  bool get isSecondInput => kind == ChromaKeyBackgroundKind.secondInput;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'kind': kind.id,
    'secondInputId': secondInputId,
    'solidColor': solidColor?.toJson(),
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a background from JSON.
  factory ChromaKeyBackground.fromJson(
    Object? json, [
    String name = 'background',
  ]) {
    final object = requireObject(json, name);
    final kind = ChromaKeyBackgroundKind.fromId(
      requireNonEmptyString(requireField(object, 'kind'), '$name.kind'),
    );
    switch (kind) {
      case ChromaKeyBackgroundKind.solid:
        final rawColor = object['solidColor'];
        if (rawColor == null) {
          throw ChromaKeyException(
            ChromaKeyErrorCode.missingField,
            'Field "$name.solidColor" is required',
          );
        }
        return ChromaKeyBackground.solid(
          ChromaKeyRgb.fromJson(rawColor, '$name.solidColor'),
        );
      case ChromaKeyBackgroundKind.secondInput:
        return ChromaKeyBackground.secondInput(
          requireNonEmptyString(
            requireField(object, 'secondInputId'),
            '$name.secondInputId',
          ),
        );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ChromaKeyBackground &&
      other.kind == kind &&
      other.solidColor == solidColor &&
      other.secondInputId == secondInputId;

  @override
  int get hashCode => Object.hash(kind, solidColor, secondInputId);
}

/// Immutable planner input. Web-safe: no `dart:io`.
final class ChromaKeyRequest {
  /// Creates a request after applying geometry and frame-index
  /// guard-rails. [width] and [height] must be even integers in
  /// `[2, 7680]` so the export graph can legally end in `yuv420p`.
  factory ChromaKeyRequest({
    required ChromaKeyPreset preset,
    required ChromaKeyBackground background,
    required int width,
    required int height,
    double frameRate = 30.0,
    ChromaKeyOutputIntent intent = ChromaKeyOutputIntent.export,
    bool generatePreviewFrame = true,
    int previewFrameIndex = 0,
  }) {
    return ChromaKeyRequest._(
      preset: preset,
      background: background,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        chromaKeyMinFrameRate,
        chromaKeyMaxFrameRate,
      ),
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: _requirePreviewFrameIndex(previewFrameIndex),
    );
  }

  const ChromaKeyRequest._({
    required this.preset,
    required this.background,
    required this.width,
    required this.height,
    required this.frameRate,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Key / despill settings to compile.
  final ChromaKeyPreset preset;

  /// Replacement background.
  final ChromaKeyBackground background;

  /// Output width in pixels (even, 2–7680).
  final int width;

  /// Output height in pixels (even, 2–7680).
  final int height;

  /// Output frame rate.
  final double frameRate;

  /// Whether [ChromaKeyPlan.filterGraph] is the preview or export graph.
  final ChromaKeyOutputIntent intent;

  /// When true, the preview graph keeps a single frame with `select`.
  final bool generatePreviewFrame;

  /// Zero-based frame index used by the preview `select` filter.
  final int previewFrameIndex;

  /// FFmpeg `s=WIDTHxHEIGHT` argument.
  String get sizeToken => '${width}x$height';

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'background': background.toJson(),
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
  factory ChromaKeyRequest.fromJson(Object? json, [String name = 'request']) {
    final object = requireObject(json, name);
    return ChromaKeyRequest(
      preset: ChromaKeyPreset.fromJson(
        requireField(object, 'preset'),
        '$name.preset',
      ),
      background: ChromaKeyBackground.fromJson(
        requireField(object, 'background'),
        '$name.background',
      ),
      width: requireInt(requireField(object, 'width'), '$name.width'),
      height: requireInt(requireField(object, 'height'), '$name.height'),
      frameRate: requireFinite(
        requireField(object, 'frameRate'),
        '$name.frameRate',
      ),
      intent: ChromaKeyOutputIntent.fromId(
        requireNonEmptyString(requireField(object, 'intent'), '$name.intent'),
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

  static int _requireEvenDimension(int value, String name) {
    requirePositiveInt(value, name);
    if (value < 2 || value > chromaKeyMaxDimension) {
      throw ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        '$name must be in [2, $chromaKeyMaxDimension], got $value',
      );
    }
    if (value.isOdd) {
      throw ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        '$name must be even so the export graph can end in yuv420p, '
        'got $value',
      );
    }
    return value;
  }

  static int _requirePreviewFrameIndex(int value) {
    requireNonNegativeInt(value, 'previewFrameIndex');
    if (value > chromaKeyMaxPreviewFrameIndex) {
      throw ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'previewFrameIndex must be in [0, $chromaKeyMaxPreviewFrameIndex], '
        'got $value',
      );
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is ChromaKeyRequest &&
      other.preset == preset &&
      other.background == background &&
      other.width == width &&
      other.height == height &&
      other.frameRate == frameRate &&
      other.intent == intent &&
      other.generatePreviewFrame == generatePreviewFrame &&
      other.previewFrameIndex == previewFrameIndex;

  @override
  int get hashCode => Object.hash(
    preset,
    background,
    width,
    height,
    frameRate,
    intent,
    generatePreviewFrame,
    previewFrameIndex,
  );
}
