/// 5-locale strongly typed string catalog for the 4 core cross-device execution
/// diagnostic strips (Slice X49):
/// - CrossDeviceWorkloadPartitionStrip
/// - CrossDeviceChunkAssemblyStrip
/// - CrossDeviceChunkRetryOrchestratorStrip
/// - CrossDeviceWorkloadCheckpointResumeStrip
///
/// Pure Dart / Web-safe, reuses `WorkbenchLocaleScope.maybeOf(context)`,
/// defaults to `StudioUiLocale.zhHans` with 100% legacy Chinese copy compatibility.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

@immutable
final class CrossDeviceExecution4StripsStrings {
  const CrossDeviceExecution4StripsStrings({
    // 1. CrossDeviceWorkloadPartitionStrip
    required this.partitionTitle,
    required this.partitionSubtitle,
    required this.partitionCopySummary,
    required this.partitionCopiedSummary,
    required this.partitionReplanButton,
    required this.partitionBadgeBlocked,
    required this.partitionBadgeFullPeer,
    required this.partitionBadgeHybrid,
    required this.partitionBadgeFullLocal,
    required this.partitionHonestyHeader,
    required this.partitionWorkloadKindLabel,
    required this.partitionLocalRoleLabel,
    required this.partitionFailClosedTitle,
    required this.partitionMetricTimeline,
    required this.partitionMetricTotalChunks,
    required this.partitionMetricPeerOffload,
    required this.partitionMetricLocalFallback,
    required this.partitionChunkCountSuffix,
    required this.partitionDetailHeader,
    required this.partitionFilterAll,
    required this.partitionFilterPeer,
    required this.partitionFilterFallback,
    required this.partitionFilterEmpty,
    // 2. CrossDeviceChunkAssemblyStrip
    required this.assemblyTitle,
    required this.assemblyBadgeBlocked,
    required this.assemblyBadgeReady,
    required this.assemblyBadgeHasFailed,
    required this.assemblyBadgeInProgress,
    required this.assemblyHonestyPrefix,
    required this.assemblyFailClosedTitle,
    required this.assemblySessionLabel,
    required this.assemblyWorkloadLabel,
    required this.assemblyProgressLabel,
    required this.assemblyCompletedLabel,
    required this.assemblyFailedLabel,
    required this.assemblyPendingLabel,
    required this.assemblyTotalChunksPrefix,
    required this.assemblyTotalChunksSuffix,
    required this.assemblyBlockingReasonsPrefix,
    required this.assemblyFilterAll,
    required this.assemblyFilterCompleted,
    required this.assemblyFilterFailed,
    required this.assemblyFilterPending,
    required this.assemblyCollectRetryButton,
    required this.assemblyCopySummary,
    required this.assemblyCopiedSummary,
    required this.assemblyFilterEmpty,
    // 3. CrossDeviceChunkRetryOrchestratorStrip
    required this.retryBadgeBlocked,
    required this.retryBadgePermanentBlock,
    required this.retryBadgeScheduled,
    required this.retryBadgeNone,
    required this.retryTitle,
    required this.retryCopySummary,
    required this.retryCopiedSummary,
    required this.retryHonestyPrefix,
    required this.retryToggleExcludeFailed,
    required this.retryToggleFallbackLocal,
    required this.retrySwitchOn,
    required this.retrySwitchOff,
    required this.retryMaxAttemptsPrefix,
    required this.retryFailClosedTitle,
    required this.retrySessionLabel,
    required this.retryWorkloadLabel,
    required this.retrySkippedCompletedPrefix,
    required this.retrySkippedPendingPrefix,
    required this.retryReassignedPrefix,
    required this.retryLocalFallbackPrefix,
    required this.retryPermanentBlockedPrefix,
    required this.retryFilterAll,
    required this.retryFilterReassigned,
    required this.retryFilterLocal,
    required this.retryNoRetryableEmpty,
    required this.retryFilterEmpty,
    required this.retryExcludedLabel,
    // 4. CrossDeviceWorkloadCheckpointResumeStrip
    required this.checkpointStatusBlocked,
    required this.checkpointStatusFallback,
    required this.checkpointStatusRemoteReady,
    required this.checkpointStatusPreservedAll,
    required this.checkpointStatusEmpty,
    required this.checkpointTitle,
    required this.checkpointSessionLabel,
    required this.checkpointWorkloadLabel,
    required this.checkpointKindLabel,
    required this.checkpointCurrentRolePrefix,
    required this.checkpointSubtitleFallbackPrefix,
    required this.checkpointFailClosedPrefix,
    required this.checkpointFailClosedSuffix,
    required this.checkpointPreservedChipPrefix,
    required this.checkpointResumedRemoteChipPrefix,
    required this.checkpointResumedLocalChipPrefix,
    required this.checkpointTriStatePrefix,
    required this.checkpointCompletedWord,
    required this.checkpointPendingWord,
    required this.checkpointFailedWord,
    required this.checkpointFilterAll,
    required this.checkpointFilterPreserved,
    required this.checkpointFilterResumed,
    required this.checkpointCopySummary,
    required this.checkpointCopiedSemantics,
    required this.checkpointCopiedSummary,
    required this.checkpointFilterEmpty,
    required this.checkpointChunkPrefix,
    required this.checkpointPreservedBadge,
    required this.checkpointTimeRangePrefix,
    required this.checkpointPrevStatePrefix,
    required this.checkpointLanePrefix,
    required this.checkpointFallbackReasonPrefix,
    required this.checkpointHonestyDirectRtc,
    required this.checkpointHonestyLinuxOnly,
    required this.checkpointHonestyUnverifiedDevices,
  });

  // 1. Partition
  final String partitionTitle;
  final String partitionSubtitle;
  final String partitionCopySummary;
  final String partitionCopiedSummary;
  final String partitionReplanButton;
  final String partitionBadgeBlocked;
  final String partitionBadgeFullPeer;
  final String partitionBadgeHybrid;
  final String partitionBadgeFullLocal;
  final String partitionHonestyHeader;
  final String partitionWorkloadKindLabel;
  final String partitionLocalRoleLabel;
  final String partitionFailClosedTitle;
  final String partitionMetricTimeline;
  final String partitionMetricTotalChunks;
  final String partitionMetricPeerOffload;
  final String partitionMetricLocalFallback;
  final String partitionChunkCountSuffix;
  final String partitionDetailHeader;
  final String partitionFilterAll;
  final String partitionFilterPeer;
  final String partitionFilterFallback;
  final String partitionFilterEmpty;

  // 2. Assembly
  final String assemblyTitle;
  final String assemblyBadgeBlocked;
  final String assemblyBadgeReady;
  final String assemblyBadgeHasFailed;
  final String assemblyBadgeInProgress;
  final String assemblyHonestyPrefix;
  final String assemblyFailClosedTitle;
  final String assemblySessionLabel;
  final String assemblyWorkloadLabel;
  final String assemblyProgressLabel;
  final String assemblyCompletedLabel;
  final String assemblyFailedLabel;
  final String assemblyPendingLabel;
  final String assemblyTotalChunksPrefix;
  final String assemblyTotalChunksSuffix;
  final String assemblyBlockingReasonsPrefix;
  final String assemblyFilterAll;
  final String assemblyFilterCompleted;
  final String assemblyFilterFailed;
  final String assemblyFilterPending;
  final String assemblyCollectRetryButton;
  final String assemblyCopySummary;
  final String assemblyCopiedSummary;
  final String assemblyFilterEmpty;

  // 3. Retry
  final String retryBadgeBlocked;
  final String retryBadgePermanentBlock;
  final String retryBadgeScheduled;
  final String retryBadgeNone;
  final String retryTitle;
  final String retryCopySummary;
  final String retryCopiedSummary;
  final String retryHonestyPrefix;
  final String retryToggleExcludeFailed;
  final String retryToggleFallbackLocal;
  final String retrySwitchOn;
  final String retrySwitchOff;
  final String retryMaxAttemptsPrefix;
  final String retryFailClosedTitle;
  final String retrySessionLabel;
  final String retryWorkloadLabel;
  final String retrySkippedCompletedPrefix;
  final String retrySkippedPendingPrefix;
  final String retryReassignedPrefix;
  final String retryLocalFallbackPrefix;
  final String retryPermanentBlockedPrefix;
  final String retryFilterAll;
  final String retryFilterReassigned;
  final String retryFilterLocal;
  final String retryNoRetryableEmpty;
  final String retryFilterEmpty;
  final String retryExcludedLabel;

  // 4. Checkpoint
  final String checkpointStatusBlocked;
  final String checkpointStatusFallback;
  final String checkpointStatusRemoteReady;
  final String checkpointStatusPreservedAll;
  final String checkpointStatusEmpty;
  final String checkpointTitle;
  final String checkpointSessionLabel;
  final String checkpointWorkloadLabel;
  final String checkpointKindLabel;
  final String checkpointCurrentRolePrefix;
  final String checkpointSubtitleFallbackPrefix;
  final String checkpointFailClosedPrefix;
  final String checkpointFailClosedSuffix;
  final String checkpointPreservedChipPrefix;
  final String checkpointResumedRemoteChipPrefix;
  final String checkpointResumedLocalChipPrefix;
  final String checkpointTriStatePrefix;
  final String checkpointCompletedWord;
  final String checkpointPendingWord;
  final String checkpointFailedWord;
  final String checkpointFilterAll;
  final String checkpointFilterPreserved;
  final String checkpointFilterResumed;
  final String checkpointCopySummary;
  final String checkpointCopiedSemantics;
  final String checkpointCopiedSummary;
  final String checkpointFilterEmpty;
  final String checkpointChunkPrefix;
  final String checkpointPreservedBadge;
  final String checkpointTimeRangePrefix;
  final String checkpointPrevStatePrefix;
  final String checkpointLanePrefix;
  final String checkpointFallbackReasonPrefix;
  final String checkpointHonestyDirectRtc;
  final String checkpointHonestyLinuxOnly;
  final String checkpointHonestyUnverifiedDevices;

  String formatChunkCount(int count) => '$count$partitionChunkCountSuffix';

  String formatAssemblyProgress({
    required int completedDurationUs,
    required int totalDurationUs,
    required int completedCount,
    required int failedCount,
    required int pendingCount,
    required int totalCount,
  }) {
    return '$assemblyProgressLabel$completedDurationUs / $totalDurationUs us · '
        '$assemblyCompletedLabel $completedCount / '
        '$assemblyFailedLabel $failedCount / '
        '$assemblyPendingLabel $pendingCount'
        '$assemblyTotalChunksPrefix$totalCount$assemblyTotalChunksSuffix';
  }

  String formatCheckpointTriState({
    required int completed,
    required int pending,
    required int failed,
  }) {
    return '$checkpointTriStatePrefix$checkpointCompletedWord $completed / '
        '$checkpointPendingWord $pending / $checkpointFailedWord $failed';
  }

  static CrossDeviceExecution4StripsStrings of(BuildContext context) {
    final locale =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return forLocale(locale);
  }

  static CrossDeviceExecution4StripsStrings forLocale(StudioUiLocale locale) {
    return switch (locale) {
      StudioUiLocale.zhHans => _zhHans,
      StudioUiLocale.en => _en,
      StudioUiLocale.ja => _ja,
      StudioUiLocale.es => _es,
      StudioUiLocale.ar => _ar,
    };
  }

  static const CrossDeviceExecution4StripsStrings _zhHans =
      CrossDeviceExecution4StripsStrings(
        partitionTitle: 'XD10 同会话跨设备算力分片与槽位路由规划',
        partitionSubtitle:
            'studio.computeWorkloadPartition.v1 · 纯 Dart 无间隙微秒分片与 LGPL 安全路由',
        partitionCopySummary: '复制分片摘要',
        partitionCopiedSummary: '已复制分片摘要',
        partitionReplanButton: '重新规划分片',
        partitionBadgeBlocked: '参数阻断',
        partitionBadgeFullPeer: '全量远端卸载',
        partitionBadgeHybrid: '混合回退路由',
        partitionBadgeFullLocal: '全量本地回退',
        partitionHonestyHeader:
            '诚实口径硬锁（不可关闭 · 托管网络策略下直接 RTC 不可用，绝不提供重试或绕过开关）',
        partitionWorkloadKindLabel: '工作负载类型（ComputeWorkloadKind）',
        partitionLocalRoleLabel: '本地会话角色（ComputeSessionRole）',
        partitionFailClosedTitle: 'Fail-Closed 拦截：XD10 分片规划参数非法',
        partitionMetricTimeline: '时间轴覆盖',
        partitionMetricTotalChunks: '总分片数',
        partitionMetricPeerOffload: '远端卸载（peerOffload）',
        partitionMetricLocalFallback: '本地回退（localFallback）',
        partitionChunkCountSuffix: ' 片',
        partitionDetailHeader: '有序微秒分片与槽位路由明细',
        partitionFilterAll: '全部',
        partitionFilterPeer: '远端卸载',
        partitionFilterFallback: '本地回退',
        partitionFilterEmpty: '当前筛选条件下暂无匹配分片，可切换回「全部」查看完整槽位路由明细。',
        assemblyTitle: 'XD10 跨设备分片产物汇合与待重试收集条',
        assemblyBadgeBlocked: '校验阻断',
        assemblyBadgeReady: '可汇合就绪',
        assemblyBadgeHasFailed: '存在失败分片',
        assemblyBadgeInProgress: '汇合进行中',
        assemblyHonestyPrefix: '不可关闭诚实口径（禁止重试或绕过直接 RTC；仅云端 Linux 验证）：',
        assemblyFailClosedTitle: 'Fail-Closed 拦截：分片汇合状态不一致或存在冲突回放',
        assemblySessionLabel: '会话',
        assemblyWorkloadLabel: '作业',
        assemblyProgressLabel: '进度：',
        assemblyCompletedLabel: '完成',
        assemblyFailedLabel: '失败',
        assemblyPendingLabel: '待执行',
        assemblyTotalChunksPrefix: '（共 ',
        assemblyTotalChunksSuffix: ' 片）',
        assemblyBlockingReasonsPrefix: '阻断原因：',
        assemblyFilterAll: '全部',
        assemblyFilterCompleted: '已完成',
        assemblyFilterFailed: '失败',
        assemblyFilterPending: '待执行',
        assemblyCollectRetryButton: '收集待重试分片',
        assemblyCopySummary: '复制汇合摘要',
        assemblyCopiedSummary: '已复制汇合摘要',
        assemblyFilterEmpty: '当前筛选条件下无分片记录。',
        retryBadgeBlocked: '校验阻断',
        retryBadgePermanentBlock: '存在永久阻断',
        retryBadgeScheduled: '已排期重试',
        retryBadgeNone: '无待重试分片',
        retryTitle: 'XD10 失败分片重试与故障节点避让编排条',
        retryCopySummary: '复制重试编排摘要',
        retryCopiedSummary: '已复制重试编排摘要',
        retryHonestyPrefix: '不可关闭诚实口径（禁止重试或绕过直接 RTC；仅云端 Linux 验证）：',
        retryToggleExcludeFailed: '避让故障节点: ',
        retryToggleFallbackLocal: '耗尽后本地兜底: ',
        retrySwitchOn: '开',
        retrySwitchOff: '关',
        retryMaxAttemptsPrefix: '最大尝试次数: ',
        retryFailClosedTitle: 'Fail-Closed 拦截：重试编排输入校验失败',
        retrySessionLabel: '会话',
        retryWorkloadLabel: '作业',
        retrySkippedCompletedPrefix: '跳过已完成 ',
        retrySkippedPendingPrefix: '跳过待执行 ',
        retryReassignedPrefix: '改派节点 ',
        retryLocalFallbackPrefix: '本地兜底重排 ',
        retryPermanentBlockedPrefix: '永久阻断分片（达到最大尝试次数）：',
        retryFilterAll: '全部重排',
        retryFilterReassigned: '远端改派',
        retryFilterLocal: '本地兜底',
        retryNoRetryableEmpty: '当前无可重排的失败分片。',
        retryFilterEmpty: '当前筛选条件下无匹配的重排分片，可切换回「全部重排」查看完整编排。',
        retryExcludedLabel: '避让=',
        checkpointStatusBlocked: '状态：校验阻断',
        checkpointStatusFallback: '状态：存在本地回落',
        checkpointStatusRemoteReady: '状态：远端续跑就绪',
        checkpointStatusPreservedAll: '状态：全量保留完成',
        checkpointStatusEmpty: '状态：无待恢复分片',
        checkpointTitle: 'XD10 工作负载检查点与断点恢复条',
        checkpointSessionLabel: '会话',
        checkpointWorkloadLabel: '工作负载',
        checkpointKindLabel: '类型',
        checkpointCurrentRolePrefix: '当前角色：',
        checkpointSubtitleFallbackPrefix: '同会话工作负载检查点与断点恢复规划 · 当前角色：',
        checkpointFailClosedPrefix: '检查点 / 恢复规划已 Fail-Closed 拦截（',
        checkpointFailClosedSuffix: '）',
        checkpointPreservedChipPrefix: '保留已完成 ',
        checkpointResumedRemoteChipPrefix: '远端重派 ',
        checkpointResumedLocalChipPrefix: '本地回退重派 ',
        checkpointTriStatePrefix: '检查点三态：',
        checkpointCompletedWord: '完成',
        checkpointPendingWord: '待完成',
        checkpointFailedWord: '失败',
        checkpointFilterAll: '全部',
        checkpointFilterPreserved: '保留已完成',
        checkpointFilterResumed: '重派未完成',
        checkpointCopySummary: '复制检查点摘要',
        checkpointCopiedSemantics: '已复制确定性检查点摘要',
        checkpointCopiedSummary: '已复制检查点摘要',
        checkpointFilterEmpty: '当前筛选条件下无可展示分片。',
        checkpointChunkPrefix: '分片 #',
        checkpointPreservedBadge: '已保留（零重复计算）',
        checkpointTimeRangePrefix: '时间范围 ',
        checkpointPrevStatePrefix: '原态 ',
        checkpointLanePrefix: '通道：',
        checkpointFallbackReasonPrefix: '回退原因：',
        checkpointHonestyDirectRtc: '直接 RTC 候选不可用（托管网络策略）',
        checkpointHonestyLinuxOnly: '仅云端 Linux 验证',
        checkpointHonestyUnverifiedDevices: '六端真机未验收',
      );

  static const CrossDeviceExecution4StripsStrings _en =
      CrossDeviceExecution4StripsStrings(
        partitionTitle:
            'XD10 Same-Session Cross-Device Partition & Slot Routing',
        partitionSubtitle:
            'studio.computeWorkloadPartition.v1 · Pure-Dart gapless microsecond partitioning & LGPL-safe routing',
        partitionCopySummary: 'Copy Partition Summary',
        partitionCopiedSummary: 'Partition summary copied',
        partitionReplanButton: 'Replan Partitions',
        partitionBadgeBlocked: 'Param Blocked',
        partitionBadgeFullPeer: 'Full Peer Offload',
        partitionBadgeHybrid: 'Hybrid Fallback',
        partitionBadgeFullLocal: 'Full Local Fallback',
        partitionHonestyHeader:
            'Permanent honesty locks (direct RTC unavailable under managed network policy; no retry or bypass toggle)',
        partitionWorkloadKindLabel: 'Workload Kind (ComputeWorkloadKind)',
        partitionLocalRoleLabel: 'Local Session Role (ComputeSessionRole)',
        partitionFailClosedTitle:
            'Fail-Closed Blocked: Invalid XD10 partition parameters',
        partitionMetricTimeline: 'Timeline Span',
        partitionMetricTotalChunks: 'Total Chunks',
        partitionMetricPeerOffload: 'Peer Offload',
        partitionMetricLocalFallback: 'Local Fallback',
        partitionChunkCountSuffix: ' chunks',
        partitionDetailHeader: 'Ordered Microsecond Chunks & Slot Routing',
        partitionFilterAll: 'All',
        partitionFilterPeer: 'Peer Offload',
        partitionFilterFallback: 'Local Fallback',
        partitionFilterEmpty:
            'No chunks match the current filter. Switch back to "All" to inspect all slot routes.',
        assemblyTitle:
            'XD10 Cross-Device Chunk Assembly & Retry Collector Strip',
        assemblyBadgeBlocked: 'Validation Blocked',
        assemblyBadgeReady: 'Ready to Assemble',
        assemblyBadgeHasFailed: 'Failed Chunks Present',
        assemblyBadgeInProgress: 'Assembly In Progress',
        assemblyHonestyPrefix:
            'Permanent honesty lock (no direct RTC retry/bypass; cloud Linux verified only): ',
        assemblyFailClosedTitle:
            'Fail-Closed Blocked: Inconsistent chunk assembly state or conflicting replay',
        assemblySessionLabel: 'Session',
        assemblyWorkloadLabel: 'Workload',
        assemblyProgressLabel: 'Progress: ',
        assemblyCompletedLabel: 'Done',
        assemblyFailedLabel: 'Failed',
        assemblyPendingLabel: 'Pending',
        assemblyTotalChunksPrefix: ' (',
        assemblyTotalChunksSuffix: ' total)',
        assemblyBlockingReasonsPrefix: 'Blocking reasons: ',
        assemblyFilterAll: 'All',
        assemblyFilterCompleted: 'Completed',
        assemblyFilterFailed: 'Failed',
        assemblyFilterPending: 'Pending',
        assemblyCollectRetryButton: 'Collect Retryable Chunks',
        assemblyCopySummary: 'Copy Assembly Summary',
        assemblyCopiedSummary: 'Assembly summary copied',
        assemblyFilterEmpty: 'No chunk records match the current filter.',
        retryBadgeBlocked: 'Validation Blocked',
        retryBadgePermanentBlock: 'Permanently Blocked',
        retryBadgeScheduled: 'Retries Scheduled',
        retryBadgeNone: 'No Chunks to Retry',
        retryTitle: 'XD10 Failed Chunk Retry & Faulty-Peer Avoidance Strip',
        retryCopySummary: 'Copy Retry Plan Summary',
        retryCopiedSummary: 'Retry plan summary copied',
        retryHonestyPrefix:
            'Permanent honesty lock (no direct RTC retry/bypass; cloud Linux verified only): ',
        retryToggleExcludeFailed: 'Avoid failed peers: ',
        retryToggleFallbackLocal: 'Local fallback on exhaustion: ',
        retrySwitchOn: 'ON',
        retrySwitchOff: 'OFF',
        retryMaxAttemptsPrefix: 'Max attempts: ',
        retryFailClosedTitle:
            'Fail-Closed Blocked: Retry orchestrator input validation failed',
        retrySessionLabel: 'Session',
        retryWorkloadLabel: 'Workload',
        retrySkippedCompletedPrefix: 'Skipped completed ',
        retrySkippedPendingPrefix: 'Skipped pending ',
        retryReassignedPrefix: 'Reassigned peers ',
        retryLocalFallbackPrefix: 'Local fallback retries ',
        retryPermanentBlockedPrefix:
            'Permanently blocked chunks (max attempts reached): ',
        retryFilterAll: 'All Retries',
        retryFilterReassigned: 'Peer Reassigned',
        retryFilterLocal: 'Local Fallback',
        retryNoRetryableEmpty: 'No failed chunks available to reschedule.',
        retryFilterEmpty:
            'No matching rescheduled chunks. Switch back to "All Retries" to inspect the full plan.',
        retryExcludedLabel: 'excluded=',
        checkpointStatusBlocked: 'Status: Validation Blocked',
        checkpointStatusFallback: 'Status: Local Fallback Active',
        checkpointStatusRemoteReady: 'Status: Remote Resume Ready',
        checkpointStatusPreservedAll: 'Status: All Preserved',
        checkpointStatusEmpty: 'Status: Nothing to Resume',
        checkpointTitle: 'XD10 Workload Checkpoint & Resume Strip',
        checkpointSessionLabel: 'Session',
        checkpointWorkloadLabel: 'Workload',
        checkpointKindLabel: 'Kind',
        checkpointCurrentRolePrefix: 'Role: ',
        checkpointSubtitleFallbackPrefix:
            'Same-session workload checkpoint & resume plan · Role: ',
        checkpointFailClosedPrefix: 'Checkpoint / resume plan Fail-Closed (',
        checkpointFailClosedSuffix: ')',
        checkpointPreservedChipPrefix: 'Preserved ',
        checkpointResumedRemoteChipPrefix: 'Remote resume ',
        checkpointResumedLocalChipPrefix: 'Local fallback resume ',
        checkpointTriStatePrefix: 'Checkpoint state: ',
        checkpointCompletedWord: 'Done',
        checkpointPendingWord: 'Pending',
        checkpointFailedWord: 'Failed',
        checkpointFilterAll: 'All',
        checkpointFilterPreserved: 'Preserved',
        checkpointFilterResumed: 'Resumed',
        checkpointCopySummary: 'Copy Checkpoint Summary',
        checkpointCopiedSemantics: 'Deterministic checkpoint summary copied',
        checkpointCopiedSummary: 'Checkpoint summary copied',
        checkpointFilterEmpty: 'No chunks to display under current filter.',
        checkpointChunkPrefix: 'Chunk #',
        checkpointPreservedBadge: 'Preserved (zero recompute)',
        checkpointTimeRangePrefix: 'Range ',
        checkpointPrevStatePrefix: 'Prev ',
        checkpointLanePrefix: 'Lane: ',
        checkpointFallbackReasonPrefix: 'Fallback: ',
        checkpointHonestyDirectRtc:
            'Direct RTC candidates unavailable (managed network policy)',
        checkpointHonestyLinuxOnly: 'Cloud Linux verified only',
        checkpointHonestyUnverifiedDevices: '6-platform physical devices unverified',
      );

  static const CrossDeviceExecution4StripsStrings _ja =
      CrossDeviceExecution4StripsStrings(
        partitionTitle: 'XD10 同一セッション・クロスデバイス分割とスロット経路計画',
        partitionSubtitle:
            'studio.computeWorkloadPartition.v1 · 純 Dart 隙間なしマイクロ秒分割と LGPL 安全経路',
        partitionCopySummary: '分割サマリーをコピー',
        partitionCopiedSummary: '分割サマリーをコピー済み',
        partitionReplanButton: '分割を再計画',
        partitionBadgeBlocked: '引数ブロック',
        partitionBadgeFullPeer: '全量リモート処理',
        partitionBadgeHybrid: 'ハイブリッド経路',
        partitionBadgeFullLocal: '全量ローカル処理',
        partitionHonestyHeader:
            '常時ロック（管理ネットワーク方針により直接 RTC 不可・再試行や回避スイッチなし）',
        partitionWorkloadKindLabel: 'ワークロード種別 (ComputeWorkloadKind)',
        partitionLocalRoleLabel: 'ローカルロール (ComputeSessionRole)',
        partitionFailClosedTitle: 'Fail-Closed 遮断: XD10 分割パラメータ不正',
        partitionMetricTimeline: 'タイムライン範囲',
        partitionMetricTotalChunks: '総チャンク数',
        partitionMetricPeerOffload: 'リモート割当 (peerOffload)',
        partitionMetricLocalFallback: 'ローカル退避 (localFallback)',
        partitionChunkCountSuffix: ' 件',
        partitionDetailHeader: 'マイクロ秒チャンクとスロット経路一覧',
        partitionFilterAll: 'すべて',
        partitionFilterPeer: 'リモート割当',
        partitionFilterFallback: 'ローカル退避',
        partitionFilterEmpty: '条件に一致するチャンクがありません。「すべて」へ戻して確認してください。',
        assemblyTitle: 'XD10 クロスデバイスチャンク統合・再試行収集バー',
        assemblyBadgeBlocked: '検証ブロック',
        assemblyBadgeReady: '統合準備完了',
        assemblyBadgeHasFailed: '失敗チャンクあり',
        assemblyBadgeInProgress: '統合進行中',
        assemblyHonestyPrefix:
            '常時ロック（直接 RTC の再試行・回避不可／クラウド Linux 検証のみ）: ',
        assemblyFailClosedTitle: 'Fail-Closed 遮断: チャンク統合状態が不整合または競合再生',
        assemblySessionLabel: 'セッション',
        assemblyWorkloadLabel: 'ジョブ',
        assemblyProgressLabel: '進捗: ',
        assemblyCompletedLabel: '完了',
        assemblyFailedLabel: '失敗',
        assemblyPendingLabel: '待機',
        assemblyTotalChunksPrefix: '（計 ',
        assemblyTotalChunksSuffix: ' 件）',
        assemblyBlockingReasonsPrefix: 'ブロック理由: ',
        assemblyFilterAll: 'すべて',
        assemblyFilterCompleted: '完了',
        assemblyFilterFailed: '失敗',
        assemblyFilterPending: '待機',
        assemblyCollectRetryButton: '再試行チャンクを収集',
        assemblyCopySummary: '統合サマリーをコピー',
        assemblyCopiedSummary: '統合サマリーをコピー済み',
        assemblyFilterEmpty: '現在のフィルターに一致するチャンクがありません。',
        retryBadgeBlocked: '検証ブロック',
        retryBadgePermanentBlock: '恒久ブロックあり',
        retryBadgeScheduled: '再試行スケジュール済み',
        retryBadgeNone: '再試行対象なし',
        retryTitle: 'XD10 失敗チャンク再試行・障害ノード回避編成バー',
        retryCopySummary: '再試行計画をコピー',
        retryCopiedSummary: '再試行計画をコピー済み',
        retryHonestyPrefix:
            '常時ロック（直接 RTC の再試行・回避不可／クラウド Linux 検証のみ）: ',
        retryToggleExcludeFailed: '障害ノード回避: ',
        retryToggleFallbackLocal: '上限到達時ローカル退避: ',
        retrySwitchOn: 'ON',
        retrySwitchOff: 'OFF',
        retryMaxAttemptsPrefix: '最大試行回数: ',
        retryFailClosedTitle: 'Fail-Closed 遮断: 再試行編成の入力検証に失敗',
        retrySessionLabel: 'セッション',
        retryWorkloadLabel: 'ジョブ',
        retrySkippedCompletedPrefix: '完了スキップ ',
        retrySkippedPendingPrefix: '待機スキップ ',
        retryReassignedPrefix: '別ノード再割当 ',
        retryLocalFallbackPrefix: 'ローカル再試行 ',
        retryPermanentBlockedPrefix: '恒久ブロックチャンク（最大試行到達）: ',
        retryFilterAll: '全再編成',
        retryFilterReassigned: 'リモート再割当',
        retryFilterLocal: 'ローカル退避',
        retryNoRetryableEmpty: '再編成可能な失敗チャンクはありません。',
        retryFilterEmpty: '一致する再試行チャンクがありません。「全再編成」へ戻して確認してください。',
        retryExcludedLabel: '除外=',
        checkpointStatusBlocked: '状態: 検証ブロック',
        checkpointStatusFallback: '状態: ローカル退避あり',
        checkpointStatusRemoteReady: '状態: リモート再開可能',
        checkpointStatusPreservedAll: '状態: 全件保持完了',
        checkpointStatusEmpty: '状態: 再開対象なし',
        checkpointTitle: 'XD10 ワークロードチェックポイント・再開バー',
        checkpointSessionLabel: 'セッション',
        checkpointWorkloadLabel: 'ワークロード',
        checkpointKindLabel: '種別',
        checkpointCurrentRolePrefix: 'ロール: ',
        checkpointSubtitleFallbackPrefix:
            '同一セッションのチェックポイントと再開計画 · ロール: ',
        checkpointFailClosedPrefix: 'チェックポイント／再開計画を Fail-Closed 遮断（',
        checkpointFailClosedSuffix: '）',
        checkpointPreservedChipPrefix: '完了保持 ',
        checkpointResumedRemoteChipPrefix: 'リモート再開 ',
        checkpointResumedLocalChipPrefix: 'ローカル再開 ',
        checkpointTriStatePrefix: 'チェックポイント状態: ',
        checkpointCompletedWord: '完了',
        checkpointPendingWord: '待機',
        checkpointFailedWord: '失敗',
        checkpointFilterAll: 'すべて',
        checkpointFilterPreserved: '完了保持',
        checkpointFilterResumed: '未完了再開',
        checkpointCopySummary: 'チェックポイント要約をコピー',
        checkpointCopiedSemantics: '決定的チェックポイント要約をコピー済み',
        checkpointCopiedSummary: 'チェックポイント要約をコピー済み',
        checkpointFilterEmpty: '現在のフィルターで表示するチャンクがありません。',
        checkpointChunkPrefix: 'チャンク #',
        checkpointPreservedBadge: '保持済み（再計算ゼロ）',
        checkpointTimeRangePrefix: '範囲 ',
        checkpointPrevStatePrefix: '前回 ',
        checkpointLanePrefix: 'レーン: ',
        checkpointFallbackReasonPrefix: '退避理由: ',
        checkpointHonestyDirectRtc: '直接 RTC 候補は利用不可（管理ネットワーク方針）',
        checkpointHonestyLinuxOnly: 'クラウド Linux 検証のみ',
        checkpointHonestyUnverifiedDevices: '6 プラットフォーム実機未検証',
      );

  static const CrossDeviceExecution4StripsStrings _es =
      CrossDeviceExecution4StripsStrings(
        partitionTitle:
            'XD10 Partición y enrutamiento de cómputo en la misma sesión',
        partitionSubtitle:
            'studio.computeWorkloadPartition.v1 · Partición en microsegundos en Dart puro y rutas LGPL',
        partitionCopySummary: 'Copiar resumen de partición',
        partitionCopiedSummary: 'Resumen de partición copiado',
        partitionReplanButton: 'Replanificar particiones',
        partitionBadgeBlocked: 'Bloqueo de parámetros',
        partitionBadgeFullPeer: 'Descarga remota total',
        partitionBadgeHybrid: 'Ruta híbrida',
        partitionBadgeFullLocal: 'Respaldo local total',
        partitionHonestyHeader:
            'Bloqueo permanente (RTC directo no disponible por política de red; sin reintento ni omisión)',
        partitionWorkloadKindLabel: 'Tipo de carga (ComputeWorkloadKind)',
        partitionLocalRoleLabel: 'Rol local de sesión (ComputeSessionRole)',
        partitionFailClosedTitle:
            'Bloqueo Fail-Closed: parámetros inválidos de partición XD10',
        partitionMetricTimeline: 'Rango temporal',
        partitionMetricTotalChunks: 'Total de bloques',
        partitionMetricPeerOffload: 'Descarga remota',
        partitionMetricLocalFallback: 'Respaldo local',
        partitionChunkCountSuffix: ' bloques',
        partitionDetailHeader: 'Detalle ordenado de bloques y rutas',
        partitionFilterAll: 'Todos',
        partitionFilterPeer: 'Remoto',
        partitionFilterFallback: 'Local',
        partitionFilterEmpty:
            'Sin bloques para este filtro. Vuelve a "Todos" para ver el enrutamiento completo.',
        assemblyTitle:
            'XD10 Ensamblaje de bloques y recolección de reintentos',
        assemblyBadgeBlocked: 'Validación bloqueada',
        assemblyBadgeReady: 'Listo para ensamblar',
        assemblyBadgeHasFailed: 'Hay bloques fallidos',
        assemblyBadgeInProgress: 'Ensamblaje en curso',
        assemblyHonestyPrefix:
            'Bloqueo permanente (sin reintento/omisión de RTC directo; solo Linux en la nube): ',
        assemblyFailClosedTitle:
            'Bloqueo Fail-Closed: estado inconsistente o reproducción conflictiva',
        assemblySessionLabel: 'Sesión',
        assemblyWorkloadLabel: 'Carga',
        assemblyProgressLabel: 'Progreso: ',
        assemblyCompletedLabel: 'Completados',
        assemblyFailedLabel: 'Fallidos',
        assemblyPendingLabel: 'Pendientes',
        assemblyTotalChunksPrefix: ' (',
        assemblyTotalChunksSuffix: ' en total)',
        assemblyBlockingReasonsPrefix: 'Motivos de bloqueo: ',
        assemblyFilterAll: 'Todos',
        assemblyFilterCompleted: 'Completados',
        assemblyFilterFailed: 'Fallidos',
        assemblyFilterPending: 'Pendientes',
        assemblyCollectRetryButton: 'Recoger bloques para reintentar',
        assemblyCopySummary: 'Copiar resumen de ensamblaje',
        assemblyCopiedSummary: 'Resumen de ensamblaje copiado',
        assemblyFilterEmpty: 'No hay bloques para el filtro actual.',
        retryBadgeBlocked: 'Validación bloqueada',
        retryBadgePermanentBlock: 'Bloqueo permanente',
        retryBadgeScheduled: 'Reintentos programados',
        retryBadgeNone: 'Sin bloques por reintentar',
        retryTitle:
            'XD10 Reintento de bloques fallidos y evasión de nodos con fallos',
        retryCopySummary: 'Copiar resumen de reintentos',
        retryCopiedSummary: 'Resumen de reintentos copiado',
        retryHonestyPrefix:
            'Bloqueo permanente (sin reintento/omisión de RTC directo; solo Linux en la nube): ',
        retryToggleExcludeFailed: 'Evitar nodos fallidos: ',
        retryToggleFallbackLocal: 'Respaldo local al agotar: ',
        retrySwitchOn: 'SÍ',
        retrySwitchOff: 'NO',
        retryMaxAttemptsPrefix: 'Intentos máximos: ',
        retryFailClosedTitle:
            'Bloqueo Fail-Closed: error al validar entradas de reintento',
        retrySessionLabel: 'Sesión',
        retryWorkloadLabel: 'Carga',
        retrySkippedCompletedPrefix: 'Completados omitidos ',
        retrySkippedPendingPrefix: 'Pendientes omitidos ',
        retryReassignedPrefix: 'Reasignados ',
        retryLocalFallbackPrefix: 'Reintentos locales ',
        retryPermanentBlockedPrefix:
            'Bloques bloqueados permanentemente (límite alcanzado): ',
        retryFilterAll: 'Todos',
        retryFilterReassigned: 'Reasignados',
        retryFilterLocal: 'Locales',
        retryNoRetryableEmpty: 'No hay bloques fallidos para reprogramar.',
        retryFilterEmpty:
            'Sin coincidencias en este filtro. Vuelve a "Todos" para ver el plan completo.',
        retryExcludedLabel: 'excluidos=',
        checkpointStatusBlocked: 'Estado: Validación bloqueada',
        checkpointStatusFallback: 'Estado: Respaldo local activo',
        checkpointStatusRemoteReady: 'Estado: Reanudación remota lista',
        checkpointStatusPreservedAll: 'Estado: Todo preservado',
        checkpointStatusEmpty: 'Estado: Sin bloques pendientes',
        checkpointTitle: 'XD10 Punto de control y reanudación de carga',
        checkpointSessionLabel: 'Sesión',
        checkpointWorkloadLabel: 'Carga',
        checkpointKindLabel: 'Tipo',
        checkpointCurrentRolePrefix: 'Rol: ',
        checkpointSubtitleFallbackPrefix:
            'Punto de control y reanudación en la misma sesión · Rol: ',
        checkpointFailClosedPrefix:
            'Punto de control / reanudación bloqueado Fail-Closed (',
        checkpointFailClosedSuffix: ')',
        checkpointPreservedChipPrefix: 'Preservados ',
        checkpointResumedRemoteChipPrefix: 'Reanudados remotos ',
        checkpointResumedLocalChipPrefix: 'Reanudados locales ',
        checkpointTriStatePrefix: 'Estado del punto de control: ',
        checkpointCompletedWord: 'Completados',
        checkpointPendingWord: 'Pendientes',
        checkpointFailedWord: 'Fallidos',
        checkpointFilterAll: 'Todos',
        checkpointFilterPreserved: 'Preservados',
        checkpointFilterResumed: 'Reanudados',
        checkpointCopySummary: 'Copiar resumen del punto de control',
        checkpointCopiedSemantics: 'Resumen determinista copiado',
        checkpointCopiedSummary: 'Resumen del punto de control copiado',
        checkpointFilterEmpty: 'No hay bloques para mostrar con este filtro.',
        checkpointChunkPrefix: 'Bloque #',
        checkpointPreservedBadge: 'Preservado (cero recálculo)',
        checkpointTimeRangePrefix: 'Rango ',
        checkpointPrevStatePrefix: 'Previo ',
        checkpointLanePrefix: 'Vía: ',
        checkpointFallbackReasonPrefix: 'Respaldo: ',
        checkpointHonestyDirectRtc:
            'Candidatos RTC directos no disponibles (política de red)',
        checkpointHonestyLinuxOnly: 'Verificado solo en Linux en la nube',
        checkpointHonestyUnverifiedDevices:
            '6 plataformas físicas sin verificar',
      );

  static const CrossDeviceExecution4StripsStrings _ar =
      CrossDeviceExecution4StripsStrings(
        partitionTitle:
            'تخطيط تقسيم الحوسبة وتوجيه الخانات عبر الأجهزة في الجلسة نفسها (XD10)',
        partitionSubtitle:
            'studio.computeWorkloadPartition.v1 · تقسيم ميكروثانية بدون فجوات بـ Dart وتوجيه LGPL آمن',
        partitionCopySummary: 'نسخ ملخص التقسيم',
        partitionCopiedSummary: 'تم نسخ ملخص التقسيم',
        partitionReplanButton: 'إعادة تخطيط التقسيم',
        partitionBadgeBlocked: 'محظور بالمعاملات',
        partitionBadgeFullPeer: 'تفريغ بعيد كامل',
        partitionBadgeHybrid: 'توجيه هجين احتياطي',
        partitionBadgeFullLocal: 'تراجع محلي كامل',
        partitionHonestyHeader:
            'قفل صدق دائم (RTC المباشر غير متاح بسياسة الشبكة؛ دون إعادة محاولة أو تجاوز)',
        partitionWorkloadKindLabel: 'نوع الحمل (ComputeWorkloadKind)',
        partitionLocalRoleLabel: 'دور الجلسة المحلي (ComputeSessionRole)',
        partitionFailClosedTitle:
            'حظر Fail-Closed: معاملات تخطيط تقسيم XD10 غير صالحة',
        partitionMetricTimeline: 'نطاق الخط الزمني',
        partitionMetricTotalChunks: 'إجمالي المقاطع',
        partitionMetricPeerOffload: 'تفريغ بعيد',
        partitionMetricLocalFallback: 'تراجع محلي',
        partitionChunkCountSuffix: ' مقطع',
        partitionDetailHeader: 'تفاصيل المقاطع المرتبة وتوجيه الخانات',
        partitionFilterAll: 'الكل',
        partitionFilterPeer: 'تفريغ بعيد',
        partitionFilterFallback: 'تراجع محلي',
        partitionFilterEmpty:
            'لا توجد مقاطع مطابقة للمرشح الحالي. ارجع إلى «الكل» لعرض التوجيه الكامل.',
        assemblyTitle:
            'شريط تجميع مقاطع عبر الأجهزة وجمع المقاطع القابلة لإعادة المحاولة (XD10)',
        assemblyBadgeBlocked: 'محظور بالتحقق',
        assemblyBadgeReady: 'جاهز للتجميع',
        assemblyBadgeHasFailed: 'توجد مقاطع فاشلة',
        assemblyBadgeInProgress: 'التجميع قيد التنفيذ',
        assemblyHonestyPrefix:
            'قفل صدق دائم (لا إعادة محاولة أو تجاوز لـ RTC المباشر؛ تحقق Linux سحابي فقط): ',
        assemblyFailClosedTitle:
            'حظر Fail-Closed: حالة التجميع غير متسقة أو يوجد تعارض إعادة تشغيل',
        assemblySessionLabel: 'الجلسة',
        assemblyWorkloadLabel: 'الحمل',
        assemblyProgressLabel: 'التقدم: ',
        assemblyCompletedLabel: 'مكتمل',
        assemblyFailedLabel: 'فاشل',
        assemblyPendingLabel: 'معلق',
        assemblyTotalChunksPrefix: ' (الإجمالي ',
        assemblyTotalChunksSuffix: ')',
        assemblyBlockingReasonsPrefix: 'أسباب الحظر: ',
        assemblyFilterAll: 'الكل',
        assemblyFilterCompleted: 'مكتمل',
        assemblyFilterFailed: 'فاشل',
        assemblyFilterPending: 'معلق',
        assemblyCollectRetryButton: 'جمع المقاطع لإعادة المحاولة',
        assemblyCopySummary: 'نسخ ملخص التجميع',
        assemblyCopiedSummary: 'تم نسخ ملخص التجميع',
        assemblyFilterEmpty: 'لا توجد سجلات مقاطع للمرشح الحالي.',
        retryBadgeBlocked: 'محظور بالتحقق',
        retryBadgePermanentBlock: 'حظر دائم',
        retryBadgeScheduled: 'إعادة المحاولة مجدولة',
        retryBadgeNone: 'لا توجد مقاطع لإعادة المحاولة',
        retryTitle: 'شريط إعادة محاولة المقاطع الفاشلة وتجنب العقد المتعطلة (XD10)',
        retryCopySummary: 'نسخ ملخص إعادة المحاولة',
        retryCopiedSummary: 'تم نسخ ملخص إعادة المحاولة',
        retryHonestyPrefix:
            'قفل صدق دائم (لا إعادة محاولة أو تجاوز لـ RTC المباشر؛ تحقق Linux سحابي فقط): ',
        retryToggleExcludeFailed: 'تجنب العقد الفاشلة: ',
        retryToggleFallbackLocal: 'التراجع المحلي عند الاستنفاد: ',
        retrySwitchOn: 'مفعّل',
        retrySwitchOff: 'متوقف',
        retryMaxAttemptsPrefix: 'الحد الأقصى للمحاولات: ',
        retryFailClosedTitle:
            'حظر Fail-Closed: فشل التحقق من مدخلات منسق إعادة المحاولة',
        retrySessionLabel: 'الجلسة',
        retryWorkloadLabel: 'الحمل',
        retrySkippedCompletedPrefix: 'تخطي المكتمل ',
        retrySkippedPendingPrefix: 'تخطي المعلق ',
        retryReassignedPrefix: 'إعادة تعيين ',
        retryLocalFallbackPrefix: 'إعادة محاولة محلية ',
        retryPermanentBlockedPrefix:
            'مقاطع محظورة دائماً (بلغت الحد الأقصى للمحاولات): ',
        retryFilterAll: 'كل الإعادات',
        retryFilterReassigned: 'إعادة تعيين بعيدة',
        retryFilterLocal: 'تراجع محلي',
        retryNoRetryableEmpty: 'لا توجد مقاطع فاشلة متاحة لإعادة الجدولة.',
        retryFilterEmpty:
            'لا توجد مقاطع مطابقة. ارجع إلى «كل الإعادات» لعرض الخطة الكاملة.',
        retryExcludedLabel: 'مستبعد=',
        checkpointStatusBlocked: 'الحالة: محظور بالتحقق',
        checkpointStatusFallback: 'الحالة: تراجع محلي نشط',
        checkpointStatusRemoteReady: 'الحالة: الاستئناف البعيد جاهز',
        checkpointStatusPreservedAll: 'الحالة: تم حفظ الكل',
        checkpointStatusEmpty: 'الحالة: لا توجد مقاطع للاستئناف',
        checkpointTitle: 'شريط نقطة التحقق واستئناف الحمل (XD10)',
        checkpointSessionLabel: 'الجلسة',
        checkpointWorkloadLabel: 'الحمل',
        checkpointKindLabel: 'النوع',
        checkpointCurrentRolePrefix: 'الدور: ',
        checkpointSubtitleFallbackPrefix:
            'خطة نقطة التحقق والاستئناف في الجلسة نفسها · الدور: ',
        checkpointFailClosedPrefix: 'حظر Fail-Closed لنقطة التحقق / الاستئناف (',
        checkpointFailClosedSuffix: ')',
        checkpointPreservedChipPrefix: 'محفوظ ',
        checkpointResumedRemoteChipPrefix: 'استئناف بعيد ',
        checkpointResumedLocalChipPrefix: 'استئناف محلي ',
        checkpointTriStatePrefix: 'حالة نقطة التحقق: ',
        checkpointCompletedWord: 'مكتمل',
        checkpointPendingWord: 'معلق',
        checkpointFailedWord: 'فاشل',
        checkpointFilterAll: 'الكل',
        checkpointFilterPreserved: 'محفوظ',
        checkpointFilterResumed: 'مستأنف',
        checkpointCopySummary: 'نسخ ملخص نقطة التحقق',
        checkpointCopiedSemantics: 'تم نسخ الملخص الحتمي لنقطة التحقق',
        checkpointCopiedSummary: 'تم نسخ ملخص نقطة التحقق',
        checkpointFilterEmpty: 'لا توجد مقاطع للعرض ضمن المرشح الحالي.',
        checkpointChunkPrefix: 'مقطع #',
        checkpointPreservedBadge: 'محفوظ (دون إعادة حساب)',
        checkpointTimeRangePrefix: 'النطاق ',
        checkpointPrevStatePrefix: 'السابق ',
        checkpointLanePrefix: 'المسار: ',
        checkpointFallbackReasonPrefix: 'سبب التراجع: ',
        checkpointHonestyDirectRtc: 'مرشحو RTC المباشر غير متاحين (سياسة الشبكة)',
        checkpointHonestyLinuxOnly: 'تم التحقق على Linux السحابي فقط',
        checkpointHonestyUnverifiedDevices: 'الأجهزة الفعلية للست منصات غير مختبرة',
      );
}
