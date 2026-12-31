// P1-2 UI Batch 29 (2026-12-19):
// Direct-manipulation preview canvas transform overlay (selection box, drag to
// translate, 4 corner scale handles, top rotate handle, inline HUD & reset).
// Pure Flutter/Dart, EditingBayTokens, >= 48x48dp touch
// targets, zero modal popups, single-gesture reversible doc.SetClipTransform.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'preview_workbench_4bars_i18n.dart';
import 'workbench_editing_bay_theme.dart';

class PreviewTransformHandleOverlay extends StatefulWidget {
  const PreviewTransformHandleOverlay({
    super.key,
    required this.controller,
    required this.child,
    this.enabled = false,
  });

  final ProfessionalWorkbenchController controller;
  final Widget child;
  final bool enabled;

  // Existing public / test keys (strings unchanged).
  static const Key selectionBoxKey = Key('preview-transform-selection-box');
  static const Key dragBodyKey = Key('preview-transform-drag-body');
  static const Key scaleTopLeftKey = Key('preview-transform-scale-tl');
  static const Key scaleTopRightKey = Key('preview-transform-scale-tr');
  static const Key scaleBottomLeftKey = Key('preview-transform-scale-bl');
  static const Key scaleBottomRightKey = Key('preview-transform-scale-br');
  static const Key rotateHandleKey = Key('preview-transform-rotate-handle');
  static const Key hudKey = Key('preview-transform-hud');
  static const Key resetButtonKey = Key('preview-transform-reset-btn');
  static const Key errorKey = Key('preview-transform-error');

  // Group B #2 (2026-12-31) direct-manipulation keys.
  static const Key snapToggleButtonKey = Key(
    'preview-transform-snap-toggle-btn',
  );
  static const Key rotate90ButtonKey = Key('preview-transform-rotate-90-btn');
  static const Key aspectLockButtonKey = Key(
    'preview-transform-aspect-lock-btn',
  );
  static const Key guideCenterXKey = Key('preview-transform-guide-center-x');
  static const Key guideCenterYKey = Key('preview-transform-guide-center-y');
  static const Key snapBadgeKey = Key('preview-transform-snap-badge');
  static const Key scaleLeftKey = Key('preview-transform-scale-left');
  static const Key scaleRightKey = Key('preview-transform-scale-right');
  static const Key scaleTopKey = Key('preview-transform-scale-top');
  static const Key scaleBottomKey = Key('preview-transform-scale-bottom');
  static const Key keyboardFocusKey = Key('preview-transform-keyboard-focus');

  /// Center-snap threshold in normalized translate units.
  static const double centerSnapThreshold = 0.03;

  /// Standard-angle rotation snap threshold in degrees.
  static const double angleSnapThresholdDeg = 3.0;

  @override
  State<PreviewTransformHandleOverlay> createState() =>
      _PreviewTransformHandleOverlayState();
}

class _TransformValues {
  const _TransformValues({
    this.tx = 0.0,
    this.ty = 0.0,
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    this.rotationDeg = 0.0,
  });

  final double tx;
  final double ty;
  final double scaleX;
  final double scaleY;
  final double rotationDeg;

  _TransformValues copyWith({
    double? tx,
    double? ty,
    double? scaleX,
    double? scaleY,
    double? rotationDeg,
  }) {
    return _TransformValues(
      tx: tx ?? this.tx,
      ty: ty ?? this.ty,
      scaleX: scaleX ?? this.scaleX,
      scaleY: scaleY ?? this.scaleY,
      rotationDeg: rotationDeg ?? this.rotationDeg,
    );
  }
}

class _PreviewTransformHandleOverlayState
    extends State<PreviewTransformHandleOverlay> {
  bool _dragging = false;
  _TransformValues _draft = const _TransformValues();
  InspectorEditOutcome? _errorOutcome;

  bool _snapEnabled = true;
  bool _lockAspect = true;
  bool _snappedCenterX = false;
  bool _snappedCenterY = false;
  double? _snappedAngleDeg;
  // Accumulate pointer movement independently of the snapped preview so small
  // successive deltas can move the clip out of a snap zone.
  _TransformValues _rawDrag = const _TransformValues();
  final FocusNode _focusNode = FocusNode(
    debugLabel: 'preview-transform-keyboard-focus',
  );

  static const List<double> _standardAnglesDeg = <double>[
    0.0,
    45.0,
    90.0,
    135.0,
    180.0,
    -45.0,
    -90.0,
    -135.0,
    -180.0,
  ];

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _clearSnapState() {
    _snappedCenterX = false;
    _snappedCenterY = false;
    _snappedAngleDeg = null;
  }

  /// Snaps [value] to 0 when snapping is on and |value| <= 0.03.
  (double, bool) _applyPositionSnap(double value) {
    if (_snapEnabled &&
        value.abs() <= PreviewTransformHandleOverlay.centerSnapThreshold) {
      return (0.0, true);
    }
    return (value, false);
  }

  /// Snaps [deg] to the nearest standard angle within ±3°.
  (double, double?) _applyRotationSnap(double deg) {
    if (!_snapEnabled) return (deg, null);
    double? best;
    var bestDist = double.infinity;
    for (final target in _standardAnglesDeg) {
      final dist = (deg - target).abs();
      if (dist <= PreviewTransformHandleOverlay.angleSnapThresholdDeg &&
          dist < bestDist) {
        best = target;
        bestDist = dist;
      }
    }
    if (best == null) return (deg, null);
    return (best, best);
  }

  String? _snapBadgeText(PreviewWorkbench4BarsI18n i18n) {
    final angle = _snappedAngleDeg;
    if (angle != null) {
      final shown = angle == angle.roundToDouble()
          ? angle.round().toString()
          : angle.toStringAsFixed(1);
      return i18n.snapAngleBadge(shown);
    }
    if (_snappedCenterX || _snappedCenterY) {
      return i18n.snapCenterBadge(x: _snappedCenterX, y: _snappedCenterY);
    }
    return null;
  }

  KeyEventResult _handleKeyEvent(String clipId, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    var dx = 0.0;
    var dy = 0.0;
    if (key == LogicalKeyboardKey.arrowLeft) {
      dx = -1.0;
    } else if (key == LogicalKeyboardKey.arrowRight) {
      dx = 1.0;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      dy = -1.0;
    } else if (key == LogicalKeyboardKey.arrowDown) {
      dy = 1.0;
    } else {
      return KeyEventResult.ignored;
    }
    final step = HardwareKeyboard.instance.isShiftPressed ? 0.05 : 0.01;
    final current = _readDocumentTransform(clipId);
    _commitTransform(
      clipId,
      current.copyWith(
        tx: (current.tx + dx * step).clamp(-2.0, 2.0).toDouble(),
        ty: (current.ty + dy * step).clamp(-2.0, 2.0).toDouble(),
      ),
    );
    return KeyEventResult.handled;
  }

  _TransformValues _readDocumentTransform(String clipId) {
    try {
      final json = widget.controller.nleDocument.toJson();
      final effects = (json['effects'] as List? ?? const []).cast<Map>();
      for (final e in effects) {
        final owner = e['owner'];
        if (e['type'] == 'transform2d' &&
            e['enabled'] == true &&
            owner is Map &&
            owner['kind'] == 'clip' &&
            owner['id'] == clipId) {
          final params = e['parameters'] as Map? ?? const {};
          return _TransformValues(
            tx: ((params['translateX'] as num?) ?? 0.0).toDouble(),
            ty: ((params['translateY'] as num?) ?? 0.0).toDouble(),
            scaleX: ((params['scaleX'] as num?) ?? 1.0).toDouble(),
            scaleY: ((params['scaleY'] as num?) ?? 1.0).toDouble(),
            rotationDeg: ((params['rotationDeg'] as num?) ?? 0.0).toDouble(),
          );
        }
      }
    } catch (_) {
      // Fall back to identity if document is unbound or unreadable.
    }
    return const _TransformValues();
  }

  double _normalizeDeg(double deg) {
    var d = deg % 360.0;
    if (d > 180.0) d -= 360.0;
    if (d < -180.0) d += 360.0;
    return d;
  }

  void _commitTransform(String clipId, _TransformValues target) {
    final outcome = widget.controller.applyInspectorClipTransform(
      clipId,
      translateX: target.tx.clamp(-2.0, 2.0).toDouble(),
      translateY: target.ty.clamp(-2.0, 2.0).toDouble(),
      scaleX: target.scaleX.clamp(0.1, 4.0).toDouble(),
      scaleY: target.scaleY.clamp(0.1, 4.0).toDouble(),
      rotationDeg: _normalizeDeg(target.rotationDeg),
    );
    setState(() {
      _dragging = false;
      _clearSnapState();
      if (outcome.ok) {
        _errorOutcome = null;
      } else {
        _errorOutcome = outcome;
        _draft = _readDocumentTransform(clipId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return ListenableBuilder(
      listenable: widget.controller.session,
      builder: (context, _) {
        final clipId = widget.controller.session.selected.firstOrNull?.id;
        if (!widget.enabled || clipId == null) {
          return widget.child;
        }
        final active = _dragging ? _draft : _readDocumentTransform(clipId);

        return Focus(
          key: PreviewTransformHandleOverlay.keyboardFocusKey,
          focusNode: _focusNode,
          onKeyEvent: (node, event) => _handleKeyEvent(clipId, event),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              widget.child,
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width =
                        constraints.maxWidth.isFinite &&
                            constraints.maxWidth > 0
                        ? constraints.maxWidth
                        : 320.0;
                    final height =
                        constraints.maxHeight.isFinite &&
                            constraints.maxHeight > 0
                        ? constraints.maxHeight
                        : 180.0;

                    final visualScale = active.scaleX
                        .clamp(0.45, 1.35)
                        .toDouble();
                    final boxW = (width * 0.52 * visualScale)
                        .clamp(96.0, math.max(96.0, width - 48.0))
                        .toDouble();
                    final boxH = (height * 0.52 * visualScale)
                        .clamp(72.0, math.max(72.0, height - 96.0))
                        .toDouble();
                    final centerX = (width / 2 + active.tx * width * 0.25)
                        .clamp(
                          boxW / 2 + 24.0,
                          math.max(boxW / 2 + 24.0, width - boxW / 2 - 24.0),
                        )
                        .toDouble();
                    final centerY = (height / 2 + active.ty * height * 0.25)
                        .clamp(
                          boxH / 2 + 52.0,
                          math.max(boxH / 2 + 52.0, height - boxH / 2 - 24.0),
                        )
                        .toDouble();
                    final left = centerX - boxW / 2;
                    final top = centerY - boxH / 2;

                    Widget cornerHandle({
                      required Key key,
                      required double x,
                      required double y,
                      required double signX,
                      required double signY,
                    }) {
                      return Positioned(
                        key: ValueKey<Key>(key),
                        left: x - 24.0,
                        top: y - 24.0,
                        width: 48.0,
                        height: 48.0,
                        child: GestureDetector(
                          key: key,
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (_) {
                            setState(() {
                              _dragging = true;
                              _draft = _readDocumentTransform(clipId);
                              _errorOutcome = null;
                            });
                          },
                          onPanUpdate: (details) {
                            final denom = math.max(
                              120.0,
                              math.min(width, height),
                            );
                            if (_lockAspect) {
                              final deltaRatio =
                                  (details.delta.dx * signX +
                                      details.delta.dy * signY) /
                                  denom;
                              final nextScale = (_draft.scaleX + deltaRatio)
                                  .clamp(0.1, 4.0)
                                  .toDouble();
                              setState(() {
                                _draft = _draft.copyWith(
                                  scaleX: nextScale,
                                  scaleY: nextScale,
                                );
                              });
                            } else {
                              final nextX =
                                  (_draft.scaleX +
                                          details.delta.dx * signX / denom)
                                      .clamp(0.1, 4.0)
                                      .toDouble();
                              final nextY =
                                  (_draft.scaleY +
                                          details.delta.dy * signY / denom)
                                      .clamp(0.1, 4.0)
                                      .toDouble();
                              setState(() {
                                _draft = _draft.copyWith(
                                  scaleX: nextX,
                                  scaleY: nextY,
                                );
                              });
                            }
                          },
                          onPanEnd: (_) => _commitTransform(clipId, _draft),
                          child: Center(
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Color(palette.accent),
                                border: Border.all(
                                  color: Color(palette.onAccent),
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final i18n = PreviewWorkbench4BarsI18n.of(context);
                    final badgeText = _dragging ? _snapBadgeText(i18n) : null;

                    Widget hudButton({
                      required Key key,
                      required String label,
                      required String tooltip,
                      required VoidCallback onPressed,
                      bool? toggled,
                    }) {
                      return MergeSemantics(
                        child: Semantics(
                          button: true,
                          enabled: true,
                          toggled: toggled,
                          label: tooltip,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            child: TextButton(
                              key: key,
                              onPressed: onPressed,
                              style: TextButton.styleFrom(
                                foregroundColor: Color(
                                  toggled == false
                                      ? palette.textSecondary
                                      : palette.accent,
                                ),
                                minimumSize: const Size(48, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                              child: Text(label),
                            ),
                          ),
                        ),
                      );
                    }

                    Widget edgeHandle({
                      required Key key,
                      required double x,
                      required double y,
                      required bool horizontal,
                      required double sign,
                    }) {
                      return Positioned(
                        key: ValueKey<Key>(key),
                        left: x - 24.0,
                        top: y - 24.0,
                        width: 48.0,
                        height: 48.0,
                        child: GestureDetector(
                          key: key,
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (_) {
                            setState(() {
                              _dragging = true;
                              _draft = _readDocumentTransform(clipId);
                              _errorOutcome = null;
                            });
                          },
                          onPanUpdate: (details) {
                            final denom = math.max(
                              120.0,
                              math.min(width, height),
                            );
                            setState(() {
                              if (horizontal) {
                                final next =
                                    (_draft.scaleX +
                                            details.delta.dx * sign / denom)
                                        .clamp(0.1, 4.0)
                                        .toDouble();
                                _draft = _draft.copyWith(scaleX: next);
                              } else {
                                final next =
                                    (_draft.scaleY +
                                            details.delta.dy * sign / denom)
                                        .clamp(0.1, 4.0)
                                        .toDouble();
                                _draft = _draft.copyWith(scaleY: next);
                              }
                            });
                          },
                          onPanEnd: (_) => _commitTransform(clipId, _draft),
                          child: Center(
                            child: Container(
                              width: horizontal ? 8 : 18,
                              height: horizontal ? 18 : 8,
                              decoration: BoxDecoration(
                                color: Color(palette.accent),
                                border: Border.all(
                                  color: Color(palette.onAccent),
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Live center snap guide lines (vertical = center X,
                        // horizontal = center Y), shown only while dragging.
                        if (_dragging && _snappedCenterX)
                          Positioned.fill(
                            key: const ValueKey<String>(
                              'preview-transform-guide-x-layer',
                            ),
                            child: IgnorePointer(
                              child: CustomPaint(
                                key: PreviewTransformHandleOverlay
                                    .guideCenterXKey,
                                painter: _SnapGuidesPainter(
                                  vertical: true,
                                  horizontal: false,
                                  color: Color(palette.focusRing),
                                ),
                              ),
                            ),
                          ),
                        if (_dragging && _snappedCenterY)
                          Positioned.fill(
                            key: const ValueKey<String>(
                              'preview-transform-guide-y-layer',
                            ),
                            child: IgnorePointer(
                              child: CustomPaint(
                                key: PreviewTransformHandleOverlay
                                    .guideCenterYKey,
                                painter: _SnapGuidesPainter(
                                  vertical: false,
                                  horizontal: true,
                                  color: Color(palette.focusRing),
                                ),
                              ),
                            ),
                          ),
                        // Selection box + drag-to-translate body
                        Positioned(
                          key: const ValueKey<String>(
                            'preview-transform-body-layer',
                          ),
                          left: left,
                          top: top,
                          width: boxW,
                          height: boxH,
                          child: GestureDetector(
                            key: const Key('preview-transform-drag-body'),
                            behavior: HitTestBehavior.opaque,
                            onTap: _focusNode.requestFocus,
                            onDoubleTap: () => _commitTransform(
                              clipId,
                              const _TransformValues(),
                            ),
                            onPanStart: (_) {
                              setState(() {
                                _dragging = true;
                                _draft = _readDocumentTransform(clipId);
                                _rawDrag = _draft;
                                _errorOutcome = null;
                                _clearSnapState();
                              });
                            },
                            onPanUpdate: (details) {
                              final rawTx =
                                  (_rawDrag.tx +
                                          details.delta.dx /
                                              math.max(1.0, width))
                                      .clamp(-2.0, 2.0)
                                      .toDouble();
                              final rawTy =
                                  (_rawDrag.ty +
                                          details.delta.dy /
                                              math.max(1.0, height))
                                      .clamp(-2.0, 2.0)
                                      .toDouble();
                              final (nextTx, snapX) = _applyPositionSnap(rawTx);
                              final (nextTy, snapY) = _applyPositionSnap(rawTy);
                              _rawDrag = _rawDrag.copyWith(
                                tx: rawTx,
                                ty: rawTy,
                              );
                              setState(() {
                                _draft = _draft.copyWith(
                                  tx: nextTx,
                                  ty: nextTy,
                                );
                                _snappedCenterX = snapX;
                                _snappedCenterY = snapY;
                                _snappedAngleDeg = null;
                              });
                            },
                            onPanEnd: (_) => _commitTransform(clipId, _draft),
                            child: Container(
                              key: const Key('preview-transform-selection-box'),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Color(palette.accent),
                                  width: 1.5,
                                ),
                              ),
                              child: Center(
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CustomPaint(
                                    painter: _CrosshairPainter(
                                      color: Color(
                                        palette.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // 4 corner scale handles (>= 48x48dp touch targets)
                        cornerHandle(
                          key: const Key('preview-transform-scale-tl'),
                          x: left,
                          y: top,
                          signX: -1.0,
                          signY: -1.0,
                        ),
                        cornerHandle(
                          key: const Key('preview-transform-scale-tr'),
                          x: left + boxW,
                          y: top,
                          signX: 1.0,
                          signY: -1.0,
                        ),
                        cornerHandle(
                          key: const Key('preview-transform-scale-bl'),
                          x: left,
                          y: top + boxH,
                          signX: -1.0,
                          signY: 1.0,
                        ),
                        cornerHandle(
                          key: const Key('preview-transform-scale-br'),
                          x: left + boxW,
                          y: top + boxH,
                          signX: 1.0,
                          signY: 1.0,
                        ),
                        // Free-scale edge midpoint handles (single axis),
                        // only when aspect lock is off (>= 48x48dp targets).
                        if (!_lockAspect) ...[
                          edgeHandle(
                            key: PreviewTransformHandleOverlay.scaleLeftKey,
                            x: left,
                            y: centerY,
                            horizontal: true,
                            sign: -1.0,
                          ),
                          edgeHandle(
                            key: PreviewTransformHandleOverlay.scaleRightKey,
                            x: left + boxW,
                            y: centerY,
                            horizontal: true,
                            sign: 1.0,
                          ),
                          edgeHandle(
                            key: PreviewTransformHandleOverlay.scaleTopKey,
                            x: centerX,
                            y: top,
                            horizontal: false,
                            sign: -1.0,
                          ),
                          edgeHandle(
                            key: PreviewTransformHandleOverlay.scaleBottomKey,
                            x: centerX,
                            y: top + boxH,
                            horizontal: false,
                            sign: 1.0,
                          ),
                        ],
                        // Top rotate handle (>= 48x48dp touch target)
                        Positioned(
                          key: const ValueKey<String>(
                            'preview-transform-rotate-layer',
                          ),
                          left: centerX - 24.0,
                          top: math.max(0.0, top - 48.0),
                          width: 48.0,
                          height: 48.0,
                          child: GestureDetector(
                            key: const Key('preview-transform-rotate-handle'),
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (_) {
                              setState(() {
                                _dragging = true;
                                _draft = _readDocumentTransform(clipId);
                                _rawDrag = _draft;
                                _errorOutcome = null;
                              });
                            },
                            onPanUpdate: (details) {
                              final deltaDeg = details.delta.dx * 0.6;
                              final raw = _normalizeDeg(
                                _rawDrag.rotationDeg + deltaDeg,
                              );
                              final (snapped, target) = _applyRotationSnap(raw);
                              _rawDrag = _rawDrag.copyWith(rotationDeg: raw);
                              setState(() {
                                _draft = _draft.copyWith(rotationDeg: snapped);
                                _snappedAngleDeg = target;
                                _snappedCenterX = false;
                                _snappedCenterY = false;
                              });
                            },
                            onPanEnd: (_) => _commitTransform(clipId, _draft),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: Color(palette.accent),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Color(
                                        palette.onAccent,
                                      ),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.rotate_right,
                                    size: 14,
                                    color: Color(palette.onAccent),
                                  ),
                                ),
                                Container(
                                  width: 1.5,
                                  height: 10,
                                  color: Color(palette.accent),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Top-left inline HUD bar: responsive Wrap with reset,
                        // snap toggle, 90° rotate, aspect lock & snap badge.
                        Positioned(
                          key: const ValueKey<String>(
                            'preview-transform-hud-layer',
                          ),
                          left: 8,
                          top: 4,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: math.max(120.0, width - 16.0),
                            ),
                            child: Material(
                              key: const Key('preview-transform-hud'),
                              color: Color(
                                palette.surfaceRaised,
                              ),
                              clipBehavior: Clip.antiAlias,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  EditingBayTokens.cardRadius,
                                ),
                                side: BorderSide(
                                  color: Color(palette.hairline),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 4,
                                  runSpacing: 2,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        i18n.transformHudReadout(
                                          tx: active.tx,
                                          ty: active.ty,
                                          scaleX: active.scaleX,
                                          scaleY: active.scaleY,
                                          rotationDeg: active.rotationDeg,
                                        ),
                                        style: TextStyle(
                                          color: Color(
                                            palette.textPrimary,
                                          ),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    MergeSemantics(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: 48,
                                          minHeight: 48,
                                        ),
                                        child: TextButton(
                                          key: const Key(
                                            'preview-transform-reset-btn',
                                          ),
                                          onPressed: () => _commitTransform(
                                            clipId,
                                            const _TransformValues(),
                                          ),
                                          style: TextButton.styleFrom(
                                            foregroundColor: Color(
                                              palette.accent,
                                            ),
                                            minimumSize: const Size(48, 48),
                                          ),
                                          child: Text(i18n.transformResetButton()),
                                        ),
                                      ),
                                    ),
                                    hudButton(
                                      key: PreviewTransformHandleOverlay
                                          .snapToggleButtonKey,
                                      label: i18n.transformSnapButton(),
                                      tooltip: i18n.transformSnapTooltip(_snapEnabled),
                                      toggled: _snapEnabled,
                                      onPressed: () => setState(() {
                                        _snapEnabled = !_snapEnabled;
                                        _clearSnapState();
                                      }),
                                    ),
                                    hudButton(
                                      key: PreviewTransformHandleOverlay
                                          .rotate90ButtonKey,
                                      label: '90°',
                                      tooltip: i18n.transformRotate90Tooltip(),
                                      onPressed: () {
                                        final current = _readDocumentTransform(
                                          clipId,
                                        );
                                        _commitTransform(
                                          clipId,
                                          current.copyWith(
                                            rotationDeg: _normalizeDeg(
                                              current.rotationDeg + 90.0,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    hudButton(
                                      key: PreviewTransformHandleOverlay
                                          .aspectLockButtonKey,
                                      label: i18n.transformAspectButton(_lockAspect),
                                      tooltip: i18n.transformAspectTooltip(_lockAspect),
                                      toggled: _lockAspect,
                                      onPressed: () => setState(() {
                                        _lockAspect = !_lockAspect;
                                      }),
                                    ),
                                    if (badgeText != null)
                                      Semantics(
                                        liveRegion: true,
                                        child: Container(
                                          key: PreviewTransformHandleOverlay
                                              .snapBadgeKey,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Color(
                                              palette.surface,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              EditingBayTokens.cardRadius,
                                            ),
                                            border: Border.all(
                                              color: Color(
                                                palette.accent,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            badgeText,
                                            style: TextStyle(
                                              color: Color(
                                                palette.accent,
                                              ),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 4,
                          left: 8,
                          child: IgnorePointer(
                            child: Directionality(
                              key: const Key('a50_preview_transform_technical_ltr'),
                              textDirection: TextDirection.ltr,
                              child: Text(
                                'x/y · scale · deg',
                                style: TextStyle(
                                  color: Color(palette.textSecondary),
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Inline fail-closed error bar
                        if (_errorOutcome != null)
                          Positioned(
                            key: const ValueKey<String>(
                              'preview-transform-error-layer',
                            ),
                            left: 8,
                            right: 8,
                            bottom: 6,
                            child: Semantics(
                              liveRegion: true,
                              child: Container(
                                key: const Key('preview-transform-error'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Color(palette.surface),
                                  borderRadius: BorderRadius.circular(
                                    EditingBayTokens.cardRadius,
                                  ),
                                  border: Border.all(
                                    color: Color(
                                      palette.statusError,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  i18n.localizeTransformRefusal(
                                    code: _errorOutcome!.code,
                                    rawMessage: _errorOutcome!.message,
                                  ),
                                  style: TextStyle(
                                    color: Color(palette.statusError),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CrosshairPainter extends CustomPainter {
  const _CrosshairPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawLine(Offset(0, cy), Offset(size.width, cy), paint);
    canvas.drawLine(Offset(cx, 0), Offset(cx, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant _CrosshairPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SnapGuidesPainter extends CustomPainter {
  const _SnapGuidesPainter({
    required this.vertical,
    required this.horizontal,
    required this.color,
  });

  final bool vertical;
  final bool horizontal;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;
    if (vertical) {
      final cx = size.width / 2;
      canvas.drawLine(Offset(cx, 0), Offset(cx, size.height), paint);
    }
    if (horizontal) {
      final cy = size.height / 2;
      canvas.drawLine(Offset(0, cy), Offset(size.width, cy), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnapGuidesPainter oldDelegate) =>
      oldDelegate.vertical != vertical ||
      oldDelegate.horizontal != horizontal ||
      oldDelegate.color != color;
}
