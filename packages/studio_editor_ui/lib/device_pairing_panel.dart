/// Settings-center device pairing entry. Native builds mount PeerPanel;
/// Web builds mount WebPeerPanel (or equivalent) plus RTC-blocked honesty,
/// alongside the read-only XD10 compute scheduling status card.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart' as peer_compute;
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';

enum _PairingSectionFilter { all, compute, handoff }

class DevicePairingPanel extends StatefulWidget {
  const DevicePairingPanel({
    super.key,
    this.nativePeerPanel,
    this.isWeb = false,
    this.computeSchedule,
    this.computeScheduleListenable,
    this.computeCoordinator,
    this.computeLiveDiagnosticsListenable,
    this.onClearComputeLiveError,
    this.onRefreshComputeSchedule,
    this.crossDeviceDiagnostics,
    this.crossDeviceDiagnosticsListenable,
    this.computeDiagnosticsSnapshot,
    this.computeDiagnosticsListenable,
    this.crossDeviceLiveBundleListenable,
    this.onResetCrossDeviceLiveTelemetry,
    this.projectHandoffPanel,
  });

  /// When non-null, shown as the native / web peer host (PeerPanel or WebPeerPanel).
  final Widget? nativePeerPanel;
  final bool isWeb;

  /// Optional read-only XD10 compute scheduling snapshot. When omitted,
  /// displays an honest standalone local-fallback snapshot.
  final ComputeSessionScheduleSnapshot? computeSchedule;
  final ValueListenable<ComputeSessionScheduleSnapshot>?
      computeScheduleListenable;
  final peer_compute.ComputeSessionCoordinator? computeCoordinator;
  final ValueListenable<ComputeLiveDiagnosticsState>?
      computeLiveDiagnosticsListenable;
  final VoidCallback? onClearComputeLiveError;
  final VoidCallback? onRefreshComputeSchedule;
  final CrossDeviceDiagnosticsData? crossDeviceDiagnostics;
  final ValueListenable<CrossDeviceDiagnosticsData?>?
      crossDeviceDiagnosticsListenable;
  final ComputeSessionDiagnosticsSnapshot? computeDiagnosticsSnapshot;
  final ValueListenable<ComputeSessionDiagnosticsSnapshot>?
      computeDiagnosticsListenable;

  /// Optional X6 live cross-device dispatch subscription. When non-null,
  /// forwarded directly to [CrossDeviceDispatchDiagnosticsDock.bundleListenable]
  /// (strictly overriding static data/snapshots and short-circuiting legacy
  /// [crossDeviceDiagnosticsListenable]).
  final ValueListenable<CrossDeviceDispatchLiveBundle?>?
      crossDeviceLiveBundleListenable;

  /// Optional inline reset callback forwarded only when
  /// [crossDeviceLiveBundleListenable] is non-null.
  final VoidCallback? onResetCrossDeviceLiveTelemetry;

  /// Optional inline cross-device session & project handoff wizard (Slice X2).
  final Widget? projectHandoffPanel;

  static ComputeSessionScheduleSnapshot defaultStandaloneSnapshot() =>
      ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'local-standalone',
        localRole: ComputeSessionRole.standalone,
        connectedPeerCount: 0,
        jobs: const [],
      );

  /// Deterministic multi-line plain-text summary for desktop/mobile pairing and
  /// XD10 compute scheduling diagnostics (zero timestamps, zero disk I/O).
  static String buildDeterministicPairingSummaryText({
    required bool isWeb,
    required bool hasNativePeerPanel,
    required bool hasProjectHandoffPanel,
    required ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? liveDiagnostics,
  }) {
    final liveError = liveDiagnostics?.lastErrorCode ?? 'none';
    return [
      'Studio Device Pairing & Compute Summary',
      'platform=${isWeb ? 'web' : 'native'} '
          'nativePeerPanelMounted=$hasNativePeerPanel '
          'projectHandoffMounted=$hasProjectHandoffPanel',
      'sessionId=${snapshot.sessionId} '
          'localRole=${snapshot.localRole.name} '
          'connectedPeerCount=${snapshot.connectedPeerCount}',
      'runningJobs=${snapshot.runningJobs} '
          'queuedJobs=${snapshot.queuedJobs} '
          'liveError=$liveError',
      'honesty: directRtcAvailable=false; '
          'sixPlatformVerified=false; '
          'physicalPresentationVerified=false',
    ].join('\n');
  }

  @override
  State<DevicePairingPanel> createState() => _DevicePairingPanelState();
}

class _DevicePairingPanelState extends State<DevicePairingPanel> {
  _PairingSectionFilter _section = _PairingSectionFilter.all;
  bool _copied = false;

  void _selectSection(_PairingSectionFilter next) {
    if (_section == next && !_copied) return;
    setState(() {
      _section = next;
      _copied = false;
    });
  }

  Future<void> _copySummary(
    ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? liveDiagnostics,
  ) async {
    final text = DevicePairingPanel.buildDeterministicPairingSummaryText(
      isWeb: widget.isWeb,
      hasNativePeerPanel: widget.nativePeerPanel != null,
      hasProjectHandoffPanel: widget.projectHandoffPanel != null,
      snapshot: snapshot,
      liveDiagnostics: liveDiagnostics,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  Widget _buildDock(
    ComputeSessionScheduleSnapshot snapshot,
    ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
  ) {
    if (widget.crossDeviceLiveBundleListenable != null) {
      return CrossDeviceDispatchDiagnosticsDock(
        sessionId: snapshot.sessionId,
        localRole: snapshot.localRole,
        connectedPeerCount: snapshot.connectedPeerCount,
        data: widget.crossDeviceDiagnostics,
        diagnosticsSnapshot: diagnosticsSnapshot,
        bundleListenable: widget.crossDeviceLiveBundleListenable,
        onResetLiveTelemetry: widget.onResetCrossDeviceLiveTelemetry,
      );
    }
    if (widget.crossDeviceDiagnostics != null ||
        widget.crossDeviceDiagnosticsListenable == null) {
      return CrossDeviceDispatchDiagnosticsDock(
        sessionId: snapshot.sessionId,
        localRole: snapshot.localRole,
        connectedPeerCount: snapshot.connectedPeerCount,
        data: widget.crossDeviceDiagnostics,
        diagnosticsSnapshot: diagnosticsSnapshot,
      );
    }
    return ValueListenableBuilder<CrossDeviceDiagnosticsData?>(
      valueListenable: widget.crossDeviceDiagnosticsListenable!,
      builder: (context, projectedData, _) =>
          CrossDeviceDispatchDiagnosticsDock(
            sessionId: snapshot.sessionId,
            localRole: snapshot.localRole,
            connectedPeerCount: snapshot.connectedPeerCount,
            data: projectedData,
            diagnosticsSnapshot: diagnosticsSnapshot,
          ),
    );
  }

  Widget _buildSectionChip({
    required Key key,
    required String label,
    required _PairingSectionFilter value,
  }) {
    final active = _section == value;
    return OutlinedButton(
      key: key,
      onPressed: () => _selectSection(value),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(
          EditingBayTokens.minTouch,
          EditingBayTokens.minTouch,
        ),
        backgroundColor: Color(
          active ? EditingBayTokens.accent : EditingBayTokens.surface,
        ),
        foregroundColor: Color(
          active ? EditingBayTokens.onAccent : EditingBayTokens.textPrimary,
        ),
        side: BorderSide(
          color: Color(
            active ? EditingBayTokens.accent : EditingBayTokens.hairline,
          ),
        ),
      ),
      child: Text(label),
    );
  }

  Widget _buildStatusBadge(
    ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? diagnostics,
  ) {
    final hasAlert = diagnostics?.hasActiveAlert ?? false;
    final borderColor = hasAlert
        ? const Color(EditingBayTokens.statusError)
        : (snapshot.connectedPeerCount > 0
              ? const Color(EditingBayTokens.statusOk)
              : const Color(EditingBayTokens.hairline));
    return Container(
      key: const Key('device-pairing-status-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        '角色: ${snapshot.localRole.name} · '
        '已连 ${snapshot.connectedPeerCount} 台 · '
        '直接RTC不可用',
        style: const TextStyle(
          color: Color(EditingBayTokens.textPrimary),
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildControlsBar(
    ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? diagnostics,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildStatusBadge(snapshot, diagnostics),
            OutlinedButton.icon(
              key: const Key('device-pairing-copy-summary'),
              onPressed: () => _copySummary(snapshot, diagnostics),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(
                  EditingBayTokens.minTouch,
                  EditingBayTokens.minTouch,
                ),
                backgroundColor: const Color(EditingBayTokens.surface),
                foregroundColor: const Color(EditingBayTokens.textPrimary),
                side: const BorderSide(
                  color: Color(EditingBayTokens.hairline),
                ),
              ),
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('复制配对摘要'),
            ),
            if (_copied)
              Container(
                key: const Key('device-pairing-copied-badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surface),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(
                    color: const Color(EditingBayTokens.statusOk),
                  ),
                ),
                child: const Text(
                  '已复制配对摘要',
                  style: TextStyle(
                    color: Color(EditingBayTokens.statusOk),
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildSectionChip(
              key: const Key('device-pairing-section-all'),
              label: '全部',
              value: _PairingSectionFilter.all,
            ),
            _buildSectionChip(
              key: const Key('device-pairing-section-compute'),
              label: '配对与调度',
              value: _PairingSectionFilter.compute,
            ),
            _buildSectionChip(
              key: const Key('device-pairing-section-handoff'),
              label: '工程交接',
              value: _PairingSectionFilter.handoff,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeaderCard(
    ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? diagnostics,
  ) {
    final showHonestyTile = widget.nativePeerPanel == null || widget.isWeb;
    final subtitleText = widget.isWeb
        ? 'Web：可展示邀请码与手动地址；直接 RTC 当前不可用，跨设备 Web 参与标为受阻。口令不能单独发起。'
        : (widget.nativePeerPanel == null
              ? '原生配对面板未注入；请从应用宿主提供 PeerPanel。'
              : '已挂载本机 PeerPanel；口令不能单独发起。');

    return Material(
      color: const Color(EditingBayTokens.surfaceRaised),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHonestyTile)
              ListTile(
                key: const Key('device-pairing-panel'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.devices_other,
                  color: Color(EditingBayTokens.textPrimary),
                ),
                title: const Text(
                  '设备配对',
                  style: TextStyle(color: Color(EditingBayTokens.textPrimary)),
                ),
                subtitle: Text(
                  subtitleText,
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                  ),
                ),
              ),
            _buildControlsBar(snapshot, diagnostics),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? diagnostics,
  ) {
    final showCompute =
        _section == _PairingSectionFilter.all ||
        _section == _PairingSectionFilter.compute;
    final showHandoff =
        _section == _PairingSectionFilter.all ||
        _section == _PairingSectionFilter.handoff;

    final scheduleSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ComputeScheduleStatusCard(
          snapshot: snapshot,
          liveDiagnostics: diagnostics,
          onClearLiveError: widget.onClearComputeLiveError,
          onManualRefresh: widget.onRefreshComputeSchedule,
        ),
        if (widget.computeDiagnosticsSnapshot != null)
          _buildDock(snapshot, widget.computeDiagnosticsSnapshot)
        else if (widget.computeDiagnosticsListenable != null)
          ValueListenableBuilder<ComputeSessionDiagnosticsSnapshot>(
            valueListenable: widget.computeDiagnosticsListenable!,
            builder: (context, diagSnapshot, _) =>
                _buildDock(snapshot, diagSnapshot),
          )
        else
          _buildDock(snapshot, null),
      ],
    );

    // Hosted inside a SingleChildScrollView — do not use Expanded.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeaderCard(snapshot, diagnostics),
        if (showCompute) ...[
          if (widget.nativePeerPanel != null)
            KeyedSubtree(
              key: const Key('device-pairing-native-host'),
              child: widget.nativePeerPanel!,
            ),
          scheduleSection,
        ],
        if (showHandoff) ...[
          if (widget.projectHandoffPanel != null) ...[
            const SizedBox(height: 8),
            widget.projectHandoffPanel!,
          ] else if (_section == _PairingSectionFilter.handoff) ...[
            const SizedBox(height: 8),
            Material(
              key: const Key('device-pairing-handoff-empty'),
              color: const Color(EditingBayTokens.surfaceRaised),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                side: const BorderSide(
                  color: Color(EditingBayTokens.hairline),
                ),
              ),
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  '当前宿主未挂载工程交接向导。',
                  style: TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _wrapWithDiagnostics(ComputeSessionScheduleSnapshot snapshot) {
    if (widget.computeLiveDiagnosticsListenable == null) {
      return _buildContent(snapshot, null);
    }
    return ValueListenableBuilder<ComputeLiveDiagnosticsState>(
      valueListenable: widget.computeLiveDiagnosticsListenable!,
      builder: (context, diagnostics, _) => _buildContent(snapshot, diagnostics),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.computeSchedule != null) {
      return _wrapWithDiagnostics(widget.computeSchedule!);
    }
    if (widget.computeScheduleListenable != null) {
      return ValueListenableBuilder<ComputeSessionScheduleSnapshot>(
        valueListenable: widget.computeScheduleListenable!,
        builder: (context, snapshot, _) => _wrapWithDiagnostics(snapshot),
      );
    }
    if (widget.computeCoordinator != null) {
      return _wrapWithDiagnostics(
        widget.computeCoordinator!.toScheduleSnapshot(),
      );
    }
    return _wrapWithDiagnostics(
      DevicePairingPanel.defaultStandaloneSnapshot(),
    );
  }
}
