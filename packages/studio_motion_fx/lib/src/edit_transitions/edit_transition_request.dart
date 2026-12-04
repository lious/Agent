/// Planning request: clips, preset, geometry and optional overrides.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'edit_transition_enums.dart';
import 'edit_transition_exceptions.dart';
import 'edit_transition_json.dart';
import 'edit_transition_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int editTransitionMaxDimension = 7680;

/// Minimum accepted frame rate, in frames per second.
const double editTransitionMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double editTransitionMaxFrameRate = 240.0;

/// Maximum accepted preview frame index.
const int editTransitionMaxPreviewFrameIndex = 1000000;

/// Inclusive maximum number of clips in one request.
const int editTransitionMaxClips = 64;

/// Inclusive minimum number of clips in one request.
const int editTransitionMinClips = 2;

/// One editorial clip defined by a source in/out window.
///
/// FFmpeg input index is the clip's position in
/// [EditTransitionRequest.clips] (`[i:v]` / `[i:a]`). Web-safe: no
/// `dart:io`.
final class EditTransitionClip {
  /// Creates a clip after validating [id] and the in/out window.
  factory EditTransitionClip({
    required String id,
    required double inPoint,
    required double outPoint,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final start = requireRange(
      inPoint,
      'inPoint',
      0.0,
      editTransitionMaxDurationSeconds,
    );
    final end = requireRange(
      outPoint,
      'outPoint',
      0.0,
      editTransitionMaxDurationSeconds,
    );
    if (end <= start) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'outPoint must be > inPoint, got inPoint=$start outPoint=$end',
      );
    }
    return EditTransitionClip._(id: trimmedId, inPoint: start, outPoint: end);
  }

  const EditTransitionClip._({
    required this.id,
    required this.inPoint,
    required this.outPoint,
  });

  /// Stable non-empty identifier, unique within a request.
  final String id;

  /// Inclusive source in-point, in seconds.
  final double inPoint;

  /// Exclusive source out-point, in seconds.
  final double outPoint;

  /// Trimmed source duration (`outPoint - inPoint`).
  double get durationSeconds => outPoint - inPoint;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'id': id,
    'inPoint': inPoint,
    'outPoint': outPoint,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a clip from JSON.
  factory EditTransitionClip.fromJson(Object? json, [String name = 'clip']) {
    final object = requireObject(json, name);
    return EditTransitionClip(
      id: requireNonEmptyString(requireField(object, 'id'), '$name.id'),
      inPoint: requireFinite(requireField(object, 'inPoint'), '$name.inPoint'),
      outPoint: requireFinite(
        requireField(object, 'outPoint'),
        '$name.outPoint',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EditTransitionClip &&
      other.id == id &&
      other.inPoint == inPoint &&
      other.outPoint == outPoint;

  @override
  int get hashCode => Object.hash(id, inPoint, outPoint);
}

/// Immutable planner input. Web-safe: no `dart:io`.
final class EditTransitionRequest {
  /// Creates a request after applying geometry, clip and override
  /// guard-rails. [width] and [height] must be even integers in
  /// `[2, 7680]` so the export graph can legally end in `yuv420p`.
  ///
  /// [durationSeconds] overrides the preset duration when non-null;
  /// the planner may still shorten it to fit clip handles.
  /// [acrossfadeEnabled] overrides the preset flag when non-null.
  factory EditTransitionRequest({
    required EditTransitionPreset preset,
    required List<EditTransitionClip> clips,
    required int width,
    required int height,
    double frameRate = 30.0,
    double? durationSeconds,
    bool? acrossfadeEnabled,
    EditTransitionOutputIntent intent = EditTransitionOutputIntent.export,
    bool includeAudio = true,
    bool generatePreviewFrame = true,
    int previewFrameIndex = 0,
  }) {
    final validatedClips = _requireClips(clips);
    return EditTransitionRequest._(
      preset: preset,
      clips: validatedClips,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        editTransitionMinFrameRate,
        editTransitionMaxFrameRate,
      ),
      durationSeconds: durationSeconds == null
          ? null
          : requireRange(
              durationSeconds,
              'durationSeconds',
              editTransitionMinDurationSeconds,
              editTransitionMaxDurationSeconds,
            ),
      acrossfadeEnabled: acrossfadeEnabled,
      intent: intent,
      includeAudio: includeAudio,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: _requirePreviewFrameIndex(previewFrameIndex),
    );
  }

  const EditTransitionRequest._({
    required this.preset,
    required this.clips,
    required this.width,
    required this.height,
    required this.frameRate,
    required this.durationSeconds,
    required this.acrossfadeEnabled,
    required this.intent,
    required this.includeAudio,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Transition pack applied at every seam.
  final EditTransitionPreset preset;

  /// Ordered clips; each maps to FFmpeg input `[i]`. At least two.
  final List<EditTransitionClip> clips;

  /// Output width in pixels (even, 2–7680).
  final int width;

  /// Output height in pixels (even, 2–7680).
  final int height;

  /// Output frame rate.
  final double frameRate;

  /// Optional duration override in seconds; `null` uses the preset.
  final double? durationSeconds;

  /// Optional acrossfade override; `null` uses the preset.
  final bool? acrossfadeEnabled;

  /// Whether [EditTransitionPlan.filterGraph] is the preview or export
  /// graph.
  final EditTransitionOutputIntent intent;

  /// When true, the compiled plan also contains an audio graph.
  final bool includeAudio;

  /// When true, the preview graph keeps a single frame with `select`.
  final bool generatePreviewFrame;

  /// Zero-based frame index used by the preview `select` filter.
  final int previewFrameIndex;

  /// Requested transition duration before handle shortening.
  double get requestedDurationSeconds =>
      durationSeconds ?? preset.durationSeconds;

  /// Effective acrossfade flag after applying the optional override.
  bool get effectiveAcrossfadeEnabled =>
      acrossfadeEnabled ?? preset.acrossfadeEnabled;

  /// Number of FFmpeg inputs (one per clip).
  int get inputCount => clips.length;

  /// FFmpeg `s=WIDTHxHEIGHT` argument.
  String get sizeToken => '${width}x$height';

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'acrossfadeEnabled': acrossfadeEnabled,
    'clips': [for (final clip in clips) clip.toJson()],
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'generatePreviewFrame': generatePreviewFrame,
    'height': height,
    'includeAudio': includeAudio,
    'intent': intent.id,
    'preset': preset.toJson(),
    'previewFrameIndex': previewFrameIndex,
    'width': width,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  factory EditTransitionRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final rawClips = requireList(requireField(object, 'clips'), '$name.clips');
    final clips = <EditTransitionClip>[
      for (var i = 0; i < rawClips.length; i++)
        EditTransitionClip.fromJson(rawClips[i], '$name.clips[$i]'),
    ];
    return EditTransitionRequest(
      preset: EditTransitionPreset.fromJson(
        requireField(object, 'preset'),
        '$name.preset',
      ),
      clips: clips,
      width: requireInt(requireField(object, 'width'), '$name.width'),
      height: requireInt(requireField(object, 'height'), '$name.height'),
      frameRate: requireFinite(
        requireField(object, 'frameRate'),
        '$name.frameRate',
      ),
      durationSeconds: object['durationSeconds'] == null
          ? null
          : requireFinite(object['durationSeconds'], '$name.durationSeconds'),
      acrossfadeEnabled: object['acrossfadeEnabled'] == null
          ? null
          : requireBool(object['acrossfadeEnabled'], '$name.acrossfadeEnabled'),
      intent: EditTransitionOutputIntent.fromId(
        requireNonEmptyString(requireField(object, 'intent'), '$name.intent'),
      ),
      includeAudio: requireBool(
        requireField(object, 'includeAudio'),
        '$name.includeAudio',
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

  static List<EditTransitionClip> _requireClips(
    List<EditTransitionClip> clips,
  ) {
    if (clips.length < editTransitionMinClips) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'clips must contain at least $editTransitionMinClips items, '
        'got ${clips.length}',
      );
    }
    if (clips.length > editTransitionMaxClips) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'clips must contain at most $editTransitionMaxClips items, '
        'got ${clips.length}',
      );
    }
    final seen = <String>{};
    for (final clip in clips) {
      if (!seen.add(clip.id)) {
        throw EditTransitionException(
          EditTransitionErrorCode.invalidField,
          'duplicate clip id: ${clip.id}',
        );
      }
    }
    return unmodifiableList(clips);
  }

  static int _requireEvenDimension(int value, String name) {
    requirePositiveInt(value, name);
    if (value < 2 || value > editTransitionMaxDimension) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        '$name must be in [2, $editTransitionMaxDimension], got $value',
      );
    }
    if (value.isOdd) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        '$name must be even so the export graph can end in yuv420p, '
        'got $value',
      );
    }
    return value;
  }

  static int _requirePreviewFrameIndex(int value) {
    requireNonNegativeInt(value, 'previewFrameIndex');
    if (value > editTransitionMaxPreviewFrameIndex) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'previewFrameIndex must be in [0, '
        '$editTransitionMaxPreviewFrameIndex], got $value',
      );
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is EditTransitionRequest &&
      other.preset == preset &&
      listEquals(other.clips, clips) &&
      other.width == width &&
      other.height == height &&
      other.frameRate == frameRate &&
      other.durationSeconds == durationSeconds &&
      other.acrossfadeEnabled == acrossfadeEnabled &&
      other.intent == intent &&
      other.includeAudio == includeAudio &&
      other.generatePreviewFrame == generatePreviewFrame &&
      other.previewFrameIndex == previewFrameIndex;

  @override
  int get hashCode => Object.hash(
    preset,
    Object.hashAll(clips),
    width,
    height,
    frameRate,
    durationSeconds,
    acrossfadeEnabled,
    intent,
    includeAudio,
    generatePreviewFrame,
    previewFrameIndex,
  );
}
