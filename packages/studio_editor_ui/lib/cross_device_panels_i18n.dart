/// 5-locale strongly typed string catalog for CrossDeviceProjectHandoffPanel
/// and CrossDeviceDispatchDiagnosticsDock (Slice X43).
/// Pure Dart / Web-safe, reuses WorkbenchLocaleScope.maybeOf(context),
/// defaults to zh-CN with 100% legacy Chinese copy compatibility.
library;

export 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

@immutable
final class CrossDevicePanelsStrings {
  const CrossDevicePanelsStrings({
    required this.stepCompute,
    required this.stepRelink,
    required this.stepArchive,
    required this.roleCoordinator,
    required this.roleWorker,
    required this.roleStandalone,
    required this.handoffTitle,
    required this.copiedHandoffSummary,
    required this.copySummary,
    required this.refreshStatus,
    required this.badgePendingRelinkPrefix,
    required this.badgeMissingFontsPrefix,
    required this.badgeItemsSuffix,
    required this.badgeLocalCheckOnly,
    required this.badgeReadyToHandoff,
    required this.quickJumpToRelink,
    required this.quickJumpToArchive,
    required this.modeSharedCompute,
    required this.modeLocalFallback,
    required this.archiveIntro,
    required this.unpackedReadyTitle,
    required this.loadIntoWorkbench,
    required this.deferLoad,
    required this.jumpToRelinkOffline,
    required this.unpackedCancelError,
    required this.unpackedStageFailedPrefix,
    required this.unpackedJsonInvalidError,
    required this.unpackedLoadedPrefix,
    required this.unpackedLoadedClipsLabel,
    required this.unpackedLoadedMigratedLabel,
    required this.unpackedLoadedOfflineMediaLabel,
    required this.unpackedLoadedOfflineCaptionsLabel,
    required this.needRelinkPrefix,
    required this.offlineMediaUnit,
    required this.offlineCaptionUnit,
    required this.missingFontUnit,
    required this.onlineWithMissingFontsPrefix,
    required this.onlineWithMissingFontsSuffix,
    required this.readyLocalOnlyPrefix,
    required this.readyLocalOnlySuffix,
    required this.readyArchivePrefix,
    required this.readyArchivePeersLabel,
    required this.sessionLabel,
    required this.roleLabel,
    required this.modeLabel,
    required this.onlinePeersLabel,
    required this.onlineRemotePeersLabel,
    required this.availableWorkersLabel,
    required this.jobsLabel,
    required this.queuedLabel,
    required this.runningLabel,
    required this.completedLabel,
    required this.cancelledLabel,
    required this.fallbackNoteLabel,
    required this.diagSnapshotLabel,
    required this.projectRootUnbound,
    required this.projectRootBoundPrefix,
    required this.projectRootBoundSuffix,
    required this.mediaTotalLabel,
    required this.offlineMediaLabel,
    required this.offlineCaptionsLabel,
    required this.migrationRecordPrefix,
    required this.yesWord,
    required this.noWord,
    required this.migratedItemsLabel,
    required this.droppedProxiesLabel,
    required this.missingFontRefsLabel,
    required this.unpackedDirLabel,
    required this.dockTitle,
    required this.dockStatusAlert,
    required this.dockStatusLive,
    required this.dockStatusOnline,
    required this.dockStatusIdleReady,
    required this.dockStatusStandalone,
    required this.evidenceCollapse,
    required this.evidenceExpand,
    required this.copyEvidenceJson,
    required this.copiedJson,
    required this.copyDockSummary,
    required this.copiedSummary,
    required this.resetLive,
    required this.standaloneEmptyNotice,
    required this.execModeLabel,
    required this.gplBlockedLabel,
    required this.rejectedLiveEventsLabel,
    required this.lastErrorLabel,
    required this.fallbackReasonLabel,
    required this.digestCollapse,
    required this.digestExpandPrefix,
    required this.digestExpandSuffix,
    required this.batchTelemetryBlockedRtc,
    required this.batchTelemetryMalformed,
    required this.batchTelemetryTitlePrefix,
    required this.batchTelemetrySeqPrefix,
    required this.batchTelemetryCompletedLabel,
    required this.batchTelemetryInFlightLabel,
    required this.batchTelemetryFailedLabel,
    required this.batchTelemetryCancelledLabel,
    required this.batchTelemetryDirectRtcDisabled,
    required this.batchTelemetryPeerCircuitLabel,
    required this.honestyDirectRtc,
    required this.honestyCloudLinuxOnly,
    required this.honestyNotSixPlatform,
    required this.handoffHonestyDirectRtc,
    required this.handoffHonestySixPlatform,
    required this.handoffHonestyPreviewExport,
  });

  final String stepCompute;
  final String stepRelink;
  final String stepArchive;
  final String roleCoordinator;
  final String roleWorker;
  final String roleStandalone;
  final String handoffTitle;
  final String copiedHandoffSummary;
  final String copySummary;
  final String refreshStatus;
  final String badgePendingRelinkPrefix;
  final String badgeMissingFontsPrefix;
  final String badgeItemsSuffix;
  final String badgeLocalCheckOnly;
  final String badgeReadyToHandoff;
  final String quickJumpToRelink;
  final String quickJumpToArchive;
  final String modeSharedCompute;
  final String modeLocalFallback;
  final String archiveIntro;
  final String unpackedReadyTitle;
  final String loadIntoWorkbench;
  final String deferLoad;
  final String jumpToRelinkOffline;
  final String unpackedCancelError;
  final String unpackedStageFailedPrefix;
  final String unpackedJsonInvalidError;
  final String unpackedLoadedPrefix;
  final String unpackedLoadedClipsLabel;
  final String unpackedLoadedMigratedLabel;
  final String unpackedLoadedOfflineMediaLabel;
  final String unpackedLoadedOfflineCaptionsLabel;
  final String needRelinkPrefix;
  final String offlineMediaUnit;
  final String offlineCaptionUnit;
  final String missingFontUnit;
  final String onlineWithMissingFontsPrefix;
  final String onlineWithMissingFontsSuffix;
  final String readyLocalOnlyPrefix;
  final String readyLocalOnlySuffix;
  final String readyArchivePrefix;
  final String readyArchivePeersLabel;
  final String sessionLabel;
  final String roleLabel;
  final String modeLabel;
  final String onlinePeersLabel;
  final String onlineRemotePeersLabel;
  final String availableWorkersLabel;
  final String jobsLabel;
  final String queuedLabel;
  final String runningLabel;
  final String completedLabel;
  final String cancelledLabel;
  final String fallbackNoteLabel;
  final String diagSnapshotLabel;
  final String projectRootUnbound;
  final String projectRootBoundPrefix;
  final String projectRootBoundSuffix;
  final String mediaTotalLabel;
  final String offlineMediaLabel;
  final String offlineCaptionsLabel;
  final String migrationRecordPrefix;
  final String yesWord;
  final String noWord;
  final String migratedItemsLabel;
  final String droppedProxiesLabel;
  final String missingFontRefsLabel;
  final String unpackedDirLabel;
  final String dockTitle;
  final String dockStatusAlert;
  final String dockStatusLive;
  final String dockStatusOnline;
  final String dockStatusIdleReady;
  final String dockStatusStandalone;
  final String evidenceCollapse;
  final String evidenceExpand;
  final String copyEvidenceJson;
  final String copiedJson;
  final String copyDockSummary;
  final String copiedSummary;
  final String resetLive;
  final String standaloneEmptyNotice;
  final String execModeLabel;
  final String gplBlockedLabel;
  final String rejectedLiveEventsLabel;
  final String lastErrorLabel;
  final String fallbackReasonLabel;
  final String digestCollapse;
  final String digestExpandPrefix;
  final String digestExpandSuffix;
  final String batchTelemetryBlockedRtc;
  final String batchTelemetryMalformed;
  final String batchTelemetryTitlePrefix;
  final String batchTelemetrySeqPrefix;
  final String batchTelemetryCompletedLabel;
  final String batchTelemetryInFlightLabel;
  final String batchTelemetryFailedLabel;
  final String batchTelemetryCancelledLabel;
  final String batchTelemetryDirectRtcDisabled;
  final String batchTelemetryPeerCircuitLabel;
  final String honestyDirectRtc;
  final String honestyCloudLinuxOnly;
  final String honestyNotSixPlatform;
  final String handoffHonestyDirectRtc;
  final String handoffHonestySixPlatform;
  final String handoffHonestyPreviewExport;

  String translateHandoffHonestyLock(String raw) {
    if (raw.startsWith('directRtcAvailable == false')) {
      return handoffHonestyDirectRtc;
    }
    if (raw.startsWith('sixPlatformVerified == false')) {
      return handoffHonestySixPlatform;
    }
    if (raw.startsWith('previewExportConsistent == false')) {
      return handoffHonestyPreviewExport;
    }
    return raw;
  }

  String translateDiagnosticsHonestyLock(String raw) {
    if (raw == _zhHans.honestyDirectRtc) return honestyDirectRtc;
    if (raw == _zhHans.honestyCloudLinuxOnly) return honestyCloudLinuxOnly;
    if (raw == _zhHans.honestyNotSixPlatform) return honestyNotSixPlatform;
    return raw;
  }

  String formatMigrationRecord({
    required bool hadLegacyAbsolutePaths,
    required int migratedCount,
    required int droppedUnresolvedProxies,
  }) {
    final yesNo = hadLegacyAbsolutePaths ? yesWord : noWord;
    if (this == _zhHans) {
      return '$migrationRecordPrefix$yesNo · '
          '$migratedItemsLabel $migratedCount$badgeItemsSuffix · '
          '$droppedProxiesLabel $droppedUnresolvedProxies$badgeItemsSuffix';
    }
    return '$migrationRecordPrefix$yesNo · '
        '$migratedItemsLabel: $migratedCount · '
        '$droppedProxiesLabel: $droppedUnresolvedProxies';
  }

  static CrossDevicePanelsStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return forLocale(store?.locale ?? StudioUiLocale.zhHans);
  }

  static CrossDevicePanelsStrings forLocale(StudioUiLocale locale) {
    return switch (locale) {
      StudioUiLocale.zhHans => _zhHans,
      StudioUiLocale.en => _en,
      StudioUiLocale.ja => _ja,
      StudioUiLocale.es => _es,
      StudioUiLocale.ar => _ar,
    };
  }

  static const _zhHans = CrossDevicePanelsStrings(
    stepCompute: '1. 同会话算力',
    stepRelink: '2. 路径与重连',
    stepArchive: '3. 归档与校验',
    roleCoordinator: '主控协调端（Coordinator）',
    roleWorker: '协算工作端（Worker）',
    roleStandalone: '单机本地（Standalone）',
    handoffTitle: '跨端同会话与工程交接向导',
    copiedHandoffSummary: '已复制交接诊断摘要',
    copySummary: '复制摘要',
    refreshStatus: '刷新状态',
    badgePendingRelinkPrefix: '待重连 ',
    badgeMissingFontsPrefix: '缺字体 ',
    badgeItemsSuffix: ' 项',
    badgeLocalCheckOnly: '仅本地检查',
    badgeReadyToHandoff: '就绪可交接',
    quickJumpToRelink: '前往重连',
    quickJumpToArchive: '前往归档',
    modeSharedCompute: '同会话跨设备算力分担',
    modeLocalFallback: '本地回退执行',
    archiveIntro:
        '支持原素材 / 代理 / 仅链接三档流式归档，解包自动校验完整性（校验失败时 fail-closed 报错，不覆盖当前工程）。',
    unpackedReadyTitle: '已解包工程就绪',
    loadIntoWorkbench: '载入到当前工作台',
    deferLoad: '暂不载入',
    jumpToRelinkOffline: '去重连离线素材',
    unpackedCancelError: '已取消解包归档收纳，已保留当前工作台状态。',
    unpackedStageFailedPrefix: '解包素材收纳到当前工程目录失败，已保留当前工作台状态：',
    unpackedJsonInvalidError: '解包工程 JSON 校验失败，已按 fail-closed 回滚并保留当前工作台状态。',
    unpackedLoadedPrefix: '已载入解包工程：',
    unpackedLoadedClipsLabel: ' 条片段、迁移 ',
    unpackedLoadedMigratedLabel: ' 条路径、离线素材 ',
    unpackedLoadedOfflineMediaLabel: ' 条、离线字幕 ',
    unpackedLoadedOfflineCaptionsLabel: ' 条。',
    needRelinkPrefix: '需先重连：',
    offlineMediaUnit: ' 条离线素材、',
    offlineCaptionUnit: ' 条离线字幕外挂',
    missingFontUnit: ' 个缺失字体引用',
    onlineWithMissingFontsPrefix: '素材已在线，但存在 ',
    onlineWithMissingFontsSuffix: ' 个缺失字体引用（可继续归档，导入端将按字体策略回退）',
    readyLocalOnlyPrefix: '全部素材已就绪（',
    readyLocalOnlySuffix: '）；当前宿主未配置归档适配器，仅可本地检查。',
    readyArchivePrefix: '全部素材已就绪，可流式归档交接（',
    readyArchivePeersLabel: '，在线节点 ',
    sessionLabel: '会话',
    roleLabel: '角色',
    modeLabel: '模式',
    onlinePeersLabel: '在线节点',
    onlineRemotePeersLabel: '在线远端节点',
    availableWorkersLabel: '可用远端协算',
    jobsLabel: '任务',
    queuedLabel: '排队',
    runningLabel: '运行',
    completedLabel: '完成',
    cancelledLabel: '取消',
    fallbackNoteLabel: '回退说明：',
    diagSnapshotLabel: '诊断快照：',
    projectRootUnbound: '工程根目录：未绑定（序列化将按原始路径或回退相对路径保存）',
    projectRootBoundPrefix: '工程根目录：',
    projectRootBoundSuffix: '（已启用便携相对路径）',
    mediaTotalLabel: '素材总数',
    offlineMediaLabel: '离线素材',
    offlineCaptionsLabel: '离线字幕外挂',
    migrationRecordPrefix: '路径迁移记录：历史绝对路径=',
    yesWord: '是',
    noWord: '否',
    migratedItemsLabel: '已迁移',
    droppedProxiesLabel: '丢弃失效代理',
    missingFontRefsLabel: '缺失字体引用：',
    unpackedDirLabel: '解包目录：',
    dockTitle: '跨端 XD10 调度与审计诊断（11 项）',
    dockStatusAlert: '状态：协同告警',
    dockStatusLive: '状态：实时流运行',
    dockStatusOnline: '状态：协同在线',
    dockStatusIdleReady: '状态：空载就绪',
    dockStatusStandalone: '状态：单机未采集',
    evidenceCollapse: '收起调度证据 JSON',
    evidenceExpand: '展开调度证据 JSON',
    copyEvidenceJson: '复制调度证据 JSON',
    copiedJson: '已复制 JSON',
    copyDockSummary: '复制总坞摘要',
    copiedSummary: '已复制摘要',
    resetLive: '清空实况',
    standaloneEmptyNotice:
        '当前为单机本机回退或尚未采集到真实跨端分片/租约/审计遥测，不伪造远端节点或通过样例。',
    execModeLabel: '执行模式',
    gplBlockedLabel: 'GPL 阻断',
    rejectedLiveEventsLabel: '拒绝实时事件',
    lastErrorLabel: '最近错误',
    fallbackReasonLabel: '回退原因：',
    digestCollapse: '收起快照摘要 (SHA-256)',
    digestExpandPrefix: '快照摘要 ',
    digestExpandSuffix: '…（展开完整 64-hex）',
    batchTelemetryBlockedRtc:
        '批次遥测已拦截（受控网络策略禁用直连 RTC，已拒绝伪造直连状态）',
    batchTelemetryMalformed: '批次进度遥测格式不完整，已按 fail-closed 隐藏。',
    batchTelemetryTitlePrefix: '批次进度遥测（',
    batchTelemetrySeqPrefix: ' · 序号 #',
    batchTelemetryCompletedLabel: '完成',
    batchTelemetryInFlightLabel: '在途',
    batchTelemetryFailedLabel: '失败',
    batchTelemetryCancelledLabel: '取消',
    batchTelemetryDirectRtcDisabled: '直连 RTC 禁用',
    batchTelemetryPeerCircuitLabel: '对端熔断：',
    honestyDirectRtc: '直接 RTC 不可用（托管网络策略）',
    honestyCloudLinuxOnly: '仅限云端 Linux 本机验证',
    honestyNotSixPlatform: '未完成六端真机验收',
    handoffHonestyDirectRtc:
        'directRtcAvailable == false（直连 RTC 受托管网络策略不可用）',
    handoffHonestySixPlatform:
        'sixPlatformVerified == false（仅云端 Linux 口径，非六端/真机验收）',
    handoffHonestyPreviewExport:
        'previewExportConsistent == false（预览与导出整体尚未一致）',
  );

  static const _en = CrossDevicePanelsStrings(
    stepCompute: '1. Session Compute',
    stepRelink: '2. Paths & Relink',
    stepArchive: '3. Archive & Verify',
    roleCoordinator: 'Coordinator',
    roleWorker: 'Worker',
    roleStandalone: 'Standalone',
    handoffTitle: 'Cross-Device Session & Project Handoff Wizard',
    copiedHandoffSummary: 'Handoff diagnostics summary copied',
    copySummary: 'Copy Summary',
    refreshStatus: 'Refresh Status',
    badgePendingRelinkPrefix: 'Relink ',
    badgeMissingFontsPrefix: 'Missing Fonts ',
    badgeItemsSuffix: '',
    badgeLocalCheckOnly: 'Local Check Only',
    badgeReadyToHandoff: 'Ready to Handoff',
    quickJumpToRelink: 'Go to Relink',
    quickJumpToArchive: 'Go to Archive',
    modeSharedCompute: 'Same-Session Cross-Device Compute',
    modeLocalFallback: 'Local Fallback Execution',
    archiveIntro:
        'Supports original / proxy / link-only streaming archive with automatic integrity checks (fails closed without overwriting current project).',
    unpackedReadyTitle: 'Unpacked Project Ready',
    loadIntoWorkbench: 'Load into Workbench',
    deferLoad: 'Not Now',
    jumpToRelinkOffline: 'Relink Offline Media',
    unpackedCancelError:
        'Unpacked archive staging cancelled; current workbench state preserved.',
    unpackedStageFailedPrefix:
        'Failed to stage unpacked media into project folder; state preserved: ',
    unpackedJsonInvalidError:
        'Unpacked project JSON validation failed; rolled back fail-closed.',
    unpackedLoadedPrefix: 'Loaded unpacked project: ',
    unpackedLoadedClipsLabel: ' clips, migrated ',
    unpackedLoadedMigratedLabel: ' paths, offline media ',
    unpackedLoadedOfflineMediaLabel: ', offline captions ',
    unpackedLoadedOfflineCaptionsLabel: '.',
    needRelinkPrefix: 'Relink required: ',
    offlineMediaUnit: ' offline media, ',
    offlineCaptionUnit: ' offline caption sidecars',
    missingFontUnit: ' missing font refs',
    onlineWithMissingFontsPrefix: 'Media online, with ',
    onlineWithMissingFontsSuffix:
        ' missing font refs (archivable; importer will apply font fallback)',
    readyLocalOnlyPrefix: 'All media ready (',
    readyLocalOnlySuffix: '); no archive adapter configured, local check only.',
    readyArchivePrefix: 'All media ready for streaming archive handoff (',
    readyArchivePeersLabel: ', online peers ',
    sessionLabel: 'Session',
    roleLabel: 'Role',
    modeLabel: 'Mode',
    onlinePeersLabel: 'Online Peers',
    onlineRemotePeersLabel: 'Online Remote Peers',
    availableWorkersLabel: 'Available Workers',
    jobsLabel: 'Jobs',
    queuedLabel: 'Queued',
    runningLabel: 'Running',
    completedLabel: 'Completed',
    cancelledLabel: 'Cancelled',
    fallbackNoteLabel: 'Fallback: ',
    diagSnapshotLabel: 'Snapshot: ',
    projectRootUnbound:
        'Project root: unbound (saves original or fallback relative paths)',
    projectRootBoundPrefix: 'Project root: ',
    projectRootBoundSuffix: ' (portable relative paths enabled)',
    mediaTotalLabel: 'Total Media',
    offlineMediaLabel: 'Offline Media',
    offlineCaptionsLabel: 'Offline Captions',
    migrationRecordPrefix: 'Path migration: legacy absolute=',
    yesWord: 'Yes',
    noWord: 'No',
    migratedItemsLabel: 'Migrated',
    droppedProxiesLabel: 'Dropped Proxies',
    missingFontRefsLabel: 'Missing font refs: ',
    unpackedDirLabel: 'Unpacked dir: ',
    dockTitle: 'Cross-Device XD10 Dispatch & Audit Diagnostics (11)',
    dockStatusAlert: 'Status: Fleet Alert',
    dockStatusLive: 'Status: Live Stream',
    dockStatusOnline: 'Status: Fleet Online',
    dockStatusIdleReady: 'Status: Idle Ready',
    dockStatusStandalone: 'Status: Standalone Idle',
    evidenceCollapse: 'Hide Dispatch Evidence JSON',
    evidenceExpand: 'Show Dispatch Evidence JSON',
    copyEvidenceJson: 'Copy Dispatch Evidence JSON',
    copiedJson: 'JSON Copied',
    copyDockSummary: 'Copy Dock Summary',
    copiedSummary: 'Summary Copied',
    resetLive: 'Reset Live',
    standaloneEmptyNotice:
        'Currently in local fallback with no live cross-device shard/lease/audit telemetry collected; no remote peers or passing samples are fabricated.',
    execModeLabel: 'Execution',
    gplBlockedLabel: 'GPL Blocked',
    rejectedLiveEventsLabel: 'Rejected Events',
    lastErrorLabel: 'Last Error',
    fallbackReasonLabel: 'Fallback reason: ',
    digestCollapse: 'Hide Snapshot Digest (SHA-256)',
    digestExpandPrefix: 'Digest ',
    digestExpandSuffix: '… (expand full 64-hex)',
    batchTelemetryBlockedRtc:
        'Batch telemetry blocked (managed network disables direct RTC; forged direct state rejected)',
    batchTelemetryMalformed:
        'Batch progress telemetry payload malformed; hidden fail-closed.',
    batchTelemetryTitlePrefix: 'Batch Progress Telemetry (',
    batchTelemetrySeqPrefix: ' · Seq #',
    batchTelemetryCompletedLabel: 'Done',
    batchTelemetryInFlightLabel: 'In-Flight',
    batchTelemetryFailedLabel: 'Failed',
    batchTelemetryCancelledLabel: 'Cancelled',
    batchTelemetryDirectRtcDisabled: 'Direct RTC Disabled',
    batchTelemetryPeerCircuitLabel: 'Peer Circuits: ',
    honestyDirectRtc: 'Direct RTC unavailable (managed network policy)',
    honestyCloudLinuxOnly: 'Cloud Linux local verification only',
    honestyNotSixPlatform: 'Six-platform device sign-off pending',
    handoffHonestyDirectRtc:
        'directRtcAvailable == false (direct RTC disabled by managed network policy)',
    handoffHonestySixPlatform:
        'sixPlatformVerified == false (cloud Linux scope only, not 6-platform physical)',
    handoffHonestyPreviewExport:
        'previewExportConsistent == false (preview and export not yet fully consistent)',
  );

  static const _ja = CrossDevicePanelsStrings(
    stepCompute: '1. 同一セッション計算',
    stepRelink: '2. パスと再リンク',
    stepArchive: '3. アーカイブ検証',
    roleCoordinator: 'コーディネーター',
    roleWorker: 'ワーカー',
    roleStandalone: 'スタンドアロン',
    handoffTitle: 'クロスデバイス同一セッション＆引継ぎウィザード',
    copiedHandoffSummary: '引継ぎ診断サマリーをコピーしました',
    copySummary: 'サマリーをコピー',
    refreshStatus: '状態を更新',
    badgePendingRelinkPrefix: '要再リンク ',
    badgeMissingFontsPrefix: '不足フォント ',
    badgeItemsSuffix: ' 件',
    badgeLocalCheckOnly: 'ローカル確認のみ',
    badgeReadyToHandoff: '引継ぎ準備完了',
    quickJumpToRelink: '再リンクへ',
    quickJumpToArchive: 'アーカイブへ',
    modeSharedCompute: '同一セッション分散計算',
    modeLocalFallback: 'ローカルフォールバック実行',
    archiveIntro:
        '原本 / プロキシ / リンクのみのストリーミングアーカイブに対応し、展開時に整合性を自動検証します（失敗時は安全に中断）。',
    unpackedReadyTitle: '展開済みプロジェクト準備完了',
    loadIntoWorkbench: 'ワークベンチに読み込む',
    deferLoad: '後で読み込む',
    jumpToRelinkOffline: 'オフライン素材を再リンク',
    unpackedCancelError: '展開アーカイブの格納をキャンセルし、現在の状態を保持しました。',
    unpackedStageFailedPrefix: '展開素材の格納に失敗しました（現在の状態を保持）：',
    unpackedJsonInvalidError: '展開プロジェクト JSON の検証に失敗し、安全にロールバックしました。',
    unpackedLoadedPrefix: '展開プロジェクトを読み込みました：',
    unpackedLoadedClipsLabel: ' クリップ、移行 ',
    unpackedLoadedMigratedLabel: ' パス、オフライン素材 ',
    unpackedLoadedOfflineMediaLabel: ' 件、オフライン字幕 ',
    unpackedLoadedOfflineCaptionsLabel: ' 件。',
    needRelinkPrefix: '先に再リンクが必要：',
    offlineMediaUnit: ' 件のオフライン素材、',
    offlineCaptionUnit: ' 件のオフライン字幕',
    missingFontUnit: ' 件の不足フォント参照',
    onlineWithMissingFontsPrefix: '素材はオンラインですが ',
    onlineWithMissingFontsSuffix: ' 件の不足フォント参照があります',
    readyLocalOnlyPrefix: '全素材準備完了（',
    readyLocalOnlySuffix: '）；アーカイブアダプター未設定のためローカル確認のみ。',
    readyArchivePrefix: 'ストリーミングアーカイブ引継ぎ可能（',
    readyArchivePeersLabel: '、オンラインノード ',
    sessionLabel: 'セッション',
    roleLabel: '役割',
    modeLabel: 'モード',
    onlinePeersLabel: 'オンラインノード',
    onlineRemotePeersLabel: 'オンラインリモートノード',
    availableWorkersLabel: '利用可能ワーカー',
    jobsLabel: 'ジョブ',
    queuedLabel: '待機',
    runningLabel: '実行中',
    completedLabel: '完了',
    cancelledLabel: '取消',
    fallbackNoteLabel: 'フォールバック：',
    diagSnapshotLabel: '診断スナップショット：',
    projectRootUnbound: 'プロジェクトルート：未設定',
    projectRootBoundPrefix: 'プロジェクトルート：',
    projectRootBoundSuffix: '（相対パス有効）',
    mediaTotalLabel: '総素材',
    offlineMediaLabel: 'オフライン素材',
    offlineCaptionsLabel: 'オフライン字幕',
    migrationRecordPrefix: 'パス移行履歴：旧絶対パス=',
    yesWord: 'あり',
    noWord: 'なし',
    migratedItemsLabel: '移行済み',
    droppedProxiesLabel: '無効プロキシ除外',
    missingFontRefsLabel: '不足フォント参照：',
    unpackedDirLabel: '展開先：',
    dockTitle: 'クロスデバイス XD10 調度・監査診断（11 項目）',
    dockStatusAlert: '状態：協調アラート',
    dockStatusLive: '状態：ライブ稼働中',
    dockStatusOnline: '状態：協調オンライン',
    dockStatusIdleReady: '状態：待機準備完了',
    dockStatusStandalone: '状態：単独未収集',
    evidenceCollapse: '調度証跡 JSON を閉じる',
    evidenceExpand: '調度証跡 JSON を展開',
    copyEvidenceJson: '調度証跡 JSON をコピー',
    copiedJson: 'JSON コピー済み',
    copyDockSummary: 'ドックサマリーをコピー',
    copiedSummary: 'サマリーコピー済み',
    resetLive: 'ライブをリセット',
    standaloneEmptyNotice:
        '現在ローカルフォールバック中であり、実ノードのテレメトリ未収集のため架空のノードや合格結果は生成しません。',
    execModeLabel: '実行モード',
    gplBlockedLabel: 'GPL ブロック',
    rejectedLiveEventsLabel: '拒否イベント',
    lastErrorLabel: '直近エラー',
    fallbackReasonLabel: 'フォールバック理由：',
    digestCollapse: 'スナップショット要約 (SHA-256) を閉じる',
    digestExpandPrefix: '要約 ',
    digestExpandSuffix: '…（64-hex 全文を展開）',
    batchTelemetryBlockedRtc:
        'バッチテレメトリを遮断（管理ネットワークで直接 RTC 無効、偽装状態を拒否）',
    batchTelemetryMalformed: 'バッチ進捗テレメトリ形式不正のため非表示にしました。',
    batchTelemetryTitlePrefix: 'バッチ進捗テレメトリ（',
    batchTelemetrySeqPrefix: ' · 連番 #',
    batchTelemetryCompletedLabel: '完了',
    batchTelemetryInFlightLabel: '処理中',
    batchTelemetryFailedLabel: '失敗',
    batchTelemetryCancelledLabel: '取消',
    batchTelemetryDirectRtcDisabled: '直接 RTC 無効',
    batchTelemetryPeerCircuitLabel: 'ピア遮断状態：',
    honestyDirectRtc: '直接 RTC 利用不可（管理ネットワーク方針）',
    honestyCloudLinuxOnly: 'クラウド Linux ローカル検証のみ',
    honestyNotSixPlatform: '6 プラットフォーム実機検証未完',
    handoffHonestyDirectRtc:
        'directRtcAvailable == false（管理ネットワーク方針により直接 RTC 不可）',
    handoffHonestySixPlatform:
        'sixPlatformVerified == false（クラウド Linux 検証のみ・6端末実機未完了）',
    handoffHonestyPreviewExport:
        'previewExportConsistent == false（プレビューと書き出しは全体未一致）',
  );

  static const _es = CrossDevicePanelsStrings(
    stepCompute: '1. Cómputo de Sesión',
    stepRelink: '2. Rutas y Revincular',
    stepArchive: '3. Archivo y Verificación',
    roleCoordinator: 'Coordinador',
    roleWorker: 'Trabajador',
    roleStandalone: 'Local',
    handoffTitle: 'Asistente Multidispositivo y Traspaso de Proyecto',
    copiedHandoffSummary: 'Resumen de diagnóstico copiado',
    copySummary: 'Copiar resumen',
    refreshStatus: 'Actualizar estado',
    badgePendingRelinkPrefix: 'Revincular ',
    badgeMissingFontsPrefix: 'Fuentes faltantes ',
    badgeItemsSuffix: '',
    badgeLocalCheckOnly: 'Solo revisión local',
    badgeReadyToHandoff: 'Listo para traspaso',
    quickJumpToRelink: 'Ir a revincular',
    quickJumpToArchive: 'Ir a archivo',
    modeSharedCompute: 'Cómputo compartido en la misma sesión',
    modeLocalFallback: 'Ejecución local de respaldo',
    archiveIntro:
        'Admite archivo en flujo original / proxy / solo enlaces con verificación automática (falla cerrado sin sobrescribir el proyecto).',
    unpackedReadyTitle: 'Proyecto desempaquetado listo',
    loadIntoWorkbench: 'Cargar en el espacio de trabajo',
    deferLoad: 'Más tarde',
    jumpToRelinkOffline: 'Revincular medios sin conexión',
    unpackedCancelError:
        'Almacenamiento cancelado; se conserva el estado actual.',
    unpackedStageFailedPrefix:
        'Error al almacenar medios desempaquetados; estado conservado: ',
    unpackedJsonInvalidError:
        'JSON de proyecto inválido; revertido en modo fail-closed.',
    unpackedLoadedPrefix: 'Proyecto desempaquetado cargado: ',
    unpackedLoadedClipsLabel: ' clips, migradas ',
    unpackedLoadedMigratedLabel: ' rutas, medios sin conexión ',
    unpackedLoadedOfflineMediaLabel: ', subtítulos sin conexión ',
    unpackedLoadedOfflineCaptionsLabel: '.',
    needRelinkPrefix: 'Requiere revincular: ',
    offlineMediaUnit: ' medios sin conexión, ',
    offlineCaptionUnit: ' subtítulos externos sin conexión',
    missingFontUnit: ' referencias de fuente faltantes',
    onlineWithMissingFontsPrefix: 'Medios en línea, con ',
    onlineWithMissingFontsSuffix: ' fuentes faltantes',
    readyLocalOnlyPrefix: 'Medios listos (',
    readyLocalOnlySuffix: '); sin adaptador de archivo, solo revisión local.',
    readyArchivePrefix: 'Listo para archivo en flujo (',
    readyArchivePeersLabel: ', nodos en línea ',
    sessionLabel: 'Sesión',
    roleLabel: 'Rol',
    modeLabel: 'Modo',
    onlinePeersLabel: 'Nodos en línea',
    onlineRemotePeersLabel: 'Nodos remotos en línea',
    availableWorkersLabel: 'Trabajadores remotos',
    jobsLabel: 'Tareas',
    queuedLabel: 'En cola',
    runningLabel: 'En curso',
    completedLabel: 'Completadas',
    cancelledLabel: 'Canceladas',
    fallbackNoteLabel: 'Respaldo: ',
    diagSnapshotLabel: 'Instantánea: ',
    projectRootUnbound: 'Raíz del proyecto: sin vincular',
    projectRootBoundPrefix: 'Raíz del proyecto: ',
    projectRootBoundSuffix: ' (rutas relativas portátiles activas)',
    mediaTotalLabel: 'Total medios',
    offlineMediaLabel: 'Sin conexión',
    offlineCaptionsLabel: 'Subtítulos sin conexión',
    migrationRecordPrefix: 'Migración de rutas: absolutas previas=',
    yesWord: 'Sí',
    noWord: 'No',
    migratedItemsLabel: 'Migradas',
    droppedProxiesLabel: 'Proxies descartados',
    missingFontRefsLabel: 'Fuentes faltantes: ',
    unpackedDirLabel: 'Carpeta desempaquetada: ',
    dockTitle: 'Diagnóstico y Auditoría XD10 Multidispositivo (11)',
    dockStatusAlert: 'Estado: Alerta de flota',
    dockStatusLive: 'Estado: Flujo en vivo',
    dockStatusOnline: 'Estado: Flota en línea',
    dockStatusIdleReady: 'Estado: Listo en espera',
    dockStatusStandalone: 'Estado: Local sin telemetría',
    evidenceCollapse: 'Ocultar JSON de evidencia',
    evidenceExpand: 'Mostrar JSON de evidencia',
    copyEvidenceJson: 'Copiar JSON de evidencia',
    copiedJson: 'JSON copiado',
    copyDockSummary: 'Copiar resumen del panel',
    copiedSummary: 'Resumen copiado',
    resetLive: 'Reiniciar en vivo',
    standaloneEmptyNotice:
        'Actualmente en respaldo local sin telemetría multidispositivo recopilada; no se fabrican nodos remotos.',
    execModeLabel: 'Ejecución',
    gplBlockedLabel: 'Bloqueo GPL',
    rejectedLiveEventsLabel: 'Eventos rechazados',
    lastErrorLabel: 'Último error',
    fallbackReasonLabel: 'Motivo de respaldo: ',
    digestCollapse: 'Ocultar resumen (SHA-256)',
    digestExpandPrefix: 'Resumen ',
    digestExpandSuffix: '… (ver 64-hex completo)',
    batchTelemetryBlockedRtc:
        'Telemetría de lote bloqueada (red gestionada desactiva RTC directo; estado falsificado rechazado)',
    batchTelemetryMalformed:
        'Telemetría de progreso de lote incompleta; ocultada en fail-closed.',
    batchTelemetryTitlePrefix: 'Telemetría de progreso de lote (',
    batchTelemetrySeqPrefix: ' · Sec #',
    batchTelemetryCompletedLabel: 'Completados',
    batchTelemetryInFlightLabel: 'En curso',
    batchTelemetryFailedLabel: 'Fallidos',
    batchTelemetryCancelledLabel: 'Cancelados',
    batchTelemetryDirectRtcDisabled: 'RTC directo desactivado',
    batchTelemetryPeerCircuitLabel: 'Circuitos de pares: ',
    honestyDirectRtc: 'RTC directo no disponible (política de red)',
    honestyCloudLinuxOnly: 'Solo verificación local en Linux en la nube',
    honestyNotSixPlatform: 'Sin verificación física en 6 plataformas',
    handoffHonestyDirectRtc:
        'directRtcAvailable == false (RTC directo deshabilitado por política de red)',
    handoffHonestySixPlatform:
        'sixPlatformVerified == false (solo Linux en la nube, no verificación en 6 plataformas)',
    handoffHonestyPreviewExport:
        'previewExportConsistent == false (vista previa y exportación aún no consistentes)',
  );

  static const _ar = CrossDevicePanelsStrings(
    stepCompute: '1. حوسبة الجلسة',
    stepRelink: '2. المسارات وإعادة الربط',
    stepArchive: '3. الأرشفة والتحقق',
    roleCoordinator: 'المنسق',
    roleWorker: 'العامل',
    roleStandalone: 'محلي منفرد',
    handoffTitle: 'معالج الجلسة متعددة الأجهزة وتسليم المشروع',
    copiedHandoffSummary: 'تم نسخ ملخص تشخيص التسليم',
    copySummary: 'نسخ الملخص',
    refreshStatus: 'تحديث الحالة',
    badgePendingRelinkPrefix: 'إعادة ربط ',
    badgeMissingFontsPrefix: 'خطوط مفقودة ',
    badgeItemsSuffix: '',
    badgeLocalCheckOnly: 'فحص محلي فقط',
    badgeReadyToHandoff: 'جاهز للتسليم',
    quickJumpToRelink: 'الانتقال لإعادة الربط',
    quickJumpToArchive: 'الانتقال للأرشفة',
    modeSharedCompute: 'حوسبة مشتركة عبر الأجهزة في نفس الجلسة',
    modeLocalFallback: 'تنفيذ محلي احتياطي',
    archiveIntro:
        'يدعم الأرشفة المتدفقة (أصلي / بديل / روابط فقط) مع تحقق تلقائي من السلامة وإغلاق آمن عند الفشل.',
    unpackedReadyTitle: 'المشروع المفكوك جاهز',
    loadIntoWorkbench: 'تحميل إلى مساحة العمل',
    deferLoad: 'ليس الآن',
    jumpToRelinkOffline: 'إعادة ربط الوسائط غير المتصلة',
    unpackedCancelError: 'تم إلغاء تخزين الأرشيف المفكوك والاحتفاظ بالحالة الحالية.',
    unpackedStageFailedPrefix: 'فشل تخزين الوسائط المفكوكة؛ تم حفظ الحالة الحالية: ',
    unpackedJsonInvalidError: 'فشل التحقق من JSON للمشروع المفكوك؛ تم التراجع بأمان.',
    unpackedLoadedPrefix: 'تم تحميل المشروع المفكوك: ',
    unpackedLoadedClipsLabel: ' مقاطع، ترحيل ',
    unpackedLoadedMigratedLabel: ' مسارات، وسائط غير متصلة ',
    unpackedLoadedOfflineMediaLabel: '، ترجمات غير متصلة ',
    unpackedLoadedOfflineCaptionsLabel: '.',
    needRelinkPrefix: 'يتطلب إعادة الربط أولاً: ',
    offlineMediaUnit: ' وسائط غير متصلة، ',
    offlineCaptionUnit: ' ملفات ترجمة غير متصلة',
    missingFontUnit: ' خطوط مفقودة',
    onlineWithMissingFontsPrefix: 'الوسائط متصلة مع ',
    onlineWithMissingFontsSuffix: ' مراجع خطوط مفقودة',
    readyLocalOnlyPrefix: 'جميع الوسائط جاهزة (',
    readyLocalOnlySuffix: ')؛ لا يوجد محول أرشفة، فحص محلي فقط.',
    readyArchivePrefix: 'جاهز للأرشفة المتدفقة (',
    readyArchivePeersLabel: '، العقد المتصلة ',
    sessionLabel: 'الجلسة',
    roleLabel: 'الدور',
    modeLabel: 'الوضع',
    onlinePeersLabel: 'العقد المتصلة',
    onlineRemotePeersLabel: 'العقد البعيدة المتصلة',
    availableWorkersLabel: 'عمال متاحون',
    jobsLabel: 'المهام',
    queuedLabel: 'بالانتظار',
    runningLabel: 'قيد التشغيل',
    completedLabel: 'مكتملة',
    cancelledLabel: 'ملغاة',
    fallbackNoteLabel: 'ملاحظة التراجع: ',
    diagSnapshotLabel: 'لقطة التشخيص: ',
    projectRootUnbound: 'جذر المشروع: غير مرتبط',
    projectRootBoundPrefix: 'جذر المشروع: ',
    projectRootBoundSuffix: ' (مسارات نسبية مفعلة)',
    mediaTotalLabel: 'إجمالي الوسائط',
    offlineMediaLabel: 'وسائط غير متصلة',
    offlineCaptionsLabel: 'ترجمات غير متصلة',
    migrationRecordPrefix: 'سجل ترحيل المسارات: مسارات مطلقة سابقة=',
    yesWord: 'نعم',
    noWord: 'لا',
    migratedItemsLabel: 'تم ترحيلها',
    droppedProxiesLabel: 'وسائط بديلة مستبعدة',
    missingFontRefsLabel: 'خطوط مفقودة: ',
    unpackedDirLabel: 'مجلد التفكيك: ',
    dockTitle: 'تشخيص وتدقيق جدولة XD10 متعددة الأجهزة (11)',
    dockStatusAlert: 'الحالة: تنبيه الأسطول',
    dockStatusLive: 'الحالة: بث مباشر نشط',
    dockStatusOnline: 'الحالة: الأسطول متصل',
    dockStatusIdleReady: 'الحالة: خامل وجاهز',
    dockStatusStandalone: 'الحالة: محلي دون قياس',
    evidenceCollapse: 'إخفاء JSON أدلة الجدولة',
    evidenceExpand: 'عرض JSON أدلة الجدولة',
    copyEvidenceJson: 'نسخ JSON أدلة الجدولة',
    copiedJson: 'تم نسخ JSON',
    copyDockSummary: 'نسخ ملخص الرصيف',
    copiedSummary: 'تم نسخ الملخص',
    resetLive: 'مسح البث المباشر',
    standaloneEmptyNotice:
        'في وضع التراجع المحلي حالياً دون قياسات حقيقية عبر الأجهزة؛ لا يتم تزوير عقد بعيدة.',
    execModeLabel: 'وضع التنفيذ',
    gplBlockedLabel: 'حظر GPL',
    rejectedLiveEventsLabel: 'أحداث مرفوضة',
    lastErrorLabel: 'آخر خطأ',
    fallbackReasonLabel: 'سبب التراجع: ',
    digestCollapse: 'إخفاء بصمة اللقطة (SHA-256)',
    digestExpandPrefix: 'البصمة ',
    digestExpandSuffix: '… (عرض 64-hex كاملاً)',
    batchTelemetryBlockedRtc:
        'تم حظر قياس الدفعة (سياسة الشبكة تعطل RTC المباشر؛ تم رفض الحالة المزيفة)',
    batchTelemetryMalformed: 'تنسيق قياس تقدم الدفعة غير مكتمل؛ تم الإخفاء بأمان.',
    batchTelemetryTitlePrefix: 'قياس تقدم الدفعة (',
    batchTelemetrySeqPrefix: ' · تسلسل #',
    batchTelemetryCompletedLabel: 'مكتمل',
    batchTelemetryInFlightLabel: 'قيد التنفيذ',
    batchTelemetryFailedLabel: 'فاشل',
    batchTelemetryCancelledLabel: 'ملغى',
    batchTelemetryDirectRtcDisabled: 'RTC المباشر معطل',
    batchTelemetryPeerCircuitLabel: 'دوائر الأقران: ',
    honestyDirectRtc: 'RTC المباشر غير متاح (سياسة الشبكة)',
    honestyCloudLinuxOnly: 'تحقق محلي على لينكس السحابي فقط',
    honestyNotSixPlatform: 'لم يكتمل تحقق 6 منصات فعلية',
    handoffHonestyDirectRtc:
        'directRtcAvailable == false (RTC المباشر معطل بسياسة الشبكة المُدارة)',
    handoffHonestySixPlatform:
        'sixPlatformVerified == false (نطاق لينكس السحابي فقط وليس 6 منصات فعلية)',
    handoffHonestyPreviewExport:
        'previewExportConsistent == false (المعاينة والتصدير غير متطابقين كلياً بعد)',
  );
}
