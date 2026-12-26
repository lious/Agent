import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

import 'workbench_session.dart';
import 'live_filter_preview.dart';
import 'live_transition_preview.dart';
import 'live_caption_overlay.dart';
import 'keyframe_curve_mini_graph.dart';
import 'workbench_motion_language.dart';

/// Bound to the product draft, never to the art shell's demo controller.
class DefaultWorkbenchLivePreview extends StatefulWidget {
  const DefaultWorkbenchLivePreview({
    super.key,
    required this.session,
    this.controls = false,
    this.loader,
  });
  final DesktopWorkbenchSession session;
  final bool controls;
  final PrefabAssetLoader? loader;
  @override
  State<DefaultWorkbenchLivePreview> createState() =>
      _DefaultWorkbenchLivePreviewState();
}

class _DefaultWorkbenchLivePreviewState
    extends State<DefaultWorkbenchLivePreview> {
  late PrefabAssetLoader loader;
  String signature = '';
  Future<(CubeLut?, Map<String, Object?>?, CaptionStylePreset?)>? pending;
  @override
  void initState() {
    super.initState();
    loader = widget.loader ?? PrefabAssetLoader();
  }

  Future<(CubeLut?, Map<String, Object?>?, CaptionStylePreset?)> load() async {
    CubeLut? lut;
    Map<String, Object?>? transition;
    CaptionStylePreset? caption;
    final registry = await loader.loadRegistry();
    for (final a in widget.session.appliedPrefabs) {
      if (a.type == 'lutCube') {
        lut = await loader.loadLut(a.assetId);
      }
      if (a.type == 'transitionPreset') {
        transition = registry.byId(a.assetId).meta;
      }
      if (a.type == 'captionStyle') {
        caption = CaptionStylePreset.fromJson(registry.byId(a.assetId).meta);
      }
    }
    return (lut, transition, caption);
  }

  String _formatChannelValue(AdmittedKeyframeChannel channel, double value) {
    return switch (channel) {
      AdmittedKeyframeChannel.gain => '${value.toStringAsFixed(1)} dB',
      AdmittedKeyframeChannel.transform2d => '${value.toStringAsFixed(2)}×',
      AdmittedKeyframeChannel.opacity => '${(value * 100).round()}%',
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final next = s.appliedPrefabs.map((a) => a.assetId).join('|');
    if (pending == null || next != signature) {
      signature = next;
      pending = load();
    }
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return FutureBuilder<
      (CubeLut?, Map<String, Object?>?, CaptionStylePreset?)
    >(
      future: pending,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Semantics(
            liveRegion: true,
            child: Material(
              key: const Key('default-live-preview-error-card'),
              color: const Color(EditingBayTokens.surfaceRaised),
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: const BorderSide(
                  color: Color(EditingBayTokens.statusError),
                ),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Text(
                  '预览资源不可用；未替换为其他效果',
                  style: TextStyle(
                    color: Color(EditingBayTokens.statusError),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) return const SizedBox.shrink();
        final (lut, transition, caption) = snapshot.data!;
        if (widget.controls) {
          return Material(
            key: const Key('default-live-preview-controls-panel'),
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
                  if (lut != null) ...[
                    Material(
                      key: const Key('default-live-preview-lut-card'),
                      color: const Color(EditingBayTokens.surfaceRaised),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: radius,
                        side: const BorderSide(
                          color: Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Text(
                                  '滤镜强度',
                                  style: TextStyle(
                                    color: Color(EditingBayTokens.textPrimary),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      EditingBayTokens.surface,
                                    ),
                                    borderRadius: radius,
                                    border: Border.all(
                                      color: const Color(
                                        EditingBayTokens.statusOk,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    '${(s.previewStrength * 100).round()}%',
                                    style: const TextStyle(
                                      color: Color(EditingBayTokens.statusOk),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: EditingBayTokens.minTouch,
                              ),
                              child: Center(
                                child: Slider(
                                  key: const Key('default-lut-strength'),
                                  value: s.previewStrength,
                                  onChanged: s.setPreviewStrength,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  for (final channel in AdmittedKeyframeChannel.values) ...[
                    Material(
                      key: Key('default-live-preview-channel-${channel.name}'),
                      color: const Color(EditingBayTokens.surfaceRaised),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: radius,
                        side: const BorderSide(
                          color: Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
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
                                  '${channel.name} · 播放头关键帧',
                                  style: const TextStyle(
                                    color: Color(EditingBayTokens.textPrimary),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      EditingBayTokens.surface,
                                    ),
                                    borderRadius: radius,
                                    border: Border.all(
                                      color: const Color(
                                        EditingBayTokens.statusInfo,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    _formatChannelValue(
                                      channel,
                                      s.previewValue(channel),
                                    ),
                                    style: const TextStyle(
                                      color: Color(EditingBayTokens.statusInfo),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            KeyframeCurveMiniGraph(
                              marks: s.keyframes,
                              channel: channel,
                              playheadSeconds: s.playheadUs / 1e6,
                              startSeconds: 0,
                              endSeconds: s.timelineDurationUs / 1e6,
                              currentValue: s.previewValue(channel),
                            ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: EditingBayTokens.minTouch,
                              ),
                              child: Center(
                                child: Slider(
                                  key: Key('default-keyframe-${channel.name}'),
                                  min: channel == AdmittedKeyframeChannel.gain
                                      ? -60
                                      : 0,
                                  max: channel == AdmittedKeyframeChannel.gain
                                      ? 12
                                      : channel ==
                                            AdmittedKeyframeChannel.transform2d
                                      ? 3
                                      : 1,
                                  value: s.previewValue(channel),
                                  onChanged: (v) => s.setKeyframe(channel, v),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: const Key('default-live-preview-honesty-badge'),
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
                        '曲线绑定当前草稿；未添加关键帧时保持静态',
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
        if (lut == null && transition == null && caption == null) {
          return const SizedBox.shrink();
        }
        return Material(
          key: const Key('default-live-preview-canvas-frame'),
          color: const Color(EditingBayTokens.canvas),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: const BorderSide(color: Color(EditingBayTokens.hairline)),
          ),
          child: SizedBox(
            height: 140,
            child: Opacity(
              opacity: s
                  .previewValue(AdmittedKeyframeChannel.opacity)
                  .clamp(0, 1),
              child: Transform.scale(
                scale: s.previewValue(AdmittedKeyframeChannel.transform2d),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Row(
                      children: [
                        if (lut != null)
                          Expanded(
                            child: LiveFilterPreviewCanvas(
                              lut: lut,
                              strength: s.previewStrength,
                              compareOriginal: true,
                            ),
                          ),
                        if (transition != null)
                          Expanded(
                            child: LiveTransitionPreviewCanvas(
                              technique:
                                  transition['kind'] as String? ??
                                  'unsupported',
                              progress: (s.playheadUs / s.timelineDurationUs)
                                  .clamp(0, 1),
                              softness: (transition['softness'] as num? ?? .1)
                                  .toDouble(),
                              invert: transition['invert'] as bool? ?? false,
                            ),
                          ),
                      ],
                    ),
                    if (caption != null)
                      LiveCaptionOverlay(style: caption, text: caption.label),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
