/// Pure-Dart read-only XD10 compute scheduling status card.
///
/// Consumes [ComputeSessionScheduleSnapshot] without importing `dart:io` or
/// `dart:ffi`. Always renders the honest `directRtcAvailable == false` policy
/// notice and never renders any direct-RTC retry or bypass controls.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/multidevice_4panels_i18n.dart';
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
    this.onSummaryCopied,
  });

  static const Key cardKey = Key('compute-schedule-status-card');
  static const Key executionModeKey = Key('compute-schedule-execution-mode');
  static const Key statusBadgeKey = Key(
    'compute-schedule-x32-overview-status-badge',
  );
  static const Key refreshButtonKey = Key('compute-live-refresh-button');
  static const Key copySummaryButtonKey = Key(
    'compute-schedule-copy-summary-button',
  );
  static const Key copiedBadgeKey = Key('compute-schedule-copied-badge');
  static const Key clearErrorButtonKey = Key('compute-live-clear-error-button');
  static const Key alertBannerKey = Key('compute-live-alert-banner');
  static const Key rtcPolicyKey = Key('compute-schedule-rtc-policy');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'physicalPresentationVerified=false',
    'previewExportConsistent=false',
  ];

  final ComputeSessionScheduleSnapshot snapshot;
  final ComputeLiveDiagnosticsState? liveDiagnostics;
  final VoidCallback? onClearLiveError;
  final VoidCallback? onManualRefresh;
  final VoidCallback? onSummaryCopied;



  static ({String label, int colorToken}) _overviewStatus(
    ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? liveDiagnostics, {
    EditingBayPalette? palette,
    Multidevice4PanelsI18n i18n = Multidevice4PanelsI18n.zhHans,
  }) {
    final p = palette ??
        EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
    if (liveDiagnostics?.hasActiveAlert == true) {
      return (label: i18n.computeStatusAlert, colorToken: p.statusError);
    }
    if (snapshot.isPeerOffload && snapshot.runningJobs > 0) {
      return (label: i18n.computeStatusComputing, colorToken: p.statusOk);
    }
    if (snapshot.isPeerOffload) {
      return (label: i18n.computeStatusReady, colorToken: p.statusOk);
    }
    if (snapshot.localRole != ComputeSessionRole.standalone &&
        snapshot.fallbackReason != null) {
      return (label: i18n.computeStatusFallback, colorToken: p.statusWarn);
    }
    return (label: i18n.computeStatusStandby, colorToken: p.textSecondary);
  }

  static String buildDeterministicSummaryText(
    ComputeSessionScheduleSnapshot snapshot, {
    ComputeLiveDiagnosticsState? liveDiagnostics,
  }) {
    final mode = snapshot.isPeerOffload ? 'peerOffload' : 'localFallback';
    final lines = <String>[
      Multidevice4PanelsI18n.zhHansComputeSummaryTitle,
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
      'honestyLocks: ${permanentHonestyLocks.join(', ')}',
    ];
    return lines.join('\n');
  }

  @override
  State<ComputeScheduleStatusCard> createState() =>
      _ComputeScheduleStatusCardState();
}

class _ComputeScheduleStatusCardState extends State<ComputeScheduleStatusCard> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  bool _copied = false;

  @override
  void didUpdateWidget(covariant ComputeScheduleStatusCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final snapChanged =
        oldWidget.snapshot.sessionId != widget.snapshot.sessionId ||
        oldWidget.snapshot.localRole != widget.snapshot.localRole ||
        oldWidget.snapshot.executionMode != widget.snapshot.executionMode ||
        oldWidget.snapshot.connectedPeerCount !=
            widget.snapshot.connectedPeerCount ||
        oldWidget.snapshot.availableRemoteWorkerCount !=
            widget.snapshot.availableRemoteWorkerCount ||
        oldWidget.snapshot.queuedJobs != widget.snapshot.queuedJobs ||
        oldWidget.snapshot.runningJobs != widget.snapshot.runningJobs ||
        oldWidget.snapshot.completedJobs != widget.snapshot.completedJobs ||
        oldWidget.snapshot.cancelledJobs != widget.snapshot.cancelledJobs ||
        oldWidget.snapshot.fallbackReason != widget.snapshot.fallbackReason;
    final diagChanged =
        oldWidget.liveDiagnostics?.lastErrorCode !=
            widget.liveDiagnostics?.lastErrorCode ||
        oldWidget.liveDiagnostics?.lastErrorMessage !=
            widget.liveDiagnostics?.lastErrorMessage ||
        oldWidget.liveDiagnostics?.rejectedEventCount !=
            widget.liveDiagnostics?.rejectedEventCount;
    if (_copied && (snapChanged || diagChanged)) {
      _copied = false;
    }
  }

  void _resetCopiedIfNeeded() {
    if (_copied) {
      setState(() => _copied = false);
    }
  }

  Widget _actionButton({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    bool selected = false,
  }) {
    final enabled = onPressed != null;
    final fg = Color(
      enabled
          ? (selected ? _palette.accent : _palette.textPrimary)
          : _palette.textSecondary,
    );
    final borderColor = Color(
      selected && enabled
          ? _palette.accent
          : _palette.hairline,
    );
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: selected,
        label: label,
        child: Material(
          color: Color(_palette.surface),
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: key,
            onTap: onPressed,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: EditingBayTokens.minTouch,
                minWidth: EditingBayTokens.minTouch,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: borderColor),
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
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final i18n = Multidevice4PanelsI18n.of(context);
    final snapshot = widget.snapshot;
    final liveDiagnostics = widget.liveDiagnostics;
    final isOffload = snapshot.isPeerOffload;
    final modeColor = Color(
      isOffload ? _palette.statusOk : _palette.statusWarn,
    );
    final overview = ComputeScheduleStatusCard._overviewStatus(
      snapshot,
      liveDiagnostics,
      palette: _palette,
      i18n: i18n,
    );
    final overviewColor = Color(overview.colorToken);
    final cardRadius = BorderRadius.circular(EditingBayTokens.cardRadius);
    final summaryText = ComputeScheduleStatusCard.buildDeterministicSummaryText(
      snapshot,
      liveDiagnostics: liveDiagnostics,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Material(
        key: ComputeScheduleStatusCard.cardKey,
        color: Color(_palette.surfaceRaised),
        shape: RoundedRectangleBorder(
          borderRadius: cardRadius,
          side: BorderSide(color: Color(_palette.hairline)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(14),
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
                      Flexible(
                        child: Text(
                          i18n.computeCardTitle,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(_palette.textPrimary),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          key: ComputeScheduleStatusCard.statusBadgeKey,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Color(_palette.surface),
                            borderRadius: cardRadius,
                            border: Border.all(color: overviewColor),
                          ),
                          child: Text(
                            overview.label,
                            style: TextStyle(
                              fontSize: 11,
                              color: overviewColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          key: ComputeScheduleStatusCard.executionModeKey,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Color(_palette.surface),
                            borderRadius: cardRadius,
                            border: Border.all(color: modeColor),
                          ),
                          child: Text(
                            i18n.computeExecutionModeLabel(isOffload),
                            style: TextStyle(
                              fontSize: 11,
                              color: modeColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    i18n.computeSessionLabel,
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(_palette.textSecondary),
                    ),
                  ),
                  Directionality(
                    key: const Key('x52_compute_schedule_technical_ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      snapshot.sessionId,
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(_palette.textSecondary),
                      ),
                    ),
                  ),
                  Text(
                    i18n.computeMetaSummary(
                      role: snapshot.localRole,
                      connectedPeerCount: snapshot.connectedPeerCount,
                      availableRemoteWorkerCount:
                          snapshot.availableRemoteWorkerCount,
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(_palette.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                key: const Key('compute-schedule-job-counts'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Color(_palette.surface),
                  borderRadius: cardRadius,
                  border: Border.all(
                    color: Color(_palette.hairline),
                  ),
                ),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    Text(
                      i18n.computeQueued(snapshot.queuedJobs),
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(_palette.textPrimary),
                      ),
                    ),
                    Text(
                      i18n.computeRunning(snapshot.runningJobs),
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(_palette.textPrimary),
                      ),
                    ),
                    Text(
                      i18n.computeCompleted(snapshot.completedJobs),
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(_palette.textPrimary),
                      ),
                    ),
                    Text(
                      i18n.computeCancelled(snapshot.cancelledJobs),
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(_palette.textPrimary),
                      ),
                    ),
                    Text(
                      i18n.computeTotal(snapshot.totalJobs),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(_palette.textPrimary),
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
                      key: ComputeScheduleStatusCard.refreshButtonKey,
                      icon: Icons.refresh,
                      label: i18n.computeManualRefresh,
                      onPressed: () {
                        _resetCopiedIfNeeded();
                        widget.onManualRefresh?.call();
                      },
                    ),
                  _actionButton(
                    key: ComputeScheduleStatusCard.copySummaryButtonKey,
                    icon: Icons.copy,
                    label: i18n.computeCopySummary,
                    selected: _copied,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: summaryText));
                      if (!mounted) return;
                      setState(() => _copied = true);
                      widget.onSummaryCopied?.call();
                    },
                  ),
                  if (_copied)
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: ComputeScheduleStatusCard.copiedBadgeKey,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Color(_palette.surface),
                          borderRadius: cardRadius,
                          border: Border.all(
                            color: Color(_palette.statusOk),
                          ),
                        ),
                        child: Text(
                          i18n.computeCopiedBadge,
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(_palette.statusOk),
                          ),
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
                    color: Color(_palette.surface),
                    borderRadius: cardRadius,
                    border: Border.all(
                      color: Color(_palette.statusWarn),
                    ),
                  ),
                  child: Text(
                    i18n.computeFallbackReason(snapshot.fallbackReason!),
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(_palette.statusWarn),
                    ),
                  ),
                ),
              ],
              if (liveDiagnostics != null &&
                  (liveDiagnostics.hasActiveAlert ||
                      liveDiagnostics.rejectedEventCount > 0)) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: ComputeScheduleStatusCard.alertBannerKey,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Color(_palette.surface),
                      borderRadius: cardRadius,
                      border: Border.all(
                        color: Color(_palette.statusError),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          liveDiagnostics.hasActiveAlert
                              ? i18n.computeActiveAlert(
                                  rejectedCount:
                                      liveDiagnostics.rejectedEventCount,
                                  errorCode: liveDiagnostics.lastErrorCode,
                                  errorMessage:
                                      liveDiagnostics.lastErrorMessage,
                                )
                              : i18n.computeIsolatedSummary(
                                  liveDiagnostics.rejectedEventCount,
                                ),
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(_palette.statusError),
                          ),
                        ),
                        if (widget.onClearLiveError != null) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _actionButton(
                                key:
                                    ComputeScheduleStatusCard.clearErrorButtonKey,
                                icon: Icons.clear,
                                label: i18n.computeClearAlert,
                                onPressed: liveDiagnostics.hasActiveAlert
                                    ? () {
                                        _resetCopiedIfNeeded();
                                        widget.onClearLiveError?.call();
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              if (!snapshot.directRtcAvailable) ...[
                const SizedBox(height: 8),
                Container(
                  key: ComputeScheduleStatusCard.rtcPolicyKey,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Color(_palette.surface),
                    borderRadius: cardRadius,
                    border: Border.all(
                      color: Color(_palette.hairline),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 16,
                        color: Color(_palette.textSecondary),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          i18n.computeDirectRtcPolicyNotice(snapshot.directRtcPolicyReason),
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(_palette.textSecondary),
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
      ),
    );
  }
}
