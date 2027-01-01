/// Settings-center device pairing entry. Native builds mount PeerPanel;
/// Web builds mount WebPeerPanel (or equivalent) plus RTC-blocked honesty,
/// alongside the read-only XD10 compute scheduling status card.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/composer_drafts_pairing_desktop_4panels_i18n.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/device_pairing_panel_i18n.dart';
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

  static const Key panelTileKey = Key('device-pairing-panel');
  static const Key legacyStatusBadgeKey = Key('device-pairing-status-badge');
  static const Key statusBadgeKey = Key(
    'device-pairing-x31-overview-status-badge',
  );
  static const Key copySummaryKey = Key('device-pairing-copy-summary');
  static const Key copiedBadgeKey = Key('device-pairing-copied-badge');
  static const Key sectionAllKey = Key('device-pairing-section-all');
  static const Key sectionComputeKey = Key('device-pairing-section-compute');
  static const Key sectionHandoffKey = Key('device-pairing-section-handoff');
  static const Key technicalMetaLtrKey = Key('device-pairing-technical-meta-ltr');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'physicalPresentationVerified=false',
    'previewExportConsistent=false',
  ];

  static X54PairingOverviewStatus _resolveOverviewStatus({
    required bool isWeb,
    required bool hasNativePeerPanel,
    required bool hasProjectHandoffPanel,
    required ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? diagnostics,
  }) {
    if (diagnostics?.hasActiveAlert ?? false) {
      return X54PairingOverviewStatus.alert;
    }
    if (snapshot.connectedPeerCount > 0) {
      return X54PairingOverviewStatus.online;
    }
    if (isWeb) {
      return X54PairingOverviewStatus.webReadonly;
    }
    if (hasNativePeerPanel || hasProjectHandoffPanel) {
      return X54PairingOverviewStatus.hostMounted;
    }
    return X54PairingOverviewStatus.standalone;
  }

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
          'physicalPresentationVerified=false; '
          'verifiedOnCloudLinuxOnly=true; '
          'previewExportConsistent=false',
    ].join('\n');
  }

  @override
  State<DevicePairingPanel> createState() => _DevicePairingPanelState();
}

class _DevicePairingPanelState extends State<DevicePairingPanel> {
  _PairingSectionFilter _section = _PairingSectionFilter.all;

  EditingBayPalette get _palette => EditingBayPalette.of(context);
  DevicePairingPanelStrings get _s => DevicePairingPanelStrings.of(context);
  bool _copied = false;

  void _onExternalListenableChanged() {
    if (_copied && mounted) {
      setState(() => _copied = false);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.computeScheduleListenable?.addListener(_onExternalListenableChanged);
    widget.computeLiveDiagnosticsListenable?.addListener(
      _onExternalListenableChanged,
    );
  }

  @override
  void didUpdateWidget(covariant DevicePairingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.computeScheduleListenable !=
        oldWidget.computeScheduleListenable) {
      oldWidget.computeScheduleListenable?.removeListener(
        _onExternalListenableChanged,
      );
      widget.computeScheduleListenable?.addListener(
        _onExternalListenableChanged,
      );
      _copied = false;
    }
    if (widget.computeLiveDiagnosticsListenable !=
        oldWidget.computeLiveDiagnosticsListenable) {
      oldWidget.computeLiveDiagnosticsListenable?.removeListener(
        _onExternalListenableChanged,
      );
      widget.computeLiveDiagnosticsListenable?.addListener(
        _onExternalListenableChanged,
      );
      _copied = false;
    }
    if (widget.computeSchedule != oldWidget.computeSchedule ||
        widget.isWeb != oldWidget.isWeb ||
        widget.nativePeerPanel != oldWidget.nativePeerPanel ||
        widget.projectHandoffPanel != oldWidget.projectHandoffPanel) {
      _copied = false;
    }
  }

  @override
  void dispose() {
    widget.computeScheduleListenable?.removeListener(
      _onExternalListenableChanged,
    );
    widget.computeLiveDiagnosticsListenable?.removeListener(
      _onExternalListenableChanged,
    );
    super.dispose();
  }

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
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: active,
        child: OutlinedButton(
      key: key,
      onPressed: () => _selectSection(value),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(
          EditingBayTokens.minTouch,
          EditingBayTokens.minTouch,
        ),
        backgroundColor: Color(
          active ? _palette.accent : _palette.surface,
        ),
        foregroundColor: Color(
          active ? _palette.onAccent : _palette.textPrimary,
        ),
        side: BorderSide(
          color: Color(
            active ? _palette.accent : _palette.hairline,
          ),
        ),
      ),
      child: Text(label),
    )
      ),
    );
  }

  Widget _buildStatusBadge(
    ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? diagnostics,
  ) {
    final hasAlert = diagnostics?.hasActiveAlert ?? false;
    final borderColor = hasAlert
        ? Color(_palette.statusError)
        : (snapshot.connectedPeerCount > 0
              ? Color(_palette.statusOk)
              : Color(_palette.hairline));
    return Semantics(
      liveRegion: true,
      child: Container(
        key: DevicePairingPanel.legacyStatusBadgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Color(_palette.surface),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: borderColor),
        ),
        child: Directionality(
          key: DevicePairingPanel.technicalMetaLtrKey,
          textDirection: TextDirection.ltr,
          child: Text(
            _s.formatLegacyStatusBadge(
              roleName: snapshot.localRole.name,
              connectedPeerCount: snapshot.connectedPeerCount,
            ),
            style: TextStyle(
              color: Color(_palette.textPrimary),
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewStatusBadge(
    ComputeSessionScheduleSnapshot snapshot,
    ComputeLiveDiagnosticsState? diagnostics,
  ) {
    final status = DevicePairingPanel._resolveOverviewStatus(
      isWeb: widget.isWeb,
      hasNativePeerPanel: widget.nativePeerPanel != null,
      hasProjectHandoffPanel: widget.projectHandoffPanel != null,
      snapshot: snapshot,
      diagnostics: diagnostics,
    );
    final label = ComposerDraftsPairingDesktop4PanelsI18n.zhHans
        .pairingOverviewStatus(status);
    final color = switch (status) {
      X54PairingOverviewStatus.alert => _palette.statusError,
      X54PairingOverviewStatus.online => _palette.statusOk,
      X54PairingOverviewStatus.webReadonly => _palette.statusWarn,
      X54PairingOverviewStatus.hostMounted => _palette.statusInfo,
      X54PairingOverviewStatus.standalone => _palette.textSecondary,
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        key: DevicePairingPanel.statusBadgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Color(_palette.surfaceRaised),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: Color(color)),
        ),
        child: Text(
          _s.translateOverviewStatus(label),
          style: TextStyle(
            color: Color(color),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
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
            _buildOverviewStatusBadge(snapshot, diagnostics),
            Directionality(
              key: const Key('x54_device_pairing_technical_ltr'),
              textDirection: TextDirection.ltr,
              child: Text(
                'directRtc=false · LAN/relay',
                style: TextStyle(
                  color: Color(_palette.textSecondary),
                  fontSize: 11,
                ),
              ),
            ),
            _buildStatusBadge(snapshot, diagnostics),
            MergeSemantics(
              child: Semantics(
                button: true,
                selected: _copied,
                child: OutlinedButton.icon(
                  key: DevicePairingPanel.copySummaryKey,
                  onPressed: () => _copySummary(snapshot, diagnostics),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                    backgroundColor: Color(_palette.surface),
                    foregroundColor: Color(_palette.textPrimary),
                    side: BorderSide(
                      color: Color(_palette.hairline),
                    ),
                  ),
                  icon: const Icon(Icons.copy, size: 16),
                  label: Text(_s.copySummary),
                ),
              ),
            ),
            if (_copied)
              Semantics(
                liveRegion: true,
                child: Container(
                  key: DevicePairingPanel.copiedBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Color(_palette.surface),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: Color(_palette.statusOk),
                    ),
                  ),
                  child: Text(
                    _s.copiedSummary,
                    style: TextStyle(
                      color: Color(_palette.statusOk),
                      fontSize: 12,
                    ),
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
              key: DevicePairingPanel.sectionAllKey,
              label: _s.sectionAll,
              value: _PairingSectionFilter.all,
            ),
            _buildSectionChip(
              key: DevicePairingPanel.sectionComputeKey,
              label: _s.sectionCompute,
              value: _PairingSectionFilter.compute,
            ),
            _buildSectionChip(
              key: DevicePairingPanel.sectionHandoffKey,
              label: _s.sectionHandoff,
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
        ? _s.subtitleWeb
        : (widget.nativePeerPanel == null
              ? _s.subtitleMissingNative
              : _s.subtitleMountedNative);

    return Material(
      color: Color(_palette.surfaceRaised),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(_palette.hairline)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHonestyTile)
              ListTile(
                key: DevicePairingPanel.panelTileKey,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.devices_other,
                  color: Color(_palette.textPrimary),
                ),
                title: Text(
                  _s.panelTitle,
                  style: TextStyle(color: Color(_palette.textPrimary)),
                ),
                subtitle: Text(
                  subtitleText,
                  style: TextStyle(
                    color: Color(_palette.textSecondary),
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
              clipBehavior: Clip.antiAlias,
              color: Color(_palette.surfaceRaised),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                side: BorderSide(
                  color: Color(_palette.hairline),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _s.handoffEmptyNotice,
                  style: TextStyle(
                    color: Color(_palette.textSecondary),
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
