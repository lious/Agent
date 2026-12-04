/// Planning request: frame size, rate, source duration and freeze holds.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'freeze_hold_enums.dart';
import 'freeze_hold_exceptions.dart';
import 'freeze_hold_json.dart';
import 'freeze_hold_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int freezeHoldMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int freezeHoldMinDimension = 2;

/// Minimum accepted frame rate, in frames per second.
const double freezeHoldMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double freezeHoldMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double freezeHoldMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source or output duration, in seconds
/// (24 hours).
const double freezeHoldMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int freezeHoldMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// Optional [headHoldSeconds] and [tailHoldSeconds] override the preset
/// defaults when non-null. Optional [inPointSeconds] is a caller-supplied
/// hold in-point; mid-timeline values are accepted on the request and
/// rejected by the planner with an empty graph (the planner never
/// invents a freeze detection timestamp).
final class FreezeHoldRequest {
  /// Creates a request after applying geometry and override guard-rails.
  factory FreezeHoldRequest({
    required FreezeHoldPreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? headHoldSeconds,
    double? tailHoldSeconds,
    double? inPointSeconds,
    FreezeHoldOutputIntent intent = FreezeHoldOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return FreezeHoldRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        freezeHoldMinDurationSeconds,
        freezeHoldMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        freezeHoldMinFrameRate,
        freezeHoldMaxFrameRate,
      ),
      headHoldSeconds: headHoldSeconds == null
          ? null
          : requireRange(
              headHoldSeconds,
              'headHoldSeconds',
              0.0,
              freezeHoldMaxHoldSeconds,
            ),
      tailHoldSeconds: tailHoldSeconds == null
          ? null
          : requireRange(
              tailHoldSeconds,
              'tailHoldSeconds',
              0.0,
              freezeHoldMaxHoldSeconds,
            ),
      inPointSeconds: inPointSeconds == null
          ? null
          : requireRange(
              inPointSeconds,
              'inPointSeconds',
              0.0,
              freezeHoldMaxDurationSeconds,
            ),
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        freezeHoldMaxPreviewFrameIndex,
      ),
    );
  }

  const FreezeHoldRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.headHoldSeconds,
    required this.tailHoldSeconds,
    required this.inPointSeconds,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom preset.
  final FreezeHoldPreset preset;

  /// Source / output width in pixels (even).
  final int width;

  /// Source / output height in pixels (even).
  final int height;

  /// Source duration in seconds.
  final double durationSeconds;

  /// Source frame rate in frames per second.
  final double frameRate;

  /// Optional head-hold override in seconds. When null the preset is used.
  final double? headHoldSeconds;

  /// Optional tail-hold override in seconds. When null the preset is used.
  final double? tailHoldSeconds;

  /// Optional caller-supplied in-point in seconds. When null, head
  /// and/or tail holds from the preset or overrides are applied.
  final double? inPointSeconds;

  /// Whether [FreezeHoldPlan.filterGraph] is export or preview.
  final FreezeHoldOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Effective head hold before planner clamping.
  double get requestedHeadHoldSeconds =>
      headHoldSeconds ?? preset.headHoldSeconds;

  /// Effective tail hold before planner clamping.
  double get requestedTailHoldSeconds =>
      tailHoldSeconds ?? preset.tailHoldSeconds;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'durationSeconds': durationSeconds,
        'frameRate': frameRate,
        'generatePreviewFrame': generatePreviewFrame,
        'headHoldSeconds': headHoldSeconds,
        'height': height,
        'inPointSeconds': inPointSeconds,
        'intent': intent.id,
        'preset': preset.toJson(),
        'previewFrameIndex': previewFrameIndex,
        'tailHoldSeconds': tailHoldSeconds,
        'width': width,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  factory FreezeHoldRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final headJson = object['headHoldSeconds'];
    final tailJson = object['tailHoldSeconds'];
    final inPointJson = object['inPointSeconds'];
    return FreezeHoldRequest(
      preset: FreezeHoldPreset.fromJson(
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
      headHoldSeconds: headJson == null
          ? null
          : requireFinite(headJson, '$name.headHoldSeconds'),
      tailHoldSeconds: tailJson == null
          ? null
          : requireFinite(tailJson, '$name.tailHoldSeconds'),
      inPointSeconds: inPointJson == null
          ? null
          : requireFinite(inPointJson, '$name.inPointSeconds'),
      intent: FreezeHoldOutputIntent.fromId(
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
      other is FreezeHoldRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      other.headHoldSeconds == headHoldSeconds &&
      other.tailHoldSeconds == tailHoldSeconds &&
      other.inPointSeconds == inPointSeconds &&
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
        headHoldSeconds,
        tailHoldSeconds,
        inPointSeconds,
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
    freezeHoldMinDimension,
    freezeHoldMaxDimension,
  );
  if (value.isOdd) {
    throw FreezeHoldException(
      FreezeHoldErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}
