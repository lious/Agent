import 'package:material_ui/material_ui.dart';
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

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final next = s.appliedPrefabs.map((a) => a.assetId).join('|');
    if (pending == null || next != signature) {
      signature = next;
      pending = load();
    }
    return FutureBuilder<
      (CubeLut?, Map<String, Object?>?, CaptionStylePreset?)
    >(
      future: pending,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('预览资源不可用；未替换为其他效果');
        if (!snapshot.hasData) return const SizedBox.shrink();
        final (lut, transition, caption) = snapshot.data!;
        if (widget.controls) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (lut != null)
                Slider(
                  key: const Key('default-lut-strength'),
                  value: s.previewStrength,
                  onChanged: s.setPreviewStrength,
                ),
              for (final channel in AdmittedKeyframeChannel.values)
                KeyframeCurveMiniGraph(
                  marks: s.keyframes,
                  channel: channel,
                  playheadSeconds: s.playheadUs / 1e6,
                  startSeconds: 0,
                  endSeconds: s.timelineDurationUs / 1e6,
                  currentValue: s.previewValue(channel),
                ),
              for (final channel in AdmittedKeyframeChannel.values)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${channel.name} · 播放头关键帧'),
                    Slider(
                      key: Key('default-keyframe-${channel.name}'),
                      min: channel == AdmittedKeyframeChannel.gain ? -60 : 0,
                      max: channel == AdmittedKeyframeChannel.gain
                          ? 12
                          : channel == AdmittedKeyframeChannel.transform2d
                          ? 3
                          : 1,
                      value: s.previewValue(channel),
                      onChanged: (v) => s.setKeyframe(channel, v),
                    ),
                  ],
                ),
              const Text('曲线绑定当前草稿；未添加关键帧时保持静态'),
            ],
          );
        }
        if (lut == null && transition == null && caption == null) {
          return const SizedBox.shrink();
        }
        return SizedBox(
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
                                transition['kind'] as String? ?? 'unsupported',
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
        );
      },
    );
  }
}
