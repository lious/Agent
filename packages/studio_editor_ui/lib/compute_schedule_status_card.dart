/// Pure-Dart read-only XD10 compute scheduling status card.
///
/// Consumes [ComputeSessionScheduleSnapshot] without importing `dart:io` or
/// `dart:ffi`. Always renders the honest `directRtcAvailable == false` policy
/// notice and never renders any direct-RTC retry or bypass controls.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

/// Immutable fail-closed live-stream diagnostics summary for
/// [ComputeScheduleStatusCard].
final class ComputeLiveDiagnosticsState {
  const ComputeLiveDiagnosticsState({
    this.lastErrorCode,
    this.lastErrorMessage,
    this.rejectedEventCount = 0,
  });

  final String? lastErrorCode;
  final String? lastErrorMessage;
  final int rejectedEventCount;

  bool get hasActiveAlert => lastErrorCode != null;
}

class ComputeScheduleStatusCard extends StatelessWidget {
  const ComputeScheduleStatusCard({
    super.key,
    required this.snapshot,
    this.liveDiagnostics,
    this.onClearLiveError,
    this.onManualRefresh,
  });

  final ComputeSessionScheduleSnapshot snapshot;
  final ComputeLiveDiagnosticsState? liveDiagnostics;
  final VoidCallback? onClearLiveError;
  final VoidCallback? onManualRefresh;

  String _roleLabel(ComputeSessionRole role) => switch (role) {
    ComputeSessionRole.coordinator => '协调端 (coordinator)',
    ComputeSessionRole.worker => '工作端 (worker)',
    ComputeSessionRole.standalone => '单机 (standalone)',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isOffload = snapshot.isPeerOffload;
    final modeColor = isOffload ? scheme.primary : scheme.tertiary;

    return Card(
      key: const Key('compute-schedule-status-card'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.hub_outlined, size: 18, color: modeColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'XD10 跨设备算力调度（只读）',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  key: const Key('compute-schedule-execution-mode'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: modeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: modeColor.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    isOffload
                        ? 'peerOffload · 跨设备协同分担'
                        : 'localFallback · 本机回退执行',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: modeColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '会话: ${snapshot.sessionId} · 角色: ${_roleLabel(snapshot.localRole)} · '
              '已连节点: ${snapshot.connectedPeerCount} · 可用远端工作节点: ${snapshot.availableRemoteWorkerCount}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Container(
              key: const Key('compute-schedule-job-counts'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  Text(
                    '排队: ${snapshot.queuedJobs}',
                    style: theme.textTheme.labelMedium,
                  ),
                  Text(
                    '运行中: ${snapshot.runningJobs}',
                    style: theme.textTheme.labelMedium,
                  ),
                  Text(
                    '已完成: ${snapshot.completedJobs}',
                    style: theme.textTheme.labelMedium,
                  ),
                  Text(
                    '已取消: ${snapshot.cancelledJobs}',
                    style: theme.textTheme.labelMedium,
                  ),
                  Text(
                    '总计: ${snapshot.totalJobs}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (snapshot.fallbackReason != null) ...[
              const SizedBox(height: 8),
              Container(
                key: const Key('compute-schedule-fallback-reason'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: scheme.tertiary.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  '回退原因: ${snapshot.fallbackReason!}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
            if (liveDiagnostics != null &&
                (liveDiagnostics!.hasActiveAlert ||
                    liveDiagnostics!.rejectedEventCount > 0)) ...[
              const SizedBox(height: 8),
              Container(
                key: const Key('compute-live-alert-banner'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      liveDiagnostics!.hasActiveAlert
                          ? '已隔离非法/越权实时事件（累计拦截 ${liveDiagnostics!.rejectedEventCount} 次，直连 RTC 仍按策略关闭）：'
                              '${liveDiagnostics!.lastErrorCode}'
                              '${liveDiagnostics!.lastErrorMessage != null && liveDiagnostics!.lastErrorMessage!.isNotEmpty ? ' · ${liveDiagnostics!.lastErrorMessage}' : ''}'
                          : '累计已隔离非法/越权实时事件 ${liveDiagnostics!.rejectedEventCount} 次（上次有效调度快照已受保护，直连 RTC 仍按策略关闭）。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (onClearLiveError != null)
                          SizedBox(
                            height: 48,
                            child: OutlinedButton(
                              key: const Key('compute-live-clear-error-button'),
                              onPressed: liveDiagnostics!.hasActiveAlert
                                  ? onClearLiveError
                                  : null,
                              child: const Text('清除提示'),
                            ),
                          ),
                        if (onManualRefresh != null)
                          SizedBox(
                            height: 48,
                            child: OutlinedButton(
                              key: const Key('compute-live-refresh-button'),
                              onPressed: onManualRefresh,
                              child: const Text('手动刷新'),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (!snapshot.directRtcAvailable) ...[
              const SizedBox(height: 8),
              Container(
                key: const Key('compute-schedule-rtc-policy'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'directRtcAvailable: false · 托管网络策略下直连 RTC 不可用，不提供直连重试或绕过。(${snapshot.directRtcPolicyReason})',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
