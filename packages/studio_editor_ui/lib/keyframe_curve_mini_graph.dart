/// Admitted keyframe curve mini-graph and gain meter.
/// This library does not import dart:io. Only hold and linear
/// interpolations are drawn; bezier is refused.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/live_preview_math.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';

class KeyframeCurveMiniGraph extends StatelessWidget {
  const KeyframeCurveMiniGraph({
    super.key,
    required this.marks,
    required this.channel,
    required this.playheadSeconds,
    required this.startSeconds,
    required this.endSeconds,
    required this.currentValue,
    this.transformParam,
    this.height = 96,
  });

  final List<AdmittedKeyframeMark> marks;
  final AdmittedKeyframeChannel channel;
  final Transform2dParam? transformParam;
  final double playheadSeconds, startSeconds, endSeconds, currentValue;
  final double height;

  static (double, double) rangeFor(
    AdmittedKeyframeChannel channel, {
    Transform2dParam? param,
  }) {
    return switch (channel) {
      AdmittedKeyframeChannel.opacity => (0.0, 1.0),
      AdmittedKeyframeChannel.gain => (-24.0, 12.0),
      AdmittedKeyframeChannel.transform2d => (
        (param ?? Transform2dParam.scaleX).min,
        (param ?? Transform2dParam.scaleX).max,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = [
      for (final mark in marks)
        if (mark.channel == channel &&
            (channel != AdmittedKeyframeChannel.transform2d ||
                mark.resolvedTransformParam ==
                    (transformParam ?? Transform2dParam.scaleX)))
          mark,
    ];
    final range = rangeFor(channel, param: transformParam);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          key: const Key('keyframe-curve-mini-graph'),
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: KeyframeCurvePainter(
            palette: EditingBayPalette.of(context),
              marks: filtered,
              startSeconds: startSeconds,
              endSeconds: endSeconds,
              playheadSeconds: playheadSeconds,
              minValue: range.$1,
              maxValue: range.$2,
              currentValue: currentValue,
              color: Color(MotionLanguageLegend.colorForChannel(channel)),
              shape: MotionLanguageLegend.shapeForChannel(channel),
              axis: theme.colorScheme.outline,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Text(
            _readout(filtered, range),
            key: const Key('keyframe-curve-readout'),
            style: theme.textTheme.labelLarge,
          ),
        ),
      ],
    );
  }

  String _readout(List<AdmittedKeyframeMark> filtered, (double, double) range) {
    final label = channel == AdmittedKeyframeChannel.transform2d
        ? (transformParam ?? Transform2dParam.scaleX).label
        : channel.label;
    final suffix = filtered.isEmpty
        ? 'default, range ${range.$1.toStringAsFixed(2)}..${range.$2.toStringAsFixed(2)}'
        : '${filtered.length} keys, range ${range.$1.toStringAsFixed(2)}..${range.$2.toStringAsFixed(2)}';
    return '$label @ ${playheadSeconds.toStringAsFixed(2)}s = '
        '${currentValue.toStringAsFixed(3)} · $suffix';
  }
}

class KeyframeCurvePainter extends CustomPainter {
  KeyframeCurvePainter({
    required this.marks,
    required this.startSeconds,
    required this.endSeconds,
    required this.playheadSeconds,
    required this.minValue,
    required this.maxValue,
    required this.currentValue,
    required this.color,
    required this.shape,
    required this.axis,
    this.palette,
  });

  final List<AdmittedKeyframeMark> marks;
  final double startSeconds, endSeconds, playheadSeconds;
  final double minValue, maxValue, currentValue;
  final Color color, axis;
  final String shape;
  final EditingBayPalette? palette;

  double _x(double time, Size size) {
    final span = endSeconds - startSeconds;
    if (span <= 0) return 0;
    return ((time - startSeconds) / span).clamp(0.0, 1.0) * size.width;
  }

  double _y(double value, Size size) {
    final span = maxValue - minValue;
    if (span == 0) return size.height / 2;
    final t = ((value - minValue) / span).clamp(0.0, 1.0);
    return size.height - t * size.height;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final resolvedPalette =
        palette ??
        EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
    final grid = Paint()
      ..color = axis.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color(resolvedPalette.canvas).withValues(alpha: 0.35),
    );
    for (var i = 1; i < 4; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final keys = [...marks]
      ..sort((a, b) => a.timeSeconds.compareTo(b.timeSeconds));
    if (keys.isNotEmpty) {
      final line = Paint()
        ..color = color
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      final path = Path();
      double sample(double t) => interpolateAdmittedKeyframes(
        marks: keys,
        timeSeconds: t,
        defaultValue: keys.first.value,
      );
      const steps = 64;
      for (var i = 0; i <= steps; i++) {
        final t =
            startSeconds + (endSeconds - startSeconds) * (i / steps);
        final p = Offset(_x(t, size), _y(sample(t), size));
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(path, line);
    }
    final markPaint = Paint()..color = color;
    const r = 5.0;
    for (final mark in keys) {
      final c = Offset(_x(mark.timeSeconds, size), _y(mark.value, size));
      switch (shape) {
        case 'diamond':
          final path = Path()
            ..moveTo(c.dx, c.dy - r)
            ..lineTo(c.dx + r, c.dy)
            ..lineTo(c.dx, c.dy + r)
            ..lineTo(c.dx - r, c.dy)
            ..close();
          canvas.drawPath(path, markPaint);
        case 'square':
          canvas.drawRect(
            Rect.fromCenter(center: c, width: r * 2, height: r * 2),
            markPaint,
          );
        case 'triangle':
          final path = Path()
            ..moveTo(c.dx, c.dy - r)
            ..lineTo(c.dx + r, c.dy + r)
            ..lineTo(c.dx - r, c.dy + r)
            ..close();
          canvas.drawPath(path, markPaint);
      }
    }
    final playX = _x(playheadSeconds, size);
    canvas.drawLine(
      Offset(playX, 0),
      Offset(playX, size.height),
      Paint()
        ..color = Color(resolvedPalette.statusError)
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(
      Offset(playX, _y(currentValue, size)),
      3.5,
      Paint()..color = Color(resolvedPalette.statusError),
    );
  }

  @override
  bool shouldRepaint(covariant KeyframeCurvePainter oldDelegate) =>
      oldDelegate.marks != marks ||
      oldDelegate.playheadSeconds != playheadSeconds ||
      oldDelegate.currentValue != currentValue ||
      oldDelegate.startSeconds != startSeconds ||
      oldDelegate.endSeconds != endSeconds;
}

class LiveGainMeter extends StatelessWidget {
  const LiveGainMeter({super.key, required this.gainDb});

  final double gainDb;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final t = ((gainDb + 24) / 36).clamp(0.0, 1.0).toDouble();
    return Semantics(
      label: 'Live gain ${gainDb.toStringAsFixed(1)} dB',
      child: SizedBox(
        key: const Key('live-gain-meter'),
        width: 16,
        child: Column(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: t,
                  widthFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(palette.statusWarn),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
            Text(
              '${gainDb.toStringAsFixed(1)} dB',
              key: const Key('live-gain-meter-label'),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class KeyframeCurveInspector extends StatelessWidget {
  const KeyframeCurveInspector({super.key, required this.controller});

  final StudioWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final frame = controller.evaluatedFrame;
    final clip = controller.selectedClip;
    final marks = [
      if (clip != null) ...clip.keyframes,
      for (final track in controller.tracks)
        if (track.kind == WorkbenchTrackKind.audio)
          for (final item in track.clips)
            if (item.containsFrame(controller.playheadFrame) ||
                item.id == clip?.id)
              ...item.keyframes.where(
                (m) => m.channel == AdmittedKeyframeChannel.gain,
              ),
    ];
    final current = switch (controller.curveChannel) {
      AdmittedKeyframeChannel.opacity => frame.opacity,
      AdmittedKeyframeChannel.gain => frame.gainDb,
      AdmittedKeyframeChannel.transform2d => switch (
        controller.curveTransformParam
      ) {
        Transform2dParam.translateX => frame.translateX,
        Transform2dParam.translateY => frame.translateY,
        Transform2dParam.scaleX => frame.scaleX,
        Transform2dParam.scaleY => frame.scaleY,
        Transform2dParam.rotationDeg => frame.rotationDeg,
        Transform2dParam.anchorX => frame.anchorX,
        Transform2dParam.anchorY => frame.anchorY,
      },
    };
    final end = controller.durationFrames / controller.fps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Keyframe curve'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Wrap(
            spacing: 4,
            children: [
              for (final channel in AdmittedKeyframeChannel.values)
                ChoiceChip(
                  key: Key('keyframe-curve-channel-${channel.id}'),
                  label: Text(channel.id),
                  selected: controller.curveChannel == channel,
                  onSelected: (_) => controller.setCurveChannel(channel),
                  visualDensity: VisualDensity.compact,
                ),
              for (final interp in AdmittedKeyframeInterpolation.values)
                ChoiceChip(
                  key: Key('keyframe-interp-${interp.id}'),
                  label: Text(interp.label),
                  selected: controller.defaultInterpolation == interp,
                  onSelected: (_) =>
                      controller.setDefaultInterpolation(interp),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
        if (controller.curveChannel == AdmittedKeyframeChannel.transform2d)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Wrap(
              spacing: 4,
              children: [
                for (final param in Transform2dParam.values)
                  ChoiceChip(
                    key: Key('keyframe-curve-param-${param.id}'),
                    label: Text(param.label),
                    selected: controller.curveTransformParam == param,
                    onSelected: (_) =>
                        controller.setCurveTransformParam(param),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: KeyframeCurveMiniGraph(
            marks: marks,
            channel: controller.curveChannel,
            transformParam: controller.curveTransformParam,
            playheadSeconds: controller.playheadFrame / controller.fps,
            startSeconds: 0,
            endSeconds: end,
            currentValue: current,
          ),
        ),
      ],
    );
  }
}
