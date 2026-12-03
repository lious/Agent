import 'package:material_ui/material_ui.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';

import 'bezier_curve_editor_card.dart';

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
  });
  final KeyframeTrack? track;
  final ValueChanged<KeyframeTrack>? onTrackChanged;
  final SpeedRampCurve? speedRamp;
  final MaskStack? masks;
  final List<AdjustmentLayerClip> layers;
  final double playhead;
  final int videoTrackIndex;
  @override
  Widget build(BuildContext context) {
    final ramp = speedRamp;
    final active = const AdjustmentStackResolver().resolve(
      layers,
      time: playhead,
      videoTrackIndex: videoTrackIndex,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (track != null)
          BezierCurveEditorCard(track: track!, onChanged: onTrackChanged),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              ramp == null
                  ? '变速：未挂载曲线'
                  : '变速：${ramp.points.length} 个关键点 · ${ramp.reverse ? "倒放" : "正放"} · 重算时长 ${TimeRemapEvaluator(ramp).totalDuration.toStringAsFixed(3)}s\n定格 ${ramp.freezes.length} 段 · 保调请求 ${ramp.preservePitch ? "开启（需音频处理后端）" : "关闭"}',
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              '蒙版：${masks?.entries.length ?? 0} 层 · ${masks?.entries.map((e) => e.mask.shape.name).join(" / ") ?? "无"}\n跟踪仅为手工路径/本地 CPU patch；未执行实时光流或 AI 分割。',
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              '调节图层：${active.length} 个生效（仅下方视频轨）\n${active.map((a) => "${a.layer.id}: ${a.layer.effects.map((e) => e.id).join(", ")} × ${a.intensity.toStringAsFixed(2)}${a.requiresMaskSampling ? " · 待蒙版采样" : ""}").join("\n")}',
            ),
          ),
        ),
        const Text('数据/CPU 参考求值；尚未连接实时 GPU、默认预览及导出渲染管线。'),
      ],
    );
  }
}
