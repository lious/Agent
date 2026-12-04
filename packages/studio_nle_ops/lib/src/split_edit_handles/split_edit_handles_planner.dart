/// Dialogue-driven (and preset) J/L-cut handle planner.
/// Web-safe: no dart:io.
///
/// This planner only emits a deterministic handle plan and payloads
/// that can be given to the existing `SplitEditJLCutOp`. It does not
/// apply edits, does not subclass `NleOp`, and does not invent ASR
/// when word-level timestamps are missing.
library;

import 'split_edit_handles_config.dart';
import 'split_edit_handles_json.dart';
import 'split_edit_handles_models.dart';
import 'split_edit_handles_plan.dart';

/// Compiles a validated [SplitEditHandleConfig] plus picture shots
/// (and optional word-level timestamps) into a
/// [SplitEditHandlePlan].
final class SplitEditHandlePlanner {
  const SplitEditHandlePlanner();

  /// Plan J/L handles for [shots].
  ///
  /// When [words] is null or empty and [requireWordTimestamps] is
  /// false, each cut uses the preset default lead / lag. The planner
  /// never fabricates word timestamps.
  ///
  /// When [requireWordTimestamps] is true, a null or empty [words]
  /// list returns [SplitEditHandleCodes.missingWordTimestamps].
  ///
  /// Optional [maxAudioLeadMs], [maxAudioLagMs], and
  /// [minPictureHandleMs] further clamp the preset caps (values are
  /// snapped onto the config frame grid).
  SplitEditHandleOutcome plan({
    required SplitEditHandleConfig config,
    required int sourceDurationMs,
    required List<SplitEditShotSpan> shots,
    List<SplitEditHandleWordTimestamp>? words,
    bool requireWordTimestamps = false,
    int? maxAudioLeadMs,
    int? maxAudioLagMs,
    int? minPictureHandleMs,
  }) {
    if (sourceDurationMs <= 0) {
      return SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidSourceDuration,
        'sourceDurationMs must be a positive safe integer',
      );
    }
    if (sourceDurationMs > maxSafeInt) {
      return SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidSourceDuration,
        'sourceDurationMs must be <= 2^53 - 1',
      );
    }

    if (requireWordTimestamps && (words == null || words.isEmpty)) {
      return SplitEditHandleOutcome.error(
        SplitEditHandleCodes.missingWordTimestamps,
        'word-level timestamps are required and were not supplied; '
        'the planner will not invent ASR',
      );
    }

    final shotError = _validateShotList(shots, sourceDurationMs);
    if (shotError != null) return shotError;

    final wordError = _validateWords(words, sourceDurationMs);
    if (wordError != null) return wordError;

    final fps = config.fps;
    final capLeadMs = _effectiveCapMs(
      config.maxAudioLeadMs,
      maxAudioLeadMs,
      fps,
      'maxAudioLeadMs',
    );
    final capLagMs = _effectiveCapMs(
      config.maxAudioLagMs,
      maxAudioLagMs,
      fps,
      'maxAudioLagMs',
    );
    final minPictureMs = _effectiveMinMs(
      config.minPictureHandleMs,
      minPictureHandleMs,
      fps,
      'minPictureHandleMs',
    );
    if (capLeadMs is _CapError) return capLeadMs.outcome;
    if (capLagMs is _CapError) return capLagMs.outcome;
    if (minPictureMs is _CapError) return minPictureMs.outcome;
    final effectiveMaxLeadMs = (capLeadMs as _CapOk).value;
    final effectiveMaxLagMs = (capLagMs as _CapOk).value;
    final effectiveMinPictureMs = (minPictureMs as _CapOk).value;

    final handles = <PlannedSplitEditHandle>[];
    final suppressed = <SuppressedSplitEditHandle>[];

    for (var i = 0; i < shots.length - 1; i++) {
      final outgoing = shots[i];
      final incoming = shots[i + 1];
      final atMs = incoming.startMs;
      final cutId = 'cut_${outgoing.shotId}_${incoming.shotId}';

      final desired = _desiredHandles(
        atMs: atMs,
        config: config,
        words: words ?? const <SplitEditHandleWordTimestamp>[],
        maxLeadMs: effectiveMaxLeadMs,
        maxLagMs: effectiveMaxLagMs,
      );

      if (outgoing.locked || incoming.locked) {
        suppressed.add(
          SuppressedSplitEditHandle(
            cutId: cutId,
            atMs: atMs,
            reason: SplitEditHandleReasons.locked,
            desiredLeadMs: desired.leadMs,
            desiredLagMs: desired.lagMs,
          ),
        );
        handles.add(
          _straightHandle(
            cutId: cutId,
            atMs: atMs,
            outgoing: outgoing,
            incoming: incoming,
          ),
        );
        continue;
      }

      if (outgoing.durationMs < effectiveMinPictureMs ||
          incoming.durationMs < effectiveMinPictureMs) {
        final reason = outgoing.durationMs < effectiveMinPictureMs &&
                incoming.durationMs < effectiveMinPictureMs
            ? SplitEditHandleReasons.cutsTooClose
            : SplitEditHandleReasons.minPictureHandle;
        suppressed.add(
          SuppressedSplitEditHandle(
            cutId: cutId,
            atMs: atMs,
            reason: reason,
            desiredLeadMs: desired.leadMs,
            desiredLagMs: desired.lagMs,
          ),
        );
        handles.add(
          _straightHandle(
            cutId: cutId,
            atMs: atMs,
            outgoing: outgoing,
            incoming: incoming,
          ),
        );
        continue;
      }

      final warnings = <String>[];
      var leadMs = desired.leadMs;
      var lagMs = desired.lagMs;

      if (leadMs > effectiveMaxLeadMs) {
        warnings.add(SplitEditHandleReasons.handleExceedsMaxLead);
        leadMs = effectiveMaxLeadMs;
      }
      if (lagMs > effectiveMaxLagMs) {
        warnings.add(SplitEditHandleReasons.handleExceedsMaxLag);
        lagMs = effectiveMaxLagMs;
      }

      final roomLead = _minNonNegative([
        leadMs,
        incoming.availablePreRollMs,
        outgoing.durationMs,
        atMs,
      ]);
      final roomLag = _minNonNegative([
        lagMs,
        outgoing.availableTailMs,
        incoming.durationMs,
        sourceDurationMs - atMs,
      ]);

      if (roomLead < leadMs || roomLag < lagMs) {
        warnings.add(SplitEditHandleReasons.insufficientDuration);
      }
      if (roomLead < leadMs || roomLag < lagMs) {
        if (!warnings.contains(SplitEditHandleReasons.handleClamped)) {
          warnings.add(SplitEditHandleReasons.handleClamped);
        }
      }
      if (leadMs > effectiveMaxLeadMs || lagMs > effectiveMaxLagMs) {
        warnings.add(SplitEditHandleReasons.handleClamped);
      }

      leadMs = roomLead;
      lagMs = roomLag;
      leadMs = alignTimestampMsToFps(leadMs, fps);
      lagMs = alignTimestampMsToFps(lagMs, fps);
      if (leadMs > roomLead) {
        leadMs = alignTimestampMsAtOrBefore(roomLead, roomLead, fps);
      }
      if (lagMs > roomLag) {
        lagMs = alignTimestampMsAtOrBefore(roomLag, roomLag, fps);
      }

      if (leadMs == 0 && lagMs == 0) {
        suppressed.add(
          SuppressedSplitEditHandle(
            cutId: cutId,
            atMs: atMs,
            reason: desired.leadMs > 0 || desired.lagMs > 0
                ? SplitEditHandleReasons.insufficientDuration
                : SplitEditHandleReasons.minPictureHandle,
            desiredLeadMs: desired.leadMs,
            desiredLagMs: desired.lagMs,
          ),
        );
        handles.add(
          _straightHandle(
            cutId: cutId,
            atMs: atMs,
            outgoing: outgoing,
            incoming: incoming,
          ),
        );
        continue;
      }

      handles.add(
        _buildHandle(
          cutId: cutId,
          atMs: atMs,
          outgoing: outgoing,
          incoming: incoming,
          leadMs: leadMs,
          lagMs: lagMs,
          fromDialogue: desired.fromDialogue,
          warnings: warnings,
        ),
      );
    }

    final audioWindows = _buildAudioWindows(
      shots: shots,
      handles: handles,
    );

    return SplitEditHandleOutcome.ok(
      SplitEditHandlePlan(
        config: config,
        sourceDurationMs: sourceDurationMs,
        fps: fps,
        shots: shots,
        handles: handles,
        audioWindows: audioWindows,
        suppressedHandles: suppressed,
      ),
    );
  }
}

sealed class _CapResult {}

final class _CapOk extends _CapResult {
  _CapOk(this.value);
  final int value;
}

final class _CapError extends _CapResult {
  _CapError(this.outcome);
  final SplitEditHandleOutcome outcome;
}

_CapResult _effectiveCapMs(
  int presetMs,
  int? overrideMs,
  double fps,
  String name,
) {
  if (overrideMs == null) return _CapOk(presetMs);
  if (overrideMs < 0) {
    return _CapError(
      SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidShots,
        '$name must be >= 0',
      ),
    );
  }
  if (overrideMs > maxSafeInt) {
    return _CapError(
      SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidShots,
        '$name must be <= 2^53 - 1',
      ),
    );
  }
  final aligned = alignTimestampMsAtOrBefore(overrideMs, overrideMs, fps);
  final capped = aligned < presetMs ? aligned : presetMs;
  return _CapOk(capped);
}

_CapResult _effectiveMinMs(
  int presetMs,
  int? overrideMs,
  double fps,
  String name,
) {
  if (overrideMs == null) return _CapOk(presetMs);
  if (overrideMs < 0) {
    return _CapError(
      SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidShots,
        '$name must be >= 0',
      ),
    );
  }
  if (overrideMs > maxSafeInt) {
    return _CapError(
      SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidShots,
        '$name must be <= 2^53 - 1',
      ),
    );
  }
  final aligned = alignTimestampMsAtOrAfter(overrideMs, overrideMs, fps);
  final raised = aligned > presetMs ? aligned : presetMs;
  return _CapOk(raised);
}

int _minNonNegative(List<int> values) {
  var min = values.first;
  for (final value in values) {
    if (value < min) min = value;
  }
  return min < 0 ? 0 : min;
}

final class _DesiredHandle {
  const _DesiredHandle({
    required this.leadMs,
    required this.lagMs,
    required this.fromDialogue,
  });

  final int leadMs;
  final int lagMs;
  final bool fromDialogue;
}

_DesiredHandle _desiredHandles({
  required int atMs,
  required SplitEditHandleConfig config,
  required List<SplitEditHandleWordTimestamp> words,
  required int maxLeadMs,
  required int maxLagMs,
}) {
  if (words.isEmpty) {
    return _DesiredHandle(
      leadMs: config.jCutAudioLeadMs,
      lagMs: config.lCutAudioLagMs,
      fromDialogue: false,
    );
  }

  // Word timestamps were supplied: derive handles only from those
  // cues. Do not invent additional ASR, and do not silently fill in
  // preset lead/lag on cuts that have no nearby word.
  var leadMs = 0;
  var lagMs = 0;
  var fromDialogue = false;

  SplitEditHandleWordTimestamp? jWord;
  for (final word in words) {
    if (word.startMs <= atMs && atMs - word.startMs <= maxLeadMs) {
      if (jWord == null || word.startMs > jWord.startMs) {
        jWord = word;
      }
    }
  }
  if (jWord != null) {
    leadMs = atMs - jWord.startMs;
    fromDialogue = true;
  }

  SplitEditHandleWordTimestamp? lWord;
  for (final word in words) {
    if (word.startMs < atMs &&
        word.endMs > atMs &&
        word.endMs - atMs <= maxLagMs) {
      if (lWord == null || word.endMs > lWord.endMs) {
        lWord = word;
      }
    }
  }
  if (lWord != null) {
    lagMs = lWord.endMs - atMs;
    fromDialogue = true;
  }

  return _DesiredHandle(
    leadMs: leadMs,
    lagMs: lagMs,
    fromDialogue: fromDialogue,
  );
}

PlannedSplitEditHandle _straightHandle({
  required String cutId,
  required int atMs,
  required SplitEditShotSpan outgoing,
  required SplitEditShotSpan incoming,
}) {
  return PlannedSplitEditHandle(
    cutId: cutId,
    atMs: atMs,
    kind: SplitEditHandleKind.straight,
    outgoingShotId: outgoing.shotId,
    incomingShotId: incoming.shotId,
    audioLeadMs: 0,
    audioLagMs: 0,
    audioSwitchMs: atMs,
    fromDialogue: false,
    warnings: const <String>[],
    payloads: const <SplitEditJlCutOpPayload>[],
  );
}

PlannedSplitEditHandle _buildHandle({
  required String cutId,
  required int atMs,
  required SplitEditShotSpan outgoing,
  required SplitEditShotSpan incoming,
  required int leadMs,
  required int lagMs,
  required bool fromDialogue,
  required List<String> warnings,
}) {
  final kind = leadMs > 0 && lagMs > 0
      ? SplitEditHandleKind.overlap
      : leadMs > 0
      ? SplitEditHandleKind.jCut
      : SplitEditHandleKind.lCut;

  final payloads = <SplitEditJlCutOpPayload>[];
  if (kind == SplitEditHandleKind.jCut) {
    // Classic J-cut: incoming audio in earlier, outgoing audio out
    // earlier by the same amount so the join stays gapless.
    payloads.add(
      SplitEditJlCutOpPayload(
        videoClipId: outgoing.videoClipId,
        audioClipId: outgoing.audioClipId,
        edge: 'out',
        target: 'audio',
        deltaMs: -leadMs,
      ),
    );
    payloads.add(
      SplitEditJlCutOpPayload(
        videoClipId: incoming.videoClipId,
        audioClipId: incoming.audioClipId,
        edge: 'in',
        target: 'audio',
        deltaMs: -leadMs,
      ),
    );
  } else if (kind == SplitEditHandleKind.lCut) {
    payloads.add(
      SplitEditJlCutOpPayload(
        videoClipId: outgoing.videoClipId,
        audioClipId: outgoing.audioClipId,
        edge: 'out',
        target: 'audio',
        deltaMs: lagMs,
      ),
    );
    payloads.add(
      SplitEditJlCutOpPayload(
        videoClipId: incoming.videoClipId,
        audioClipId: incoming.audioClipId,
        edge: 'in',
        target: 'audio',
        deltaMs: lagMs,
      ),
    );
  } else {
    payloads.add(
      SplitEditJlCutOpPayload(
        videoClipId: outgoing.videoClipId,
        audioClipId: outgoing.audioClipId,
        edge: 'out',
        target: 'audio',
        deltaMs: lagMs,
      ),
    );
    payloads.add(
      SplitEditJlCutOpPayload(
        videoClipId: incoming.videoClipId,
        audioClipId: incoming.audioClipId,
        edge: 'in',
        target: 'audio',
        deltaMs: -leadMs,
      ),
    );
  }

  return PlannedSplitEditHandle(
    cutId: cutId,
    atMs: atMs,
    kind: kind,
    outgoingShotId: outgoing.shotId,
    incomingShotId: incoming.shotId,
    audioLeadMs: leadMs,
    audioLagMs: lagMs,
    audioSwitchMs: kind == SplitEditHandleKind.overlap
        ? null
        : kind == SplitEditHandleKind.jCut
        ? atMs - leadMs
        : atMs + lagMs,
    fromDialogue: fromDialogue,
    warnings: warnings,
    payloads: payloads,
  );
}

List<SplitEditAudioWindow> _buildAudioWindows({
  required List<SplitEditShotSpan> shots,
  required List<PlannedSplitEditHandle> handles,
}) {
  final windows = <SplitEditAudioWindow>[];
  for (var i = 0; i < shots.length; i++) {
    final shot = shots[i];
    var audioStart = shot.startMs;
    var audioEnd = shot.endMs;
    var sourceIn = shot.sourceInMs;
    var sourceOut = shot.sourceOutMs;
    if (i > 0) {
      final incomingHandle = handles[i - 1];
      if (incomingHandle.kind == SplitEditHandleKind.lCut) {
        // Classic L-cut: incoming audio starts later, at T + lag.
        audioStart += incomingHandle.audioLagMs;
        sourceIn += incomingHandle.audioLagMs;
      } else {
        audioStart -= incomingHandle.audioLeadMs;
        sourceIn -= incomingHandle.audioLeadMs;
      }
    }
    if (i < handles.length) {
      final outgoingHandle = handles[i];
      if (outgoingHandle.kind == SplitEditHandleKind.jCut) {
        audioEnd -= outgoingHandle.audioLeadMs;
        sourceOut -= outgoingHandle.audioLeadMs;
      } else {
        audioEnd += outgoingHandle.audioLagMs;
        sourceOut += outgoingHandle.audioLagMs;
      }
    }
    if (audioEnd <= audioStart || sourceOut <= sourceIn) {
      throw StateError(
        'shot ${shot.shotId} produced a non-positive audio window',
      );
    }
    windows.add(
      SplitEditAudioWindow(
        shotId: shot.shotId,
        timelineStartMs: audioStart,
        timelineEndMs: audioEnd,
        sourceInMs: sourceIn,
        sourceOutMs: sourceOut,
      ),
    );
  }
  return windows;
}

SplitEditHandleOutcome? _validateShotList(
  List<SplitEditShotSpan> shots,
  int sourceDurationMs,
) {
  if (shots.isEmpty) {
    return SplitEditHandleOutcome.error(
      SplitEditHandleCodes.invalidShots,
      'shots must not be empty',
    );
  }
  if (shots.first.startMs != 0) {
    return SplitEditHandleOutcome.error(
      SplitEditHandleCodes.invalidShots,
      'shots must start at 0',
    );
  }
  if (shots.last.endMs != sourceDurationMs) {
    return SplitEditHandleOutcome.error(
      SplitEditHandleCodes.invalidShots,
      'shots must end at sourceDurationMs ($sourceDurationMs)',
    );
  }
  final ids = <String>{};
  for (var i = 0; i < shots.length; i++) {
    final shot = shots[i];
    if (!ids.add(shot.shotId)) {
      return SplitEditHandleOutcome.error(
        SplitEditHandleCodes.duplicateShotId,
        'duplicate shotId "${shot.shotId}"',
      );
    }
    if (i > 0 && shot.startMs != shots[i - 1].endMs) {
      return SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidShots,
        'shots must be contiguous and non-overlapping',
      );
    }
  }
  return null;
}

SplitEditHandleOutcome? _validateWords(
  List<SplitEditHandleWordTimestamp>? words,
  int sourceDurationMs,
) {
  if (words == null || words.isEmpty) return null;
  final indexes = <int>{};
  var previousStart = -1;
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    if (!indexes.add(word.wordIndex)) {
      return SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidWordIndex,
        'duplicate wordIndex ${word.wordIndex}',
      );
    }
    if (word.endMs > sourceDurationMs) {
      return SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidWordTimestamps,
        'word ${word.wordIndex} ends after sourceDurationMs',
      );
    }
    if (word.startMs < previousStart) {
      return SplitEditHandleOutcome.error(
        SplitEditHandleCodes.invalidWordTimestamps,
        'word timestamps must be monotonic in startMs',
      );
    }
    previousStart = word.startMs;
  }
  return null;
}
