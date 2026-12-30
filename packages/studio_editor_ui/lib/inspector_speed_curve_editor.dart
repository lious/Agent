
/// Workbench UI Slice C (2026-12-17): inspector "变速曲线" editor for
/// studio.fx/speedCurve@1.0.0 via SetSpeedCurve / RemoveSpeedCurve.
/// Web-safe: zero dart:io. Does not invent G3 math; reuses document algebra.
library;

import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'workbench_session.dart';
import 'professional_workbench_controller.dart';

const _touch = Size(48, 48);

ButtonStyle get _touchStyle => OutlinedButton.styleFrom(minimumSize: _touch);

/// Parse UI text into [doc.Q] without double-based algebra.
doc.Q? parseSpeedCurveQ(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return null;
  if (t.contains('/')) {
    final parts = t.split('/');
    if (parts.length != 2) return null;
    final n = int.tryParse(parts[0].trim());
    final d = int.tryParse(parts[1].trim());
    if (n == null || d == null || d < 1) return null;
    try {
      return doc.Q.of(n, d);
    } catch (_) {
      return null;
    }
  }
  if (RegExp(r'^-?[0-9]+$').hasMatch(t)) {
    final n = int.tryParse(t);
    if (n == null) return null;
    try {
      return doc.Q.of(n);
    } catch (_) {
      return null;
    }
  }
  final dm = RegExp(r'^(-?[0-9]+)\.([0-9]+)$').firstMatch(t);
  if (dm == null) return null;
  final whole = dm.group(1)!;
  final frac = dm.group(2)!;
  final neg = whole.startsWith('-');
  final w = int.parse(whole);
  final f = int.parse(frac);
  var den = 1;
  for (var i = 0; i < frac.length; i++) {
    den *= 10;
  }
  final num = w.abs() * den + f;
  try {
    return doc.Q.of(neg ? -num : num, den);
  } catch (_) {
    return null;
  }
}

String formatSpeedCurveQ(doc.Q q) {
  if (q.d == BigInt.one) return q.n.toString();
  return '${q.n}/${q.d}';
}

/// Original preset table (normalized u in [0,1]). Names are original — not
/// competitor trademarks.
class SpeedCurvePreset {
  const SpeedCurvePreset(this.id, this.label, this.points);
  final String id;
  final String label;
  final List<(doc.Q uNorm, doc.Q rate)> points;

  List<doc.SpeedCurvePoint> materialize(doc.Q duration) => [
        for (final p in points) doc.SpeedCurvePoint(p.$1 * duration, p.$2),
      ];
}

final speedCurvePresets = <SpeedCurvePreset>[
  SpeedCurvePreset('constant', '匀速', [
    (doc.Q.of(0), doc.Q.of(1)),
    (doc.Q.of(1), doc.Q.of(1)),
  ]),
  SpeedCurvePreset('ease-in-accel', '缓入加速', [
    (doc.Q.of(0), doc.Q.of(1, 4)),
    (doc.Q.of(1, 2), doc.Q.of(1)),
    (doc.Q.of(1), doc.Q.of(2)),
  ]),
  SpeedCurvePreset('climax-slow', '高潮减速', [
    (doc.Q.of(0), doc.Q.of(2)),
    (doc.Q.of(2, 3), doc.Q.of(1)),
    (doc.Q.of(1), doc.Q.of(1, 2)),
  ]),
  SpeedCurvePreset('montage-cut', '蒙太奇快切', [
    (doc.Q.of(0), doc.Q.of(1)),
    (doc.Q.of(1, 4), doc.Q.of(3)),
    (doc.Q.of(1, 2), doc.Q.of(3)),
    (doc.Q.of(3, 4), doc.Q.of(1)),
    (doc.Q.of(1), doc.Q.of(1)),
  ]),
  SpeedCurvePreset('hero-moment', '英雄时刻', [
    (doc.Q.of(0), doc.Q.of(1)),
    (doc.Q.of(1, 3), doc.Q.of(1)),
    (doc.Q.of(1, 2), doc.Q.of(1, 2)),
    (doc.Q.of(2, 3), doc.Q.of(1)),
    (doc.Q.of(1), doc.Q.of(1)),
  ]),
  SpeedCurvePreset('bullet-time', '子弹时间', [
    (doc.Q.of(0), doc.Q.of(1)),
    (doc.Q.of(1, 4), doc.Q.of(1)),
    (doc.Q.of(1, 3), doc.Q.of(1, 4)),
    (doc.Q.of(2, 3), doc.Q.of(1, 4)),
    (doc.Q.of(3, 4), doc.Q.of(1)),
    (doc.Q.of(1), doc.Q.of(1)),
  ]),
];

class _DraftPoint {
  _DraftPoint(String uText, String rateText)
      : u = TextEditingController(text: uText),
        rate = TextEditingController(text: rateText);
  final TextEditingController u;
  final TextEditingController rate;
  void dispose() {
    u.dispose();
    rate.dispose();
  }
}

/// Inline inspector "变速曲线" block.
class InspectorSpeedCurveEditor extends StatefulWidget {
  const InspectorSpeedCurveEditor({super.key, required this.controller});

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorSpeedCurveEditor> createState() =>
      _InspectorSpeedCurveEditorState();
}

class _InspectorSpeedCurveEditorState extends State<InspectorSpeedCurveEditor> {
  final _points = <_DraftPoint>[];
  String? _boundClipId;
  bool _bound = false;
  InspectorEditOutcome? _last;

  String? get _clipId => widget.controller.session.selected.firstOrNull?.id;

  void _replacePoints(List<_DraftPoint> next) {
    for (final p in _points) {
      p.dispose();
    }
    _points
      ..clear()
      ..addAll(next);
  }

  void _syncFromDocument(String? clipId) {
    if (_bound && clipId == _boundClipId) return;
    _bound = true;
    _boundClipId = clipId;
    if (clipId == null) {
      _replacePoints(<_DraftPoint>[]);
      return;
    }
    final existing = widget.controller.speedCurveEffectForClip(clipId);
    if (existing != null) {
      final raw = (existing['parameters'] as Map)['points'] as List;
      _replacePoints([
        for (final p in raw)
          () {
            final pt = doc.SpeedCurvePoint.fromJson(
              Map<String, dynamic>.from(p as Map),
            );
            return _DraftPoint(
              formatSpeedCurveQ(pt.u),
              formatSpeedCurveQ(pt.rate),
            );
          }(),
      ]);
      return;
    }
    final dur = widget.controller.clipTimelineDuration(clipId) ?? doc.Q.of(1);
    _replacePoints([
      _DraftPoint('0', '1'),
      _DraftPoint(formatSpeedCurveQ(dur), '1'),
    ]);
  }

  List<doc.SpeedCurvePoint>? _parsePoints() {
    if (_points.length < 2) return null;
    final out = <doc.SpeedCurvePoint>[];
    for (final p in _points) {
      final u = parseSpeedCurveQ(p.u.text);
      final rate = parseSpeedCurveQ(p.rate.text);
      if (u == null || rate == null) return null;
      out.add(doc.SpeedCurvePoint(u, rate));
    }
    return out;
  }

  void _apply() {
    final clipId = _clipId;
    if (clipId == null) {
      setState(() {
        _last = const InspectorEditOutcome.refused(
          'CLIP_NOT_FOUND',
          '请先在时间线选中片段：CLIP_NOT_FOUND；工程未改动',
        );
      });
      return;
    }
    final points = _parsePoints();
    if (points == null) {
      const message =
          '变速曲线点列无法解析（u/rate 须为有理数，点数 2…64）：UNSUPPORTED_EDIT_TECHNIQUE；工程未改动';
      widget.controller.status(message);
      setState(() {
        _last = const InspectorEditOutcome.refused(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          message,
        );
      });
      return;
    }
    final outcome = widget.controller.applyInspectorSpeedCurve(clipId, points);
    setState(() {
      _last = outcome;
      if (outcome.ok) _bound = false;
    });
  }

  void _applyRemovingTransitions() {
    final outcome = widget.controller
        .applyPendingRetimeRemovingConflictingTransitions();
    setState(() {
      _last = outcome;
      if (outcome.ok) _bound = false;
    });
  }

  void _remove() {
    final clipId = _clipId;
    if (clipId == null) return;
    final outcome = widget.controller.removeInspectorSpeedCurve(clipId);
    setState(() {
      _last = outcome;
      if (outcome.ok) _bound = false;
    });
  }

  void _addPoint() {
    if (_points.length >= doc.speedCurveMaxPoints) return;
    final last = _points.isEmpty ? null : _points.last;
    final lastU = last == null
        ? doc.Q.of(0)
        : (parseSpeedCurveQ(last.u.text) ?? doc.Q.of(0));
    final nextU = lastU + doc.Q.of(1, 10);
    setState(() {
      _points.add(_DraftPoint(formatSpeedCurveQ(nextU), '1'));
    });
  }

  void _applyPreset(SpeedCurvePreset preset) {
    final clipId = _clipId;
    if (clipId == null) {
      setState(() {
        _last = const InspectorEditOutcome.refused(
          'CLIP_NOT_FOUND',
          '请先在时间线选中片段：CLIP_NOT_FOUND；工程未改动',
        );
      });
      return;
    }
    final dur = widget.controller.clipTimelineDuration(clipId) ?? doc.Q.of(1);
    final points = preset.materialize(dur);
    setState(() {
      _replacePoints([
        for (final p in points)
          _DraftPoint(formatSpeedCurveQ(p.u), formatSpeedCurveQ(p.rate)),
      ]);
    });
    final outcome = widget.controller.applyInspectorSpeedCurve(clipId, points);
    setState(() {
      _last = outcome;
      if (outcome.ok) _bound = false;
    });
  }

  @override
  void initState() {
    super.initState();
    widget.controller.session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onSessionChanged);
    for (final p in _points) {
      p.dispose();
    }
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    final clipId = _clipId;
    if (_bound && clipId == _boundClipId) {
      // Still refresh lock/state labels.
      setState(() {});
      return;
    }
    setState(() => _syncFromDocument(clipId));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final clipId = _clipId;
    if (!_bound || clipId != _boundClipId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_bound && clipId == _boundClipId) return;
        setState(() => _syncFromDocument(clipId));
      });
    }
    final existing = clipId == null ? null : c.speedCurveEffectForClip(clipId);
    final locked = clipId == null ? false : c.speedCurveTrackLocked(clipId);
    final gate = const doc.SpeedMappingDisplay().present();
    final last = _last;
    final parsed = _parsePoints();
    final pointCount = existing == null
        ? 0
        : ((existing['parameters'] as Map?)?['points'] as List?)?.length ?? 0;

    return Column(
      key: const Key('inspector-speed-curve-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        const Text(
          '变速曲线（studio.fx/speedCurve@1.0.0）',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        Text(
          gate.curvePointEditingOpened &&
                  gate.technique('curvePointEditing').presentedAsAvailable
              ? '门闩：curvePointEditing = admitted'
              : '门闩：curvePointEditing 未打开',
          key: const Key('inspector-speed-curve-gate'),
        ),
        Text(
          clipId == null
              ? '当前：未选择片段'
              : (existing == null
                  ? '当前片段 $clipId：恒定速率（未挂载曲线）'
                  : '当前片段 $clipId：已挂载曲线 · $pointCount 点'),
          key: const Key('inspector-speed-curve-state'),
        ),
        if (locked)
          const Text(
            '视频轨已锁定：写入/移除将被拒绝（FIELD_LOCKED）',
            key: Key('inspector-speed-curve-locked'),
          ),
        const SizedBox(height: 8),
        SizedBox(
          key: const Key('inspector-speed-curve-canvas'),
          height: 120,
          child: CustomPaint(
            painter: _SpeedCurvePainter(points: parsed ?? const []),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in speedCurvePresets)
              OutlinedButton(
                key: Key('inspector-speed-curve-preset-${preset.id}'),
                style: _touchStyle,
                onPressed: locked ? null : () => _applyPreset(preset),
                child: Text(preset.label),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < _points.length; i++) ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: Key('inspector-speed-curve-point-$i-u'),
                  controller: _points[i].u,
                  decoration: const InputDecoration(
                    labelText: 'u（片段局部时间）',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: Key('inspector-speed-curve-point-$i-rate'),
                  controller: _points[i].rate,
                  decoration: const InputDecoration(
                    labelText: 'rate（1/4…4）',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: Key('inspector-speed-curve-point-$i-delete'),
                  tooltip: '删除控制点',
                  onPressed: locked || _points.length <= 2
                      ? null
                      : () => setState(() {
                            _points.removeAt(i).dispose();
                          }),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              key: const Key('inspector-speed-curve-add-point'),
              style: _touchStyle,
              onPressed: locked || _points.length >= doc.speedCurveMaxPoints
                  ? null
                  : _addPoint,
              child: const Text('添加控制点'),
            ),
            FilledButton(
              key: const Key('inspector-speed-curve-apply'),
              style: FilledButton.styleFrom(minimumSize: _touch),
              onPressed: locked || clipId == null ? null : _apply,
              child: const Text('应用'),
            ),
            OutlinedButton(
              key: const Key('inspector-speed-curve-remove'),
              style: _touchStyle,
              onPressed: locked || existing == null ? null : _remove,
              child: const Text('移除曲线'),
            ),
            if (widget.controller.session.pendingRetimeTransitionRemoval?.kind ==
                PendingRetimeKind.speedCurve)
              FilledButton(
                key: const Key(
                  'inspector-speed-curve-remove-transitions-apply',
                ),
                style: FilledButton.styleFrom(minimumSize: _touch),
                onPressed: locked ? null : _applyRemovingTransitions,
                child: const Text('移除冲突转场并应用变速曲线'),
              ),
          ],
        ),
        if (last != null && !last.ok)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              last.message,
              key: const Key('inspector-speed-curve-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (last != null && last.ok)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              last.message,
              key: const Key('inspector-speed-curve-ok'),
            ),
          ),
      ],
    );
  }
}

class _SpeedCurvePainter extends CustomPainter {
  _SpeedCurvePainter({required this.points});
  final List<doc.SpeedCurvePoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(EditingBayTokens.surface);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)),
      bg,
    );
    if (points.length < 2) return;
    final minU = points.first.u;
    final maxU = points.last.u;
    final span = maxU - minU;
    if (span <= doc.Q.of(0)) return;
    final minR = doc.speedCurveMinRate;
    final maxR = doc.speedCurveMaxRate;
    final rateSpan = maxR - minR;
    Offset mapPoint(doc.SpeedCurvePoint p) {
      final ux = (p.u - minU) / span;
      final ry = doc.Q.of(1) - (p.rate - minR) / rateSpan;
      final x = ux.n.toDouble() / ux.d.toDouble();
      final y = ry.n.toDouble() / ry.d.toDouble();
      return Offset(x * size.width, y * size.height);
    }

    final grid = Paint()
      ..color = const Color(EditingBayTokens.hairline)
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final line = Paint()
      ..color = const Color(EditingBayTokens.statusInfo)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final first = mapPoint(points.first);
    final path = Path()..moveTo(first.dx, first.dy);
    for (var i = 1; i < points.length; i++) {
      final o = mapPoint(points[i]);
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(path, line);
    final dot = Paint()..color = const Color(EditingBayTokens.statusWarn);
    for (final p in points) {
      canvas.drawCircle(mapPoint(p), 4, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedCurvePainter oldDelegate) {
    if (identical(oldDelegate.points, points)) return false;
    if (oldDelegate.points.length != points.length) return true;
    for (var i = 0; i < points.length; i++) {
      if (oldDelegate.points[i].u != points[i].u ||
          oldDelegate.points[i].rate != points[i].rate) {
        return true;
      }
    }
    return false;
  }
}
