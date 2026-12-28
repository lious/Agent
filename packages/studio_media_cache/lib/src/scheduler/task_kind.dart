/// Background task kinds, priority weights, cost tiers, and default resources.
/// Web-safe: this library does not import the dart IO library.
library;

import 'media_job_priority.dart';
import 'resource_pool.dart';
import 'scheduler_exceptions.dart';

/// Cost tier governing invalidation and rerun behavior.
enum BackgroundTaskCostTier {
  /// Lightweight / fast-rebuild caches (filmstrip, waveform, near-playhead prerender).
  lightweight,

  /// Medium local compute (high-res proxy, local ASR, local AI inference).
  /// Defaults to marking stale + one-click rerun per 4/4 consensus.
  medium,

  /// High-cost export render: never silently auto-rerun.
  highCostExport;

  String get wireName => name;
}

/// Concrete background task kinds mapped onto the existing 4 [MediaJobPriority]
/// tiers via deterministic priority weights.
enum BackgroundTaskKind {
  sourceProbe(
    displayNameZh: '源媒体探测',
    defaultPriority: MediaJobPriority.playheadDirtyPrerender,
    priorityWeight: 100,
    costTier: BackgroundTaskCostTier.lightweight,
    defaultResources: {TaskResourceSlot.diskIo},
  ),
  smartPreRender(
    displayNameZh: '智能预渲染',
    defaultPriority: MediaJobPriority.playheadDirtyPrerender,
    priorityWeight: 90,
    costTier: BackgroundTaskCostTier.lightweight,
    defaultResources: {
      TaskResourceSlot.cpuDecodeEncode,
      TaskResourceSlot.diskIo,
    },
  ),
  filmstrip(
    displayNameZh: '缩略图条',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 80,
    costTier: BackgroundTaskCostTier.lightweight,
    defaultResources: {TaskResourceSlot.cpuDecodeEncode},
  ),
  waveform(
    displayNameZh: '音频波形',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 80,
    costTier: BackgroundTaskCostTier.lightweight,
    defaultResources: {TaskResourceSlot.cpuDecodeEncode},
  ),
  highResProxy(
    displayNameZh: '高分代理转码',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 70,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {
      TaskResourceSlot.cpuDecodeEncode,
      TaskResourceSlot.diskIo,
    },
  ),
  localAsr(
    displayNameZh: '本地字幕识别',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 60,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.gpuOrNeural},
  ),
  aiStemSplit(
    displayNameZh: 'AI 人声分轨',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 55,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.gpuOrNeural},
  ),
  aiCutout(
    displayNameZh: 'AI 智能抠像',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 50,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.gpuOrNeural},
  ),
  aiInpaint(
    displayNameZh: 'AI 智能擦除',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 50,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.gpuOrNeural},
  ),
  aiSuperResolution(
    displayNameZh: 'AI 超分辨率',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 50,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.gpuOrNeural},
  ),
  aiDenoise(
    displayNameZh: 'AI 降噪',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 50,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.gpuOrNeural},
  ),
  aiMaskTracking(
    displayNameZh: 'AI 遮罩跟踪',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 50,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.gpuOrNeural},
  ),
  aiTts(
    displayNameZh: 'AI 语音合成',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 50,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.gpuOrNeural},
  ),
  localMusicGeneration(
    displayNameZh: '本地音乐生成',
    defaultPriority: MediaJobPriority.projectBackgroundProxy,
    priorityWeight: 48,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.gpuOrNeural},
  ),
  captionDelivery(
    displayNameZh: '字幕交付导出',
    defaultPriority: MediaJobPriority.selectedHighResProxy,
    priorityWeight: 45,
    costTier: BackgroundTaskCostTier.lightweight,
    defaultResources: {TaskResourceSlot.diskIo},
  ),
  exportRender(
    displayNameZh: '导出渲染',
    defaultPriority: MediaJobPriority.playheadDirtyPrerender,
    priorityWeight: 40,
    costTier: BackgroundTaskCostTier.highCostExport,
    defaultResources: {
      TaskResourceSlot.exportExclusive,
      TaskResourceSlot.cpuDecodeEncode,
      TaskResourceSlot.diskIo,
    },
  ),
  projectArchive(
    displayNameZh: '工程归档',
    defaultPriority: MediaJobPriority.projectBackgroundProxy,
    priorityWeight: 42,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {TaskResourceSlot.diskIo},
  ),
  remotePrerender(
    displayNameZh: '远端预渲染',
    defaultPriority: MediaJobPriority.remotePrerender,
    priorityWeight: 10,
    costTier: BackgroundTaskCostTier.medium,
    defaultResources: {},
  );

  const BackgroundTaskKind({
    required this.displayNameZh,
    required this.defaultPriority,
    required this.priorityWeight,
    required this.costTier,
    required this.defaultResources,
  });

  final String displayNameZh;
  final MediaJobPriority defaultPriority;

  /// Higher weight sorts earlier within the same [MediaJobPriority] tier.
  final int priorityWeight;
  final BackgroundTaskCostTier costTier;

  /// Default resource slots acquired while running locally.
  /// [remotePrerender] intentionally uses an empty set (no local slot).
  final Set<TaskResourceSlot> defaultResources;

  String get wireName => name;

  /// Priority tier when this task is explicitly initiated by the user.
  MediaJobPriority get userInitiatedPriority => switch (this) {
    BackgroundTaskKind.exportRender => MediaJobPriority.playheadDirtyPrerender,
    BackgroundTaskKind.projectArchive => MediaJobPriority.playheadDirtyPrerender,
    _ => defaultPriority,
  };

  /// Effective priority weight when explicitly initiated by the user.
  /// - exportRender: 110 (display mirror & priority above archive/derived tasks)
  /// - projectArchive: 105 (above sourceProbe 100, below user export 110)
  int get userInitiatedPriorityWeight => switch (this) {
    BackgroundTaskKind.exportRender => 110,
    BackgroundTaskKind.projectArchive => 105,
    _ => priorityWeight,
  };

  static BackgroundTaskKind fromWire(String raw) {
    for (final value in BackgroundTaskKind.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw BackgroundSchedulerException(
      BackgroundSchedulerErrorCode.invalidField,
      'Unknown BackgroundTaskKind: $raw',
    );
  }
}
