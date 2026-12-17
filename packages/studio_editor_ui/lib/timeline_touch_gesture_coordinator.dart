import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Minimum accessible touch target size (48×48 dp) for mobile/touch controls.
const double kStudioMinTouchTargetSize = 48.0;

/// Explicit touch gesture conflict-resolution state machine for the timeline.
enum TimelineTouchGestureState {
  idle,
  longPressMultiSelect,
  draggingGhost,
  pinchZooming,
}

/// Pure-Dart (zero `dart:io`) touch gesture coordinator implementing:
/// - `pinchZooming` highest priority (preempts drag, discards ghost, never commits,
///   scales viewport `pixelsPerSecond` only, stays locked until all pointers lift).
/// - `longPressMultiSelect` toggles multi-select and consumes the touch sequence
///   so concurrent/subsequent drag never commits a move.
/// - `draggingGhost` previews offset only and commits once on clean release.
/// - `cancel()` (Escape / pointerCancel / focus loss) discards ghost without writing.
final class TimelineTouchGestureCoordinator extends ChangeNotifier {
  TimelineTouchGestureCoordinator({
    Set<String> initialSelection = const {},
    double initialPixelsPerSecond = 100.0,
    this.minPixelsPerSecond = 20.0,
    this.maxPixelsPerSecond = 600.0,
    this.onSelectionChanged,
    this.onZoomChanged,
    this.onCommitMove,
    this.onGestureActiveChanged,
  })  : _selectedClipIds = Set<String>.from(initialSelection),
        _pixelsPerSecond = initialPixelsPerSecond.clamp(
          minPixelsPerSecond,
          maxPixelsPerSecond,
        );

  final double minPixelsPerSecond;
  final double maxPixelsPerSecond;
  final ValueChanged<Set<String>>? onSelectionChanged;
  final ValueChanged<double>? onZoomChanged;
  final void Function(Set<String> clipIds, double deltaPx)? onCommitMove;
  final ValueChanged<bool>? onGestureActiveChanged;

  final Set<int> _activePointers = <int>{};
  final Set<String> _selectedClipIds;
  TimelineTouchGestureState _state = TimelineTouchGestureState.idle;
  double _pixelsPerSecond;
  double _pinchBasePixelsPerSecond = 100.0;
  double? _ghostDeltaPx;
  bool _sequenceCanceled = false;
  bool _wasGestureActive = false;

  TimelineTouchGestureState get state => _state;
  Set<int> get activePointers => Set<int>.unmodifiable(_activePointers);
  int get pointerCount => _activePointers.length;
  Set<String> get selectedClipIds => Set<String>.unmodifiable(_selectedClipIds);
  double get pixelsPerSecond => _pixelsPerSecond;
  double? get ghostDeltaPx => _ghostDeltaPx;
  bool get isGestureActive =>
      _state != TimelineTouchGestureState.idle || _activePointers.length >= 2;

  void _syncActiveNotification() {
    final active = isGestureActive;
    if (active != _wasGestureActive) {
      _wasGestureActive = active;
      onGestureActiveChanged?.call(active);
    }
    notifyListeners();
  }

  void pointerDown(int pointerId) {
    _activePointers.add(pointerId);
    if (_activePointers.length >= 2) {
      // Pinch has highest priority: immediately cancel any in-flight drag ghost
      // without committing, and enter pinchZooming until all pointers lift.
      _ghostDeltaPx = null;
      _sequenceCanceled = false;
      _pinchBasePixelsPerSecond = _pixelsPerSecond;
      _state = TimelineTouchGestureState.pinchZooming;
    }
    _syncActiveNotification();
  }

  void pointerUp(int pointerId) {
    _activePointers.remove(pointerId);
    if (_activePointers.isEmpty) {
      _ghostDeltaPx = null;
      _sequenceCanceled = false;
      _state = TimelineTouchGestureState.idle;
    }
    _syncActiveNotification();
  }

  void pointerCancel(int pointerId) {
    _activePointers.remove(pointerId);
    cancel();
  }

  /// Toggles multi-select on [clipId] via long-press and consumes the sequence.
  void longPressClip(String clipId) {
    if (_state == TimelineTouchGestureState.pinchZooming || _sequenceCanceled) {
      return;
    }
    _ghostDeltaPx = null;
    _state = TimelineTouchGestureState.longPressMultiSelect;
    if (_selectedClipIds.contains(clipId)) {
      _selectedClipIds.remove(clipId);
    } else {
      _selectedClipIds.add(clipId);
    }
    onSelectionChanged?.call(selectedClipIds);
    _syncActiveNotification();
  }

  /// Accessible button alternative for toggling multi-select without long-press.
  void toggleMultiSelectButton(String clipId) {
    if (_state != TimelineTouchGestureState.idle) return;
    if (_selectedClipIds.contains(clipId)) {
      _selectedClipIds.remove(clipId);
    } else {
      _selectedClipIds.add(clipId);
    }
    onSelectionChanged?.call(selectedClipIds);
    notifyListeners();
  }

  void dragStart(String clipId) {
    if (_state != TimelineTouchGestureState.idle ||
        _activePointers.length >= 2 ||
        _sequenceCanceled) {
      return;
    }
    if (!_selectedClipIds.contains(clipId)) {
      _selectedClipIds
        ..clear()
        ..add(clipId);
      onSelectionChanged?.call(selectedClipIds);
    }
    _state = TimelineTouchGestureState.draggingGhost;
    _ghostDeltaPx = 0.0;
    _syncActiveNotification();
  }

  void dragUpdate(double cumulativeDeltaPx) {
    if (_state != TimelineTouchGestureState.draggingGhost || _sequenceCanceled) {
      return;
    }
    _ghostDeltaPx = cumulativeDeltaPx;
    notifyListeners();
  }

  void dragEnd() {
    if (_state != TimelineTouchGestureState.draggingGhost || _sequenceCanceled) {
      return;
    }
    final delta = _ghostDeltaPx ?? 0.0;
    _ghostDeltaPx = null;
    _state = TimelineTouchGestureState.idle;
    if (delta != 0.0 && _selectedClipIds.isNotEmpty) {
      onCommitMove?.call(selectedClipIds, delta);
    }
    _syncActiveNotification();
  }

  void pinchScaleUpdate(double scaleFactor) {
    if (_state != TimelineTouchGestureState.pinchZooming) return;
    if (!scaleFactor.isFinite || scaleFactor <= 0) return;
    final next = (_pinchBasePixelsPerSecond * scaleFactor).clamp(
      minPixelsPerSecond,
      maxPixelsPerSecond,
    );
    if (next != _pixelsPerSecond) {
      _pixelsPerSecond = next;
      onZoomChanged?.call(_pixelsPerSecond);
      notifyListeners();
    }
  }

  /// Accessible button alternative for zooming the timeline viewport.
  void stepZoom(double factor) {
    if (!factor.isFinite || factor <= 0) return;
    final next = (_pixelsPerSecond * factor).clamp(
      minPixelsPerSecond,
      maxPixelsPerSecond,
    );
    if (next != _pixelsPerSecond) {
      _pixelsPerSecond = next;
      onZoomChanged?.call(_pixelsPerSecond);
      notifyListeners();
    }
  }

  /// Cancels any active gesture (Escape, pointer cancel, focus loss) without
  /// committing any edit.
  void cancel() {
    _ghostDeltaPx = null;
    _sequenceCanceled = _activePointers.isNotEmpty;
    if (_activePointers.isEmpty) {
      _state = TimelineTouchGestureState.idle;
    } else if (_state == TimelineTouchGestureState.draggingGhost) {
      _state = TimelineTouchGestureState.idle;
    }
    _syncActiveNotification();
  }
}

/// Accessible touch-friendly toolbar enforcing >= 48×48 dp touch targets for
/// multi-select and timeline viewport zoom alternatives.
class StudioTouchTimelineToolbar extends StatelessWidget {
  const StudioTouchTimelineToolbar({
    super.key,
    required this.coordinator,
    required this.activeClipId,
  });

  final TimelineTouchGestureCoordinator coordinator;
  final String? activeClipId;

  static const BoxConstraints _minTouchTarget = BoxConstraints(
    minWidth: kStudioMinTouchTargetSize,
    minHeight: kStudioMinTouchTargetSize,
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: coordinator,
      builder: (context, _) {
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: _minTouchTarget,
              child: TextButton(
                key: const Key('touch-timeline-multiselect-toggle'),
                onPressed: activeClipId == null
                    ? null
                    : () => coordinator.toggleMultiSelectButton(activeClipId!),
                child: const Text('Multi-select'),
              ),
            ),
            ConstrainedBox(
              constraints: _minTouchTarget,
              child: TextButton(
                key: const Key('touch-timeline-zoom-out'),
                onPressed: () => coordinator.stepZoom(0.8),
                child: const Text('Zoom -'),
              ),
            ),
            ConstrainedBox(
              constraints: _minTouchTarget,
              child: TextButton(
                key: const Key('touch-timeline-zoom-in'),
                onPressed: () => coordinator.stepZoom(1.25),
                child: const Text('Zoom +'),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Pure-Flutter touch timeline surface wiring Listener + GestureDetector +
/// Escape cancellation into [TimelineTouchGestureCoordinator].
class StudioTouchTimelineSurface extends StatefulWidget {
  const StudioTouchTimelineSurface({
    super.key,
    required this.coordinator,
    required this.hitTestClipId,
    required this.child,
  });

  final TimelineTouchGestureCoordinator coordinator;
  final String? Function(Offset localPosition) hitTestClipId;
  final Widget child;

  @override
  State<StudioTouchTimelineSurface> createState() =>
      _StudioTouchTimelineSurfaceState();
}

class _StudioTouchTimelineSurfaceState
    extends State<StudioTouchTimelineSurface> {
  final FocusNode _focusNode = FocusNode();
  Offset? _dragOriginLocal;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          widget.coordinator.cancel();
        }
      },
      child: Listener(
        onPointerDown: (e) {
          _focusNode.requestFocus();
          widget.coordinator.pointerDown(e.pointer);
        },
        onPointerUp: (e) => widget.coordinator.pointerUp(e.pointer),
        onPointerCancel: (e) => widget.coordinator.pointerCancel(e.pointer),
        child: GestureDetector(
          key: const Key('touch-timeline-surface'),
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (details) {
            final clipId = widget.hitTestClipId(details.localPosition);
            if (clipId != null) {
              widget.coordinator.longPressClip(clipId);
            }
          },
          onScaleStart: (details) {
            _dragOriginLocal = details.localFocalPoint;
            if (details.pointerCount == 1) {
              final clipId = widget.hitTestClipId(details.localFocalPoint);
              if (clipId != null) {
                widget.coordinator.dragStart(clipId);
              }
            }
          },
          onScaleUpdate: (details) {
            if (widget.coordinator.state ==
                TimelineTouchGestureState.pinchZooming) {
              widget.coordinator.pinchScaleUpdate(details.scale);
            } else if (widget.coordinator.state ==
                    TimelineTouchGestureState.draggingGhost &&
                _dragOriginLocal != null) {
              widget.coordinator.dragUpdate(
                details.localFocalPoint.dx - _dragOriginLocal!.dx,
              );
            }
          },
          onScaleEnd: (_) {
            _dragOriginLocal = null;
            widget.coordinator.dragEnd();
          },
          child: widget.child,
        ),
      ),
    );
  }
}
