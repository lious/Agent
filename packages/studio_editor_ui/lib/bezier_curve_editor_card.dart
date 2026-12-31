/// Standalone Web-safe curve authoring; does not widen legacy renderer admission.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/shell_hwcodec_bezier_dip_4panels_i18n.dart';
import 'workbench_editing_bay_theme.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';

class BezierCurveEditorCard extends StatefulWidget {
  const BezierCurveEditorCard({super.key, required this.track, this.onChanged});
  final KeyframeTrack track;

  /// One callback per committed gesture, preset or numeric edit; never per tick.
  final ValueChanged<KeyframeTrack>? onChanged;
  @override
  State<BezierCurveEditorCard> createState() => _BezierCurveEditorCardState();
}

class _BezierCurveEditorCardState extends State<BezierCurveEditorCard> {
  late KeyframeTrack _track = widget.track;
  KeyframeTrack? _preview;
  final _undo = <KeyframeTrack>[], _redo = <KeyframeTrack>[];
  int _selected = 0;
  bool _speed = false;
  bool _gestureCancelled = false;
  bool _hasValidationError = false;
  @override
  void didUpdateWidget(covariant BezierCurveEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.track, widget.track) &&
        !identical(widget.track, _track)) {
      _track = widget.track;
      _preview = null;
      _undo.clear();
      _redo.clear();
      _selected = 0;
    }
  }

  void _commit(KeyframeTrack next) {
    setState(() {
      _undo.add(_track);
      _redo.clear();
      _track = next;
      _preview = null;
      _hasValidationError = false;
    });
    widget.onChanged?.call(next);
  }

  void _history(bool redo) {
    final from = redo ? _redo : _undo, to = redo ? _undo : _redo;
    if (from.isEmpty) return;
    setState(() {
      to.add(_track);
      _track = from.removeLast();
      _preview = null;
      _hasValidationError = false;
    });
    widget.onChanged?.call(_track);
  }

  void _numeric(String text, KeyframeTrack Function(double) change) {
    final value = double.tryParse(text);
    try {
      if (value == null || !value.isFinite) throw ArgumentError('finite number required');
      _commit(change(value));
    } on ArgumentError catch (_) {
      setState(() => _hasValidationError = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i18n = ShellHwcodecBezierDip4PanelsI18n.of(context);
    final track = _preview ?? _track, keys = track.keys;
    final segment = math.min(_selected, math.max(0, keys.length - 2));
    final a = keys[segment], b = keys.length > 1 ? keys[segment + 1] : a;
    final curve = CubicBezierEasing.preset(a.preset);
    final out = a.outHandle ?? curve.outHandle,
        inc = b.inHandle ?? curve.inHandle;
    final scheme = Theme.of(context).colorScheme;
    KeyframeTrack handle(bool incoming, double x, double y) {
      final h = BezierHandle(x, y);
      var next = _track.replaceKey(
        segment,
        _track.keys[segment].copyWith(
          interpolation: KeyframeInterpolation.bezier,
        ),
      );
      return incoming
          ? next.replaceKey(
              segment + 1,
              next.keys[segment + 1].copyWith(inHandle: h),
            )
          : next.replaceKey(segment, next.keys[segment].copyWith(outHandle: h));
    }

    Widget field(
      String label,
      double value,
      KeyframeTrack Function(double) change,
    ) => SizedBox(
      width: 120,
      child: TextFormField(
        key: ValueKey('$label:$value'),
        initialValue: value.toStringAsFixed(3),
        decoration: InputDecoration(labelText: label),
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        onFieldSubmitted: (v) => _numeric(v, change),
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  i18n.bezierCardTitle(track.property),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Directionality(
                  key: const Key('x53_bezier_curve_technical_ltr'),
                  textDirection: TextDirection.ltr,
                  child: Text(
                    'P1(${(a.outHandle?.x ?? 0.0).toStringAsFixed(2)},${(a.outHandle?.y ?? 0.0).toStringAsFixed(2)}) · P2(${(b.inHandle?.x ?? 0.0).toStringAsFixed(2)},${(b.inHandle?.y ?? 0.0).toStringAsFixed(2)})',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<EasingPreset>(
                  key: const Key('motion-easing-preset'),
                  value: a.preset,
                  items: [
                    for (final p in EasingPreset.values)
                      DropdownMenuItem(value: p, child: Text(p.name)),
                  ],
                  onChanged: keys.length < 2
                      ? null
                      : (p) {
                          if (p == null) return;
                          final c = CubicBezierEasing.preset(p);
                          var next = _track.replaceKey(
                            segment,
                            a.copyWith(
                              interpolation: KeyframeInterpolation.bezier,
                              preset: p,
                              outHandle: c.outHandle,
                            ),
                          );
                          next = next.replaceKey(
                            segment + 1,
                            b.copyWith(inHandle: c.inHandle),
                          );
                          _commit(next);
                        },
                ),
                DropdownButton<KeyframeInterpolation>(
                  key: const Key('motion-interpolation'),
                  value: a.interpolation,
                  items: [
                    for (final p in KeyframeInterpolation.values)
                      DropdownMenuItem(value: p, child: Text(p.name)),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      _commit(
                        _track.replaceKey(
                          segment,
                          a.copyWith(interpolation: v),
                        ),
                      );
                    }
                  },
                ),
                TextButton(
                  key: const Key('motion-speed-toggle'),
                  onPressed: () => setState(() => _speed = !_speed),
                  child: Text(i18n.bezierModeToggleButton(_speed)),
                ),
                IconButton(
                  key: const Key('motion-undo'),
                  tooltip: i18n.bezierUndoTooltip,
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  onPressed: _undo.isEmpty ? null : () => _history(false),
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  key: const Key('motion-redo'),
                  tooltip: i18n.bezierRedoTooltip,
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  onPressed: _redo.isEmpty ? null : () => _history(true),
                  icon: const Icon(Icons.redo),
                ),
              ],
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth, height = 200.0;
                final viewport = MotionCurveViewport(_track, width, height);
                Widget point(
                  String id,
                  Offset center,
                  void Function(Offset) update,
                  VoidCallback? tap,
                ) => Positioned(
                  left: center.dx - 10,
                  top: center.dy - 10,
                  width: 20,
                  height: 20,
                  child: Semantics(
                    label: id,
                    button: true,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.move,
                      child: Listener(
                        onPointerDown: (_) => _gestureCancelled = false,
                        onPointerCancel: (_) {
                          setState(() {
                            _gestureCancelled = true;
                            _preview = null;
                          });
                        },
                        child: GestureDetector(
                          key: Key(id),
                          behavior: HitTestBehavior.opaque,
                          onTap: tap,
                          onPanUpdate: (d) => update(
                            d.localPosition + center - const Offset(10, 10),
                          ),
                          onPanEnd: (_) {
                            if (!_gestureCancelled && _preview != null) {
                              _commit(_preview!);
                            }
                          },
                          onPanCancel: () => setState(() => _preview = null),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: id.contains('node')
                                  ? BoxShape.circle
                                  : BoxShape.rectangle,
                              color: scheme.primary,
                              border: Border.all(
                                color: scheme.onPrimary,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
                return SizedBox(
                  height: height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: Semantics(
                          label: i18n.bezierCanvasSemanticsLabel(_speed),
                          child: CustomPaint(
                            key: const Key('motion-curve-canvas'),
                            painter: MotionCurvePainter(
                              track: track,
                              speed: _speed,
                              color: scheme.primary,
                              axisColor: scheme.outline,
                              viewport: viewport,
                            ),
                          ),
                        ),
                      ),
                      if (!_speed) ...[
                        for (var i = 0; i < keys.length; i++)
                          point(
                            'motion-node-$i',
                            viewport.point(keys[i].time, keys[i].value),
                            (position) {
                              final time = viewport
                                  .time(position.dx)
                                  .clamp(
                                    i == 0 ? 0 : keys[i - 1].time + 1e-5,
                                    i == keys.length - 1
                                        ? math.max(keys.last.time + 1, 1)
                                        : keys[i + 1].time - 1e-5,
                                  );
                              final value = track.schema.constrain(
                                viewport.value(position.dy),
                              );
                              setState(
                                () => _preview = _track.replaceKey(
                                  i,
                                  _track.keys[i].copyWith(
                                    time: time.toDouble(),
                                    value: value,
                                  ),
                                ),
                              );
                            },
                            () => setState(() => _selected = i),
                          ),
                        if (keys.length > 1) ...[
                          point(
                            'motion-out-handle',
                            viewport.point(
                              a.time + out.x * (b.time - a.time),
                              a.value + out.y * (b.value - a.value),
                            ),
                            (p) {
                              if ((b.value - a.value).abs() < 1e-10) return;
                              setState(
                                () => _preview = handle(
                                  false,
                                  ((viewport.time(p.dx) - a.time) /
                                          (b.time - a.time))
                                      .clamp(0.0, 1.0),
                                  (viewport.value(p.dy) - a.value) /
                                      (b.value - a.value),
                                ),
                              );
                            },
                            null,
                          ),
                          point(
                            'motion-in-handle',
                            viewport.point(
                              a.time + inc.x * (b.time - a.time),
                              a.value + inc.y * (b.value - a.value),
                            ),
                            (p) {
                              if ((b.value - a.value).abs() < 1e-10) return;
                              setState(
                                () => _preview = handle(
                                  true,
                                  ((viewport.time(p.dx) - a.time) /
                                          (b.time - a.time))
                                      .clamp(0.0, 1.0),
                                  (viewport.value(p.dy) - a.value) /
                                      (b.value - a.value),
                                ),
                              );
                            },
                            null,
                          ),
                        ],
                      ],
                    ],
                  ),
                );
              },
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                field(
                  i18n.bezierNodeTimeLabel,
                  keys[_selected].time,
                  (v) => _track.replaceKey(
                    _selected,
                    keys[_selected].copyWith(time: v),
                  ),
                ),
                field(
                  i18n.bezierNodeValueLabel,
                  keys[_selected].value,
                  (v) => _track.replaceKey(
                    _selected,
                    keys[_selected].copyWith(value: v),
                  ),
                ),
                if (keys.length > 1) ...[
                  field(i18n.bezierOutHandleX, out.x, (v) => handle(false, v, out.y)),
                  field(i18n.bezierOutHandleY, out.y, (v) => handle(false, out.x, v)),
                  field(i18n.bezierInHandleX, inc.x, (v) => handle(true, v, inc.y)),
                  field(i18n.bezierInHandleY, inc.y, (v) => handle(true, inc.x, v)),
                ],
              ],
            ),
            if (_hasValidationError)
              Text(i18n.bezierValidationError, style: TextStyle(color: scheme.error)),
            Text(
              i18n.bezierFooterHonesty,
            ),
          ],
        ),
      ),
    );
  }
}

class MotionCurveViewport {
  MotionCurveViewport(this.track, this.width, this.height) {
    final values = track.keys.map((k) => k.value),
        low = values.reduce(math.min),
        high = values.reduce(math.max),
        span = math.max(high - low, 1.0);
    minimum = low - span * .75;
    maximum = high + span * .75;
  }
  final KeyframeTrack track;
  final double width, height;
  late final double minimum, maximum;
  double get duration => math.max(track.keys.last.time, 1);
  Offset point(double time, double value) => Offset(
    16 + time / duration * (width - 32),
    16 + (maximum - value) / (maximum - minimum) * (height - 32),
  );
  double time(double x) => (x - 16) / (width - 32) * duration;
  double value(double y) =>
      maximum - (y - 16) / (height - 32) * (maximum - minimum);
}

class MotionCurvePainter extends CustomPainter {
  MotionCurvePainter({
    required this.track,
    required this.speed,
    required this.color,
    required this.axisColor,
    required this.viewport,
  });
  final KeyframeTrack track;
  final bool speed;
  final Color color, axisColor;
  final MotionCurveViewport viewport;
  @override
  void paint(Canvas canvas, Size size) {
    final axis = Paint()
      ..color = axisColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final x = 16 + (size.width - 32) * i / 4;
      canvas.drawLine(Offset(x, 16), Offset(x, size.height - 16), axis);
    }
    const evaluator = KeyframeEvaluator();
    final samples = [
      for (var i = 0; i <= 160; i++)
        speed
            ? evaluator.speed(track, viewport.duration * i / 160)
            : evaluator.evaluate(track, viewport.duration * i / 160),
    ];
    final minSpeed = math.min(0.0, samples.reduce(math.min)),
        maxSpeed = math.max(1.0, samples.reduce(math.max));
    Offset point(int i) => speed
        ? Offset(
            16 + (size.width - 32) * i / 160,
            16 +
                (maxSpeed - samples[i]) /
                    (maxSpeed - minSpeed) *
                    (size.height - 32),
          )
        : viewport.point(viewport.duration * i / 160, samples[i]);
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < samples.length; i++) {
      final p = point(i);
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    if (!speed && track.keys.length > 1) {
      for (var i = 0; i < track.keys.length - 1; i++) {
        final a = track.keys[i],
            b = track.keys[i + 1],
            curve = CubicBezierEasing.preset(a.preset),
            out = a.outHandle ?? curve.outHandle,
            inc = b.inHandle ?? curve.inHandle;
        canvas.drawLine(
          viewport.point(a.time, a.value),
          viewport.point(
            a.time + out.x * (b.time - a.time),
            a.value + out.y * (b.value - a.value),
          ),
          axis,
        );
        canvas.drawLine(
          viewport.point(b.time, b.value),
          viewport.point(
            a.time + inc.x * (b.time - a.time),
            a.value + inc.y * (b.value - a.value),
          ),
          axis,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant MotionCurvePainter oldDelegate) => true;
}
