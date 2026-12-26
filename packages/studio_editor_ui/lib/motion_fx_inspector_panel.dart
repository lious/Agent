import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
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
              BezierCurveEditorCard(track: track!, onChanged: onTrackChanged),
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
                  '数据/CPU 参考求值；尚未连接实时 GPU、默认预览及导出渲染管线。',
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
