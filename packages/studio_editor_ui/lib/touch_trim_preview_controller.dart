import 'package:flutter/foundation.dart';
import 'package:studio_document/studio_document.dart';

import 'timeline_touch_gesture_coordinator.dart';

/// Trim mode supported by [TouchTrimPreviewController].
enum TouchTrimMode { slip, roll, slide }

/// Lifecycle state for read-only touch trim preview.
enum TouchTrimPreviewStatus { idle, previewing }

/// Immutable snapshot of the current touch-trim preview state.
final class TouchTrimPreviewSnapshot {
  const TouchTrimPreviewSnapshot({
    required this.status,
    required this.delta,
    this.mode,
    this.planResult,
    this.refusalCode,
    this.outOfSyncOffsets = const [],
  });

  TouchTrimPreviewSnapshot.idle({this.refusalCode})
    : status = TouchTrimPreviewStatus.idle,
      mode = null,
      delta = Q.of(0),
      planResult = null,
      outOfSyncOffsets = const [];

  final TouchTrimPreviewStatus status;
  final TouchTrimMode? mode;
  final Q delta;
  final TrimPlanResult? planResult;
  final String? refusalCode;
  final List<LinkOutOfSyncOffset> outOfSyncOffsets;

  bool get isPreviewing => status == TouchTrimPreviewStatus.previewing;
  bool get isLegal => isPreviewing && (planResult?.isLegal ?? false);
  List<String> get outOfSyncBadgeLabels => List.unmodifiable([
    for (final o in outOfSyncOffsets) o.formattedBadge,
  ]);
}

/// Pure-Dart (zero `dart:io`) read-only preview controller bridging
/// [TimelineTouchGestureCoordinator] with [TrimPlanner] and
/// [SyncLockOutOfSyncInspector].
///
/// Guarantees:
/// - Rejects starting a trim preview with `GESTURE_IN_PROGRESS` while another
///   touch gesture (such as pinch-zoom or drag ghost) is active.
/// - During drag (`updateTrimDelta`), only invokes read-only [TrimPlanner] and
///   [SyncLockOutOfSyncInspector] evaluations; never writes to the document or
///   command history.
/// - Exposes structured refusal codes (e.g.
///   `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`, `NOT_ADJACENT`, `TRACK_LOCKED`)
///   and read-only link drift badges (e.g. `+1.20s`).
/// - On `commitTrimPreview()`, emits at most one formal [EditOperation]
///   (`SlipClip` / `RollCut` / `SlideClip`) iff `isLegal == true`, then resets
///   to `idle`. Cancel or illegal previews emit `null` with zero side effects.
final class TouchTrimPreviewController extends ChangeNotifier {
  TouchTrimPreviewController({required this.gestureCoordinator});

  static const String gestureInProgressCode = 'GESTURE_IN_PROGRESS';

  final TimelineTouchGestureCoordinator gestureCoordinator;

  TouchTrimPreviewStatus _status = TouchTrimPreviewStatus.idle;
  ProjectDocument? _document;
  TouchTrimMode? _mode;
  String? _clipId;
  String? _leftId;
  String? _rightId;
  Q _delta = Q.of(0);
  TrimPlanResult? _planResult;
  String? _refusalCode;
  List<LinkOutOfSyncOffset> _outOfSyncOffsets = const [];

  TouchTrimPreviewSnapshot get snapshot => TouchTrimPreviewSnapshot(
    status: _status,
    mode: _mode,
    delta: _delta,
    planResult: _planResult,
    refusalCode: _refusalCode,
    outOfSyncOffsets: _outOfSyncOffsets,
  );

  bool beginTrimPreview({
    required ProjectDocument document,
    required TouchTrimMode mode,
    String? clipId,
    String? leftId,
    String? rightId,
  }) {
    if (gestureCoordinator.isGestureActive ||
        _status != TouchTrimPreviewStatus.idle) {
      _refusalCode = gestureInProgressCode;
      notifyListeners();
      return false;
    }

    if (!_hasRequiredIds(
      mode,
      clipId: clipId,
      leftId: leftId,
      rightId: rightId,
    )) {
      _refusalCode = 'INVALID_TRIM_TARGET';
      notifyListeners();
      return false;
    }

    _document = document;
    _mode = mode;
    _clipId = clipId;
    _leftId = leftId;
    _rightId = rightId;
    _delta = Q.of(0);
    _status = TouchTrimPreviewStatus.previewing;
    _evaluateReadOnly();
    notifyListeners();
    return true;
  }

  TrimPlanResult? updateTrimDelta(Q delta) {
    if (_status != TouchTrimPreviewStatus.previewing || _document == null) {
      return null;
    }
    if (gestureCoordinator.isGestureActive) {
      cancelTrimPreview(refusalCode: gestureInProgressCode);
      return null;
    }
    _delta = delta;
    _evaluateReadOnly();
    notifyListeners();
    return _planResult;
  }

  EditOperation? commitTrimPreview() {
    if (_status != TouchTrimPreviewStatus.previewing) {
      return null;
    }
    if (gestureCoordinator.isGestureActive) {
      cancelTrimPreview(refusalCode: gestureInProgressCode);
      return null;
    }
    final legal = _planResult?.isLegal ?? false;
    final op = legal ? _buildOperation() : null;
    _reset(refusalCode: legal ? null : _refusalCode);
    notifyListeners();
    return op;
  }

  void cancelTrimPreview({String? refusalCode}) {
    _reset(refusalCode: refusalCode);
    notifyListeners();
  }

  bool _hasRequiredIds(
    TouchTrimMode mode, {
    required String? clipId,
    required String? leftId,
    required String? rightId,
  }) {
    switch (mode) {
      case TouchTrimMode.slip:
        return clipId != null && clipId.isNotEmpty;
      case TouchTrimMode.roll:
        return leftId != null &&
            leftId.isNotEmpty &&
            rightId != null &&
            rightId.isNotEmpty;
      case TouchTrimMode.slide:
        return leftId != null &&
            leftId.isNotEmpty &&
            clipId != null &&
            clipId.isNotEmpty &&
            rightId != null &&
            rightId.isNotEmpty;
    }
  }

  void _evaluateReadOnly() {
    final doc = _document!;
    final mode = _mode!;
    late final TrimPlanResult plan;
    switch (mode) {
      case TouchTrimMode.slip:
        plan = TrimPlanner.planSlip(doc, clipId: _clipId!, sourceDelta: _delta);
      case TouchTrimMode.roll:
        plan = TrimPlanner.planRoll(
          doc,
          leftId: _leftId!,
          rightId: _rightId!,
          delta: _delta,
        );
      case TouchTrimMode.slide:
        plan = TrimPlanner.planSlide(
          doc,
          leftId: _leftId!,
          clipId: _clipId!,
          rightId: _rightId!,
          delta: _delta,
        );
    }
    _planResult = plan;
    _refusalCode = plan.isLegal ? null : plan.refusalCode;
    _outOfSyncOffsets = SyncLockOutOfSyncInspector.computeLinkOutOfSyncOffsets(
      doc,
    );
  }

  EditOperation _buildOperation() {
    switch (_mode!) {
      case TouchTrimMode.slip:
        return SlipClip(_clipId!, _delta);
      case TouchTrimMode.roll:
        return RollCut(_leftId!, _rightId!, _delta);
      case TouchTrimMode.slide:
        return SlideClip(_leftId!, _clipId!, _rightId!, _delta);
    }
  }

  void _reset({String? refusalCode}) {
    _status = TouchTrimPreviewStatus.idle;
    _document = null;
    _mode = null;
    _clipId = null;
    _leftId = null;
    _rightId = null;
    _delta = Q.of(0);
    _planResult = null;
    _refusalCode = refusalCode;
    _outOfSyncOffsets = const [];
  }
}
