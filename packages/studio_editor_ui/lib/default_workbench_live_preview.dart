import 'dart:async';

import 'package:studio_editor_ui/workbench_shell_speedcurve_ai_preview_4panels_i18n.dart';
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
  String? _activeSliderKey;
  DesktopWorkbenchSession? _activeSliderSession;

  @override
  void initState() {
    super.initState();
    loader = widget.loader ?? PrefabAssetLoader();
  }

  @override
  void didUpdateWidget(covariant DefaultWorkbenchLivePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loader != oldWidget.loader) {
      loader = widget.loader ?? PrefabAssetLoader();
    }
    if (!identical(widget.session, oldWidget.session) || !widget.controls) {
      _scheduleAbortActiveSlider();
    }
  }

  @override
  void dispose() {
    _scheduleAbortActiveSlider();
    super.dispose();
  }

  void _beginSlider(DesktopWorkbenchSession session, String key) {
    _activeSliderKey = key;
    _activeSliderSession = session;
    session.professional.beginSliderGesture(key);
  }

  void _endSliderSync(DesktopWorkbenchSession session, String key) {
    if (_activeSliderKey == key && identical(_activeSliderSession, session)) {
      _activeSliderKey = null;
      _activeSliderSession = null;
    }
    session.professional.endSliderGesture();
  }

  void _scheduleAbortActiveSlider() {
    final prevSession = _activeSliderSession;
    if (prevSession == null) return;
    _activeSliderKey = null;
    _activeSliderSession = null;
    scheduleMicrotask(() {
      if (!prevSession.isDisposed) {
        prevSession.professional.endSliderGesture();
      }
    });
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
    final palette = EditingBayPalette.of(context);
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
          if (_activeSliderKey != null) {
            _scheduleAbortActiveSlider();
          }
          return Semantics(
            liveRegion: true,
            child: Material(
              key: const Key('default-live-preview-error-card'),
              color: Color(palette.surfaceRaised),
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(
                  color: Color(palette.statusError),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Text(
                  m67LivePreviewAssetUnavailable(m67LocaleOf(context)),
                  style: TextStyle(
                    color: Color(palette.statusError),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          if (_activeSliderKey != null) {
            _scheduleAbortActiveSlider();
          }
          return const SizedBox.shrink();
        }
        final (lut, transition, caption) = snapshot.data!;
        if (!widget.controls) {
          if (_activeSliderKey != null) {
            _scheduleAbortActiveSlider();
          }
        } else if (_activeSliderKey != null) {
          final activeIsLut = _activeSliderKey == 'default-lut-strength';
          final activeIsChannel = AdmittedKeyframeChannel.values.any(
            (ch) => _activeSliderKey == 'default-keyframe-${ch.name}',
          );
          final sliderStillMounted =
              (activeIsLut && lut != null) || activeIsChannel;
          if (!sliderStillMounted || !identical(_activeSliderSession, s)) {
            _scheduleAbortActiveSlider();
          }
        }
        if (widget.controls) {
          return Material(
            key: const Key('default-live-preview-controls-panel'),
            color: Color(palette.surface),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: Color(palette.hairline)),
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
                      color: Color(palette.surfaceRaised),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: radius,
                        side: BorderSide(
                          color: Color(palette.hairline),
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
                                  m67LivePreviewLutIntensity(m67LocaleOf(context)),
                                  style: TextStyle(
                                    color: Color(palette.textPrimary),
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
                                    color: Color(
                                      palette.surface,
                                    ),
                                    borderRadius: radius,
                                    border: Border.all(
                                      color: Color(
                                        palette.statusOk,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    '${(s.previewStrength * 100).round()}%',
                                    style: TextStyle(
                                      color: Color(palette.statusOk),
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
                              activeColor: Color(palette.accent),
                                  key: const Key('default-lut-strength'),
                                  value: s.previewStrength,
                                  onChangeStart: (_) =>
                                      _beginSlider(s, 'default-lut-strength'),
                                  onChanged: s.setPreviewStrength,
                                  onChangeEnd: (_) =>
                                      _endSliderSync(s, 'default-lut-strength'),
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
                      color: Color(palette.surfaceRaised),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: radius,
                        side: BorderSide(
                          color: Color(palette.hairline),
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
                                  m67LivePreviewPlayheadKeyframe(m67LocaleOf(context), channel.name),
                                  style: TextStyle(
                                    color: Color(palette.textPrimary),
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
                                    color: Color(
                                      palette.surface,
                                    ),
                                    borderRadius: radius,
                                    border: Border.all(
                                      color: Color(
                                        palette.statusInfo,
                                      ),
                                    ),
                                  ),
                                  child: Directionality(
                                    key: channel == AdmittedKeyframeChannel.opacity
                                        ? const Key('m67_live_preview_technical_ltr')
                                        : null,
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      _formatChannelValue(
                                        channel,
                                        s.previewValue(channel),
                                      ),
                                      style: TextStyle(
                                        color: Color(palette.statusInfo),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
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
                              activeColor: Color(palette.accent),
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
                                  onChangeStart: (_) => _beginSlider(
                                    s,
                                    'default-keyframe-${channel.name}',
                                  ),
                                  onChanged: (v) => s.setKeyframe(channel, v),
                                  onChangeEnd: (_) => _endSliderSync(
                                    s,
                                    'default-keyframe-${channel.name}',
                                  ),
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
                        color: Color(palette.surfaceRaised),
                        borderRadius: radius,
                        border: Border.all(
                          color: Color(palette.statusInfo),
                        ),
                      ),
                      child: Text(
                        m67LivePreviewCurveBoundNote(m67LocaleOf(context)),
                        style: TextStyle(
                          color: Color(palette.textSecondary),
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
          color: Color(palette.canvas),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: Color(palette.hairline)),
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
