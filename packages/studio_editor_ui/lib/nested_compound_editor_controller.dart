part of 'professional_nle_adapter.dart';

/// One confirmed step along the nested compound editing path.
final class NestedEditorStep {
  const NestedEditorStep({
    required this.nestClipId,
    required this.parentSequenceId,
    required this.childSequenceId,
    required this.pinnedVersion,
  });

  final String nestClipId;
  final String parentSequenceId;
  final String childSequenceId;
  final String pinnedVersion;

  NestedEditorStep copyWith({String? pinnedVersion}) => NestedEditorStep(
    nestClipId: nestClipId,
    parentSequenceId: parentSequenceId,
    childSequenceId: childSequenceId,
    pinnedVersion: pinnedVersion ?? this.pinnedVersion,
  );
}

/// Memory-only history context stored on a session undo/redo snapshot.
final class NestedEditorEditContext {
  const NestedEditorEditContext({
    required this.pathClipIds,
    required this.targetClipId,
    required this.operationKind,
  });

  /// Empty for root compound clip toggles; non-empty for inner edits.
  final List<String> pathClipIds;
  final String targetClipId;
  final String operationKind;
}

/// Visible window intersection computed along the active nested path.
final class NestedEditorVisibleWindow {
  const NestedEditorVisibleWindow({
    required this.rootStart,
    required this.rootEnd,
    required this.localStart,
    required this.localEnd,
  });

  final doc.Q rootStart;
  final doc.Q rootEnd;
  final doc.Q localStart;
  final doc.Q localEnd;

  int get rootStartUs => _qToNearestUs(rootStart);
  int get rootEndExclusiveUs => _qToNearestUs(rootEnd);
  int get localStartUs => _qToNearestUs(localStart);
  int get localEndExclusiveUs => _qToNearestUs(localEnd);

  int get localMaxSliderUs {
    final endUs = localEndExclusiveUs;
    final startUs = localStartUs;
    return endUs > startUs ? endUs - 1 : startUs;
  }

  int get rootMaxUs {
    final endUs = rootEndExclusiveUs;
    final startUs = rootStartUs;
    return endUs > startUs ? endUs - 1 : startUs;
  }
}

/// Immutable row descriptor for one clip inside the active nested sequence.
final class NestedEditorClipRow {
  const NestedEditorClipRow({
    required this.id,
    required this.trackId,
    required this.trackName,
    required this.trackKind,
    required this.trackOrder,
    required this.name,
    required this.enabled,
    required this.isCompound,
    required this.isAdjustmentLayer,
    required this.outsideParentWindow,
    required this.start,
    required this.duration,
  });

  final String id;
  final String trackId;
  final String trackName;
  final String trackKind;
  final int trackOrder;
  final String name;
  final bool enabled;
  final bool isCompound;
  final bool isAdjustmentLayer;
  final bool outsideParentWindow;
  final doc.Q start;
  final doc.Q duration;
}

/// Session-only navigation state for PEC ②-c2-a nested compound editing.
final class NestedCompoundEditorState {
  String? projectKey;
  final List<NestedEditorStep> path = <NestedEditorStep>[];
  String? selectedClipId;
  NestedCompoundEditorTextKey? errorKey;
  String? errorCode;
  NestedCompoundEditorTextKey? noticeKey;

  /// Optional callback registered by the active view to cancel an in-flight
  /// inline rename draft on Escape.
  bool Function()? cancelActiveRename;

  /// PEC ②-c2-b1: error code displayed in the inner timeline error area.
  String? innerTimelineErrorCode;

  /// PEC ②-c2-b1: callback registered by NestedInnerTimeline to cancel active
  /// drag preview or uncommitted precise input.
  bool Function()? cancelActiveInnerTimelineEdit;

  /// Temporary fields used during dryRun preview checks.
  NestedCompoundEditorTextKey? previewError;
  bool previewing = false;

  bool get isActive => path.isNotEmpty;

  void clear() {
    projectKey = null;
    path.clear();
    selectedClipId = null;
    errorKey = null;
    errorCode = null;
    noticeKey = null;
    innerTimelineErrorCode = null;
    previewError = null;
    previewing = false;
  }
}

/// Request payload for [NestedCompoundEditor.editNestedEditorStructure].
final class NestedInnerEditRequest {
  const NestedInnerEditRequest({
    required this.clipId,
    required this.kind,
    required this.time,
  });

  final String clipId;
  final doc.NestedStructuralEditKind kind;
  final doc.Q time;
}

/// Result payload for [NestedCompoundEditor.editNestedEditorStructure].
final class NestedInnerEditResult {
  const NestedInnerEditResult({
    required this.ok,
    this.start,
    this.end,
    this.errorCode,
  });

  final bool ok;
  final doc.Q? start;
  final doc.Q? end;
  final String? errorCode;
}

final class _InnerClipWriteTarget {
  const _InnerClipWriteTarget({
    required this.beforeDoc,
    required this.raw,
    required this.refreshedPath,
    required this.editedSeq,
    required this.track,
    required this.clip,
  });

  final doc.ProjectDocument beforeDoc;
  final Map<String, dynamic> raw;
  final List<NestedEditorStep> refreshedPath;
  final Map<String, dynamic> editedSeq;
  final Map<String, dynamic> track;
  final Map<String, dynamic> clip;
}

final Expando<NestedCompoundEditorState> _nestedEditorStates =
    Expando<NestedCompoundEditorState>('nestedCompoundEditorState');

int _qToNearestUs(doc.Q q) {
  final num = q.n * BigInt.from(1000000);
  final den = q.d;
  final neg = num.isNegative;
  final absNum = num.abs();
  final quot = absNum ~/ den;
  final rem = absNum.remainder(den);
  final rounded = (rem * BigInt.two >= den) ? quot + BigInt.one : quot;
  final signed = neg ? -rounded : rounded;
  return signed.toInt();
}

doc.Q? _parseDecimalSecondsToQ(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final match = RegExp(r'^([0-9]+)(?:\.([0-9]{1,6}))?$').firstMatch(trimmed);
  if (match == null) return null;
  final whole = BigInt.parse(match.group(1)!);
  final fracStr = match.group(2);
  if (fracStr == null || fracStr.isEmpty) {
    return doc.Q(whole, BigInt.one);
  }
  final scale = BigInt.from(10).pow(fracStr.length);
  final frac = BigInt.parse(fracStr);
  return doc.Q(whole * scale + frac, scale);
}

doc.Q? parseNestedDecimalSeconds(String raw) => _parseDecimalSecondsToQ(raw);

String formatNestedSeconds(doc.Q q) {
  final us = _qToNearestUs(q);
  final neg = us < 0;
  final absUs = us.abs();
  final sec = absUs ~/ 1000000;
  final ms = (absUs % 1000000) ~/ 1000;
  final msStr = ms.toString().padLeft(3, '0');
  return '${neg ? '-' : ''}$sec.${msStr}s';
}

extension NestedCompoundEditor on ProfessionalWorkbenchController {
  NestedCompoundEditorState get nestedEditorState {
    var st = _nestedEditorStates[session];
    if (st == null) {
      st = NestedCompoundEditorState();
      _nestedEditorStates[session] = st;
    }
    return st;
  }

  bool get isNestedEditorActive => nestedEditorState.isActive;

  String _currentProjectKey(Map<String, dynamic> raw) {
    final ns = raw['namespace'];
    final pid = raw['projectId'];
    final rootId = raw['rootSequenceId'];
    final draft = session.boundDraftId ?? '';
    return '$ns|$pid|$rootId|$draft';
  }

  Map<String, dynamic>? _storedOrLiveNleRaw() {
    final stored = data['nleDocument'];
    if (stored is Map) {
      return Map<String, dynamic>.from(stored);
    }
    try {
      return nleDocument.toJson();
    } catch (_) {
      return null;
    }
  }

  bool isRootCompoundClip(String clipId) {
    final raw = _storedOrLiveNleRaw();
    if (raw == null) return false;
    final rootId = raw['rootSequenceId'];
    final seqs = raw['sequences'];
    if (seqs is! List) return false;
    for (final s in seqs) {
      if (s is! Map || s['id'] != rootId) continue;
      for (final t in (s['tracks'] as List? ?? const [])) {
        if (t is! Map) continue;
        for (final item in (t['items'] as List? ?? const [])) {
          if (item is Map &&
              item['id'] == clipId &&
              item['source'] is Map &&
              item['source']['kind'] == 'sequence') {
            return true;
          }
        }
      }
    }
    return false;
  }

  Map<String, dynamic>? _findSequenceInRaw(
    Map<String, dynamic> raw,
    String seqId,
  ) {
    final matches = <Map<String, dynamic>>[];
    for (final s in (raw['sequences'] as List? ?? const [])) {
      if (s is Map && s['id'] == seqId) {
        matches.add(Map<String, dynamic>.from(s));
      }
    }
    if (matches.length != 1) return null;
    return matches.single;
  }

  ({Map<String, dynamic> track, Map<String, dynamic> clip})?
  _findClipInSequence(Map<String, dynamic> seq, String clipId) {
    for (final t in (seq['tracks'] as List? ?? const [])) {
      if (t is! Map) continue;
      for (final item in (t['items'] as List? ?? const [])) {
        if (item is Map && item['id'] == clipId) {
          return (
            track: Map<String, dynamic>.from(t),
            clip: Map<String, dynamic>.from(item),
          );
        }
      }
    }
    return null;
  }

  int _countClipIdOccurrences(Map<String, dynamic> raw, String clipId) {
    var count = 0;
    for (final s in (raw['sequences'] as List? ?? const [])) {
      if (s is! Map) continue;
      for (final t in (s['tracks'] as List? ?? const [])) {
        if (t is! Map) continue;
        for (final item in (t['items'] as List? ?? const [])) {
          if (item is Map && item['id'] == clipId) count++;
        }
      }
    }
    return count;
  }

  bool _isSpeedUnsupportedForCompound(
    Map<String, dynamic> raw,
    Map<String, dynamic> clip,
  ) {
    final tm = clip['timeMap'];
    if (tm is Map) {
      if (tm['kind'] != 'linear') return true;
      final rateRaw = tm['rate'];
      if (rateRaw is Map) {
        final rate = doc.Q.fromJson(Map<String, dynamic>.from(rateRaw));
        if (rate != doc.Q.of(1)) return true;
      }
    }
    try {
      if (doc.speedCurveMapForClip(raw, clip) != null) return true;
    } catch (_) {
      return true;
    }
    final profClips = data['clips'];
    if (profClips is Map) {
      final clipProf = profClips[clip['id']];
      if (clipProf is Map) {
        final rev = clipProf['pecReverse'];
        final frz = clipProf['pecFreeze'];
        if (rev != null && rev != false) return true;
        if (frz != null && frz != false) return true;
      }
    }
    return false;
  }

  ({doc.Q parentStart, doc.Q sourceStart, doc.Q visibleLength})?
  _stepTimeMetrics(
    Map<String, dynamic> clip,
    Map<String, dynamic> childSeq,
  ) {
    try {
      final pStart = doc.Q.fromJson(
        Map<String, dynamic>.from(clip['timelineRange']['start'] as Map),
      );
      final pDur = doc.Q.fromJson(
        Map<String, dynamic>.from(clip['timelineRange']['duration'] as Map),
      );
      final sStart = doc.Q.fromJson(
        Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
      );
      final sDur = doc.Q.fromJson(
        Map<String, dynamic>.from(clip['sourceRange']['duration'] as Map),
      );
      final childDur = doc.Q.fromJson(
        Map<String, dynamic>.from(childSeq['duration'] as Map),
      );
      if (sStart < doc.Q.of(0)) return null;
      final remChild = childDur - sStart;
      var len = pDur < sDur ? pDur : sDur;
      if (remChild < len) len = remChild;
      if (len <= doc.Q.of(0)) return null;
      return (parentStart: pStart, sourceStart: sStart, visibleLength: len);
    } catch (_) {
      return null;
    }
  }

  NestedEditorVisibleWindow? _computeVisibleWindowForPath(
    Map<String, dynamic> raw,
    List<NestedEditorStep> path,
  ) {
    if (path.isEmpty) return null;
    doc.Q? winStart;
    doc.Q? winEnd;
    for (final step in path) {
      final parentSeq = _findSequenceInRaw(raw, step.parentSequenceId);
      final childSeq = _findSequenceInRaw(raw, step.childSequenceId);
      if (parentSeq == null || childSeq == null) return null;
      final found = _findClipInSequence(parentSeq, step.nestClipId);
      if (found == null) return null;
      final m = _stepTimeMetrics(found.clip, childSeq);
      if (m == null) return null;
      final stepPStart = m.parentStart;
      final stepPEnd = m.parentStart + m.visibleLength;
      if (winStart == null || winEnd == null) {
        winStart = stepPStart;
        winEnd = stepPEnd;
      } else {
        if (stepPStart > winStart) winStart = stepPStart;
        if (stepPEnd < winEnd) winEnd = stepPEnd;
      }
      if (winEnd <= winStart) return null;
      // Map window forward into child coordinates for next iteration.
      winStart = m.sourceStart + (winStart - m.parentStart);
      winEnd = m.sourceStart + (winEnd - m.parentStart);
    }
    final localStart = winStart!;
    final localEnd = winEnd!;
    // Map local window back to root coordinates.
    var rootStart = localStart;
    var rootEnd = localEnd;
    for (var i = path.length - 1; i >= 0; i--) {
      final step = path[i];
      final parentSeq = _findSequenceInRaw(raw, step.parentSequenceId)!;
      final childSeq = _findSequenceInRaw(raw, step.childSequenceId)!;
      final found = _findClipInSequence(parentSeq, step.nestClipId)!;
      final m = _stepTimeMetrics(found.clip, childSeq)!;
      rootStart = m.parentStart + (rootStart - m.sourceStart);
      rootEnd = m.parentStart + (rootEnd - m.sourceStart);
    }
    if (rootEnd <= rootStart || localEnd <= localStart) return null;
    return NestedEditorVisibleWindow(
      rootStart: rootStart,
      rootEnd: rootEnd,
      localStart: localStart,
      localEnd: localEnd,
    );
  }

  NestedEditorVisibleWindow? get nestedEditorVisibleWindow {
    final st = nestedEditorState;
    if (!st.isActive) return null;
    return _computeVisibleWindowForPath(nleDocument.toJson(), st.path);
  }

  doc.Q? nestedEditorLocalTimeForRoot(doc.Q rootTime) {
    final st = nestedEditorState;
    if (!st.isActive) return null;
    final raw = nleDocument.toJson();
    var t = rootTime;
    for (final step in st.path) {
      final parentSeq = _findSequenceInRaw(raw, step.parentSequenceId);
      final childSeq = _findSequenceInRaw(raw, step.childSequenceId);
      if (parentSeq == null || childSeq == null) return null;
      final found = _findClipInSequence(parentSeq, step.nestClipId);
      if (found == null) return null;
      final m = _stepTimeMetrics(found.clip, childSeq);
      if (m == null) return null;
      t = m.sourceStart + (t - m.parentStart);
    }
    return t;
  }

  doc.Q? nestedEditorRootTimeForLocal(doc.Q localTime) {
    final st = nestedEditorState;
    if (!st.isActive) return null;
    final raw = nleDocument.toJson();
    var t = localTime;
    for (var i = st.path.length - 1; i >= 0; i--) {
      final step = st.path[i];
      final parentSeq = _findSequenceInRaw(raw, step.parentSequenceId);
      final childSeq = _findSequenceInRaw(raw, step.childSequenceId);
      if (parentSeq == null || childSeq == null) return null;
      final found = _findClipInSequence(parentSeq, step.nestClipId);
      if (found == null) return null;
      final m = _stepTimeMetrics(found.clip, childSeq);
      if (m == null) return null;
      t = m.parentStart + (t - m.sourceStart);
    }
    return t;
  }

  bool get isNestedEditorPlayheadInRange {
    final win = nestedEditorVisibleWindow;
    if (win == null) return false;
    final rootQ = doc.Q.of(session.playheadUs, 1000000);
    return rootQ >= win.rootStart && rootQ < win.rootEnd;
  }

  void _setNestedError(
    NestedCompoundEditorTextKey key, {
    String? code,
  }) {
    final st = nestedEditorState;
    if (st.previewing) {
      st.previewError = key;
      return;
    }
    st.errorKey = key;
    st.errorCode = code;
    st.innerTimelineErrorCode = null;
    status(NestedCompoundEditorI18n.message(key, StudioUiLocale.zhHans));
  }

  void setInnerTimelineError(String code) {
    final st = nestedEditorState;
    st.innerTimelineErrorCode = code;
    st.errorKey = null;
    st.errorCode = null;
    st.noticeKey = null;
    session.bumpClosedItems();
  }

  void clearNestedEditorFeedback() {
    final st = nestedEditorState;
    st.errorKey = null;
    st.errorCode = null;
    st.noticeKey = null;
    st.innerTimelineErrorCode = null;
  }

  bool enterNestedEditor(String clipId) {
    if (nestedEntryStack.isNotEmpty || session.closedItems.nested != null) {
      _setNestedError(NestedCompoundEditorTextKey.errLegacyActive);
      return false;
    }
    final raw = nleDocument.toJson();
    final st = nestedEditorState;
    final pKey = _currentProjectKey(raw);
    if (st.isActive && st.projectKey != pKey) {
      st.clear();
    }
    final currentSeqId = st.isActive
        ? st.path.last.childSequenceId
        : raw['rootSequenceId'] as String;
    final currentSeq = _findSequenceInRaw(raw, currentSeqId);
    if (currentSeq == null) {
      _setNestedError(NestedCompoundEditorTextKey.errNotFound);
      return false;
    }
    final found = _findClipInSequence(currentSeq, clipId);
    if (found == null) {
      _setNestedError(NestedCompoundEditorTextKey.errNotFound);
      return false;
    }
    final source = found.clip['source'];
    if (source is! Map || source['kind'] != 'sequence') {
      _setNestedError(NestedCompoundEditorTextKey.errNotFound);
      return false;
    }
    final childSeqId = source['id'] as String?;
    final pinnedVer = source['version']?.toString();
    if (childSeqId == null || pinnedVer == null) {
      _setNestedError(NestedCompoundEditorTextKey.errNotFound);
      return false;
    }
    // Check cycle along path and document DAG.
    final rootId = raw['rootSequenceId'] as String;
    if (childSeqId == rootId ||
        childSeqId == currentSeqId ||
        st.path.any((s) => s.childSequenceId == childSeqId) ||
        _nestGraphHasCycle()) {
      _setNestedError(
        NestedCompoundEditorTextKey.errCycle,
        code: doc.nestCycle,
      );
      return false;
    }
    // Depth check: root = 1, each step adds 1, max 8 (at most 7 steps).
    if (st.path.length + 2 > doc.NestResolver.maxDepth) {
      _setNestedError(
        NestedCompoundEditorTextKey.errDepth,
        code: doc.nestDepth,
      );
      return false;
    }
    final childSeq = _findSequenceInRaw(raw, childSeqId);
    if (childSeq == null) {
      _setNestedError(NestedCompoundEditorTextKey.errNotFound);
      return false;
    }
    final liveVer = childSeq['version']?.toString();
    if (liveVer != pinnedVer || source['sourceDocumentJson'] != null) {
      _setNestedError(NestedCompoundEditorTextKey.errHistoricalVersion);
      return false;
    }
    if (_isSpeedUnsupportedForCompound(raw, found.clip)) {
      _setNestedError(NestedCompoundEditorTextKey.errSpeedUnsupported);
      return false;
    }
    final nextStep = NestedEditorStep(
      nestClipId: clipId,
      parentSequenceId: currentSeqId,
      childSequenceId: childSeqId,
      pinnedVersion: pinnedVer,
    );
    final candidatePath = [...st.path, nextStep];
    final win = _computeVisibleWindowForPath(raw, candidatePath);
    if (win == null) {
      _setNestedError(NestedCompoundEditorTextKey.errInvalidRange);
      return false;
    }

    // All checks passed: commit navigation state.
    if (!st.isActive) {
      session.selectClip(clipId);
    }
    st.projectKey = pKey;
    st.path
      ..clear()
      ..addAll(candidatePath);
    st.selectedClipId = null;
    st.errorKey = null;
    st.errorCode = null;
    st.noticeKey = null;

    // Pause playback on entry.
    if (session.isPlaying) {
      session.scrubTo(session.playheadUs);
    }
    final rootQ = doc.Q.of(session.playheadUs, 1000000);
    if (rootQ < win.rootStart || rootQ >= win.rootEnd) {
      session.scrubTo(win.rootStartUs);
      st.noticeKey = NestedCompoundEditorTextKey.positionedToStart;
    } else {
      session.bumpClosedItems();
    }
    return true;
  }

  void returnNestedEditorTo(int depthIndex) {
    final st = nestedEditorState;
    if (!st.isActive) return;
    final clamped = depthIndex.clamp(0, st.path.length);
    if (clamped == st.path.length) return;
    st.cancelActiveInnerTimelineEdit?.call();
    st.innerTimelineErrorCode = null;
    final exitingRootClip = st.path.first.nestClipId;
    final exitingChildClip =
        clamped < st.path.length ? st.path[clamped].nestClipId : null;
    st.errorKey = null;
    st.errorCode = null;
    st.noticeKey = null;
    if (clamped == 0) {
      st.clear();
      if (session.clips.any((c) => c.id == exitingRootClip)) {
        session.selectClip(exitingRootClip);
      } else {
        session.bumpClosedItems();
      }
      return;
    }
    st.path.removeRange(clamped, st.path.length);
    st.selectedClipId = exitingChildClip;
    final win = nestedEditorVisibleWindow;
    if (win != null) {
      final rootQ = doc.Q.of(session.playheadUs, 1000000);
      if (rootQ < win.rootStart || rootQ >= win.rootEnd) {
        session.scrubTo(win.rootStartUs);
        return;
      }
    }
    session.bumpClosedItems();
  }

  void selectNestedEditorClip(String? clipId) {
    final st = nestedEditorState;
    if (!st.isActive) return;
    if (st.selectedClipId == clipId) return;
    st.selectedClipId = clipId;
    st.errorKey = null;
    st.errorCode = null;
    st.innerTimelineErrorCode = null;
    session.bumpClosedItems();
  }

  bool seekNestedEditor(doc.Q localTime) {
    final st = nestedEditorState;
    final win = nestedEditorVisibleWindow;
    if (!st.isActive || win == null) return false;
    if (localTime < win.localStart || localTime >= win.localEnd) {
      _setNestedError(NestedCompoundEditorTextKey.errInvalidTime);
      return false;
    }
    final rootQ = nestedEditorRootTimeForLocal(localTime);
    if (rootQ == null) {
      _setNestedError(NestedCompoundEditorTextKey.errInvalidTime);
      return false;
    }
    var us = _qToNearestUs(rootQ);
    if (us < win.rootStartUs) us = win.rootStartUs;
    if (us >= win.rootEndExclusiveUs) us = win.rootMaxUs;
    st.errorKey = null;
    st.errorCode = null;
    st.noticeKey = null;
    st.innerTimelineErrorCode = null;
    session.scrubTo(us);
    return true;
  }

  bool seekNestedEditorFromInput(String rawSeconds) {
    final q = _parseDecimalSecondsToQ(rawSeconds);
    if (q == null) {
      _setNestedError(NestedCompoundEditorTextKey.errInvalidTime);
      return false;
    }
    return seekNestedEditor(q);
  }

  bool stepNestedEditorFrame(int direction) {
    final st = nestedEditorState;
    final win = nestedEditorVisibleWindow;
    if (!st.isActive || win == null) return false;
    final fr = sequenceFrameRateQ;
    final curRootQ = doc.Q.of(session.playheadUs, 1000000);
    final frameIdx = fr.frameIndex(curRootQ, doc.Rounding.tiesToEven);
    final nextRootQ = fr.frameTime(frameIdx + BigInt.from(direction));
    var us = _qToNearestUs(nextRootQ);
    if (us < win.rootStartUs) us = win.rootStartUs;
    if (us >= win.rootEndExclusiveUs) us = win.rootMaxUs;
    st.errorKey = null;
    st.errorCode = null;
    st.noticeKey = null;
    session.scrubTo(us);
    return true;
  }

  void jumpNestedEditorToStart() {
    final win = nestedEditorVisibleWindow;
    if (win == null) return;
    final st = nestedEditorState;
    st.errorKey = null;
    st.errorCode = null;
    st.noticeKey = null;
    session.scrubTo(win.rootStartUs);
  }

  bool handleNestedEditorEscape() {
    final st = nestedEditorState;
    if (!st.isActive) return false;
    if (st.cancelActiveInnerTimelineEdit?.call() == true) {
      return true;
    }
    if (st.cancelActiveRename?.call() == true) {
      return true;
    }
    returnNestedEditorTo(st.path.length - 1);
    return true;
  }

  void handleNestedEditorGoEdge({required bool toEnd}) {
    final win = nestedEditorVisibleWindow;
    if (win == null) return;
    final st = nestedEditorState;
    st.errorKey = null;
    st.errorCode = null;
    st.noticeKey = null;
    if (!toEnd) {
      session.scrubTo(win.rootStartUs);
      return;
    }
    final fr = sequenceFrameRateQ;
    final lastFrame = fr.frameIndex(win.rootEnd, doc.Rounding.floor);
    var targetQ = fr.frameTime(lastFrame);
    if (targetQ >= win.rootEnd && lastFrame > BigInt.zero) {
      targetQ = fr.frameTime(lastFrame - BigInt.one);
    }
    var us = _qToNearestUs(targetQ);
    if (us < win.rootStartUs) us = win.rootStartUs;
    if (us >= win.rootEndExclusiveUs) us = win.rootMaxUs;
    session.scrubTo(us);
  }

  void reportNestedEditorUnsupportedShortcut() {
    final st = nestedEditorState;
    if (!st.isActive) return;
    st.noticeKey = NestedCompoundEditorTextKey.shortcutReturnMainNotice;
    status(
      NestedCompoundEditorI18n.message(
        NestedCompoundEditorTextKey.shortcutReturnMainNotice,
        StudioUiLocale.zhHans,
      ),
    );
  }

  bool _isFieldLocked(Map<String, dynamic> clip, String field) {
    final locked = clip['lockedFields'];
    if (locked is! List) return false;
    for (final entry in locked) {
      if (entry is! String) continue;
      if (entry == '*' || entry == field || entry.startsWith('$field.')) {
        return true;
      }
    }
    return false;
  }

  bool _durationsAndRangesUnchanged(
    Map<String, dynamic> before,
    Map<String, dynamic> after,
  ) {
    final beforeSeqs = <String, Map<String, dynamic>>{
      for (final s in (before['sequences'] as List? ?? const []))
        if (s is Map && s['id'] is String)
          s['id'] as String: Map<String, dynamic>.from(s),
    };
    final afterSeqs = <String, Map<String, dynamic>>{
      for (final s in (after['sequences'] as List? ?? const []))
        if (s is Map && s['id'] is String)
          s['id'] as String: Map<String, dynamic>.from(s),
    };
    if (beforeSeqs.length != afterSeqs.length) return false;
    for (final entry in beforeSeqs.entries) {
      final a = afterSeqs[entry.key];
      if (a == null) return false;
      if (jsonEncode(entry.value['duration']) != jsonEncode(a['duration'])) {
        return false;
      }
      final bRanges = <String, String>{};
      for (final t in (entry.value['tracks'] as List? ?? const [])) {
        for (final i in ((t as Map)['items'] as List? ?? const [])) {
          if (i is Map && i['source'] != null && i['id'] is String) {
            bRanges[i['id'] as String] = jsonEncode(i['timelineRange']);
          }
        }
      }
      final aRanges = <String, String>{};
      for (final t in (a['tracks'] as List? ?? const [])) {
        for (final i in ((t as Map)['items'] as List? ?? const [])) {
          if (i is Map && i['source'] != null && i['id'] is String) {
            aRanges[i['id'] as String] = jsonEncode(i['timelineRange']);
          }
        }
      }
      if (bRanges.length != aRanges.length) return false;
      for (final r in bRanges.entries) {
        if (aRanges[r.key] != r.value) return false;
      }
    }
    return true;
  }

  _InnerClipWriteTarget? _prepareInnerClipWrite(
    List<NestedEditorStep> writePath,
    String clipId, {
    bool preview = false,
  }) {
    final st = nestedEditorState;
    if (preview) {
      st.previewing = true;
      st.previewError = null;
    }
    try {
      if (writePath.isEmpty) {
        _setNestedError(NestedCompoundEditorTextKey.errStalePath);
        return null;
      }
      if (session.hasActivePanelSession || session.hasActiveEditTransaction) {
        _setNestedError(NestedCompoundEditorTextKey.errActivePanelOrTx);
        return null;
      }
      final beforeDoc = nleDocument;
      try {
        doc.requireLocalEditingWritable(beforeDoc);
      } on StudioException catch (e) {
        _setNestedError(NestedCompoundEditorTextKey.errReadOnly, code: e.code);
        return null;
      }

      final raw = beforeDoc.toJson();
      if (_countClipIdOccurrences(raw, clipId) != 1) {
        _setNestedError(NestedCompoundEditorTextKey.errDuplicateId);
        return null;
      }
      final refreshedPath = <NestedEditorStep>[];
      for (final step in writePath) {
        if (_countClipIdOccurrences(raw, step.nestClipId) != 1) {
          _setNestedError(NestedCompoundEditorTextKey.errDuplicateId);
          return null;
        }
        final pSeq = _findSequenceInRaw(raw, step.parentSequenceId);
        final cSeq = _findSequenceInRaw(raw, step.childSequenceId);
        if (pSeq == null || cSeq == null) {
          _setNestedError(NestedCompoundEditorTextKey.errStalePath);
          return null;
        }
        final loc = _findClipInSequence(pSeq, step.nestClipId);
        if (loc == null) {
          _setNestedError(NestedCompoundEditorTextKey.errStalePath);
          return null;
        }
        if (loc.track['locked'] == true) {
          _setNestedError(NestedCompoundEditorTextKey.errLocked);
          return null;
        }
        final src = loc.clip['source'];
        if (src is! Map ||
            src['kind'] != 'sequence' ||
            src['id'] != step.childSequenceId) {
          _setNestedError(NestedCompoundEditorTextKey.errStalePath);
          return null;
        }
        final curPin = src['version']?.toString();
        final liveVer = cSeq['version']?.toString();
        if (curPin != step.pinnedVersion || curPin != liveVer) {
          _setNestedError(
            NestedCompoundEditorTextKey.errStalePath,
            code: 'PINNED_VERSION_STALE',
          );
          return null;
        }
        refreshedPath.add(step);
      }

      final targetSeqId = refreshedPath.last.childSequenceId;
      final targetSeqRaw = _findSequenceInRaw(raw, targetSeqId);
      if (targetSeqRaw == null) {
        _setNestedError(NestedCompoundEditorTextKey.errStalePath);
        return null;
      }
      final editedSeq = _deepCopyJsonMap(targetSeqRaw);
      Map<String, dynamic>? targetTrack;
      Map<String, dynamic>? targetClip;
      for (final t in (editedSeq['tracks'] as List? ?? const [])) {
        if (t is! Map) continue;
        for (final item in (t['items'] as List? ?? const [])) {
          if (item is Map && item['id'] == clipId) {
            if (t['locked'] == true) {
              _setNestedError(NestedCompoundEditorTextKey.errLocked);
              return null;
            }
            targetTrack = t as Map<String, dynamic>;
            targetClip = item as Map<String, dynamic>;
            break;
          }
        }
      }
      if (targetTrack == null || targetClip == null) {
        _setNestedError(NestedCompoundEditorTextKey.errNotFound);
        return null;
      }
      return _InnerClipWriteTarget(
        beforeDoc: beforeDoc,
        raw: raw,
        refreshedPath: refreshedPath,
        editedSeq: editedSeq,
        track: targetTrack,
        clip: targetClip,
      );
    } finally {
      if (preview) {
        st.previewing = false;
      }
    }
  }

  bool _writeInnerClipField({
    required List<NestedEditorStep> writePath,
    required String clipId,
    required String field,
    required Object value,
    required String operationKind,
  }) {
    final target = _prepareInnerClipWrite(writePath, clipId);
    if (target == null) return false;
    final beforeDoc = target.beforeDoc;
    final raw = target.raw;
    final refreshedPath = target.refreshedPath;
    final editedSeq = target.editedSeq;
    final targetClip = target.clip;
    if (_isFieldLocked(targetClip, field)) {
      _setNestedError(NestedCompoundEditorTextKey.errLocked);
      return false;
    }
    final currentVal = field == 'enabled'
        ? (targetClip['enabled'] != false)
        : targetClip[field];
    if (currentVal == value) {
      clearNestedEditorFeedback();
      return true;
    }

    final allocator = _makeVersionAllocator(beforeDoc);
    targetClip[field] = value;
    targetClip['version'] = allocator(clipId);

    late final doc.ProjectDocument afterDoc;
    try {
      afterDoc = doc.applyEdit(
        beforeDoc,
        doc.CommitNestedWriteback(
          entryPath: [
            for (final step in refreshedPath)
              doc.NestPathStep(
                nestClipId: step.nestClipId,
                pinnedVersion: step.pinnedVersion,
              ),
          ],
          editedChildSequence: editedSeq,
          layerPolicies: [
            for (final step in refreshedPath)
              doc.NestLayerPolicy(nestClipId: step.nestClipId),
          ],
        ),
        nextVersion: allocator,
        newId: () => 'nested-wb-${_allocation++}',
      );
    } on StudioException catch (e) {
      if (e.code == 'TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL') {
        _setNestedError(
          NestedCompoundEditorTextKey.errTransitionConflict,
          code: e.code,
        );
      } else if (e.code == 'FIELD_LOCKED') {
        _setNestedError(NestedCompoundEditorTextKey.errLocked, code: e.code);
      } else if (e.code == 'SOURCE_VERSION_MISSING') {
        _setNestedError(NestedCompoundEditorTextKey.errStalePath, code: e.code);
      } else {
        _setNestedError(
          NestedCompoundEditorTextKey.errWriteFailed,
          code: e.code,
        );
      }
      return false;
    } catch (_) {
      _setNestedError(NestedCompoundEditorTextKey.errWriteFailed);
      return false;
    }

    final afterRaw = afterDoc.toJson();
    if (!_durationsAndRangesUnchanged(raw, afterRaw)) {
      _setNestedError(NestedCompoundEditorTextKey.errDurationSideEffect);
      return false;
    }

    final undoBefore = session.undoDepth;
    _publish(afterDoc, '已更新复合片段内容', operation: 'CommitNestedWriteback');
    if (session.undoDepth > undoBefore) {
      session.attachNestedEditContextToLastUndo(
        NestedEditorEditContext(
          pathClipIds: [for (final s in refreshedPath) s.nestClipId],
          targetClipId: clipId,
          operationKind: operationKind,
        ),
      );
    }
    _refreshPathPinsFromRaw(afterRaw);
    clearNestedEditorFeedback();
    session.bumpClosedItems();
    return true;
  }

  void _refreshPathPinsFromRaw(Map<String, dynamic> raw) {
    final st = nestedEditorState;
    if (!st.isActive) return;
    final updated = <NestedEditorStep>[];
    for (final step in st.path) {
      final pSeq = _findSequenceInRaw(raw, step.parentSequenceId);
      if (pSeq == null) break;
      final loc = _findClipInSequence(pSeq, step.nestClipId);
      if (loc == null) break;
      final src = loc.clip['source'];
      if (src is! Map ||
          src['kind'] != 'sequence' ||
          src['id'] != step.childSequenceId) {
        break;
      }
      final newPin = src['version']?.toString();
      if (newPin == null) break;
      updated.add(step.copyWith(pinnedVersion: newPin));
    }
    st.path
      ..clear()
      ..addAll(updated);
    if (st.path.isEmpty) {
      st.selectedClipId = null;
    }
  }

  bool renameNestedEditorClip(String clipId, String name) {
    final st = nestedEditorState;
    if (!st.isActive) return false;
    final trimmed = name.trim();
    final hasControl = RegExp(r'[\x00-\x1F\x7F]').hasMatch(trimmed);
    final len = trimmed.characters.length;
    if (len < 1 || len > 120 || hasControl) {
      _setNestedError(NestedCompoundEditorTextKey.errInvalidName);
      return false;
    }
    return _writeInnerClipField(
      writePath: List<NestedEditorStep>.of(st.path),
      clipId: clipId,
      field: 'name',
      value: trimmed,
      operationKind: 'rename',
    );
  }

  bool setNestedEditorClipEnabled(String clipId, bool enabled) {
    final st = nestedEditorState;
    if (!st.isActive) return false;
    return _writeInnerClipField(
      writePath: List<NestedEditorStep>.of(st.path),
      clipId: clipId,
      field: 'enabled',
      value: enabled,
      operationKind: 'toggleEnabled',
    );
  }

  bool setNestedEditorCurrentContainerEnabled(bool enabled) {
    final st = nestedEditorState;
    if (!st.isActive) return false;
    if (st.path.length == 1) {
      return setRootCompoundClipEnabled(
        st.path.first.nestClipId,
        enabled,
        stayInNestedEditor: true,
      );
    }
    final parentPath = st.path.sublist(0, st.path.length - 1);
    return _writeInnerClipField(
      writePath: parentPath,
      clipId: st.path.last.nestClipId,
      field: 'enabled',
      value: enabled,
      operationKind: 'toggleContainerEnabled',
    );
  }

  bool setRootCompoundClipEnabled(
    String clipId,
    bool enabled, {
    bool stayInNestedEditor = false,
  }) {
    if (session.hasActivePanelSession || session.hasActiveEditTransaction) {
      _setNestedError(NestedCompoundEditorTextKey.errActivePanelOrTx);
      return false;
    }
    final beforeDoc = nleDocument;
    try {
      doc.requireLocalEditingWritable(beforeDoc);
    } on StudioException catch (e) {
      _setNestedError(NestedCompoundEditorTextKey.errReadOnly, code: e.code);
      return false;
    }
    final raw = _deepCopyJsonMap(beforeDoc.toJson());
    final rootId = raw['rootSequenceId'] as String;
    final seqs = raw['sequences'] as List;
    Map<String, dynamic>? rootSeq;
    for (final s in seqs) {
      if (s is Map && s['id'] == rootId) {
        rootSeq = s as Map<String, dynamic>;
        break;
      }
    }
    if (rootSeq == null) {
      _setNestedError(NestedCompoundEditorTextKey.errNotFound);
      return false;
    }
    Map<String, dynamic>? targetClip;
    for (final t in (rootSeq['tracks'] as List? ?? const [])) {
      if (t is! Map) continue;
      for (final item in (t['items'] as List? ?? const [])) {
        if (item is Map && item['id'] == clipId) {
          if (item['source'] is! Map || item['source']['kind'] != 'sequence') {
            _setNestedError(NestedCompoundEditorTextKey.errNotFound);
            return false;
          }
          if (t['locked'] == true) {
            _setNestedError(NestedCompoundEditorTextKey.errLocked);
            return false;
          }
          targetClip = item as Map<String, dynamic>;
          break;
        }
      }
    }
    if (targetClip == null) {
      _setNestedError(NestedCompoundEditorTextKey.errNotFound);
      return false;
    }
    if (_isFieldLocked(targetClip, 'enabled')) {
      _setNestedError(NestedCompoundEditorTextKey.errLocked);
      return false;
    }
    final cur = targetClip['enabled'] != false;
    if (cur == enabled) {
      clearNestedEditorFeedback();
      return true;
    }
    final allocator = _makeVersionAllocator(beforeDoc);
    targetClip['enabled'] = enabled;
    targetClip['version'] = allocator(clipId);
    rootSeq['version'] = allocator(rootId);

    late final doc.ProjectDocument afterDoc;
    try {
      afterDoc = doc.ProjectDocument.fromJson(raw);
      doc.requireLocalEditingWritable(afterDoc);
    } on StudioException catch (e) {
      _setNestedError(NestedCompoundEditorTextKey.errWriteFailed, code: e.code);
      return false;
    } catch (_) {
      _setNestedError(NestedCompoundEditorTextKey.errWriteFailed);
      return false;
    }

    final undoBefore = session.undoDepth;
    _publish(afterDoc, '已更新复合片段启用状态', operation: 'SetCompoundClipEnabled');
    if (session.undoDepth > undoBefore) {
      session.attachNestedEditContextToLastUndo(
        NestedEditorEditContext(
          pathClipIds: stayInNestedEditor ? [clipId] : const [],
          targetClipId: clipId,
          operationKind: 'toggleRootEnabled',
        ),
      );
    }
    if (nestedEditorState.isActive) {
      _refreshPathPinsFromRaw(afterDoc.toJson());
    }
    clearNestedEditorFeedback();
    session.bumpClosedItems();
    return true;
  }

  /// Called by [DesktopWorkbenchSession] after undo/redo restores a snapshot.
  void onNestedEditorHistoryRestored(NestedEditorEditContext? context) {
    if (nestedEntryStack.isNotEmpty || session.closedItems.nested != null) {
      return;
    }
    final st = nestedEditorState;
    st.cancelActiveInnerTimelineEdit?.call();
    if (context == null && !st.isActive) return;
    final raw = _storedOrLiveNleRaw();
    if (raw == null) {
      st.clear();
      return;
    }
    final pKey = _currentProjectKey(raw);
    if (st.isActive && st.projectKey != pKey) {
      st.clear();
    }
    if (context != null) {
      if (context.pathClipIds.isEmpty) {
        st.clear();
        if (session.clips.any((c) => c.id == context.targetClipId)) {
          session.selectClip(context.targetClipId);
        }
        return;
      }
      final rebuilt = _rebuildPathFromClipIds(raw, context.pathClipIds);
      if (rebuilt.isEmpty) {
        st.clear();
        return;
      }
      st.projectKey = pKey;
      st.path
        ..clear()
        ..addAll(rebuilt);
      st.selectedClipId = context.targetClipId;
      st.errorKey = null;
      st.errorCode = null;
      st.noticeKey = null;
      final win = nestedEditorVisibleWindow;
      if (win != null) {
        final rootQ = doc.Q.of(session.playheadUs, 1000000);
        if (rootQ < win.rootStart || rootQ >= win.rootEnd) {
          session.scrubTo(win.rootStartUs);
        }
      }
      return;
    }
    // Non-nested history step: preserve longest valid prefix.
    if (!st.isActive) return;
    final rebuilt = _rebuildPathFromClipIds(
      raw,
      [for (final s in st.path) s.nestClipId],
    );
    if (rebuilt.isEmpty) {
      st.clear();
      return;
    }
    st.path
      ..clear()
      ..addAll(rebuilt);
    final curSeq = _findSequenceInRaw(raw, st.path.last.childSequenceId);
    if (curSeq == null ||
        (st.selectedClipId != null &&
            _findClipInSequence(curSeq, st.selectedClipId!) == null)) {
      st.selectedClipId = null;
    }
    final win = nestedEditorVisibleWindow;
    if (win != null) {
      final rootQ = doc.Q.of(session.playheadUs, 1000000);
      if (rootQ < win.rootStart || rootQ >= win.rootEnd) {
        session.scrubTo(win.rootStartUs);
      }
    }
  }

  List<NestedEditorStep> _rebuildPathFromClipIds(
    Map<String, dynamic> raw,
    List<String> clipIds,
  ) {
    final result = <NestedEditorStep>[];
    var parentSeqId = raw['rootSequenceId'] as String;
    for (final id in clipIds) {
      final parentSeq = _findSequenceInRaw(raw, parentSeqId);
      if (parentSeq == null) break;
      final found = _findClipInSequence(parentSeq, id);
      if (found == null) break;
      final src = found.clip['source'];
      if (src is! Map || src['kind'] != 'sequence') break;
      final childId = src['id'] as String?;
      final pin = src['version']?.toString();
      if (childId == null || pin == null) break;
      final childSeq = _findSequenceInRaw(raw, childId);
      if (childSeq == null) break;
      result.add(
        NestedEditorStep(
          nestClipId: id,
          parentSequenceId: parentSeqId,
          childSequenceId: childId,
          pinnedVersion: pin,
        ),
      );
      parentSeqId = childId;
    }
    return result;
  }

  void clearNestedEditorOnDraftChange() {
    nestedEditorState.cancelActiveInnerTimelineEdit?.call();
    nestedEditorState.clear();
  }

  /// Display helpers for the view layer.
  List<String> nestedEditorBreadcrumbLabels(String fallbackCompoundLabel) {
    final st = nestedEditorState;
    final raw = nleDocument.toJson();
    final labels = <String>[];
    for (final step in st.path) {
      final pSeq = _findSequenceInRaw(raw, step.parentSequenceId);
      final cSeq = _findSequenceInRaw(raw, step.childSequenceId);
      final clipName =
          pSeq == null ? null : _findClipInSequence(pSeq, step.nestClipId)?.clip['name'] as String?;
      final seqName = cSeq?['name'] as String?;
      final chosen = (clipName != null && clipName.trim().isNotEmpty)
          ? clipName
          : (seqName != null && seqName.trim().isNotEmpty)
          ? seqName
          : fallbackCompoundLabel;
      labels.add(chosen);
    }
    return labels;
  }

  bool get isNestedEditorAnyAncestorDisabled {
    final st = nestedEditorState;
    if (!st.isActive) return false;
    final raw = nleDocument.toJson();
    for (final step in st.path) {
      final pSeq = _findSequenceInRaw(raw, step.parentSequenceId);
      final clip = pSeq == null
          ? null
          : _findClipInSequence(pSeq, step.nestClipId)?.clip;
      if (clip != null && clip['enabled'] == false) return true;
    }
    return false;
  }

  bool get isNestedEditorCurrentContainerEnabled {
    final st = nestedEditorState;
    if (!st.isActive) return true;
    final raw = nleDocument.toJson();
    final last = st.path.last;
    final pSeq = _findSequenceInRaw(raw, last.parentSequenceId);
    final clip = pSeq == null
        ? null
        : _findClipInSequence(pSeq, last.nestClipId)?.clip;
    return clip == null ? true : clip['enabled'] != false;
  }

  bool isRootCompoundClipEnabled(String clipId) {
    final raw = _storedOrLiveNleRaw();
    if (raw == null) return true;
    final rootSeq = _findSequenceInRaw(raw, raw['rootSequenceId'] as String);
    if (rootSeq == null) return true;
    final clip = _findClipInSequence(rootSeq, clipId)?.clip;
    return clip == null ? true : clip['enabled'] != false;
  }

  bool get isNestedEditorSharedInstance {
    final st = nestedEditorState;
    if (!st.isActive) return false;
    final raw = nleDocument.toJson();
    final pathSeqIds = {for (final s in st.path) s.childSequenceId};
    final counts = <String, int>{};
    for (final s in (raw['sequences'] as List? ?? const [])) {
      if (s is! Map) continue;
      for (final t in (s['tracks'] as List? ?? const [])) {
        if (t is! Map) continue;
        for (final i in (t['items'] as List? ?? const [])) {
          if (i is Map && i['source'] is Map && i['source']['kind'] == 'sequence') {
            final cid = i['source']['id'] as String?;
            if (cid != null && pathSeqIds.contains(cid)) {
              counts[cid] = (counts[cid] ?? 0) + 1;
            }
          }
        }
      }
    }
    return counts.values.any((c) => c > 1);
  }

  List<NestedEditorClipRow> nestedEditorCurrentClipRows() {
    final st = nestedEditorState;
    if (!st.isActive) return const [];
    final raw = nleDocument.toJson();
    final curSeq = _findSequenceInRaw(raw, st.path.last.childSequenceId);
    if (curSeq == null) return const [];
    final win = nestedEditorVisibleWindow;
    final profClips = data['clips'];
    final tracks = [
      for (final t in (curSeq['tracks'] as List? ?? const []))
        if (t is Map) Map<String, dynamic>.from(t),
    ];
    final videoTracks =
        tracks.where((t) => t['kind'] != 'audio').toList()
          ..sort((a, b) => ((b['order'] as int?) ?? 0).compareTo((a['order'] as int?) ?? 0));
    final audioTracks =
        tracks.where((t) => t['kind'] == 'audio').toList()
          ..sort((a, b) => ((a['order'] as int?) ?? 0).compareTo((b['order'] as int?) ?? 0));
    final ordered = [...videoTracks, ...audioTracks];
    final rows = <NestedEditorClipRow>[];
    for (final t in ordered) {
      final tId = t['id'] as String;
      final tName = (t['name'] as String?) ?? tId;
      final tKind = (t['kind'] as String?) ?? 'video';
      final tOrder = (t['order'] as int?) ?? 0;
      final items = [
        for (final i in (t['items'] as List? ?? const []))
          if (i is Map && i['source'] != null) Map<String, dynamic>.from(i),
      ]..sort((a, b) {
          final qa = doc.Q.fromJson(Map<String, dynamic>.from(a['timelineRange']['start'] as Map));
          final qb = doc.Q.fromJson(Map<String, dynamic>.from(b['timelineRange']['start'] as Map));
          return qa.compareTo(qb);
        });
      for (final item in items) {
        final id = item['id'] as String;
        final start = doc.Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
        );
        final dur = doc.Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
        );
        final end = start + dur;
        final outside =
            win != null && (end <= win.localStart || start >= win.localEnd);
        final isCompound =
            item['source'] is Map && item['source']['kind'] == 'sequence';
        final isAdj =
            profClips is Map &&
            profClips[id] is Map &&
            (profClips[id] as Map)['adjustment'] == true;
        rows.add(
          NestedEditorClipRow(
            id: id,
            trackId: tId,
            trackName: tName,
            trackKind: tKind,
            trackOrder: tOrder,
            name: (item['name'] as String?) ?? id,
            enabled: item['enabled'] != false,
            isCompound: isCompound,
            isAdjustmentLayer: isAdj,
            outsideParentWindow: outside,
            start: start,
            duration: dur,
          ),
        );
      }
    }
    return rows;
  }

  /// Splits the selected inner clip (or the first unlocked clip at the
  /// playhead in canvas order) at the current playhead time.
  bool splitNestedEditorClipAtPlayhead({String? clipId}) {
    final st = nestedEditorState;
    if (!st.isActive) return false;
    final localT = nestedEditorLocalTimeForRoot(
      doc.Q.of(session.playheadUs, 1000000),
    );
    if (!isNestedEditorPlayheadInRange || localT == null) {
      setInnerTimelineError('errPlayhead');
      return false;
    }
    var targetId = clipId ?? st.selectedClipId;
    if (targetId == null) {
      final rows = nestedEditorCurrentClipRows();
      final raw = nleDocument.toJson();
      final seq = _findSequenceInRaw(raw, st.path.last.childSequenceId);
      final lockedTrackIds = <String>{
        for (final t in (seq?['tracks'] as List? ?? const []))
          if (t is Map && t['locked'] == true && t['id'] is String)
            t['id'] as String,
      };
      // Canvas order: non-audio first, then audio; unlocked clips containing localT.
      for (final row in rows) {
        if (row.trackKind == 'audio' || lockedTrackIds.contains(row.trackId)) {
          continue;
        }
        if (row.start <= localT && localT < row.start + row.duration) {
          targetId = row.id;
          break;
        }
      }
      if (targetId == null) {
        for (final row in rows) {
          if (row.trackKind != 'audio' || lockedTrackIds.contains(row.trackId)) {
            continue;
          }
          if (row.start <= localT && localT < row.start + row.duration) {
            targetId = row.id;
            break;
          }
        }
      }
    }
    if (targetId == null) {
      setInnerTimelineError('errNoClip');
      return false;
    }
    return editNestedEditorStructure(
      NestedInnerEditRequest(
        clipId: targetId,
        kind: doc.NestedStructuralEditKind.split,
        time: localT,
      ),
    ).ok;
  }

  /// Moves an inner clip horizontally within the same track to [newStart].
  bool moveNestedEditorClip(String clipId, doc.Q newStart) {
    return editNestedEditorStructure(
      NestedInnerEditRequest(
        clipId: clipId,
        kind: doc.NestedStructuralEditKind.move,
        time: newStart,
      ),
    ).ok;
  }

  /// Trims an inner clip's left or right edge to [to].
  bool trimNestedEditorClip(
    String clipId, {
    required bool leftEdge,
    required doc.Q to,
  }) {
    return editNestedEditorStructure(
      NestedInnerEditRequest(
        clipId: clipId,
        kind: leftEdge
            ? doc.NestedStructuralEditKind.trimIn
            : doc.NestedStructuralEditKind.trimOut,
        time: to,
      ),
    ).ok;
  }

  /// Deletes (or ripple-deletes) the currently selected inner clip.
  bool deleteNestedEditorClip({bool ripple = false, String? clipId}) {
    final st = nestedEditorState;
    if (!st.isActive) return false;
    final targetId = clipId ?? st.selectedClipId;
    if (targetId == null) {
      setInnerTimelineError('errNoSelection');
      return false;
    }
    return editNestedEditorStructure(
      NestedInnerEditRequest(
        clipId: targetId,
        kind: ripple
            ? doc.NestedStructuralEditKind.rippleDelete
            : doc.NestedStructuralEditKind.delete,
        time: doc.Q.of(0),
      ),
    ).ok;
  }

  /// Duplicates the currently selected inner clip into the next available gap
  /// on the same track without shifting other clips or changing sequence duration.
  bool duplicateNestedEditorClip({String? clipId}) {
    final st = nestedEditorState;
    if (!st.isActive) return false;
    final targetId = clipId ?? st.selectedClipId;
    if (targetId == null) {
      setInnerTimelineError('errNoSelection');
      return false;
    }
    return editNestedEditorStructure(
      NestedInnerEditRequest(
        clipId: targetId,
        kind: doc.NestedStructuralEditKind.duplicate,
        time: doc.Q.of(0),
      ),
    ).ok;
  }

  /// Validates (and when [dryRun] is false, atomically commits) a structural
  /// edit (split, move, trimIn, trimOut) inside the active nested sequence.
  NestedInnerEditResult editNestedEditorStructure(
    NestedInnerEditRequest request, {
    bool dryRun = false,
  }) {
    final st = nestedEditorState;
    NestedInnerEditResult failInner(String code) {
      if (!dryRun) {
        setInnerTimelineError(code);
      }
      return NestedInnerEditResult(ok: false, errorCode: code);
    }

    NestedInnerEditResult failShared(
      NestedCompoundEditorTextKey key, {
      String? code,
    }) {
      if (!dryRun) {
        _setNestedError(key, code: code);
        session.bumpClosedItems();
      }
      return NestedInnerEditResult(ok: false, errorCode: code ?? key.name);
    }

    final target = _prepareInnerClipWrite(
      List<NestedEditorStep>.from(st.path),
      request.clipId,
      preview: dryRun,
    );
    if (target == null && st.isActive) {
      final current = nleDocument;
      final currentRaw = current.toJson();
      if (_isClipAnchored(currentRaw, request.clipId)) {
        try {
          doc.requireLocalEditingWritable(current);
        } on StudioException catch (e) {
          if (e.code == 'MARKER_IDS_MISMATCH' || e.code == 'PARENT_MISMATCH') {
            st.previewError = null;
            return failInner('errAnchored');
          }
        }
      }
    }
    if (target == null) {
      if (dryRun) {
        final pe = st.previewError;
        st.previewError = null;
        return NestedInnerEditResult(
          ok: false,
          errorCode: pe?.name ?? 'errStale',
        );
      }
      session.bumpClosedItems();
      return NestedInnerEditResult(
        ok: false,
        errorCode: st.errorCode ?? st.errorKey?.name ?? 'errStale',
      );
    }

    final beforeDoc = target.beforeDoc;
    final raw = target.raw;
    final refreshedPath = target.refreshedPath;
    final editedSeq = target.editedSeq;
    final track = target.track;
    final clip = target.clip;

    // Check path container source / source.version field locks.
    for (final step in refreshedPath) {
      final pSeq = _findSequenceInRaw(raw, step.parentSequenceId);
      final loc = pSeq == null ? null : _findClipInSequence(pSeq, step.nestClipId);
      if (loc != null &&
          (_isFieldLocked(loc.clip, 'source') ||
              _isFieldLocked(loc.clip, 'source.version'))) {
        return failShared(NestedCompoundEditorTextKey.errLocked);
      }
    }

    // Transitions conflict (matches CommitNestedWriteback).
    if ((raw['transitions'] as List? ?? const []).isNotEmpty) {
      return failShared(
        NestedCompoundEditorTextKey.errTransitionConflict,
        code: 'TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL',
      );
    }

    // §5.7 support checks.
    if (track['kind'] == 'caption') {
      return failInner('errCaption');
    }
    if (_isClipLinked(raw, clip)) {
      return failInner('errLinked');
    }
    if (_isClipAnchored(raw, request.clipId)) {
      return failInner('errAnchored');
    }

    final isMove = request.kind == doc.NestedStructuralEditKind.move;
    final isDeleteOrDup =
        request.kind == doc.NestedStructuralEditKind.delete ||
        request.kind == doc.NestedStructuralEditKind.rippleDelete ||
        request.kind == doc.NestedStructuralEditKind.duplicate;
    if (!isMove) {
      final profClips = data['clips'];
      if (profClips is Map) {
        final clipProf = profClips[request.clipId];
        if (clipProf is Map && clipProf.isNotEmpty) {
          return failInner('errProfessional');
        }
      }
      if (!isDeleteOrDup) {
        if (_isSpeedUnsupportedForCompound(raw, clip)) {
          return failInner('errSpeed');
        }
        final src = clip['source'];
        if (src is Map && src['kind'] == 'sequence') {
          final childSeq = _findSequenceInRaw(raw, src['id'] as String? ?? '');
          final liveVer = childSeq?['version']?.toString();
          if (src['sourceDocumentJson'] != null ||
              liveVer == null ||
              liveVer != src['version']?.toString()) {
            return failInner('errHistorical');
          }
        }
      }
    }

    // Field lock checks on target clip.
    if (_isFieldLocked(clip, 'timelineRange')) {
      return failShared(NestedCompoundEditorTextKey.errLocked);
    }
    if (!isMove &&
        !isDeleteOrDup &&
        (_isFieldLocked(clip, 'sourceRange') ||
            _isFieldLocked(clip, 'timeMap'))) {
      return failShared(NestedCompoundEditorTextKey.errLocked);
    }

    // Track non-source item integrity check (§6.2 step 2).
    const allowedGapKeys = <String>{'id', 'trackId', 'timelineRange'};
    for (final item in (track['items'] as List? ?? const [])) {
      if (item is Map && item['source'] == null) {
        for (final k in item.keys) {
          if (!allowedGapKeys.contains(k)) {
            return failInner('errTrackItem');
          }
        }
      }
    }

    final s = doc.Q.fromJson(
      Map<String, dynamic>.from(clip['timelineRange']['start'] as Map),
    );
    final d = doc.Q.fromJson(
      Map<String, dynamic>.from(clip['timelineRange']['duration'] as Map),
    );
    final e = s + d;
    final u = doc.Q.fromJson(
      Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
    );
    final seqDur = doc.Q.fromJson(
      Map<String, dynamic>.from(editedSeq['duration'] as Map),
    );
    final oneFrame = sequenceFrameRateQ.frameTime(BigInt.one);

    late final doc.Q newS;
    late final doc.Q newE;
    late final doc.Q newU;
    var isNoOp = false;

    switch (request.kind) {
      case doc.NestedStructuralEditKind.move:
        newS = request.time;
        newE = newS + d;
        newU = u;
        if (newS == s) {
          isNoOp = true;
        } else if (newS < doc.Q.of(0) || newE > seqDur) {
          return failInner('errContainerBounds');
        }
      case doc.NestedStructuralEditKind.trimIn:
        newS = request.time;
        newE = e;
        newU = u + (newS - s);
        if (newS == s) {
          isNoOp = true;
        } else if (newS < doc.Q.of(0) || newE > seqDur) {
          return failInner('errContainerBounds');
        } else if (newE - newS < oneFrame) {
          return failInner('errMinDuration');
        } else if (newU < doc.Q.of(0)) {
          return failInner('errSourceStart');
        } else {
          final srcLimit = _sourceDurationLimit(raw, clip);
          if (srcLimit != null && newU + (newE - newS) > srcLimit) {
            return failInner('errSourceEnd');
          }
        }
      case doc.NestedStructuralEditKind.trimOut:
        newS = s;
        newE = request.time;
        newU = u;
        if (newE == e) {
          isNoOp = true;
        } else if (newS < doc.Q.of(0) || newE > seqDur) {
          return failInner('errContainerBounds');
        } else if (newE - newS < oneFrame) {
          return failInner('errMinDuration');
        } else {
          final srcLimit = _sourceDurationLimit(raw, clip);
          if (srcLimit != null && newU + (newE - newS) > srcLimit) {
            return failInner('errSourceEnd');
          }
        }
      case doc.NestedStructuralEditKind.split:
        final t = request.time;
        if (t <= s || t >= e || (t - s) < oneFrame || (e - t) < oneFrame) {
          return failInner('errSplit');
        }
        newS = s;
        newE = t;
        newU = u;
      case doc.NestedStructuralEditKind.delete:
        newS = s;
        newE = e;
        newU = u;
      case doc.NestedStructuralEditKind.rippleDelete:
        for (final item in (track['items'] as List? ?? const [])) {
          if (item is! Map || item['source'] == null) continue;
          if (item['id'] == request.clipId) continue;
          final os = doc.Q.fromJson(
            Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
          );
          if (os >= e) {
            final other = Map<String, dynamic>.from(item);
            if (_isClipLinked(raw, other)) {
              return failInner('errLinked');
            }
            if (_isClipAnchored(raw, other['id'] as String)) {
              return failInner('errAnchored');
            }
            if (_isFieldLocked(other, 'timelineRange')) {
              return failShared(NestedCompoundEditorTextKey.errLocked);
            }
          }
        }
        newS = s;
        newE = e;
        newU = u;
      case doc.NestedStructuralEditKind.duplicate:
        final trackClips = <({doc.Q start, doc.Q end})>[];
        for (final item in (track['items'] as List? ?? const [])) {
          if (item is! Map || item['source'] == null) continue;
          final cs = doc.Q.fromJson(
            Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
          );
          final cd = doc.Q.fromJson(
            Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
          );
          trackClips.add((start: cs, end: cs + cd));
        }
        trackClips.sort((a, b) => a.start.compareTo(b.start));
        doc.Q? dupStart;
        var cursor = e;
        for (final c in trackClips) {
          if (c.end <= cursor) continue;
          if (c.start > cursor && c.start - cursor >= d && cursor + d <= seqDur) {
            dupStart = cursor;
            break;
          }
          if (c.end > cursor) cursor = c.end;
        }
        if (dupStart == null && cursor + d <= seqDur) {
          dupStart = cursor;
        }
        if (dupStart == null) {
          return failInner('errNoRoomForDuplicate');
        }
        newS = dupStart;
        newE = dupStart + d;
        newU = u;
    }

    if (isNoOp) {
      if (!dryRun) {
        clearNestedEditorFeedback();
        session.bumpClosedItems();
      }
      return NestedInnerEditResult(ok: true, start: s, end: e);
    }

    // Same-track overlap check (for move, trimIn, trimOut).
    if (request.kind != doc.NestedStructuralEditKind.split && !isDeleteOrDup) {
      for (final item in (track['items'] as List? ?? const [])) {
        if (item is! Map || item['source'] == null) continue;
        if (item['id'] == request.clipId) continue;
        final os = doc.Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
        );
        final od = doc.Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
        );
        final oe = os + od;
        if (newS < oe && newE > os) {
          return failInner('errOverlap');
        }
      }
    }

    // Effect & effect-lock check (shared between dryRun and commit).
    final fxErr = _innerStructuralPreviewError(raw, clip, request.kind);
    if (fxErr != null) {
      if (fxErr == 'FIELD_LOCKED') {
        return failShared(NestedCompoundEditorTextKey.errLocked, code: fxErr);
      }
      return failInner(fxErr);
    }

    if (dryRun) {
      return NestedInnerEditResult(ok: true, start: newS, end: newE);
    }

    // Commit path.
    final allIds = _collectAllJsonIds(raw);
    String allocId(String prefix) {
      while (true) {
        final cand = '$prefix${_allocation++}';
        if (allIds.add(cand)) return cand;
      }
    }

    final allocator = _makeVersionAllocator(beforeDoc);
    void setRange(
      Map<String, dynamic> item,
      String key,
      doc.Q start,
      doc.Q duration,
    ) {
      item[key] = {'start': start.toJson(), 'duration': duration.toJson()};
    }

    String? rightClipId;
    String? duplicateClipId;
    if (request.kind == doc.NestedStructuralEditKind.split) {
      final t = request.time;
      rightClipId = allocId('nested-split-');
      final right = _deepCopyJsonMap(clip);
      right['id'] = rightClipId;
      right['version'] = allocator(rightClipId);
      setRange(clip, 'timelineRange', s, t - s);
      setRange(clip, 'sourceRange', u, t - s);
      clip['version'] = allocator(request.clipId);
      setRange(right, 'timelineRange', t, e - t);
      setRange(right, 'sourceRange', u + (t - s), e - t);
      final items = (track['items'] as List);
      final idx = items.indexWhere(
        (i) => i is Map && i['id'] == request.clipId,
      );
      items.insert(idx + 1, right);
    } else if (request.kind == doc.NestedStructuralEditKind.delete) {
      (track['items'] as List).removeWhere(
        (i) => i is Map && i['id'] == request.clipId,
      );
      _rebuildInnerTrackGaps(track, seqDur, () => allocId('nested-wb-'));
    } else if (request.kind == doc.NestedStructuralEditKind.rippleDelete) {
      final items = (track['items'] as List);
      items.removeWhere((i) => i is Map && i['id'] == request.clipId);
      for (final item in items) {
        if (item is! Map || item['source'] == null) continue;
        final os = doc.Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
        );
        final od = doc.Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
        );
        if (os >= e) {
          setRange(Map<String, dynamic>.from(item), 'timelineRange', os - d, od);
          item['timelineRange'] = {
            'start': (os - d).toJson(),
            'duration': od.toJson(),
          };
          item['version'] = allocator(item['id'] as String);
        }
      }
      _rebuildInnerTrackGaps(track, seqDur, () => allocId('nested-wb-'));
    } else if (request.kind == doc.NestedStructuralEditKind.duplicate) {
      duplicateClipId = allocId('nested-dup-');
      final dup = _deepCopyJsonMap(clip);
      dup['id'] = duplicateClipId;
      dup['version'] = allocator(duplicateClipId);
      dup['selectionGroupId'] = null;
      dup['linkGroupId'] = null;
      setRange(dup, 'timelineRange', newS, d);
      (track['items'] as List).add(dup);
      _rebuildInnerTrackGaps(track, seqDur, () => allocId('nested-wb-'));
    } else {
      setRange(clip, 'timelineRange', newS, newE - newS);
      setRange(clip, 'sourceRange', newU, newE - newS);
      clip['version'] = allocator(request.clipId);
      _rebuildInnerTrackGaps(track, seqDur, () => allocId('nested-wb-'));
    }

    late final doc.ProjectDocument afterDoc;
    try {
      afterDoc = doc.applyEdit(
        beforeDoc,
        doc.CommitNestedWriteback(
          entryPath: [
            for (final step in refreshedPath)
              doc.NestPathStep(
                nestClipId: step.nestClipId,
                pinnedVersion: step.pinnedVersion,
              ),
          ],
          editedChildSequence: editedSeq,
          layerPolicies: [
            for (final step in refreshedPath)
              doc.NestLayerPolicy(nestClipId: step.nestClipId),
          ],
          structuralEdit: doc.NestedStructuralEdit(
            clipId: request.clipId,
            kind: request.kind,
            rightClipId: rightClipId,
            duplicateClipId: duplicateClipId,
          ),
        ),
        nextVersion: allocator,
        newId: () => allocId('nested-wb-'),
      );
    } on StudioException catch (e) {
      if (e.code == 'TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL') {
        return failShared(
          NestedCompoundEditorTextKey.errTransitionConflict,
          code: e.code,
        );
      } else if (e.code == 'FIELD_LOCKED') {
        return failShared(NestedCompoundEditorTextKey.errLocked, code: e.code);
      } else if (e.code == 'SOURCE_VERSION_MISSING') {
        return failShared(
          NestedCompoundEditorTextKey.errStalePath,
          code: e.code,
        );
      } else if (e.code == 'COLLISION') {
        return failInner('errOverlap');
      } else if (e.code == 'SOURCE_OUT_OF_RANGE') {
        return failInner('errSourceEnd');
      } else if (e.code == 'UNSUPPORTED_EDIT_TECHNIQUE') {
        return failInner('errAnimation');
      }
      return failShared(
        NestedCompoundEditorTextKey.errWriteFailed,
        code: e.code,
      );
    } catch (_) {
      return failShared(NestedCompoundEditorTextKey.errWriteFailed);
    }

    final afterRaw = afterDoc.toJson();
    if (!_structuralResultIsBounded(
      raw,
      afterRaw,
      path: refreshedPath,
      kind: request.kind,
      targetClipId: request.clipId,
      targetTrackId: track['id'] as String,
      targetEnd: e,
      targetDuration: d,
      rightClipId: rightClipId,
      duplicateClipId: duplicateClipId,
    )) {
      return failShared(NestedCompoundEditorTextKey.errDurationSideEffect);
    }

    final undoBefore = session.undoDepth;
    _publish(afterDoc, '已更新复合片段内容', operation: 'CommitNestedWriteback');
    if (session.undoDepth > undoBefore) {
      session.attachNestedEditContextToLastUndo(
        NestedEditorEditContext(
          pathClipIds: [for (final s in refreshedPath) s.nestClipId],
          targetClipId: duplicateClipId ?? request.clipId,
          operationKind: request.kind.name,
        ),
      );
    }
    _refreshPathPinsFromRaw(afterRaw);
    if (request.kind == doc.NestedStructuralEditKind.split) {
      nestedEditorState.selectedClipId = request.clipId;
    } else if (request.kind == doc.NestedStructuralEditKind.delete ||
        request.kind == doc.NestedStructuralEditKind.rippleDelete) {
      nestedEditorState.selectedClipId = null;
    } else if (request.kind == doc.NestedStructuralEditKind.duplicate) {
      nestedEditorState.selectedClipId = duplicateClipId;
    }
    clearNestedEditorFeedback();
    session.bumpClosedItems();
    return NestedInnerEditResult(ok: true, start: newS, end: newE);
  }

  bool _isClipLinked(Map<String, dynamic> raw, Map<String, dynamic> clip) {
    if (clip['linkGroupId'] != null) return true;
    final clipId = clip['id'];
    for (final lg in (raw['linkGroups'] as List? ?? const [])) {
      if (lg is! Map) continue;
      for (final m in (lg['members'] as List? ?? const [])) {
        if (m is Map && m['clipId'] == clipId) return true;
      }
    }
    return false;
  }

  bool _isClipAnchored(Map<String, dynamic> raw, String clipId) {
    for (final c in (raw['captions'] as List? ?? const [])) {
      if (c is Map && c['anchor'] is Map && c['anchor']['clipId'] == clipId) {
        return true;
      }
    }
    for (final m in (raw['markers'] as List? ?? const [])) {
      if (m is Map && m['anchor'] is Map && m['anchor']['clipId'] == clipId) {
        return true;
      }
    }
    return false;
  }

  doc.Q? _sourceDurationLimit(
    Map<String, dynamic> raw,
    Map<String, dynamic> clip,
  ) {
    final src = clip['source'];
    if (src is! Map) return null;
    final kind = src['kind'];
    if (kind == 'sequence') {
      final seq = _findSequenceInRaw(raw, src['id'] as String? ?? '');
      if (seq == null || seq['duration'] is! Map) return null;
      return doc.Q.fromJson(Map<String, dynamic>.from(seq['duration'] as Map));
    }
    if (kind == 'asset') {
      final assetId = src['id'];
      final streamId = src['streamId'];
      for (final a in (raw['assets'] as List? ?? const [])) {
        if (a is! Map || a['id'] != assetId) continue;
        if (a['kind'] == 'image') return null; // Still images have no source end limit.
        for (final st in (a['streams'] as List? ?? const [])) {
          if (st is Map && st['id'] == streamId) {
            if (st['type'] == 'image') return null;
            if (st['duration'] is Map) {
              return doc.Q.fromJson(
                Map<String, dynamic>.from(st['duration'] as Map),
              );
            }
          }
        }
      }
    }
    return null;
  }

  String? _innerStructuralPreviewError(
    Map<String, dynamic> raw,
    Map<String, dynamic> clip,
    doc.NestedStructuralEditKind kind,
  ) {
    if (kind == doc.NestedStructuralEditKind.move) return null;
    final fxIds = (clip['effectIds'] as List? ?? const []).cast<String>();
    if (fxIds.isEmpty) return null;
    final clipId = clip['id'] as String;
    final fxMap = <String, Map<String, dynamic>>{
      for (final e in (raw['effects'] as List? ?? const []))
        if (e is Map && e['id'] is String)
          e['id'] as String: Map<String, dynamic>.from(e),
    };
    final locked = (clip['lockedFields'] as List? ?? const []);
    bool hasFxLock(String? gainType) {
      for (final v in locked) {
        if (v is! String) continue;
        if (v == '*' ||
            v == 'effects' ||
            v == 'effectIds' ||
            (gainType == 'gain' && v == 'gain') ||
            v.startsWith('effects.') ||
            v.startsWith('effectIds.')) {
          return true;
        }
      }
      return false;
    }

    for (final fxId in fxIds) {
      final fx = fxMap[fxId];
      if (fx == null) return 'errWriteFailed';
      final owner = fx['owner'];
      if (owner is! Map || owner['kind'] != 'clip' || owner['id'] != clipId) {
        return 'errWriteFailed';
      }
      final isDeleteOrDup =
          kind == doc.NestedStructuralEditKind.delete ||
          kind == doc.NestedStructuralEditKind.rippleDelete ||
          kind == doc.NestedStructuralEditKind.duplicate;
      if (isDeleteOrDup) {
        if ((kind == doc.NestedStructuralEditKind.delete ||
                kind == doc.NestedStructuralEditKind.rippleDelete) &&
            hasFxLock(null)) {
          return 'FIELD_LOCKED';
        }
        continue;
      }
      final type = fx['type'] as String?;
      final kfs = (fx['keyframes'] as List?) ?? const [];
      if (kfs.isNotEmpty &&
          type != 'opacity' &&
          type != 'gain' &&
          type != 'transform2d') {
        return 'errAnimation';
      }
      if (kind == doc.NestedStructuralEditKind.split || kfs.isNotEmpty) {
        if (hasFxLock(kfs.isNotEmpty ? type : null)) {
          return 'FIELD_LOCKED';
        }
      }
    }
    return null;
  }

  Set<String> _collectAllJsonIds(Object? node) {
    final ids = <String>{};
    void walk(Object? n) {
      if (n is Map) {
        final id = n['id'];
        if (id is String) ids.add(id);
        for (final v in n.values) {
          walk(v);
        }
      } else if (n is List) {
        for (final v in n) {
          walk(v);
        }
      }
    }
    walk(node);
    return ids;
  }

  void _rebuildInnerTrackGaps(
    Map<String, dynamic> track,
    doc.Q seqDur,
    String Function() nextGapId,
  ) {
    final oldItems = (track['items'] as List? ?? const []);
    final existingGaps = <String, Map<String, dynamic>>{};
    final clips = <Map<String, dynamic>>[];
    for (final item in oldItems) {
      if (item is! Map) continue;
      final m = Map<String, dynamic>.from(item);
      if (m['source'] == null) {
        final key =
            '${jsonEncode(m['timelineRange']['start'])}|${jsonEncode(m['timelineRange']['duration'])}';
        existingGaps[key] = m;
      } else {
        clips.add(m);
      }
    }
    clips.sort((a, b) {
      final sa = doc.Q.fromJson(
        Map<String, dynamic>.from(a['timelineRange']['start'] as Map),
      );
      final sb = doc.Q.fromJson(
        Map<String, dynamic>.from(b['timelineRange']['start'] as Map),
      );
      return sa.compareTo(sb);
    });

    final rebuilt = <Map<String, dynamic>>[];
    var cursor = doc.Q.of(0);
    Map<String, dynamic> makeGap(doc.Q start, doc.Q duration) {
      final key = '${jsonEncode(start.toJson())}|${jsonEncode(duration.toJson())}';
      final reused = existingGaps[key];
      if (reused != null) return reused;
      return {
        'id': nextGapId(),
        'trackId': track['id'],
        'timelineRange': {
          'start': start.toJson(),
          'duration': duration.toJson(),
        },
      };
    }

    for (final c in clips) {
      final cs = doc.Q.fromJson(
        Map<String, dynamic>.from(c['timelineRange']['start'] as Map),
      );
      final cd = doc.Q.fromJson(
        Map<String, dynamic>.from(c['timelineRange']['duration'] as Map),
      );
      if (cs > cursor) {
        rebuilt.add(makeGap(cursor, cs - cursor));
      }
      rebuilt.add(c);
      cursor = cs + cd;
    }
    if (seqDur > cursor) {
      rebuilt.add(makeGap(cursor, seqDur - cursor));
    }
    track['items'] = rebuilt;
  }

  bool _structuralResultIsBounded(
    Map<String, dynamic> before,
    Map<String, dynamic> after, {
    required List<NestedEditorStep> path,
    required doc.NestedStructuralEditKind kind,
    required String targetClipId,
    required String targetTrackId,
    required doc.Q targetEnd,
    required doc.Q targetDuration,
    required String? rightClipId,
    required String? duplicateClipId,
  }) {
    final beforeSeqs = <String, Map<String, dynamic>>{
      for (final s in (before['sequences'] as List? ?? const []))
        if (s is Map && s['id'] is String)
          s['id'] as String: Map<String, dynamic>.from(s),
    };
    final afterSeqs = <String, Map<String, dynamic>>{
      for (final s in (after['sequences'] as List? ?? const []))
        if (s is Map && s['id'] is String)
          s['id'] as String: Map<String, dynamic>.from(s),
    };
    if (beforeSeqs.length != afterSeqs.length) return false;
    final pathNestIds = {for (final s in path) s.nestClipId};
    final isDelete =
        kind == doc.NestedStructuralEditKind.delete ||
        kind == doc.NestedStructuralEditKind.rippleDelete;

    for (final entry in beforeSeqs.entries) {
      final a = afterSeqs[entry.key];
      if (a == null) return false;
      if (jsonEncode(entry.value['duration']) != jsonEncode(a['duration'])) {
        return false;
      }
      final bClips = <String, Map<String, dynamic>>{};
      for (final t in (entry.value['tracks'] as List? ?? const [])) {
        for (final i in ((t as Map)['items'] as List? ?? const [])) {
          if (i is Map && i['source'] != null && i['id'] is String) {
            bClips[i['id'] as String] = Map<String, dynamic>.from(i);
          }
        }
      }
      final aClips = <String, Map<String, dynamic>>{};
      for (final t in (a['tracks'] as List? ?? const [])) {
        for (final i in ((t as Map)['items'] as List? ?? const [])) {
          if (i is Map && i['source'] != null && i['id'] is String) {
            aClips[i['id'] as String] = Map<String, dynamic>.from(i);
          }
        }
      }
      final isEditedSeq = entry.key == path.last.childSequenceId;
      final delta = !isEditedSeq
          ? 0
          : (rightClipId != null || duplicateClipId != null)
              ? 1
              : isDelete
                  ? -1
                  : 0;
      if (aClips.length != bClips.length + delta) return false;
      if (isEditedSeq &&
          duplicateClipId != null &&
          !aClips.containsKey(duplicateClipId)) {
        return false;
      }

      for (final ce in bClips.entries) {
        final cid = ce.key;
        final bc = ce.value;
        final ac = aClips[cid];
        if (isEditedSeq && cid == targetClipId) {
          if (isDelete) {
            if (ac != null) return false;
            continue;
          }
          if (ac == null) return false;
          if (kind == doc.NestedStructuralEditKind.duplicate) {
            if (jsonEncode(bc['timelineRange']) !=
                    jsonEncode(ac['timelineRange']) ||
                jsonEncode(bc['sourceRange']) !=
                    jsonEncode(ac['sourceRange'])) {
              return false;
            }
          }
          continue;
        }
        if (ac == null) return false;
        if (kind == doc.NestedStructuralEditKind.rippleDelete &&
            isEditedSeq &&
            bc['trackId'] == targetTrackId) {
          final bStart = doc.Q.fromJson(
            Map<String, dynamic>.from(bc['timelineRange']['start'] as Map),
          );
          final bDur = doc.Q.fromJson(
            Map<String, dynamic>.from(bc['timelineRange']['duration'] as Map),
          );
          final aStart = doc.Q.fromJson(
            Map<String, dynamic>.from(ac['timelineRange']['start'] as Map),
          );
          final aDur = doc.Q.fromJson(
            Map<String, dynamic>.from(ac['timelineRange']['duration'] as Map),
          );
          final expectedStart =
              bStart >= targetEnd ? bStart - targetDuration : bStart;
          if (aStart != expectedStart ||
              aDur != bDur ||
              jsonEncode(bc['sourceRange']) != jsonEncode(ac['sourceRange'])) {
            return false;
          }
        } else if (jsonEncode(bc['timelineRange']) !=
                jsonEncode(ac['timelineRange']) ||
            jsonEncode(bc['sourceRange']) != jsonEncode(ac['sourceRange'])) {
          return false;
        }
        // Non-path shared compound instances must keep original pinned version.
        if (!pathNestIds.contains(cid) &&
            bc['source'] is Map &&
            bc['source']['kind'] == 'sequence') {
          if (bc['source']['version'] != ac['source']['version']) {
            return false;
          }
        }
      }
    }
    return true;
  }
}
