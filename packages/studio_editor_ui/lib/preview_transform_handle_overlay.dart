// P1-2 UI Batch 29 (2026-12-19):
// Direct-manipulation preview canvas transform overlay (selection box, drag to
// translate, 4 corner scale handles, top rotate handle, inline HUD & reset).
// Pure Flutter/Dart, EditingBayTokens, >= 48x48dp touch
// targets, zero modal popups, single-gesture reversible doc.SetClipTransform.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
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
  String? _error;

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
      if (outcome.ok) {
        _error = null;
      } else {
        _error = outcome.message;
        _draft = _readDocumentTransform(clipId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller.session,
      builder: (context, _) {
        final clipId = widget.controller.session.selected.firstOrNull?.id;
        if (!widget.enabled || clipId == null) {
          return widget.child;
        }
        final active = _dragging ? _draft : _readDocumentTransform(clipId);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            widget.child,
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth.isFinite &&
                          constraints.maxWidth > 0
                      ? constraints.maxWidth
                      : 320.0;
                  final height = constraints.maxHeight.isFinite &&
                          constraints.maxHeight > 0
                      ? constraints.maxHeight
                      : 180.0;

                  final visualScale = active.scaleX.clamp(0.45, 1.35).toDouble();
                  final boxW = (width * 0.52 * visualScale).clamp(
                    96.0,
                    math.max(96.0, width - 48.0),
                  ).toDouble();
                  final boxH = (height * 0.52 * visualScale).clamp(
                    72.0,
                    math.max(72.0, height - 96.0),
                  ).toDouble();
                  final centerX = (width / 2 + active.tx * width * 0.25).clamp(
                    boxW / 2 + 24.0,
                    math.max(boxW / 2 + 24.0, width - boxW / 2 - 24.0),
                  ).toDouble();
                  final centerY = (height / 2 + active.ty * height * 0.25).clamp(
                    boxH / 2 + 52.0,
                    math.max(boxH / 2 + 52.0, height - boxH / 2 - 24.0),
                  ).toDouble();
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
                            _error = null;
                          });
                        },
                        onPanUpdate: (details) {
                          final deltaRatio = (details.delta.dx * signX +
                                  details.delta.dy * signY) /
                              math.max(120.0, math.min(width, height));
                          final nextScale =
                              (_draft.scaleX + deltaRatio).clamp(0.1, 4.0).toDouble();
                          setState(() {
                            _draft = _draft.copyWith(
                              scaleX: nextScale,
                              scaleY: nextScale,
                            );
                          });
                        },
                        onPanEnd: (_) => _commitTransform(clipId, _draft),
                        child: Center(
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: const Color(EditingBayTokens.accent),
                              border: Border.all(
                                color: const Color(EditingBayTokens.onAccent),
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
                      // Selection box + drag-to-translate body
                      Positioned(
                        left: left,
                        top: top,
                        width: boxW,
                        height: boxH,
                        child: GestureDetector(
                          key: const Key('preview-transform-drag-body'),
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (_) {
                            setState(() {
                              _dragging = true;
                              _draft = _readDocumentTransform(clipId);
                              _error = null;
                            });
                          },
                          onPanUpdate: (details) {
                            final nextTx = (_draft.tx +
                                    details.delta.dx / math.max(1.0, width))
                                .clamp(-2.0, 2.0).toDouble();
                            final nextTy = (_draft.ty +
                                    details.delta.dy / math.max(1.0, height))
                                .clamp(-2.0, 2.0).toDouble();
                            setState(() {
                              _draft = _draft.copyWith(tx: nextTx, ty: nextTy);
                            });
                          },
                          onPanEnd: (_) => _commitTransform(clipId, _draft),
                          child: Container(
                            key: const Key('preview-transform-selection-box'),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: const Color(EditingBayTokens.accent),
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CustomPaint(
                                  painter: _CrosshairPainter(
                                    color: const Color(EditingBayTokens.accent),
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
                      // Top rotate handle (>= 48x48dp touch target)
                      Positioned(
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
                              _error = null;
                            });
                          },
                          onPanUpdate: (details) {
                            final deltaDeg = details.delta.dx * 0.6;
                            setState(() {
                              _draft = _draft.copyWith(
                                rotationDeg: _normalizeDeg(
                                  _draft.rotationDeg + deltaDeg,
                                ),
                              );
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
                                  color: const Color(EditingBayTokens.accent),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color:
                                        const Color(EditingBayTokens.onAccent),
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.rotate_right,
                                  size: 14,
                                  color: Color(EditingBayTokens.onAccent),
                                ),
                              ),
                              Container(
                                width: 1.5,
                                height: 10,
                                color: const Color(EditingBayTokens.accent),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Top-left inline HUD bar + reset button (>= 48x48dp)
                      Positioned(
                        left: 8,
                        top: 4,
                        child: Container(
                          key: const Key('preview-transform-hud'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(EditingBayTokens.surfaceRaised),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            border: Border.all(
                              color: const Color(EditingBayTokens.hairline),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'X ${active.tx.toStringAsFixed(2)}  '
                                'Y ${active.ty.toStringAsFixed(2)}  '
                                '缩放 ${(active.scaleX * 100).round()}%  '
                                '旋转 ${active.rotationDeg.round()}°',
                                style: const TextStyle(
                                  color: Color(EditingBayTokens.textPrimary),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 6),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                child: TextButton(
                                  key: const Key('preview-transform-reset-btn'),
                                  onPressed: () => _commitTransform(
                                    clipId,
                                    const _TransformValues(),
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(
                                      EditingBayTokens.accent,
                                    ),
                                    minimumSize: const Size(48, 48),
                                  ),
                                  child: const Text('复位'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Inline fail-closed error bar
                      if (_error != null)
                        Positioned(
                          left: 8,
                          right: 8,
                          bottom: 6,
                          child: Container(
                            key: const Key('preview-transform-error'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(EditingBayTokens.surface),
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                              border: Border.all(
                                color:
                                    const Color(EditingBayTokens.statusError),
                              ),
                            ),
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: Color(EditingBayTokens.statusError),
                                fontSize: 12,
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
