/// Input DTOs, planned handles, payloads for the existing
/// `SplitEditJLCutOp`, suppression records, error / warning codes,
/// and FFmpeg command models for Increment 24.01.
/// Web-safe: no dart:io.
///
/// Public type names deliberately avoid colliding with
/// `SplitEditJLCutOp`, `AudioLeadKind`, `DialogueCue`, and
/// `FillerCutWordTimestamp`.
library;

import 'split_edit_handles_json.dart';

/// Stable error codes returned by [SplitEditHandlePlanner]. The
/// planner never invents, guesses, or runs ASR to fill in missing
/// word-level timestamps.
abstract final class SplitEditHandleCodes {
  /// [SplitEditHandlePlanner.plan] was called with
  /// `requireWordTimestamps: true` and a null or empty word list.
  static const missingWordTimestamps =
      'SPLIT_EDIT_HANDLES_MISSING_WORD_TIMESTAMPS';

  /// A word interval is reversed, negative, non-monotonic, or extends
  /// past the source duration.
  static const invalidWordTimestamps =
      'SPLIT_EDIT_HANDLES_INVALID_WORD_TIMESTAMPS';

  /// A word index is negative or duplicated.
  static const invalidWordIndex = 'SPLIT_EDIT_HANDLES_INVALID_WORD_INDEX';

  /// [sourceDurationMs] is not a positive safe integer.
  static const invalidSourceDuration =
      'SPLIT_EDIT_HANDLES_INVALID_SOURCE_DURATION';

  /// The shot list is empty, has gaps, overlaps, mismatched source
  /// ranges, or does not cover `[0, sourceDurationMs]`.
  static const invalidShots = 'SPLIT_EDIT_HANDLES_INVALID_SHOTS';

  /// A shot or clip identifier is empty or duplicated.
  static const duplicateShotId = 'SPLIT_EDIT_HANDLES_DUPLICATE_SHOT_ID';
}

/// Reasons recorded on suppressed or clamped handle candidates.
abstract final class SplitEditHandleReasons {
  static const locked = 'locked';
  static const cutsTooClose = 'cuts_too_close';
  static const minPictureHandle = 'min_picture_handle';
  static const insufficientDuration = 'insufficient_duration';
  static const handleExceedsMaxLead = 'handle_exceeds_max_lead';
  static const handleExceedsMaxLag = 'handle_exceeds_max_lag';
  static const handleClamped = 'handle_clamped';
}

/// Kind of planned handle at a picture cut.
///
/// Wire keys are snake_case so they do not collide with
/// `AudioLeadKind`'s `jCut` / `lCut` / `straightCut`.
enum SplitEditHandleKind {
  /// Audio switches before the picture (classic J-cut, no overlap).
  jCut('j_cut'),

  /// Audio switches after the picture (classic L-cut, no overlap).
  lCut('l_cut'),

  /// Incoming audio starts early and outgoing audio lingers, producing
  /// an overlap that is mixed with `acrossfade`.
  overlap('overlap'),

  /// Picture and audio share the same cut (no handle applied).
  straight('straight');

  const SplitEditHandleKind(this.id);

  final String id;

  static SplitEditHandleKind fromId(String id) {
    for (final value in SplitEditHandleKind.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'kind', 'unknown split-edit handle kind');
  }

  static SplitEditHandleKind fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'kind', 'must be a string');
    }
    return fromId(json);
  }
}

/// One aligned picture shot plus the linked audio/video clip ids that
/// a later `SplitEditJLCutOp` would target.
final class SplitEditShotSpan {
  SplitEditShotSpan({
    required String shotId,
    required String videoClipId,
    required String audioClipId,
    required int startMs,
    required int endMs,
    required int sourceInMs,
    required int sourceOutMs,
    int? mediaDurationMs,
    this.locked = false,
    String? mediaRef,
  }) : shotId = requireNonEmptyString(shotId, 'shotId'),
       videoClipId = requireNonEmptyString(videoClipId, 'videoClipId'),
       audioClipId = requireNonEmptyString(audioClipId, 'audioClipId'),
       startMs = _nonNegative(startMs, 'startMs'),
       endMs = _nonNegative(endMs, 'endMs'),
       sourceInMs = _nonNegative(sourceInMs, 'sourceInMs'),
       sourceOutMs = _nonNegative(sourceOutMs, 'sourceOutMs'),
       mediaDurationMs = _positive(
         mediaDurationMs ?? sourceOutMs,
         'mediaDurationMs',
       ),
       mediaRef = _optionalNonEmpty(mediaRef, 'mediaRef') {
    if (this.endMs <= this.startMs) {
      throw ArgumentError.value(
        this.endMs,
        'endMs',
        'must be > startMs (${this.startMs})',
      );
    }
    if (this.sourceOutMs <= this.sourceInMs) {
      throw ArgumentError.value(
        this.sourceOutMs,
        'sourceOutMs',
        'must be > sourceInMs (${this.sourceInMs})',
      );
    }
    if (this.sourceOutMs - this.sourceInMs != this.endMs - this.startMs) {
      throw ArgumentError.value(
        this.sourceOutMs - this.sourceInMs,
        'source range',
        'must equal picture duration (${this.endMs - this.startMs})',
      );
    }
    if (this.mediaDurationMs < this.sourceOutMs) {
      throw ArgumentError.value(
        this.mediaDurationMs,
        'mediaDurationMs',
        'must be >= sourceOutMs (${this.sourceOutMs})',
      );
    }
  }

  static const jsonKeys = <String>[
    'audioClipId',
    'endMs',
    'locked',
    'mediaDurationMs',
    'mediaRef',
    'shotId',
    'sourceInMs',
    'sourceOutMs',
    'startMs',
    'videoClipId',
  ];

  final String shotId;
  final String videoClipId;
  final String audioClipId;

  /// Inclusive picture start on the program timeline, in milliseconds.
  final int startMs;

  /// Exclusive picture end on the program timeline, in milliseconds.
  final int endMs;

  /// Picture start in the source media, in milliseconds.
  final int sourceInMs;

  /// Picture end in the source media, in milliseconds.
  final int sourceOutMs;

  /// Total source media duration. Audio pre-roll is `[0, sourceInMs]`
  /// and audio tail is `[sourceOutMs, mediaDurationMs]`.
  final int mediaDurationMs;

  /// When true, handles at this shot's outgoing (and, if it is the
  /// incoming side of a joint, incoming) cut are suppressed.
  final bool locked;

  /// Optional media path hint used as the FFmpeg input placeholder
  /// key; defaults to [shotId].
  final String? mediaRef;

  int get durationMs => endMs - startMs;

  int get availablePreRollMs => sourceInMs;

  int get availableTailMs => mediaDurationMs - sourceOutMs;

  String get inputKey => mediaRef ?? shotId;

  Map<String, Object?> toJson() => {
    'audioClipId': audioClipId,
    'endMs': endMs,
    'locked': locked,
    'mediaDurationMs': mediaDurationMs,
    'mediaRef': mediaRef,
    'shotId': shotId,
    'sourceInMs': sourceInMs,
    'sourceOutMs': sourceOutMs,
    'startMs': startMs,
    'videoClipId': videoClipId,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SplitEditShotSpan.fromJson(Map<String, Object?> json) =>
      SplitEditShotSpan(
        shotId: requireJsonString(json, 'shotId'),
        videoClipId: requireJsonString(json, 'videoClipId'),
        audioClipId: requireJsonString(json, 'audioClipId'),
        startMs: requireJsonInt(json, 'startMs'),
        endMs: requireJsonInt(json, 'endMs'),
        sourceInMs: requireJsonInt(json, 'sourceInMs'),
        sourceOutMs: requireJsonInt(json, 'sourceOutMs'),
        mediaDurationMs: optionalJsonInt(json, 'mediaDurationMs'),
        locked: json.containsKey('locked')
            ? requireJsonBool(json, 'locked')
            : false,
        mediaRef: optionalJsonString(json, 'mediaRef'),
      );

  @override
  bool operator ==(Object other) =>
      other is SplitEditShotSpan &&
      other.shotId == shotId &&
      other.videoClipId == videoClipId &&
      other.audioClipId == audioClipId &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.sourceInMs == sourceInMs &&
      other.sourceOutMs == sourceOutMs &&
      other.mediaDurationMs == mediaDurationMs &&
      other.locked == locked &&
      other.mediaRef == mediaRef;

  @override
  int get hashCode => Object.hash(
    shotId,
    videoClipId,
    audioClipId,
    startMs,
    endMs,
    sourceInMs,
    sourceOutMs,
    mediaDurationMs,
    locked,
    mediaRef,
  );

  @override
  String toString() =>
      'SplitEditShotSpan($shotId $startMs-$endMs locked=$locked)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    requireSafeInt(value, name);
    return value;
  }

  static String? _optionalNonEmpty(String? value, String name) {
    if (value == null) return null;
    return requireNonEmptyString(value, name);
  }
}

/// Caller-supplied word-level timestamp. The planner never invents
/// these; missing lists are either ignored (preset handles) or
/// rejected with [SplitEditHandleCodes.missingWordTimestamps].
final class SplitEditHandleWordTimestamp {
  SplitEditHandleWordTimestamp({
    required int wordIndex,
    required this.text,
    required int startMs,
    required int endMs,
  }) : wordIndex = _index(wordIndex),
       startMs = _nonNegative(startMs, 'startMs'),
       endMs = _nonNegative(endMs, 'endMs') {
    if (this.endMs <= this.startMs) {
      throw ArgumentError.value(
        this.endMs,
        'endMs',
        'must be > startMs (${this.startMs})',
      );
    }
  }

  static const jsonKeys = <String>[
    'endMs',
    'startMs',
    'text',
    'wordIndex',
  ];

  final int wordIndex;
  final String text;
  final int startMs;
  final int endMs;

  int get durationMs => endMs - startMs;

  Map<String, Object?> toJson() => {
    'endMs': endMs,
    'startMs': startMs,
    'text': text,
    'wordIndex': wordIndex,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SplitEditHandleWordTimestamp.fromJson(Map<String, Object?> json) =>
      SplitEditHandleWordTimestamp(
        wordIndex: requireJsonInt(json, 'wordIndex'),
        text: requireJsonString(json, 'text'),
        startMs: requireJsonInt(json, 'startMs'),
        endMs: requireJsonInt(json, 'endMs'),
      );

  @override
  bool operator ==(Object other) =>
      other is SplitEditHandleWordTimestamp &&
      other.wordIndex == wordIndex &&
      other.text == text &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(wordIndex, text, startMs, endMs);

  @override
  String toString() =>
      'SplitEditHandleWordTimestamp(#$wordIndex "$text" $startMs-$endMs)';

  static int _index(int value) {
    requireNonNegativeInt(value, 'wordIndex');
    requireSafeInt(value, 'wordIndex');
    return value;
  }

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// Payload that can be passed to the existing `SplitEditJLCutOp`
/// constructor. This is not an `NleOp` subclass.
final class SplitEditJlCutOpPayload {
  SplitEditJlCutOpPayload({
    required String videoClipId,
    required String audioClipId,
    required String edge,
    required String target,
    required int deltaMs,
  }) : videoClipId = requireNonEmptyString(videoClipId, 'videoClipId'),
       audioClipId = requireNonEmptyString(audioClipId, 'audioClipId'),
       edge = _edge(edge),
       target = _target(target),
       deltaMs = _delta(deltaMs),
       delta = canonicalRationalSeconds(deltaMs) {
    if (this.deltaMs == 0) {
      throw ArgumentError.value(this.deltaMs, 'deltaMs', 'must be non-zero');
    }
  }

  static const jsonKeys = <String>[
    'audioClipId',
    'delta',
    'deltaMs',
    'edge',
    'target',
    'videoClipId',
  ];

  final String videoClipId;
  final String audioClipId;

  /// `in` or `out`, matching `SplitEditJLCutOp.edge`.
  final String edge;

  /// `audio` or `video`, matching `SplitEditJLCutOp.target`.
  final String target;

  /// Signed handle size in milliseconds. Negative with [edge] `in`
  /// moves audio in earlier (J-cut); positive with [edge] `out`
  /// extends audio later (L-cut).
  final int deltaMs;

  /// Canonical rational seconds (`n` / `d`) in the same shape as
  /// `Q.toJson()`, already reduced, so `Q.fromJson(delta)` is legal.
  final Map<String, Object> delta;

  Map<String, Object?> toJson() => {
    'audioClipId': audioClipId,
    'delta': {'d': delta['d'], 'n': delta['n']},
    'deltaMs': deltaMs,
    'edge': edge,
    'target': target,
    'videoClipId': videoClipId,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SplitEditJlCutOpPayload.fromJson(Map<String, Object?> json) {
    final deltaMs = requireJsonInt(json, 'deltaMs');
    final payload = SplitEditJlCutOpPayload(
      videoClipId: requireJsonString(json, 'videoClipId'),
      audioClipId: requireJsonString(json, 'audioClipId'),
      edge: requireJsonString(json, 'edge'),
      target: requireJsonString(json, 'target'),
      deltaMs: deltaMs,
    );
    final rawDelta = requireJsonMap(json, 'delta');
    if (rawDelta['n'] != payload.delta['n'] ||
        rawDelta['d'] != payload.delta['d']) {
      throw ArgumentError.value(
        rawDelta,
        'delta',
        'does not match canonical reduction of deltaMs ($deltaMs)',
      );
    }
    return payload;
  }

  @override
  bool operator ==(Object other) =>
      other is SplitEditJlCutOpPayload &&
      other.videoClipId == videoClipId &&
      other.audioClipId == audioClipId &&
      other.edge == edge &&
      other.target == target &&
      other.deltaMs == deltaMs &&
      other.delta['n'] == delta['n'] &&
      other.delta['d'] == delta['d'];

  @override
  int get hashCode => Object.hash(
    videoClipId,
    audioClipId,
    edge,
    target,
    deltaMs,
    delta['n'],
    delta['d'],
  );

  @override
  String toString() =>
      'SplitEditJlCutOpPayload($videoClipId/$audioClipId '
      '$target $edge ${deltaMs}ms)';

  static String _edge(String value) {
    if (value != 'in' && value != 'out') {
      throw ArgumentError.value(value, 'edge', "must be 'in' or 'out'");
    }
    return value;
  }

  static String _target(String value) {
    if (value != 'audio' && value != 'video') {
      throw ArgumentError.value(value, 'target', "must be 'audio' or 'video'");
    }
    return value;
  }

  static int _delta(int value) {
    if (value == 0) {
      throw ArgumentError.value(value, 'deltaMs', 'must be non-zero');
    }
    final abs = value < 0 ? -value : value;
    requireSafeInt(abs, 'deltaMs');
    return value;
  }
}

/// Reduce [durationMs] / 1000 to a canonical rational seconds map
/// matching `Q.toJson()` (`n` as a decimal string, `d` as an int).
Map<String, Object> canonicalRationalSeconds(int durationMs) {
  var n = durationMs;
  var d = 1000;
  final g = _gcd(n < 0 ? -n : n, d);
  n = n ~/ g;
  d = d ~/ g;
  return {'d': d, 'n': n.toString()};
}

int _gcd(int a, int b) {
  var x = a;
  var y = b;
  while (y != 0) {
    final t = x % y;
    x = y;
    y = t;
  }
  return x;
}

/// A planned (or suppressed-as-straight) handle at one picture cut.
final class PlannedSplitEditHandle {
  PlannedSplitEditHandle({
    required String cutId,
    required int atMs,
    required this.kind,
    required String outgoingShotId,
    required String incomingShotId,
    required int audioLeadMs,
    required int audioLagMs,
    int? audioSwitchMs,
    required this.fromDialogue,
    required List<String> warnings,
    required List<SplitEditJlCutOpPayload> payloads,
  }) : cutId = requireNonEmptyString(cutId, 'cutId'),
       atMs = _nonNegative(atMs, 'atMs'),
       outgoingShotId = requireNonEmptyString(outgoingShotId, 'outgoingShotId'),
       incomingShotId = requireNonEmptyString(incomingShotId, 'incomingShotId'),
       audioLeadMs = _nonNegative(audioLeadMs, 'audioLeadMs'),
       audioLagMs = _nonNegative(audioLagMs, 'audioLagMs'),
       audioSwitchMs = audioSwitchMs == null
           ? null
           : _nonNegative(audioSwitchMs, 'audioSwitchMs'),
       warnings = unmodifiableList(warnings),
       payloads = unmodifiableList(payloads) {
    if (kind == SplitEditHandleKind.overlap) {
      if (this.audioLeadMs <= 0 || this.audioLagMs <= 0) {
        throw ArgumentError.value(
          kind,
          'kind',
          'overlap requires positive lead and lag',
        );
      }
      if (this.audioSwitchMs != null) {
        throw ArgumentError.value(
          this.audioSwitchMs,
          'audioSwitchMs',
          'must be null for overlap handles',
        );
      }
    } else if (kind == SplitEditHandleKind.jCut) {
      if (this.audioLeadMs <= 0 || this.audioLagMs != 0) {
        throw ArgumentError.value(
          kind,
          'kind',
          'j_cut requires positive lead and zero lag',
        );
      }
    } else if (kind == SplitEditHandleKind.lCut) {
      if (this.audioLagMs <= 0 || this.audioLeadMs != 0) {
        throw ArgumentError.value(
          kind,
          'kind',
          'l_cut requires positive lag and zero lead',
        );
      }
    } else if (this.audioLeadMs != 0 || this.audioLagMs != 0) {
      throw ArgumentError.value(
        kind,
        'kind',
        'straight cuts must have zero lead and lag',
      );
    }
    if (kind != SplitEditHandleKind.overlap && this.audioSwitchMs == null) {
      throw ArgumentError.value(
        this.audioSwitchMs,
        'audioSwitchMs',
        'required for non-overlap handles',
      );
    }
  }

  static const jsonKeys = <String>[
    'atMs',
    'audioLagMs',
    'audioLeadMs',
    'audioSwitchMs',
    'cutId',
    'fromDialogue',
    'incomingShotId',
    'kind',
    'outgoingShotId',
    'payloads',
    'warnings',
  ];

  final String cutId;
  final int atMs;
  final SplitEditHandleKind kind;
  final String outgoingShotId;
  final String incomingShotId;
  final int audioLeadMs;
  final int audioLagMs;

  /// Timeline time at which audio switches for a classic J or L cut.
  /// Null when [kind] is [SplitEditHandleKind.overlap].
  final int? audioSwitchMs;

  /// True when lead or lag was taken from a supplied word timestamp
  /// rather than the preset default.
  final bool fromDialogue;

  final List<String> warnings;
  final List<SplitEditJlCutOpPayload> payloads;

  int get overlapMs =>
      kind == SplitEditHandleKind.overlap ? audioLeadMs + audioLagMs : 0;

  Map<String, Object?> toJson() => {
    'atMs': atMs,
    'audioLagMs': audioLagMs,
    'audioLeadMs': audioLeadMs,
    'audioSwitchMs': audioSwitchMs,
    'cutId': cutId,
    'fromDialogue': fromDialogue,
    'incomingShotId': incomingShotId,
    'kind': kind.id,
    'outgoingShotId': outgoingShotId,
    'payloads': [for (final payload in payloads) payload.toJson()],
    'warnings': List<String>.from(warnings),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory PlannedSplitEditHandle.fromJson(Map<String, Object?> json) =>
      PlannedSplitEditHandle(
        cutId: requireJsonString(json, 'cutId'),
        atMs: requireJsonInt(json, 'atMs'),
        kind: SplitEditHandleKind.fromJson(json['kind']),
        outgoingShotId: requireJsonString(json, 'outgoingShotId'),
        incomingShotId: requireJsonString(json, 'incomingShotId'),
        audioLeadMs: requireJsonInt(json, 'audioLeadMs'),
        audioLagMs: requireJsonInt(json, 'audioLagMs'),
        audioSwitchMs: optionalJsonInt(json, 'audioSwitchMs'),
        fromDialogue: requireJsonBool(json, 'fromDialogue'),
        warnings: requireJsonStringList(json, 'warnings'),
        payloads: [
          for (final item in requireJsonList(json, 'payloads'))
            SplitEditJlCutOpPayload.fromJson(asJsonMap(item, 'payloads[]')),
        ],
      );

  @override
  bool operator ==(Object other) =>
      other is PlannedSplitEditHandle &&
      other.cutId == cutId &&
      other.atMs == atMs &&
      other.kind == kind &&
      other.outgoingShotId == outgoingShotId &&
      other.incomingShotId == incomingShotId &&
      other.audioLeadMs == audioLeadMs &&
      other.audioLagMs == audioLagMs &&
      other.audioSwitchMs == audioSwitchMs &&
      other.fromDialogue == fromDialogue &&
      listEquals(other.warnings, warnings) &&
      listEquals(other.payloads, payloads);

  @override
  int get hashCode => Object.hash(
    cutId,
    atMs,
    kind,
    outgoingShotId,
    incomingShotId,
    audioLeadMs,
    audioLagMs,
    audioSwitchMs,
    fromDialogue,
    Object.hashAll(warnings),
    Object.hashAll(payloads),
  );

  @override
  String toString() =>
      'PlannedSplitEditHandle($cutId @${atMs}ms ${kind.id} '
      'j=${audioLeadMs}ms l=${audioLagMs}ms)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// A handle that was considered and then suppressed to a straight cut.
final class SuppressedSplitEditHandle {
  SuppressedSplitEditHandle({
    required String cutId,
    required int atMs,
    required String reason,
    required int desiredLeadMs,
    required int desiredLagMs,
  }) : cutId = requireNonEmptyString(cutId, 'cutId'),
       atMs = _nonNegative(atMs, 'atMs'),
       reason = requireNonEmptyString(reason, 'reason'),
       desiredLeadMs = _nonNegative(desiredLeadMs, 'desiredLeadMs'),
       desiredLagMs = _nonNegative(desiredLagMs, 'desiredLagMs');

  static const jsonKeys = <String>[
    'atMs',
    'cutId',
    'desiredLagMs',
    'desiredLeadMs',
    'reason',
  ];

  final String cutId;
  final int atMs;
  final String reason;
  final int desiredLeadMs;
  final int desiredLagMs;

  Map<String, Object?> toJson() => {
    'atMs': atMs,
    'cutId': cutId,
    'desiredLagMs': desiredLagMs,
    'desiredLeadMs': desiredLeadMs,
    'reason': reason,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SuppressedSplitEditHandle.fromJson(Map<String, Object?> json) =>
      SuppressedSplitEditHandle(
        cutId: requireJsonString(json, 'cutId'),
        atMs: requireJsonInt(json, 'atMs'),
        reason: requireJsonString(json, 'reason'),
        desiredLeadMs: requireJsonInt(json, 'desiredLeadMs'),
        desiredLagMs: requireJsonInt(json, 'desiredLagMs'),
      );

  @override
  bool operator ==(Object other) =>
      other is SuppressedSplitEditHandle &&
      other.cutId == cutId &&
      other.atMs == atMs &&
      other.reason == reason &&
      other.desiredLeadMs == desiredLeadMs &&
      other.desiredLagMs == desiredLagMs;

  @override
  int get hashCode =>
      Object.hash(cutId, atMs, reason, desiredLeadMs, desiredLagMs);

  @override
  String toString() =>
      'SuppressedSplitEditHandle($cutId @${atMs}ms $reason)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// One FFmpeg input used by the compiled filter graph.
final class SplitEditHandleFfmpegInput {
  SplitEditHandleFfmpegInput({
    required String shotId,
    required int inputIndex,
    required String pathPlaceholder,
  }) : shotId = requireNonEmptyString(shotId, 'shotId'),
       inputIndex = _nonNegative(inputIndex, 'inputIndex'),
       pathPlaceholder = requireNonEmptyString(
         pathPlaceholder,
         'pathPlaceholder',
       );

  static const jsonKeys = <String>[
    'inputIndex',
    'pathPlaceholder',
    'shotId',
  ];

  final String shotId;
  final int inputIndex;
  final String pathPlaceholder;

  Map<String, Object?> toJson() => {
    'inputIndex': inputIndex,
    'pathPlaceholder': pathPlaceholder,
    'shotId': shotId,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SplitEditHandleFfmpegInput.fromJson(Map<String, Object?> json) =>
      SplitEditHandleFfmpegInput(
        shotId: requireJsonString(json, 'shotId'),
        inputIndex: requireJsonInt(json, 'inputIndex'),
        pathPlaceholder: requireJsonString(json, 'pathPlaceholder'),
      );

  @override
  bool operator ==(Object other) =>
      other is SplitEditHandleFfmpegInput &&
      other.shotId == shotId &&
      other.inputIndex == inputIndex &&
      other.pathPlaceholder == pathPlaceholder;

  @override
  int get hashCode => Object.hash(shotId, inputIndex, pathPlaceholder);

  @override
  String toString() =>
      'SplitEditHandleFfmpegInput($shotId #$inputIndex $pathPlaceholder)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// Compiled FFmpeg trim / atrim / concat / acrossfade command.
final class SplitEditHandleFfmpegCompose {
  SplitEditHandleFfmpegCompose({
    required List<String> args,
    required this.filterComplex,
    required List<SplitEditHandleFfmpegInput> inputs,
    required String outputFilename,
  }) : args = unmodifiableList(args),
       inputs = unmodifiableList(inputs),
       outputFilename = requireNonEmptyString(
         outputFilename,
         'outputFilename',
       ) {
    if (this.args.isEmpty) {
      throw ArgumentError.value(this.args, 'args', 'must not be empty');
    }
    if (this.inputs.isEmpty) {
      throw ArgumentError.value(this.inputs, 'inputs', 'must not be empty');
    }
    if (this.args.last != this.outputFilename &&
        this.args.last != outputPlaceholder) {
      throw ArgumentError.value(
        this.args.last,
        'args',
        'must end with outputFilename or $outputPlaceholder',
      );
    }
  }

  /// Placeholder substituted by the caller for the composed output path.
  static const outputPlaceholder = 'OUTPUT';

  static const defaultOutputFilename = 'split_edit_handles_output.mp4';

  /// Deterministic input placeholder for [shotId].
  static String shotPlaceholder(String shotId) => 'SHOT_$shotId';

  static const jsonKeys = <String>[
    'args',
    'filterComplex',
    'inputs',
    'outputFilename',
  ];

  final List<String> args;
  final String filterComplex;
  final List<SplitEditHandleFfmpegInput> inputs;
  final String outputFilename;

  Map<String, Object?> toJson() => {
    'args': List<String>.from(args),
    'filterComplex': filterComplex,
    'inputs': [for (final input in inputs) input.toJson()],
    'outputFilename': outputFilename,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SplitEditHandleFfmpegCompose.fromJson(Map<String, Object?> json) =>
      SplitEditHandleFfmpegCompose(
        args: requireJsonStringList(json, 'args'),
        filterComplex: requireJsonString(json, 'filterComplex'),
        inputs: [
          for (final item in requireJsonList(json, 'inputs'))
            SplitEditHandleFfmpegInput.fromJson(asJsonMap(item, 'inputs[]')),
        ],
        outputFilename: requireJsonString(json, 'outputFilename'),
      );

  @override
  bool operator ==(Object other) =>
      other is SplitEditHandleFfmpegCompose &&
      listEquals(other.args, args) &&
      other.filterComplex == filterComplex &&
      listEquals(other.inputs, inputs) &&
      other.outputFilename == outputFilename;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(args),
    filterComplex,
    Object.hashAll(inputs),
    outputFilename,
  );

  @override
  String toString() =>
      'SplitEditHandleFfmpegCompose(inputs=${inputs.length})';
}

/// One audio window contributed by a shot, used to compile atrim /
/// concat / acrossfade.
final class SplitEditAudioWindow {
  SplitEditAudioWindow({
    required String shotId,
    required int timelineStartMs,
    required int timelineEndMs,
    required int sourceInMs,
    required int sourceOutMs,
  }) : shotId = requireNonEmptyString(shotId, 'shotId'),
       timelineStartMs = _nonNegative(timelineStartMs, 'timelineStartMs'),
       timelineEndMs = _nonNegative(timelineEndMs, 'timelineEndMs'),
       sourceInMs = _nonNegative(sourceInMs, 'sourceInMs'),
       sourceOutMs = _nonNegative(sourceOutMs, 'sourceOutMs') {
    if (this.timelineEndMs <= this.timelineStartMs) {
      throw ArgumentError.value(
        this.timelineEndMs,
        'timelineEndMs',
        'must be > timelineStartMs (${this.timelineStartMs})',
      );
    }
    if (this.sourceOutMs <= this.sourceInMs) {
      throw ArgumentError.value(
        this.sourceOutMs,
        'sourceOutMs',
        'must be > sourceInMs (${this.sourceInMs})',
      );
    }
    if (this.sourceOutMs - this.sourceInMs !=
        this.timelineEndMs - this.timelineStartMs) {
      throw ArgumentError.value(
        this.sourceOutMs - this.sourceInMs,
        'source range',
        'must equal audio window duration',
      );
    }
  }

  static const jsonKeys = <String>[
    'shotId',
    'sourceInMs',
    'sourceOutMs',
    'timelineEndMs',
    'timelineStartMs',
  ];

  final String shotId;
  final int timelineStartMs;
  final int timelineEndMs;
  final int sourceInMs;
  final int sourceOutMs;

  int get durationMs => timelineEndMs - timelineStartMs;

  Map<String, Object?> toJson() => {
    'shotId': shotId,
    'sourceInMs': sourceInMs,
    'sourceOutMs': sourceOutMs,
    'timelineEndMs': timelineEndMs,
    'timelineStartMs': timelineStartMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SplitEditAudioWindow.fromJson(Map<String, Object?> json) =>
      SplitEditAudioWindow(
        shotId: requireJsonString(json, 'shotId'),
        timelineStartMs: requireJsonInt(json, 'timelineStartMs'),
        timelineEndMs: requireJsonInt(json, 'timelineEndMs'),
        sourceInMs: requireJsonInt(json, 'sourceInMs'),
        sourceOutMs: requireJsonInt(json, 'sourceOutMs'),
      );

  @override
  bool operator ==(Object other) =>
      other is SplitEditAudioWindow &&
      other.shotId == shotId &&
      other.timelineStartMs == timelineStartMs &&
      other.timelineEndMs == timelineEndMs &&
      other.sourceInMs == sourceInMs &&
      other.sourceOutMs == sourceOutMs;

  @override
  int get hashCode => Object.hash(
    shotId,
    timelineStartMs,
    timelineEndMs,
    sourceInMs,
    sourceOutMs,
  );

  @override
  String toString() =>
      'SplitEditAudioWindow($shotId $timelineStartMs-$timelineEndMs)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}
