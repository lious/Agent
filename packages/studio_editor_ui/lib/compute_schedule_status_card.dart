/// Pure-Dart read-only XD10 compute scheduling status card.
///
/// Consumes [ComputeSessionScheduleSnapshot] without importing `dart:io` or
/// `dart:ffi`. Always renders the honest `directRtcAvailable == false` policy
/// notice and never renders any direct-RTC retry or bypass controls.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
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

class ComputeScheduleStatusCard extends StatefulWidget {
  const ComputeScheduleStatusCard({
    super.key,
    required this.snapshot,
    this.liveDiagnostics,
    this.onClearLiveError,
    this.onManualRefresh,
  });

  static const Key copySummaryButtonKey = Key(
    'compute-schedule-copy-summary-button',
  );
  static const Key copiedBadgeKey = Key('compute-schedule-copied-badge');

  final ComputeSessionScheduleSnapshot snapshot;
  final ComputeLiveDiagnosticsState? liveDiagnostics;
  final VoidCallback? onClearLiveError;
  final VoidCallback? onManualRefresh;

  static String _roleLabel(ComputeSessionRole role) => switch (role) {
    ComputeSessionRole.coordinator => '协调端 (coordinator)',
    ComputeSessionRole.worker => '工作端 (worker)',
    ComputeSessionRole.standalone => '单机 (standalone)',
  };

  static String buildDeterministicSummaryText(
    ComputeSessionScheduleSnapshot snapshot, {
    ComputeLiveDiagnosticsState? liveDiagnostics,
  }) {
    final mode = snapshot.isPeerOffload ? 'peerOffload' : 'localFallback';
    final lines = <String>[
      'XD10 跨设备算力调度摘要',
      'sessionId: ${snapshot.sessionId}',
      'localRole: ${snapshot.localRole.name}',
      'executionMode: $mode',
      'connectedPeerCount: ${snapshot.connectedPeerCount}',
      'availableRemoteWorkerCount: ${snapshot.availableRemoteWorkerCount}',
      'jobs: queued=${snapshot.queuedJobs}, running=${snapshot.runningJobs}, completed=${snapshot.completedJobs}, cancelled=${snapshot.cancelledJobs}, total=${snapshot.totalJobs}',
      if (snapshot.fallbackReason != null)
        'fallbackReason: ${snapshot.fallbackReason!}',
      if (liveDiagnostics != null)
        'liveDiagnostics: rejected=${liveDiagnostics.rejectedEventCount}, lastErrorCode=${liveDiagnostics.lastErrorCode ?? 'none'}',
      'directRtcAvailable: false (${snapshot.directRtcPolicyReason})',
    ];
    return lines.join('\n');
  }

  @override
  State<ComputeScheduleStatusCard> createState() =>
      _ComputeScheduleStatusCardState();
}

class _ComputeScheduleStatusCardState extends State<ComputeScheduleStatusCard> {
  bool _copied = false;

  Widget _actionButton({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    final enabled = onPressed != null;
    final fg = Color(
      enabled ? EditingBayTokens.textPrimary : EditingBayTokens.textSecondary,
    );
    return InkWell(
      key: key,
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(EditingBayTokens.surface),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(EditingBayTokens.hairline)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final liveDiagnostics = widget.liveDiagnostics;
    final isOffload = snapshot.isPeerOffload;
    final modeColor = Color(
      isOffload ? EditingBayTokens.statusOk : EditingBayTokens.statusWarn,
    );
    final summaryText = ComputeScheduleStatusCard.buildDeterministicSummaryText(
      snapshot,
      liveDiagnostics: liveDiagnostics,
    );

    return Container(
      key: const Key('compute-schedule-status-card'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.hub_outlined, size: 18, color: modeColor),
                  const SizedBox(width: 8),
                  const Flexible(
                    child: Text(
                      'XD10 跨设备算力调度（只读）',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(EditingBayTokens.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                key: const Key('compute-schedule-execution-mode'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surface),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: modeColor),
                ),
                child: Text(
                  isOffload
                      ? 'peerOffload · 跨设备协同分担'
                      : 'localFallback · 本机回退执行',
                  style: TextStyle(
                    fontSize: 11,
                    color: modeColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '会话: ${snapshot.sessionId} · 角色: ${ComputeScheduleStatusCard._roleLabel(snapshot.localRole)} · '
            '已连节点: ${snapshot.connectedPeerCount} · 可用远端工作节点: ${snapshot.availableRemoteWorkerCount}',
            style: const TextStyle(
              fontSize: 12,
              color: Color(EditingBayTokens.textSecondary),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            key: const Key('compute-schedule-job-counts'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(EditingBayTokens.surface),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(EditingBayTokens.hairline)),
            ),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                Text(
                  '排队: ${snapshot.queuedJobs}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
                Text(
                  '运行中: ${snapshot.runningJobs}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
                Text(
                  '已完成: ${snapshot.completedJobs}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
                Text(
                  '已取消: ${snapshot.cancelledJobs}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
                Text(
                  '总计: ${snapshot.totalJobs}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (widget.onManualRefresh != null)
                _actionButton(
                  key: const Key('compute-live-refresh-button'),
                  icon: Icons.refresh,
                  label: '手动刷新',
                  onPressed: widget.onManualRefresh,
                ),
              _actionButton(
                key: ComputeScheduleStatusCard.copySummaryButtonKey,
                icon: Icons.copy,
                label: '复制调度摘要',
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: summaryText));
                  if (!mounted) return;
                  setState(() => _copied = true);
                },
              ),
              if (_copied)
                Container(
                  key: ComputeScheduleStatusCard.copiedBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surface),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: const Color(EditingBayTokens.statusOk),
                    ),
                  ),
                  child: const Text(
                    '已复制摘要',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(EditingBayTokens.statusOk),
                    ),
                  ),
                ),
            ],
          ),
          if (snapshot.fallbackReason != null) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('compute-schedule-fallback-reason'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surface),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: const Color(EditingBayTokens.statusWarn),
                ),
              ),
              child: Text(
                '回退原因: ${snapshot.fallbackReason!}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(EditingBayTokens.statusWarn),
                ),
              ),
            ),
          ],
          if (liveDiagnostics != null &&
              (liveDiagnostics.hasActiveAlert ||
                  liveDiagnostics.rejectedEventCount > 0)) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('compute-live-alert-banner'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surface),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: const Color(EditingBayTokens.statusError),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    liveDiagnostics.hasActiveAlert
                        ? '已隔离非法/越权实时事件（累计拦截 ${liveDiagnostics.rejectedEventCount} 次，直连 RTC 仍按策略关闭）：'
                            '${liveDiagnostics.lastErrorCode}'
                            '${liveDiagnostics.lastErrorMessage != null && liveDiagnostics.lastErrorMessage!.isNotEmpty ? ' · ${liveDiagnostics.lastErrorMessage}' : ''}'
                        : '累计已隔离非法/越权实时事件 ${liveDiagnostics.rejectedEventCount} 次（上次有效调度快照已受保护，直连 RTC 仍按策略关闭）。',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(EditingBayTokens.statusError),
                    ),
                  ),
                  if (widget.onClearLiveError != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _actionButton(
                          key: const Key('compute-live-clear-error-button'),
                          icon: Icons.clear,
                          label: '清除提示',
                          onPressed: liveDiagnostics.hasActiveAlert
                              ? widget.onClearLiveError
                              : null,
                        ),
                      ],
                    ),
                  ],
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
                color: const Color(EditingBayTokens.surface),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: const Color(EditingBayTokens.hairline),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Color(EditingBayTokens.textSecondary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'directRtcAvailable: false · 托管网络策略下直连 RTC 不可用，不提供直连重试或绕过。(${snapshot.directRtcPolicyReason})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(EditingBayTokens.textSecondary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
