/// Settings-center device pairing entry. Native builds mount PeerPanel;
/// Web builds mount WebPeerPanel (or equivalent) plus RTC-blocked honesty,
/// alongside the read-only XD10 compute scheduling status card.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart' as peer_compute;
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';

class DevicePairingPanel extends StatelessWidget {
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
  final ValueListenable<ComputeSessionScheduleSnapshot>? computeScheduleListenable;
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

  @override
  Widget build(BuildContext context) {
    Widget buildDock(
      ComputeSessionScheduleSnapshot snapshot,
      ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot,
    ) {
      if (crossDeviceLiveBundleListenable != null) {
        return CrossDeviceDispatchDiagnosticsDock(
          sessionId: snapshot.sessionId,
          localRole: snapshot.localRole,
          connectedPeerCount: snapshot.connectedPeerCount,
          data: crossDeviceDiagnostics,
          diagnosticsSnapshot: diagnosticsSnapshot,
          bundleListenable: crossDeviceLiveBundleListenable,
          onResetLiveTelemetry: onResetCrossDeviceLiveTelemetry,
        );
      }
      if (crossDeviceDiagnostics != null ||
          crossDeviceDiagnosticsListenable == null) {
        return CrossDeviceDispatchDiagnosticsDock(
          sessionId: snapshot.sessionId,
          localRole: snapshot.localRole,
          connectedPeerCount: snapshot.connectedPeerCount,
          data: crossDeviceDiagnostics,
          diagnosticsSnapshot: diagnosticsSnapshot,
        );
      }
      return ValueListenableBuilder<CrossDeviceDiagnosticsData?>(
        valueListenable: crossDeviceDiagnosticsListenable!,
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

    Widget buildCard(
      ComputeSessionScheduleSnapshot snapshot,
      ComputeLiveDiagnosticsState? diagnostics,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ComputeScheduleStatusCard(
          snapshot: snapshot,
          liveDiagnostics: diagnostics,
          onClearLiveError: onClearComputeLiveError,
          onManualRefresh: onRefreshComputeSchedule,
        ),
        if (computeDiagnosticsSnapshot != null)
          buildDock(snapshot, computeDiagnosticsSnapshot)
        else if (computeDiagnosticsListenable != null)
          ValueListenableBuilder<ComputeSessionDiagnosticsSnapshot>(
            valueListenable: computeDiagnosticsListenable!,
            builder: (context, diagSnapshot, _) =>
                buildDock(snapshot, diagSnapshot),
          )
        else
          buildDock(snapshot, null),
      ],
    );

    Widget wrapWithDiagnostics(ComputeSessionScheduleSnapshot snapshot) {
      if (computeLiveDiagnosticsListenable == null) {
        return buildCard(snapshot, null);
      }
      return ValueListenableBuilder<ComputeLiveDiagnosticsState>(
        valueListenable: computeLiveDiagnosticsListenable!,
        builder: (context, diagnostics, _) => buildCard(snapshot, diagnostics),
      );
    }

    final Widget scheduleCard;
    if (computeSchedule != null) {
      scheduleCard = wrapWithDiagnostics(computeSchedule!);
    } else if (computeScheduleListenable != null) {
      scheduleCard = ValueListenableBuilder<ComputeSessionScheduleSnapshot>(
        valueListenable: computeScheduleListenable!,
        builder: (context, snapshot, _) => wrapWithDiagnostics(snapshot),
      );
    } else if (computeCoordinator != null) {
      scheduleCard = wrapWithDiagnostics(
        computeCoordinator!.toScheduleSnapshot(),
      );
    } else {
      scheduleCard = wrapWithDiagnostics(defaultStandaloneSnapshot());
    }
    final honesty = ListTile(
      key: const Key('device-pairing-panel'),
      leading: const Icon(Icons.devices_other),
      title: const Text('设备配对'),
      subtitle: Text(
        isWeb
            ? 'Web：可展示邀请码与手动地址；直接 RTC 当前不可用，跨设备 Web 参与标为受阻。口令不能单独发起。'
            : (nativePeerPanel == null
                ? '原生配对面板未注入；请从应用宿主提供 PeerPanel。'
                : '已挂载本机 PeerPanel；口令不能单独发起。'),
      ),
    );
    if (nativePeerPanel == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          honesty,
          scheduleCard,
          if (projectHandoffPanel != null) ...[
            const SizedBox(height: 8),
            projectHandoffPanel!,
          ],
        ],
      );
    }
    // Hosted inside a SingleChildScrollView — do not use Expanded.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isWeb) honesty,
        KeyedSubtree(
          key: const Key('device-pairing-native-host'),
          child: nativePeerPanel!,
        ),
        scheduleCard,
        if (projectHandoffPanel != null) ...[
          const SizedBox(height: 8),
          projectHandoffPanel!,
        ],
      ],
    );
  }
}
