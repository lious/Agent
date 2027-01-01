/// Phase 6 creator-workflow panels. Web-safe: no dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_prefab_assets/studio_prefab_assets.dart' as prefab;

import 'effect_dependency_cascade.dart';
import 'phase6_caption_text_6sections_i18n.dart';
import 'professional_workbench_controller.dart';
import 'professional_nle_adapter.dart';
import 'workbench_editing_bay_theme.dart';

Widget _p6SelectChip({
  required Key key,
  required String label,
  required bool selected,
  required VoidCallback onTap,
}) {
  return Builder(
    builder: (context) {
      final palette = EditingBayPalette.of(context);
      return Padding(
        padding: const EdgeInsets.only(right: 6, bottom: 6),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: key,
            splashFactory: NoSplash.splashFactory,
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Ink(
              decoration: BoxDecoration(
                color: selected
                    ? Color(palette.accent).withValues(alpha: 0.24)
                    : Color(palette.surfaceRaised),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected
                      ? Color(palette.accent)
                      : Color(palette.hairline),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      );
    },
  );
}

List<Widget> phase6SilenceAndTextWidgets(ProfessionalWorkbenchController c) => [
  Builder(
    builder: (context) {
      final t = Phase6CaptionText6SectionsI18n.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text(t.p6RoughCutTitle, key: const Key('p6-roughcut-title')),
          Directionality(
            key: const Key('c52_p6_silence_text_technical_ltr'),
            textDirection: TextDirection.ltr,
            child: const Text('RMS/dBFS · Whisper · NON_ASR_SILENCE'),
          ),
          Text(t.p6SilenceEnergyDesc),
          Wrap(
            children: [
              OutlinedButton(
                key: const Key('p6-silence-detect'),
                onPressed: c.detectSilenceCandidates,
                child: Text(t.p6SilenceDetectBtn),
              ),
              OutlinedButton(
                key: const Key('p6-silence-apply'),
                onPressed: c.applySilenceRipple,
                child: Text(t.p6SilenceApplyBtn),
              ),
              OutlinedButton(
                key: const Key('p6-whisper-asr'),
                onPressed: () {
                  c.runLocalWhisperAsr();
                },
                child: Text(t.p6WhisperAsrBtn),
              ),
            ],
          ),
          Text(
            c.asrTranscriber.supportsLocalInference
                ? (c.asrNote ?? c.asrTranscriber.capabilityNote)
                : c.asrTranscriber.capabilityNote,
            key: const Key('p6-whisper-asr-note'),
          ),
          if (c.silenceNote != null)
            Text(c.silenceNote!, key: const Key('p6-silence-note')),
          if (c.silenceResult != null)
            Text(
              t.p6CandidateCount(c.silenceResult!.candidates.length),
              key: const Key('p6-silence-count'),
            ),
          const SizedBox(height: 8),
          Text(t.p6WordDeleteDesc),
          Wrap(
            children: [
              for (var i = 0; i < c.caption().words.length; i++)
                _p6SelectChip(
                  key: Key('p6-word-$i'),
                  label: c.caption().words[i].text,
                  selected: c.selectedWordIndexes.contains(i),
                  onTap: () => c.toggleWordSelection(i),
                ),
            ],
          ),
          OutlinedButton(
            key: const Key('p6-word-delete'),
            onPressed: c.applyWordDeletes,
            child: Text(t.p6WordDeleteBtn),
          ),
          if (c.textEditNote != null)
            Text(c.textEditNote!, key: const Key('p6-text-edit-note')),
        ],
      );
    },
  ),
];

List<Widget> phase6ReframeWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 6 · 多平台重构图', key: Key('p6-reframe-title')),
  const Text('规则裁切框 + MotionTrackPath；非通用 AI 主体检测。'),
  Wrap(
    children: [
      for (final key in ['16:9', '9:16', '1:1', '4:5'])
        _p6SelectChip(
          key: Key('p6-aspect-$key'),
          label: key,
          selected: c.aspectTargetKey == key,
          onTap: () => c.setAspectTarget(key),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p6-reframe-plan'),
    onPressed: c.planAutoReframe,
    child: const Text('生成 AutoReframe 裁切框'),
  ),
  OutlinedButton(
    key: const Key('p7-vision-track'),
    onPressed: () {
      c.runLocalVisionTrack();
    },
    child: const Text('本地视觉主体追踪'),
  ),
  Text(
    key: const Key('p7-vision-track-note'),
    c.visionTracker.isAvailable
        ? (c.visionNote ?? c.visionTracker.availabilityNote)
        : c.visionTracker.availabilityNote,
  ),
  if (c.reframeNote != null)
    Text(c.reframeNote!, key: const Key('p6-reframe-note')),
];

List<Widget> phase6LoudnessWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 6 · 平台 LUFS 标准化', key: Key('p6-loudness-title')),
  const Text('规划 loudnorm 参数与缓存指纹；测量≠平台过审。'),
  Wrap(
    children: [
      for (final preset in [
        ('youtube', 'YouTube (-14)'),
        ('apple-podcasts', 'Podcasts (-16)'),
        ('ebu-r128', 'EBU R128 (-23)'),
      ])
        _p6SelectChip(
          key: Key('p6-lufs-${preset.$1}'),
          label: preset.$2,
          selected: c.loudnessPresetId == preset.$1,
          onTap: () => c.setLoudnessPreset(preset.$1),
        ),
    ],
  ),
  if (c.loudnessNote != null)
    Text(c.loudnessNote!, key: const Key('p6-loudness-note')),
];

List<Widget> phase6BrandWidgets(ProfessionalWorkbenchController c) => [
  const Text('Phase 6 · Brand Kit / 参数化标题卡', key: Key('p6-brand-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p6-brand-starter'),
        label: 'Studio Starter',
        selected: c.brandKitChoice == 'starter',
        onTap: () => c.selectBrandKit('starter'),
      ),
      _p6SelectChip(
        key: const Key('p6-brand-incomplete'),
        label: '缺字体策略（拒签）',
        selected: c.brandKitChoice == 'incomplete',
        onTap: () => c.selectBrandKit('incomplete'),
      ),
    ],
  ),
  Wrap(
    children: [
      for (final t in prefab.BuiltInTitleCardTemplates.all)
        _p6SelectChip(
          key: Key('p6-title-${t.id}'),
          label: t.name,
          selected: c.brandTemplateId == t.id,
          onTap: () => c.selectBrandTemplate(t.id),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p6-brand-apply'),
    onPressed: c.applyBrandKit,
    child: const Text('一键套用 Brand Kit'),
  ),
  if (c.brandNote != null) Text(c.brandNote!, key: const Key('p6-brand-note')),
  if (c.brandApplyResult != null)
    Text(
      'Diff 条目：${c.brandApplyResult!.diff.changes.length}',
      key: const Key('p6-brand-diff'),
    ),
];

/// Monitor toolbar: aspect + safe-zone overlay painter.
class Phase6MonitorOverlayBar extends StatelessWidget {
  const Phase6MonitorOverlayBar({super.key, required this.controller});
  final ProfessionalWorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    // User t506u: keep aspect / safe-zone selection chips only. Do not draw the
    // separate 180×120「预览叠层」schematic — it is not a program frame.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          const Text('画幅'),
          for (final key in ['16:9', '9:16', '1:1', '4:5'])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _p6SelectChip(
                key: Key('p6-monitor-aspect-$key'),
                label: key,
                selected: c.aspectTargetKey == key,
                onTap: () => c.setAspectTarget(key),
              ),
            ),
          const SizedBox(width: 8),
          const Text('安全区'),
          for (final spec in motion.PlatformSafeZoneSpec.all)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _p6SelectChip(
                key: Key('p6-safe-${spec.id.name}'),
                label: spec.displayName,
                selected: c.safeZoneKey == spec.id.name,
                onTap: () => c.setSafeZone(
                  c.safeZoneKey == spec.id.name ? null : spec.id.name,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showPhase6ReviewDialog(
  BuildContext context,
  ProfessionalWorkbenchController c,
) async {
  c.session.openReviewRail();
}

List<Widget> phase6FiltergraphQueueWidgets(
  ProfessionalWorkbenchController c,
) => [
  const Divider(),
  const Text('Phase 6 · Filtergraph 覆盖摘要', key: Key('p6-filtergraph-title')),
  OutlinedButton(
    key: const Key('p6-filtergraph-compile'),
    onPressed: c.compileFiltergraphPreview,
    child: const Text('编译 filter_complex 预览'),
  ),
  if (c.filtergraphNote != null)
    Text(c.filtergraphNote!, key: const Key('p6-filtergraph-note')),
  if (c.filtergraphPlan != null) ...[
    Text(
      '已编译：${c.filtergraphPlan!.coverage.compiledOperators.join(", ")}',
      key: const Key('p6-filtergraph-compiled'),
    ),
    Text(
      '未支持：${c.filtergraphPlan!.coverage.unsupportedOperators.join(", ")}',
      key: const Key('p6-filtergraph-unsupported'),
    ),
    Text(
      c.filtergraphPlan!.filterComplex,
      key: const Key('p6-filtergraph-complex'),
      maxLines: 4,
      overflow: TextOverflow.ellipsis,
    ),
    Text(
      c.renderExecutor.supportsLocalEncode
          ? '桌面端可走 FfmpegRenderExecutor.executePlan 真实出片'
          : c.renderExecutor.capabilityNote,
      key: const Key('p6-filtergraph-executor'),
    ),
  ],
];


/// Keys for the inline Effect Dependency Chain section (Group A #4).
abstract final class EffectDependencyChainKeys {
  static const Key sectionKey = Key('a4-effect-dependency-chain-section');
  static const Key statusBannerKey = Key('a4-effect-dependency-status-banner');
  static const Key rerunDownstreamButtonKey = Key(
    'a4-effect-dependency-rerun-downstream',
  );
  static const Key autoRerunToggleKey = Key('a4-effect-dependency-auto-rerun');
  static const Key cancelButtonKey = Key('a4-effect-dependency-cancel');
  static const Key retryButtonKey = Key('a4-effect-dependency-retry');

  static Key nodeRowKey(String nodeId) => Key('a4-effect-node-$nodeId');
}

int _cascadeStatusColorHex(
  EffectCascadeNodeStatus status,
  EditingBayPalette palette,
) {
  return switch (status) {
    EffectCascadeNodeStatus.upToDate => palette.statusOk,
    EffectCascadeNodeStatus.stale => palette.statusWarn,
    EffectCascadeNodeStatus.queued => palette.textSecondary,
    EffectCascadeNodeStatus.running => palette.statusInfo,
    EffectCascadeNodeStatus.failed ||
    EffectCascadeNodeStatus.upstreamUnavailable ||
    EffectCascadeNodeStatus.processorUnavailable =>
      palette.statusError,
  };
}

Widget _cascadeActionButton({
  required Key key,
  required String label,
  required VoidCallback? onPressed,
}) {
  return ConstrainedBox(
    constraints: const BoxConstraints(
      minWidth: EditingBayTokens.minTouch,
      minHeight: EditingBayTokens.minTouch,
    ),
    child: OutlinedButton(key: key, onPressed: onPressed, child: Text(label)),
  );
}

List<Widget> phase8EffectDependencyChainWidgets(
  ProfessionalWorkbenchController c,
) {
  final cascade = c.effectDependencyCascade;
  return [
    const Divider(),
    Builder(
      builder: (context) => ListenableBuilder(
        listenable: cascade,
        builder: (context, _) {
          final palette = EditingBayPalette.of(context);
          final currentClipId = c.clipId;
          final nodes = cascade.nodesForClip(currentClipId);
          final hasProcessor = cascade.processor?.isAvailable ?? false;
          final busy = cascade.isCascadeBusyForClip(currentClipId);
          final hasProblem = nodes.any(
            (n) =>
                n.status == EffectCascadeNodeStatus.failed ||
                n.status == EffectCascadeNodeStatus.upstreamUnavailable ||
                n.status == EffectCascadeNodeStatus.processorUnavailable ||
                (n.staleReason?.contains('已取消') ?? false) ||
                (n.staleReason?.contains('FIELD_LOCKED') ?? false),
          );
          final banner =
              cascade.isWaitingForEditCommit
              ? '正在调整，应用后按最新效果更新'
              : cascade.lastStatusMessage ??
                    (hasProcessor
                        ? '本地效果链处理器已就绪，修改前置效果后下游将按依赖顺序自动更新'
                        : '当前平台不可用真实效果链处理（不回退原始媒体冒充成功）');
          return Container(
            key: EffectDependencyChainKeys.sectionKey,
            padding: const EdgeInsetsDirectional.all(10),
            decoration: BoxDecoration(
              color: Color(palette.surface),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Color(palette.hairline)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '效果依赖链（按叠加顺序执行）',
                  style: TextStyle(
                    color: Color(palette.textPrimary),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    key: EffectDependencyChainKeys.statusBannerKey,
                    banner,
                    style: TextStyle(
                      color: Color(
                        hasProcessor || cascade.lastStatusMessage != null
                            ? palette.textSecondary
                            : palette.statusWarn,
                      ),
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _cascadeActionButton(
                      key: EffectDependencyChainKeys.rerunDownstreamButtonKey,
                      label: '按依赖顺序重跑下游',
                      onPressed: cascade.hasStaleNodesForClip(currentClipId)
                          ? () {
                              cascade.rerunDownstreamForClip(currentClipId);
                            }
                          : null,
                    ),
                    Semantics(
                      button: true,
                      toggled: cascade.autoRerunEnabled,
                      label:
                          '自动重跑，${cascade.autoRerunEnabled ? '已开启' : '已关闭'}',
                      child: _cascadeActionButton(
                        key: EffectDependencyChainKeys.autoRerunToggleKey,
                        label: cascade.autoRerunEnabled ? '自动重跑：开' : '自动重跑：关',
                        onPressed: () {
                          cascade.autoRerunEnabled = !cascade.autoRerunEnabled;
                        },
                      ),
                    ),
                    _cascadeActionButton(
                      key: EffectDependencyChainKeys.cancelButtonKey,
                      label: '取消本次更新',
                      onPressed: busy
                          ? () => cascade.cancelCascadeForClip(currentClipId)
                          : null,
                    ),
                    _cascadeActionButton(
                      key: EffectDependencyChainKeys.retryButtonKey,
                      label: '重试更新此片段',
                      onPressed: hasProblem || cascade.hasStaleNodesForClip(currentClipId)
                          ? () => cascade.retryCascadeForClip(currentClipId)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final node in nodes)
                  Padding(
                    key: EffectDependencyChainKeys.nodeRowKey(node.nodeId),
                    padding: const EdgeInsetsDirectional.only(bottom: 4),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '#${node.topologicalIndex + 1} ${node.labelZh}',
                          style: TextStyle(
                            color: Color(palette.textPrimary),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          node.status.labelZh,
                          style: TextStyle(
                            color: Color(_cascadeStatusColorHex(node.status, palette)),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (node.staleReason != null &&
                            node.staleReason!.isNotEmpty)
                          Text(
                            node.staleReason!,
                            style: TextStyle(
                              color: Color(palette.statusWarn),
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
  ];
}

List<Widget> phase8MattingWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 8 · 本地人像抠像与背景替换', key: Key('p8-matting-title')),
  const Text('ONNX PP-HumanSeg；非云端抠像 API，真机后端未标通过。'),
  Wrap(
    children: [
      for (final mode in [
        ('solidColor', '纯色'),
        ('gaussianBlur', '高斯虚化'),
        ('customImage', '自定义背景'),
      ])
        _p6SelectChip(
          key: Key('p8-matting-mode-${mode.$1}'),
          label: mode.$2,
          selected: c.mattingBackgroundMode == mode.$1,
          onTap: () => c.setMattingBackgroundMode(mode.$1),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p8-matting-run'),
    onPressed: () {
      c.runLocalPortraitMatte();
    },
    child: const Text('一键本地人像抠像'),
  ),
  Text(
    key: const Key('p8-matting-note'),
    c.portraitMatter.isAvailable
        ? (c.mattingNote ?? c.portraitMatter.availabilityNote)
        : c.portraitMatter.availabilityNote,
  ),
  ...phase8EffectDependencyChainWidgets(c),
];

List<Widget> phase8VoiceEnhanceWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 8 · 本地语音降噪与人声增强', key: Key('p8-voice-title')),
  const Text('FFmpeg arnndn + Xiph RNNoise；Web 端诚实不可用。'),
  Wrap(
    children: [
      for (final preset in [
        ('podcast', '播客口播'),
        ('outdoor_interview', '户外采访'),
        ('strong_denoise', '强力降噪'),
        ('light_fidelity', '轻度保真'),
      ])
        _p6SelectChip(
          key: Key('p8-voice-preset-${preset.$1}'),
          label: preset.$2,
          selected: c.voiceEnhancePresetId == preset.$1,
          onTap: () => c.setVoiceEnhancePreset(preset.$1),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p8-voice-run'),
    onPressed: () {
      c.runLocalVoiceEnhance();
    },
    child: const Text('一键本地语音降噪'),
  ),
  Text(
    key: const Key('p8-voice-note'),
    c.voiceEnhancer.isAvailable
        ? (c.voiceEnhanceNote ?? c.voiceEnhancer.capabilityNote)
        : c.voiceEnhancer.capabilityNote,
  ),
];

List<Widget> phase8CaptionAiWidgets(ProfessionalWorkbenchController c) => [
  Builder(
    builder: (context) {
      final t = Phase6CaptionText6SectionsI18n.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text(t.p8CaptionAiTitle, key: const Key('p8-caption-ai-title')),
          Directionality(
            key: const Key('c52_p8_caption_ai_technical_ltr'),
            textDirection: TextDirection.ltr,
            child: const Text('Whisper · manualFields:PROTECTED'),
          ),
          Text(t.p8CaptionAiDesc),
          OutlinedButton(
            key: const Key('p8-caption-ai-run'),
            onPressed: c.runCaptionAiPostProcess,
            child: Text(t.p8CaptionAiRunBtn),
          ),
          if (c.captionAiNote != null)
            Text(c.captionAiNote!, key: const Key('p8-caption-ai-note')),
        ],
      );
    },
  ),
];

List<Widget> phase9SceneCutWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 9 · 镜头切点自动切分', key: Key('p9-scene-cut-title')),
  const Text('本地 HSV 帧差切点 + 时间轴切分计划；Web 端诚实不可用。'),
  OutlinedButton(
    key: const Key('p9-scene-cut-run'),
    onPressed: () {
      c.runLocalSceneCutDetect();
    },
    child: const Text('一键镜头切点检测 / 切分预览'),
  ),
  Text(
    key: const Key('p9-scene-cut-note'),
    c.sceneCutDetector.isAvailable
        ? (c.sceneCutNote ?? c.sceneCutDetector.availabilityNote)
        : c.sceneCutDetector.availabilityNote,
  ),
];

List<Widget> phase9CaptionTranslateWidgets(ProfessionalWorkbenchController c) =>
    [
      Builder(
        builder: (context) {
          final t = Phase6CaptionText6SectionsI18n.of(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(),
              Text(
                t.p9CaptionTranslateTitle,
                key: const Key('p9-caption-translate-title'),
              ),
              Directionality(
                key: const Key('c52_p9_caption_translate_technical_ltr'),
                textDirection: TextDirection.ltr,
                child: const Text('OFFLINE_TRANSLATE · SECONDARY_TRACK'),
              ),
              Text(t.p9CaptionTranslateDesc),
              OutlinedButton(
                key: const Key('p9-caption-translate-run'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () {
                  c.runLocalCaptionTranslate();
                },
                child: Text(
                  c.captionTranslator.isAvailable
                      ? t.p9CaptionTranslateAvailableBtn
                      : t.p9CaptionTranslateUnavailableBtn,
                ),
              ),
              Text(
                key: const Key('p9-caption-translate-note'),
                c.captionTranslator.isAvailable
                    ? (c.captionTranslateNote ??
                        c.captionTranslator.capabilityNote)
                    : c.captionTranslator.capabilityNote,
              ),
              if (c.hasPendingCaptionTranslation)
                Container(
                  key: const Key('p9-caption-translate-candidate'),
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).dividerColor),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.p9PendingCandidate(c.pendingCaptionTranslation)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton(
                            key: const Key('p9-caption-translate-confirm'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: c.confirmPendingCaptionTranslation,
                            child: Text(t.p9ConfirmWriteBtn),
                          ),
                          OutlinedButton(
                            key: const Key('p9-caption-translate-dismiss'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: c.dismissPendingCaptionTranslation,
                            child: Text(t.p9DismissCandidateBtn),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ];

List<Widget> phase9AiPipelineCompileWidgets(
  ProfessionalWorkbenchController c,
) => [
  const Divider(),
  const Text('Phase 9 · AI 全链路导出编译预览', key: Key('p9-ai-pipeline-title')),
  const Text('AiPipelineRenderCompiler 确定性 FFmpeg 参数摘要；不声称已完成真实导出。'),
  OutlinedButton(
    key: const Key('p9-ai-pipeline-compile'),
    onPressed: () {
      c.compileAiPipelinePreview(includeSubtitle: false);
    },
    child: const Text('编译 AI 全链路导出预览'),
  ),
  if (c.aiPipelineCompileNote != null)
    Text(c.aiPipelineCompileNote!, key: const Key('p9-ai-pipeline-note')),
];

List<Widget> phase10BeatSyncWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 10 · 音乐节拍自动卡点', key: Key('p10-beat-sync-title')),
  const Text('BeatSyncCutPlanner：按强拍/小节生成卡点切分预览与转场建议（纯 Dart 演示网格）。'),
  Wrap(
    spacing: 6,
    children: [
      for (final mode in const ['strongBeat', 'measure', 'everyBeat'])
        FilterChip(
          key: Key('p10-beat-sync-mode-$mode'),
          label: Text(mode),
          selected: c.beatSyncMode == mode,
          onSelected: (_) => c.setBeatSyncMode(mode),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p10-beat-sync-run'),
    onPressed: c.runBeatSyncCutPreview,
    child: const Text('生成卡点切分预览'),
  ),
  if (c.beatSyncNote != null)
    Text(c.beatSyncNote!, key: const Key('p10-beat-sync-note')),
];

List<Widget> phase10DeliveryMatrixWidgets(ProfessionalWorkbenchController c) =>
    [
      const Divider(),
      const Text(
        'Phase 10 · 多平台批量分发矩阵与导出前质检',
        key: Key('p10-delivery-matrix-title'),
      ),
      const Text(
        'BatchDeliveryMatrixPlanner + DeliveryPreflightChecker：YouTube 16:9 / TikTok 9:16 / Bilibili 60fps。',
      ),
      OutlinedButton(
        key: const Key('p10-delivery-matrix-run'),
        onPressed: c.runBatchDeliveryMatrixAndPreflight,
        child: const Text('一键生成分发矩阵与质检清单'),
      ),
      if (c.deliveryMatrixNote != null)
        Text(c.deliveryMatrixNote!, key: const Key('p10-delivery-matrix-note')),
    ];

List<Widget> phase10ProjectArchiveWidgets(
  ProfessionalWorkbenchController c,
) => [
  const Divider(),
  const Text('Phase 10 · 一键归档打包与跨机迁移校验', key: Key('p10-project-archive-title')),
  const Text(
    'ProjectArchivePlanner + ProjectArchiveVerifier：完整母版 / 余量裁剪剥离代理，相对路径重映射与 SHA-256。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final mode in const ['fullMaster', 'trimmedWithHandles'])
        FilterChip(
          key: Key('p10-archive-mode-$mode'),
          label: Text(mode),
          selected: c.archiveMode == mode,
          onSelected: (_) => c.setArchiveMode(mode),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p10-project-archive-run'),
    onPressed: c.runProjectArchivePlan,
    child: const Text('生成归档打包与校验计划'),
  ),
  if (c.archiveNote != null)
    Text(c.archiveNote!, key: const Key('p10-project-archive-note')),
];

List<Widget> phase11HardwareCodecWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 11 · 硬件编解码探测与自适应编码器', key: Key('p11-hw-codec-title')),
  Text(
    c.hardwareCodecStatusLabel,
    key: const Key('p11-hw-codec-status'),
  ),
  const Text(
    'AdaptiveEncoderPlanner：当前硬件编码未启用（不宣称硬件编解码或设备资格），输出编码器为软件编码 libx264；探测操作不写入撤销历史。',
  ),
  Wrap(
    spacing: 6,
    children: [
      FilterChip(
        key: const Key('p11-hw-codec-prefer-hw'),
        label: const Text('偏好硬件'),
        selected: c.preferHardwareEncoder,
        onSelected: (_) => c.setPreferHardwareEncoder(true),
      ),
      FilterChip(
        key: const Key('p11-hw-codec-prefer-sw'),
        label: const Text('偏好软件'),
        selected: !c.preferHardwareEncoder,
        onSelected: (_) => c.setPreferHardwareEncoder(false),
      ),
    ],
  ),
  OutlinedButton(
    key: const Key('p11-hw-codec-plan'),
    onPressed: c.planHardwareCodec,
    child: const Text('生成编码器规划'),
  ),
  if (c.hardwareCodecNote != null)
    Text(c.hardwareCodecNote!, key: const Key('p11-hw-codec-note')),
];

List<Widget> phase11ColorMatchWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 11 · 色彩空间映射与参考镜头配色', key: Key('p11-color-cst-title')),
  const Text(
    'ColorSpaceTransformSpec + ShotColorMatcher：Rec.709 / sRGB / Display P3 / Rec.2020 HLG / Rec.2020 PQ / Log-to-Rec.709，带色域与 HDR 警告。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final id in const [
        'rec709',
        'srgb',
        'displayP3',
        'rec2020Hlg',
        'rec2020Pq',
        'logToRec709',
      ])
        FilterChip(
          key: Key('p11-color-cst-$id'),
          label: Text(id),
          selected: c.colorTransformId == id,
          onSelected: (_) => c.setColorTransformId(id),
        ),
    ],
  ),
  if (c.colorTransformNote != null)
    Text(c.colorTransformNote!, key: const Key('p11-color-cst-note')),
  const Text('参考镜头匹配强度'),
  Wrap(
    spacing: 6,
    children: [
      for (final entry in const [('0', 0.0), ('50', 0.5), ('100', 1.0)])
        FilterChip(
          key: Key('p11-color-match-strength-${entry.$1}'),
          label: Text('${entry.$1}%'),
          selected: (c.colorMatchStrength - entry.$2).abs() < 0.001,
          onSelected: (_) => c.setColorMatchStrength(entry.$2),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p11-color-match-run'),
    onPressed: c.runShotColorMatch,
    child: const Text('生成参考镜头配色预览'),
  ),
  if (c.colorMatchNote != null)
    Text(c.colorMatchNote!, key: const Key('p11-color-match-note')),
];

List<Widget> phase11CaptionQaWidgets(ProfessionalWorkbenchController c) => [
  Builder(
    builder: (context) {
      final t = Phase6CaptionText6SectionsI18n.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text(t.p11CaptionQaTitle, key: const Key('p11-caption-qa-title')),
          Directionality(
            key: const Key('c52_p11_caption_qa_technical_ltr'),
            textDirection: TextDirection.ltr,
            child: const Text('CaptionQaEngine · CPS/CPL · userEdited:SKIP'),
          ),
          Text(t.p11CaptionQaDesc),
          Wrap(
            spacing: 6,
            children: [
              for (final id in const ['netflix', 'youtube', 'shortVideoVertical'])
                FilterChip(
                  key: Key('p11-caption-qa-preset-$id'),
                  label: Text(id),
                  selected: c.captionQaPresetId == id,
                  onSelected: (_) => c.setCaptionQaPresetId(id),
                ),
            ],
          ),
          Wrap(
            spacing: 6,
            children: [
              OutlinedButton(
                key: const Key('p11-caption-qa-inspect'),
                onPressed: c.runCaptionQaInspect,
                child: Text(t.p11CaptionQaInspectBtn),
              ),
              OutlinedButton(
                key: const Key('p11-caption-qa-autofix'),
                onPressed: c.runCaptionAutoFix,
                child: Text(t.p11CaptionQaAutofixBtn),
              ),
            ],
          ),
          if (c.captionQaNote != null)
            Text(c.captionQaNote!, key: const Key('p11-caption-qa-note')),
        ],
      );
    },
  ),
];

List<Widget> phase12LoudnessBusWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 12 · 多声道母线混音与行业响度合规', key: Key('p12-loudness-title')),
  const Text(
    'LoudnessStandardPreset + MultiChannelBusMixer + LoudnessComplianceAuditor：'
    'EBU R128 / ATSC A/85 / YouTube / Apple 播客 / 短视频竖屏；对白 / 音乐 / 音效 / 主输出独奏静音与对白侧链闪避。演示测量值，非平台审核声明。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final preset in audio.LoudnessStandardPreset.catalog)
        FilterChip(
          key: Key('p12-loudness-preset-${preset.id}'),
          label: Text(preset.nameZh),
          selected: c.loudnessStandardId == preset.id,
          onSelected: (_) => c.setLoudnessStandardId(preset.id),
        ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final id in audio.MixBusId.all) ...[
        FilterChip(
          key: Key('p12-bus-mute-${id.id}'),
          label: Text('${id.id} 静音'),
          selected: c.busMuted[id] ?? false,
          onSelected: (v) => c.setBusMuted(id, v),
        ),
        FilterChip(
          key: Key('p12-bus-solo-${id.id}'),
          label: Text('${id.id} 独奏'),
          selected: c.busSolo[id] ?? false,
          onSelected: (v) => c.setBusSolo(id, v),
        ),
      ],
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      FilterChip(
        key: const Key('p12-bus-duck-on'),
        label: const Text('侧链闪避开'),
        selected: c.busDuckingEnabled,
        onSelected: (_) => c.setBusDuckingEnabled(true),
      ),
      FilterChip(
        key: const Key('p12-bus-duck-off'),
        label: const Text('侧链闪避关'),
        selected: !c.busDuckingEnabled,
        onSelected: (_) => c.setBusDuckingEnabled(false),
      ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      OutlinedButton(
        key: const Key('p12-bus-mix-run'),
        onPressed: c.runBusMixPreview,
        child: const Text('运行母线混音'),
      ),
      OutlinedButton(
        key: const Key('p12-loudness-audit'),
        onPressed: c.runLoudnessComplianceAudit,
        child: const Text('运行响度合规质检'),
      ),
    ],
  ),
  if (c.loudnessComplianceReport != null)
    Text(
      '合规标识：${c.loudnessComplianceReport!.status}',
      key: const Key('p12-loudness-badge'),
    ),
  if (c.busMixNote != null) Text(c.busMixNote!, key: const Key('p12-bus-note')),
  if (c.loudnessComplianceNote != null)
    Text(c.loudnessComplianceNote!, key: const Key('p12-loudness-note')),
];

List<Widget> phase12MulticamWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 12 · 多机位同步与实时切换', key: Key('p12-multicam-title')),
  const Text(
    'MulticamSyncPlanner + MulticamAngleSwitcher：时间码 / 音频峰值 / 打板对齐，音跟随画或锁定主音频，一键展平为时间线预览。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final id in const ['timecode', 'audioPeakOffset', 'clapMarker'])
        FilterChip(
          key: Key('p12-multicam-mode-$id'),
          label: Text(id),
          selected: c.multicamSyncModeId == id,
          onSelected: (_) => c.setMulticamSyncMode(id),
        ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      OutlinedButton(
        key: const Key('p12-multicam-sync'),
        onPressed: c.runMulticamSync,
        child: const Text('规划多机位同步'),
      ),
      FilterChip(
        key: const Key('p12-multicam-audio-follow'),
        label: const Text('音跟随画'),
        selected: c.multicamAudioFollowVideo,
        onSelected: (_) => c.setMulticamAudioFollowVideo(true),
      ),
      FilterChip(
        key: const Key('p12-multicam-audio-locked'),
        label: const Text('锁定主音频'),
        selected: !c.multicamAudioFollowVideo,
        onSelected: (_) => c.setMulticamAudioFollowVideo(false),
      ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final clip in c.multicamCandidateClips())
        FilterChip(
          key: Key('p12-multicam-angle-${clip.id}'),
          label: Text('机位 ${clip.label}'),
          selected: c.multicamActiveAngleId == clip.id,
          onSelected: (_) => c.setMulticamActiveAngle(clip.id),
        ),
      OutlinedButton(
        key: const Key('p12-multicam-flatten'),
        onPressed: c.flattenMulticamToTimeline,
        child: const Text('一键展平预览'),
      ),
      OutlinedButton(
        key: const Key('p12-multicam-flatten-confirm'),
        onPressed: c.confirmMulticamFlatten,
        child: const Text('确认展平写入时间线'),
      ),
    ],
  ),
  if (c.multicamSyncPlan != null)
    Text(
      '同步质量：${c.multicamSyncPlan!.quality.grade.name}',
      key: const Key('p12-multicam-quality'),
    ),
  if (c.multicamNote != null)
    Text(c.multicamNote!, key: const Key('p12-multicam-note')),
  if (c.multicamFlattenPreview.isNotEmpty)
    Text(
      '将生成的片段：${c.multicamFlattenPreview.join('；')}',
      key: const Key('p12-multicam-flatten-preview'),
    ),
];

List<Widget> phase12CompoundClipWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 12 · 复合片段与嵌套时间线', key: Key('p12-compound-title')),
  const Text('CompoundClipManager：选区打包为可复用复合片段、步入编辑传播、就地分解，以及循环嵌套防护。'),
  Wrap(
    spacing: 6,
    children: [
      OutlinedButton(
        key: const Key('p12-compound-pack'),
        onPressed: c.packCompoundClipPreview,
        child: const Text('打包复合片段'),
      ),
      OutlinedButton(
        key: const Key('p12-compound-stepin'),
        onPressed: c.stepInCompoundClipPreview,
        child: const Text('步入编辑传播'),
      ),
      OutlinedButton(
        key: const Key('p12-compound-decompose'),
        onPressed: c.decomposeCompoundClipPreview,
        child: const Text('就地分解'),
      ),
      OutlinedButton(
        key: const Key('p12-compound-cycle'),
        onPressed: c.probeCompoundClipCycle,
        child: const Text('循环嵌套检测'),
      ),
      OutlinedButton(
        key: const Key('p12-nest-enter'),
        onPressed: () => c.enterNestedEditable(),
        child: const Text('进入复合片段'),
      ),
      OutlinedButton(
        key: const Key('p12-nest-writeback'),
        onPressed: c.commitNestedExit,
        child: const Text('退出并写回父序列'),
      ),
      OutlinedButton(
        key: const Key('p12-nest-discard'),
        onPressed: c.discardNestedExit,
        child: const Text('放弃子序列改动退出'),
      ),
      for (final policy in const ['clamp', 'extend', 'ripple'])
        OutlinedButton(
          key: Key('p12-nest-policy-$policy'),
          onPressed: () => c.setNestedLengthPolicy(policy),
          child: Text('时长策略 $policy'),
        ),
    ],
  ),
  if (c.compoundClipNote != null)
    Text(c.compoundClipNote!, key: const Key('p12-compound-note')),
  if (c.nestedEntryStack.isNotEmpty)
    for (final row in c.nestedChildClipRows())
      Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '子序列片段 ${row['name']} · ${row['durationUs']}µs',
            key: Key('p12-nest-child-${row['id']}'),
          ),
          OutlinedButton(
            key: Key('p12-nest-child-shorter-${row['id']}'),
            onPressed: () => c.trimNestedChildClip(row['id']!, -1),
            child: const Text('子片段 −1帧'),
          ),
          OutlinedButton(
            key: Key('p12-nest-child-longer-${row['id']}'),
            onPressed: () => c.trimNestedChildClip(row['id']!, 1),
            child: const Text('子片段 +1帧'),
          ),
        ],
      ),
  Text(
    c.nestedEntryStack.isEmpty
        ? '嵌套路径：根序列'
        : '嵌套路径：${c.nestedEntryStack.map((f) => f.sequenceId).join(' / ')}',
    key: const Key('p12-nest-stack'),
  ),
];

List<Widget> phase12RoundtripWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 12 · 工程交换 Round-Trip 审计', key: Key('p12-roundtrip-title')),
  const Text(
    'InterchangeRoundtripProfile + RoundtripDiffAuditor / RoundtripStressRunner：'
    'FCPXML / OTIO / EDL 一键审计帧漂移预算、降级与不支持特性的中英双语告警。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final id in const ['fcpxml', 'otio', 'edl'])
        FilterChip(
          key: Key('p12-roundtrip-format-$id'),
          label: Text(id.toUpperCase()),
          selected: c.interchangeRoundtripFormatId == id,
          onSelected: (_) => c.setInterchangeRoundtripFormat(id),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p12-roundtrip-audit'),
    onPressed: c.runInterchangeRoundtripAudit,
    child: const Text('一键 Round-Trip 审计'),
  ),
  if (c.interchangeRoundtripNote != null)
    Text(c.interchangeRoundtripNote!, key: const Key('p12-roundtrip-note')),
];

List<Widget> phase13AudioFxChainWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 13 · 音频动态效果链', key: Key('p13-fx-title')),
  const Text(
    'AudioFxChainPlanner：Podcast Voice / Cinematic Dialogue / Clean Narration / '
    'Bright Vocal 预设，EQ / 门限 / 压缩 / De-Esser / 限幅可独立旁通，并实时预览编译后的 FFmpeg 滤镜图。'
    '演示规划器，不在工作台内启动 FFmpeg。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final preset in audio.AudioFxPreset.catalog)
        FilterChip(
          key: Key('p13-fx-preset-${preset.id}'),
          label: Text(preset.nameZh),
          selected: c.audioFxPresetId == preset.id,
          onSelected: (_) => c.setAudioFxPresetId(preset.id),
        ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final kind in const [
        'eq',
        'gate',
        'compressor',
        'deesser',
        'limiter',
      ])
        FilterChip(
          key: Key('p13-fx-bypass-$kind'),
          label: Text('$kind 旁通'),
          selected: c.audioFxStageBypass[kind] ?? false,
          onSelected: (v) => c.setAudioFxStageBypass(kind, v),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p13-fx-compile'),
    onPressed: c.compileAudioFxChain,
    child: const Text('编译滤镜图'),
  ),
  if (c.audioFxCompiled != null)
    Text(
      '滤镜图：${c.audioFxCompiled!.filterGraph}',
      key: const Key('p13-fx-graph'),
    ),
  if (c.audioFxChainNote != null)
    Text(c.audioFxChainNote!, key: const Key('p13-fx-note')),
];

List<Widget> phase13VectorMaskWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 13 · 矢量蒙版与跟踪遮罩', key: Key('p13-mask-title')),
  const Text('演示蒙版：仅演示，不写入撤销历史。', key: Key('d3-phase13-demo-mask')),
  const Text(
    'VectorMaskShape + VectorMaskStack + TrackedMaskPlanner：矩形 / 椭圆 / 三次贝塞尔路径，'
    '加 / 减 / 交布尔运算，羽化与反相，以及主体跟随预览。CPU 参考覆盖，非 GPU 栅格后端。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final id in const ['rectangle', 'ellipse', 'cubicBezierPath'])
        FilterChip(
          key: Key('p13-mask-kind-$id'),
          label: Text(id),
          selected: c.vectorMaskKindId == id,
          onSelected: (_) => c.setVectorMaskKind(id),
        ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final id in const ['add', 'subtract', 'intersect'])
        FilterChip(
          key: Key('p13-mask-op-$id'),
          label: Text(id),
          selected: c.maskBooleanOpId == id,
          onSelected: (_) => c.setMaskBooleanOp(id),
        ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      FilterChip(
        key: const Key('p13-mask-feather-on'),
        label: const Text('羽化开'),
        selected: c.vectorMaskFeatherEnabled,
        onSelected: (_) => c.setVectorMaskFeatherEnabled(true),
      ),
      FilterChip(
        key: const Key('p13-mask-feather-off'),
        label: const Text('羽化关'),
        selected: !c.vectorMaskFeatherEnabled,
        onSelected: (_) => c.setVectorMaskFeatherEnabled(false),
      ),
      FilterChip(
        key: const Key('p13-mask-invert-on'),
        label: const Text('反相开'),
        selected: c.vectorMaskInvert,
        onSelected: (_) => c.setVectorMaskInvert(true),
      ),
      FilterChip(
        key: const Key('p13-mask-invert-off'),
        label: const Text('反相关'),
        selected: !c.vectorMaskInvert,
        onSelected: (_) => c.setVectorMaskInvert(false),
      ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      OutlinedButton(
        key: const Key('p13-mask-preview'),
        onPressed: c.previewVectorMask,
        child: const Text('预览蒙版'),
      ),
      OutlinedButton(
        key: const Key('p13-mask-follow'),
        onPressed: c.previewVectorMask,
        child: const Text('主体跟随预览'),
      ),
    ],
  ),
  if (c.vectorMaskNote != null)
    Text(c.vectorMaskNote!, key: const Key('p13-mask-note')),
];

List<Widget> phase13KeyframeCurveWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 13 · 关键帧贝塞尔缓动求值', key: Key('p13-kf-title')),
  const Text('读取当前选中片段所选属性的真实曲线；无关键帧时显示空态。', key: Key('d3-phase13-curve-source')),
  const Text(
    'KeyframeEasingPreset + KeyframeCurveEvaluator：linear / hold / easeIn / easeOut / '
    'easeInOut / overshoot / customCubicBezier，按播放头进度实时读出值曲线与速度曲线采样。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final id in const [
        'linear',
        'hold',
        'easeIn',
        'easeOut',
        'easeInOut',
        'overshoot',
        'customCubicBezier',
      ])
        FilterChip(
          key: Key('p13-kf-easing-$id'),
          label: Text(id),
          selected: c.keyframeEasingId == id,
          onSelected: (_) => c.setKeyframeEasing(id),
        ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final entry in const [('0', 0.0), ('50', 0.5), ('100', 1.0)])
        FilterChip(
          key: Key('p13-kf-progress-${entry.$1}'),
          label: Text('${entry.$1}%'),
          selected: c.keyframeProgress == entry.$2,
          onSelected: (_) => c.setKeyframeProgress(entry.$2),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p13-kf-evaluate'),
    onPressed: c.evaluateKeyframeCurve,
    child: const Text('求值曲线'),
  ),
  if (c.keyframeEvaluatedValue != null)
    Text(
      '求值：${c.keyframeEvaluatedValue!.toStringAsFixed(4)}',
      key: const Key('p13-kf-value'),
    ),
  if (c.keyframeEvaluatedSpeed != null)
    Text(
      '速度：${c.keyframeEvaluatedSpeed!.toStringAsFixed(4)}/s',
      key: const Key('p13-kf-speed'),
    ),
  if (c.keyframeCurveNote != null)
    Text(c.keyframeCurveNote!, key: const Key('p13-kf-note')),
];

List<Widget> phase13SnapshotRecoveryWidgets(
  ProfessionalWorkbenchController c,
) => [
  const Divider(),
  const Text('Phase 13 · 工程快照对比与崩溃自愈', key: Key('p13-recovery-title')),
  const Text(
    'ProjectSnapshotDiffEngine + CrashRecoveryPlanner：对比 clips / captions / markers / '
    'tracks / metadata 的增删改与 canonical hash，审查自动保存健康度，并生成先保留脏状态到独立备份分支的非破坏性恢复计划。',
  ),
  Wrap(
    spacing: 6,
    children: [
      OutlinedButton(
        key: const Key('p13-recovery-diff'),
        onPressed: c.runProjectSnapshotDiff,
        child: const Text('对比工程快照'),
      ),
      OutlinedButton(
        key: const Key('p13-recovery-plan'),
        onPressed: c.runCrashRecoveryPlan,
        child: const Text('规划崩溃恢复'),
      ),
    ],
  ),
  if (c.projectSnapshotDiff != null)
    Text(
      '快照差异：+${c.projectSnapshotDiff!.stats.added} / '
      '-${c.projectSnapshotDiff!.stats.removed} / '
      '~${c.projectSnapshotDiff!.stats.modified} · '
      'hash=${c.projectSnapshotDiff!.canonicalHash}',
      key: const Key('p13-recovery-diff-badge'),
    ),
  if (c.session.autosaveRecords.isEmpty)
    const Text(
      '当前工程暂无自动保存记录',
      key: Key('p13-recovery-empty'),
    )
  else
    for (final rec in c.session.autosaveRecords)
      Row(
        key: Key('p13-recovery-record-${rec.id}'),
        children: [
          Expanded(
            child: Text('${rec.label}（#${rec.sequence}）'),
          ),
          TextButton(
            key: Key('p13-recovery-restore-${rec.id}'),
            onPressed: () => c.restoreAutosaveRecord(rec.id),
            child: const Text('恢复此快照'),
          ),
        ],
      ),
  if (c.crashRecoveryPlan != null)
    Text(
      '自动保存健康：valid=${c.crashRecoveryPlan!.validCount} '
      'truncated=${c.crashRecoveryPlan!.truncatedCount} '
      'corrupted=${c.crashRecoveryPlan!.corruptedCount}',
      key: const Key('p13-recovery-badge'),
    ),
  if (c.snapshotRecoveryNote != null)
    Text(c.snapshotRecoveryNote!, key: const Key('p13-recovery-note')),
];

List<Widget> phase14SpeedRampWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 14 · 变速与光流补帧', key: Key('p14-retime-title')),
  const Text(
    'SpeedRampRetimePlanner：0.5× 光流补帧 / 2.0× 近邻抽帧、定格与倒放预览，'
    '实时显示输出时长与编译后的 FFmpeg 视频 / 音频滤镜图。演示规划器（固定 2.0 秒示例，不读取工程片段、不启动 FFmpeg）。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final entry in const [
        ('slow-optical', '0.5× 光流'),
        ('fast-nearest', '2.0× 近邻'),
        ('freeze', '定格预览'),
        ('reverse', '倒放预览'),
      ])
        FilterChip(
          key: Key('p14-retime-preset-${entry.$1}'),
          label: Text(entry.$2),
          selected: c.retimePresetId == entry.$1,
          onSelected: (_) => c.setRetimePreset(entry.$1),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p14-retime-compile'),
    onPressed: c.compileSpeedRampRetime,
    child: const Text('编译变速规划'),
  ),
  if (c.retimePlan != null) ...[
    Text(
      '输出时长：${c.retimePlan!.outputDurationSec.toStringAsFixed(3)}s',
      key: const Key('p14-retime-duration'),
    ),
    Text(
      '视频滤镜：${c.retimePlan!.videoFilterGraph}',
      key: const Key('p14-retime-vf'),
    ),
    Text(
      '音频滤镜：${c.retimePlan!.audioFilterGraph}',
      key: const Key('p14-retime-af'),
    ),
  ],
  if (c.retimeNote != null)
    Text(c.retimeNote!, key: const Key('p14-retime-note')),
];

List<Widget> phase14SecondaryGradeWidgets(ProfessionalWorkbenchController c) =>
    [
      const Divider(),
      const Text('Phase 14 · 局部二级调色', key: Key('p14-grade-title')),
      const Text(
        'HslQualifierSpec + PowerWindowSpec + SecondaryColorGradeNode：'
        '肤色 / 天空 / 绿叶 / 全选 HSL 选区，圆形 / 线性渐变 / 多边形 Power Window，'
        '与 and / or / subtract 组合及反相遮罩预览。CPU 参考求值，非 GPU 调色后端。',
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final entry in const [
            ('skin', '肤色'),
            ('sky', '天空'),
            ('foliage', '绿叶'),
            ('full', '全选'),
          ])
            FilterChip(
              key: Key('p14-grade-qualifier-${entry.$1}'),
              label: Text(entry.$2),
              selected: c.secondaryQualifierId == entry.$1,
              onSelected: (_) => c.setSecondaryQualifier(entry.$1),
            ),
        ],
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final entry in const [
            ('circle', '圆形'),
            ('linear', '线性渐变'),
            ('polygon', '多边形'),
          ])
            FilterChip(
              key: Key('p14-grade-window-${entry.$1}'),
              label: Text(entry.$2),
              selected: c.powerWindowTypeId == entry.$1,
              onSelected: (_) => c.setPowerWindowType(entry.$1),
            ),
        ],
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final id in const ['and', 'or', 'subtract'])
            FilterChip(
              key: Key('p14-grade-combine-$id'),
              label: Text(id),
              selected: c.secondaryCombineId == id,
              onSelected: (_) => c.setSecondaryCombine(id),
            ),
          FilterChip(
            key: const Key('p14-grade-invert-on'),
            label: const Text('反相开'),
            selected: c.secondaryInvert,
            onSelected: (_) => c.setSecondaryInvert(true),
          ),
          FilterChip(
            key: const Key('p14-grade-invert-off'),
            label: const Text('反相关'),
            selected: !c.secondaryInvert,
            onSelected: (_) => c.setSecondaryInvert(false),
          ),
        ],
      ),
      OutlinedButton(
        key: const Key('p14-grade-preview'),
        onPressed: c.previewSecondaryGrade,
        child: const Text('预览二级调色'),
      ),
      if (c.secondaryMaskAlpha != null)
        Text(
          '遮罩 α：${c.secondaryMaskAlpha!.toStringAsFixed(3)}',
          key: const Key('p14-grade-mask'),
        ),
      if (c.secondaryGradeNote != null)
        Text(c.secondaryGradeNote!, key: const Key('p14-grade-note')),
    ];

List<Widget> phase14KineticTitleWidgets(ProfessionalWorkbenchController c) => [
  Builder(
    builder: (context) {
      final t = Phase6CaptionText6SectionsI18n.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text(t.p14KineticTitleTitle, key: const Key('p14-title-title')),
          Directionality(
            key: const Key('c52_p14_kinetic_title_technical_ltr'),
            textDirection: TextDirection.ltr,
            child: const Text('KineticTitleEvaluator · 16:9 · 9:16 · 1:1'),
          ),
          Text(t.p14KineticTitleDesc),
          Wrap(
            spacing: 6,
            children: [
              for (final template in motion.KineticTitleTemplate.builtInPresets)
                FilterChip(
                  key: Key('p14-title-template-${template.id}'),
                  label: Text(t.kineticTemplateLabel(template)),
                  selected: c.kineticTitleTemplateId == template.id,
                  onSelected: (_) => c.setKineticTitleTemplate(template.id),
                ),
            ],
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final entry in const [
                ('16x9', '16:9'),
                ('9x16', '9:16'),
                ('1x1', '1:1'),
              ])
                FilterChip(
                  key: Key('p14-title-aspect-${entry.$1}'),
                  label: Text(entry.$2),
                  selected: c.kineticTitleAspectId == entry.$1,
                  onSelected: (_) => c.setKineticTitleAspect(entry.$1),
                ),
              for (final id in const ['glyph', 'word'])
                FilterChip(
                  key: Key('p14-title-stagger-$id'),
                  label: Text(id),
                  selected: c.kineticTitleStaggerId == id,
                  onSelected: (_) => c.setKineticTitleStagger(id),
                ),
              for (final entry in const [('0', 0.0), ('50', 0.5), ('100', 1.0)])
                FilterChip(
                  key: Key('p14-title-progress-${entry.$1}'),
                  label: Text('${entry.$1}%'),
                  selected: c.kineticTitleProgress == entry.$2,
                  onSelected: (_) => c.setKineticTitleProgress(entry.$2),
                ),
            ],
          ),
          OutlinedButton(
            key: const Key('p14-title-evaluate'),
            onPressed: c.evaluateKineticTitle,
            child: Text(t.p14EvaluateBtn),
          ),
          if (c.kineticTitleFrame != null)
            Text(
              t.p14TransformPrefix(
                'template=${c.kineticTitleFrame!.templateId} · '
                'phase=${c.kineticTitleFrame!.phase.name} · '
                'units=${c.kineticTitleFrame!.units.length} · '
                'aspect=${c.kineticTitleFrame!.aspectRatio.name} · '
                'clamped=${c.kineticTitleFrame!.wasAnchorClampedToSafeArea}',
              ),
              key: const Key('p14-title-summary'),
            ),
          if (c.kineticTitleNote != null)
            Text(c.kineticTitleNote!, key: const Key('p14-title-note')),
        ],
      );
    },
  ),
];

List<Widget> phase14ReviewCommentsWidgets(
  ProfessionalWorkbenchController c,
) => [
  const Divider(),
  const Text('Phase 14 · 时间码评审批注', key: Key('p14-review-title')),
  const Text(
    'ReviewCommentItem + ReviewChecklistManager：离线评审批注线程，'
    '按状态筛选，一键解决，并确定性导出 Markdown / CSV / CMX 3600 EDL 预览。'
    '文档层清单，非云端协同审片服务。',
  ),
  Wrap(
    spacing: 6,
    children: [
      for (final entry in const [
        ('all', '全部'),
        ('unresolved', '未解决'),
        ('open', '待处理'),
        ('resolved', '已解决'),
      ])
        FilterChip(
          key: Key('p14-review-filter-${entry.$1}'),
          label: Text(entry.$2),
          selected: c.reviewFilterStatusId == entry.$1,
          onSelected: (_) => c.setReviewFilter(entry.$1),
        ),
    ],
  ),
  Wrap(
    spacing: 6,
    children: [
      OutlinedButton(
        key: const Key('p14-review-seed'),
        onPressed: c.seedReviewChecklist,
        child: const Text('载入审片清单'),
      ),
      OutlinedButton(
        key: const Key('p14-review-add'),
        onPressed: c.addReviewComment,
        child: const Text('添加批注'),
      ),
      OutlinedButton(
        key: const Key('p14-review-resolve'),
        onPressed: c.resolveReviewComment,
        child: const Text('标记已解决'),
      ),
      OutlinedButton(
        key: const Key('p14-review-export-markdown'),
        onPressed: () => c.exportReviewChecklist('markdown'),
        child: const Text('导出 Markdown'),
      ),
      OutlinedButton(
        key: const Key('p14-review-export-csv'),
        onPressed: () => c.exportReviewChecklist('csv'),
        child: const Text('导出 CSV'),
      ),
      OutlinedButton(
        key: const Key('p14-review-export-edl'),
        onPressed: () => c.exportReviewChecklist('edl'),
        child: const Text('导出 EDL'),
      ),
    ],
  ),
  if (c.reviewChecklist != null)
    Text(
      '清单：total=${c.reviewFilteredThreads.length} · '
      'unresolved=${c.reviewChecklist!.stats().unresolvedCount} · '
      'hash=${c.reviewChecklist!.canonicalHash}',
      key: const Key('p14-review-badge'),
    ),
  if (c.reviewChecklistExportPreview != null)
    Text(c.reviewChecklistExportPreview!, key: const Key('p14-review-export')),
  if (c.reviewNote != null)
    Text(c.reviewNote!, key: const Key('p14-review-note')),
];

List<Widget> phase15AutoDuckingWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 15 · 音频侧链闪避', key: Key('p15-duck-title')),
  const Text('演示规划（固定 6.0 秒示例与 1.5–3.5 秒语音区间，不读取真实片段 PCM）', key: Key('d5-phase15-demo-duck')),
  Wrap(
    children: [
      for (final preset in audio.AutoDuckingPreset.catalog)
        _p6SelectChip(
          key: Key('p15-duck-preset-${preset.id}'),
          label: '${preset.nameZh} / ${preset.nameEn}',
          selected: c.autoDuckPresetId == preset.id,
          onTap: () => c.setAutoDuckPreset(preset.id),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p15-duck-compile'),
    onPressed: c.compileAutoDucking,
    child: const Text('编译闪避规划'),
  ),
  if (c.autoDuckPlan != null)
    Text(
      'sidechain=${c.autoDuckPlan!.sidechainFilterGraph}',
      key: const Key('p15-duck-graph'),
    ),
  if (c.autoDuckAudit != null)
    Text(
      'headroom=${c.autoDuckAudit!.duckingHeadroomDb.toStringAsFixed(1)}dB · '
      'status=${c.autoDuckAudit!.status.id}',
      key: const Key('p15-duck-audit'),
    ),
  if (c.autoDuckNote != null)
    Text(c.autoDuckNote!, key: const Key('p15-duck-note')),
];

List<Widget> phase15FilmOpticalWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 15 · 胶片与光学模拟', key: Key('p15-look-title')),
  Wrap(
    children: [
      for (final preset in color.FilmStockLookPreset.builtIn)
        _p6SelectChip(
          key: Key('p15-look-preset-${preset.id}'),
          label: preset.nameZh,
          selected: c.filmLookPresetId == preset.id,
          onTap: () => c.setFilmLookPreset(preset.id),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p15-look-preview'),
    onPressed: c.previewFilmOpticalLook,
    child: const Text('预览光学管线'),
  ),
  if (c.filmLookUniformCount != null)
    Text(
      'uniforms=${c.filmLookUniformCount}',
      key: const Key('p15-look-uniforms'),
    ),
  if (c.filmLookSample != null)
    Text(
      'out='
      '(${c.filmLookSample!.r.toStringAsFixed(3)},'
      '${c.filmLookSample!.g.toStringAsFixed(3)},'
      '${c.filmLookSample!.b.toStringAsFixed(3)}) · '
      'luma=${c.filmLookSample!.rec709Luminance.toStringAsFixed(3)}',
      key: const Key('p15-look-sample'),
    ),
  if (c.filmLookNote != null)
    Text(c.filmLookNote!, key: const Key('p15-look-note')),
];

List<Widget> phase15CameraTransitionWidgets(
  ProfessionalWorkbenchController c,
) => [
  const Divider(),
  const Text('Phase 15 · 3D 摄像机与转场', key: Key('p15-cam-title')),
  Wrap(
    children: [
      for (final entry in const [('0', 0.0), ('50', 0.5), ('100', 1.0)])
        _p6SelectChip(
          key: Key('p15-cam-progress-${entry.$1}'),
          label: '路径 ${entry.$1}%',
          selected: c.cameraProgress == entry.$2,
          onTap: () => c.setCameraProgress(entry.$2),
        ),
    ],
  ),
  Wrap(
    children: [
      for (final preset in motion.TransitionShaderSpec.builtInPresets)
        _p6SelectChip(
          key: Key('p15-cam-transition-${preset.id}'),
          label: preset.nameZh,
          selected: c.transitionPresetId == preset.id,
          onTap: () => c.setTransitionPreset(preset.id),
        ),
    ],
  ),
  Wrap(
    children: [
      for (final entry in const [('0', 0.0), ('50', 0.5), ('100', 1.0)])
        _p6SelectChip(
          key: Key('p15-cam-tprogress-${entry.$1}'),
          label: '转场 ${entry.$1}%',
          selected: c.transitionProgress == entry.$2,
          onTap: () => c.setTransitionProgress(entry.$2),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p15-cam-evaluate'),
    onPressed: c.evaluateCameraPath,
    child: const Text('求值摄像机与转场'),
  ),
  if (c.cameraEvaluation != null)
    Text(
      'pose=('
      '${c.cameraEvaluation!.x.toStringAsFixed(3)},'
      '${c.cameraEvaluation!.y.toStringAsFixed(3)},'
      '${c.cameraEvaluation!.z.toStringAsFixed(3)}) · '
      'yaw=${c.cameraEvaluation!.yawDeg.toStringAsFixed(2)} · '
      'blur=${c.cameraEvaluation!.motionBlurIntensity.toStringAsFixed(3)}',
      key: const Key('p15-cam-pose'),
    ),
  if (c.transitionUniforms != null)
    Text(
      'transition=${c.transitionUniforms!.presetId} · '
      'uniforms=${c.transitionUniforms!.uniforms.length} · '
      'mix=${c.transitionUniforms!.uniforms['u_mix']!.toStringAsFixed(3)} · '
      'weight=${c.transitionUniforms!.motionBlurWeight.toStringAsFixed(3)}',
      key: const Key('p15-cam-uniforms'),
    ),
  if (c.cameraNote != null) Text(c.cameraNote!, key: const Key('p15-cam-note')),
];

List<Widget> phase15MultilocaleSubtitleWidgets(
  ProfessionalWorkbenchController c,
) => [
  Builder(
    builder: (context) {
      final t = Phase6CaptionText6SectionsI18n.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text(t.p15SubtitleTitle, key: const Key('p15-sub-title')),
          Directionality(
            key: const Key('c52_p15_multilocale_subtitle_technical_ltr'),
            textDirection: TextDirection.ltr,
            child: const Text('SRT · WebVTT · ASS · BCP-47 · RTL/LTR'),
          ),
          Wrap(
            children: [
              for (final code in const ['en-US', 'zh-Hans', 'ar-SA'])
                _p6SelectChip(
                  key: Key('p15-sub-locale-$code'),
                  label: t.p15LocaleChipLabel(code),
                  selected: c.subtitleLocaleId == code,
                  onTap: () => c.setSubtitleLocale(code),
                ),
            ],
          ),
          Wrap(
            children: [
              OutlinedButton(
                key: const Key('p15-sub-seed'),
                onPressed: c.seedSubtitleLocalization,
                child: Text(t.p15SeedBtn),
              ),
              OutlinedButton(
                key: const Key('p15-sub-glossary'),
                onPressed: c.checkSubtitleGlossary,
                child: Text(t.p15GlossaryBtn),
              ),
              OutlinedButton(
                key: const Key('p15-sub-audit'),
                onPressed: c.auditSubtitleTiming,
                child: Text(t.p15AuditBtn),
              ),
              OutlinedButton(
                key: const Key('p15-sub-export-srt'),
                onPressed: () => c.exportSubtitleBundle('srt'),
                child: Text(t.p15ExportSrtBtn),
              ),
              OutlinedButton(
                key: const Key('p15-sub-export-vtt'),
                onPressed: () => c.exportSubtitleBundle('vtt'),
                child: Text(t.p15ExportVttBtn),
              ),
              OutlinedButton(
                key: const Key('p15-sub-export-ass'),
                onPressed: () => c.exportSubtitleBundle('ass'),
                child: Text(t.p15ExportAssBtn),
              ),
            ],
          ),
          if (c.subtitleSelectedTrack != null)
            Text(
              'track=${c.subtitleSelectedTrack!.trackId} · '
              'locale=${c.subtitleSelectedTrack!.locale} · '
              'rtl=${c.subtitleSelectedTrack!.isRtl} · '
              'cues=${c.subtitleSelectedTrack!.cues.length}',
              key: const Key('p15-sub-track'),
            ),
          if (c.subtitleGlossary != null)
            Text(
              'glossary=${c.subtitleGlossary!.glossaryId} · '
              'hits=${c.subtitleViolations.length}',
              key: const Key('p15-sub-glossary-badge'),
            ),
          if (c.subtitleAudit != null)
            Text(
              'audit=${c.subtitleAudit!.passed ? "pass" : "issues"} · '
              'errors=${c.subtitleAudit!.errorCount} · '
              'warnings=${c.subtitleAudit!.warningCount}',
              key: const Key('p15-sub-audit-badge'),
            ),
          if (c.subtitleExportPreview != null)
            Text(c.subtitleExportPreview!, key: const Key('p15-sub-export')),
          if (c.subtitleNote != null)
            Text(c.subtitleNote!, key: const Key('p15-sub-note')),
        ],
      );
    },
  ),
];

List<Widget> phase16BeatMarkerWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 16 · 音频节拍能量标点', key: Key('p16-beat-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p16-beat-meter-4-4'),
        label: '4/4 拍号',
        selected: c.beatMeterId == '4/4',
        onTap: () => c.setBeatMeter('4/4'),
      ),
      _p6SelectChip(
        key: const Key('p16-beat-meter-3-4'),
        label: '3/4 拍号',
        selected: c.beatMeterId == '3/4',
        onTap: () => c.setBeatMeter('3/4'),
      ),
    ],
  ),
  Wrap(
    children: [
      OutlinedButton(
        key: const Key('p16-beat-detect'),
        onPressed: c.detectBeatEnergyMarkers,
        child: const Text('检测节拍'),
      ),
      const SizedBox(width: 8),
      OutlinedButton(
        key: const Key('p16-beat-snap'),
        onPressed: c.snapBeats,
        child: const Text('时间吸附'),
      ),
    ],
  ),
  if (c.beatTrack != null)
    Text(
      'bpm=${c.beatTrack!.estimatedBpm.toStringAsFixed(2)} · '
      'beats=${c.beatTrack!.markers.length} · meter=${c.beatMeterId}',
      key: const Key('p16-beat-summary'),
    ),
  if (c.beatTrack != null)
    Text(
      'downbeats=${[for (final marker in c.beatTrack!.markers)
        if (marker.isDownbeat) marker.timeMs.toStringAsFixed(0)].join("/")}',
      key: const Key('p16-beat-downbeats'),
    ),
  if (c.beatSnapHit != null || c.beatSnapMissed != null)
    Text(
      'snap=${c.beatSnapHit?.timeMs.toStringAsFixed(1) ?? "none"} · '
      'miss=${c.beatSnapMissed ?? false}',
      key: const Key('p16-beat-snap-result'),
    ),
  if (c.beatNote != null) Text(c.beatNote!, key: const Key('p16-beat-note')),
];

List<Widget> phase16LutScopeWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 16 · 3D LUT 与示波器', key: Key('p16-lut-title')),
  Wrap(
    children: [
      for (final entry in const [
        ('identity', '恒等 LUT'),
        ('teal_orange_cinematic', '青橙电影'),
        ('warm_vintage_fade', '暖色复古淡出'),
      ])
        _p6SelectChip(
          key: Key('p16-lut-preset-${entry.$1}'),
          label: entry.$2,
          selected: c.lutPresetId == entry.$1,
          onTap: () => c.setLutPreset(entry.$1),
        ),
    ],
  ),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p16-scope-legal'),
        label: '合法灰场',
        selected: c.scopeFixtureId == 'legal',
        onTap: () => c.setScopeFixture('legal'),
      ),
      _p6SelectChip(
        key: const Key('p16-scope-illegal'),
        label: '超标黑白',
        selected: c.scopeFixtureId == 'illegal',
        onTap: () => c.setScopeFixture('illegal'),
      ),
    ],
  ),
  OutlinedButton(
    key: const Key('p16-lut-preview'),
    onPressed: c.previewLutAndScopes,
    child: const Text('预览 LUT 与示波器'),
  ),
  if (c.lutCubePreview != null)
    Text(c.lutCubePreview!, key: const Key('p16-lut-cube')),
  if (c.lutSample != null)
    Text(
      'sample=${c.lutSample!.r.toStringAsFixed(3)},'
      '${c.lutSample!.g.toStringAsFixed(3)},'
      '${c.lutSample!.b.toStringAsFixed(3)}',
      key: const Key('p16-lut-sample'),
    ),
  if (c.scopeReport != null)
    Text(
      'luma=${c.scopeReport!.lumaWaveform.avgLuma.first.toStringAsFixed(3)} · '
      'paradeR=${c.scopeReport!.rgbParade.red.mean.toStringAsFixed(3)} · '
      'chroma=${c.scopeReport!.vectorscope.maxChromaRadius.toStringAsFixed(3)} · '
      'legal=${c.scopeReport!.gamutAudit.isBroadcastLegal} · '
      'superBlack=${c.scopeReport!.gamutAudit.superBlackRatio.toStringAsFixed(2)} · '
      'superWhite=${c.scopeReport!.gamutAudit.superWhiteRatio.toStringAsFixed(2)}',
      key: const Key('p16-scope-summary'),
    ),
  if (c.lutNote != null) Text(c.lutNote!, key: const Key('p16-lut-note')),
];

List<Widget> phase16ThumbnailWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 16 · 跨平台封面自动构图', key: Key('p16-thumb-title')),
  Wrap(
    children: [
      for (final preset in motion.PlatformThumbnailPreset.builtInPresets)
        _p6SelectChip(
          key: Key('p16-thumb-preset-${preset.id}'),
          label: preset.nameZh,
          selected: c.thumbPresetId == preset.id,
          onTap: () => c.setThumbPreset(preset.id),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p16-thumb-compose'),
    onPressed: c.composeThumbnail,
    child: const Text('生成封面构图'),
  ),
  if (c.thumbPlan != null)
    Text(
      'preset=${c.thumbPlan!.presetId} · slot=${c.thumbPlan!.headline.ruleOfThirdsSlot} · '
      'collision=${c.thumbPlan!.collision.isCollisionFree ? "free" : "hit"} · '
      'subject=${c.thumbPlan!.collision.hasSubjectCollision} · '
      'exclusion=${c.thumbPlan!.collision.hasExclusionZoneCollision}',
      key: const Key('p16-thumb-collision'),
    ),
  if (c.thumbPlan != null)
    Text(
      'wcag=${c.thumbPlan!.readability.wcagLevel.name} · '
      'contrast=${c.thumbPlan!.readability.contrastRatio.toStringAsFixed(1)} · '
      '${c.thumbPlan!.readability.diagnosisZh}',
      key: const Key('p16-thumb-readability'),
    ),
  if (c.thumbNote != null) Text(c.thumbNote!, key: const Key('p16-thumb-note')),
];

List<Widget> phase16BrandKitWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 16 · 品牌套件与合规审计', key: Key('p16-brand-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p16-brand-preset-creator_clean_dark'),
        label: '创作者冷静暗调',
        selected: c.brandKitId == 'creator_clean_dark',
        onTap: () => c.setBrandKit('creator_clean_dark'),
      ),
      _p6SelectChip(
        key: const Key('p16-brand-preset-editorial_warm_light'),
        label: '编辑暖调浅底',
        selected: c.brandKitId == 'editorial_warm_light',
        onTap: () => c.setBrandKit('editorial_warm_light'),
      ),
    ],
  ),
  Wrap(
    children: [
      OutlinedButton(
        key: const Key('p16-brand-audit'),
        onPressed: () => c.auditBrandKit(),
        child: const Text('合规自检'),
      ),
      const SizedBox(width: 8),
      OutlinedButton(
        key: const Key('p16-brand-audit-fail'),
        onPressed: () => c.auditBrandKit(deviant: true),
        child: const Text('违规演示'),
      ),
    ],
  ),
  if (c.brandProfile != null)
    Text(
      'palette=${c.brandProfile!.palette.primary}/'
      '${c.brandProfile!.palette.background} · '
      'font=${c.brandProfile!.typography.primaryFontFamily} · '
      '${c.brandProfile!.displayName}',
      key: const Key('p16-brand-palette'),
    ),
  if (c.brandReport != null)
    Text(
      'verdict=${c.brandReport!.verdict.name} · '
      'fails=${c.brandReport!.stats.failCount} · '
      'warns=${c.brandReport!.stats.warnCount}',
      key: const Key('p16-brand-verdict'),
    ),
  if (c.brandReport != null)
    Text(
      'fixes=${[for (final finding in c.brandReport!.findings)
        if (finding.suggestion != null) finding].length}',
      key: const Key('p16-brand-fixes'),
    ),
  if (c.brandKitNote != null)
    Text(c.brandKitNote!, key: const Key('p16-brand-note')),
];

List<Widget> phase17StemMasteringWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 17 · 多轨分轨母带与 M&E 导出', key: Key('p17-stem-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p17-stem-template-youtube_creator_mix'),
        label: 'YouTube 混音',
        selected: c.stemTemplateId == 'youtube_creator_mix',
        onTap: () => c.setStemTemplate('youtube_creator_mix'),
      ),
      _p6SelectChip(
        key: const Key('p17-stem-template-podcast_dialogue_first'),
        label: 'Podcast 人声',
        selected: c.stemTemplateId == 'podcast_dialogue_first',
        onTap: () => c.setStemTemplate('podcast_dialogue_first'),
      ),
      _p6SelectChip(
        key: const Key('p17-stem-template-cinematic_trailer_wide'),
        label: '广播 M&E',
        selected: c.stemTemplateId == 'cinematic_trailer_wide',
        onTap: () => c.setStemTemplate('cinematic_trailer_wide'),
      ),
    ],
  ),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p17-stem-mute-on'),
        label: '静音对白',
        selected: c.stemDialogueMuted,
        onTap: () => c.setStemDialogueMuted(true),
      ),
      _p6SelectChip(
        key: const Key('p17-stem-mute-off'),
        label: '对白开启',
        selected: !c.stemDialogueMuted,
        onTap: () => c.setStemDialogueMuted(false),
      ),
      _p6SelectChip(
        key: const Key('p17-stem-gain-0'),
        label: '对白 0 dB',
        selected: c.stemDialogueGainDb == 0.0,
        onTap: () => c.setStemDialogueGain(0.0),
      ),
      _p6SelectChip(
        key: const Key('p17-stem-gain-plus'),
        label: '对白 +1.5 dB',
        selected: c.stemDialogueGainDb == 1.5,
        onTap: () => c.setStemDialogueGain(1.5),
      ),
    ],
  ),
  OutlinedButton(
    key: const Key('p17-stem-plan'),
    onPressed: c.planStemMastering,
    child: const Text('规划母带与 M&E'),
  ),
  if (c.stemPlan != null)
    Text(
      'audit=${c.stemPlan!.audit.status.id} · '
      'risk=${c.stemPlan!.audit.clippingRisk.id} · '
      'ceiling=${c.stemPlan!.audit.masterTruePeakCeilingDbTp.toStringAsFixed(1)} · '
      'muted=${c.stemDialogueMuted} · gain=${c.stemDialogueGainDb.toStringAsFixed(1)}',
      key: const Key('p17-stem-audit'),
    ),
  if (c.stemPlan != null)
    Text(
      'full=${c.stemPlan!.fullMaster.filterGraph}',
      key: const Key('p17-stem-full'),
    ),
  if (c.stemPlan != null)
    Text(
      'me=${c.stemPlan!.musicAndEffects.filterGraph}',
      key: const Key('p17-stem-me'),
    ),
  if (c.stemNote != null) Text(c.stemNote!, key: const Key('p17-stem-note')),
];

List<Widget> phase17BatchColorWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 17 · 跨镜头曝光与白平衡同步', key: Key('p17-batch-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p17-batch-hero-hero_neutral'),
        label: '参考中性灰',
        selected: c.batchHeroId == 'hero_neutral',
        onTap: () => c.setBatchHero('hero_neutral'),
      ),
      _p6SelectChip(
        key: const Key('p17-batch-hero-hero_warm'),
        label: '参考暖调',
        selected: c.batchHeroId == 'hero_warm',
        onTap: () => c.setBatchHero('hero_warm'),
      ),
    ],
  ),
  Wrap(
    children: [
      OutlinedButton(
        key: const Key('p17-batch-plan'),
        onPressed: c.planBatchColorSync,
        child: const Text('规划批量同步'),
      ),
      const SizedBox(width: 8),
      OutlinedButton(
        key: const Key('p17-batch-apply'),
        onPressed: c.applyBatchColorPreview,
        child: const Text('预览套用'),
      ),
    ],
  ),
  if (c.batchReport != null)
    Text(
      'hero=${c.batchReport!.heroShotId} · shots=${c.batchReport!.totalShots} · '
      'confidence=${c.batchReport!.averageConfidence.toStringAsFixed(2)} · '
      'before=${c.batchReport!.meanColorDeltaBefore.toStringAsFixed(3)} · '
      'after=${c.batchReport!.meanColorDeltaAfter.toStringAsFixed(3)} · '
      'convergence=${c.batchReport!.convergenceRatio.toStringAsFixed(3)} · '
      'applied=${c.batchApplied}',
      key: const Key('p17-batch-summary'),
    ),
  if (c.batchReport != null)
    Text(
      'corrections=${[for (final item in c.batchReport!.corrections) '${item.shotId}:EV=${item.exposureDeltaEv.toStringAsFixed(2)}/CCT=${item.temperatureDeltaKelvin.toStringAsFixed(0)}'].join(' · ')}',
      key: const Key('p17-batch-corrections'),
    ),
  if (c.batchNote != null) Text(c.batchNote!, key: const Key('p17-batch-note')),
];

List<Widget> phase17DataGraphicWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 17 · 数据驱动动态图形', key: Key('p17-graphic-title')),
  Wrap(
    children: [
      for (final preset in motion.DataGraphicWidgetSpec.builtInPresets)
        _p6SelectChip(
          key: Key('p17-graphic-preset-${preset.id}'),
          label: preset.nameZh,
          selected: c.graphicPresetId == preset.id,
          onTap: () => c.setGraphicPreset(preset.id),
        ),
    ],
  ),
  Wrap(
    children: [
      for (final aspect in const ['16:9', '9:16', '1:1'])
        _p6SelectChip(
          key: Key('p17-graphic-aspect-${aspect.replaceAll(':', '-')}'),
          label: aspect,
          selected: c.graphicAspectId == aspect,
          onTap: () => c.setGraphicAspect(aspect),
        ),
    ],
  ),
  Wrap(
    children: [
      for (final timeMs in const [0, 8000, 14000])
        _p6SelectChip(
          key: Key('p17-graphic-time-$timeMs'),
          label: '${timeMs ~/ 1000}s',
          selected: c.graphicTimeMs == timeMs,
          onTap: () => c.setGraphicTime(timeMs),
        ),
    ],
  ),
  OutlinedButton(
    key: const Key('p17-graphic-eval'),
    onPressed: c.evaluateDataGraphic,
    child: const Text('求值动态图形'),
  ),
  if (c.graphicFrame != null)
    Text(
      'preset=${c.graphicFrame!.specId} · aspect=${c.graphicFrame!.aspectRatio.id} · '
      't=${c.graphicFrame!.timeMs} · active=${c.graphicFrame!.isActive} · '
      'progress=${c.graphicFrame!.normalizedProgress.toStringAsFixed(3)} · '
      'opacity=${c.graphicFrame!.opacity.toStringAsFixed(2)} · '
      'canvas=${c.graphicFrame!.canvasWidthPx}x${c.graphicFrame!.canvasHeightPx}',
      key: const Key('p17-graphic-summary'),
    ),
  if (c.graphicFrame != null)
    Text(
      'chapter=${c.graphicFrame!.activeChapterTitle ?? "-"} · '
      'countdown=${c.graphicFrame!.formattedCountdown ?? "-"} · '
      'metric=${c.graphicFrame!.formattedMetric ?? "-"}',
      key: const Key('p17-graphic-text'),
    ),
  if (c.graphicNote != null)
    Text(c.graphicNote!, key: const Key('p17-graphic-note')),
];

List<Widget> phase17RelinkWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 17 · 缺媒重连与素材标签目录', key: Key('p17-relink-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p17-relink-filter-all'),
        label: '全部标签',
        selected: c.relinkFilter == 'all',
        onTap: () => c.setRelinkFilter('all'),
      ),
      _p6SelectChip(
        key: const Key('p17-relink-filter-interview'),
        label: 'interview',
        selected: c.relinkFilter == 'interview',
        onTap: () => c.setRelinkFilter('interview'),
      ),
    ],
  ),
  OutlinedButton(
    key: const Key('p17-relink-plan'),
    onPressed: c.planMediaRelink,
    child: const Text('规划重连与清单'),
  ),
  if (c.relinkPlan != null)
    Text(
      'matched=${c.relinkPlan!.summary.matchedCount} · '
      'ambiguous=${c.relinkPlan!.summary.ambiguousCount} · '
      'missing=${c.relinkPlan!.summary.missingCount} · '
      'conflicts=${c.relinkPlan!.summary.conflictCount}',
      key: const Key('p17-relink-summary'),
    ),
  if (c.relinkPlan != null)
    Text(
      'hits=${c.relinkHits.length} · filter=${c.relinkFilter} · '
      'ids=${[for (final entry in c.relinkHits) entry.assetId].join(",")}',
      key: const Key('p17-relink-hits'),
    ),
  if (c.relinkManifest != null)
    Text(
      'bundle=${c.relinkManifest!.summary.totalCount} · '
      'resolved=${c.relinkManifest!.summary.resolvedCount} · '
      'ambiguous=${c.relinkManifest!.summary.ambiguousCount} · '
      'missing=${c.relinkManifest!.summary.missingCount} · '
      'tagged=${c.relinkManifest!.summary.taggedCount}',
      key: const Key('p17-relink-bundle'),
    ),
  if (c.relinkNote != null)
    Text(c.relinkNote!, key: const Key('p17-relink-note')),
];

List<Widget> phase18JumpCutWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 18 · 智能静音与气口跳切', key: Key('p18-jump-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p18-jump-preset-podcast_tight'),
        label: '播客紧凑',
        selected: c.jumpCutPresetId == 'podcast_tight',
        onTap: () => c.setJumpCutPreset('podcast_tight'),
      ),
      _p6SelectChip(
        key: const Key('p18-jump-preset-youtube_talking_head'),
        label: 'YouTube 口播',
        selected: c.jumpCutPresetId == 'youtube_talking_head',
        onTap: () => c.setJumpCutPreset('youtube_talking_head'),
      ),
      _p6SelectChip(
        key: const Key('p18-jump-preset-interview_natural'),
        label: '访谈自然呼吸',
        selected: c.jumpCutPresetId == 'interview_natural',
        onTap: () => c.setJumpCutPreset('interview_natural'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p18-jump-plan'),
    onPressed: c.planSilenceJumpCut,
    child: const Text('规划跳切'),
  ),
  if (c.jumpCutPlan != null)
    Text(
      '保留 ${c.jumpCutPlan!.retainedSegments.length} 段 · '
      '输出 ${c.jumpCutPlan!.outputDurationMs.toStringAsFixed(3)} ms · '
      '节省 ${c.jumpCutPlan!.savedDurationMs.toStringAsFixed(3)} ms · '
      '压缩比 ${c.jumpCutPlan!.compressionRatio.toStringAsFixed(3)}',
      key: const Key('p18-jump-summary'),
    ),
  if (c.jumpCutPlan != null)
    Text(c.jumpCutPlan!.filterGraph, key: const Key('p18-jump-graph')),
  if (c.jumpCutNote != null)
    Text(c.jumpCutNote!, key: const Key('p18-jump-note')),
];

List<Widget> phase18MasterQcWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 18 · 播出与平台成片质检', key: Key('p18-qc-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p18-qc-profile-youtube_4k_web'),
        label: 'YouTube 4K',
        selected: c.qcProfileId == 'youtube_4k_web',
        onTap: () => c.setQcProfile('youtube_4k_web'),
      ),
      _p6SelectChip(
        key: const Key('p18-qc-profile-short_vertical_social'),
        label: '竖屏短视频',
        selected: c.qcProfileId == 'short_vertical_social',
        onTap: () => c.setQcProfile('short_vertical_social'),
      ),
      _p6SelectChip(
        key: const Key('p18-qc-profile-broadcast_ebu_r128'),
        label: '广播 EBU R128',
        selected: c.qcProfileId == 'broadcast_ebu_r128',
        onTap: () => c.setQcProfile('broadcast_ebu_r128'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p18-qc-analyze'),
    onPressed: c.analyzeMasterQc,
    child: const Text('运行质检'),
  ),
  if (c.qcReport != null)
    Text(
      '判定：${c.qcReport!.verdict.name.toUpperCase()}',
      key: const Key('p18-qc-verdict'),
    ),
  if (c.qcReport != null)
    Text(
      [
        for (final summary in c.qcReport!.categorySummaries)
          '${summary.category.name}:${summary.totalCount}'
              '(B${summary.blockerCount}/W${summary.warningCount}/I${summary.infoCount})',
      ].join(' · '),
      key: const Key('p18-qc-summary'),
    ),
  if (c.qcMarkdown != null)
    Text(c.qcMarkdown!, key: const Key('p18-qc-markdown')),
  if (c.qcNote != null) Text(c.qcNote!, key: const Key('p18-qc-note')),
];

List<Widget> phase18StabilizationWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 18 · 视频防抖与裁切预算', key: Key('p18-stab-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p18-stab-profile-handheld_natural'),
        label: '手持自然',
        selected: c.stabProfileId == 'handheld_natural',
        onTap: () => c.setStabProfile('handheld_natural'),
      ),
      _p6SelectChip(
        key: const Key('p18-stab-profile-gimbal_smooth'),
        label: '云台顺滑',
        selected: c.stabProfileId == 'gimbal_smooth',
        onTap: () => c.setStabProfile('gimbal_smooth'),
      ),
      _p6SelectChip(
        key: const Key('p18-stab-profile-locked_tripod'),
        label: '三脚架锁定',
        selected: c.stabProfileId == 'locked_tripod',
        onTap: () => c.setStabProfile('locked_tripod'),
      ),
      _p6SelectChip(
        key: const Key('p18-stab-profile-action_fast'),
        label: '运动快切',
        selected: c.stabProfileId == 'action_fast',
        onTap: () => c.setStabProfile('action_fast'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p18-stab-plan'),
    onPressed: c.planStabilization,
    child: const Text('规划防抖'),
  ),
  if (c.stabPlan != null)
    Text(
      '抖动降低 ${c.stabPlan!.jitterRmsReductionPercent.toStringAsFixed(1)}% · '
      '最小缩放 ${c.stabPlan!.requiredMinZoom.toStringAsFixed(3)}x · '
      '已用缩放 ${c.stabPlan!.appliedGlobalZoom.toStringAsFixed(3)}x · '
      '超预算 ${c.stabPlan!.budgetAlertFrames.length} 帧',
      key: const Key('p18-stab-summary'),
    ),
  if (c.stabPlan != null)
    Text(
      [
        for (final point in c.stabPlan!.tradeoffCurve)
          '${point.maxCropScale.toStringAsFixed(2)}x:'
              '${point.jitterRmsReductionPercent.toStringAsFixed(1)}%',
      ].join(' · '),
      key: const Key('p18-stab-tradeoff'),
    ),
  if (c.stabNote != null) Text(c.stabNote!, key: const Key('p18-stab-note')),
];

List<Widget> phase18PublishMetaWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 18 · 创作者发布元数据', key: Key('p18-publish-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p18-publish-platform-youtube_long'),
        label: 'YouTube 长视频',
        selected: c.publishPlatformId == 'youtube_long',
        onTap: () => c.setPublishPlatform('youtube_long'),
      ),
      _p6SelectChip(
        key: const Key('p18-publish-platform-tiktok_short'),
        label: 'TikTok',
        selected: c.publishPlatformId == 'tiktok_short',
        onTap: () => c.setPublishPlatform('tiktok_short'),
      ),
      _p6SelectChip(
        key: const Key('p18-publish-platform-instagram_reels'),
        label: 'Instagram Reels',
        selected: c.publishPlatformId == 'instagram_reels',
        onTap: () => c.setPublishPlatform('instagram_reels'),
      ),
      _p6SelectChip(
        key: const Key('p18-publish-platform-bilibili_video'),
        label: '哔哩哔哩',
        selected: c.publishPlatformId == 'bilibili_video',
        onTap: () => c.setPublishPlatform('bilibili_video'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p18-publish-build'),
    onPressed: c.buildPublishMetadata,
    child: const Text('生成发布套件'),
  ),
  if (c.publishChapters != null)
    Text(
      '章节：${c.publishChapters!.isValid ? "通过" : "失败"} · '
      '${c.publishChapters!.timestampFormat.pattern}\n'
      '${c.publishChapters!.chapterBlock}',
      key: const Key('p18-publish-chapters'),
    ),
  if (c.publishPlatform != null)
    Text(
      '平台：${c.publishPlatform!.spec.displayName} · '
      '${c.publishPlatform!.isValid ? "通过" : "失败"} · '
      '标题 ${c.publishPlatform!.title.length}/${c.publishPlatform!.spec.maxTitleChars} · '
      '简介 ${c.publishPlatform!.description.length}/${c.publishPlatform!.spec.maxDescriptionChars} · '
      '标签 ${c.publishPlatform!.tags.length}/${c.publishPlatform!.spec.maxTagCount}',
      key: const Key('p18-publish-platform'),
    ),
  if (c.publishMusic != null)
    Text(c.publishMusic!.creditBlock, key: const Key('p18-publish-credits')),
  if (c.publishNote != null)
    Text(c.publishNote!, key: const Key('p18-publish-note')),
];

List<Widget> phase19MulticamSyncWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 19 · 多机位时间码与音频对齐', key: Key('p19-sync-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p19-sync-strategy-timecode_first'),
        label: '时间码优先',
        selected: c.syncStrategyId == 'timecode_first',
        onTap: () => c.setMulticamStrategy('timecode_first'),
      ),
      _p6SelectChip(
        key: const Key('p19-sync-strategy-audio_waveform_xcorr'),
        label: '音频互相关',
        selected: c.syncStrategyId == 'audio_waveform_xcorr',
        onTap: () => c.setMulticamStrategy('audio_waveform_xcorr'),
      ),
      _p6SelectChip(
        key: const Key('p19-sync-strategy-hybrid_verify'),
        label: '混合校验',
        selected: c.syncStrategyId == 'hybrid_verify',
        onTap: () => c.setMulticamStrategy('hybrid_verify'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p19-sync-plan'),
    onPressed: c.planMulticamSync,
    child: const Text('规划对齐'),
  ),
  if (c.syncPlan != null)
    Text(
      [
        for (final alignment in c.syncPlan!.alignments)
          '${alignment.cameraId}: '
              '${alignment.relativeOffsetMs.toStringAsFixed(3)} ms / '
              '${alignment.offsetFrames.toStringAsFixed(3)} f / '
              '置信度 ${alignment.confidence.toStringAsFixed(4)}'
              '${alignment.isReference ? " (参考)" : ""}',
      ].join('\n'),
      key: const Key('p19-sync-offsets'),
    ),
  if (c.syncPlan != null)
    Text(
      c.syncPlan!.commonOverlap.hasCommonOverlap
          ? '公共重叠 ${c.syncPlan!.commonOverlap.commonOverlapStartMs.toStringAsFixed(3)}-'
                '${c.syncPlan!.commonOverlap.commonOverlapEndMs.toStringAsFixed(3)} ms · '
                '时长 ${c.syncPlan!.commonOverlap.commonOverlapDurationMs.toStringAsFixed(3)} ms'
          : '无公共重叠窗口',
      key: const Key('p19-sync-overlap'),
    ),
  if (c.syncNote != null) Text(c.syncNote!, key: const Key('p19-sync-note')),
];

List<Widget> phase19HighlightReelWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 19 · 高光钩子剪辑规划', key: Key('p19-hl-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p19-hl-preset-tiktok_30s_hook'),
        label: '抖音 30 秒',
        selected: c.highlightPresetId == 'tiktok_30s_hook',
        onTap: () => c.setHighlightPreset('tiktok_30s_hook'),
      ),
      _p6SelectChip(
        key: const Key('p19-hl-preset-youtube_shorts_60s'),
        label: 'Shorts 60 秒',
        selected: c.highlightPresetId == 'youtube_shorts_60s',
        onTap: () => c.setHighlightPreset('youtube_shorts_60s'),
      ),
      _p6SelectChip(
        key: const Key('p19-hl-preset-trailer_90s_arc'),
        label: '预告片 90 秒',
        selected: c.highlightPresetId == 'trailer_90s_arc',
        onTap: () => c.setHighlightPreset('trailer_90s_arc'),
      ),
      _p6SelectChip(
        key: const Key('p19-hl-pin'),
        label: '钩子置顶',
        selected: c.highlightPinHook,
        onTap: () => c.setHighlightPinHook(!c.highlightPinHook),
      ),
    ],
  ),
  TextButton(
    key: const Key('p19-hl-plan'),
    onPressed: c.planHighlightReel,
    child: const Text('规划高光'),
  ),
  if (c.highlightPlan != null)
    Text(
      [
        for (final segment in c.highlightPlan!.segments)
          '${segment.role.id}:${segment.segmentId}',
      ].join(' · '),
      key: const Key('p19-hl-segments'),
    ),
  if (c.highlightPlan != null)
    Text(
      '时长 ${c.highlightPlan!.totalReelDurationMs} ms · '
      '覆盖率 ${c.highlightPlan!.sourceCoverageRatio.toStringAsFixed(3)} · '
      '预算 ${c.highlightPlan!.budgetUtilizationRatio.toStringAsFixed(3)} · '
      '钩子置顶 ${c.highlightPlan!.hasPinnedHook}',
      key: const Key('p19-hl-summary'),
    ),
  if (c.highlightPlan != null)
    Text(c.highlightPlan!.ffmpegFilterGraph, key: const Key('p19-hl-graph')),
  if (c.highlightNote != null)
    Text(c.highlightNote!, key: const Key('p19-hl-note')),
];

List<Widget> phase19ProxyCacheWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 19 · 代理转码与缓存生命周期', key: Key('p19-proxy-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p19-proxy-policy-half_res_h264_fast'),
        label: '半分辨率 H.264',
        selected: c.proxyPolicyId == 'half_res_h264_fast',
        onTap: () => c.setProxyPolicy('half_res_h264_fast'),
      ),
      _p6SelectChip(
        key: const Key('p19-proxy-policy-quarter_res_mobile_edit'),
        label: '四分之一移动剪辑',
        selected: c.proxyPolicyId == 'quarter_res_mobile_edit',
        onTap: () => c.setProxyPolicy('quarter_res_mobile_edit'),
      ),
      _p6SelectChip(
        key: const Key('p19-proxy-policy-prores_proxy_1080p'),
        label: 'ProRes 1080p',
        selected: c.proxyPolicyId == 'prores_proxy_1080p',
        onTap: () => c.setProxyPolicy('prores_proxy_1080p'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p19-proxy-plan'),
    onPressed: c.planProxyCache,
    child: const Text('规划代理与缓存'),
  ),
  if (c.proxyPlan != null)
    Text(
      '跳过 ${c.proxyPlan!.summary.skipNotNeededCount} · '
      '复用 ${c.proxyPlan!.summary.reuseValidCount} · '
      '新建 ${c.proxyPlan!.summary.generateNewCount} · '
      '重建 ${c.proxyPlan!.summary.rebuildStaleCount} · '
      '净增量 ${c.proxyPlan!.summary.estimatedNetDeltaBytes} 字节 · '
      '队列 ${[for (final job in c.proxyPlan!.jobs) '${job.assetId}:${job.action.name}'].join(",")}',
      key: const Key('p19-proxy-queue'),
    ),
  if (c.cachePlan != null)
    Text(
      '配额 ${c.cachePlan!.quotaSatisfied ? "满足" : "仍超限"} · '
      '扫描 ${c.cachePlan!.scannedBytes} · '
      '回收 ${c.cachePlan!.reclaimedBytes} · '
      '保留 ${c.cachePlan!.retainedBytes} · '
      '驱逐 ${[for (final decision in c.cachePlan!.decisions)
        if (decision.evicted) '${decision.entry.entryId}:${decision.reason!.name}'].join(",")}',
      key: const Key('p19-proxy-eviction'),
    ),
  if (c.proxyNote != null) Text(c.proxyNote!, key: const Key('p19-proxy-note')),
];

List<Widget> phase19ExportBudgetWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 19 · 导出体积预算与画质对比', key: Key('p19-budget-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p19-budget-preset-discord_25mb'),
        label: 'Discord 25MB',
        selected: c.exportPresetId == 'discord_25mb',
        onTap: () => c.setExportPreset('discord_25mb'),
      ),
      _p6SelectChip(
        key: const Key('p19-budget-preset-email_50mb'),
        label: '邮件 50MB',
        selected: c.exportPresetId == 'email_50mb',
        onTap: () => c.setExportPreset('email_50mb'),
      ),
      _p6SelectChip(
        key: const Key('p19-budget-preset-tiktok_vertical_1080p'),
        label: 'TikTok 竖屏',
        selected: c.exportPresetId == 'tiktok_vertical_1080p',
        onTap: () => c.setExportPreset('tiktok_vertical_1080p'),
      ),
      _p6SelectChip(
        key: const Key('p19-budget-preset-youtube_4k_hdr'),
        label: 'YouTube 4K HDR',
        selected: c.exportPresetId == 'youtube_4k_hdr',
        onTap: () => c.setExportPreset('youtube_4k_hdr'),
      ),
      _p6SelectChip(
        key: const Key('p19-budget-preset-archive_master_prores'),
        label: 'ProRes 归档',
        selected: c.exportPresetId == 'archive_master_prores',
        onTap: () => c.setExportPreset('archive_master_prores'),
      ),
    ],
  ),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p19-budget-scene-static_talking_head'),
        label: '口播静态',
        selected: c.exportSceneId == 'static_talking_head',
        onTap: () => c.setExportScene('static_talking_head'),
      ),
      _p6SelectChip(
        key: const Key('p19-budget-scene-standard_vlog'),
        label: '常规 vlog',
        selected: c.exportSceneId == 'standard_vlog',
        onTap: () => c.setExportScene('standard_vlog'),
      ),
      _p6SelectChip(
        key: const Key('p19-budget-scene-high_motion_gaming'),
        label: '高运动游戏',
        selected: c.exportSceneId == 'high_motion_gaming',
        onTap: () => c.setExportScene('high_motion_gaming'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p19-budget-plan'),
    onPressed: c.planExportBudget,
    child: const Text('规划导出预算'),
  ),
  if (c.exportReport != null)
    Text(
      '推荐 ${c.exportReport!.recommendedPlan.codec.displayName} · '
      '${c.exportReport!.recommendedPlan.outputWidth}x'
      '${c.exportReport!.recommendedPlan.outputHeight} @ '
      '${c.exportReport!.recommendedPlan.outputFps.toStringAsFixed(3)} fps · '
      '${c.exportReport!.recommendedPlan.videoBitrateKbps} kbps · '
      '画质 ${c.exportReport!.recommendedPlan.qualityScore.toStringAsFixed(1)} · '
      'VMAF ${c.exportReport!.recommendedPlan.estimatedVmafLow.toStringAsFixed(1)}-'
      '${c.exportReport!.recommendedPlan.estimatedVmafHigh.toStringAsFixed(1)} · '
      '体积 ${c.exportReport!.recommendedPlan.estimatedTotalSizeMb.toStringAsFixed(2)} MB · '
      '2-pass ${c.exportReport!.recommendedPlan.recommendTwoPass ? "建议" : "不必"}',
      key: const Key('p19-budget-summary'),
    ),
  if (c.exportReport != null)
    Text(
      [
        for (final plan in c.exportReport!.plans)
          '${plan.codec.id}:'
              '${plan.outputWidth}x${plan.outputHeight}@'
              '${plan.outputFps.toStringAsFixed(3)}/'
              'q${plan.qualityScore.toStringAsFixed(1)}'
              '${identical(plan, c.exportReport!.recommendedPlan) || plan == c.exportReport!.recommendedPlan ? "*" : ""}',
      ].join(' · '),
      key: const Key('p19-budget-compare'),
    ),
  if (c.exportNote != null)
    Text(c.exportNote!, key: const Key('p19-budget-note')),
];

List<Widget> phase20DialogueCleanupWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 20 · 人声清音与修复链', key: Key('p20-cleanup-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p20-cleanup-preset-podcast_close_mic'),
        label: '播客近讲麦',
        selected: c.cleanupPresetId == 'podcast_close_mic',
        onTap: () => c.setCleanupPreset('podcast_close_mic'),
      ),
      _p6SelectChip(
        key: const Key('p20-cleanup-preset-interview_room_reverb'),
        label: '访谈室内混响',
        selected: c.cleanupPresetId == 'interview_room_reverb',
        onTap: () => c.setCleanupPreset('interview_room_reverb'),
      ),
      _p6SelectChip(
        key: const Key('p20-cleanup-preset-outdoor_wind_rumble'),
        label: '户外风噪隆隆',
        selected: c.cleanupPresetId == 'outdoor_wind_rumble',
        onTap: () => c.setCleanupPreset('outdoor_wind_rumble'),
      ),
      _p6SelectChip(
        key: const Key('p20-cleanup-preset-broadcast_voiceover'),
        label: '播出旁白',
        selected: c.cleanupPresetId == 'broadcast_voiceover',
        onTap: () => c.setCleanupPreset('broadcast_voiceover'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p20-cleanup-plan'),
    onPressed: c.planDialogueCleanup,
    child: const Text('规划清音链'),
  ),
  if (c.cleanupPlan != null)
    Text(
      'SNR ${c.cleanupPlan!.estimate.estimatedSnrImprovementDb.toStringAsFixed(3)} dB · '
      '隆隆声 ${c.cleanupPlan!.estimate.estimatedRumbleReductionDb.toStringAsFixed(3)} dB · '
      '齿音 ${c.cleanupPlan!.estimate.estimatedSibilanceReductionDb.toStringAsFixed(3)} dB',
      key: const Key('p20-cleanup-estimate'),
    ),
  if (c.cleanupPlan != null)
    Text(
      '-af ${c.cleanupPlan!.filterGraph}',
      key: const Key('p20-cleanup-graph'),
    ),
  if (c.cleanupNote != null)
    Text(c.cleanupNote!, key: const Key('p20-cleanup-note')),
];

List<Widget> phase20SceneCutWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 20 · 镜头切点检测与分镜拆分', key: Key('p20-cut-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p20-cut-preset-fast_cut_music_video'),
        label: '快切 MV',
        selected: c.detectorPresetId == 'fast_cut_music_video',
        onTap: () => c.setDetectorPreset('fast_cut_music_video'),
      ),
      _p6SelectChip(
        key: const Key('p20-cut-preset-standard_editorial'),
        label: '标准剪辑',
        selected: c.detectorPresetId == 'standard_editorial',
        onTap: () => c.setDetectorPreset('standard_editorial'),
      ),
      _p6SelectChip(
        key: const Key('p20-cut-preset-conservative_long_take'),
        label: '保守长镜头',
        selected: c.detectorPresetId == 'conservative_long_take',
        onTap: () => c.setDetectorPreset('conservative_long_take'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p20-cut-plan'),
    onPressed: c.planSceneCutDetector,
    child: const Text('规划切点'),
  ),
  if (c.detectorPlan != null)
    Text(
      [
        for (final cut in c.detectorPlan!.cuts)
          '${cut.kind.id}@${cut.timestampMs}ms',
      ].join(' · '),
      key: const Key('p20-cut-cuts'),
    ),
  if (c.detectorPlan != null)
    Text(
      [
        for (final shot in c.detectorPlan!.shots)
          '${shot.shotId} ${shot.durationMs}ms',
      ].join(' · '),
      key: const Key('p20-cut-shots'),
    ),
  if (c.detectorPlan != null)
    Text(
      [
        for (final slice in c.detectorPlan!.ffmpegSliceCommands)
          '${slice.outputFilename} ${slice.startSec}+${slice.durationSec}s',
      ].join(' · '),
      key: const Key('p20-cut-slices'),
    ),
  if (c.detectorNote != null)
    Text(c.detectorNote!, key: const Key('p20-cut-note')),
];

List<Widget> phase20TimelineHealthWidgets(ProfessionalWorkbenchController c) =>
    [
      const SizedBox(height: 8),
      const Text('Phase 20 · 时间线健康体检', key: Key('p20-health-title')),
      TextButton(
        key: const Key('p20-health-plan'),
        onPressed: c.planTimelineHealth,
        child: const Text('体检并预览修复'),
      ),
      if (c.healthReport != null)
        Text(
          '健康分 ${c.healthReport!.healthScore} · ${c.healthReport!.grade.name}',
          key: const Key('p20-health-score'),
        ),
      if (c.healthReport != null)
        Text(
          '问题 ${c.healthReport!.stats.issueCount} · '
          'error ${c.healthReport!.stats.errorCount} · '
          'warning ${c.healthReport!.stats.warningCount} · '
          'info ${c.healthReport!.stats.infoCount}',
          key: const Key('p20-health-issues'),
        ),
      if (c.healthReport != null)
        Text(
          [
            for (final action in c.healthReport!.fixActions)
              '${action.kind.name}: ${action.previewDescription}',
          ].join('\n'),
          key: const Key('p20-health-fixes'),
        ),
      if (c.healthNote != null)
        Text(c.healthNote!, key: const Key('p20-health-note')),
    ];

List<Widget> phase20DeliverableMatrixWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 20 · 多版本批量交付矩阵', key: Key('p20-matrix-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p20-matrix-preset-global_social_pack'),
        label: '全球社媒包',
        selected: c.matrixPresetId == 'global_social_pack',
        onTap: () => c.setMatrixPreset('global_social_pack'),
      ),
      _p6SelectChip(
        key: const Key('p20-matrix-preset-client_review_plus_clean'),
        label: '审片+洁版',
        selected: c.matrixPresetId == 'client_review_plus_clean',
        onTap: () => c.setMatrixPreset('client_review_plus_clean'),
      ),
      _p6SelectChip(
        key: const Key('p20-matrix-preset-broadcast_multilang_pack'),
        label: '广电多语言包',
        selected: c.matrixPresetId == 'broadcast_multilang_pack',
        onTap: () => c.setMatrixPreset('broadcast_multilang_pack'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p20-matrix-plan'),
    onPressed: c.planDeliverableMatrix,
    child: const Text('规划交付矩阵'),
  ),
  if (c.matrixPlan != null)
    Text(
      '交付件 ${c.matrixPlan!.totalVariants} · '
      '体积 ${c.matrixPlan!.totalEstimatedSizeMb.toStringAsFixed(2)} MB · '
      '渲染 ${c.matrixPlan!.totalEstimatedRenderSeconds.toStringAsFixed(2)} s',
      key: const Key('p20-matrix-summary'),
    ),
  if (c.matrixPlan != null)
    Text(c.matrixPlan!.toMarkdown(), key: const Key('p20-matrix-markdown')),
  if (c.matrixNote != null)
    Text(c.matrixNote!, key: const Key('p20-matrix-note')),
];

List<Widget> phase21LoudnessConformWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 21 · 节目响度合规', key: Key('p21-conform-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p21-conform-preset-ebu_r128_broadcast'),
        label: 'EBU R128',
        selected: c.conformPresetId == 'ebu_r128_broadcast',
        onTap: () => c.setConformPreset('ebu_r128_broadcast'),
      ),
      _p6SelectChip(
        key: const Key('p21-conform-preset-youtube_streaming'),
        label: 'YouTube',
        selected: c.conformPresetId == 'youtube_streaming',
        onTap: () => c.setConformPreset('youtube_streaming'),
      ),
      _p6SelectChip(
        key: const Key('p21-conform-preset-podcast_spotify'),
        label: 'Podcast',
        selected: c.conformPresetId == 'podcast_spotify',
        onTap: () => c.setConformPreset('podcast_spotify'),
      ),
      _p6SelectChip(
        key: const Key('p21-conform-preset-netflix_delivery'),
        label: 'Netflix',
        selected: c.conformPresetId == 'netflix_delivery',
        onTap: () => c.setConformPreset('netflix_delivery'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p21-conform-plan'),
    onPressed: c.planLoudnessConform,
    child: const Text('规划响度合规'),
  ),
  const Text('演示测量预设（非真实 PCM 响度）', key: Key('d5-conform-demo')),
  if (c.conformPlan != null)
    Text(
      '增益 ${c.conformPlan!.requiredGainDb.toStringAsFixed(3)} dB · '
      'I ${c.conformPlan!.estimate.estimatedIntegratedLufs.toStringAsFixed(3)} LUFS · '
      'TP ${c.conformPlan!.estimate.estimatedTruePeakDbTp.toStringAsFixed(3)} dBTP · '
      '两遍 ${c.conformPlan!.recommendTwoPass}',
      key: const Key('p21-conform-estimate'),
    ),
  if (c.conformPlan != null)
    Text(
      '-af ${c.conformPlan!.secondPassFilter}',
      key: const Key('p21-conform-filter'),
    ),
  if (c.conformNote != null)
    Text(c.conformNote!, key: const Key('p21-conform-note')),
];

List<Widget> phase21BrollInsertWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 21 · 对白驱动 B 卷插镜', key: Key('p21-broll-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p21-broll-preset-explainer_dense'),
        label: '解说密集',
        selected: c.brollPresetId == 'explainer_dense',
        onTap: () => c.setBrollPreset('explainer_dense'),
      ),
      _p6SelectChip(
        key: const Key('p21-broll-preset-talking_head_sparse'),
        label: '讲头稀疏',
        selected: c.brollPresetId == 'talking_head_sparse',
        onTap: () => c.setBrollPreset('talking_head_sparse'),
      ),
      _p6SelectChip(
        key: const Key('p21-broll-preset-documentary_natural'),
        label: '纪录自然',
        selected: c.brollPresetId == 'documentary_natural',
        onTap: () => c.setBrollPreset('documentary_natural'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p21-broll-plan'),
    onPressed: c.planBrollInsert,
    child: const Text('规划插镜'),
  ),
  if (c.brollPlan != null)
    Text(
      [
        for (final insert in c.brollPlan!.inserts)
          '${insert.insertId} ${insert.clipId} '
              '${insert.videoStartMs}-${insert.videoEndMs}',
      ].join(' · '),
      key: const Key('p21-broll-inserts'),
    ),
  if (c.brollPlan != null)
    Text(
      '覆盖 ${c.brollPlan!.coverage.coverageRatio.toStringAsFixed(4)} · '
      '时长 ${c.brollPlan!.coverage.insertedDurationMs} ms · '
      '抑制 ${c.brollPlan!.suppressed.length}',
      key: const Key('p21-broll-coverage'),
    ),
  if (c.brollPlan != null)
    Text(
      c.brollPlan!.ffmpegOverlay.filterComplex,
      key: const Key('p21-broll-graph'),
    ),
  if (c.brollNote != null) Text(c.brollNote!, key: const Key('p21-broll-note')),
];

List<Widget> phase21ClientReviewWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 21 · 客户审片批注与决议', key: Key('p21-review-title')),
  TextButton(
    key: const Key('p21-review-plan'),
    onPressed: c.planClientReview,
    child: const Text('规划审片包'),
  ),
  if (c.clientReviewPacket != null)
    Text(
      '批注 ${c.clientReviewPacket!.comments.length} · '
      'open ${c.clientReviewPacket!.stats.openCount} · '
      'blocker ${c.clientReviewPacket!.stats.blockerOpenCount} · '
      'resolved ${c.clientReviewPacket!.stats.resolvedCount} · '
      'unresolved ${c.clientReviewPacket!.stats.unresolvedCount}',
      key: const Key('p21-review-stats'),
    ),
  if (c.clientReviewPacket != null)
    Text(
      '冲突 ${c.clientReviewPacket!.conflicts.length}',
      key: const Key('p21-review-conflicts'),
    ),
  if (c.clientReviewMarkdown != null)
    Text(c.clientReviewMarkdown!, key: const Key('p21-review-markdown')),
  if (c.clientReviewNote != null)
    Text(c.clientReviewNote!, key: const Key('p21-review-note')),
];

List<Widget> phase21LookMatchWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 21 · 镜头调色配方迁移', key: Key('p21-look-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p21-look-strength-100'),
        label: '强度 100%',
        selected: c.lookMatchStrength == 1.0,
        onTap: () => c.setLookMatchStrength(1.0),
      ),
      _p6SelectChip(
        key: const Key('p21-look-strength-50'),
        label: '强度 50%',
        selected: c.lookMatchStrength == 0.5,
        onTap: () => c.setLookMatchStrength(0.5),
      ),
    ],
  ),
  TextButton(
    key: const Key('p21-look-plan'),
    onPressed: c.planLookMatch,
    child: const Text('规划配方迁移'),
  ),
  if (c.lookMatchPlan != null)
    Text(
      '镜头 ${c.lookMatchPlan!.totalShots} · '
      'strength ${c.lookMatchPlan!.transferStrength.toStringAsFixed(2)} · '
      'meanEv ${c.lookMatchPlan!.meanAbsExposureDelta.toStringAsFixed(3)} · '
      'clamped ${c.lookMatchPlan!.clampedShotCount}',
      key: const Key('p21-look-summary'),
    ),
  if (c.lookMatchPlan != null)
    Text(c.lookMatchPlan!.toMarkdown(), key: const Key('p21-look-markdown')),
  if (c.lookMatchNote != null)
    Text(c.lookMatchNote!, key: const Key('p21-look-note')),
];

List<Widget> phase22RoomToneWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 22 · 房间声填补', key: Key('p22-room-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p22-room-preset-dialogue_edit'),
        label: '对白剪辑',
        selected: c.roomTonePresetId == 'dialogue_edit',
        onTap: () => c.setRoomTonePreset('dialogue_edit'),
      ),
      _p6SelectChip(
        key: const Key('p22-room-preset-interview_room'),
        label: '访谈房间',
        selected: c.roomTonePresetId == 'interview_room',
        onTap: () => c.setRoomTonePreset('interview_room'),
      ),
      _p6SelectChip(
        key: const Key('p22-room-preset-podcast_booth'),
        label: '播客隔间',
        selected: c.roomTonePresetId == 'podcast_booth',
        onTap: () => c.setRoomTonePreset('podcast_booth'),
      ),
      _p6SelectChip(
        key: const Key('p22-room-preset-outdoor_ambience'),
        label: '户外环境',
        selected: c.roomTonePresetId == 'outdoor_ambience',
        onTap: () => c.setRoomTonePreset('outdoor_ambience'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p22-room-plan'),
    onPressed: c.planRoomTone,
    child: const Text('规划房间声填补'),
  ),
  if (c.roomTonePlan != null)
    Text(
      '填补 ${c.roomTonePlan!.canFill} · '
      '选窗 ${c.roomTonePlan!.fills.first.sample?.id ?? "none"} · '
      '循环 ${c.roomTonePlan!.fills.first.looped} · '
      'loop=${c.roomTonePlan!.fills.first.loopCount} · '
      'size=${c.roomTonePlan!.fills.first.cycleSamples} · '
      'xfade ${c.roomTonePlan!.fills.first.edgeCrossfadeSec.toStringAsFixed(3)}/'
      '${c.roomTonePlan!.fills.first.loopCrossfadeSec.toStringAsFixed(3)}s',
      key: const Key('p22-room-fill'),
    ),
  if (c.roomTonePlan != null)
    Text(c.roomTonePlan!.filterGraph, key: const Key('p22-room-graph')),
  if (c.roomToneNote != null)
    Text(c.roomToneNote!, key: const Key('p22-room-note')),
];

List<Widget> phase22FillerCutWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 22 · 口头禅/填充词切除', key: Key('p22-filler-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p22-filler-preset-podcast_tight'),
        label: '播客紧凑',
        selected: c.fillerCutPresetId == 'podcast_tight',
        onTap: () => c.setFillerCutPreset('podcast_tight'),
      ),
      _p6SelectChip(
        key: const Key('p22-filler-preset-interview_safe'),
        label: '访谈稳妥',
        selected: c.fillerCutPresetId == 'interview_safe',
        onTap: () => c.setFillerCutPreset('interview_safe'),
      ),
      _p6SelectChip(
        key: const Key('p22-filler-preset-presentation_clear'),
        label: '演讲清晰',
        selected: c.fillerCutPresetId == 'presentation_clear',
        onTap: () => c.setFillerCutPreset('presentation_clear'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p22-filler-plan'),
    onPressed: c.planFillerCut,
    child: const Text('规划填充词切除'),
  ),
  if (c.fillerCutMissingCode != null)
    Text(c.fillerCutMissingCode!, key: const Key('p22-filler-missing')),
  if (c.fillerCutPlan != null)
    Text(
      [
        for (final cut in c.fillerCutPlan!.cuts)
          '${cut.startMs}-${cut.endMs} ${cut.matchedLexeme}',
      ].join(' · '),
      key: const Key('p22-filler-cuts'),
    ),
  if (c.fillerCutPlan != null)
    Text(
      [
        for (final hit in c.fillerCutPlan!.suppressed)
          '${hit.matchedLexeme}:${hit.reason}',
      ].join(' · '),
      key: const Key('p22-filler-suppressed'),
    ),
  if (c.fillerCutNote != null)
    Text(c.fillerCutNote!, key: const Key('p22-filler-note')),
];

List<Widget> phase22CaptionBurninWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 22 · 字级高亮花字烧录', key: Key('p22-caption-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p22-caption-preset-tiktok_center'),
        label: 'TikTok 居中',
        selected: c.captionBurninPresetId == 'tiktok_center',
        onTap: () => c.setCaptionBurninPreset('tiktok_center'),
      ),
      _p6SelectChip(
        key: const Key('p22-caption-preset-reels_bottom'),
        label: 'Reels 底部',
        selected: c.captionBurninPresetId == 'reels_bottom',
        onTap: () => c.setCaptionBurninPreset('reels_bottom'),
      ),
      _p6SelectChip(
        key: const Key('p22-caption-preset-youtube_open_caption'),
        label: 'YouTube 开放字幕',
        selected: c.captionBurninPresetId == 'youtube_open_caption',
        onTap: () => c.setCaptionBurninPreset('youtube_open_caption'),
      ),
      _p6SelectChip(
        key: const Key('p22-caption-preset-podcast_audiogram_lower'),
        label: '播客波形下方',
        selected: c.captionBurninPresetId == 'podcast_audiogram_lower',
        onTap: () => c.setCaptionBurninPreset('podcast_audiogram_lower'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p22-caption-plan'),
    onPressed: c.planCaptionBurnin,
    child: const Text('规划花字烧录'),
  ),
  if (c.captionBurninPlan != null)
    Text(
      '安全区 ${c.captionBurninPlan!.safeRectPx.x},'
      '${c.captionBurninPlan!.safeRectPx.y},'
      '${c.captionBurninPlan!.safeRectPx.width},'
      '${c.captionBurninPlan!.safeRectPx.height} · '
      '高亮 ${c.captionBurninPlan!.typography.highlightColor.toHex()} · '
      '词 ${c.captionBurninPlan!.words.length}',
      key: const Key('p22-caption-layout'),
    ),
  if (c.captionBurninPlan != null)
    Text(
      c.captionBurninPlan!.canonicalHash,
      key: const Key('p22-caption-hash'),
    ),
  if (c.captionBurninPlan != null)
    Text(c.captionBurninPlan!.ass, key: const Key('p22-caption-ass')),
  if (c.captionBurninNote != null)
    Text(c.captionBurninNote!, key: const Key('p22-caption-note')),
];

List<Widget> phase22ChromaKeyWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 22 · 色键抠像与溢色抑制', key: Key('p22-chroma-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p22-chroma-preset-studio_green'),
        label: '标准绿幕',
        selected: c.chromaKeyPresetId == 'studio_green',
        onTap: () => c.setChromaKeyPreset('studio_green'),
      ),
      _p6SelectChip(
        key: const Key('p22-chroma-preset-studio_blue'),
        label: '标准蓝幕',
        selected: c.chromaKeyPresetId == 'studio_blue',
        onTap: () => c.setChromaKeyPreset('studio_blue'),
      ),
      _p6SelectChip(
        key: const Key('p22-chroma-preset-uneven_green'),
        label: '不均匀绿幕',
        selected: c.chromaKeyPresetId == 'uneven_green',
        onTap: () => c.setChromaKeyPreset('uneven_green'),
      ),
      _p6SelectChip(
        key: const Key('p22-chroma-preset-hair_edge_safe'),
        label: '发丝安全',
        selected: c.chromaKeyPresetId == 'hair_edge_safe',
        onTap: () => c.setChromaKeyPreset('hair_edge_safe'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p22-chroma-plan'),
    onPressed: c.planChromaKey,
    child: const Text('规划色键抠像'),
  ),
  if (c.chromaKeyPlan != null)
    Text(
      c.chromaKeyPlan!.exportFilterGraph,
      key: const Key('p22-chroma-export'),
    ),
  if (c.chromaKeyPlan != null)
    Text(
      c.chromaKeyPlan!.previewFilterGraph,
      key: const Key('p22-chroma-preview'),
    ),
  if (c.chromaKeyNote != null)
    Text(c.chromaKeyNote!, key: const Key('p22-chroma-note')),
];

List<Widget> phase23DubConformWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 23 · 配音/旁白时值对齐', key: Key('p23-dub-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p23-dub-preset-interview_vo'),
        label: '访谈配音',
        selected: c.dubConformPresetId == 'interview_vo',
        onTap: () => c.setDubConformPreset('interview_vo'),
      ),
      _p6SelectChip(
        key: const Key('p23-dub-preset-documentary_narration'),
        label: '纪录片旁白',
        selected: c.dubConformPresetId == 'documentary_narration',
        onTap: () => c.setDubConformPreset('documentary_narration'),
      ),
      _p6SelectChip(
        key: const Key('p23-dub-preset-drama_lip_sync_safe'),
        label: '剧情对口型',
        selected: c.dubConformPresetId == 'drama_lip_sync_safe',
        onTap: () => c.setDubConformPreset('drama_lip_sync_safe'),
      ),
      _p6SelectChip(
        key: const Key('p23-dub-preset-podcast_insert'),
        label: '播客插入',
        selected: c.dubConformPresetId == 'podcast_insert',
        onTap: () => c.setDubConformPreset('podcast_insert'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p23-dub-plan'),
    onPressed: c.planDubConform,
    child: const Text('规划配音时值对齐'),
  ),
  if (c.dubConformMissingCode != null)
    Text(c.dubConformMissingCode!, key: const Key('p23-dub-missing')),
  if (c.dubConformPlan != null)
    Text(
      '速率 ${c.dubConformPlan!.requiredRate}→${c.dubConformPlan!.appliedRate} · '
      '夹断 ${c.dubConformPlan!.rateClamped} · '
      '预期 ${c.dubConformPlan!.expectedOutputDurationSec}s · '
      '余量 ${c.dubConformPlan!.remainderSec}s',
      key: const Key('p23-dub-rate'),
    ),
  if (c.dubConformPlan != null)
    Text(c.dubConformPlan!.filterGraph, key: const Key('p23-dub-filter')),
  if (c.dubConformPlan != null)
    Text(
      [for (final warning in c.dubConformPlan!.warnings) warning.code]
          .join(','),
      key: const Key('p23-dub-warnings'),
    ),
  if (c.dubConformNote != null)
    Text(c.dubConformNote!, key: const Key('p23-dub-note')),
];

List<Widget> phase23SpeakerEnergyWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 23 · 讲者能量多机位自动切换', key: Key('p23-switch-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p23-switch-preset-talk_show'),
        label: '脱口秀',
        selected: c.speakerEnergyPresetId == 'talk_show',
        onTap: () => c.setSpeakerEnergyPreset('talk_show'),
      ),
      _p6SelectChip(
        key: const Key('p23-switch-preset-podcast_two_shot'),
        label: '播客双机',
        selected: c.speakerEnergyPresetId == 'podcast_two_shot',
        onTap: () => c.setSpeakerEnergyPreset('podcast_two_shot'),
      ),
      _p6SelectChip(
        key: const Key('p23-switch-preset-panel_fast'),
        label: '快速圆桌',
        selected: c.speakerEnergyPresetId == 'panel_fast',
        onTap: () => c.setSpeakerEnergyPreset('panel_fast'),
      ),
      _p6SelectChip(
        key: const Key('p23-switch-preset-interview_locked_master'),
        label: '访谈锁主机',
        selected: c.speakerEnergyPresetId == 'interview_locked_master',
        onTap: () => c.setSpeakerEnergyPreset('interview_locked_master'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p23-switch-plan'),
    onPressed: c.planSpeakerEnergy,
    child: const Text('规划自动切换'),
  ),
  if (c.speakerEnergyPlan != null)
    Text(
      [
        for (final cut in c.speakerEnergyPlan!.cuts)
          '${cut.atMs}:${cut.toAngleId}',
      ].join(','),
      key: const Key('p23-switch-cuts'),
    ),
  if (c.speakerEnergyPlan != null)
    Text(
      [
        for (final shot in c.speakerEnergyPlan!.shots)
          '${shot.startMs}-${shot.endMs}:${shot.angleId}',
      ].join(','),
      key: const Key('p23-switch-shots'),
    ),
  if (c.speakerEnergyPlan != null)
    Text(
      'locked=${c.speakerEnergyPlan!.audioTrack.lockedMaster} · '
      'angle=${c.speakerEnergyPlan!.audioTrack.masterAngleId ?? "follow"}',
      key: const Key('p23-switch-audio'),
    ),
  if (c.speakerEnergyNote != null)
    Text(c.speakerEnergyNote!, key: const Key('p23-switch-note')),
];

List<Widget> phase23ChapterSuggestWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 23 · 自动章节建议', key: Key('p23-chapter-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p23-chapter-preset-youtube_generic'),
        label: 'YouTube 通例',
        selected: c.chapterSuggestPresetId == 'youtube_generic',
        onTap: () => c.setChapterSuggestPreset('youtube_generic'),
      ),
      _p6SelectChip(
        key: const Key('p23-chapter-preset-podcast_episode'),
        label: '播客节目',
        selected: c.chapterSuggestPresetId == 'podcast_episode',
        onTap: () => c.setChapterSuggestPreset('podcast_episode'),
      ),
      _p6SelectChip(
        key: const Key('p23-chapter-preset-tutorial_sections'),
        label: '教程分节',
        selected: c.chapterSuggestPresetId == 'tutorial_sections',
        onTap: () => c.setChapterSuggestPreset('tutorial_sections'),
      ),
      _p6SelectChip(
        key: const Key('p23-chapter-preset-highlight_derived'),
        label: '高光衍生',
        selected: c.chapterSuggestPresetId == 'highlight_derived',
        onTap: () => c.setChapterSuggestPreset('highlight_derived'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p23-chapter-plan'),
    onPressed: c.planChapterSuggest,
    child: const Text('规划章节建议'),
  ),
  if (c.chapterSuggestMissingCode != null)
    Text(c.chapterSuggestMissingCode!, key: const Key('p23-chapter-missing')),
  if (c.chapterSuggestPlan != null)
    Text(
      [
        for (final marker in c.chapterSuggestPlan!.markers)
          '${marker.startMs} ${marker.title}',
      ].join(' · '),
      key: const Key('p23-chapter-markers'),
    ),
  if (c.chapterSuggestPlan != null)
    Text(
      c.chapterSuggestPlan!.canonicalHash,
      key: const Key('p23-chapter-hash'),
    ),
  if (c.chapterSuggestNote != null)
    Text(c.chapterSuggestNote!, key: const Key('p23-chapter-note')),
];

List<Widget> phase23DeliveryBumperWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 23 · 片头板/姓名条/片尾卡', key: Key('p23-bumper-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p23-bumper-preset-youtube_standard'),
        label: 'YouTube 标准',
        selected: c.deliveryBumperPresetId == 'youtube_standard',
        onTap: () => c.setDeliveryBumperPreset('youtube_standard'),
      ),
      _p6SelectChip(
        key: const Key('p23-bumper-preset-tiktok_short'),
        label: 'TikTok 短片',
        selected: c.deliveryBumperPresetId == 'tiktok_short',
        onTap: () => c.setDeliveryBumperPreset('tiktok_short'),
      ),
      _p6SelectChip(
        key: const Key('p23-bumper-preset-podcast_video'),
        label: '播客画面',
        selected: c.deliveryBumperPresetId == 'podcast_video',
        onTap: () => c.setDeliveryBumperPreset('podcast_video'),
      ),
      _p6SelectChip(
        key: const Key('p23-bumper-preset-broadcast_slate'),
        label: '正式场记板',
        selected: c.deliveryBumperPresetId == 'broadcast_slate',
        onTap: () => c.setDeliveryBumperPreset('broadcast_slate'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p23-bumper-plan'),
    onPressed: c.planDeliveryBumper,
    child: const Text('规划交付包装'),
  ),
  if (c.deliveryBumperPlan != null)
    Text(
      'open ${c.deliveryBumperPlan!.openBumper.startMs}-'
      '${c.deliveryBumperPlan!.openBumper.endMs} · '
      'end ${c.deliveryBumperPlan!.endCard.startMs}-'
      '${c.deliveryBumperPlan!.endCard.endMs} · '
      'safe ${c.deliveryBumperPlan!.safeZone.x},'
      '${c.deliveryBumperPlan!.safeZone.y} '
      '${c.deliveryBumperPlan!.safeZone.width}x'
      '${c.deliveryBumperPlan!.safeZone.height}',
      key: const Key('p23-bumper-timing'),
    ),
  if (c.deliveryBumperPlan != null)
    Text(
      c.deliveryBumperPlan!.exportFilterGraph,
      key: const Key('p23-bumper-export'),
    ),
  if (c.deliveryBumperPlan != null)
    Text(c.deliveryBumperPlan!.assDocument, key: const Key('p23-bumper-ass')),
  if (c.deliveryBumperNote != null)
    Text(c.deliveryBumperNote!, key: const Key('p23-bumper-note')),
];

List<Widget> phase24EditJoinSmoothWidgets(ProfessionalWorkbenchController c) =>
    [
      const SizedBox(height: 8),
      const Text('Phase 24 · 编辑切点音频交叉淡化', key: Key('p24-join-title')),
      Wrap(
        children: [
          _p6SelectChip(
            key: const Key('p24-join-preset-jump_cut_soft'),
            label: '软跳切',
            selected: c.editJoinSmoothPresetId == 'jump_cut_soft',
            onTap: () => c.setEditJoinSmoothPreset('jump_cut_soft'),
          ),
          _p6SelectChip(
            key: const Key('p24-join-preset-interview_gap'),
            label: '访谈间隙',
            selected: c.editJoinSmoothPresetId == 'interview_gap',
            onTap: () => c.setEditJoinSmoothPreset('interview_gap'),
          ),
          _p6SelectChip(
            key: const Key('p24-join-preset-music_edit'),
            label: '音乐剪辑',
            selected: c.editJoinSmoothPresetId == 'music_edit',
            onTap: () => c.setEditJoinSmoothPreset('music_edit'),
          ),
          _p6SelectChip(
            key: const Key('p24-join-preset-hard_cut_report'),
            label: '硬切报告',
            selected: c.editJoinSmoothPresetId == 'hard_cut_report',
            onTap: () => c.setEditJoinSmoothPreset('hard_cut_report'),
          ),
        ],
      ),
      TextButton(
        key: const Key('p24-join-plan'),
        onPressed: c.planEditJoinSmooth,
        child: const Text('规划切点交叉淡化'),
      ),
      if (c.editJoinSmoothPlan != null)
        Text(
          'fade ${c.editJoinSmoothPlan!.totalAppliedCrossfadeSec}s · '
          'out ${c.editJoinSmoothPlan!.expectedOutputDurationSec}s · '
          'smooth ${c.editJoinSmoothPlan!.canSmooth} · '
          'hard ${c.editJoinSmoothPlan!.isHardCutReport}',
          key: const Key('p24-join-timing'),
        ),
      if (c.editJoinSmoothPlan != null)
        Text(
          c.editJoinSmoothPlan!.filter.filterGraph,
          key: const Key('p24-join-filter'),
        ),
      if (c.editJoinSmoothPlan != null)
        Text(
          [for (final warning in c.editJoinSmoothPlan!.warnings) warning.code]
              .join(','),
          key: const Key('p24-join-warnings'),
        ),
      if (c.editJoinSmoothNote != null)
        Text(c.editJoinSmoothNote!, key: const Key('p24-join-note')),
    ];

List<Widget> phase24EditTransitionWidgets(ProfessionalWorkbenchController c) =>
    [
      const SizedBox(height: 8),
      const Text('Phase 24 · 编辑向转场包', key: Key('p24-xfade-title')),
      Wrap(
        children: [
          _p6SelectChip(
            key: const Key('p24-xfade-preset-youtube_dissolve'),
            label: 'YouTube 叠化',
            selected: c.editTransitionPresetId == 'youtube_dissolve',
            onTap: () => c.setEditTransitionPreset('youtube_dissolve'),
          ),
          _p6SelectChip(
            key: const Key('p24-xfade-preset-film_dip_black'),
            label: '黑场淡入淡出',
            selected: c.editTransitionPresetId == 'film_dip_black',
            onTap: () => c.setEditTransitionPreset('film_dip_black'),
          ),
          _p6SelectChip(
            key: const Key('p24-xfade-preset-social_whip_cut'),
            label: '社交极短滑动',
            selected: c.editTransitionPresetId == 'social_whip_cut',
            onTap: () => c.setEditTransitionPreset('social_whip_cut'),
          ),
          _p6SelectChip(
            key: const Key('p24-xfade-preset-podcast_soft_fade'),
            label: '播客柔和淡化',
            selected: c.editTransitionPresetId == 'podcast_soft_fade',
            onTap: () => c.setEditTransitionPreset('podcast_soft_fade'),
          ),
        ],
      ),
      TextButton(
        key: const Key('p24-xfade-plan'),
        onPressed: c.planEditTransition,
        child: const Text('规划编辑转场'),
      ),
      if (c.editTransitionPlan != null)
        Text(
          'xfade ${c.editTransitionPlan!.request.preset.transition.id} · '
          'applied ${c.editTransitionPlan!.appliedDurationSeconds}s · '
          'out ${c.editTransitionPlan!.outputDurationSeconds}s · '
          'export ${c.editTransitionPlan!.exportPixelFormat}',
          key: const Key('p24-xfade-timing'),
        ),
      if (c.editTransitionPlan != null)
        Text(
          c.editTransitionPlan!.exportFilterGraph,
          key: const Key('p24-xfade-export'),
        ),
      if (c.editTransitionNote != null)
        Text(c.editTransitionNote!, key: const Key('p24-xfade-note')),
    ];

List<Widget> phase24SplitEditHandleWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 24 · 对白驱动 J/L 切句柄', key: Key('p24-handle-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p24-handle-preset-interview_natural'),
        label: '访谈自然句柄',
        selected: c.splitEditHandlePresetId == 'interview_natural',
        onTap: () => c.setSplitEditHandlePreset('interview_natural'),
      ),
      _p6SelectChip(
        key: const Key('p24-handle-preset-documentary_overlap'),
        label: '纪录重叠',
        selected: c.splitEditHandlePresetId == 'documentary_overlap',
        onTap: () => c.setSplitEditHandlePreset('documentary_overlap'),
      ),
      _p6SelectChip(
        key: const Key('p24-handle-preset-podcast_tight_handles'),
        label: '播客紧句柄',
        selected: c.splitEditHandlePresetId == 'podcast_tight_handles',
        onTap: () => c.setSplitEditHandlePreset('podcast_tight_handles'),
      ),
      _p6SelectChip(
        key: const Key('p24-handle-preset-trailer_punch'),
        label: '预告冲击句柄',
        selected: c.splitEditHandlePresetId == 'trailer_punch',
        onTap: () => c.setSplitEditHandlePreset('trailer_punch'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p24-handle-plan'),
        onPressed: () => c.planSplitEditHandle(),
        child: const Text('规划 J/L 切句柄'),
      ),
      TextButton(
        key: const Key('p24-handle-plan-require-words'),
        onPressed: c.planSplitEditHandleRequireWords,
        child: const Text('规划（需词级时间戳）'),
      ),
    ],
  ),
  if (c.splitEditHandleMissingCode != null)
    Text(c.splitEditHandleMissingCode!, key: const Key('p24-handle-missing')),
  if (c.splitEditHandlePlan != null)
    Text(
      [
        for (final h in c.splitEditHandlePlan!.handles)
          '${h.atMs}:${h.kind.id}:j${h.audioLeadMs}:l${h.audioLagMs}',
      ].join(','),
      key: const Key('p24-handle-cuts'),
    ),
  if (c.splitEditHandlePlan != null)
    Text(
      c.splitEditHandlePlan!.ffmpegCompose.filterComplex,
      key: const Key('p24-handle-filter'),
    ),
  if (c.splitEditHandleNote != null)
    Text(c.splitEditHandleNote!, key: const Key('p24-handle-note')),
];

List<Widget> phase24BroadcastLegalizeWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 24 · 播出合法范围合法化', key: Key('p24-legalize-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p24-legalize-preset-broadcast_legal'),
        label: '合法广播',
        selected: c.broadcastLegalizePresetId == 'broadcast_legal',
        onTap: () => c.setBroadcastLegalizePreset('broadcast_legal'),
      ),
      _p6SelectChip(
        key: const Key('p24-legalize-preset-rec709_safe'),
        label: 'Rec.709 安全封顶',
        selected: c.broadcastLegalizePresetId == 'rec709_safe',
        onTap: () => c.setBroadcastLegalizePreset('rec709_safe'),
      ),
      _p6SelectChip(
        key: const Key('p24-legalize-preset-youtube_limited'),
        label: 'YouTube Limited',
        selected: c.broadcastLegalizePresetId == 'youtube_limited',
        onTap: () => c.setBroadcastLegalizePreset('youtube_limited'),
      ),
      _p6SelectChip(
        key: const Key('p24-legalize-preset-web_full_range_audit'),
        label: '网页全范围审核',
        selected: c.broadcastLegalizePresetId == 'web_full_range_audit',
        onTap: () => c.setBroadcastLegalizePreset('web_full_range_audit'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p24-legalize-plan'),
    onPressed: c.planBroadcastLegalize,
    child: const Text('规划播出合法化'),
  ),
  if (c.broadcastLegalizePlan != null)
    Text(
      'legal ${c.broadcastLegalizePlan!.legalMinCode}-'
      '${c.broadcastLegalizePlan!.legalMaxCode} · '
      'gray ${c.broadcastLegalizePlan!.midGrayCode} · '
      'preserved ${c.broadcastLegalizePlan!.midGrayPreserved} · '
      'hard ${c.broadcastLegalizePlan!.appliedHardLimit} · '
      'soft ${c.broadcastLegalizePlan!.appliedSoftShoulder}',
      key: const Key('p24-legalize-range'),
    ),
  if (c.broadcastLegalizePlan != null)
    Text(
      c.broadcastLegalizePlan!.filterGraph,
      key: const Key('p24-legalize-filter'),
    ),
  if (c.broadcastLegalizePlan != null)
    Text(
      c.broadcastLegalizePlan!.canonicalHash,
      key: const Key('p24-legalize-hash'),
    ),
  if (c.broadcastLegalizePlan != null)
    Text(
      [for (final d in c.broadcastLegalizePlan!.diagnostics) d.code].join(','),
      key: const Key('p24-legalize-diagnostics'),
    ),
  if (c.broadcastLegalizeNote != null)
    Text(c.broadcastLegalizeNote!, key: const Key('p24-legalize-note')),
];

List<Widget> phase25SocialFitWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 25 · 社媒画幅适配', key: Key('p25-fit-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p25-fit-preset-youtube_letterbox'),
        label: 'YouTube 衬边',
        selected: c.socialFitPresetId == 'youtube_letterbox',
        onTap: () => c.setSocialFitPreset('youtube_letterbox'),
      ),
      _p6SelectChip(
        key: const Key('p25-fit-preset-shorts_blur_fill'),
        label: 'Shorts 模糊铺底',
        selected: c.socialFitPresetId == 'shorts_blur_fill',
        onTap: () => c.setSocialFitPreset('shorts_blur_fill'),
      ),
      _p6SelectChip(
        key: const Key('p25-fit-preset-feed_center_crop'),
        label: '信息流居中裁切',
        selected: c.socialFitPresetId == 'feed_center_crop',
        onTap: () => c.setSocialFitPreset('feed_center_crop'),
      ),
      _p6SelectChip(
        key: const Key('p25-fit-preset-square_pad'),
        label: '方形衬边',
        selected: c.socialFitPresetId == 'square_pad',
        onTap: () => c.setSocialFitPreset('square_pad'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p25-fit-plan'),
    onPressed: c.planSocialFit,
    child: const Text('规划社媒画幅适配'),
  ),
  if (c.socialFitPlan != null)
    Text(
      'out ${c.socialFitPlan!.width}x${c.socialFitPlan!.height} · '
      'duration ${c.socialFitPlan!.outputDurationSeconds}s',
      key: const Key('p25-fit-size'),
    ),
  if (c.socialFitPlan != null)
    Text(c.socialFitPlan!.exportFilterGraph, key: const Key('p25-fit-export')),
  if (c.socialFitNote != null)
    Text(c.socialFitNote!, key: const Key('p25-fit-note')),
];

List<Widget> phase25PrivacyBlurWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 25 · 隐私模糊/马赛克', key: Key('p25-privacy-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p25-privacy-preset-boxblur_soft'),
        label: '轻度方框模糊',
        selected: c.privacyBlurPresetId == 'boxblur_soft',
        onTap: () => c.setPrivacyBlurPreset('boxblur_soft'),
      ),
      _p6SelectChip(
        key: const Key('p25-privacy-preset-boxblur_heavy'),
        label: '强度方框模糊',
        selected: c.privacyBlurPresetId == 'boxblur_heavy',
        onTap: () => c.setPrivacyBlurPreset('boxblur_heavy'),
      ),
      _p6SelectChip(
        key: const Key('p25-privacy-preset-pixel_mosaic'),
        label: '像素马赛克',
        selected: c.privacyBlurPresetId == 'pixel_mosaic',
        onTap: () => c.setPrivacyBlurPreset('pixel_mosaic'),
      ),
      _p6SelectChip(
        key: const Key('p25-privacy-preset-solid_bar'),
        label: '实心遮挡条',
        selected: c.privacyBlurPresetId == 'solid_bar',
        onTap: () => c.setPrivacyBlurPreset('solid_bar'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p25-privacy-plan'),
        onPressed: () => c.planPrivacyBlur(),
        child: const Text('规划隐私遮盖'),
      ),
      TextButton(
        key: const Key('p25-privacy-plan-empty'),
        onPressed: c.planPrivacyBlurEmpty,
        child: const Text('规划（无区域）'),
      ),
    ],
  ),
  if (c.privacyBlurMissingCode != null)
    Text(c.privacyBlurMissingCode!, key: const Key('p25-privacy-missing')),
  if (c.privacyBlurPlan != null)
    Text(c.privacyBlurPlan!.filterGraph, key: const Key('p25-privacy-filter')),
  if (c.privacyBlurNote != null)
    Text(c.privacyBlurNote!, key: const Key('p25-privacy-note')),
];

List<Widget> phase25DeflickerWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 25 · 帧间闪烁修复', key: Key('p25-deflicker-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p25-deflicker-preset-interview_lights'),
        label: '访谈灯光',
        selected: c.deflickerPresetId == 'interview_lights',
        onTap: () => c.setDeflickerPreset('interview_lights'),
      ),
      _p6SelectChip(
        key: const Key('p25-deflicker-preset-timelapse_smooth'),
        label: '延时平滑',
        selected: c.deflickerPresetId == 'timelapse_smooth',
        onTap: () => c.setDeflickerPreset('timelapse_smooth'),
      ),
      _p6SelectChip(
        key: const Key('p25-deflicker-preset-archival_gentle'),
        label: '档案保守',
        selected: c.deflickerPresetId == 'archival_gentle',
        onTap: () => c.setDeflickerPreset('archival_gentle'),
      ),
      _p6SelectChip(
        key: const Key('p25-deflicker-preset-report_only'),
        label: '仅报告',
        selected: c.deflickerPresetId == 'report_only',
        onTap: () => c.setDeflickerPreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p25-deflicker-plan'),
    onPressed: c.planDeflicker,
    child: const Text('规划去闪烁'),
  ),
  if (c.deflickerPlan != null)
    Text(
      'size ${c.deflickerPlan!.size} · mode ${c.deflickerPlan!.mode.id} · '
      'applied ${c.deflickerPlan!.appliedFilter} · '
      'report ${c.deflickerPlan!.reportOnly} · '
      'unchanged ${c.deflickerPlan!.pixelsUnchanged}',
      key: const Key('p25-deflicker-metrics'),
    ),
  if (c.deflickerPlan != null)
    Text(c.deflickerPlan!.filterGraph, key: const Key('p25-deflicker-filter')),
  if (c.deflickerPlan != null)
    Text(c.deflickerPlan!.canonicalHash, key: const Key('p25-deflicker-hash')),
  if (c.deflickerNote != null)
    Text(c.deflickerNote!, key: const Key('p25-deflicker-note')),
];

List<Widget> phase25DeclickWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 25 · 脉冲去咔嗒', key: Key('p25-declick-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p25-declick-preset-dialogue_pops'),
        label: '对白口声脉冲',
        selected: c.declickPresetId == 'dialogue_pops',
        onTap: () => c.setDeclickPreset('dialogue_pops'),
      ),
      _p6SelectChip(
        key: const Key('p25-declick-preset-jump_edit_ticks'),
        label: '镜头内部嘀声',
        selected: c.declickPresetId == 'jump_edit_ticks',
        onTap: () => c.setDeclickPreset('jump_edit_ticks'),
      ),
      _p6SelectChip(
        key: const Key('p25-declick-preset-vinyl_crackle'),
        label: '黑胶爆音',
        selected: c.declickPresetId == 'vinyl_crackle',
        onTap: () => c.setDeclickPreset('vinyl_crackle'),
      ),
      _p6SelectChip(
        key: const Key('p25-declick-preset-report_only'),
        label: '仅报告',
        selected: c.declickPresetId == 'report_only',
        onTap: () => c.setDeclickPreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p25-declick-plan'),
    onPressed: c.planDeclick,
    child: const Text('规划去咔嗒'),
  ),
  if (c.declickPlan != null)
    Text(
      'repair ${c.declickPlan!.appliesRepair} · '
      'report ${c.declickPlan!.isReportOnly} · '
      'out ${c.declickPlan!.expectedOutputDurationSec}s',
      key: const Key('p25-declick-timing'),
    ),
  if (c.declickPlan != null)
    Text(c.declickPlan!.filterGraph, key: const Key('p25-declick-filter')),
  if (c.declickPlan != null)
    Text(
      [for (final w in c.declickPlan!.warnings) w.code].join(','),
      key: const Key('p25-declick-warnings'),
    ),
  if (c.declickNote != null)
    Text(c.declickNote!, key: const Key('p25-declick-note')),
];

List<Widget> phase26DeinterlaceWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 26 · 解交织', key: Key('p26-deint-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p26-deint-preset-broadcast_tff'),
        label: '广播 TFF',
        selected: c.deinterlacePresetId == 'broadcast_tff',
        onTap: () => c.setDeinterlacePreset('broadcast_tff'),
      ),
      _p6SelectChip(
        key: const Key('p26-deint-preset-broadcast_bff'),
        label: '广播 BFF',
        selected: c.deinterlacePresetId == 'broadcast_bff',
        onTap: () => c.setDeinterlacePreset('broadcast_bff'),
      ),
      _p6SelectChip(
        key: const Key('p26-deint-preset-archival_yadif'),
        label: '档案 Yadif',
        selected: c.deinterlacePresetId == 'archival_yadif',
        onTap: () => c.setDeinterlacePreset('archival_yadif'),
      ),
      _p6SelectChip(
        key: const Key('p26-deint-preset-report_only'),
        label: '仅报告',
        selected: c.deinterlacePresetId == 'report_only',
        onTap: () => c.setDeinterlacePreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p26-deint-plan'),
    onPressed: c.planDeinterlace,
    child: const Text('规划解交织'),
  ),
  if (c.deinterlacePlan != null)
    Text(
      'engine ${c.deinterlacePlan!.engine.id} · mode ${c.deinterlacePlan!.mode.id} · '
      'applied ${c.deinterlacePlan!.appliedFilter} · '
      'report ${c.deinterlacePlan!.reportOnly} · '
      'unchanged ${c.deinterlacePlan!.pixelsUnchanged}',
      key: const Key('p26-deint-metrics'),
    ),
  if (c.deinterlacePlan != null)
    Text(c.deinterlacePlan!.coreFilter, key: const Key('p26-deint-core')),
  if (c.deinterlaceNote != null)
    Text(c.deinterlaceNote!, key: const Key('p26-deint-note')),
];

List<Widget> phase26LetterboxCropWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 26 · 已知黑边裁切', key: Key('p26-crop-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p26-crop-preset-cinema_letterbox_unwrap'),
        label: '影院宽画幅',
        selected: c.letterboxCropPresetId == 'cinema_letterbox_unwrap',
        onTap: () => c.setLetterboxCropPreset('cinema_letterbox_unwrap'),
      ),
      _p6SelectChip(
        key: const Key('p26-crop-preset-pillarbox_unwrap'),
        label: '左右柱箱',
        selected: c.letterboxCropPresetId == 'pillarbox_unwrap',
        onTap: () => c.setLetterboxCropPreset('pillarbox_unwrap'),
      ),
      _p6SelectChip(
        key: const Key('p26-crop-preset-square_matte_unwrap'),
        label: '方形遮幅',
        selected: c.letterboxCropPresetId == 'square_matte_unwrap',
        onTap: () => c.setLetterboxCropPreset('square_matte_unwrap'),
      ),
      _p6SelectChip(
        key: const Key('p26-crop-preset-report_only'),
        label: '仅报告',
        selected: c.letterboxCropPresetId == 'report_only',
        onTap: () => c.setLetterboxCropPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p26-crop-plan'),
        onPressed: () => c.planLetterboxCrop(),
        child: const Text('规划黑边裁切'),
      ),
      TextButton(
        key: const Key('p26-crop-plan-empty'),
        onPressed: c.planLetterboxCropEmpty,
        child: const Text('规划（空几何）'),
      ),
    ],
  ),
  if (c.letterboxCropMissingCode != null)
    Text(c.letterboxCropMissingCode!, key: const Key('p26-crop-missing')),
  if (c.letterboxCropPlan?.appliedCrop != null)
    Text(
      'out ${c.letterboxCropPlan!.appliedCrop!.width}x'
      '${c.letterboxCropPlan!.appliedCrop!.height}',
      key: const Key('p26-crop-size'),
    ),
  if (c.letterboxCropPlan != null)
    Text(c.letterboxCropPlan!.filterGraph, key: const Key('p26-crop-filter')),
  if (c.letterboxCropNote != null)
    Text(c.letterboxCropNote!, key: const Key('p26-crop-note')),
];

List<Widget> phase26DenoiseWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 26 · 视频降噪', key: Key('p26-denoise-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p26-denoise-preset-interview_light'),
        label: '访谈轻降噪',
        selected: c.denoisePresetId == 'interview_light',
        onTap: () => c.setDenoisePreset('interview_light'),
      ),
      _p6SelectChip(
        key: const Key('p26-denoise-preset-run_and_gun'),
        label: '跑动加强',
        selected: c.denoisePresetId == 'run_and_gun',
        onTap: () => c.setDenoisePreset('run_and_gun'),
      ),
      _p6SelectChip(
        key: const Key('p26-denoise-preset-archival_nlmeans'),
        label: '档案 nlmeans',
        selected: c.denoisePresetId == 'archival_nlmeans',
        onTap: () => c.setDenoisePreset('archival_nlmeans'),
      ),
      _p6SelectChip(
        key: const Key('p26-denoise-preset-report_only'),
        label: '仅报告',
        selected: c.denoisePresetId == 'report_only',
        onTap: () => c.setDenoisePreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p26-denoise-plan'),
    onPressed: c.planDenoise,
    child: const Text('规划降噪'),
  ),
  if (c.denoisePlan != null)
    Text(
      'kind ${c.denoisePlan!.filterKind.id} · '
      'applied ${c.denoisePlan!.appliedFilter} · '
      'report ${c.denoisePlan!.reportOnly} · '
      'unchanged ${c.denoisePlan!.pixelsUnchanged}',
      key: const Key('p26-denoise-metrics'),
    ),
  if (c.denoisePlan != null)
    Text(c.denoisePlan!.filterGraph, key: const Key('p26-denoise-filter')),
  if (c.denoisePlan != null)
    Text(c.denoisePlan!.canonicalHash, key: const Key('p26-denoise-hash')),
  if (c.denoiseNote != null)
    Text(c.denoiseNote!, key: const Key('p26-denoise-note')),
];

List<Widget> phase26AdeclipWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 26 · 限幅修复', key: Key('p26-adeclip-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p26-adeclip-preset-dialogue_soft'),
        label: '对白轻修',
        selected: c.adeclipPresetId == 'dialogue_soft',
        onTap: () => c.setAdeclipPreset('dialogue_soft'),
      ),
      _p6SelectChip(
        key: const Key('p26-adeclip-preset-live_peak'),
        label: '现场峰值',
        selected: c.adeclipPresetId == 'live_peak',
        onTap: () => c.setAdeclipPreset('live_peak'),
      ),
      _p6SelectChip(
        key: const Key('p26-adeclip-preset-music_transient_safe'),
        label: '音乐瞬态保守',
        selected: c.adeclipPresetId == 'music_transient_safe',
        onTap: () => c.setAdeclipPreset('music_transient_safe'),
      ),
      _p6SelectChip(
        key: const Key('p26-adeclip-preset-report_only'),
        label: '仅报告',
        selected: c.adeclipPresetId == 'report_only',
        onTap: () => c.setAdeclipPreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p26-adeclip-plan'),
    onPressed: c.planAdeclip,
    child: const Text('规划限幅修复'),
  ),
  if (c.adeclipPlan != null)
    Text(
      'repair ${c.adeclipPlan!.appliesRepair} · '
      'report ${c.adeclipPlan!.isReportOnly} · '
      'out ${c.adeclipPlan!.expectedOutputDurationSec}s',
      key: const Key('p26-adeclip-timing'),
    ),
  if (c.adeclipPlan != null)
    Text(c.adeclipPlan!.filterGraph, key: const Key('p26-adeclip-filter')),
  if (c.adeclipPlan != null)
    Text(
      [for (final w in c.adeclipPlan!.warnings) w.code].join(','),
      key: const Key('p26-adeclip-warnings'),
    ),
  if (c.adeclipNote != null)
    Text(c.adeclipNote!, key: const Key('p26-adeclip-note')),
];

List<Widget> phase27BookendFadeWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 27 · 视频书签淡化', key: Key('p27-fade-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p27-fade-preset-soft_black_inout'),
        label: '柔和黑入出',
        selected: c.bookendFadePresetId == 'soft_black_inout',
        onTap: () => c.setBookendFadePreset('soft_black_inout'),
      ),
      _p6SelectChip(
        key: const Key('p27-fade-preset-open_from_black'),
        label: '黑场开场',
        selected: c.bookendFadePresetId == 'open_from_black',
        onTap: () => c.setBookendFadePreset('open_from_black'),
      ),
      _p6SelectChip(
        key: const Key('p27-fade-preset-close_to_black'),
        label: '黑场收尾',
        selected: c.bookendFadePresetId == 'close_to_black',
        onTap: () => c.setBookendFadePreset('close_to_black'),
      ),
      _p6SelectChip(
        key: const Key('p27-fade-preset-report_only'),
        label: '仅报告',
        selected: c.bookendFadePresetId == 'report_only',
        onTap: () => c.setBookendFadePreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p27-fade-plan'),
    onPressed: c.planBookendFade,
    child: const Text('规划书签淡化'),
  ),
  if (c.bookendFadePlan != null)
    Text(
      'applied ${c.bookendFadePlan!.appliedFilter} · '
      'report ${c.bookendFadePlan!.reportOnly} · '
      'unchanged ${c.bookendFadePlan!.pixelsUnchanged} · '
      'ok ${c.bookendFadePlan!.ok}',
      key: const Key('p27-fade-metrics'),
    ),
  if (c.bookendFadePlan != null)
    Text(c.bookendFadePlan!.coreFilter, key: const Key('p27-fade-core')),
  if (c.bookendFadeNote != null)
    Text(c.bookendFadeNote!, key: const Key('p27-fade-note')),
];

List<Widget> phase27DeliveryWatermarkWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 27 · 持久水印', key: Key('p27-wm-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p27-wm-preset-corner_bug_text'),
        label: '右下角版权字',
        selected: c.deliveryWatermarkPresetId == 'corner_bug_text',
        onTap: () => c.setDeliveryWatermarkPreset('corner_bug_text'),
      ),
      _p6SelectChip(
        key: const Key('p27-wm-preset-center_watermark'),
        label: '居中水印',
        selected: c.deliveryWatermarkPresetId == 'center_watermark',
        onTap: () => c.setDeliveryWatermarkPreset('center_watermark'),
      ),
      _p6SelectChip(
        key: const Key('p27-wm-preset-lower_right_logo'),
        label: '右下角 Logo',
        selected: c.deliveryWatermarkPresetId == 'lower_right_logo',
        onTap: () => c.setDeliveryWatermarkPreset('lower_right_logo'),
      ),
      _p6SelectChip(
        key: const Key('p27-wm-preset-report_only'),
        label: '仅报告',
        selected: c.deliveryWatermarkPresetId == 'report_only',
        onTap: () => c.setDeliveryWatermarkPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p27-wm-plan'),
        onPressed: () => c.planDeliveryWatermark(),
        child: const Text('规划持久水印'),
      ),
      TextButton(
        key: const Key('p27-wm-plan-empty'),
        onPressed: c.planDeliveryWatermarkEmpty,
        child: const Text('规划（空载荷）'),
      ),
    ],
  ),
  if (c.deliveryWatermarkMissingCode != null)
    Text(c.deliveryWatermarkMissingCode!, key: const Key('p27-wm-missing')),
  if (c.deliveryWatermarkPlan != null)
    Text(c.deliveryWatermarkPlan!.filterGraph, key: const Key('p27-wm-filter')),
  if (c.deliveryWatermarkNote != null)
    Text(c.deliveryWatermarkNote!, key: const Key('p27-wm-note')),
];

List<Widget> phase27WhiteBalanceWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 27 · 开尔文白平衡', key: Key('p27-wb-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p27-wb-preset-daylight_5600'),
        label: '日光 5600K',
        selected: c.whiteBalancePresetId == 'daylight_5600',
        onTap: () => c.setWhiteBalancePreset('daylight_5600'),
      ),
      _p6SelectChip(
        key: const Key('p27-wb-preset-tungsten_3200'),
        label: '钨丝 3200K',
        selected: c.whiteBalancePresetId == 'tungsten_3200',
        onTap: () => c.setWhiteBalancePreset('tungsten_3200'),
      ),
      _p6SelectChip(
        key: const Key('p27-wb-preset-cloudy_6500'),
        label: '阴天 6500K',
        selected: c.whiteBalancePresetId == 'cloudy_6500',
        onTap: () => c.setWhiteBalancePreset('cloudy_6500'),
      ),
      _p6SelectChip(
        key: const Key('p27-wb-preset-report_only'),
        label: '仅报告',
        selected: c.whiteBalancePresetId == 'report_only',
        onTap: () => c.setWhiteBalancePreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p27-wb-plan'),
    onPressed: c.planWhiteBalance,
    child: const Text('规划白平衡'),
  ),
  if (c.whiteBalancePlan != null)
    Text(
      'K ${c.whiteBalancePlan!.temperatureKelvin} · '
      'applied ${c.whiteBalancePlan!.appliedFilter} · '
      'report ${c.whiteBalancePlan!.reportOnly} · '
      'unchanged ${c.whiteBalancePlan!.pixelsUnchanged}',
      key: const Key('p27-wb-metrics'),
    ),
  if (c.whiteBalancePlan != null)
    Text(c.whiteBalancePlan!.filterGraph, key: const Key('p27-wb-filter')),
  if (c.whiteBalancePlan != null)
    Text(c.whiteBalancePlan!.canonicalHash, key: const Key('p27-wb-hash')),
  if (c.whiteBalanceNote != null)
    Text(c.whiteBalanceNote!, key: const Key('p27-wb-note')),
];

List<Widget> phase27BookendAfadeWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 27 · 音频书签淡化', key: Key('p27-afade-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p27-afade-preset-soft_hsin_inout'),
        label: '柔和半正弦',
        selected: c.bookendAfadePresetId == 'soft_hsin_inout',
        onTap: () => c.setBookendAfadePreset('soft_hsin_inout'),
      ),
      _p6SelectChip(
        key: const Key('p27-afade-preset-linear_tri_inout'),
        label: '线性三角',
        selected: c.bookendAfadePresetId == 'linear_tri_inout',
        onTap: () => c.setBookendAfadePreset('linear_tri_inout'),
      ),
      _p6SelectChip(
        key: const Key('p27-afade-preset-music_exp_out'),
        label: '音乐指数淡出',
        selected: c.bookendAfadePresetId == 'music_exp_out',
        onTap: () => c.setBookendAfadePreset('music_exp_out'),
      ),
      _p6SelectChip(
        key: const Key('p27-afade-preset-report_only'),
        label: '仅报告',
        selected: c.bookendAfadePresetId == 'report_only',
        onTap: () => c.setBookendAfadePreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p27-afade-plan'),
    onPressed: c.planBookendAfade,
    child: const Text('规划音频书签'),
  ),
  if (c.bookendAfadePlan != null)
    Text(
      'fade ${c.bookendAfadePlan!.appliesFade} · '
      'report ${c.bookendAfadePlan!.isReportOnly} · '
      'out ${c.bookendAfadePlan!.expectedOutputDurationSec}s',
      key: const Key('p27-afade-timing'),
    ),
  if (c.bookendAfadePlan != null)
    Text(c.bookendAfadePlan!.filterGraph, key: const Key('p27-afade-filter')),
  if (c.bookendAfadePlan != null)
    Text(
      [for (final w in c.bookendAfadePlan!.warnings) w.code].join(','),
      key: const Key('p27-afade-warnings'),
    ),
  if (c.bookendAfadeNote != null)
    Text(c.bookendAfadeNote!, key: const Key('p27-afade-note')),
];

List<Widget> phase28FreezeHoldWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 28 · 冻结帧 hold', key: Key('p28-hold-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p28-hold-preset-tail_hold_1s'),
        label: '片尾 1 秒',
        selected: c.freezeHoldPresetId == 'tail_hold_1s',
        onTap: () => c.setFreezeHoldPreset('tail_hold_1s'),
      ),
      _p6SelectChip(
        key: const Key('p28-hold-preset-head_hold_0_5s'),
        label: '片首 0.5 秒',
        selected: c.freezeHoldPresetId == 'head_hold_0_5s',
        onTap: () => c.setFreezeHoldPreset('head_hold_0_5s'),
      ),
      _p6SelectChip(
        key: const Key('p28-hold-preset-tail_hold_2s'),
        label: '片尾 2 秒',
        selected: c.freezeHoldPresetId == 'tail_hold_2s',
        onTap: () => c.setFreezeHoldPreset('tail_hold_2s'),
      ),
      _p6SelectChip(
        key: const Key('p28-hold-preset-report_only'),
        label: '仅报告',
        selected: c.freezeHoldPresetId == 'report_only',
        onTap: () => c.setFreezeHoldPreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p28-hold-plan'),
    onPressed: c.planFreezeHold,
    child: const Text('规划冻结帧'),
  ),
  if (c.freezeHoldPlan != null)
    Text(
      'applied ${c.freezeHoldPlan!.appliedFilter} · '
      'report ${c.freezeHoldPlan!.reportOnly} · '
      'unchanged ${c.freezeHoldPlan!.pixelsUnchanged} · '
      'ok ${c.freezeHoldPlan!.ok} · '
      'out ${c.freezeHoldPlan!.outputDurationSeconds}s',
      key: const Key('p28-hold-metrics'),
    ),
  if (c.freezeHoldPlan != null)
    Text(c.freezeHoldPlan!.coreFilter, key: const Key('p28-hold-core')),
  if (c.freezeHoldNote != null)
    Text(c.freezeHoldNote!, key: const Key('p28-hold-note')),
];

List<Widget> phase28DeliveryOrientationWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 28 · 交付取向校正', key: Key('p28-orient-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p28-orient-preset-rotate_clock_90'),
        label: '顺时针 90°',
        selected: c.deliveryOrientationPresetId == 'rotate_clock_90',
        onTap: () => c.setDeliveryOrientationPreset('rotate_clock_90'),
      ),
      _p6SelectChip(
        key: const Key('p28-orient-preset-rotate_cclock_90'),
        label: '逆时针 90°',
        selected: c.deliveryOrientationPresetId == 'rotate_cclock_90',
        onTap: () => c.setDeliveryOrientationPreset('rotate_cclock_90'),
      ),
      _p6SelectChip(
        key: const Key('p28-orient-preset-rotate_180_via_clock_flip_pair'),
        label: '180° 链式',
        selected:
            c.deliveryOrientationPresetId == 'rotate_180_via_clock_flip_pair',
        onTap: () =>
            c.setDeliveryOrientationPreset('rotate_180_via_clock_flip_pair'),
      ),
      _p6SelectChip(
        key: const Key('p28-orient-preset-report_only'),
        label: '仅报告',
        selected: c.deliveryOrientationPresetId == 'report_only',
        onTap: () => c.setDeliveryOrientationPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p28-orient-plan'),
        onPressed: () => c.planDeliveryOrientation(),
        child: const Text('规划取向校正'),
      ),
      TextButton(
        key: const Key('p28-orient-plan-empty'),
        onPressed: c.planDeliveryOrientationEmpty,
        child: const Text('规划（空规格）'),
      ),
    ],
  ),
  if (c.deliveryOrientationMissingCode != null)
    Text(
      c.deliveryOrientationMissingCode!,
      key: const Key('p28-orient-missing'),
    ),
  if (c.deliveryOrientationPlan != null)
    Text(
      c.deliveryOrientationPlan!.filterGraph,
      key: const Key('p28-orient-filter'),
    ),
  if (c.deliveryOrientationNote != null)
    Text(c.deliveryOrientationNote!, key: const Key('p28-orient-note')),
];

List<Widget> phase28SharpenWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 28 · 画面锐化', key: Key('p28-sharpen-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p28-sharpen-preset-subtle_luma'),
        label: '轻度亮度',
        selected: c.sharpenPresetId == 'subtle_luma',
        onTap: () => c.setSharpenPreset('subtle_luma'),
      ),
      _p6SelectChip(
        key: const Key('p28-sharpen-preset-standard_luma'),
        label: '标准亮度',
        selected: c.sharpenPresetId == 'standard_luma',
        onTap: () => c.setSharpenPreset('standard_luma'),
      ),
      _p6SelectChip(
        key: const Key('p28-sharpen-preset-strong_luma'),
        label: '较强亮度',
        selected: c.sharpenPresetId == 'strong_luma',
        onTap: () => c.setSharpenPreset('strong_luma'),
      ),
      _p6SelectChip(
        key: const Key('p28-sharpen-preset-report_only'),
        label: '仅报告',
        selected: c.sharpenPresetId == 'report_only',
        onTap: () => c.setSharpenPreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p28-sharpen-plan'),
    onPressed: c.planSharpen,
    child: const Text('规划锐化'),
  ),
  if (c.sharpenPlan != null)
    Text(
      'la ${c.sharpenPlan!.lumaAmount} · '
      'applied ${c.sharpenPlan!.appliedFilter} · '
      'report ${c.sharpenPlan!.reportOnly} · '
      'unchanged ${c.sharpenPlan!.pixelsUnchanged}',
      key: const Key('p28-sharpen-metrics'),
    ),
  if (c.sharpenPlan != null)
    Text(c.sharpenPlan!.filterGraph, key: const Key('p28-sharpen-filter')),
  if (c.sharpenPlan != null)
    Text(c.sharpenPlan!.canonicalHash, key: const Key('p28-sharpen-hash')),
  if (c.sharpenNote != null)
    Text(c.sharpenNote!, key: const Key('p28-sharpen-note')),
];

List<Widget> phase28AvDelayWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 28 · 音画延迟', key: Key('p28-avd-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p28-avd-preset-audio_lag_40ms'),
        label: '口播 40 ms',
        selected: c.avDelayPresetId == 'audio_lag_40ms',
        onTap: () => c.setAvDelayPreset('audio_lag_40ms'),
      ),
      _p6SelectChip(
        key: const Key('p28-avd-preset-audio_lag_80ms'),
        label: '口播 80 ms',
        selected: c.avDelayPresetId == 'audio_lag_80ms',
        onTap: () => c.setAvDelayPreset('audio_lag_80ms'),
      ),
      _p6SelectChip(
        key: const Key('p28-avd-preset-stereo_uniform_20ms'),
        label: '立体声 20 ms',
        selected: c.avDelayPresetId == 'stereo_uniform_20ms',
        onTap: () => c.setAvDelayPreset('stereo_uniform_20ms'),
      ),
      _p6SelectChip(
        key: const Key('p28-avd-preset-report_only'),
        label: '仅报告',
        selected: c.avDelayPresetId == 'report_only',
        onTap: () => c.setAvDelayPreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p28-avd-plan'),
    onPressed: c.planAvDelay,
    child: const Text('规划音画延迟'),
  ),
  if (c.avDelayPlan != null)
    Text(
      'delay ${c.avDelayPlan!.appliesDelay} · '
      'report ${c.avDelayPlan!.isReportOnly} · '
      'out ${c.avDelayPlan!.expectedOutputDurationSec}s',
      key: const Key('p28-avd-timing'),
    ),
  if (c.avDelayPlan != null)
    Text(c.avDelayPlan!.filterGraph, key: const Key('p28-avd-filter')),
  if (c.avDelayPlan != null)
    Text(
      [for (final w in c.avDelayPlan!.warnings) w.code].join(','),
      key: const Key('p28-avd-warnings'),
    ),
  if (c.avDelayNote != null)
    Text(c.avDelayNote!, key: const Key('p28-avd-note')),
];

List<Widget> phase29DeskewRotateWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 29 · 水平微调', key: Key('p29-deskew-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p29-deskew-preset-deskew_ccw_1deg'),
        label: '逆时针 1°',
        selected: c.deskewRotatePresetId == 'deskew_ccw_1deg',
        onTap: () => c.setDeskewRotatePreset('deskew_ccw_1deg'),
      ),
      _p6SelectChip(
        key: const Key('p29-deskew-preset-deskew_cw_1deg'),
        label: '顺时针 1°',
        selected: c.deskewRotatePresetId == 'deskew_cw_1deg',
        onTap: () => c.setDeskewRotatePreset('deskew_cw_1deg'),
      ),
      _p6SelectChip(
        key: const Key('p29-deskew-preset-deskew_ccw_2deg'),
        label: '逆时针 2°',
        selected: c.deskewRotatePresetId == 'deskew_ccw_2deg',
        onTap: () => c.setDeskewRotatePreset('deskew_ccw_2deg'),
      ),
      _p6SelectChip(
        key: const Key('p29-deskew-preset-report_only'),
        label: '仅报告',
        selected: c.deskewRotatePresetId == 'report_only',
        onTap: () => c.setDeskewRotatePreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p29-deskew-plan'),
    onPressed: c.planDeskewRotate,
    child: const Text('规划水平微调'),
  ),
  if (c.deskewRotatePlan != null)
    Text(
      'applied ${c.deskewRotatePlan!.appliedFilter} · '
      'report ${c.deskewRotatePlan!.reportOnly} · '
      'unchanged ${c.deskewRotatePlan!.pixelsUnchanged} · '
      'ok ${c.deskewRotatePlan!.ok} · '
      'angle ${c.deskewRotatePlan!.appliedAngleDegrees}deg',
      key: const Key('p29-deskew-metrics'),
    ),
  if (c.deskewRotatePlan != null)
    Text(c.deskewRotatePlan!.coreFilter, key: const Key('p29-deskew-core')),
  if (c.deskewRotateNote != null)
    Text(c.deskewRotateNote!, key: const Key('p29-deskew-note')),
];

List<Widget> phase29DeliveryFlipWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 29 · 交付镜像翻转', key: Key('p29-flip-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p29-flip-preset-mirror_horizontal'),
        label: '水平镜像',
        selected: c.deliveryFlipPresetId == 'mirror_horizontal',
        onTap: () => c.setDeliveryFlipPreset('mirror_horizontal'),
      ),
      _p6SelectChip(
        key: const Key('p29-flip-preset-mirror_vertical'),
        label: '垂直镜像',
        selected: c.deliveryFlipPresetId == 'mirror_vertical',
        onTap: () => c.setDeliveryFlipPreset('mirror_vertical'),
      ),
      _p6SelectChip(
        key: const Key('p29-flip-preset-mirror_both'),
        label: '水平+垂直',
        selected: c.deliveryFlipPresetId == 'mirror_both',
        onTap: () => c.setDeliveryFlipPreset('mirror_both'),
      ),
      _p6SelectChip(
        key: const Key('p29-flip-preset-report_only'),
        label: '仅报告',
        selected: c.deliveryFlipPresetId == 'report_only',
        onTap: () => c.setDeliveryFlipPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p29-flip-plan'),
        onPressed: () => c.planDeliveryFlip(),
        child: const Text('规划镜像翻转'),
      ),
      TextButton(
        key: const Key('p29-flip-plan-empty'),
        onPressed: c.planDeliveryFlipEmpty,
        child: const Text('规划（空规格）'),
      ),
    ],
  ),
  if (c.deliveryFlipMissingCode != null)
    Text(c.deliveryFlipMissingCode!, key: const Key('p29-flip-missing')),
  if (c.deliveryFlipPlan != null)
    Text(c.deliveryFlipPlan!.filterGraph, key: const Key('p29-flip-filter')),
  if (c.deliveryFlipNote != null)
    Text(c.deliveryFlipNote!, key: const Key('p29-flip-note')),
];

List<Widget> phase29DebandWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 29 · 画面去带', key: Key('p29-deband-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p29-deband-preset-subtle_deband'),
        label: '轻度去带',
        selected: c.debandPresetId == 'subtle_deband',
        onTap: () => c.setDebandPreset('subtle_deband'),
      ),
      _p6SelectChip(
        key: const Key('p29-deband-preset-medium_deband'),
        label: '中度去带',
        selected: c.debandPresetId == 'medium_deband',
        onTap: () => c.setDebandPreset('medium_deband'),
      ),
      _p6SelectChip(
        key: const Key('p29-deband-preset-strong_deband'),
        label: '较强去带',
        selected: c.debandPresetId == 'strong_deband',
        onTap: () => c.setDebandPreset('strong_deband'),
      ),
      _p6SelectChip(
        key: const Key('p29-deband-preset-report_only'),
        label: '仅报告',
        selected: c.debandPresetId == 'report_only',
        onTap: () => c.setDebandPreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p29-deband-plan'),
    onPressed: c.planDeband,
    child: const Text('规划去带'),
  ),
  if (c.debandPlan != null)
    Text(
      '1thr ${c.debandPlan!.planeThr1} · '
      'range ${c.debandPlan!.range} · '
      'applied ${c.debandPlan!.appliedFilter} · '
      'report ${c.debandPlan!.reportOnly} · '
      'unchanged ${c.debandPlan!.pixelsUnchanged}',
      key: const Key('p29-deband-metrics'),
    ),
  if (c.debandPlan != null)
    Text(c.debandPlan!.filterGraph, key: const Key('p29-deband-filter')),
  if (c.debandPlan != null)
    Text(c.debandPlan!.canonicalHash, key: const Key('p29-deband-hash')),
  if (c.debandNote != null)
    Text(c.debandNote!, key: const Key('p29-deband-note')),
];

List<Widget> phase29RumbleHighpassWidgets(ProfessionalWorkbenchController c) =>
    [
      const SizedBox(height: 8),
      const Text('Phase 29 · 隆隆高通', key: Key('p29-rumble-title')),
      Wrap(
        children: [
          _p6SelectChip(
            key: const Key('p29-rumble-preset-rumble_cut_40'),
            label: '40 Hz',
            selected: c.rumbleHighpassPresetId == 'rumble_cut_40',
            onTap: () => c.setRumbleHighpassPreset('rumble_cut_40'),
          ),
          _p6SelectChip(
            key: const Key('p29-rumble-preset-rumble_cut_80'),
            label: '80 Hz',
            selected: c.rumbleHighpassPresetId == 'rumble_cut_80',
            onTap: () => c.setRumbleHighpassPreset('rumble_cut_80'),
          ),
          _p6SelectChip(
            key: const Key('p29-rumble-preset-rumble_cut_120'),
            label: '120 Hz',
            selected: c.rumbleHighpassPresetId == 'rumble_cut_120',
            onTap: () => c.setRumbleHighpassPreset('rumble_cut_120'),
          ),
          _p6SelectChip(
            key: const Key('p29-rumble-preset-report_only'),
            label: '仅报告',
            selected: c.rumbleHighpassPresetId == 'report_only',
            onTap: () => c.setRumbleHighpassPreset('report_only'),
          ),
        ],
      ),
      TextButton(
        key: const Key('p29-rumble-plan'),
        onPressed: c.planRumbleHighpass,
        child: const Text('规划隆隆高通'),
      ),
      if (c.rumbleHighpassPlan != null)
        Text(
          'highpass ${c.rumbleHighpassPlan!.appliesHighpass} · '
          'report ${c.rumbleHighpassPlan!.isReportOnly} · '
          'out ${c.rumbleHighpassPlan!.expectedOutputDurationSec}s',
          key: const Key('p29-rumble-timing'),
        ),
      if (c.rumbleHighpassPlan != null)
        Text(
          c.rumbleHighpassPlan!.filterGraph,
          key: const Key('p29-rumble-filter'),
        ),
      if (c.rumbleHighpassPlan != null)
        Text(
          [for (final w in c.rumbleHighpassPlan!.warnings) w.code].join(','),
          key: const Key('p29-rumble-warnings'),
        ),
      if (c.rumbleHighpassNote != null)
        Text(c.rumbleHighpassNote!, key: const Key('p29-rumble-note')),
    ];

List<Widget> phase30ExpandRotateWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 30 · 包围盒扩张旋转', key: Key('p30-expand-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p30-expand-preset-expand_ccw_30deg'),
        label: '逆时针 30°',
        selected: c.expandRotatePresetId == 'expand_ccw_30deg',
        onTap: () => c.setExpandRotatePreset('expand_ccw_30deg'),
      ),
      _p6SelectChip(
        key: const Key('p30-expand-preset-expand_cw_30deg'),
        label: '顺时针 30°',
        selected: c.expandRotatePresetId == 'expand_cw_30deg',
        onTap: () => c.setExpandRotatePreset('expand_cw_30deg'),
      ),
      _p6SelectChip(
        key: const Key('p30-expand-preset-expand_ccw_45deg'),
        label: '逆时针 45°',
        selected: c.expandRotatePresetId == 'expand_ccw_45deg',
        onTap: () => c.setExpandRotatePreset('expand_ccw_45deg'),
      ),
      _p6SelectChip(
        key: const Key('p30-expand-preset-report_only'),
        label: '仅报告',
        selected: c.expandRotatePresetId == motion.expandRotateReportOnlyId,
        onTap: () => c.setExpandRotatePreset(motion.expandRotateReportOnlyId),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p30-expand-plan'),
        onPressed: c.planExpandRotate,
        child: const Text('规划扩张旋转'),
      ),
      TextButton(
        key: const Key('p30-expand-plan-zero'),
        onPressed: c.planExpandRotateZero,
        child: const Text('规划 0°'),
      ),
      TextButton(
        key: const Key('p30-expand-plan-90'),
        onPressed: c.planExpandRotateRightAngle,
        child: const Text('规划 90°'),
      ),
    ],
  ),
  if (c.expandRotatePlan != null)
    Text(
      'applied ${c.expandRotatePlan!.appliedFilter} · '
      'report ${c.expandRotatePlan!.reportOnly} · '
      'unchanged ${c.expandRotatePlan!.pixelsUnchanged} · '
      'ok ${c.expandRotatePlan!.ok} · '
      'angle ${c.expandRotatePlan!.appliedAngleDegrees}deg · '
      'out ${c.expandRotatePlan!.outputWidth}x${c.expandRotatePlan!.outputHeight}',
      key: const Key('p30-expand-metrics'),
    ),
  if (c.expandRotatePlan != null)
    Text(c.expandRotatePlan!.coreFilter, key: const Key('p30-expand-core')),
  if (c.expandRotatePlan?.errorCode != null)
    Text(
      c.expandRotatePlan!.errorCode!.name,
      key: const Key('p30-expand-error'),
    ),
  if (c.expandRotatePlan != null)
    Text(
      [for (final w in c.expandRotatePlan!.warnings) w.code.id].join(','),
      key: const Key('p30-expand-warnings'),
    ),
  if (c.expandRotateNote != null)
    Text(c.expandRotateNote!, key: const Key('p30-expand-note')),
];

List<Widget> phase30DeliveryPhotosensitivityWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 30 · 交付观感安全', key: Key('p30-photosens-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p30-photosens-preset-photosens_standard'),
        label: '标准',
        selected: c.deliveryPhotosensitivityPresetId == 'photosens_standard',
        onTap: () => c.setDeliveryPhotosensitivityPreset('photosens_standard'),
      ),
      _p6SelectChip(
        key: const Key('p30-photosens-preset-photosens_strict'),
        label: '严格',
        selected: c.deliveryPhotosensitivityPresetId == 'photosens_strict',
        onTap: () => c.setDeliveryPhotosensitivityPreset('photosens_strict'),
      ),
      _p6SelectChip(
        key: const Key('p30-photosens-preset-photosens_mild'),
        label: '轻微',
        selected: c.deliveryPhotosensitivityPresetId == 'photosens_mild',
        onTap: () => c.setDeliveryPhotosensitivityPreset('photosens_mild'),
      ),
      _p6SelectChip(
        key: const Key('p30-photosens-preset-report_only'),
        label: '仅报告',
        selected: c.deliveryPhotosensitivityPresetId == 'report_only',
        onTap: () => c.setDeliveryPhotosensitivityPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p30-photosens-plan'),
        onPressed: c.planDeliveryPhotosensitivity,
        child: const Text('规划观感安全'),
      ),
      TextButton(
        key: const Key('p30-photosens-plan-empty'),
        onPressed: c.planDeliveryPhotosensitivityEmpty,
        child: const Text('规划空规格'),
      ),
    ],
  ),
  if (c.deliveryPhotosensitivityPlan != null)
    Text(
      c.deliveryPhotosensitivityPlan!.filterGraph,
      key: const Key('p30-photosens-filter'),
    ),
  if (c.deliveryPhotosensitivityMissingCode != null)
    Text(
      c.deliveryPhotosensitivityMissingCode!,
      key: const Key('p30-photosens-missing'),
    ),
  if (c.deliveryPhotosensitivityNote != null)
    Text(c.deliveryPhotosensitivityNote!, key: const Key('p30-photosens-note')),
];

List<Widget> phase30DeblockWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 30 · 画面去块', key: Key('p30-deblock-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p30-deblock-preset-subtle_deblock'),
        label: '轻度',
        selected: c.deblockPresetId == 'subtle_deblock',
        onTap: () => c.setDeblockPreset('subtle_deblock'),
      ),
      _p6SelectChip(
        key: const Key('p30-deblock-preset-medium_deblock'),
        label: '中度',
        selected: c.deblockPresetId == 'medium_deblock',
        onTap: () => c.setDeblockPreset('medium_deblock'),
      ),
      _p6SelectChip(
        key: const Key('p30-deblock-preset-strong_deblock'),
        label: '强度',
        selected: c.deblockPresetId == 'strong_deblock',
        onTap: () => c.setDeblockPreset('strong_deblock'),
      ),
      _p6SelectChip(
        key: const Key('p30-deblock-preset-report_only'),
        label: '仅报告',
        selected: c.deblockPresetId == 'report_only',
        onTap: () => c.setDeblockPreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p30-deblock-plan'),
    onPressed: c.planDeblock,
    child: const Text('规划去块'),
  ),
  if (c.deblockPlan != null)
    Text(
      'applied ${c.deblockPlan!.appliedFilter} · '
      'report ${c.deblockPlan!.reportOnly} · '
      'unchanged ${c.deblockPlan!.pixelsUnchanged} · '
      'ok ${c.deblockPlan!.ok}',
      key: const Key('p30-deblock-metrics'),
    ),
  if (c.deblockPlan != null)
    Text(c.deblockPlan!.filterGraph, key: const Key('p30-deblock-filter')),
  if (c.deblockPlan != null)
    Text(c.deblockPlan!.canonicalHash, key: const Key('p30-deblock-hash')),
  if (c.deblockNote != null)
    Text(c.deblockNote!, key: const Key('p30-deblock-note')),
];

List<Widget> phase30HissLowpassWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 30 · 嘶声低通', key: Key('p30-hiss-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p30-hiss-preset-hiss_cut_8k'),
        label: '8 kHz',
        selected: c.hissLowpassPresetId == 'hiss_cut_8k',
        onTap: () => c.setHissLowpassPreset('hiss_cut_8k'),
      ),
      _p6SelectChip(
        key: const Key('p30-hiss-preset-hiss_cut_10k'),
        label: '10 kHz',
        selected: c.hissLowpassPresetId == 'hiss_cut_10k',
        onTap: () => c.setHissLowpassPreset('hiss_cut_10k'),
      ),
      _p6SelectChip(
        key: const Key('p30-hiss-preset-hiss_cut_12k'),
        label: '12 kHz',
        selected: c.hissLowpassPresetId == 'hiss_cut_12k',
        onTap: () => c.setHissLowpassPreset('hiss_cut_12k'),
      ),
      _p6SelectChip(
        key: const Key('p30-hiss-preset-report_only'),
        label: '仅报告',
        selected: c.hissLowpassPresetId == 'report_only',
        onTap: () => c.setHissLowpassPreset('report_only'),
      ),
    ],
  ),
  TextButton(
    key: const Key('p30-hiss-plan'),
    onPressed: c.planHissLowpass,
    child: const Text('规划嘶声低通'),
  ),
  if (c.hissLowpassPlan != null)
    Text(
      'lowpass ${c.hissLowpassPlan!.appliesLowpass} · '
      'report ${c.hissLowpassPlan!.isReportOnly} · '
      'out ${c.hissLowpassPlan!.expectedOutputDurationSec}s',
      key: const Key('p30-hiss-timing'),
    ),
  if (c.hissLowpassPlan != null)
    Text(c.hissLowpassPlan!.filterGraph, key: const Key('p30-hiss-filter')),
  if (c.hissLowpassPlan != null)
    Text(
      [for (final w in c.hissLowpassPlan!.warnings) w.code].join(','),
      key: const Key('p30-hiss-warnings'),
    ),
  if (c.hissLowpassNote != null)
    Text(c.hissLowpassNote!, key: const Key('p30-hiss-note')),
];

List<Widget> phase31KeystonePerspectiveWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 31 · 梯形校正', key: Key('p31-keystone-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p31-keystone-preset-keystone_mild'),
        label: '轻度',
        selected: c.keystonePerspectivePresetId == 'keystone_mild',
        onTap: () => c.setKeystonePerspectivePreset('keystone_mild'),
      ),
      _p6SelectChip(
        key: const Key('p31-keystone-preset-keystone_medium'),
        label: '中度',
        selected: c.keystonePerspectivePresetId == 'keystone_medium',
        onTap: () => c.setKeystonePerspectivePreset('keystone_medium'),
      ),
      _p6SelectChip(
        key: const Key('p31-keystone-preset-keystone_strong'),
        label: '强度',
        selected: c.keystonePerspectivePresetId == 'keystone_strong',
        onTap: () => c.setKeystonePerspectivePreset('keystone_strong'),
      ),
      _p6SelectChip(
        key: const Key('p31-keystone-preset-report_only'),
        label: '仅报告',
        selected:
            c.keystonePerspectivePresetId ==
            motion.keystonePerspectiveReportOnlyId,
        onTap: () => c.setKeystonePerspectivePreset(
          motion.keystonePerspectiveReportOnlyId,
        ),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p31-keystone-plan'),
        onPressed: c.planKeystonePerspective,
        child: const Text('规划梯形校正'),
      ),
      TextButton(
        key: const Key('p31-keystone-plan-empty'),
        onPressed: c.planKeystonePerspectiveEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p31-keystone-plan-invalid'),
        onPressed: c.planKeystonePerspectiveInvalid,
        child: const Text('规划交叉四角'),
      ),
    ],
  ),
  if (c.keystonePerspectivePlan != null)
    Text(
      'applied ${c.keystonePerspectivePlan!.appliedFilter} · '
      'report ${c.keystonePerspectivePlan!.reportOnly} · '
      'unchanged ${c.keystonePerspectivePlan!.pixelsUnchanged} · '
      'ok ${c.keystonePerspectivePlan!.ok} · '
      'out ${c.keystonePerspectivePlan!.outputWidth}x${c.keystonePerspectivePlan!.outputHeight}',
      key: const Key('p31-keystone-metrics'),
    ),
  if (c.keystonePerspectivePlan != null)
    Text(
      c.keystonePerspectivePlan!.coreFilter,
      key: const Key('p31-keystone-core'),
    ),
  if (c.keystonePerspectivePlan?.errorCode != null)
    Text(
      c.keystonePerspectivePlan!.errorCode!.name,
      key: const Key('p31-keystone-error'),
    ),
  if (c.keystonePerspectiveNote != null)
    Text(c.keystonePerspectiveNote!, key: const Key('p31-keystone-note')),
];

List<Widget> phase31DeliveryDelogoWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 31 · 交付去标', key: Key('p31-delogo-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p31-delogo-preset-delogo_exact'),
        label: '原样矩形',
        selected: c.deliveryDelogoPresetId == 'delogo_exact',
        onTap: () => c.setDeliveryDelogoPreset('delogo_exact'),
      ),
      _p6SelectChip(
        key: const Key('p31-delogo-preset-delogo_padded_2'),
        label: '扩展 2 px',
        selected: c.deliveryDelogoPresetId == 'delogo_padded_2',
        onTap: () => c.setDeliveryDelogoPreset('delogo_padded_2'),
      ),
      _p6SelectChip(
        key: const Key('p31-delogo-preset-delogo_padded_4'),
        label: '扩展 4 px',
        selected: c.deliveryDelogoPresetId == 'delogo_padded_4',
        onTap: () => c.setDeliveryDelogoPreset('delogo_padded_4'),
      ),
      _p6SelectChip(
        key: const Key('p31-delogo-preset-report_only'),
        label: '仅报告',
        selected: c.deliveryDelogoPresetId == 'report_only',
        onTap: () => c.setDeliveryDelogoPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p31-delogo-plan'),
        onPressed: c.planDeliveryDelogo,
        child: const Text('规划去标'),
      ),
      TextButton(
        key: const Key('p31-delogo-plan-empty'),
        onPressed: c.planDeliveryDelogoEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p31-delogo-plan-invalid'),
        onPressed: c.planDeliveryDelogoInvalid,
        child: const Text('规划非法矩形'),
      ),
    ],
  ),
  if (c.deliveryDelogoPlan != null)
    Text(
      c.deliveryDelogoPlan!.filterGraph,
      key: const Key('p31-delogo-filter'),
    ),
  if (c.deliveryDelogoMissingCode != null)
    Text(c.deliveryDelogoMissingCode!, key: const Key('p31-delogo-missing')),
  if (c.deliveryDelogoNote != null)
    Text(c.deliveryDelogoNote!, key: const Key('p31-delogo-note')),
];

List<Widget> phase31ColorspaceMatrixWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 31 · 色域矩阵', key: Key('p31-colorspace-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p31-colorspace-preset-matrix_601_525_to_709'),
        label: '601-525→709',
        selected: c.colorspaceMatrixPresetId == 'matrix_601_525_to_709',
        onTap: () => c.setColorspaceMatrixPreset('matrix_601_525_to_709'),
      ),
      _p6SelectChip(
        key: const Key('p31-colorspace-preset-matrix_601_625_to_709'),
        label: '601-625→709',
        selected: c.colorspaceMatrixPresetId == 'matrix_601_625_to_709',
        onTap: () => c.setColorspaceMatrixPreset('matrix_601_625_to_709'),
      ),
      _p6SelectChip(
        key: const Key('p31-colorspace-preset-matrix_709_to_601_525'),
        label: '709→601-525',
        selected: c.colorspaceMatrixPresetId == 'matrix_709_to_601_525',
        onTap: () => c.setColorspaceMatrixPreset('matrix_709_to_601_525'),
      ),
      _p6SelectChip(
        key: const Key('p31-colorspace-preset-report_only'),
        label: '仅报告',
        selected: c.colorspaceMatrixPresetId == 'report_only',
        onTap: () => c.setColorspaceMatrixPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p31-colorspace-plan'),
        onPressed: c.planColorspaceMatrix,
        child: const Text('规划色域矩阵'),
      ),
      TextButton(
        key: const Key('p31-colorspace-plan-empty'),
        onPressed: c.planColorspaceMatrixEmpty,
        child: const Text('规划空规格'),
      ),
    ],
  ),
  if (c.colorspaceMatrixPlan != null)
    Text(
      c.colorspaceMatrixPlan!.filterGraph,
      key: const Key('p31-colorspace-filter'),
    ),
  if (c.colorspaceMatrixMissingCode != null)
    Text(
      c.colorspaceMatrixMissingCode!,
      key: const Key('p31-colorspace-missing'),
    ),
  if (c.colorspaceMatrixNote != null)
    Text(c.colorspaceMatrixNote!, key: const Key('p31-colorspace-note')),
];

List<Widget> phase31MainsHumNotchWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 31 · 市电哼声陷波', key: Key('p31-hum-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p31-hum-preset-hum_notch_50'),
        label: '50 Hz',
        selected: c.mainsHumNotchPresetId == 'hum_notch_50',
        onTap: () => c.setMainsHumNotchPreset('hum_notch_50'),
      ),
      _p6SelectChip(
        key: const Key('p31-hum-preset-hum_notch_60'),
        label: '60 Hz',
        selected: c.mainsHumNotchPresetId == 'hum_notch_60',
        onTap: () => c.setMainsHumNotchPreset('hum_notch_60'),
      ),
      _p6SelectChip(
        key: const Key('p31-hum-preset-hum_notch_50_harmonics'),
        label: '50 Hz 谐波',
        selected: c.mainsHumNotchPresetId == 'hum_notch_50_harmonics',
        onTap: () => c.setMainsHumNotchPreset('hum_notch_50_harmonics'),
      ),
      _p6SelectChip(
        key: const Key('p31-hum-preset-hum_notch_60_harmonics'),
        label: '60 Hz 谐波',
        selected: c.mainsHumNotchPresetId == 'hum_notch_60_harmonics',
        onTap: () => c.setMainsHumNotchPreset('hum_notch_60_harmonics'),
      ),
      _p6SelectChip(
        key: const Key('p31-hum-preset-report_only'),
        label: '仅报告',
        selected: c.mainsHumNotchPresetId == 'report_only',
        onTap: () => c.setMainsHumNotchPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p31-hum-plan'),
        onPressed: c.planMainsHumNotch,
        child: const Text('规划哼声陷波'),
      ),
      TextButton(
        key: const Key('p31-hum-plan-invalid'),
        onPressed: c.planMainsHumNotchInvalid,
        child: const Text('规划非法频率'),
      ),
    ],
  ),
  if (c.mainsHumNotchPlan != null)
    Text(
      'bandreject ${c.mainsHumNotchPlan!.appliesBandreject} · '
      'report ${c.mainsHumNotchPlan!.isReportOnly} · '
      'out ${c.mainsHumNotchPlan!.expectedOutputDurationSec}s',
      key: const Key('p31-hum-timing'),
    ),
  if (c.mainsHumNotchPlan != null)
    Text(c.mainsHumNotchPlan!.filterGraph, key: const Key('p31-hum-filter')),
  if (c.mainsHumNotchPlan != null)
    Text(
      [for (final w in c.mainsHumNotchPlan!.warnings) w.code].join(','),
      key: const Key('p31-hum-warnings'),
    ),
  if (c.mainsHumNotchPlan?.errorCode != null)
    Text(c.mainsHumNotchPlan!.errorCode!, key: const Key('p31-hum-error')),
  if (c.mainsHumNotchNote != null)
    Text(c.mainsHumNotchNote!, key: const Key('p31-hum-note')),
];

List<Widget> phase32InverseTelecineWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 32 · 逆电编', key: Key('p32-ivtc-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p32-ivtc-preset-ivtc_23_tff'),
        label: '2:3 TFF',
        selected: c.inverseTelecinePresetId == motion.ivtc23TffId,
        onTap: () => c.setInverseTelecinePreset(motion.ivtc23TffId),
      ),
      _p6SelectChip(
        key: const Key('p32-ivtc-preset-ivtc_23_bff'),
        label: '2:3 BFF',
        selected: c.inverseTelecinePresetId == motion.ivtc23BffId,
        onTap: () => c.setInverseTelecinePreset(motion.ivtc23BffId),
      ),
      _p6SelectChip(
        key: const Key('p32-ivtc-preset-report_only'),
        label: '仅报告',
        selected:
            c.inverseTelecinePresetId == motion.inverseTelecineReportOnlyId,
        onTap: () =>
            c.setInverseTelecinePreset(motion.inverseTelecineReportOnlyId),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p32-ivtc-plan'),
        onPressed: c.planInverseTelecine,
        child: const Text('规划逆电编'),
      ),
      TextButton(
        key: const Key('p32-ivtc-plan-empty'),
        onPressed: c.planInverseTelecineEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p32-ivtc-plan-invalid'),
        onPressed: c.planInverseTelecineInvalid,
        child: const Text('规划非法场序'),
      ),
    ],
  ),
  if (c.inverseTelecinePlan != null)
    Text(
      'applied ${c.inverseTelecinePlan!.appliedFilter} · '
      'report ${c.inverseTelecinePlan!.reportOnly} · '
      'unchanged ${c.inverseTelecinePlan!.pixelsUnchanged} · '
      'ok ${c.inverseTelecinePlan!.ok} · '
      'out ${c.inverseTelecinePlan!.outputWidth}x${c.inverseTelecinePlan!.outputHeight} · '
      'fps ${c.inverseTelecinePlan!.outputFrameRate}',
      key: const Key('p32-ivtc-metrics'),
    ),
  if (c.inverseTelecinePlan != null)
    Text(c.inverseTelecinePlan!.coreFilter, key: const Key('p32-ivtc-core')),
  if (c.inverseTelecinePlan?.errorCode != null)
    Text(
      c.inverseTelecinePlan!.errorCode!.name,
      key: const Key('p32-ivtc-error'),
    ),
  if (c.inverseTelecineNote != null)
    Text(c.inverseTelecineNote!, key: const Key('p32-ivtc-note')),
];

List<Widget> phase32DeliveryFillbordersWidgets(
  ProfessionalWorkbenchController c,
) => [
  const SizedBox(height: 8),
  const Text('Phase 32 · 交付边缘填补', key: Key('p32-fillborders-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p32-fillborders-preset-fill_smear'),
        label: '涂抹',
        selected: c.deliveryFillbordersPresetId == 'fill_smear',
        onTap: () => c.setDeliveryFillbordersPreset('fill_smear'),
      ),
      _p6SelectChip(
        key: const Key('p32-fillborders-preset-fill_mirror'),
        label: '镜像',
        selected: c.deliveryFillbordersPresetId == 'fill_mirror',
        onTap: () => c.setDeliveryFillbordersPreset('fill_mirror'),
      ),
      _p6SelectChip(
        key: const Key('p32-fillborders-preset-fill_fixed_black'),
        label: '固定黑边',
        selected: c.deliveryFillbordersPresetId == 'fill_fixed_black',
        onTap: () => c.setDeliveryFillbordersPreset('fill_fixed_black'),
      ),
      _p6SelectChip(
        key: const Key('p32-fillborders-preset-report_only'),
        label: '仅报告',
        selected: c.deliveryFillbordersPresetId == 'report_only',
        onTap: () => c.setDeliveryFillbordersPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p32-fillborders-plan'),
        onPressed: c.planDeliveryFillborders,
        child: const Text('规划边缘填补'),
      ),
      TextButton(
        key: const Key('p32-fillborders-plan-empty'),
        onPressed: c.planDeliveryFillbordersEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p32-fillborders-plan-invalid'),
        onPressed: c.planDeliveryFillbordersInvalid,
        child: const Text('规划越界边宽'),
      ),
    ],
  ),
  if (c.deliveryFillbordersPlan != null)
    Text(
      c.deliveryFillbordersPlan!.filterGraph,
      key: const Key('p32-fillborders-filter'),
    ),
  if (c.deliveryFillbordersMissingCode != null)
    Text(
      c.deliveryFillbordersMissingCode!,
      key: const Key('p32-fillborders-missing'),
    ),
  if (c.deliveryFillbordersNote != null)
    Text(c.deliveryFillbordersNote!, key: const Key('p32-fillborders-note')),
];

List<Widget> phase32ChromanrWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 32 · 色度降噪', key: Key('p32-chromanr-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p32-chromanr-preset-chromanr_mild'),
        label: '轻度',
        selected: c.chromaNrPresetId == 'chromanr_mild',
        onTap: () => c.setChromaNrPreset('chromanr_mild'),
      ),
      _p6SelectChip(
        key: const Key('p32-chromanr-preset-chromanr_medium'),
        label: '中度',
        selected: c.chromaNrPresetId == 'chromanr_medium',
        onTap: () => c.setChromaNrPreset('chromanr_medium'),
      ),
      _p6SelectChip(
        key: const Key('p32-chromanr-preset-chromanr_strong'),
        label: '强度',
        selected: c.chromaNrPresetId == 'chromanr_strong',
        onTap: () => c.setChromaNrPreset('chromanr_strong'),
      ),
      _p6SelectChip(
        key: const Key('p32-chromanr-preset-report_only'),
        label: '仅报告',
        selected: c.chromaNrPresetId == 'report_only',
        onTap: () => c.setChromaNrPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p32-chromanr-plan'),
        onPressed: c.planChromaNr,
        child: const Text('规划色度降噪'),
      ),
      TextButton(
        key: const Key('p32-chromanr-plan-empty'),
        onPressed: c.planChromaNrEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p32-chromanr-plan-invalid'),
        onPressed: c.planChromaNrInvalid,
        child: const Text('规划非法阈值'),
      ),
    ],
  ),
  if (c.chromaNrPlan != null)
    Text(c.chromaNrPlan!.filterGraph, key: const Key('p32-chromanr-filter')),
  if (c.chromaNrMissingCode != null)
    Text(c.chromaNrMissingCode!, key: const Key('p32-chromanr-missing')),
  if (c.chromaNrNote != null)
    Text(c.chromaNrNote!, key: const Key('p32-chromanr-note')),
];

List<Widget> phase32AemphasisWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 32 · 去加重', key: Key('p32-emphasis-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p32-emphasis-preset-deemph_cd'),
        label: 'CD',
        selected: c.aemphasisPresetId == 'deemph_cd',
        onTap: () => c.setAemphasisPreset('deemph_cd'),
      ),
      _p6SelectChip(
        key: const Key('p32-emphasis-preset-deemph_riaa'),
        label: 'RIAA',
        selected: c.aemphasisPresetId == 'deemph_riaa',
        onTap: () => c.setAemphasisPreset('deemph_riaa'),
      ),
      _p6SelectChip(
        key: const Key('p32-emphasis-preset-deemph_75fm'),
        label: '75 µs FM',
        selected: c.aemphasisPresetId == 'deemph_75fm',
        onTap: () => c.setAemphasisPreset('deemph_75fm'),
      ),
      _p6SelectChip(
        key: const Key('p32-emphasis-preset-deemph_50fm'),
        label: '50 µs FM',
        selected: c.aemphasisPresetId == 'deemph_50fm',
        onTap: () => c.setAemphasisPreset('deemph_50fm'),
      ),
      _p6SelectChip(
        key: const Key('p32-emphasis-preset-report_only'),
        label: '仅报告',
        selected: c.aemphasisPresetId == 'report_only',
        onTap: () => c.setAemphasisPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p32-emphasis-plan'),
        onPressed: c.planAemphasis,
        child: const Text('规划去加重'),
      ),
      TextButton(
        key: const Key('p32-emphasis-plan-invalid'),
        onPressed: c.planAemphasisInvalid,
        child: const Text('规划生产模式'),
      ),
    ],
  ),
  if (c.aemphasisPlan != null)
    Text(
      'aemphasis ${c.aemphasisPlan!.appliesAemphasis} · '
      'report ${c.aemphasisPlan!.isReportOnly} · '
      'out ${c.aemphasisPlan!.expectedOutputDurationSec}s',
      key: const Key('p32-emphasis-timing'),
    ),
  if (c.aemphasisPlan != null)
    Text(c.aemphasisPlan!.filterGraph, key: const Key('p32-emphasis-filter')),
  if (c.aemphasisPlan != null)
    Text(
      [for (final w in c.aemphasisPlan!.warnings) w.code].join(','),
      key: const Key('p32-emphasis-warnings'),
    ),
  if (c.aemphasisPlan?.errorCode != null)
    Text(c.aemphasisPlan!.errorCode!, key: const Key('p32-emphasis-error')),
  if (c.aemphasisNote != null)
    Text(c.aemphasisNote!, key: const Key('p32-emphasis-note')),
];

List<Widget> phase33FrameShearWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 33 · 保尺寸错切', key: Key('p33-shear-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p33-shear-preset-shear_horizontal'),
        label: '水平错切',
        selected: c.frameShearPresetId == motion.shearHorizontalId,
        onTap: () => c.setFrameShearPreset(motion.shearHorizontalId),
      ),
      _p6SelectChip(
        key: const Key('p33-shear-preset-shear_vertical'),
        label: '垂直错切',
        selected: c.frameShearPresetId == motion.shearVerticalId,
        onTap: () => c.setFrameShearPreset(motion.shearVerticalId),
      ),
      _p6SelectChip(
        key: const Key('p33-shear-preset-report_only'),
        label: '仅报告',
        selected: c.frameShearPresetId == motion.shearReportOnlyId,
        onTap: () => c.setFrameShearPreset(motion.shearReportOnlyId),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p33-shear-plan'),
        onPressed: c.planFrameShear,
        child: const Text('规划错切'),
      ),
      TextButton(
        key: const Key('p33-shear-plan-empty'),
        onPressed: c.planFrameShearEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p33-shear-plan-invalid'),
        onPressed: c.planFrameShearInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.frameShearPlan != null)
    Text(
      'applied ${c.frameShearPlan!.appliedFilter} · '
      'report ${c.frameShearPlan!.reportOnly} · '
      'unchanged ${c.frameShearPlan!.pixelsUnchanged} · '
      'ok ${c.frameShearPlan!.ok} · '
      'out ${c.frameShearPlan!.outputWidth}x${c.frameShearPlan!.outputHeight}',
      key: const Key('p33-shear-metrics'),
    ),
  if (c.frameShearPlan != null)
    Text(c.frameShearPlan!.coreFilter, key: const Key('p33-shear-core')),
  if (c.frameShearPlan?.errorCode != null)
    Text(c.frameShearPlan!.errorCode!.name, key: const Key('p33-shear-error')),
  if (c.frameShearNote != null)
    Text(c.frameShearNote!, key: const Key('p33-shear-note')),
];

List<Widget> phase33DeliveryScaleWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 33 · 交付缩放', key: Key('p33-scale-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p33-scale-preset-scale_640x360'),
        label: '640×360',
        selected: c.deliveryScalePresetId == 'scale_640x360',
        onTap: () => c.setDeliveryScalePreset('scale_640x360'),
      ),
      _p6SelectChip(
        key: const Key('p33-scale-preset-scale_1920x1080'),
        label: '1920×1080',
        selected: c.deliveryScalePresetId == 'scale_1920x1080',
        onTap: () => c.setDeliveryScalePreset('scale_1920x1080'),
      ),
      _p6SelectChip(
        key: const Key('p33-scale-preset-report_only'),
        label: '仅报告',
        selected: c.deliveryScalePresetId == 'report_only',
        onTap: () => c.setDeliveryScalePreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p33-scale-plan'),
        onPressed: c.planDeliveryScale,
        child: const Text('规划交付缩放'),
      ),
      TextButton(
        key: const Key('p33-scale-plan-empty'),
        onPressed: c.planDeliveryScaleEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p33-scale-plan-invalid'),
        onPressed: c.planDeliveryScaleInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.deliveryScalePlan != null)
    Text(c.deliveryScalePlan!.filterGraph, key: const Key('p33-scale-filter')),
  if (c.deliveryScaleMissingCode != null)
    Text(c.deliveryScaleMissingCode!, key: const Key('p33-scale-missing')),
  if (c.deliveryScaleNote != null)
    Text(c.deliveryScaleNote!, key: const Key('p33-scale-note')),
];

List<Widget> phase33ChromashiftWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 33 · 色度位移', key: Key('p33-chromashift-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p33-chromashift-preset-chroma_shift_mild'),
        label: '轻度位移',
        selected: c.chromaShiftPresetId == 'chroma_shift_mild',
        onTap: () => c.setChromaShiftPreset('chroma_shift_mild'),
      ),
      _p6SelectChip(
        key: const Key('p33-chromashift-preset-chroma_shift_strong'),
        label: '强度位移',
        selected: c.chromaShiftPresetId == 'chroma_shift_strong',
        onTap: () => c.setChromaShiftPreset('chroma_shift_strong'),
      ),
      _p6SelectChip(
        key: const Key('p33-chromashift-preset-report_only'),
        label: '仅报告',
        selected: c.chromaShiftPresetId == 'report_only',
        onTap: () => c.setChromaShiftPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p33-chromashift-plan'),
        onPressed: c.planChromaShift,
        child: const Text('规划色度位移'),
      ),
      TextButton(
        key: const Key('p33-chromashift-plan-empty'),
        onPressed: c.planChromaShiftEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p33-chromashift-plan-invalid'),
        onPressed: c.planChromaShiftInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.chromaShiftPlan != null)
    Text(
      c.chromaShiftPlan!.filterGraph,
      key: const Key('p33-chromashift-filter'),
    ),
  if (c.chromaShiftMissingCode != null)
    Text(c.chromaShiftMissingCode!, key: const Key('p33-chromashift-missing')),
  if (c.chromaShiftNote != null)
    Text(c.chromaShiftNote!, key: const Key('p33-chromashift-note')),
];

List<Widget> phase33ExtrastereoWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 33 · 立体声加宽', key: Key('p33-extrastereo-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p33-extrastereo-preset-stereo_widen_mild'),
        label: '轻度加宽',
        selected: c.extraStereoPresetId == 'stereo_widen_mild',
        onTap: () => c.setExtraStereoPreset('stereo_widen_mild'),
      ),
      _p6SelectChip(
        key: const Key('p33-extrastereo-preset-stereo_widen_strong'),
        label: '强烈加宽',
        selected: c.extraStereoPresetId == 'stereo_widen_strong',
        onTap: () => c.setExtraStereoPreset('stereo_widen_strong'),
      ),
      _p6SelectChip(
        key: const Key('p33-extrastereo-preset-report_only'),
        label: '仅报告',
        selected: c.extraStereoPresetId == 'report_only',
        onTap: () => c.setExtraStereoPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p33-extrastereo-plan'),
        onPressed: c.planExtraStereo,
        child: const Text('规划立体声加宽'),
      ),
      TextButton(
        key: const Key('p33-extrastereo-plan-empty'),
        onPressed: c.planExtraStereoEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p33-extrastereo-plan-invalid'),
        onPressed: c.planExtraStereoInvalid,
        child: const Text('规划单声道'),
      ),
    ],
  ),
  if (c.extraStereoPlan != null)
    Text(
      'extrastereo ${c.extraStereoPlan!.appliesExtrastereo} · '
      'report ${c.extraStereoPlan!.isReportOnly} · '
      'out ${c.extraStereoPlan!.expectedOutputDurationSec}s',
      key: const Key('p33-extrastereo-timing'),
    ),
  if (c.extraStereoPlan != null)
    Text(
      c.extraStereoPlan!.filterGraph,
      key: const Key('p33-extrastereo-filter'),
    ),
  if (c.extraStereoPlan != null)
    Text(
      [for (final w in c.extraStereoPlan!.warnings) w.code].join(','),
      key: const Key('p33-extrastereo-warnings'),
    ),
  if (c.extraStereoPlan?.errorCode != null)
    Text(
      c.extraStereoPlan!.errorCode!,
      key: const Key('p33-extrastereo-error'),
    ),
  if (c.extraStereoNote != null)
    Text(c.extraStereoNote!, key: const Key('p33-extrastereo-note')),
];

List<Widget> phase34DirectionalBlurWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 34 · 方向模糊', key: Key('p34-dblur-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p34-dblur-preset-dblur_horizontal'),
        label: '水平模糊',
        selected: c.directionalBlurPresetId == motion.dblurHorizontalId,
        onTap: () => c.setDirectionalBlurPreset(motion.dblurHorizontalId),
      ),
      _p6SelectChip(
        key: const Key('p34-dblur-preset-dblur_vertical'),
        label: '垂直模糊',
        selected: c.directionalBlurPresetId == motion.dblurVerticalId,
        onTap: () => c.setDirectionalBlurPreset(motion.dblurVerticalId),
      ),
      _p6SelectChip(
        key: const Key('p34-dblur-preset-report_only'),
        label: '仅报告',
        selected: c.directionalBlurPresetId == motion.dblurReportOnlyId,
        onTap: () => c.setDirectionalBlurPreset(motion.dblurReportOnlyId),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p34-dblur-plan'),
        onPressed: c.planDirectionalBlur,
        child: const Text('规划方向模糊'),
      ),
      TextButton(
        key: const Key('p34-dblur-plan-empty'),
        onPressed: c.planDirectionalBlurEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p34-dblur-plan-invalid'),
        onPressed: c.planDirectionalBlurInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.directionalBlurPlan != null)
    Text(
      'applied ${c.directionalBlurPlan!.appliedFilter} · '
      'report ${c.directionalBlurPlan!.reportOnly} · '
      'unchanged ${c.directionalBlurPlan!.pixelsUnchanged} · '
      'ok ${c.directionalBlurPlan!.ok} · '
      'out ${c.directionalBlurPlan!.outputWidth}x${c.directionalBlurPlan!.outputHeight}',
      key: const Key('p34-dblur-metrics'),
    ),
  if (c.directionalBlurPlan != null)
    Text(c.directionalBlurPlan!.coreFilter, key: const Key('p34-dblur-core')),
  if (c.directionalBlurPlan?.errorCode != null)
    Text(
      c.directionalBlurPlan!.errorCode!.name,
      key: const Key('p34-dblur-error'),
    ),
  if (c.directionalBlurNote != null)
    Text(c.directionalBlurNote!, key: const Key('p34-dblur-note')),
];

List<Widget> phase34DeliveryCropWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 34 · 交付裁切', key: Key('p34-crop-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p34-crop-preset-crop_160x90'),
        label: '160×90',
        selected: c.deliveryCropPresetId == 'crop_160x90',
        onTap: () => c.setDeliveryCropPreset('crop_160x90'),
      ),
      _p6SelectChip(
        key: const Key('p34-crop-preset-crop_160x90_topleft'),
        label: '160×90 左上',
        selected: c.deliveryCropPresetId == 'crop_160x90_topleft',
        onTap: () => c.setDeliveryCropPreset('crop_160x90_topleft'),
      ),
      _p6SelectChip(
        key: const Key('p34-crop-preset-report_only'),
        label: '仅报告',
        selected: c.deliveryCropPresetId == 'report_only',
        onTap: () => c.setDeliveryCropPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p34-crop-plan'),
        onPressed: c.planDeliveryCrop,
        child: const Text('规划交付裁切'),
      ),
      TextButton(
        key: const Key('p34-crop-plan-empty'),
        onPressed: c.planDeliveryCropEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p34-crop-plan-invalid'),
        onPressed: c.planDeliveryCropInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.deliveryCropPlan != null)
    Text(c.deliveryCropPlan!.filterGraph, key: const Key('p34-crop-filter')),
  if (c.deliveryCropMissingCode != null)
    Text(c.deliveryCropMissingCode!, key: const Key('p34-crop-missing')),
  if (c.deliveryCropNote != null)
    Text(c.deliveryCropNote!, key: const Key('p34-crop-note')),
];

List<Widget> phase34ExposureCompWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 34 · 曝光补偿', key: Key('p34-exposure-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p34-exposure-preset-exposure_plus_half'),
        label: '半挡过曝',
        selected: c.exposureCompPresetId == 'exposure_plus_half',
        onTap: () => c.setExposureCompPreset('exposure_plus_half'),
      ),
      _p6SelectChip(
        key: const Key('p34-exposure-preset-exposure_plus_1'),
        label: '一挡过曝',
        selected: c.exposureCompPresetId == 'exposure_plus_1',
        onTap: () => c.setExposureCompPreset('exposure_plus_1'),
      ),
      _p6SelectChip(
        key: const Key('p34-exposure-preset-report_only'),
        label: '仅报告',
        selected: c.exposureCompPresetId == 'report_only',
        onTap: () => c.setExposureCompPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p34-exposure-plan'),
        onPressed: c.planExposureComp,
        child: const Text('规划曝光补偿'),
      ),
      TextButton(
        key: const Key('p34-exposure-plan-empty'),
        onPressed: c.planExposureCompEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p34-exposure-plan-invalid'),
        onPressed: c.planExposureCompInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.exposureCompPlan != null)
    Text(
      c.exposureCompPlan!.filterGraph,
      key: const Key('p34-exposure-filter'),
    ),
  if (c.exposureCompMissingCode != null)
    Text(c.exposureCompMissingCode!, key: const Key('p34-exposure-missing')),
  if (c.exposureCompNote != null)
    Text(c.exposureCompNote!, key: const Key('p34-exposure-note')),
];

List<Widget> phase34DynaudNormWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 34 · 动态响度归一', key: Key('p34-dynaudnorm-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p34-dynaudnorm-preset-dynaudnorm_mild'),
        label: '轻度归一',
        selected: c.dynaudNormPresetId == 'dynaudnorm_mild',
        onTap: () => c.setDynaudNormPreset('dynaudnorm_mild'),
      ),
      _p6SelectChip(
        key: const Key('p34-dynaudnorm-preset-dynaudnorm_strong'),
        label: '强烈归一',
        selected: c.dynaudNormPresetId == 'dynaudnorm_strong',
        onTap: () => c.setDynaudNormPreset('dynaudnorm_strong'),
      ),
      _p6SelectChip(
        key: const Key('p34-dynaudnorm-preset-report_only'),
        label: '仅报告',
        selected: c.dynaudNormPresetId == 'report_only',
        onTap: () => c.setDynaudNormPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p34-dynaudnorm-plan'),
        onPressed: c.planDynaudNorm,
        child: const Text('规划动态响度归一'),
      ),
      TextButton(
        key: const Key('p34-dynaudnorm-plan-empty'),
        onPressed: c.planDynaudNormEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p34-dynaudnorm-plan-invalid'),
        onPressed: c.planDynaudNormInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.dynaudNormPlan != null)
    Text(
      'dynaudnorm ${c.dynaudNormPlan!.appliesDynaudnorm} · '
      'report ${c.dynaudNormPlan!.isReportOnly} · '
      'out ${c.dynaudNormPlan!.expectedOutputDurationSec}s',
      key: const Key('p34-dynaudnorm-timing'),
    ),
  if (c.dynaudNormPlan != null)
    Text(
      c.dynaudNormPlan!.filterGraph,
      key: const Key('p34-dynaudnorm-filter'),
    ),
  if (c.dynaudNormPlan != null)
    Text(
      [for (final w in c.dynaudNormPlan!.warnings) w.code].join(','),
      key: const Key('p34-dynaudnorm-warnings'),
    ),
  if (c.dynaudNormPlan?.errorCode != null)
    Text(
      c.dynaudNormPlan!.errorCode!,
      key: const Key('p34-dynaudnorm-error'),
    ),
  if (c.dynaudNormNote != null)
    Text(c.dynaudNormNote!, key: const Key('p34-dynaudnorm-note')),
];

List<Widget> phase35SmartBlurWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 35 · 保边柔化', key: Key('p35-smartblur-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p35-smartblur-preset-smartblur_mild'),
        label: '轻度柔化',
        selected: c.smartBlurPresetId == motion.smartblurMildId,
        onTap: () => c.setSmartBlurPreset(motion.smartblurMildId),
      ),
      _p6SelectChip(
        key: const Key('p35-smartblur-preset-smartblur_strong'),
        label: '强烈柔化',
        selected: c.smartBlurPresetId == motion.smartblurStrongId,
        onTap: () => c.setSmartBlurPreset(motion.smartblurStrongId),
      ),
      _p6SelectChip(
        key: const Key('p35-smartblur-preset-report_only'),
        label: '仅报告',
        selected: c.smartBlurPresetId == motion.smartblurReportOnlyId,
        onTap: () => c.setSmartBlurPreset(motion.smartblurReportOnlyId),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p35-smartblur-plan'),
        onPressed: c.planSmartBlur,
        child: const Text('规划保边柔化'),
      ),
      TextButton(
        key: const Key('p35-smartblur-plan-empty'),
        onPressed: c.planSmartBlurEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p35-smartblur-plan-invalid'),
        onPressed: c.planSmartBlurInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.smartBlurPlan != null)
    Text(
      'applied ${c.smartBlurPlan!.appliedFilter} · '
      'report ${c.smartBlurPlan!.reportOnly} · '
      'unchanged ${c.smartBlurPlan!.pixelsUnchanged} · '
      'ok ${c.smartBlurPlan!.ok} · '
      'out ${c.smartBlurPlan!.outputWidth}x${c.smartBlurPlan!.outputHeight}',
      key: const Key('p35-smartblur-metrics'),
    ),
  if (c.smartBlurPlan != null)
    Text(c.smartBlurPlan!.coreFilter, key: const Key('p35-smartblur-core')),
  if (c.smartBlurPlan?.errorCode != null)
    Text(
      c.smartBlurPlan!.errorCode!.name,
      key: const Key('p35-smartblur-error'),
    ),
  if (c.smartBlurNote != null)
    Text(c.smartBlurNote!, key: const Key('p35-smartblur-note')),
];

List<Widget> phase35DeliveryBlackPadWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 35 · 交付黑帧垫长', key: Key('p35-tpad-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p35-tpad-preset-pad_black_1s'),
        label: '黑帧 1 秒',
        selected: c.deliveryBlackPadPresetId == 'pad_black_1s',
        onTap: () => c.setDeliveryBlackPadPreset('pad_black_1s'),
      ),
      _p6SelectChip(
        key: const Key('p35-tpad-preset-pad_black_2s'),
        label: '黑帧 2 秒',
        selected: c.deliveryBlackPadPresetId == 'pad_black_2s',
        onTap: () => c.setDeliveryBlackPadPreset('pad_black_2s'),
      ),
      _p6SelectChip(
        key: const Key('p35-tpad-preset-report_only'),
        label: '仅报告',
        selected: c.deliveryBlackPadPresetId == 'report_only',
        onTap: () => c.setDeliveryBlackPadPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p35-tpad-plan'),
        onPressed: c.planDeliveryBlackPad,
        child: const Text('规划交付黑帧垫长'),
      ),
      TextButton(
        key: const Key('p35-tpad-plan-empty'),
        onPressed: c.planDeliveryBlackPadEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p35-tpad-plan-invalid'),
        onPressed: c.planDeliveryBlackPadInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.deliveryBlackPadPlan != null)
    Text(
      c.deliveryBlackPadPlan!.filterGraph,
      key: const Key('p35-tpad-filter'),
    ),
  if (c.deliveryBlackPadMissingCode != null)
    Text(
      c.deliveryBlackPadMissingCode!,
      key: const Key('p35-tpad-missing'),
    ),
  if (c.deliveryBlackPadNote != null)
    Text(c.deliveryBlackPadNote!, key: const Key('p35-tpad-note')),
];

List<Widget> phase35ColorHoldWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 35 · 选色保留', key: Key('p35-colorhold-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p35-colorhold-preset-colorhold_red'),
        label: '红色选色',
        selected: c.colorHoldPresetId == 'colorhold_red',
        onTap: () => c.setColorHoldPreset('colorhold_red'),
      ),
      _p6SelectChip(
        key: const Key('p35-colorhold-preset-colorhold_blue'),
        label: '蓝色选色',
        selected: c.colorHoldPresetId == 'colorhold_blue',
        onTap: () => c.setColorHoldPreset('colorhold_blue'),
      ),
      _p6SelectChip(
        key: const Key('p35-colorhold-preset-report_only'),
        label: '仅报告',
        selected: c.colorHoldPresetId == 'report_only',
        onTap: () => c.setColorHoldPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p35-colorhold-plan'),
        onPressed: c.planColorHold,
        child: const Text('规划选色保留'),
      ),
      TextButton(
        key: const Key('p35-colorhold-plan-empty'),
        onPressed: c.planColorHoldEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p35-colorhold-plan-invalid'),
        onPressed: c.planColorHoldInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.colorHoldPlan != null)
    Text(
      c.colorHoldPlan!.filterGraph,
      key: const Key('p35-colorhold-filter'),
    ),
  if (c.colorHoldMissingCode != null)
    Text(c.colorHoldMissingCode!, key: const Key('p35-colorhold-missing')),
  if (c.colorHoldNote != null)
    Text(c.colorHoldNote!, key: const Key('p35-colorhold-note')),
];

List<Widget> phase35AudioPadWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 35 · 节目静音垫长', key: Key('p35-apad-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p35-apad-preset-apad_1s'),
        label: '静音 1 秒',
        selected: c.audioPadPresetId == 'apad_1s',
        onTap: () => c.setAudioPadPreset('apad_1s'),
      ),
      _p6SelectChip(
        key: const Key('p35-apad-preset-apad_whole_4s'),
        label: '垫到 4 秒',
        selected: c.audioPadPresetId == 'apad_whole_4s',
        onTap: () => c.setAudioPadPreset('apad_whole_4s'),
      ),
      _p6SelectChip(
        key: const Key('p35-apad-preset-report_only'),
        label: '仅报告',
        selected: c.audioPadPresetId == 'report_only',
        onTap: () => c.setAudioPadPreset('report_only'),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p35-apad-plan'),
        onPressed: c.planAudioPad,
        child: const Text('规划节目静音垫长'),
      ),
      TextButton(
        key: const Key('p35-apad-plan-empty'),
        onPressed: c.planAudioPadEmpty,
        child: const Text('规划空规格'),
      ),
      TextButton(
        key: const Key('p35-apad-plan-invalid'),
        onPressed: c.planAudioPadInvalid,
        child: const Text('规划非法规格'),
      ),
    ],
  ),
  if (c.audioPadPlan != null)
    Text(
      'apad ${c.audioPadPlan!.appliesApad} · '
      'report ${c.audioPadPlan!.isReportOnly} · '
      'out ${c.audioPadPlan!.expectedOutputDurationSec}s',
      key: const Key('p35-apad-timing'),
    ),
  if (c.audioPadPlan != null)
    Text(
      c.audioPadPlan!.filterGraph,
      key: const Key('p35-apad-filter'),
    ),
  if (c.audioPadPlan != null)
    Text(
      [for (final w in c.audioPadPlan!.warnings) w.code].join(','),
      key: const Key('p35-apad-warnings'),
    ),
  if (c.audioPadPlan?.errorCode != null)
    Text(
      c.audioPadPlan!.errorCode!,
      key: const Key('p35-apad-error'),
    ),
  if (c.audioPadNote != null)
    Text(c.audioPadNote!, key: const Key('p35-apad-note')),
];

List<Widget> phase36FinisherBakeWidgets(ProfessionalWorkbenchController c) => [
  const SizedBox(height: 8),
  const Text('Phase 36 · 成片精修烘焙', key: Key('p36-bake-title')),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p36-bake-motion-on'),
        label: c.finisherBakeMotionEnabled ? '动效 mild · 开' : '动效 mild · 关',
        selected: c.finisherBakeMotionEnabled,
        onTap: () =>
            c.setFinisherBakeMotionEnabled(!c.finisherBakeMotionEnabled),
      ),
      _p6SelectChip(
        key: const Key('p36-bake-color-on'),
        label: c.finisherBakeColorEnabled
            ? '调色 colorhold_red · 开'
            : '调色 colorhold_red · 关',
        selected: c.finisherBakeColorEnabled,
        onTap: () =>
            c.setFinisherBakeColorEnabled(!c.finisherBakeColorEnabled),
      ),
      _p6SelectChip(
        key: const Key('p36-bake-delivery-on'),
        label: c.finisherBakeDeliveryEnabled ? '交付烘焙 · 开' : '交付烘焙 · 关',
        selected: c.finisherBakeDeliveryEnabled,
        onTap: () =>
            c.setFinisherBakeDeliveryEnabled(!c.finisherBakeDeliveryEnabled),
      ),
      _p6SelectChip(
        key: const Key('p36-bake-delivery-crop-on'),
        label: c.finisherBakeDeliveryCropEnabled ? '含裁切 · 开' : '含裁切 · 关',
        selected: c.finisherBakeDeliveryCropEnabled,
        onTap: () => c.setFinisherBakeDeliveryCropEnabled(
          !c.finisherBakeDeliveryCropEnabled,
        ),
      ),
      _p6SelectChip(
        key: const Key('p36-bake-audio-on'),
        label: c.finisherBakeAudioEnabled ? '混音 mild+apad · 开' : '混音 mild+apad · 关',
        selected: c.finisherBakeAudioEnabled,
        onTap: () =>
            c.setFinisherBakeAudioEnabled(!c.finisherBakeAudioEnabled),
      ),
    ],
  ),
  Wrap(
    children: [
      _p6SelectChip(
        key: const Key('p36-bake-motion-preset-mild'),
        label: 'motion mild',
        selected:
            c.finisherBakeMotionPresetId == motion.motionBakeSmartblurMildId,
        onTap: () =>
            c.setFinisherBakeMotionPreset(motion.motionBakeSmartblurMildId),
      ),
      _p6SelectChip(
        key: const Key('p36-bake-color-preset-red'),
        label: 'colorhold_red',
        selected: c.finisherBakeColorPresetId == 'color_bake_colorhold_red',
        onTap: () =>
            c.setFinisherBakeColorPreset('color_bake_colorhold_red'),
      ),
      _p6SelectChip(
        key: const Key('p36-bake-delivery-preset-crop-black-1s'),
        label: 'crop→black 1s',
        selected: c.finisherBakeDeliveryPresetId ==
            'delivery_bake_crop_then_black_1s',
        onTap: () => c.setFinisherBakeDeliveryPreset(
          'delivery_bake_crop_then_black_1s',
        ),
      ),
      _p6SelectChip(
        key: const Key('p36-bake-audio-preset-mild-apad-1s'),
        label: 'dynaudnorm→apad 1s',
        selected: c.finisherBakeAudioPresetId ==
            audio.AudioFinisherBakePresetId.audioBakeDynaudnormMildThenApad1s
                .id,
        onTap: () => c.setFinisherBakeAudioPreset(
          audio.AudioFinisherBakePresetId.audioBakeDynaudnormMildThenApad1s
              .id,
        ),
      ),
    ],
  ),
  Wrap(
    children: [
      TextButton(
        key: const Key('p36-bake-plan'),
        onPressed: c.planFinisherBake,
        child: const Text('规划成片精修烘焙'),
      ),
    ],
  ),
  if (c.finisherBakeVideoFilterGraph.isNotEmpty)
    Text(
      c.finisherBakeVideoFilterGraph,
      key: const Key('p36-bake-video-filter'),
    ),
  if (c.finisherBakeAudioFilterGraph.isNotEmpty)
    Text(
      c.finisherBakeAudioFilterGraph,
      key: const Key('p36-bake-audio-filter'),
    ),
  if (c.finisherBakeNote != null)
    Text(c.finisherBakeNote!, key: const Key('p36-bake-note')),
];

