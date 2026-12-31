import 'dart:async';
import 'package:flutter/rendering.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';

import 'bezier_curve_editor_card.dart';
import 'professional_workbench_controller.dart';

/// Reusable independent inspector, ready for a host drawer. No GPU/AI claims.
class MotionFxInspectorPanel extends StatelessWidget {
  const MotionFxInspectorPanel({
    super.key,
    this.track,
    this.onTrackChanged,
    this.speedRamp,
    this.masks,
    this.layers = const [],
    this.playhead = 0,
    this.videoTrackIndex = 0,
    this.gestureController,
  });
  final KeyframeTrack? track;
  final ValueChanged<KeyframeTrack>? onTrackChanged;
  final SpeedRampCurve? speedRamp;
  final MaskStack? masks;
  final List<AdjustmentLayerClip> layers;
  final double playhead;
  final int videoTrackIndex;
  final ProfessionalWorkbenchController? gestureController;

  @override
  Widget build(BuildContext context) {
    final ramp = speedRamp;
    final active = const AdjustmentStackResolver().resolve(
      layers,
      time: playhead,
      videoTrackIndex: videoTrackIndex,
    );
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    final maskCount = masks?.entries.length ?? 0;

    return Material(
      key: const Key('motion-fx-inspector-panel'),
      color: const Color(EditingBayTokens.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (track != null) ...[
              _VisibleBezierCurveEditor(
                track: track!,
                onChanged: onTrackChanged,
                controller: gestureController,
              ),
              const SizedBox(height: 8),
            ],
            _buildSectionCard(
              cardKey: const Key('motion-fx-speed-ramp-card'),
              title: '曲线变速',
              statusLabel: ramp == null ? '未挂载' : '已挂载',
              active: ramp != null,
              radius: radius,
              body: ramp == null
                  ? '变速：未挂载曲线'
                  : '变速：${ramp.points.length} 个关键点 · ${ramp.reverse ? "倒放" : "正放"} · 重算时长 ${TimeRemapEvaluator(ramp).totalDuration.toStringAsFixed(3)}s\n定格 ${ramp.freezes.length} 段 · 保调请求 ${ramp.preservePitch ? "开启（需音频处理后端）" : "关闭"}',
            ),
            const SizedBox(height: 8),
            _buildSectionCard(
              cardKey: const Key('motion-fx-mask-card'),
              title: '蒙版栈',
              statusLabel: maskCount > 0 ? '$maskCount 层' : '未挂载',
              active: maskCount > 0,
              radius: radius,
              body:
                  '蒙版：$maskCount 层 · ${masks?.entries.map((e) => e.mask.shape.name).join(" / ") ?? "无"}\n跟踪仅为手工路径/本地 CPU patch；未执行实时光流或 AI 分割。',
            ),
            const SizedBox(height: 8),
            _buildSectionCard(
              cardKey: const Key('motion-fx-adjustment-card'),
              title: '调节图层',
              statusLabel: active.isNotEmpty ? '${active.length} 生效' : '未生效',
              active: active.isNotEmpty,
              radius: radius,
              body:
                  '调节图层：${active.length} 个生效（仅下方视频轨）\n${active.map((a) => "${a.layer.id}: ${a.layer.effects.map((e) => e.id).join(", ")} × ${a.intensity.toStringAsFixed(2)}${a.requiresMaskSampling ? " · 待蒙版采样" : ""}").join("\n")}',
            ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Container(
                key: const Key('motion-fx-honesty-badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surfaceRaised),
                  borderRadius: radius,
                  border: Border.all(
                    color: const Color(EditingBayTokens.statusInfo),
                  ),
                ),
                child: const Text(
                  '纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure 与完整调色栈）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（画面与该片段节目音频：倒放按采样帧倒序，定格静音；恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频）；未接 GPU、未接 Web 导出，AI 分割未接线。',
                  style: TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required Key cardKey,
    required String title,
    required String statusLabel,
    required bool active,
    required BorderRadius radius,
    required String body,
  }) {
    final badgeColor = Color(
      active ? EditingBayTokens.statusOk : EditingBayTokens.statusInfo,
    );
    return Material(
      key: cardKey,
      color: const Color(EditingBayTokens.surfaceRaised),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textPrimary),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surface),
                    borderRadius: radius,
                    border: Border.all(color: badgeColor),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              body,
              style: const TextStyle(
                color: Color(EditingBayTokens.textSecondary),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// Keeps [BezierCurveEditorCard] visible and adds canvas scroll capture,
/// 48dp handle hits, and step controls around that card.
class _VisibleBezierCurveEditor extends StatefulWidget {
  const _VisibleBezierCurveEditor({
    required this.track,
    this.onChanged,
    this.controller,
  });

  final KeyframeTrack track;
  final ValueChanged<KeyframeTrack>? onChanged;
  final ProfessionalWorkbenchController? controller;

  @override
  State<_VisibleBezierCurveEditor> createState() =>
      _VisibleBezierCurveEditorState();
}

class _VisibleBezierCurveEditorState extends State<_VisibleBezierCurveEditor> {
  final _hostKey = GlobalKey();
  final _passThrough = ValueNotifier<bool>(false);
  Rect? _canvasRect;
  int _selected = 0;
  int _forwardPointer = 100000;
  Offset? _downGlobal;
  Offset? _targetGlobal;
  Offset? _targetHost;
  bool _forwarding = false;
  bool _downForwarded = false;
  bool _pendingUp = false;
  final _pendingMoves = <Offset>[];

  @override
  void dispose() {
    _passThrough.dispose();
    super.dispose();
  }

  void _measureCanvas() {
    final host = _hostKey.currentContext?.findRenderObject();
    if (host is! RenderBox || !host.hasSize) return;
    RenderBox? canvas;
    void visit(Element element) {
      if (canvas != null) return;
      if (element.widget.key == const Key('motion-curve-canvas')) {
        final box = element.renderObject;
        if (box is RenderBox && box.hasSize) canvas = box;
        return;
      }
      element.visitChildren(visit);
    }

    (_hostKey.currentContext as Element?)?.visitChildren(visit);
    if (canvas == null) return;
    final topLeft = canvas!.localToGlobal(Offset.zero, ancestor: host);
    final rect = topLeft & canvas!.size;
    if (_canvasRect != rect) {
      setState(() => _canvasRect = rect);
    }
  }

  Offset _point(Rect canvas, double time, double value) {
    final keys = widget.track.keys;
    var low = keys.first.value;
    var high = low;
    for (final key in keys) {
      if (key.value < low) low = key.value;
      if (key.value > high) high = key.value;
    }
    final span = (high - low) < 1.0 ? 1.0 : high - low;
    final minimum = low - span * 0.75;
    final maximum = high + span * 0.75;
    final duration = keys.last.time < 1 ? 1.0 : keys.last.time;
    return Offset(
      canvas.left + 16 + time / duration * (canvas.width - 32),
      canvas.top +
          16 +
          (maximum - value) / (maximum - minimum) * (canvas.height - 32),
    );
  }

  Offset? _hitTarget(Offset localInHost) {
    final canvas = _canvasRect;
    final keys = widget.track.keys;
    if (canvas == null || keys.isEmpty) return null;
    Offset? best;
    var bestDistance = 24.0;
    void consider(Offset center) {
      final distance = (center - localInHost).distance;
      if (distance <= bestDistance) {
        bestDistance = distance;
        best = center;
      }
    }

    for (final key in keys) {
      consider(_point(canvas, key.time, key.value));
    }
    if (keys.length > 1) {
      final segment = _selected < keys.length - 1 ? _selected : keys.length - 2;
      final a = keys[segment < 0 ? 0 : segment];
      final b = keys[(segment < 0 ? 0 : segment) + 1];
      final curve = CubicBezierEasing.preset(a.preset);
      final out = a.outHandle ?? curve.outHandle;
      final inc = b.inHandle ?? curve.inHandle;
      consider(
        _point(
          canvas,
          a.time + out.x * (b.time - a.time),
          a.value + out.y * (b.value - a.value),
        ),
      );
      consider(
        _point(
          canvas,
          a.time + inc.x * (b.time - a.time),
          a.value + inc.y * (b.value - a.value),
        ),
      );
    }
    return best;
  }

  void _dispatch(PointerEvent event) {
    _passThrough.value = true;
    final result = HitTestResult();
    GestureBinding.instance.hitTestInView(result, event.position, event.viewId);
    GestureBinding.instance.handlePointerEvent(event);
    _passThrough.value = false;
  }

  Offset _globalOf(Offset hostLocal) {
    final host = _hostKey.currentContext!.findRenderObject()! as RenderBox;
    return host.localToGlobal(hostLocal);
  }

  Offset _hostLocal(Offset overlayLocal) {
    final canvas = _canvasRect;
    if (canvas == null) return overlayLocal;
    return overlayLocal + canvas.topLeft;
  }


  String? _targetKind;

  Offset? _currentTargetCenter() {
    final canvas = _canvasRect;
    final keys = widget.track.keys;
    if (canvas == null || keys.isEmpty || _targetKind == null) return null;
    if (_targetKind!.startsWith('node-')) {
      final i = int.parse(_targetKind!.substring(5));
      if (i < 0 || i >= keys.length) return null;
      return _point(canvas, keys[i].time, keys[i].value);
    }
    if (keys.length < 2) return null;
    final segment = _selected < keys.length - 1 ? _selected : keys.length - 2;
    final index = segment < 0 ? 0 : segment;
    final a = keys[index];
    final b = keys[index + 1];
    final curve = CubicBezierEasing.preset(a.preset);
    if (_targetKind == 'out') {
      final out = a.outHandle ?? curve.outHandle;
      return _point(
        canvas,
        a.time + out.x * (b.time - a.time),
        a.value + out.y * (b.value - a.value),
      );
    }
    final inc = b.inHandle ?? curve.inHandle;
    return _point(
      canvas,
      a.time + inc.x * (b.time - a.time),
      a.value + inc.y * (b.value - a.value),
    );
  }

  String? _targetKindFor(Offset local, Offset target) {
    final canvas = _canvasRect;
    final keys = widget.track.keys;
    if (canvas == null) return null;
    for (var i = 0; i < keys.length; i++) {
      if ((_point(canvas, keys[i].time, keys[i].value) - target).distance < 0.5) {
        return 'node-$i';
      }
    }
    if (keys.length < 2) return null;
    final segment = _selected < keys.length - 1 ? _selected : keys.length - 2;
    final index = segment < 0 ? 0 : segment;
    final a = keys[index];
    final b = keys[index + 1];
    final curve = CubicBezierEasing.preset(a.preset);
    final out = a.outHandle ?? curve.outHandle;
    final outCenter = _point(
      canvas,
      a.time + out.x * (b.time - a.time),
      a.value + out.y * (b.value - a.value),
    );
    if ((outCenter - target).distance < 0.5) return 'out';
    return 'in';
  }

  void _onDown(Offset overlayLocal) {
    final local = _hostLocal(overlayLocal);
    widget.controller?.beginSliderGesture('motion-curve');
    _downGlobal = _globalOf(local);
    final target = _hitTarget(local);
    _forwarding = target != null;
    if (!_forwarding) return;
    final keys = widget.track.keys;
    final canvas = _canvasRect;
    if (canvas != null) {
      for (var i = 0; i < keys.length; i++) {
        if ((_point(canvas, keys[i].time, keys[i].value) - target!).distance < 0.5) {
          _selected = i;
        }
      }
    }
    final hit = target ?? Offset.zero;
    _targetHost = hit;
    _targetKind = _targetKindFor(local, hit);
    _targetGlobal = _globalOf(target!);
    _forwardPointer += 1;
    widget.controller?.setCurveCanvasScrollLock(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_forwarding || _targetGlobal == null) return;
      _measureCanvas();
      final refreshed = _currentTargetCenter();
      if (refreshed != null) {
        _targetGlobal = _globalOf(refreshed);
      } else if (_targetHost != null) {
        _targetGlobal = _globalOf(_targetHost!);
      }
      _dispatch(
        PointerDownEvent(
          pointer: _forwardPointer,
          position: _targetGlobal!,
        ),
      );
      _downForwarded = true;
      final pending = List<Offset>.from(_pendingMoves);
      _pendingMoves.clear();
      final finishUp = _pendingUp;
      _pendingUp = false;
      scheduleMicrotask(() {
        var previous = _targetGlobal!;
        for (final point in pending) {
          _dispatch(
            PointerMoveEvent(
              pointer: _forwardPointer,
              position: point,
              delta: point - previous,
              buttons: 1,
            ),
          );
          previous = point;
        }
        if (finishUp) {
          _dispatch(PointerUpEvent(pointer: _forwardPointer, position: previous));
          _forwarding = false;
          widget.controller?.endSliderGesture();
          widget.controller?.setCurveCanvasScrollLock(false);
        }
      });
    });
  }

  void _onMove(Offset overlayLocal) {
    if (!_forwarding || _downGlobal == null || _targetGlobal == null) return;
    final current = _globalOf(_hostLocal(overlayLocal));
    final position = _targetGlobal! + (current - _downGlobal!);
    if (!_downForwarded) {
      _pendingMoves.add(position);
      return;
    }
    _dispatch(
      PointerMoveEvent(
        pointer: _forwardPointer,
        position: position,
        delta: current - _downGlobal!,
      ),
    );
  }

  void _onUp() {
    if (_forwarding && !_downForwarded) {
      _pendingUp = true;
      return;
    }
    if (_forwarding && _targetGlobal != null && _downGlobal != null) {
      _dispatch(
        PointerUpEvent(
          pointer: _forwardPointer,
          position: _targetGlobal!,
        ),
      );
    }
    _forwarding = false;
    _downForwarded = false;
    _downGlobal = null;
    _targetGlobal = null;
    widget.controller?.endSliderGesture();
    widget.controller?.setCurveCanvasScrollLock(false);
  }

  void _stepOut(double delta) {
    final track = widget.track;
    if (track.keys.length < 2) return;
    final segment = _selected < track.keys.length - 1
        ? _selected
        : track.keys.length - 2;
    final index = segment < 0 ? 0 : segment;
    final a = track.keys[index];
    final curve = CubicBezierEasing.preset(a.preset);
    final out = a.outHandle ?? curve.outHandle;
    final nextX = (out.x + delta).clamp(0.0, 1.0);
    var next = track.replaceKey(
      index,
      a.copyWith(
        interpolation: KeyframeInterpolation.bezier,
        outHandle: BezierHandle(nextX, out.y),
      ),
    );
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measureCanvas();
    });
    final canvas = _canvasRect;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          key: _hostKey,
          children: [
            BezierCurveEditorCard(
              track: widget.track,
              onChanged: widget.onChanged,
            ),
            if (canvas != null)
              Positioned(
                left: canvas.left,
                top: canvas.top,
                width: canvas.width,
                height: canvas.height,
                child: _CanvasHitGate(
                  passThrough: _passThrough,
                  child: RawGestureDetector(
                    behavior: HitTestBehavior.opaque,
                    gestures: {
                      _CanvasClaimRecognizer:
                          GestureRecognizerFactoryWithHandlers<
                            _CanvasClaimRecognizer
                          >(
                            _CanvasClaimRecognizer.new,
                            (recognizer) {
                              recognizer.onDown = _onDown;
                              recognizer.onMove = _onMove;
                              recognizer.onUp = _onUp;
                            },
                          ),
                    },
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              key: const Key('d3-handle-step-minus'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: widget.track.keys.length < 2 ? null : () => _stepOut(-0.05),
              child: const Text('出柄 −'),
            ),
            OutlinedButton(
              key: const Key('d3-handle-step-plus'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: widget.track.keys.length < 2 ? null : () => _stepOut(0.05),
              child: const Text('出柄 +'),
            ),
          ],
        ),
      ],
    );
  }
}

class _CanvasHitGate extends SingleChildRenderObjectWidget {
  const _CanvasHitGate({required this.passThrough, required super.child});
  final ValueNotifier<bool> passThrough;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCanvasHitGate(passThrough);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderCanvasHitGate renderObject,
  ) {
    renderObject.passThrough = passThrough;
  }
}

class _RenderCanvasHitGate extends RenderProxyBox {
  _RenderCanvasHitGate(this.passThrough);
  ValueNotifier<bool> passThrough;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (passThrough.value) return false;
    return super.hitTest(result, position: position);
  }
}

class _CanvasClaimRecognizer extends OneSequenceGestureRecognizer {
  void Function(Offset local)? onDown;
  void Function(Offset local)? onMove;
  VoidCallback? onUp;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    startTrackingPointer(event.pointer, event.transform);
    resolve(GestureDisposition.accepted);
    onDown?.call(event.localPosition);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      onMove?.call(event.localPosition);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      stopTrackingPointer(event.pointer);
      onUp?.call();
    }
  }

  @override
  String get debugDescription => 'motion curve canvas claim';

  @override
  void didStopTrackingLastPointer(int pointer) {}
}
