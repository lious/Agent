/// Compiled editorial xfade plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'edit_transition_enums.dart';
import 'edit_transition_exceptions.dart';
import 'edit_transition_json.dart';
import 'edit_transition_preset.dart';
import 'edit_transition_request.dart';

/// Schema version written into [EditTransitionPlan] JSON.
const int editTransitionPlanSchemaVersion = 1;

/// A single structured warning attached to a plan.
final class EditTransitionWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory EditTransitionWarning({
    required EditTransitionWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return EditTransitionWarning._(code: code, message: trimmed);
  }

  const EditTransitionWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final EditTransitionWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory EditTransitionWarning.fromJson(
    Object? json, [
    String name = 'warning',
  ]) {
    final object = requireObject(json, name);
    return EditTransitionWarning(
      code: EditTransitionWarningCode.fromId(
        requireNonEmptyString(requireField(object, 'code'), '$name.code'),
      ),
      message: requireNonEmptyString(
        requireField(object, 'message'),
        '$name.message',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EditTransitionWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// One planned xfade / acrossfade seam on the output timeline.
final class EditTransitionSeam {
  /// Creates a seam after validating identifiers and time windows.
  factory EditTransitionSeam({
    required int index,
    required String outgoingClipId,
    required String incomingClipId,
    required EditTransitionXfade transition,
    required double durationSeconds,
    required double offsetSeconds,
    required double startSeconds,
    required double endSeconds,
    required double midpointSeconds,
    required bool acrossfadeEnabled,
  }) {
    requireNonNegativeInt(index, 'index');
    final outgoing = outgoingClipId.trim();
    final incoming = incomingClipId.trim();
    if (outgoing.isEmpty) {
      throw const EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'outgoingClipId must be a non-empty string',
      );
    }
    if (incoming.isEmpty) {
      throw const EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'incomingClipId must be a non-empty string',
      );
    }
    final duration = requireRange(
      durationSeconds,
      'durationSeconds',
      editTransitionMinDurationSeconds,
      editTransitionMaxDurationSeconds,
    );
    final offset = requireRange(
      offsetSeconds,
      'offsetSeconds',
      0.0,
      editTransitionMaxDurationSeconds,
    );
    final start = requireRange(
      startSeconds,
      'startSeconds',
      0.0,
      editTransitionMaxDurationSeconds,
    );
    final end = requireRange(
      endSeconds,
      'endSeconds',
      0.0,
      editTransitionMaxDurationSeconds,
    );
    final mid = requireRange(
      midpointSeconds,
      'midpointSeconds',
      0.0,
      editTransitionMaxDurationSeconds,
    );
    if (end <= start) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'endSeconds must be > startSeconds, got start=$start end=$end',
      );
    }
    return EditTransitionSeam._(
      index: index,
      outgoingClipId: outgoing,
      incomingClipId: incoming,
      transition: transition,
      durationSeconds: duration,
      offsetSeconds: offset,
      startSeconds: start,
      endSeconds: end,
      midpointSeconds: mid,
      acrossfadeEnabled: acrossfadeEnabled,
    );
  }

  const EditTransitionSeam._({
    required this.index,
    required this.outgoingClipId,
    required this.incomingClipId,
    required this.transition,
    required this.durationSeconds,
    required this.offsetSeconds,
    required this.startSeconds,
    required this.endSeconds,
    required this.midpointSeconds,
    required this.acrossfadeEnabled,
  });

  /// Zero-based seam index in clip order.
  final int index;

  /// Id of the outgoing (first) clip.
  final String outgoingClipId;

  /// Id of the incoming (second) clip.
  final String incomingClipId;

  /// FFmpeg `xfade` transition applied at this seam.
  final EditTransitionXfade transition;

  /// Applied transition duration in seconds.
  final double durationSeconds;

  /// `xfade=offset=` / start of this seam on the accumulated first
  /// input, which is also the start on the output timeline.
  final double offsetSeconds;

  /// Inclusive start of the transition window on the output timeline.
  final double startSeconds;

  /// Exclusive end of the transition window on the output timeline.
  final double endSeconds;

  /// Midpoint of the transition window on the output timeline.
  final double midpointSeconds;

  /// Whether this seam also emits `acrossfade`.
  final bool acrossfadeEnabled;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'acrossfadeEnabled': acrossfadeEnabled,
    'durationSeconds': durationSeconds,
    'endSeconds': endSeconds,
    'incomingClipId': incomingClipId,
    'index': index,
    'midpointSeconds': midpointSeconds,
    'offsetSeconds': offsetSeconds,
    'outgoingClipId': outgoingClipId,
    'startSeconds': startSeconds,
    'transition': transition.id,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a seam from JSON.
  factory EditTransitionSeam.fromJson(Object? json, [String name = 'seam']) {
    final object = requireObject(json, name);
    return EditTransitionSeam(
      index: requireInt(requireField(object, 'index'), '$name.index'),
      outgoingClipId: requireNonEmptyString(
        requireField(object, 'outgoingClipId'),
        '$name.outgoingClipId',
      ),
      incomingClipId: requireNonEmptyString(
        requireField(object, 'incomingClipId'),
        '$name.incomingClipId',
      ),
      transition: EditTransitionXfade.fromId(
        requireNonEmptyString(
          requireField(object, 'transition'),
          '$name.transition',
        ),
      ),
      durationSeconds: requireFinite(
        requireField(object, 'durationSeconds'),
        '$name.durationSeconds',
      ),
      offsetSeconds: requireFinite(
        requireField(object, 'offsetSeconds'),
        '$name.offsetSeconds',
      ),
      startSeconds: requireFinite(
        requireField(object, 'startSeconds'),
        '$name.startSeconds',
      ),
      endSeconds: requireFinite(
        requireField(object, 'endSeconds'),
        '$name.endSeconds',
      ),
      midpointSeconds: requireFinite(
        requireField(object, 'midpointSeconds'),
        '$name.midpointSeconds',
      ),
      acrossfadeEnabled: requireBool(
        requireField(object, 'acrossfadeEnabled'),
        '$name.acrossfadeEnabled',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EditTransitionSeam &&
      other.index == index &&
      other.outgoingClipId == outgoingClipId &&
      other.incomingClipId == incomingClipId &&
      other.transition == transition &&
      other.durationSeconds == durationSeconds &&
      other.offsetSeconds == offsetSeconds &&
      other.startSeconds == startSeconds &&
      other.endSeconds == endSeconds &&
      other.midpointSeconds == midpointSeconds &&
      other.acrossfadeEnabled == acrossfadeEnabled;

  @override
  int get hashCode => Object.hash(
    index,
    outgoingClipId,
    incomingClipId,
    transition,
    durationSeconds,
    offsetSeconds,
    startSeconds,
    endSeconds,
    midpointSeconds,
    acrossfadeEnabled,
  );
}

/// Deterministic editorial xfade / acrossfade plan.
///
/// Holds the preview and export FFmpeg video graphs, an optional audio
/// graph, the per-seam timeline and a byte-stable Markdown summary.
/// Web-safe: no `dart:io`.
final class EditTransitionPlan {
  /// Creates a plan after validating that graph strings and timings
  /// are consistent.
  factory EditTransitionPlan({
    required EditTransitionRequest request,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String audioFilterGraph,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required double requestedDurationSeconds,
    required double appliedDurationSeconds,
    required double outputDurationSeconds,
    required List<EditTransitionSeam> seams,
    required List<EditTransitionWarning> warnings,
  }) {
    _requireGraph(filterGraph, 'filterGraph');
    _requireGraph(exportFilterGraph, 'exportFilterGraph');
    _requireGraph(previewFilterGraph, 'previewFilterGraph');
    if (request.includeAudio) {
      _requireAudioGraph(audioFilterGraph, 'audioFilterGraph');
    } else if (audioFilterGraph.isNotEmpty) {
      throw const EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'audioFilterGraph must be empty when includeAudio is false',
      );
    }
    final outputFormat = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final exportFormat = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFormat = _requireToken(
      previewPixelFormat,
      'previewPixelFormat',
    );
    final requested = requireRange(
      requestedDurationSeconds,
      'requestedDurationSeconds',
      editTransitionMinDurationSeconds,
      editTransitionMaxDurationSeconds,
    );
    final applied = requireRange(
      appliedDurationSeconds,
      'appliedDurationSeconds',
      editTransitionMinDurationSeconds,
      editTransitionMaxDurationSeconds,
    );
    final outputDuration = requireRange(
      outputDurationSeconds,
      'outputDurationSeconds',
      editTransitionMinDurationSeconds,
      editTransitionMaxDurationSeconds,
    );
    if (seams.length != request.clips.length - 1) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'seams length must be clips.length - 1, got ${seams.length}',
      );
    }
    for (var i = 0; i < seams.length; i++) {
      if (seams[i].index != i) {
        throw EditTransitionException(
          EditTransitionErrorCode.invalidField,
          'seams[$i].index must equal $i, got ${seams[i].index}',
        );
      }
    }
    return EditTransitionPlan._(
      request: request,
      filterGraph: filterGraph,
      exportFilterGraph: exportFilterGraph,
      previewFilterGraph: previewFilterGraph,
      audioFilterGraph: audioFilterGraph,
      outputPixelFormat: outputFormat,
      exportPixelFormat: exportFormat,
      previewPixelFormat: previewFormat,
      requestedDurationSeconds: requested,
      appliedDurationSeconds: applied,
      outputDurationSeconds: outputDuration,
      seams: unmodifiableList(seams),
      warnings: unmodifiableList(warnings),
    );
  }

  const EditTransitionPlan._({
    required this.request,
    required this.filterGraph,
    required this.exportFilterGraph,
    required this.previewFilterGraph,
    required this.audioFilterGraph,
    required this.outputPixelFormat,
    required this.exportPixelFormat,
    required this.previewPixelFormat,
    required this.requestedDurationSeconds,
    required this.appliedDurationSeconds,
    required this.outputDurationSeconds,
    required this.seams,
    required this.warnings,
  });

  /// Request that produced this plan.
  final EditTransitionRequest request;

  /// Filter graph selected for [EditTransitionRequest.intent].
  ///
  /// Ends in `[vout]`, and in `[aout]` when audio is included.
  final String filterGraph;

  /// Full export video+optional-audio graph ending in `yuv420p`.
  final String exportFilterGraph;

  /// Preview video+optional-audio graph ending in `rgb24`.
  final String previewFilterGraph;

  /// Standalone audio graph ending in `[aout]`, or empty when audio is
  /// omitted.
  final String audioFilterGraph;

  /// Pixel format of the video branch of [filterGraph].
  final String outputPixelFormat;

  /// Pixel format of the video branch of [exportFilterGraph].
  final String exportPixelFormat;

  /// Pixel format of the video branch of [previewFilterGraph].
  final String previewPixelFormat;

  /// Duration requested before handle shortening.
  final double requestedDurationSeconds;

  /// Duration actually applied at every seam.
  final double appliedDurationSeconds;

  /// Output program duration in seconds.
  final double outputDurationSeconds;

  /// Planned seams in clip order.
  final List<EditTransitionSeam> seams;

  /// Stable warnings, already de-duplicated by the planner.
  final List<EditTransitionWarning> warnings;

  /// Whether [appliedDurationSeconds] is shorter than the request.
  bool get wasShortened => appliedDurationSeconds < requestedDurationSeconds;

  /// Canonical JSON object with lexicographic keys and `version: 1`.
  Map<String, dynamic> toJson() => {
    'appliedDurationSeconds': appliedDurationSeconds,
    'audioFilterGraph': audioFilterGraph,
    'exportFilterGraph': exportFilterGraph,
    'exportPixelFormat': exportPixelFormat,
    'filterGraph': filterGraph,
    'outputDurationSeconds': outputDurationSeconds,
    'outputPixelFormat': outputPixelFormat,
    'previewFilterGraph': previewFilterGraph,
    'previewPixelFormat': previewPixelFormat,
    'request': request.toJson(),
    'requestedDurationSeconds': requestedDurationSeconds,
    'seams': [for (final seam in seams) seam.toJson()],
    'version': editTransitionPlanSchemaVersion,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON. Unknown [version] values are rejected.
  factory EditTransitionPlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final version = requireInt(
      requireField(object, 'version'),
      '$name.version',
    );
    if (version != editTransitionPlanSchemaVersion) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'Unsupported edit-transition plan version: $version',
      );
    }
    final rawSeams = requireList(requireField(object, 'seams'), '$name.seams');
    final seams = <EditTransitionSeam>[
      for (var i = 0; i < rawSeams.length; i++)
        EditTransitionSeam.fromJson(rawSeams[i], '$name.seams[$i]'),
    ];
    final rawWarnings = requireList(
      requireField(object, 'warnings'),
      '$name.warnings',
    );
    final warnings = <EditTransitionWarning>[
      for (var i = 0; i < rawWarnings.length; i++)
        EditTransitionWarning.fromJson(rawWarnings[i], '$name.warnings[$i]'),
    ];
    return EditTransitionPlan(
      request: EditTransitionRequest.fromJson(
        requireField(object, 'request'),
        '$name.request',
      ),
      filterGraph: requireNonEmptyString(
        requireField(object, 'filterGraph'),
        '$name.filterGraph',
      ),
      exportFilterGraph: requireNonEmptyString(
        requireField(object, 'exportFilterGraph'),
        '$name.exportFilterGraph',
      ),
      previewFilterGraph: requireNonEmptyString(
        requireField(object, 'previewFilterGraph'),
        '$name.previewFilterGraph',
      ),
      audioFilterGraph: requireString(
        requireField(object, 'audioFilterGraph'),
        '$name.audioFilterGraph',
      ),
      outputPixelFormat: requireNonEmptyString(
        requireField(object, 'outputPixelFormat'),
        '$name.outputPixelFormat',
      ),
      exportPixelFormat: requireNonEmptyString(
        requireField(object, 'exportPixelFormat'),
        '$name.exportPixelFormat',
      ),
      previewPixelFormat: requireNonEmptyString(
        requireField(object, 'previewPixelFormat'),
        '$name.previewPixelFormat',
      ),
      requestedDurationSeconds: requireFinite(
        requireField(object, 'requestedDurationSeconds'),
        '$name.requestedDurationSeconds',
      ),
      appliedDurationSeconds: requireFinite(
        requireField(object, 'appliedDurationSeconds'),
        '$name.appliedDurationSeconds',
      ),
      outputDurationSeconds: requireFinite(
        requireField(object, 'outputDurationSeconds'),
        '$name.outputDurationSeconds',
      ),
      seams: seams,
      warnings: warnings,
    );
  }

  /// Byte-deterministic Markdown summary. Repeated calls are identical.
  String toMarkdown() {
    final preset = request.preset;
    final buffer = StringBuffer();
    buffer.writeln('# Editorial Transition Plan');
    buffer.writeln();
    buffer.writeln('## Input');
    buffer.writeln();
    buffer.writeln('- Preset: ${preset.nameEn} (`${preset.id}`)');
    buffer.writeln('- Transition: `${preset.transition.id}`');
    buffer.writeln(
      '- Requested duration: ${formatFilterDouble(requestedDurationSeconds)}s',
    );
    buffer.writeln(
      '- Applied duration: ${formatFilterDouble(appliedDurationSeconds)}s',
    );
    buffer.writeln(
      '- Acrossfade: ${request.effectiveAcrossfadeEnabled} '
      '(curve1=${preset.curve1.id}, curve2=${preset.curve2.id})',
    );
    buffer.writeln(
      '- Output: ${request.sizeToken} @ '
      '${formatFilterDouble(request.frameRate)} fps, '
      '$outputPixelFormat, ${formatFilterDouble(outputDurationSeconds)}s',
    );
    buffer.writeln('- Intent: ${request.intent.id}');
    buffer.writeln('- Inputs: ${request.inputCount}');
    buffer.writeln('- Include audio: ${request.includeAudio}');
    buffer.writeln();
    buffer.writeln('## Clips');
    buffer.writeln();
    for (var i = 0; i < request.clips.length; i++) {
      final clip = request.clips[i];
      buffer.writeln(
        '- [$i] `${clip.id}` '
        '${formatFilterDouble(clip.inPoint)}s–'
        '${formatFilterDouble(clip.outPoint)}s '
        '(${formatFilterDouble(clip.durationSeconds)}s)',
      );
    }
    buffer.writeln();
    buffer.writeln('## Seams');
    buffer.writeln();
    for (final seam in seams) {
      buffer.writeln(
        '- #${seam.index} `${seam.outgoingClipId}` → '
        '`${seam.incomingClipId}` `${seam.transition.id}` '
        '${formatFilterDouble(seam.startSeconds)}s–'
        '${formatFilterDouble(seam.endSeconds)}s '
        '(mid ${formatFilterDouble(seam.midpointSeconds)}s, '
        'offset ${formatFilterDouble(seam.offsetSeconds)}s)',
      );
    }
    buffer.writeln();
    buffer.writeln('## Export filter graph');
    buffer.writeln();
    buffer.writeln('```');
    buffer.writeln(exportFilterGraph);
    buffer.writeln('```');
    buffer.writeln();
    buffer.writeln('## Preview filter graph');
    buffer.writeln();
    buffer.writeln('```');
    buffer.writeln(previewFilterGraph);
    buffer.writeln('```');
    if (audioFilterGraph.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('## Audio filter graph');
      buffer.writeln();
      buffer.writeln('```');
      buffer.writeln(audioFilterGraph);
      buffer.writeln('```');
    }
    buffer.writeln();
    buffer.writeln('## Warnings');
    buffer.writeln();
    if (warnings.isEmpty) {
      buffer.writeln('- none');
    } else {
      for (final warning in warnings) {
        buffer.writeln('- `${warning.code.id}`: ${warning.message}');
      }
    }
    return buffer.toString();
  }

  static void _requireGraph(String value, String name) {
    if (value.trim().isEmpty || !value.contains('[vout]')) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        '$name must be a non-empty FFmpeg graph ending in [vout]',
      );
    }
  }

  static void _requireAudioGraph(String value, String name) {
    if (value.trim().isEmpty || !value.contains('[aout]')) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        '$name must be a non-empty FFmpeg graph ending in [aout]',
      );
    }
  }

  static String _requireToken(String value, String name) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw EditTransitionException(
        EditTransitionErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    return trimmed;
  }

  @override
  bool operator ==(Object other) =>
      other is EditTransitionPlan &&
      other.request == request &&
      other.filterGraph == filterGraph &&
      other.exportFilterGraph == exportFilterGraph &&
      other.previewFilterGraph == previewFilterGraph &&
      other.audioFilterGraph == audioFilterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.exportPixelFormat == exportPixelFormat &&
      other.previewPixelFormat == previewPixelFormat &&
      other.requestedDurationSeconds == requestedDurationSeconds &&
      other.appliedDurationSeconds == appliedDurationSeconds &&
      other.outputDurationSeconds == outputDurationSeconds &&
      listEquals(other.seams, seams) &&
      listEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
    request,
    filterGraph,
    exportFilterGraph,
    previewFilterGraph,
    audioFilterGraph,
    outputPixelFormat,
    exportPixelFormat,
    previewPixelFormat,
    requestedDurationSeconds,
    appliedDurationSeconds,
    outputDurationSeconds,
    Object.hashAll(seams),
    Object.hashAll(warnings),
  );
}
