import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_interchange/studio_interchange.dart' as exchange;

import 'professional_workbench_controller.dart';
import 'local_ai_background_task_panel.dart';
import 'workbench_session.dart';
import 'workbench_editing_bay_theme.dart';
import 'compact_workbench_drawer.dart';
import 'professional_nle_adapter.dart';
import 'motion_fx_inspector_panel.dart';
import 'audio_diagnostics_dock.dart';
import 'inspector_audio_gain_keyframe_controls.dart';
import 'inspector_raster_keyframe_controls.dart';
import 'sequence_background_rgba_strip.dart';
import 'audio_envelope_loudness_strip.dart';
import 'audio_loudness_limiter_panel.dart';
import 'audio_mixer_keyframes_strip.dart';
import 'caption_batch_diagnostics_panel.dart';
import 'caption_motion_import_panel.dart';
import 'caption_timeline_delivery_panel.dart';
import 'caption_qa_autofix_panel.dart';
import 'caption_bilingual_export_panel.dart';
import 'caption_delivery_diagnostics_dock.dart';
import 'phase6_workbench_panels.dart';
import 'closed_items_entry_shell.dart';
import 'inspector_file_lut_push_controls.dart';
import 'inspector_dip_to_color_controls.dart';
import 'inspector_iris_wipe_controls.dart';
import 'inspector_remaining_transitions_controls.dart';
import 'inspector_speed_curve_editor.dart';
import 'inspector_basic_color_mix_controls.dart';
import 'inspector_section_accordion.dart';
import 'preset_thumbnail_preview_grid.dart';
import 'studio_platform_ux.dart';
import 'inspector_caption_style_controls.dart';
import 'caption_source_range_crop_panel.dart';
import 'inspector_effect_enabled_controls.dart';

class ProfessionalEditingToolbar extends StatelessWidget {
  const ProfessionalEditingToolbar({super.key, required this.controller});
  final ProfessionalWorkbenchController controller;

  Widget _toolbarDivider(EditingBayPalette palette, String keyName) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: SizedBox(
      key: Key(keyName),
      width: 1,
      height: 24,
      child: ColoredBox(color: Color(palette.hairline)),
    ),
  );

  Widget _actionButton({
    required EditingBayPalette palette,
    required String keyName,
    required String label,
    required VoidCallback onPressed,
  }) => TextButton(
    key: Key(keyName),
    style: TextButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      foregroundColor: Color(palette.textPrimary),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    ),
    onPressed: onPressed,
    child: Text(label),
  );

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return DecoratedBox(
    key: const Key('pro-editing-toolbar'),
    decoration: BoxDecoration(
      color: Color(palette.surface),
      border: Border(
        top: BorderSide(color: Color(palette.hairline)),
        bottom: BorderSide(color: Color(palette.hairline)),
      ),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: EditingBayTokens.minTouch),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final mode in ProfessionalEditMode.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: ChoiceChip(
                      key: Key('pro-mode-${mode.name}'),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      selectedColor: Color(palette.accent),
                      backgroundColor:
                          Color(palette.surfaceRaised),
                      side: BorderSide(color: Color(palette.hairline),
                      ),
                      labelStyle: TextStyle(
                        color: controller.mode == mode
                            ? Color(palette.onAccent)
                            : Color(palette.textPrimary),
                      ),
                      label: Text(switch (mode) {
                        ProfessionalEditMode.select => '选择',
                        ProfessionalEditMode.ripple => '波纹 Ripple',
                        ProfessionalEditMode.roll => '滚动 Roll',
                        ProfessionalEditMode.slip => '滑移 Slip',
                        ProfessionalEditMode.slide => '滑动 Slide',
                      }),
                      selected: controller.mode == mode,
                      onSelected: (_) => controller.setMode(mode),
                    ),
                  ),
                ),
              _toolbarDivider(palette, 'pro-toolbar-divider-modes'),
              _actionButton(
                palette: palette,
                keyName: 'pro-step-back',
                label: '−1帧',
                onPressed: () => controller.stepProfessional(-1),
              ),
              _actionButton(
                palette: palette,
                keyName: 'pro-step',
                label: '+1帧',
                onPressed: () => controller.stepProfessional(1),
              ),
              Text(
                '作用边缘：${controller.toolbarTrimEdge == 'in' ? '入点' : '出点'}',
                key: const Key('pro-step-edge'),
              ),
              _actionButton(
                palette: palette,
                keyName: 'pro-edge-in',
                label: '入点',
                onPressed: () {
                  controller.selectedTrimEdge = 'in';
                  controller.status('工具栏步进作用边缘：入点');
                },
              ),
              _actionButton(
                palette: palette,
                keyName: 'pro-edge-out',
                label: '出点',
                onPressed: () {
                  controller.selectedTrimEdge = 'out';
                  controller.status('工具栏步进作用边缘：出点');
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: FilterChip(
                    key: const Key('pro-allow-desync-toggle'),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    selectedColor: Color(palette.accent),
                    backgroundColor:
                        Color(palette.surfaceRaised),
                    side: BorderSide(color: Color(palette.hairline),
                    ),
                    labelStyle: TextStyle(
                      color: controller.allowDesyncForTrim
                          ? Color(palette.onAccent)
                          : Color(palette.textPrimary),
                    ),
                    label: const Text('允许不同步'),
                    selected: controller.allowDesyncForTrim,
                    onSelected: (v) => controller.setAllowDesyncForTrim(v),
                  ),
                ),
              ),
              _toolbarDivider(palette, 'pro-toolbar-divider-steps'),
              _actionButton(
                palette: palette,
                keyName: 'pro-detach',
                label: '音画分离',
                onPressed: controller.detach,
              ),
              _actionButton(
                palette: palette,
                keyName: 'pro-relink',
                label: '音画重连',
                onPressed: () => controller.linkOrCut(),
              ),
              _actionButton(
                palette: palette,
                keyName: 'pro-jcut',
                label: 'J-cut',
                onPressed: () => controller.linkOrCut(cut: true),
              ),
              _actionButton(
                palette: palette,
                keyName: 'pro-lcut',
                label: 'L-cut',
                onPressed: () => controller.linkOrCut(cut: true, out: true),
              ),
              SizedBox(
                width: 72,
                child: TextField(
                  key: const Key('pro-jl-frames'),
                  decoration: const InputDecoration(labelText: 'J/L 帧数'),
                  keyboardType: TextInputType.number,
                  onChanged: (value) {
                    controller.jlCutFrames = int.tryParse(value.trim());
                  },
                ),
              ),
              _actionButton(
                palette: palette,
                keyName: 'pro-compound',
                label: '创建复合片段',
                onPressed: controller.compound,
              ),
              _actionButton(
                palette: palette,
                keyName: 'pro-decompose-compound',
                label: '分解复合片段',
                onPressed: controller.decomposeSelectedCompound,
              ),
              _actionButton(
                palette: palette,
                keyName: 'pro-sync',
                label: '多机位音频对齐',
                onPressed: controller.syncAudio,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  }
}

/// Scrollable inspector selected independently of the pre-existing capabilities.
class ProfessionalInspector extends StatelessWidget {
  const ProfessionalInspector({
    super.key,
    required this.controller,
    required this.tab,
    this.loudnessController,
    this.closedItemsPlatform,
    this.fileLutCubeTextPicker,
    this.audioDiagnostics,
    this.audioDiagnosticsListenable,
    this.onResetAudioLiveCapture,
    this.captionDeliveryDiagnostics,
  });
  final ProfessionalWorkbenchController controller;
  final String tab;
  final EditorLoudnessMeterController? loudnessController;

  /// Six platforms stay listed separately. Caller should pass the resolved
  /// host platform; Linux wiring alone is not a six-end pass.
  final ClosedItemsPlatform? closedItemsPlatform;

  /// Slice B: host-injected .cube text picker (no dart:io in this package).
  final FileLutCubeTextPicker? fileLutCubeTextPicker;
  final AudioDiagnosticsBundleData? audioDiagnostics;
  final ValueListenable<AudioDiagnosticsBundleData?>?
      audioDiagnosticsListenable;
  final VoidCallback? onResetAudioLiveCapture;
  final CaptionDeliveryDiagnosticsData? captionDeliveryDiagnostics;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final showSessionBar = c.session.hasActivePanelSession;
    // Slice U5: CapCut-aligned inline session bar (token-aligned; compact
    // PopScope back == cancel) — delegates to the same controller APIs.
    Widget buildSessionBar({required bool isCompact}) =>
        U5PanelEditSessionControls(
          controller: c,
          tab: tab,
          compact: isCompact,
          active: true,
        );
    final scrollBody = SingleChildScrollView(
      key: Key('pro-inspector-$tab'),
      physics: c.lockInspectorScrollForCurve
          ? const NeverScrollableScrollPhysics()
          : null,
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showSessionBar && !compact) buildSessionBar(isCompact: false),
          if (!showSessionBar)
            U5PanelEditSessionControls(
              controller: c,
              tab: tab,
              compact: compact,
              active: false,
            ),
          Text(
            '片段：${c.clip?.label ?? "未选择"}',
            key: const Key('pro-selected-clip'),
          ),
          ...switch (tab) {
            '基础' => [
              InspectorBasicTransformCropOpacityControls(controller: c),
              SequenceBackgroundRgbaStrip(
                document: c.nleDocument,
                onEmitOperation: (op) => c.applyDocumentEditOperation(
                  op,
                  okMessage: '已更新序列背景',
                  idPrefix: 'pro-seq-bg',
                ),
              ),
              InspectorRasterKeyframeControls(
                controller: c,
                effectType: 'crop',
              ),
            ],
            '动效' => [
              InspectorEffectEnabledControls(controller: c),
              InspectorClipMaskControls(controller: c),
              InspectorSectionAccordion(
                groups: [
                  InspectorSectionGroup(
                    id: 'motion-core',
                    title: '基础动效与关键帧',
                    keywords: const ['动效', '关键帧', '曲线', '定格', '淡入淡出', 'motion', 'keyframe', 'curve', 'freeze', 'fade'],
                    children: [
                      ..._motion(c),
                      ...phase13KeyframeCurveWidgets(c),
                      ...phase28FreezeHoldWidgets(c),
                      ...phase27BookendFadeWidgets(c),
                    ],
                  ),
                  InspectorSectionGroup(
                    id: 'matting-mask',
                    title: '抠像、蒙版与图文',
                    keywords: const ['抠像', '蒙版', '矢量', '缩略图', '数据图形', 'matting', 'mask', 'vector', 'thumbnail', 'graphic'],
                    children: [
                      ...phase8MattingWidgets(c),
                      ...phase13VectorMaskWidgets(c),
                      ...phase16ThumbnailWidgets(c),
                      ...phase17DataGraphicWidgets(c),
                    ],
                  ),
                  InspectorSectionGroup(
                    id: 'edit-assist',
                    title: '智能剪辑与镜头辅助',
                    keywords: const ['构图', '切镜', '防抖', '高光', '空镜', '语气词', '社交', 'reframe', 'scene', 'stabilization', 'broll', 'social'],
                    children: [
                      ...phase6ReframeWidgets(c),
                      ...phase9SceneCutWidgets(c),
                      ...phase18StabilizationWidgets(c),
                      ...phase19HighlightReelWidgets(c),
                      ...phase20SceneCutWidgets(c),
                      ...phase21BrollInsertWidgets(c),
                      ...phase22FillerCutWidgets(c),
                      ...phase23SpeakerEnergyWidgets(c),
                      ...phase24SplitEditHandleWidgets(c),
                      ...phase25SocialFitWidgets(c),
                    ],
                  ),
                  InspectorSectionGroup(
                    id: 'geometry-perspective',
                    title: '几何、旋转与透视',
                    keywords: const ['几何', '去隔行', '纠偏', '旋转', '透视', '切变', 'deinterlace', 'deskew', 'rotate', 'keystone', 'perspective', 'shear'],
                    children: [
                      ...phase26DeinterlaceWidgets(c),
                      ...phase29DeskewRotateWidgets(c),
                      ...phase30ExpandRotateWidgets(c),
                      ...phase31KeystonePerspectiveWidgets(c),
                      ...phase32InverseTelecineWidgets(c),
                      ...phase33FrameShearWidgets(c),
                    ],
                  ),
                  InspectorSectionGroup(
                    id: 'blur-filter',
                    title: '模糊与画面处理',
                    keywords: const ['模糊', '方向模糊', '智能模糊', '滤镜', 'blur', 'directional', 'smart', 'filter'],
                    children: [
                      ...phase34DirectionalBlurWidgets(c),
                      ...phase35SmartBlurWidgets(c),
                    ],
                  ),
                  InspectorSectionGroup(
                    id: 'transitions',
                    title: '转场控制',
                    keywords: const ['转场', '推拉', '滑动', '擦除', '闪黑', '光圈', 'transition', 'push', 'slide', 'wipe', 'dip', 'iris'],
                    children: [
                      TransitionPresetThumbnailGrid(controller: c),
                      ...phase15CameraTransitionWidgets(c),
                      ...phase24EditTransitionWidgets(c),
                      InspectorPushTransitionControls(controller: c),
                      InspectorSlideTransitionControls(controller: c),
                      InspectorWipeTransitionControls(controller: c),
                      InspectorDipToColorTransitionControls(controller: c),
                      InspectorIrisWipeTransitionControls(controller: c),
                      InspectorRemainingTransitionsControls(controller: c),
                    ],
                  ),
                ],
              ),
            ],
            '调色' => [
              FilterPresetThumbnailGrid(controller: c),
              ..._color(c, fileLutCubeTextPicker),
              InspectorBasicColorControls(controller: c),
              InspectorRasterKeyframeControls(
                controller: c,
                effectType: 'colorBasic',
              ),
              ...phase11ColorMatchWidgets(c),
              ...phase14SecondaryGradeWidgets(c),
              ...phase15FilmOpticalWidgets(c),
              ...phase16LutScopeWidgets(c),
              ...phase17BatchColorWidgets(c),
              ...phase25DeflickerWidgets(c),
              ...phase26DenoiseWidgets(c),
              ...phase27WhiteBalanceWidgets(c),
              ...phase28SharpenWidgets(c),
              ...phase29DebandWidgets(c),
              ...phase30DeblockWidgets(c),
              ...phase31ColorspaceMatrixWidgets(c),
              ...phase32ChromanrWidgets(c),
              ...phase33ChromashiftWidgets(c),
              ...phase34ExposureCompWidgets(c),
              ...phase35ColorHoldWidgets(c),
              InspectorFileLutControls(
                controller: c,
                cubeTextPicker: fileLutCubeTextPicker,
              ),
            ],
            '混音' => [
              ..._mixer(c),
              InspectorMasterAudioControls(controller: c),
              if (loudnessController != null)
                AudioLoudnessLimiterPanel(controller: loudnessController!),
              InspectorAudioGainKeyframeControls(controller: c),
              _CollapsibleMountedPanelSection(
                toggleKey: const Key('m4-mount-a5-toggle'),
                bodyKey: const Key('m4-mount-a5-body'),
                title: '轨道静音/独奏与音量关键帧（A5）',
                subtitle: 'SetAudioTrackState · SetGainKeyframe · 1 步撤销',
                child: AudioMixerKeyframesStrip(controller: c),
              ),
              _CollapsibleMountedPanelSection(
                toggleKey: const Key('m4-mount-a6-toggle'),
                bodyKey: const Key('m4-mount-a6-body'),
                title: '淡入淡出包络、主总线与响度诊断（A6）',
                subtitle: 'CompoundEditOperation · SetMasterAudio · 5 锁常驻',
                child: AudioEnvelopeLoudnessStrip(
                  controller: c,
                  loudnessController: loudnessController,
                ),
              ),
              AudioDiagnosticsDock(
                data: audioDiagnostics,
                dataListenable: audioDiagnosticsListenable,
                onResetLiveCapture: onResetAudioLiveCapture,
              ),
              ...phase6LoudnessWidgets(c),
              ...phase8VoiceEnhanceWidgets(c),
              ...phase10BeatSyncWidgets(c),
              ...phase12LoudnessBusWidgets(c),
              ...phase13AudioFxChainWidgets(c),
              ...phase15AutoDuckingWidgets(c),
              ...phase16BeatMarkerWidgets(c),
              ...phase17StemMasteringWidgets(c),
              ...phase18JumpCutWidgets(c),
              ...phase19MulticamSyncWidgets(c),
              ...phase20DialogueCleanupWidgets(c),
              ...phase21LoudnessConformWidgets(c),
              ...phase22RoomToneWidgets(c),
              ...phase23DubConformWidgets(c),
              ...phase24EditJoinSmoothWidgets(c),
              ...phase25DeclickWidgets(c),
              ...phase26AdeclipWidgets(c),
              ...phase27BookendAfadeWidgets(c),
              ...phase28AvDelayWidgets(c),
              ...phase29RumbleHighpassWidgets(c),
              ...phase30HissLowpassWidgets(c),
              ...phase31MainsHumNotchWidgets(c),
              ...phase32AemphasisWidgets(c),
              ...phase33ExtrastereoWidgets(c),
              ...phase34DynaudNormWidgets(c),
              ...phase35AudioPadWidgets(c),
            ],
            '动态字幕' => [
              ..._caption(context, c),
              InspectorCaptionStyleControls(controller: c),
              CaptionSourceRangeCropPanel(controller: c),
              _CollapsibleMountedPanelSection(
                toggleKey: const Key('m4-mount-c2-toggle'),
                bodyKey: const Key('m4-mount-c2-body'),
                title: '批量字幕编辑与 I-010 诊断（C2）',
                subtitle: '重叠检测 · 零烧录 · 手改保护 · SRT/VTT/ASS',
                child: CaptionBatchDiagnosticsPanel(controller: c),
              ),
              _CollapsibleMountedPanelSection(
                toggleKey: const Key('m5-mount-c3-toggle'),
                bodyKey: const Key('m5-mount-c3-body'),
                title: '字幕动效预设与外部导入/ASR 合并（C3）',
                subtitle: '动效预设 · SRT/VTT/ASS 导入 · ASR 手改保护 · 零烧录',
                child: CaptionMotionImportPanel(controller: c),
              ),
              _CollapsibleMountedPanelSection(
                toggleKey: const Key('c5-mount-c4-toggle'),
                bodyKey: const Key('c5-mount-c4-body'),
                title: '字幕时间线编辑与 ASS 字体回退/交付包（C4）',
                subtitle: '增删拆合 · ±100ms 微调 · 字体回退 · SHA-256 交付门禁',
                child: CaptionTimelineDeliveryPanel(controller: c),
              ),
              _CollapsibleMountedPanelSection(
                toggleKey: const Key('c8-mount-c6-toggle'),
                bodyKey: const Key('c8-mount-c6-body'),
                title: '字幕体检与一键修复（C6）',
                subtitle: 'Netflix/YouTube/短视频三预设 · 手改锁定保护 · 一步撤销',
                child: CaptionQaAutoFixPanel(controller: c),
              ),
              _CollapsibleMountedPanelSection(
                toggleKey: const Key('c8-mount-c7-toggle'),
                bodyKey: const Key('c8-mount-c7-body'),
                title: '双语字幕对照与旁路导出审计（C7）',
                subtitle: '主副排列 · RTL 安全区 · SRT/VTT/ASS 字体回退审计 · 零烧录',
                child: CaptionBilingualExportPanel(controller: c),
              ),
              CaptionDeliveryDiagnosticsDock(
                data: captionDeliveryDiagnostics,
              ),
              ...phase6SilenceAndTextWidgets(c),
              LocalAiBackgroundTaskPanel(controller: c),
              ...phase8CaptionAiWidgets(c),
              ...phase9CaptionTranslateWidgets(c),
              ...phase11CaptionQaWidgets(c),
              ...phase14KineticTitleWidgets(c),
              ...phase15MultilocaleSubtitleWidgets(c),
              ...phase16BrandKitWidgets(c),
              ...phase22CaptionBurninWidgets(c),
              ...phase23DeliveryBumperWidgets(c),
            ],
            '品牌' => phase6BrandWidgets(c),
            _ => const <Widget>[],
          },
          ...phase12MulticamWidgets(c),
          ...phase12CompoundClipWidgets(c),
          ...phase14SpeedRampWidgets(c),
          ...phase14ReviewCommentsWidgets(c),
        ],
      ),
    );
    if (showSessionBar && compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: scrollBody),
          buildSessionBar(isCompact: true),
        ],
      );
    }
    return scrollBody;
  }

  Widget _choice(
    ProfessionalWorkbenchController c,
    String key,
    String label,
    List<String> values,
    String fallback,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      DropdownButton<String>(
        key: Key('pro-$key'),
        isExpanded: true,
        value: values.contains(c.text(key, fallback))
            ? c.text(key, fallback)
            : fallback,
        items: [
          for (final v in values) DropdownMenuItem(value: v, child: Text(v)),
        ],
        onChanged: (v) {
          if (v != null) c.set(key, v);
        },
      ),
    ],
  );
  Widget _slider(
    ProfessionalWorkbenchController c,
    String key,
    String label,
    double min,
    double max,
    double fallback,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label ${c.number(key, fallback).toStringAsFixed(2)}'),
      Slider(
        key: Key('pro-$key'),
        min: min,
        max: max,
        value: c.number(key, fallback).clamp(min, max),
        onChangeStart: (_) => c.beginSliderGesture(key),
        onChanged: (v) => c.set(key, v),
        onChangeEnd: (_) => c.endSliderGesture(),
      ),
    ],
  );
  Widget _toggle(ProfessionalWorkbenchController c, String key, String label) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: c.flag(key),
        onChanged: (v) => c.set(key, v),
      );
  Widget _disabledUnavailableToggle(String key, String label) => SwitchListTile(
        key: Key('closed-legacy-$key-disabled'),
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: false,
        onChanged: null,
      );
  List<Widget> _motion(ProfessionalWorkbenchController c) {
    final platform =
        closedItemsPlatform ?? ClosedItemsPlatformX.fromUx(StudioPlatformUxKind.linuxDesktop);
    return [
    CompoundClipEntryPanel(
      platform: platform,
      onEnterNested: c.enterClosedNestedReadonly,
    ),
    SpeedCurveHonestyPanel(
      platform: platform,
      expanded: c.session.closedItems.speedCurveExpanded,
      onExpandedChanged: (v) {
        c.session.closedItems.setSpeedCurveExpanded(v);
        c.session.bumpClosedItems();
      },
    ),
    InspectorSpeedCurveEditor(controller: c),
    // Legacy reverse/freeze switches stay visible on this page, but they cannot
    // be turned on and cannot write the motion curve. Do not implement P2.
    _choice(
      c,
      'ramp',
      'Speed Ramp',
      motion.SpeedRampPreset.values.map((v) => v.name).toList(),
      'montage',
    ),
    _disabledUnavailableToggle('reverse', '倒放'),
    _disabledUnavailableToggle('freeze', '定格 1 秒'),
    SwitchListTile(
      key: const Key('d3-pec-reverse'),
      contentPadding: EdgeInsets.zero,
      title: const Text('倒放（画面与该片段节目音频）'),
      value: c.flag('pecReverse'),
      onChanged: (v) => c.set('pecReverse', v),
    ),
    SwitchListTile(
      key: const Key('d3-pec-freeze'),
      contentPadding: EdgeInsets.zero,
      title: const Text('定格（画面保持首帧，该片段节目音频静音）'),
      value: c.flag('pecFreeze'),
      onChanged: (v) => c.set('pecFreeze', v),
    ),
    _toggle(c, 'preservePitch', '变速保调（该片段节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线）'),
    _choice(
      c,
      'mask',
      '形状蒙版',
      ['none', ...motion.MaskShape.values.map((v) => v.name)],
      'none',
    ),
    _slider(c, 'feather', '羽化', 0, 1, 0),
    _toggle(c, 'maskInvert', '反转蒙版'),
    _toggle(c, 'adjustment', '调节图层'),
    const Text(
      '12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure 与完整调色栈：三段 LUT/色轮/HSL/曲线）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频（原生转场含上轨调节图层 Push/Slide/Zoom，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）',
      key: Key('d3-motion-curve-banner'),
    ),
    Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final id in ProfessionalWorkbenchController.motionPropertyIds)
          ChoiceChip(
            key: Key('d3-motion-property-$id'),
            label: Text(id),
            selected: c.selectedMotionProperty == id,
            onSelected: (_) => c.selectMotionProperty(id),
          ),
      ],
    ),
    for (final id in ProfessionalWorkbenchController.motionPropertyIds)
      Text(
        '$id · ${c.motionPropertyStatus(id)}',
        key: Key('d3-motion-property-status-$id'),
      ),
    const Text(
      '旧文档级倒放/定格开关保持禁用（不开放文档 P2 timeMap）；请使用上方「倒放（画面与该片段节目音频）」「定格（画面保持首帧，该片段节目音频静音）」开关。默认未链接模式下，勾选视频片段不会自动作用于音轨上的独立音频片段：仅当该片段自身有节目音频贡献（如内嵌音频模式或选中音频片段），或工程保留完整链接组且音频端未单独设置时，音频才按采样帧倒序或静音；保调见下方说明。',
      key: Key('d3-reverse-freeze-reason'),
    ),
    const Text(
      '变速保调使用纯 Dart WSOLA，作用于该片段节目音频：支持恒定速率（速率不为 1）与分段线性 timeMap（逐段 WSOLA + 段边界 5 ms 淡入淡出衔接），速率为 1 或定格时不改变输出；studio.fx/speedCurve 变速曲线按约 40 ms（不短于 20 ms，慢速区间按速率自适应拉长以满足 20 ms WSOLA 源窗下限）的微段量化后逐段 WSOLA，段边界 5 ms 淡入淡出衔接；曲线微段内部相对真实曲线的时间偏差目标不超过 2 ms，慢速或速率变化极快的区间可能略大。片段自身源或目标时长不足 20 ms（或分段 timeMap 含短于 20 ms 的分段）时退化为线性重采样，不保证保调。默认未链接模式下，视频片段的开关不会自动作用于音轨上的独立音频片段。文档级 RateStretch 保调仍拒绝。',
      key: Key('d3-preserve-pitch-note'),
    ),
    const Text(
      '本页形状蒙版、羽化与反转蒙版已接入节目监视器与桌面导出，但不覆写文档级 nleDocument mask 效果；占位元数据 assets/mask-a.png 仍未渲染遮罩。',
      key: Key('d3-professional-mask-boundary'),
    ),
    const Text(
      'AI 蒙版不可用：没有授权的本地模型权重。自动跟踪不可用。可继续使用人工关键帧路径。',
      key: Key('d3-ai-mask-unavailable'),
    ),
    MotionFxInspectorPanel(
      track: c.motionTrack,
      onTrackChanged: c.writeMotionCurve,
      gestureController: c,
      speedRamp: c.ramp,
      masks: c.masks,
      layers: c.adjustments,
      playhead: math.max(
        0,
        (c.session.playheadUs - (c.clip?.startUs ?? 0)) / 1e6,
      ),
    ),
  ];
  }
  List<Widget> _color(
    ProfessionalWorkbenchController c,
    FileLutCubeTextPicker? fileLutCubeTextPicker,
  ) {
    final scopes = c.scopes, pixels = c.gradedPixels;
    return [
      const Text(
        '三段 LUT、色轮、HSL 与曲线已接入节目监视器与桌面离线导出（含单轨与多轨原生转场及上层调节图层；Web 导出在含非恒等片段调色时显式拒绝；HDR 实屏与硬编资格仍未验证）',
        key: Key('pro-color-pec-honesty'),
      ),
      for (final stage in ['inputLut', 'creativeLut', 'outputLut']) ...[
        _choice(c, stage, '三段 LUT · $stage', ['identity', 'warm'], 'identity'),
        _StageCubeLutControls(
          controller: c,
          stage: stage,
          picker: fileLutCubeTextPicker,
        ),
      ],
      for (final spec in ColorWheelGroupSpec.all)
        _ColorWheelGroupControl(
          controller: c,
          spec: spec,
          masterSlider: _slider(
            c,
            spec.group,
            spec.label,
            spec.min,
            spec.max,
            spec.defaultMaster,
          ),
        ),
      _slider(c, 'hue', 'HSL 色相偏移', -180, 180, 0),
      _slider(c, 'saturation', 'HSL 饱和度', 0, 2, 1),
      _slider(c, 'lightness', 'HSL 亮度', 0, 2, 1),
      _choice(c, 'rgbCurve', '亮度曲线', ['linear', 'contrast'], 'linear'),
      _CurveEditor(controller: c, curveKey: 'lumaCurvePoints', label: '自定义亮度曲线'),
      _CurveEditor(controller: c, curveKey: 'redCurvePoints', label: '红色曲线'),
      _CurveEditor(controller: c, curveKey: 'greenCurvePoints', label: '绿色曲线'),
      _CurveEditor(controller: c, curveKey: 'blueCurvePoints', label: '蓝色曲线'),
      const Text(
        'HDR 仅元数据与 tone-map 明示；HDR 实屏、硬编与交付资格未验证。',
        key: Key('pro-hdr-honesty'),
      ),
      OutlinedButton(
        key: const Key('pro-read-pixels'),
        onPressed: c.readPixels,
        child: const Text('采样真实抽取帧'),
      ),
      _choice(c, 'scope', '视频示波器', [
        'Waveform',
        'Parade',
        'Vectorscope',
        'Histogram',
      ], 'Waveform'),
      if (scopes == null)
        const Text('未提供真实解码像素；不以参考帧伪造示波器', key: Key('pro-no-pixels'))
      else ...[
        if (c.scopesStale)
          const Text('示波器采样已过期，不是当前播放头帧', key: Key('pro-scopes-stale'))
        else
          Text(
            '真实像素 ${scopes.pixelCount} · CPU 缩略图采样，非 GPU 帧流',
            key: const Key('pro-scopes-current'),
          ),
        SizedBox(
          height: 140,
          child: CustomPaint(
            key: const Key('pro-video-scopes'),
            painter: ProfessionalScopesPainter(
              scopes,
              c.text('scope', 'Waveform'),
            ),
          ),
        ),
        if (pixels != null)
          SizedBox(
            height: 100,
            child: CustomPaint(painter: ProfessionalPixelsPainter(pixels)),
          ),
      ],
    ];
  }

  List<Widget> _mixer(ProfessionalWorkbenchController c) {
    final widgets = <Widget>[
      const Text('源 PCM 通道试听求值（非完整时间线离线混音，尚未连接设备输出）'),
      OutlinedButton(onPressed: c.readPcm, child: const Text('读取所选片段真实 PCM')),
    ];
    for (final track in c.session.tracks.where((t) => c.isAudioTrack(t.id))) {
      final mixerMap = c.session.professionalPanelPreview['mixer'];
      final value = mixerMap is Map ? mixerMap[track.id] : null,
          m = value is Map ? value : const {};
      for (final key in ['gain', 'pan']) {
        final defaultValue = key == 'gain' ? track.gainDb : 0.0;
        widgets.add(Text('${track.id} ${key == 'gain' ? '推子 dB' : '声像'}'));
        widgets.add(
          Slider(
            key: Key('pro-mixer-${track.id}-$key'),
            min: key == 'gain' ? -60 : -1,
            max: key == 'gain' ? 12 : 1,
            value: (m[key] as num? ?? defaultValue).toDouble().clamp(
              key == 'gain' ? -60.0 : -1.0,
              key == 'gain' ? 12.0 : 1.0,
            ),
            onChangeStart: (_) =>
                c.beginSliderGesture('mixer-${track.id}-$key'),
            onChanged: (v) => c.setMixer(track.id, key, v),
            onChangeEnd: (_) => c.endSliderGesture(),
          ),
        );
      }
      for (final key in ['eq', 'compressor', 'gate']) {
        widgets.add(
          SwitchListTile(
            title: Text('${track.id} $key'),
            value: m[key] == true,
            onChanged: (v) => c.setMixer(track.id, key, v),
          ),
        );
      }
      final buses = c.audioBuses;
      final currentBus = c.trackBusId(track.id);
      if (buses.isNotEmpty) {
        widgets.add(
          Row(
            children: [
              Text('${track.id} 路由总线：'),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButton<String>(
                isExpanded: true,
                key: Key('d5-track-bus-${track.id}'),
                value: buses.any((b) => b['id'] == currentBus)
                    ? currentBus
                    : c.masterAudioBusId,
                items: [
                  for (final b in buses)
                    DropdownMenuItem<String>(
                      value: b['id'] as String,
                      child: Text((b['name'] as String?) ?? (b['id'] as String)),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) c.setTrackAudioBus(track.id, v);
                },
              ),
              ),
            ],
          ),
        );
      }
    }
    // Bus routing section (in-panel, no modal dialogs)
    final allBuses = c.audioBuses;
    final masterBusId = c.masterAudioBusId;
    widgets.add(const Divider());
    widgets.add(const Text('总线路由（多级子总线 → 主总线）', key: Key('d5-bus-routing-header')));
    widgets.add(
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          OutlinedButton(
            key: const Key('d5-bus-add-dialogue'),
            onPressed: () => c.createAudioSubBus(name: '对白'),
            child: const Text('+ 对白总线'),
          ),
          OutlinedButton(
            key: const Key('d5-bus-add-music'),
            onPressed: () => c.createAudioSubBus(name: '音乐'),
            child: const Text('+ 音乐总线'),
          ),
          OutlinedButton(
            key: const Key('d5-bus-add-sfx'),
            onPressed: () => c.createAudioSubBus(name: '音效'),
            child: const Text('+ 音效总线'),
          ),
          OutlinedButton(
            key: const Key('d5-bus-add-custom'),
            onPressed: () => c.createAudioSubBus(),
            child: const Text('+ 子总线'),
          ),
        ],
      ),
    );
    for (final bus in allBuses) {
      final busId = bus['id'] as String;
      final busName = (bus['name'] as String?) ?? busId;
      final isMaster = busId == masterBusId;
      final gainDb = ((bus['gainDb'] as num?)?.toDouble() ?? 0.0).clamp(-60.0, 12.0);
      final pan = ((bus['pan'] as num?)?.toDouble() ?? 0.0).clamp(-1.0, 1.0);
      final muted = bus['muted'] == true;
      final solo = bus['solo'] == true;
      final outputBusId = bus['outputBusId'] as String?;
      final parentCandidates = [
        for (final other in allBuses)
          if (other['id'] != busId) other,
      ];
      widgets.add(
        Row(
          children: [
            Expanded(
              child: Text(
                isMaster ? '$busName（主总线）' : '$busName（$busId）',
                key: Key('d5-bus-title-$busId'),
              ),
            ),
            if (!isMaster && parentCandidates.isNotEmpty)
              Expanded(
                child: DropdownButton<String>(
                isExpanded: true,
                key: Key('d5-bus-parent-$busId'),
                value: parentCandidates.any((b) => b['id'] == outputBusId)
                    ? outputBusId
                    : masterBusId,
                items: [
                  for (final other in parentCandidates)
                    DropdownMenuItem<String>(
                      value: other['id'] as String,
                      child: Text(
                        '→ ${(other['name'] as String?) ?? (other['id'] as String)}',
                      ),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) c.setAudioBusRouting(busId, v);
                },
              ),
              ),
            if (!isMaster)
              IconButton(
                key: Key('d5-bus-delete-$busId'),
                tooltip: '删除子总线',
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: () => c.deleteAudioSubBus(busId),
              ),
          ],
        ),
      );
      widgets.add(Text('$busName 推子 dB'));
      widgets.add(
        Slider(
          key: Key('d5-bus-gain-$busId'),
          min: -60,
          max: 12,
          value: gainDb,
          onChangeStart: (_) => c.beginSliderGesture('bus-$busId-gain'),
          onChanged: (v) => c.setAudioBusParams(busId, gainDb: v),
          onChangeEnd: (_) => c.endSliderGesture(),
        ),
      );
      widgets.add(Text('$busName 声像'));
      widgets.add(
        Slider(
          key: Key('d5-bus-pan-$busId'),
          min: -1,
          max: 1,
          value: pan,
          onChangeStart: (_) => c.beginSliderGesture('bus-$busId-pan'),
          onChanged: (v) => c.setAudioBusParams(busId, pan: v),
          onChangeEnd: (_) => c.endSliderGesture(),
        ),
      );
      widgets.add(
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              key: Key('d5-bus-mute-$busId'),
              label: const Text('静音'),
              selected: muted,
              onSelected: (v) => c.setAudioBusParams(busId, muted: v),
            ),
            FilterChip(
              key: Key('d5-bus-solo-$busId'),
              label: const Text('独奏'),
              selected: solo,
              onSelected: (v) => c.setAudioBusParams(busId, solo: v),
            ),
          ],
        ),
      );
    }
    widgets.add(
      SwitchListTile(
        title: const Text('自动闪避（双路 PCM）'),
        value: c.session.professionalPanelPreview['ducking'] == true,
        onChanged: c.duck,
      ),
    );
    widgets.add(
      OutlinedButton(
        key: const Key('pro-mix-evaluate'),
        onPressed: () {
          try {
            final result = c.mix();
            c.status(
              result == null
                  ? '未生成 PCM，未伪造混音'
                  : 'DSP 已求值：${result.frames} 帧 ${result.channels} 声道，尚未连接播放设备',
            );
          } catch (e) {
            c.status('混音约束：$e');
          }
        },
        child: const Text('试听：CPU 混音求值'),
      ),
    );
    widgets.add(
      const Text(
        '试听：单片段通道求值（不进入节目）。节目混音配置（推子、声像、动态处理、总线路由、两遍 LUFS 与 audio.gainDb 曲线已接入桌面监视器与桌面离线导出；混音页离线求值按钮仍仅做页内分析，不连接设备播放）。',
        key: Key('d5-mixer-scope-note'),
      ),
    );
    widgets.add(
      OutlinedButton(
        key: const Key('d5-timeline-mix'),
        onPressed: c.mixerTwoPassScheduledBusy
            ? null
            : () {
                try {
                  c.evaluateTimelineMix();
                } catch (e) {
                  c.timelineMixBuffer = null;
                  c.timelineMixAudibleTracks = [];
                  c.timelineMixNote = '时间线离线混音失败：$e';
                  c.status(c.timelineMixNote!);
                }
              },
        child: const Text('时间线离线混音求值'),
      ),
    );
    if (c.timelineMixNote != null) {
      widgets.add(Text(c.timelineMixNote!, key: const Key('d5-timeline-mix-note')));
    }
    final selectedAudioTracks = <String>{
      for (final clip in c.session.selected)
        if (c.isAudioTrack(clip.trackId)) clip.trackId,
    };
    if (selectedAudioTracks.isEmpty) {
      final firstAudio = c.session.tracks
          .where((t) => c.isAudioTrack(t.id))
          .firstOrNull;
      if (firstAudio != null) selectedAudioTracks.add(firstAudio.id);
    }
    for (final track in c.session.tracks.where((t) => c.isAudioTrack(t.id))) {
      if (selectedAudioTracks.contains(track.id)) {
      final rows = c.mixerAutomationRows(track.id);
      widgets.add(
        Text(
          rows.isEmpty
              ? '${track.id} 音量自动化：无文档增益关键帧'
              : '${track.id} 音量自动化：${rows.map((r) => '${r['clipId']} @${r['localTime']} ${r['value']}dB ${r['interpolation']}').join('；')}',
          key: Key('d5-automation-${track.id}'),
        ),
      );
      }
      final mixerMap = c.session.professionalPanelPreview['mixer'];
      final stored = mixerMap is Map ? mixerMap[track.id] : null;
      final m = stored is Map ? stored : const {};
      for (final spec in [
        ('eqLowFreq', 'EQ 低频 Hz', 20.0, 500.0, 100.0),
        ('eqLowGain', 'EQ 低频 dB', -24.0, 24.0, 0.0),
        ('eqLowQ', 'EQ 低频 Q', 0.1, 10.0, 0.707),
        ('eqMidFreq', 'EQ 中频 Hz', 200.0, 5000.0, 1000.0),
        ('eqMidGain', 'EQ 中频 dB', -24.0, 24.0, 0.0),
        ('eqMidQ', 'EQ 中频 Q', 0.1, 10.0, 1.0),
        ('eqHighFreq', 'EQ 高频 Hz', 2000.0, 16000.0, 8000.0),
        ('eqHighGain', 'EQ 高频 dB', -24.0, 24.0, 0.0),
        ('eqHighQ', 'EQ 高频 Q', 0.1, 10.0, 0.707),
        ('compThreshold', '压缩阈值 dB', -60.0, 0.0, -20.0),
        ('compRatio', '压缩比率', 1.0, 20.0, 4.0),
        ('compAttack', '压缩启动 ms', 0.1, 200.0, 10.0),
        ('compRelease', '压缩释放 ms', 1.0, 1000.0, 100.0),
        ('gateThreshold', '门限阈值 dB', -80.0, 0.0, -50.0),
      ]) {
        final key = spec.$1;
        final value = (m[key] as num? ?? spec.$5).toDouble().clamp(spec.$3, spec.$4);
        widgets.add(Text('${track.id} ${spec.$2} ${value.toStringAsFixed(2)}'));
        widgets.add(
          Slider(
            key: Key('d5-mixer-${track.id}-$key'),
            min: spec.$3,
            max: spec.$4,
            value: value,
            onChangeStart: (_) => c.beginSliderGesture('mixer-${track.id}-$key'),
            onChanged: (v) => c.setMixer(track.id, key, v),
            onChangeEnd: (_) => c.endSliderGesture(),
          ),
        );
      }
    }
    widgets.add(
      const Text(
        '音频降噪不可用：当前没有可用的降噪后端，未显示已处理。',
        key: Key('d5-denoise-unavailable'),
      ),
    );
    widgets.add(
      OutlinedButton(
        key: const Key('pro-detect-beats'),
        onPressed: c.pcmLoader == null ? null : c.proposeBeatCandidates,
        child: const Text('节拍检测 → 页内候选'),
      ),
    );
    if (c.pcmLoader == null) {
      widgets.add(
        const Text(
          '未生成 PCM，未创建任何节拍候选',
          key: Key('d5-beat-disabled'),
        ),
      );
    }
    for (var i = 0; i < c.beatCandidates.length; i++) {
      final row = c.beatCandidates[i];
      widgets.add(
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '候选 ${row['timeUs']}µs · 置信度 ${row['confidence']}',
              key: Key('d5-beat-candidate-$i'),
            ),
            TextButton(
              key: Key('d5-beat-remove-$i'),
              onPressed: () => c.removeBeatCandidate(i),
              child: const Text('删除候选'),
            ),
          ],
        ),
      );
    }
    widgets.add(
      OutlinedButton(
        key: const Key('d5-beat-confirm'),
        onPressed: c.confirmBeatCandidates,
        child: const Text('确认写入节拍标记'),
      ),
    );
    widgets.add(
      SwitchListTile(
        key: const Key('d5-two-pass-enable'),
        title: const Text('混音页两遍 LUFS（默认关闭）'),
        value: c.mixerTwoPassEnabled,
        onChanged: c.setMixerTwoPassEnabled,
      ),
    );
    widgets.add(
      Wrap(
        spacing: 6,
        children: [
          for (final target in const [-14.0, -16.0, -23.0])
            ChoiceChip(
              key: Key('d5-two-pass-target-${target.toInt()}'),
              label: Text('${target.toInt()} LUFS'),
              selected: c.mixerTwoPassTargetLufs == target,
              onSelected: (_) => c.setMixerTwoPassTarget(target),
            ),
        ],
      ),
    );
    widgets.add(
      OutlinedButton(
        key: const Key('d5-two-pass-run'),
        onPressed: c.mixerTwoPassScheduledBusy
            ? null
            : () {
                unawaited(c.runMixerTwoPassLufsScheduled());
              },
        child: const Text('分析离线混音两遍 LUFS'),
      ),
    );
    if (c.mixerTwoPassScheduledBusy) {
      widgets.add(
        TextButton(
          key: const Key('d5-two-pass-cancel'),
          style: TextButton.styleFrom(
            minimumSize: const Size(
              EditingBayTokens.minTouch,
              EditingBayTokens.minTouch,
            ),
          ),
          onPressed: c.cancelMixerTwoPassLufsScheduled,
          child: const Text('取消两遍 LUFS 分析'),
        ),
      );
    }
    widgets.add(
      const Text(
        '两遍 LUFS 配置已接入桌面监视器与桌面离线导出（默认关闭，保留手工增益）；页内分析按钮不连接设备播放，不宣称 V-024/I-060 或响度资格验收完成。',
        key: Key('d5-two-pass-scope'),
      ),
    );
    if (c.mixerTwoPassNote != null) {
      widgets.add(
        Semantics(
          liveRegion: true,
          child: Text(
            c.mixerTwoPassNote!,
            key: const Key('d5-two-pass-note'),
          ),
        ),
      );
    }
    if (c.mixerTwoPassResultStale) {
      widgets.add(
        Semantics(
          liveRegion: true,
          child: const Text(
            '上次两遍 LUFS 分析结果已过期，请重新分析',
            key: Key('d5-two-pass-stale'),
          ),
        ),
      );
    }
    return widgets;
  }

  List<Widget> _caption(
    BuildContext context,
    ProfessionalWorkbenchController c,
  ) {
    final style = c.text('captionStyle', 'karaoke');
    final preview = c.evaluateDynamicCaptionPagePreview();
    final unsyncedClipWords = <doc.TimedWord>[];
    int? displayActiveWordIndex = preview.activeWordIndex;
    if (!preview.synced) {
      final rawAsr = c.config['asrWords'];
      if (rawAsr is List && rawAsr.isNotEmpty) {
        for (var i = 0; i < rawAsr.length; i++) {
          final item = rawAsr[i];
          if (item is! Map) continue;
          final t = item['text'] as String? ?? '';
          if (t.isEmpty) continue;
          final s = (item['startMs'] as num?)?.round() ?? 0;
          final e = (item['endMs'] as num?)?.round() ?? s;
          unsyncedClipWords.add(
            doc.TimedWord(text: t, startMs: s, endMs: e < s ? s : e, index: i),
          );
        }
        if (unsyncedClipWords.isNotEmpty) {
          final clipLocalMs = math.max(
            0,
            (c.session.playheadUs - (c.clip?.startUs ?? 0)) ~/ 1000,
          );
          final durMs = math.max(1, c.captionClipDurationMs);
          final unsyncedFrame = const doc.CaptionMotionSampler().sample(
            spec: doc.mapLegacyCaptionStyle(style, captionDurationMs: durMs),
            caption: doc.WordTimedCaption(
              id: 'unsynced-clip-words',
              startMs: 0,
              endMs: durMs,
              text: unsyncedClipWords.map((w) => w.text).join(' '),
              words: unsyncedClipWords,
            ),
            localTimeUs: clipLocalMs * 1000,
            captionDurationUs: durMs * 1000,
            canvas: const doc.CaptionCanvas(widthPx: 1920, heightPx: 1080),
          );
          for (var i = 0; i < unsyncedFrame.units.length; i++) {
            if (unsyncedFrame.units[i].colorRole == 'highlight') {
              displayActiveWordIndex = i;
              break;
            }
          }
        }
      }
    }
    final programCaptionPrefabs = c.session.appliedPrefabs
        .where((p) => p.type == 'captionStyle')
        .map((p) => p.assetId)
        .toList();
    return [
      const Text('手工文字 / 均分字级时间戳；支持逐字起止数值修订与人工修订保护'),
      Text(
        c.hasAsrWordTimings
            ? '时间戳来源：词级时间戳${c.manualEditedWordCount > 0 ? "（含 ${c.manualEditedWordCount} 个人工修订词条）" : ""} · 区间 0–${c.captionClipDurationMs}ms'
            : '时间戳来源：均分（按片段时长均分字级时间戳）· 区间 0–${c.captionClipDurationMs}ms',
        key: const Key('pro-caption-timing-source'),
      ),
      _SyncedCaptionTextField(
        fieldKey: ValueKey('${c.clipId}-primaryText'),
        groupUndo: true,
        session: c.session,
        label: '主字幕文本',
        value: c.text('primaryText', ''),
        onChanged: c.setPrimaryCaptionText,
      ),
      if (c.hasPendingAsrPrimaryOverwrite)
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 6),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '识别到新的主字幕文字：${c.pendingAsrPrimaryText}',
                key: const Key('pro-caption-overwrite-primary-hint'),
              ),
              OutlinedButton(
                key: const Key('pro-caption-overwrite-primary'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                ),
                onPressed: c.applyPendingAsrPrimaryText,
                child: const Text('覆盖主字幕文字'),
              ),
            ],
          ),
        ),
      _SyncedCaptionTextField(
        fieldKey: ValueKey('${c.clipId}-secondaryText'),
        groupUndo: true,
        session: c.session,
        label: '副字幕文本（双语）',
        value: c.text('secondaryText', ''),
        onChanged: (v) => c.set('secondaryText', v),
      ),
      _SyncedCaptionTextField(
        fieldKey: ValueKey('${c.clipId}-primaryLanguage'),
        groupUndo: true,
        session: c.session,
        label: '主字幕语言代码（如 zh）',
        value: c.text('primaryLanguage', 'zh'),
        onChanged: (v) => c.set('primaryLanguage', v),
      ),
      _SyncedCaptionTextField(
        fieldKey: ValueKey('${c.clipId}-secondaryLanguage'),
        groupUndo: true,
        session: c.session,
        label: '副字幕语言代码（如 en）',
        value: c.text('secondaryLanguage', 'en'),
        onChanged: (v) => c.set('secondaryLanguage', v),
      ),
      _CaptionWordTimingEditor(controller: c),
      CaptionStyleThumbnailGrid(controller: c),
      _choice(c, 'captionStyle', '动态花字', [
        'karaoke',
        'bounce',
        'typewriter',
      ], 'karaoke'),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: OutlinedButton(
          key: const Key('pro-caption-sync-to-timeline'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(
              EditingBayTokens.minTouch,
              EditingBayTokens.minTouch,
            ),
          ),
          onPressed: c.syncDynamicCaptionToTimeline,
          child: const Text('同步动态文字与词级时间到时间线字幕'),
        ),
      ),
      Builder(
        builder: (context) {
          final palette = EditingBayPalette.of(context);
          return Container(
        key: const Key('pro-caption-style-source'),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Color(palette.surfaceRaised),
          border: Border.all(color: Color(palette.hairline)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              preview.synced
                  ? '样式来源：已同步时间线字幕扩展（CaptionMotionSampler 同源求值）'
                  : '样式来源：片段配置（尚未写入时间线，未与监视器或导出一致）',
            ),
            Text(
              preview.synced
                  ? (programCaptionPrefabs.isEmpty
                      ? '同步状态：已读取关联时间线字幕的 studio.caption_motion.v2 / studio.caption_style.v1 / studio.caption_words.v1。'
                      : '同步状态：已读取关联时间线字幕扩展；工程花字预设：${programCaptionPrefabs.join(", ")}。')
                  : '未同步提示：当前尚未写入时间线字幕扩展，页内预览仅供参考，不代表与监视器或导出一致。',
              key: const Key('pro-caption-style-diff-notice'),
            ),
            Text(
              c.session.captionBurnExecutionWired
                  ? '烧录边界：桌面端已接入合成器字幕烧录（含样式与动效，与节目监视器共用求值）；Web 端开启烧录时诚实拒绝。'
                  : '烧录边界：字幕烧录尚未接通（captionBurnExecutionWired=false），动态字幕页预览不代表导出烧录一致。',
              key: const Key('pro-caption-burnin-boundary'),
            ),
          ],
        ),
          );
        },
      ),
      Text(
        '字级状态：$displayActiveWordIndex',
        key: const Key('pro-caption-state'),
      ),
      if (preview.synced && preview.motionFrame != null)
        Wrap(
          children: [
            for (var i = 0; i < preview.words.length; i++)
              if (i >= preview.motionFrame!.units.length ||
                  preview.motionFrame!.units[i].visible)
                Transform.scale(
                  scale: i < preview.motionFrame!.units.length
                      ? preview.motionFrame!.units[i].scalePermille / 1000.0
                      : 1.0,
                  child: Text(
                    preview.words[i].text,
                    style: TextStyle(
                      color: (i < preview.motionFrame!.units.length &&
                              preview.motionFrame!.units[i].colorRole ==
                                  'highlight')
                          ? Color.fromRGBO(
                              (preview.styleSpec.highlightColorRgba[0] * 255)
                                  .round(),
                              (preview.styleSpec.highlightColorRgba[1] * 255)
                                  .round(),
                              (preview.styleSpec.highlightColorRgba[2] * 255)
                                  .round(),
                              preview.styleSpec.highlightColorRgba[3],
                            )
                          : Color.fromRGBO(
                              (preview.styleSpec.textColorRgba[0] * 255)
                                  .round(),
                              (preview.styleSpec.textColorRgba[1] * 255)
                                  .round(),
                              (preview.styleSpec.textColorRgba[2] * 255)
                                  .round(),
                              preview.styleSpec.textColorRgba[3],
                            ),
                      backgroundColor: Colors.black,
                    ),
                  ),
                ),
          ],
        )
      else if (!preview.synced && unsyncedClipWords.isNotEmpty)
        Wrap(
          children: [
            for (final w in unsyncedClipWords)
              Text(
                '${w.text} ',
                style: const TextStyle(
                  color: Colors.white70,
                  backgroundColor: Colors.black,
                ),
              ),
          ],
        ),
      Text(
        c.caption(secondary: true).text,
        key: const Key('pro-caption-secondary'),
      ),
      _CaptionExportInlineSection(controller: c),
    ];
  }
}

class ProfessionalScopesPainter extends CustomPainter {
  ProfessionalScopesPainter(this.scopes, this.kind);
  final color.VideoScopeSet scopes;
  final String kind;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    final paint = Paint()..color = Colors.greenAccent;
    if (kind == 'Histogram') {
      final values = scopes.histogram.luma,
          maxValue = math.max(1, scopes.histogram.luma.reduce(math.max));
      for (var i = 0; i < values.length; i++) {
        canvas.drawLine(
          Offset(i / values.length * size.width, size.height),
          Offset(
            i / values.length * size.width,
            size.height * (1 - values[i] / maxValue),
          ),
          paint,
        );
      }
    } else if (kind == 'Vectorscope') {
      final v = scopes.vectorscope;
      for (var y = 0; y < v.size; y++) {
        for (var x = 0; x < v.size; x++) {
          if (v.countAt(x, y) > 0) {
            canvas.drawCircle(
              Offset(x / v.size * size.width, (1 - y / v.size) * size.height),
              1.2,
              paint,
            );
          }
        }
      }
    } else {
      final w = scopes.waveform;
      for (var channel = 0; channel < (kind == 'Parade' ? 3 : 1); channel++) {
        paint.color = kind == 'Parade'
            ? [Colors.redAccent, Colors.greenAccent, Colors.blueAccent][channel]
            : Colors.greenAccent;
        for (var x = 0; x < w.width; x++) {
          for (var bin = 0; bin < w.binCount; bin++) {
            final count = kind == 'Parade'
                ? scopes.parade.countAt(channel, x, bin)
                : w.countAt(x, bin);
            if (count > 0) {
              canvas.drawCircle(
                Offset(
                  (x / w.width + channel) /
                      (kind == 'Parade' ? 3 : 1) *
                      size.width,
                  (1 - bin / w.binCount) * size.height,
                ),
                1,
                paint,
              );
            }
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(ProfessionalScopesPainter old) =>
      old.scopes != scopes || old.kind != kind;
}

class ProfessionalPixelsPainter extends CustomPainter {
  ProfessionalPixelsPainter(this.pixels);
  final ProfessionalPixels pixels;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    for (var y = 0; y < pixels.height; y++) {
      for (var x = 0; x < pixels.width; x++) {
        final i = (y * pixels.width + x) * 4;
        p.color = Color.fromARGB(
          pixels.rgba[i + 3],
          pixels.rgba[i],
          pixels.rgba[i + 1],
          pixels.rgba[i + 2],
        );
        canvas.drawRect(
          Rect.fromLTWH(
            x / pixels.width * size.width,
            y / pixels.height * size.height,
            size.width / pixels.width + 1,
            size.height / pixels.height + 1,
          ),
          p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(ProfessionalPixelsPainter old) => old.pixels != pixels;
}

Future<void> showProfessionalInterchange(
  BuildContext context,
  ProfessionalWorkbenchController c,
) async {
  c.session.openInterchangeRail();
}


class _CaptionExportInlineSection extends StatefulWidget {
  const _CaptionExportInlineSection({required this.controller});
  final ProfessionalWorkbenchController controller;

  @override
  State<_CaptionExportInlineSection> createState() =>
      _CaptionExportInlineSectionState();
}

class _CaptionExportInlineSectionState
    extends State<_CaptionExportInlineSection> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  doc.CaptionFormat? _activeFormat;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final format in doc.CaptionFormat.values)
              OutlinedButton(
                key: Key('pro-caption-export-${format.name}'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                ),
                onPressed: () => setState(() => _activeFormat = format),
                child: Text('${format.name.toUpperCase()} 预览'),
              ),
          ],
        ),
        if (_activeFormat case final fmt?)
          Container(
            key: const Key('pro-caption-export-preview-inline'),
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Color(_palette.surfaceRaised),
              border: Border.all(
                color: Color(_palette.hairline),
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${fmt.name.toUpperCase()} 导出预览',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      key: const Key('pro-caption-export-preview-close'),
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      tooltip: '关闭预览',
                      onPressed: () => setState(() => _activeFormat = null),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Container(
                  key: Key('pro-caption-export-loss-${fmt.name}'),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Color(_palette.hairline),
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(_captionFormatLossSummary(fmt)),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: SingleChildScrollView(
                    child: SelectableText(_captionPreview(c, fmt)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

Future<void> showProfessionalQueue(
  BuildContext context,
  ProfessionalWorkbenchController c,
) {
  // Design 3.10: reuse foundation export option keys/labels; pin at enqueue.
  var exportResolutionKey = 'followCanvas';
  var exportPortrait = false;
  final exportCustomWidth = TextEditingController();
  final exportCustomHeight = TextEditingController();
  var exportFrameRateKey = 'followSequence';
  var exportAudioSampleRateKey = '48000';
  var exportVideoBitrateTierKey = '';
  final exportCustomVideoCrf = TextEditingController();
  return showDialog<void>(
  context: context,
  builder: (context) => AnimatedBuilder(
    animation: c.session,
    builder: (context, _) => StatefulBuilder(
      builder: (context, update) {
        final resultNote = c.jobResults.values.isEmpty
            ? ''
            : c.jobResults.entries
                  .map(
                    (e) =>
                        '${e.key}: ${e.value.cacheHit ? "缓存命中" : "新编码"} → ${e.value.outputPath}',
                  )
                  .join('\n');
        return AlertDialog(
          title: const Text('渲染队列'),
          content: SizedBox(
            width: (MediaQuery.sizeOf(context).width - 64).clamp(240.0, 650.0),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.renderExecutor.capabilityNote,
                    key: const Key('pro-queue-capability'),
                  ),
                  if (c.exportClonePresentationHints?.marksAsExportClone ==
                      true)
                    const Text(
                      '当前标明：导出克隆（不是编辑工程的监视器）',
                      key: Key('pro-queue-export-clone-mark'),
                    ),
                  if (c.exportClonePresentationHints
                          ?.inProgressExportUsesTaskFixedContent ==
                      true)
                    const Text(
                      '进行中的这一次成片用的是任务开始时固定的那一版；之后的单独编辑留给之后的导出',
                      key: Key('pro-queue-export-task-fixed-mark'),
                    ),
                  if (c.exportCloneSeparateEditListText != null)
                    Text(
                      c.exportCloneSeparateEditListText!,
                      key: const Key('pro-queue-export-clone-edit-list'),
                    ),
                  ...phase6FiltergraphQueueWidgets(c),
                  ...phase9AiPipelineCompileWidgets(c),
                  ...phase10DeliveryMatrixWidgets(c),
                  ...phase10ProjectArchiveWidgets(c),
                  ...phase11HardwareCodecWidgets(c),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: const Key('export-resolution'),
                    initialValue: exportResolutionKey,
                    decoration: const InputDecoration(
                      labelText: 'Export resolution (design 3.10)',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'followCanvas',
                        child: Text('Follow canvas'),
                      ),
                      DropdownMenuItem(value: '720', child: Text('720P')),
                      DropdownMenuItem(value: '1080', child: Text('1080P')),
                      DropdownMenuItem(value: '2k', child: Text('2K')),
                      DropdownMenuItem(value: '4k', child: Text('4K')),
                      DropdownMenuItem(value: 'custom', child: Text('Custom')),
                    ],
                    onChanged: (v) => update(() {
                      exportResolutionKey = v ?? 'followCanvas';
                    }),
                  ),
                  CheckboxListTile(
                    key: const Key('export-portrait'),
                    value: exportPortrait,
                    onChanged: (v) => update(() {
                      exportPortrait = v ?? false;
                    }),
                    title: const Text('Portrait (swap named width/height)'),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  if (exportResolutionKey == 'custom') ...[
                    TextField(
                      key: const Key('export-custom-width'),
                      controller: exportCustomWidth,
                      decoration: const InputDecoration(
                        labelText: 'Custom width',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    TextField(
                      key: const Key('export-custom-height'),
                      controller: exportCustomHeight,
                      decoration: const InputDecoration(
                        labelText: 'Custom height',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ],
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: const Key('export-frame-rate'),
                    initialValue: exportFrameRateKey,
                    decoration: const InputDecoration(
                      labelText: 'Export frame rate',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'followSequence',
                        child: Text('Follow sequence'),
                      ),
                      DropdownMenuItem(value: '24', child: Text('24')),
                      DropdownMenuItem(value: '25', child: Text('25')),
                      DropdownMenuItem(value: '30', child: Text('30')),
                      DropdownMenuItem(value: '50', child: Text('50')),
                      DropdownMenuItem(value: '60', child: Text('60')),
                    ],
                    onChanged: (v) => update(() {
                      exportFrameRateKey = v ?? 'followSequence';
                    }),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: const Key('export-audio-sample-rate'),
                    initialValue: exportAudioSampleRateKey,
                    decoration: const InputDecoration(
                      labelText:
                          'Export audio sample rate (file; program stays 48 kHz)',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: '48000',
                        child: Text('48000 Hz'),
                      ),
                      DropdownMenuItem(
                        value: '44100',
                        child: Text('44100 Hz'),
                      ),
                    ],
                    onChanged: (v) => update(() {
                      exportAudioSampleRateKey = v ?? '48000';
                    }),
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: const Key('export-video-bitrate-tier'),
                    initialValue: exportVideoBitrateTierKey.isEmpty
                        ? ''
                        : exportVideoBitrateTierKey,
                    decoration: const InputDecoration(
                      labelText:
                          'Video quality tier (H.264 CRF; Unset=default 23, Lower=28, Recommended=23, Higher=18)',
                    ),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('Unset')),
                      DropdownMenuItem(
                        value: 'lower',
                        child: Text('Lower (CRF 28)'),
                      ),
                      DropdownMenuItem(
                        value: 'recommended',
                        child: Text('Recommended (CRF 23)'),
                      ),
                      DropdownMenuItem(
                        value: 'higher',
                        child: Text('Higher (CRF 18)'),
                      ),
                      DropdownMenuItem(
                        value: 'custom',
                        child: Text('Custom CRF'),
                      ),
                    ],
                    onChanged: (v) => update(() {
                      exportVideoBitrateTierKey = v ?? '';
                    }),
                  ),
                  if (exportVideoBitrateTierKey == 'custom')
                    TextField(
                      key: const Key('export-video-bitrate-custom-crf'),
                      controller: exportCustomVideoCrf,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText:
                            'Custom CRF 1–51 (smaller = higher quality / larger file; recommended 23)',
                      ),
                    ),
                  if (exportVideoBitrateTierKey.isNotEmpty)
                    const Text(
                      key: Key('export-video-bitrate-tier-preset-hint'),
                      'H.264 only: ProRes / WebM with a non-Unset tier are refused '
                      '(S1_VIDEO_BITRATE_TIER_PRESET_UNSUPPORTED).',
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    children: [
                      for (final preset in [
                        exchange.ExportPreset.h264,
                        exchange.ExportPreset.prores,
                        exchange.ExportPreset.webm,
                        exchange.ExportPreset.audioOnly,
                      ])
                        TextButton(
                          key: Key('pro-queue-enqueue-${preset.id.name}'),
                          onPressed: () => update(() {
                            final selection =
                                exchange.buildExportOutputSelectionFromUi(
                              resolutionKey: exportResolutionKey,
                              portrait: exportPortrait,
                              customWidth: exportResolutionKey == 'custom'
                                  ? int.tryParse(
                                      exportCustomWidth.text.trim(),
                                    )
                                  : null,
                              customHeight: exportResolutionKey == 'custom'
                                  ? int.tryParse(
                                      exportCustomHeight.text.trim(),
                                    )
                                  : null,
                              frameRateKey: exportFrameRateKey,
                              audioSampleRateKey: exportAudioSampleRateKey,
                              videoBitrateTierKey:
                                  exportVideoBitrateTierKey.isEmpty
                                  ? null
                                  : exportVideoBitrateTierKey,
                              customVideoCrf:
                                  exportVideoBitrateTierKey == 'custom'
                                  ? int.tryParse(
                                      exportCustomVideoCrf.text.trim(),
                                    )
                                  : null,
                            );
                            c.enqueue(preset, outputSelection: selection);
                          }),
                          child: Text('入队 ${preset.id.name}'),
                        ),
                      TextButton(
                        key: const Key('pro-queue-run'),
                        onPressed: () async {
                          await c.runQueuedJob(null);
                          update(() {});
                        },
                        child: const Text('执行队列'),
                      ),
                    ],
                  ),
                  for (final job in c.queue.jobs)
                    Card(
                      key: Key('pro-queue-job-${job.id}'),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${job.outputName} · ${job.status.name} · 进度 ${(job.progress * 100).round()}%'
                            ' · ${c.jobResults[job.id]?.cacheHit == true || c.jobCache[job.id]?.isFullHit == true ? '缓存命中' : '需真实编码'}',
                          ),
                          if (c.jobResults[job.id] != null)
                            Text(
                              '输出：${c.jobResults[job.id]!.outputPath}',
                              key: Key('pro-queue-output-${job.id}'),
                            ),
                          if (job.errorMessage != null)
                            Text('错误：${job.errorMessage}'),
                          Wrap(
                            children: [
                              TextButton(
                                onPressed: () async {
                                  await c.runQueuedJob(job.id);
                                  update(() {});
                                },
                                child: const Text('开始'),
                              ),
                              TextButton(
                                onPressed: () => update(() {
                                  try {
                                    c.queue.pause(job.id);
                                  } catch (e) {
                                    c.status('队列约束：$e');
                                  }
                                }),
                                child: const Text('暂停'),
                              ),
                              TextButton(
                                onPressed: () => update(() {
                                  try {
                                    c.queue.resume(job.id);
                                  } catch (e) {
                                    c.status('队列约束：$e');
                                  }
                                }),
                                child: const Text('恢复'),
                              ),
                              TextButton(
                                onPressed: () async {
                                  await c.cancelRender(job.id);
                                  update(() {});
                                },
                                child: const Text('取消'),
                              ),
                              TextButton(
                                onPressed: () => update(() {
                                  try {
                                    c.queue.retry(job.id);
                                  } catch (e) {
                                    c.status('队列约束：$e');
                                  }
                                }),
                                child: const Text('重试'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  if (resultNote.isNotEmpty)
                    Text(resultNote, key: const Key('pro-queue-results')),
                  ...phase12RoundtripWidgets(c),
                  ...phase13SnapshotRecoveryWidgets(c),
                  ...phase18MasterQcWidgets(c),
                  ...phase18PublishMetaWidgets(c),
                  ...phase23ChapterSuggestWidgets(c),
                  ...phase24BroadcastLegalizeWidgets(c),
                  ...phase25PrivacyBlurWidgets(c),
                  ...phase26LetterboxCropWidgets(c),
                  ...phase27DeliveryWatermarkWidgets(c),
                  ...phase28DeliveryOrientationWidgets(c),
                  ...phase29DeliveryFlipWidgets(c),
                  ...phase30DeliveryPhotosensitivityWidgets(c),
                  ...phase31DeliveryDelogoWidgets(c),
                  ...phase32DeliveryFillbordersWidgets(c),
                  ...phase33DeliveryScaleWidgets(c),
                  ...phase34DeliveryCropWidgets(c),
                  ...phase35DeliveryBlackPadWidgets(c),
                  ...phase36FinisherBakeWidgets(c),
                  ...phase19ExportBudgetWidgets(c),
                  ...phase20DeliverableMatrixWidgets(c),
                  ...phase21LookMatchWidgets(c),
                  ...phase22ChromaKeyWidgets(c),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    ),
  ),
).whenComplete(() {
    exportCustomWidth.dispose();
    exportCustomVideoCrf.dispose();
    exportCustomHeight.dispose();
  });
}

String _captionFormatLossSummary(doc.CaptionFormat format) => switch (format) {
  doc.CaptionFormat.srt =>
    'SRT 支持子集：起止时间轴、主/副双语纯文本分段。\n'
        '格式损失项：丢失字级高亮/卡拉OK时间戳、动态花字（karaoke/bounce/typewriter）、字体/颜色/描边与排版位置。',
  doc.CaptionFormat.vtt =>
    'VTT 支持子集：WebVTT 时间轴、主/副双语文本与基础 cue 注释。\n'
        '格式损失项：丢失字级卡拉OK动效（bounce/typewriter）、自定义字体嵌入与完整 ASS 排版样式。',
  doc.CaptionFormat.ass =>
    'ASS 支持子集：主/副双语样式段、\\kf 字级卡拉OK时间标签与显式字体布局策略。\n'
        '格式损失项：丢失非卡拉OK动态花字（bounce/typewriter 动画曲线）；无显式字体准入策略时拒绝导出，不保证任意 ASS 无损往返。',
};

String _captionPreview(
  ProfessionalWorkbenchController c,
  doc.CaptionFormat format,
) {
  try {
    return c.captionExport(format);
  } catch (e) {
    return '导出约束：$e；ASS 需注入实际字体准入策略，未伪造字体可用性。';
  }
}

class _SyncedCaptionTextField extends StatefulWidget {
  const _SyncedCaptionTextField({
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.onChanged,
    this.groupUndo = false,
    this.session,
  });

  final Key fieldKey;
  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  /// When true (and [session] is set), continuous edits of this field are
  /// merged into a single undo step until the field loses focus.
  final bool groupUndo;
  final DesktopWorkbenchSession? session;

  @override
  State<_SyncedCaptionTextField> createState() =>
      _SyncedCaptionTextFieldState();
}

class _SyncedCaptionTextFieldState extends State<_SyncedCaptionTextField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  bool get _groupingEnabled => widget.groupUndo && widget.session != null;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    _focusNode = FocusNode(debugLabel: 'synced-caption-text-field');
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!_groupingEnabled) return;
    final session = widget.session!;
    if (_focusNode.hasFocus) {
      session.beginUndoCoalesce(this);
    } else {
      session.endUndoCoalesce(this);
    }
  }

  void _handleChanged(String v) {
    if (_groupingEnabled) {
      widget.session!.runInUndoCoalesce(this, () => widget.onChanged(v));
    } else {
      widget.onChanged(v);
    }
  }

  void _endGroup() {
    if (_groupingEnabled) {
      widget.session!.endUndoCoalesce(this);
    }
  }

  @override
  void didUpdateWidget(covariant _SyncedCaptionTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // fieldKey lives on the inner TextField, so switching clips reuses this
    // State; close the old clip's group before continuing.
    if (oldWidget.fieldKey != widget.fieldKey ||
        oldWidget.session != widget.session ||
        (oldWidget.groupUndo && !widget.groupUndo)) {
      oldWidget.session?.endUndoCoalesce(this, deferNotify: true);
    }
    if (_controller.text != widget.value) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    widget.session?.endUndoCoalesce(this, deferNotify: true);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grouping = _groupingEnabled;
    return TextField(
      key: widget.fieldKey,
      controller: _controller,
      focusNode: grouping ? _focusNode : null,
      decoration: InputDecoration(labelText: widget.label),
      onChanged: _handleChanged,
      onSubmitted: grouping ? (_) => _endGroup() : null,
      onTapOutside: grouping
          ? (event) {
              _endGroup();
              // Keep the framework default tap-outside behaviour (mobile
              // touch does not drop focus, but the group still closes).
              Actions.maybeInvoke(
                context,
                EditableTextTapOutsideIntent(
                  focusNode: _focusNode,
                  pointerDownEvent: event,
                ),
              );
            }
          : null,
    );
  }
}

class _CaptionWordTimingEditor extends StatelessWidget {
  const _CaptionWordTimingEditor({required this.controller});
  final ProfessionalWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final entries = controller.captionWordEntries();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        Text(
          '逐字起止时间数值编辑（毫秒，范围 0–${controller.captionClipDurationMs}ms；提交或失焦合成一步撤销）',
          key: const Key('pro-caption-word-editor-title'),
        ),
        if (controller.hasPendingAsrWordConflict)
          Container(
            key: const Key('pro-caption-asr-words-conflict'),
            margin: const EdgeInsets.only(top: 6, bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Color(palette.surfaceRaised),
              border: Border.all(
                color: Color(palette.hairline),
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('存在人工修订词条，新识别文本无法对齐，请选择是否覆盖词级时间（不修改主字幕文字）：'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton(
                      key: const Key('pro-caption-asr-words-overwrite'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                      ),
                      onPressed: controller.confirmOverwriteManualAsrWords,
                      child: const Text('覆盖'),
                    ),
                    OutlinedButton(
                      key: const Key('pro-caption-asr-words-keep'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          EditingBayTokens.minTouch,
                          EditingBayTokens.minTouch,
                        ),
                      ),
                      onPressed: controller.keepManualAsrWords,
                      child: const Text('保留原词级时间'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (controller.captionWordEditError != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: Text(
              controller.captionWordEditError!,
              key: const Key('pro-caption-word-error'),
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        if (entries.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Text('暂无字级词条，请先输入主字幕文本或运行本地 Whisper 识别。'),
          )
        else
          for (var i = 0; i < entries.length; i++)
            _CaptionWordTimingRow(
              key: ValueKey('${controller.clipId}-word-row-$i'),
              controller: controller,
              index: i,
              text: entries[i]['text'] as String? ?? '',
              startMs: (entries[i]['startMs'] as num?)?.round() ?? 0,
              endMs: (entries[i]['endMs'] as num?)?.round() ?? 0,
              manualEdited: entries[i]['manualEdited'] == true,
            ),
      ],
    );
  }
}

class _CaptionWordTimingRow extends StatefulWidget {
  const _CaptionWordTimingRow({
    super.key,
    required this.controller,
    required this.index,
    required this.text,
    required this.startMs,
    required this.endMs,
    required this.manualEdited,
  });

  final ProfessionalWorkbenchController controller;
  final int index;
  final String text;
  final int startMs;
  final int endMs;
  final bool manualEdited;

  @override
  State<_CaptionWordTimingRow> createState() => _CaptionWordTimingRowState();
}

class _CaptionWordTimingRowState extends State<_CaptionWordTimingRow> {
  late final TextEditingController _startController;
  late final TextEditingController _endController;
  late final FocusNode _startFocus;
  late final FocusNode _endFocus;

  @override
  void initState() {
    super.initState();
    _startController = TextEditingController(text: '${widget.startMs}');
    _endController = TextEditingController(text: '${widget.endMs}');
    _startFocus = FocusNode()..addListener(_onFocusChange);
    _endFocus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _CaptionWordTimingRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final startStr = '${widget.startMs}';
    if (!_startFocus.hasFocus && _startController.text != startStr) {
      _startController.text = startStr;
    }
    final endStr = '${widget.endMs}';
    if (!_endFocus.hasFocus && _endController.text != endStr) {
      _endController.text = endStr;
    }
  }

  void _onFocusChange() {
    if (!_startFocus.hasFocus && !_endFocus.hasFocus) {
      _commit();
    }
  }

  void _commit() {
    final ok = widget.controller.updateCaptionWordTiming(
      widget.index,
      startText: _startController.text,
      endText: _endController.text,
    );
    if (!ok) {
      _startController.text = '${widget.startMs}';
      _endController.text = '${widget.endMs}';
    }
  }

  @override
  void dispose() {
    _startFocus.removeListener(_onFocusChange);
    _endFocus.removeListener(_onFocusChange);
    _startFocus.dispose();
    _endFocus.dispose();
    _startController.dispose();
    _endController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('#${widget.index + 1} ${widget.text}'),
          if (widget.manualEdited)
            Text(
              '人工修订',
              key: Key('pro-caption-word-manual-${widget.index}'),
              style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 76,
              maxWidth: 110,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: TextField(
              key: Key('pro-caption-word-start-${widget.index}'),
              controller: _startController,
              focusNode: _startFocus,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: '起(ms)',
                isDense: true,
              ),
              onSubmitted: (_) => _commit(),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 76,
              maxWidth: 110,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: TextField(
              key: Key('pro-caption-word-end-${widget.index}'),
              controller: _endController,
              focusNode: _endFocus,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: '止(ms)',
                isDense: true,
              ),
              onSubmitted: (_) => _commit(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Slice U5: CapCut-aligned inline panel edit session controls.
///
/// - No active session: an inline "面板编辑" entry that opens one through
///   [ProfessionalWorkbenchController.openPanelSession].
/// - Active session: inline ✕ 取消 / ✓ 应用 bar (desktop banner or compact
///   bottom bar) wired to the controller's real session APIs
///   ([ProfessionalWorkbenchController.cancelPanelSessionAndContinue] /
///   [ProfessionalWorkbenchController.applyPanelSessionAndContinue]).
/// - Compact layout: wraps in [PopScope] so system back equals ✕ 取消.
class U5PanelEditSessionControls extends StatelessWidget {
  const U5PanelEditSessionControls({
    super.key,
    required this.controller,
    required this.tab,
    required this.compact,
    required this.active,
  });

  final ProfessionalWorkbenchController controller;
  final String tab;
  final bool compact;

  /// true renders the active-session ✕ 取消 / ✓ 应用 bar; false renders the
  /// inline entry button.
  final bool active;

  void _cancelFromBack() {
    if (!controller.session.hasActivePanelSession) return;
    controller.cancelPanelSessionAndContinue();
  }

  Widget _button({
    required Key buttonKey,
    required String text,
    required String semanticLabel,
    required Color foreground,
    required Color background,
    required Color borderColor,
    required VoidCallback onPressed,
  }) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
        ),
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: buttonKey,
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Center(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(EditingBayPalette palette) => Container(
    key: const Key('u5-panel-session-indicator-pill'),
    width: 8,
    height: 8,
    decoration: BoxDecoration(
      color: Color(palette.statusInfo),
      shape: BoxShape.circle,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final c = controller;
    if (!active) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Align(
          alignment: Alignment.centerRight,
          child: _button(
            buttonKey: const Key('u5-panel-session-open-btn'),
            text: '面板编辑',
            semanticLabel: '开始面板编辑：修改后可 ✕ 取消 或 ✓ 应用',
            foreground: Color(palette.textPrimary),
            background: Color(palette.surfaceRaised),
            borderColor: Color(palette.hairline),
            onPressed: () => c.openPanelSession(tab),
          ),
        ),
      );
    }

    final label = c.session.activePanelSessionLabel ?? tab;
    final displayLabel = label.isEmpty ? '面板编辑' : '$label面板';
    final pendingLeave = c.pendingLeaveLabel;
    final pending = c.pendingInspectorTab;
    final String statusText;
    if (pendingLeave != null && pendingLeave.isNotEmpty) {
      statusText = '离开至「$pendingLeave」前请先应用或取消当前修改';
    } else if (pending != null && pending.isNotEmpty) {
      statusText = '切换至「$pending」前请先应用或取消当前修改';
    } else if (c.session.activePanelSessionHasChanges) {
      statusText =
          '$displayLabel · 未应用修改（${c.session.activePanelSessionOpCount} 项预览）';
    } else {
      statusText = '$displayLabel · 实时预览中';
    }

    final isPendingLeave = pendingLeave != null && pendingLeave.isNotEmpty;
    final cancelBtn = _button(
      buttonKey: const Key('panel-session-cancel-btn'),
      text: isPendingLeave ? '取消并离开' : '✕ 取消',
      semanticLabel: isPendingLeave ? '取消并离开$displayLabel' : '取消$displayLabel修改',
      foreground: Color(palette.textPrimary),
      background: Color(palette.surfaceRaised),
      borderColor: Color(palette.hairline),
      onPressed: () {
        c.cancelPanelSessionAndContinue();
        if (context.mounted) {
          const CompactPanelSessionBackNotification().dispatch(context);
        }
      },
    );
    final applyBtn = _button(
      buttonKey: const Key('panel-session-apply-btn'),
      text: isPendingLeave ? '应用并离开' : '✓ 应用',
      semanticLabel: isPendingLeave ? '应用并离开$displayLabel' : '应用$displayLabel修改',
      foreground: Color(palette.onAccent),
      background: Color(palette.accent),
      borderColor: Color(palette.accent),
      onPressed: () {
        c.applyPanelSessionAndContinue();
        if (context.mounted) {
          const CompactPanelSessionBackNotification().dispatch(context);
        }
      },
    );

    final Widget bar;
    if (compact) {
      bar = Material(
        key: const Key('panel-session-mobile-bar'),
        color: Color(palette.surfaceRaised),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Color(palette.hairline)),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              cancelBtn,
              const SizedBox(width: 8),
              _pill(palette),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  statusText,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(palette.textSecondary),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              applyBtn,
            ],
          ),
        ),
      );
    } else {
      bar = Container(
        key: const Key('panel-session-desktop-banner'),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Color(palette.surfaceRaised),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(
            color: Color(
              palette.statusInfo,
            ).withValues(alpha: 0.65),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _pill(palette),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    statusText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(palette.textPrimary),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                cancelBtn,
                const SizedBox(width: 8),
                applyBtn,
              ],
            ),
          ],
        ),
      );
    }

    final size = MediaQuery.sizeOf(context);
    final mobileBack =
        compact || (size.width > size.height && size.height <= 480);
    if (!mobileBack) return bar;
    // Mobile: system back / back gesture == ✕ 取消 (no history entry).
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _cancelFromBack();
        const CompactPanelSessionBackNotification().dispatch(context);
      },
      child: bar,
    );
  }
}

/// Slice U5: inline clip mask section backed by the real U3 document algebra
/// ([doc.SetClipMask] / [doc.RemoveClipMask]) through
/// [ProfessionalWorkbenchController.applyDocumentEditOperation]. Edits made
/// while a panel session is active stay previews until ✕ 取消 / ✓ 应用.
class InspectorClipMaskControls extends StatefulWidget {
  const InspectorClipMaskControls({super.key, required this.controller});

  final ProfessionalWorkbenchController controller;

  @override
  State<InspectorClipMaskControls> createState() =>
      _InspectorClipMaskControlsState();
}

class _InspectorClipMaskControlsState extends State<InspectorClipMaskControls> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  InspectorEditOutcome? _lastOutcome;

  /// Local placeholder mask resource metadata registered atomically by
  /// SetClipMask when the project has no role:'mask' blob yet. Metadata only;
  /// no mask raster is claimed to be rendered here.
  static const _placeholderMaskBlob = <String, Object?>{
    'hash':
        'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    'bytes': '256',
    'mime': 'image/png',
    'packagePath': 'assets/mask-a.png',
    'role': 'mask',
  };

  Map<String, dynamic>? _currentMask(String clipId) {
    final json = widget.controller.nleDocument.toJson();
    final seq = (json['sequences'] as List).first as Map;
    List? effectIds;
    for (final t in seq['tracks'] as List) {
      for (final item in (t as Map)['items'] as List) {
        if (item is Map && item['id'] == clipId) {
          effectIds = item['effectIds'] as List?;
        }
      }
    }
    if (effectIds == null) return null;
    for (final e in json['effects'] as List? ?? const []) {
      if (e is Map && e['type'] == 'mask' && effectIds.contains(e['id'])) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  String? _existingMaskBlobHash() {
    final json = widget.controller.nleDocument.toJson();
    for (final b in json['blobs'] as List? ?? const []) {
      if (b is Map && b['role'] == 'mask' && b['hash'] is String) {
        return b['hash'] as String;
      }
    }
    return null;
  }

  void _commit(doc.EditOperation op, String okMessage) {
    final outcome = widget.controller.applyDocumentEditOperation(
      op,
      okMessage: okMessage,
      idPrefix: 'pro-u5-mask',
    );
    setState(() => _lastOutcome = outcome);
  }

  void _setMask(String clipId, {required bool invert, required bool enabled}) {
    final current = _currentMask(clipId);
    final currentHash = current == null
        ? null
        : (current['parameters'] as Map?)?['blobHash'] as String?;
    final existing = _existingMaskBlobHash();
    if (currentHash != null) {
      _commit(
        doc.SetClipMask(
          clipId,
          blobHash: currentHash,
          invert: invert,
          enabled: enabled,
        ),
        '已更新片段蒙版',
      );
    } else if (existing != null) {
      _commit(
        doc.SetClipMask(
          clipId,
          blobHash: existing,
          invert: invert,
          enabled: enabled,
        ),
        '已添加片段蒙版',
      );
    } else {
      _commit(
        doc.SetClipMask(
          clipId,
          blobHash: _placeholderMaskBlob['hash']! as String,
          blob: _placeholderMaskBlob,
          invert: invert,
          enabled: enabled,
        ),
        '已添加片段蒙版',
      );
    }
  }

  ButtonStyle _style({bool primary = false}) => OutlinedButton.styleFrom(
    minimumSize: const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    ),
    backgroundColor: primary ? Color(_palette.accent) : null,
    foregroundColor: Color(
      primary ? _palette.onAccent : _palette.textPrimary,
    ),
    side: BorderSide(
      color: Color(
        primary ? _palette.accent : _palette.hairline,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final clipId = c.clipId;
    final mask = clipId == 'none' ? null : _currentMask(clipId);
    final params = mask?['parameters'] as Map?;
    final invert = params?['invert'] == true;
    final enabled = mask != null && mask['enabled'] != false;
    final outcome = _lastOutcome;

    return Container(
      key: const Key('u5-clip-mask-section'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Color(_palette.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(_palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '文档级 mask 效果为未来节目渲染与 PEC 的权威结构。占位元数据，未渲染遮罩。',
            key: Key('d3-document-mask-placeholder'),
          ),
          Text(
            mask == null ? '片段蒙版 · 未添加' : '片段蒙版 · 已添加',
            key: const Key('u5-clip-mask-status'),
            style: TextStyle(color: Color(_palette.textPrimary),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (mask == null)
                OutlinedButton(
                  key: const Key('u5-clip-mask-add-btn'),
                  style: _style(primary: true),
                  onPressed: clipId == 'none'
                      ? null
                      : () => _setMask(clipId, invert: false, enabled: true),
                  child: const Text('添加蒙版'),
                )
              else ...[
                OutlinedButton(
                  key: const Key('u5-clip-mask-invert-toggle'),
                  style: _style(primary: invert),
                  onPressed: () =>
                      _setMask(clipId, invert: !invert, enabled: enabled),
                  child: Text(invert ? '反转：开' : '反转：关'),
                ),
                OutlinedButton(
                  key: const Key('u5-clip-mask-enabled-toggle'),
                  style: _style(primary: enabled),
                  onPressed: () =>
                      _setMask(clipId, invert: invert, enabled: !enabled),
                  child: Text(enabled ? '蒙版：启用' : '蒙版：停用'),
                ),
                OutlinedButton(
                  key: const Key('u5-clip-mask-remove-btn'),
                  style: _style(),
                  onPressed: () => _commit(
                    doc.RemoveClipMask(clipId),
                    '已移除片段蒙版',
                  ),
                  child: const Text('移除蒙版'),
                ),
              ],
            ],
          ),
          if (outcome != null && !outcome.ok)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                outcome.message,
                key: const Key('u5-clip-mask-refusal'),
                style: TextStyle(color: Color(_palette.statusError),
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }
}


class _CollapsibleMountedPanelSection extends StatefulWidget {
  const _CollapsibleMountedPanelSection({
    required this.toggleKey,
    required this.bodyKey,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final Key toggleKey;
  final Key bodyKey;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  State<_CollapsibleMountedPanelSection> createState() =>
      _CollapsibleMountedPanelSectionState();
}

class _CollapsibleMountedPanelSectionState
    extends State<_CollapsibleMountedPanelSection> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color(_palette.surfaceRaised),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Color(_palette.hairline)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: widget.title,
              child: InkWell(
                key: widget.toggleKey,
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _expanded = !_expanded),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.title,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(_palette.textPrimary),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.subtitle,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(_palette.textSecondary),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          _expanded ? Icons.expand_less : Icons.expand_more,
                          size: 18,
                          color: Color(_palette.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_expanded)
              Padding(
                key: widget.bodyKey,
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: widget.child,
              ),
          ],
        ),
      ),
    );
  }
}


class _EagerWheelPanGestureRecognizer extends PanGestureRecognizer {
  _EagerWheelPanGestureRecognizer({super.debugOwner});

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _ColorWheelGroupControl extends StatelessWidget {
  const _ColorWheelGroupControl({
    required this.controller,
    required this.spec,
    required this.masterSlider,
  });

  final ProfessionalWorkbenchController controller;
  final ColorWheelGroupSpec spec;
  final Widget masterSlider;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: masterSlider),
              const SizedBox(width: 8),
              _ColorWheelPad(controller: controller, spec: spec),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: _ColorWheelChannelField(
                  controller: controller,
                  spec: spec,
                  channel: 'R',
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _ColorWheelChannelField(
                  controller: controller,
                  spec: spec,
                  channel: 'G',
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _ColorWheelChannelField(
                  controller: controller,
                  spec: spec,
                  channel: 'B',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ColorWheelPad extends StatefulWidget {
  const _ColorWheelPad({required this.controller, required this.spec});

  final ProfessionalWorkbenchController controller;
  final ColorWheelGroupSpec spec;

  @override
  State<_ColorWheelPad> createState() => _ColorWheelPadState();
}

class _ColorWheelPadState extends State<_ColorWheelPad> {
  static const double _size = 84.0;
  static const double _padding = 6.0;
  bool _dragging = false;

  void _startDrag() {
    if (_dragging) return;
    _dragging = true;
    widget.controller.beginSliderGesture('wheel-${widget.spec.group}');
  }

  void _endDrag() {
    if (!_dragging) return;
    _dragging = false;
    widget.controller.endSliderGesture();
  }

  void _applyLocalPosition(Offset localPos) {
    const center = _size / 2;
    const radius = _size / 2 - _padding;
    final dx = (localPos.dx - center) / radius;
    final dy = -(localPos.dy - center) / radius;
    final offsets = widget.spec.offsetsFromWheelVector(dx, dy);
    widget.controller.setColorWheelOffsets(
      widget.spec.group,
      r: offsets.r,
      g: offsets.g,
      b: offsets.b,
    );
  }

  @override
  void dispose() {
    _endDrag();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = widget.controller.colorWheelDotVector(widget.spec.group);
    return SizedBox(
      key: Key('pro-color-wheel-${widget.spec.group}'),
      width: _size,
      height: _size,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: <Type, GestureRecognizerFactory>{
          _EagerWheelPanGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                _EagerWheelPanGestureRecognizer
              >(() => _EagerWheelPanGestureRecognizer(debugOwner: this), (
                _EagerWheelPanGestureRecognizer instance,
              ) {
                instance
                  ..onDown = (details) {
                    _startDrag();
                    _applyLocalPosition(details.localPosition);
                  }
                  ..onStart = (details) {
                    _startDrag();
                    _applyLocalPosition(details.localPosition);
                  }
                  ..onUpdate = (details) {
                    _startDrag();
                    _applyLocalPosition(details.localPosition);
                  }
                  ..onEnd = (_) {
                    _endDrag();
                  }
                  ..onCancel = _endDrag;
              }),
        },
        child: CustomPaint(
          painter: _ColorWheelPainter(
            dotX: dot.x,
            dotY: dot.y,
            padding: _padding,
            hairlineColor: Color(EditingBayPalette.of(context).hairline),
          ),
        ),
      ),
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  const _ColorWheelPainter({
    required this.dotX,
    required this.dotY,
    required this.padding,
    required this.hairlineColor,
  });

  final double dotX;
  final double dotY;
  final double padding;
  final Color hairlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - padding;

    final bgPaint = Paint()
      ..shader = const SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: [
          Color(0x334080FF),
          Color(0x3340FF80),
          Color(0x33FF4040),
          Color(0x334080FF),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bgPaint);

    final baseFill = Paint()..color = const Color(0x9916181D);
    canvas.drawCircle(center, radius, baseFill);

    final ringPaint = Paint()
      ..color = hairlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, radius, ringPaint);

    final crossPaint = Paint()
      ..color = const Color(0x55FFFFFF)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(center.dx - 5, center.dy),
      Offset(center.dx + 5, center.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - 5),
      Offset(center.dx, center.dy + 5),
      crossPaint,
    );

    // Axis ticks for R (90°), G (210°), B (330°).
    void drawAxisDot(double ux, double uy, Color colorValue) {
      final p = Offset(center.dx + ux * radius, center.dy - uy * radius);
      canvas.drawCircle(p, 2.5, Paint()..color = colorValue);
    }

    drawAxisDot(
      ColorWheelGroupSpec.dirRx,
      ColorWheelGroupSpec.dirRy,
      const Color(0xFFFF5252),
    );
    drawAxisDot(
      ColorWheelGroupSpec.dirGx,
      ColorWheelGroupSpec.dirGy,
      const Color(0xFF69F0AE),
    );
    drawAxisDot(
      ColorWheelGroupSpec.dirBx,
      ColorWheelGroupSpec.dirBy,
      const Color(0xFF448AFF),
    );

    final handle = Offset(
      center.dx + dotX * radius,
      center.dy - dotY * radius,
    );
    canvas.drawLine(
      center,
      handle,
      Paint()
        ..color = const Color(0x99FFFFFF)
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(handle, 5, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawCircle(
      handle,
      5,
      Paint()
        ..color = const Color(0xFF111317)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _ColorWheelPainter oldDelegate) =>
      dotX != oldDelegate.dotX ||
      dotY != oldDelegate.dotY ||
      padding != oldDelegate.padding;
}

class _ColorWheelChannelField extends StatefulWidget {
  const _ColorWheelChannelField({
    required this.controller,
    required this.spec,
    required this.channel,
  });

  final ProfessionalWorkbenchController controller;
  final ColorWheelGroupSpec spec;
  final String channel;

  @override
  State<_ColorWheelChannelField> createState() =>
      _ColorWheelChannelFieldState();
}

class _ColorWheelChannelFieldState extends State<_ColorWheelChannelField> {
  late final TextEditingController _textController;
  late final FocusNode _focusNode;
  bool _dirty = false;
  bool _inputClamped = false;
  double? _lastObservedFinal;

  String _formatValue(double v) {
    final clean = v.abs() < 1e-9 ? 0.0 : v;
    if (((clean * 100).round() - clean * 100).abs() < 1e-6) {
      return clean.toStringAsFixed(2);
    }
    return clean.toStringAsFixed(3);
  }

  double get _currentFinal => widget.controller.colorWheelChannelFinal(
    widget.spec.group,
    widget.channel,
  );

  @override
  void initState() {
    super.initState();
    final initial = _currentFinal;
    _lastObservedFinal = initial;
    _textController = TextEditingController(text: _formatValue(initial));
    _focusNode = FocusNode(onKeyEvent: _handleKeyEvent);
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) {
      _commitText();
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final double? delta = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => widget.spec.step,
      LogicalKeyboardKey.arrowDown => -widget.spec.step,
      _ => null,
    };
    if (delta == null) return KeyEventResult.ignored;

    _dirty = false;
    final target = _currentFinal + delta;
    final wasClamped = widget.controller.setColorWheelChannelFinalValue(
      widget.spec.group,
      widget.channel,
      target,
    );
    final updatedFinal = _currentFinal;
    _lastObservedFinal = updatedFinal;
    setState(() {
      _inputClamped = wasClamped;
    });
    _textController.text = _formatValue(updatedFinal);
    _textController.selection = TextSelection.collapsed(
      offset: _textController.text.length,
    );
    return KeyEventResult.handled;
  }

  void _commitText() {
    if (!_dirty) {
      final formatted = _formatValue(_currentFinal);
      if (_textController.text != formatted) {
        _textController.text = formatted;
      }
      return;
    }
    _dirty = false;
    final raw = _textController.text.trim();
    final parsed = double.tryParse(raw);
    if (raw.isEmpty || parsed == null || !parsed.isFinite) {
      _textController.text = _formatValue(_currentFinal);
      return;
    }
    final wasClamped = widget.controller.setColorWheelChannelFinalValue(
      widget.spec.group,
      widget.channel,
      parsed,
    );
    final updatedFinal = _currentFinal;
    _lastObservedFinal = updatedFinal;
    if (mounted) {
      setState(() {
        _inputClamped = wasClamped;
      });
    }
    _textController.text = _formatValue(updatedFinal);
  }

  @override
  Widget build(BuildContext context) {
    final currentFinal = _currentFinal;
    if (_lastObservedFinal != null &&
        (_lastObservedFinal! - currentFinal).abs() > 1e-9) {
      _inputClamped = false;
    }
    _lastObservedFinal = currentFinal;
    if (!_focusNode.hasFocus) {
      final formatted = _formatValue(currentFinal);
      if (_textController.text != formatted) {
        _textController.text = formatted;
      }
    }
    final showClamped =
        _inputClamped ||
        widget.controller.isColorWheelChannelClamped(
          widget.spec.group,
          widget.channel,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              widget.channel,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
            if (showClamped) ...[
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  '已夹取',
                  key: Key(
                    'pro-color-clamped-${widget.spec.group}-${widget.channel}',
                  ),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFFFFB74D),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 2),
        TextField(
          key: Key('pro-color-channel-${widget.spec.group}-${widget.channel}'),
          controller: _textController,
          focusNode: _focusNode,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          style: const TextStyle(fontSize: 12),
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            border: OutlineInputBorder(),
          ),
          onChanged: (_) {
            _dirty = true;
          },
          onSubmitted: (_) => _commitText(),
        ),
      ],
    );
  }
}

class _StageCubeLutControls extends StatefulWidget {
  const _StageCubeLutControls({
    required this.controller,
    required this.stage,
    required this.picker,
  });
  final ProfessionalWorkbenchController controller;
  final String stage;
  final FileLutCubeTextPicker? picker;
  @override
  State<_StageCubeLutControls> createState() => _StageCubeLutControlsState();
}

class _StageCubeLutControlsState extends State<_StageCubeLutControls> {
  final paste = TextEditingController();
  String? error;

  @override
  void dispose() {
    paste.dispose();
    super.dispose();
  }

  void _apply(String text) {
    final reason = widget.controller.importStageCube(widget.stage, text);
    setState(() => error = reason);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final stage = widget.stage;
    final stored = c.config['${stage}Data'];
    final name = stored is Map ? '${stored['name'] ?? ''}' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          key: Key('pro-$stage-pick-cube'),
          onPressed: widget.picker == null
              ? null
              : () async {
                  final text = await widget.picker!();
                  if (text == null) return;
                  _apply(text);
                },
          child: const Text('选择 .cube 文件'),
        ),
        if (widget.picker == null)
          Text(
            '此平台未配置文件选择器，请在下方粘贴 .cube 文本',
            key: Key('pro-$stage-picker-unavailable'),
          ),
        TextField(
          key: Key('pro-$stage-paste-cube'),
          controller: paste,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(labelText: '粘贴 .cube 文本'),
        ),
        TextButton(
          key: Key('pro-$stage-apply-cube'),
          onPressed: () => _apply(paste.text),
          child: const Text('应用粘贴的 .cube'),
        ),
        if (name.isNotEmpty) Text('已导入 $stage：$name', key: Key('pro-$stage-imported')),
        if (error != null || c.lutImportErrors[stage] != null)
          Text(
            error ?? c.lutImportErrors[stage]!,
            key: Key('pro-$stage-cube-error'),
          ),
        SwitchListTile(
          key: Key('pro-$stage-bypass'),
          title: Text('$stage 旁路'),
          value: c.config['${stage}Bypass'] == true,
          onChanged: (v) => c.set('${stage}Bypass', v),
        ),
        Text('$stage 强度 ${c.number('${stage}Strength', 1).toStringAsFixed(2)}'),
        Slider(
          key: Key('pro-$stage-strength'),
          min: 0,
          max: 1,
          value: c.number('${stage}Strength', 1).clamp(0, 1),
          onChangeStart: (_) => c.beginSliderGesture('$stage-strength'),
          onChanged: (v) => c.set('${stage}Strength', v),
          onChangeEnd: (_) => c.endSliderGesture(),
        ),
      ],
    );
  }
}

class _CurveEditor extends StatefulWidget {
  const _CurveEditor({
    required this.controller,
    required this.curveKey,
    required this.label,
  });
  final ProfessionalWorkbenchController controller;
  final String curveKey;
  final String label;
  @override
  State<_CurveEditor> createState() => _CurveEditorState();
}

class _CurveEditorState extends State<_CurveEditor> {
  int selected = 0;
  final xInput = TextEditingController();
  final yInput = TextEditingController();

  @override
  void dispose() {
    xInput.dispose();
    yInput.dispose();
    super.dispose();
  }

  void _syncInputs() {
    final points = widget.controller.curvePoints(widget.curveKey);
    if (selected >= points.length) selected = points.length - 1;
    xInput.text = points[selected]['x']!.toStringAsFixed(3);
    yInput.text = points[selected]['y']!.toStringAsFixed(3);
  }

  void _applyNumeric() {
    final x = double.tryParse(xInput.text.trim());
    final y = double.tryParse(yInput.text.trim());
    if (x == null || y == null) return;
    widget.controller.setCurvePoint(widget.curveKey, selected, x, y);
    setState(_syncInputs);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final points = c.curvePoints(widget.curveKey);
    if (selected >= points.length) selected = points.length - 1;
    if (xInput.text.isEmpty) _syncInputs();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.label),
        SizedBox(
          height: 180,
          child: LayoutBuilder(
            builder: (context, box) {
              return RawGestureDetector(
                key: Key('pro-curve-${widget.curveKey}'),
                behavior: HitTestBehavior.opaque,
                gestures: {
                  _CurveDragRecognizer:
                      GestureRecognizerFactoryWithHandlers<_CurveDragRecognizer>(
                    _CurveDragRecognizer.new,
                    (recognizer) {
                      recognizer.onDown = (local) {
                        c.beginSliderGesture(widget.curveKey);
                        _selectNearest(local, box.biggest, points);
                        setState(_syncInputs);
                      };
                      recognizer.onMove = (local) {
                        final x = (local.dx / box.biggest.width).clamp(0.0, 1.0);
                        final y = 1 - (local.dy / box.biggest.height).clamp(0.0, 1.0);
                        c.setCurvePoint(widget.curveKey, selected, x, y);
                        setState(() {});
                      };
                      recognizer.onUp = () {
                        c.endSliderGesture();
                        setState(_syncInputs);
                      };
                    },
                  ),
                },
                child: CustomPaint(
                  painter: _CurvePainter(
                    points,
                    selected,
                    (x) => c.evaluateCurve(widget.curveKey, x),
                  ),
                  child: const SizedBox.expand(),
                ),
              );
            },
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            SizedBox(
              width: 96,
              child: TextField(
                key: Key('pro-curve-${widget.curveKey}-x'),
                controller: xInput,
                decoration: const InputDecoration(labelText: 'x'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onSubmitted: (_) => _applyNumeric(),
              ),
            ),
            SizedBox(
              width: 96,
              child: TextField(
                key: Key('pro-curve-${widget.curveKey}-y'),
                controller: yInput,
                decoration: const InputDecoration(labelText: 'y'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onSubmitted: (_) => _applyNumeric(),
              ),
            ),
            TextButton(
              key: Key('pro-curve-${widget.curveKey}-apply'),
              onPressed: _applyNumeric,
              child: const Text('应用数值'),
            ),
            TextButton(
              key: Key('pro-curve-${widget.curveKey}-add'),
              onPressed: () {
                c.addCurvePoint(widget.curveKey);
                setState(_syncInputs);
              },
              child: const Text('添加点'),
            ),
            TextButton(
              key: Key('pro-curve-${widget.curveKey}-delete'),
              onPressed: () {
                c.deleteCurvePoint(widget.curveKey, selected);
                setState(_syncInputs);
              },
              child: const Text('删除点'),
            ),
          ],
        ),
      ],
    );
  }

  void _selectNearest(Offset local, Size size, List<Map<String, double>> points) {
    var best = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final dx = points[i]['x']! * size.width - local.dx;
      final dy = (1 - points[i]['y']!) * size.height - local.dy;
      final dist = dx * dx + dy * dy;
      if (dist < bestDist) {
        bestDist = dist;
        best = i;
      }
    }
    selected = best;
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter(this.points, this.selected, this.evaluate);
  final List<Map<String, double>> points;
  final int selected;
  final double Function(double x) evaluate;
  @override
  void paint(Canvas canvas, Size size) {
    final axis = Paint()
      ..color = const Color(0xFF888888)
      ..strokeWidth = 1;
    canvas.drawRect(Offset.zero & size, axis..style = PaintingStyle.stroke);
    final path = Path();
    for (var i = 0; i <= 64; i++) {
      final x = i / 64;
      final y = evaluate(x).clamp(0.0, 1.0);
      final o = Offset(x * size.width, (1 - y) * size.height);
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF4FC3F7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var i = 0; i < points.length; i++) {
      final o = Offset(
        points[i]['x']! * size.width,
        (1 - points[i]['y']!) * size.height,
      );
      canvas.drawCircle(
        o,
        i == selected ? 8 : 6,
        Paint()..color = i == selected ? const Color(0xFFFFC107) : const Color(0xFFFFFFFF),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) => true;
}


class _CurveDragRecognizer extends OneSequenceGestureRecognizer {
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
  String get debugDescription => 'curve drag';

  @override
  void didStopTrackingLastPointer(int pointer) {}
}

