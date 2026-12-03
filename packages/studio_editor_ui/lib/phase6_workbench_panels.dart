/// Phase 6 creator-workflow panels. Web-safe: no dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_prefab_assets/studio_prefab_assets.dart' as prefab;

import 'professional_workbench_controller.dart';

Widget _p6SelectChip({
  required Key key,
  required String label,
  required bool selected,
  required VoidCallback onTap,
}) {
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
            color: selected ? const Color(0xFF3A4A6A) : const Color(0xFF1E2433),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? const Color(0xFF7EA2FF)
                  : const Color(0xFF3A4155),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(label),
          ),
        ),
      ),
    ),
  );
}

List<Widget> phase6SilenceAndTextWidgets(ProfessionalWorkbenchController c) => [
  const Divider(),
  const Text('Phase 6 · 智能粗剪 / 字级文本剪辑', key: Key('p6-roughcut-title')),
  const Text('气口/静音检测基于音频能量 RMS/dBFS，明确非 ASR。'),
  Wrap(
    children: [
      OutlinedButton(
        key: const Key('p6-silence-detect'),
        onPressed: c.detectSilenceCandidates,
        child: const Text('检测气口/静音候选'),
      ),
      OutlinedButton(
        key: const Key('p6-silence-apply'),
        onPressed: c.applySilenceRipple,
        child: const Text('一键可撤销波纹删除'),
      ),
      OutlinedButton(
        key: const Key('p6-whisper-asr'),
        onPressed: () {
          c.runLocalWhisperAsr();
        },
        child: const Text('本地 Whisper 识别词级字幕'),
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
      '候选数：${c.silenceResult!.candidates.length}',
      key: const Key('p6-silence-count'),
    ),
  const SizedBox(height: 8),
  const Text('字级删字即删画面；无字级时间戳时诚实降级，绝不伪造 ASR。'),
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
    child: const Text('删词并 ripple'),
  ),
  if (c.textEditNote != null)
    Text(c.textEditNote!, key: const Key('p6-text-edit-note')),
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SingleChildScrollView(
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
        ),
        SizedBox(
          height: 120,
          width: 180,
          child: CustomPaint(
            key: const Key('p6-safezone-painter'),
            painter: _SafeZonePainter(
              safe: c.activeSafeZone,
              crop: c.reframePlan?.keys.isNotEmpty == true
                  ? c.reframePlan!.keys.first.rect
                  : null,
            ),
            child: const Center(
              child: Text('预览叠层', key: Key('p6-monitor-overlay-label')),
            ),
          ),
        ),
      ],
    );
  }
}

class _SafeZonePainter extends CustomPainter {
  _SafeZonePainter({required this.safe, required this.crop});
  final motion.PlatformSafeZoneSpec? safe;
  final motion.NormalizedRect? crop;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF88AACC)
      ..strokeWidth = 1;
    canvas.drawRect(Offset.zero & size, frame);
    if (crop != null) {
      final r = Rect.fromLTWH(
        crop!.x * size.width,
        crop!.y * size.height,
        crop!.width * size.width,
        crop!.height * size.height,
      );
      canvas.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFFE8A23A)
          ..strokeWidth = 2,
      );
    }
    if (safe != null) {
      final inset = safe!.insets;
      final r = Rect.fromLTRB(
        inset.left * size.width,
        inset.top * size.height,
        size.width * (1 - inset.right),
        size.height * (1 - inset.bottom),
      );
      canvas.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xFF66CC99)
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SafeZonePainter oldDelegate) =>
      oldDelegate.safe != safe || oldDelegate.crop != crop;
}

Future<void> showPhase6ReviewDialog(
  BuildContext context,
  ProfessionalWorkbenchController c,
) => showDialog<void>(
  context: context,
  builder: (context) => AnimatedBuilder(
    animation: c.session,
    builder: (context, _) => AlertDialog(
      title: const Text('审片与快照'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('p6-review-body'),
                decoration: const InputDecoration(labelText: '批注内容'),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) c.addReviewNote(v.trim());
                },
              ),
              OutlinedButton(
                key: const Key('p6-review-add'),
                onPressed: () => c.addReviewNote('playhead note'),
                child: const Text('在当前时间码添加批注'),
              ),
              for (final note in c.reviewStore.list())
                ListTile(
                  key: Key('p6-review-item-${note.id}'),
                  title: Text('${note.timecode} · ${note.body}'),
                  subtitle: Text(note.status.name),
                  trailing: note.status.name == 'open'
                      ? TextButton(
                          key: Key('p6-review-resolve-${note.id}'),
                          onPressed: () => c.resolveReviewNote(note.id),
                          child: const Text('解决'),
                        )
                      : null,
                ),
              if (c.reviewExportPreview != null)
                Text(
                  c.reviewExportPreview!,
                  key: const Key('p6-review-markdown'),
                ),
              const Divider(),
              OutlinedButton(
                key: const Key('p6-snapshot-save'),
                onPressed: c.saveProjectSnapshot,
                child: const Text('保存工程快照'),
              ),
              OutlinedButton(
                key: const Key('p6-snapshot-diff'),
                onPressed: c.diffCurrentAgainstSnapshot,
                child: const Text('查看结构化 Diff'),
              ),
              OutlinedButton(
                key: const Key('p6-snapshot-rollback'),
                onPressed: c.rollbackSnapshot,
                child: const Text('一键回滚'),
              ),
              if (c.snapshotDiffNote != null)
                Text(
                  c.snapshotDiffNote!,
                  key: const Key('p6-snapshot-diff-note'),
                ),
              if (c.rollbackNote != null)
                Text(c.rollbackNote!, key: const Key('p6-rollback-note')),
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
    ),
  ),
);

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
  const Divider(),
  const Text('Phase 8 · AI 智能断句与双语对齐', key: Key('p8-caption-ai-title')),
  const Text('后处理 Whisper 词级时间戳；不伪造 ASR，手改字幕受保护跳过。'),
  OutlinedButton(
    key: const Key('p8-caption-ai-run'),
    onPressed: c.runCaptionAiPostProcess,
    child: const Text('一键智能断句 / 专词表 / 保护预览'),
  ),
  if (c.captionAiNote != null)
    Text(c.captionAiNote!, key: const Key('p8-caption-ai-note')),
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
      const Divider(),
      const Text(
        'Phase 9 · 本地离线字幕翻译（en→zh）',
        key: Key('p9-caption-translate-title'),
      ),
      const Text('Argos Translate；保护已手改字幕并汇报跳过计数；Web 端诚实不可用。'),
      OutlinedButton(
        key: const Key('p9-caption-translate-run'),
        onPressed: () {
          c.runLocalCaptionTranslate();
        },
        child: const Text('一键本地离线翻译'),
      ),
      Text(
        key: const Key('p9-caption-translate-note'),
        c.captionTranslator.isAvailable
            ? (c.captionTranslateNote ?? c.captionTranslator.capabilityNote)
            : c.captionTranslator.capabilityNote,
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
  const Text(
    'AdaptiveEncoderPlanner：Linux 目录演示探测，可切换偏好硬件 / 软件，查看选中编码器与中英双语回退原因。',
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
  const Divider(),
  const Text('Phase 11 · 字幕行业合规质检与非破坏性自动修复', key: Key('p11-caption-qa-title')),
  const Text(
    'CaptionQaEngine + CaptionAutoFixer：Netflix / YouTube / 短视频竖屏规范，跳过已手改 userEdited 段落。',
  ),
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
        child: const Text('运行字幕质检'),
      ),
      OutlinedButton(
        key: const Key('p11-caption-qa-autofix'),
        onPressed: c.runCaptionAutoFix,
        child: const Text('一键非破坏性修复'),
      ),
    ],
  ),
  if (c.captionQaNote != null)
    Text(c.captionQaNote!, key: const Key('p11-caption-qa-note')),
];
