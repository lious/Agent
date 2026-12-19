import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_wire_codec.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_executor.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_remote_receiver.dart';
import 'package:studio_peer_ui/compute_session_fleet_remediation_coordinator_bridge.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: child,
      ),
    ),
  );
}

ComputePeerCapabilityProfile _makePeer(
  String peerId, {
  bool online = true,
  int maxConcurrentJobs = 1,
}) {
  return ComputePeerCapabilityProfile(
    peerId: peerId,
    online: online,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: false,
    activeJobs: 0,
    maxConcurrentJobs: maxConcurrentJobs,
    realDeviceVerified: false,
  );
}

ComputeJobRequirement _makeJob(String jobId) {
  return ComputeJobRequirement(
    jobId: jobId,
    preferHardwareLane: true,
    allowCpuFallback: true,
  );
}

(
  ComputeSessionDiagnosticsFleetSummary,
  ComputeSessionFleetRemediationPlan,
  ComputeSessionFleetRemediationExecutionReport,
  ComputeSessionFleetCoordinatorSyncReport,
) _buildFullSyncBundle({
  String sessionId = 'sess-sync-1',
  bool receiverClosed = true,
}) {
  final coordinator = ComputeSessionCoordinator(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    initialPeers: <ComputePeerCapabilityProfile>[
      _makePeer('peer-alpha', maxConcurrentJobs: 1),
      _makePeer('peer-beta', maxConcurrentJobs: 1),
      _makePeer('peer-delta', maxConcurrentJobs: 1),
      _makePeer('peer-offline', online: false, maxConcurrentJobs: 1),
    ],
  );

  // Submit 2 jobs: job-1 -> peer-alpha, job-2 -> peer-beta.
  // When both peer-alpha and peer-beta go offline, peer-delta takes 1 job
  // (rebalanced) and the 2nd job falls back to local.
  coordinator.submitJobs(<ComputeJobRequirement>[
    _makeJob('job-1'),
    _makeJob('job-2'),
  ]);

  final receiver = ComputeSessionDiagnosticsRemoteReceiver(
    sessionId: sessionId,
  );
  for (final peerId in const <String>[
    'peer-alpha',
    'peer-beta',
    'peer-offline',
    'peer-unregistered',
  ]) {
    final wireCoord = ComputeSessionCoordinator(
      sessionId: sessionId,
      localRole: ComputeSessionRole.coordinator,
      initialPeers: <ComputePeerCapabilityProfile>[_makePeer(peerId)],
    );
    final snap = ComputeSessionDiagnosticsAdapter.project(
      coordinator: wireCoord,
      telemetry: const ComputeSessionTelemetryInputs(snapshotAtMs: 60000),
    );
    final env = ComputeSessionDiagnosticsWireCodec.encode(
      snapshot: snap,
      senderPeerId: peerId,
      sequenceNumber: 1,
      emittedAtMs: 60000,
    );
    receiver.ingestWireMap(
      Map<String, Object?>.from(jsonDecode(jsonEncode(env.toJson())) as Map),
    );
  }
  final pViolator = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-alpha',
    sequenceNumber: 5,
    emittedAtMs: 99000,
    snapshotDigest: 'eeeeeeeeeeee11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': true},
    nowMs: 100000,
  );
  final pStale = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-beta',
    sequenceNumber: 4,
    emittedAtMs: 70000,
    snapshotDigest: 'cccccccccccc11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final pOfflineStale = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-offline',
    sequenceNumber: 2,
    emittedAtMs: 65000,
    snapshotDigest: 'bbbbbbbbbbbb11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final pUnknownStale = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-unregistered',
    sequenceNumber: 1,
    emittedAtMs: 60000,
    snapshotDigest: 'aaaaaaaaaaaa11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );

  final summary = ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: sessionId,
    peers: <ComputePeerDiagnosticsSummary>[
      pUnknownStale,
      pViolator,
      pOfflineStale,
      pStale,
    ],
    acceptedEnvelopeCount: 8,
    rejectedEnvelopeCount: 1,
    receiverClosed: receiverClosed,
    nowMs: 100000,
  );
  final plan =
      const ComputeSessionDiagnosticsFleetRemediationPlanner().plan(summary);
  final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
  final report = executor.execute(
    plan: plan,
    receiver: receiver,
    executedAtMs: 100500,
    allowAutoEvictStale: true,
  );
  final syncReport =
      ComputeSessionFleetRemediationCoordinatorBridge.applyExecutionReport(
    report: report,
    coordinator: coordinator,
    appliedAtMs: 100900,
  );
  return (summary, plan, report, syncReport);
}

void main() {
  testWidgets(
    'T1: all-null stays empty; full sync bundle renders summary counts, syncDigest prefix, sessionRebuildRequired badge, and honesty locks across 390x844 and 1280x800',
    (tester) async {
      final (summary, plan, report, syncReport) = _buildFullSyncBundle();

      for (final size in const <Size>[Size(390, 844), Size(1280, 800)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(const CrossDeviceFleetDiagnosticsStrip(summary: null)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(WorkbenchStateView), findsOneWidget);
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.syncSectionKey),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: summary,
              remediationPlan: plan,
              executionReport: report,
              coordinatorSyncReport: syncReport,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.syncSectionKey),
          findsOneWidget,
        );
        expect(find.text('调度会话需重建（未静默清空）'), findsOneWidget);
        expect(
          find.text('新下线: ${syncReport.offlinedPeerCount}'),
          findsOneWidget,
        );
        expect(
          find.text('已离线: ${syncReport.alreadyOfflinePeerCount}'),
          findsOneWidget,
        );
        expect(
          find.text('未注册: ${syncReport.unknownPeerCount}'),
          findsOneWidget,
        );
        expect(
          find.text('重平衡作业: ${syncReport.totalRebalancedJobCount}'),
          findsOneWidget,
        );
        expect(
          find.text('本地回退: ${syncReport.totalLocalFallbackJobCount}'),
          findsOneWidget,
        );
        expect(
          find.text('同步摘要 ${syncReport.syncDigest.substring(0, 12)}'),
          findsOneWidget,
        );
        expect(find.textContaining('生效隔离节点'), findsOneWidget);
        expect(find.textContaining('peer-alpha'), findsWidgets);
        expect(
          find.text(CrossDeviceFleetDiagnosticsStrip.directRtcLockLabel),
          findsOneWidget,
        );
        expect(
          find.text(CrossDeviceFleetDiagnosticsStrip.linuxScopeLockLabel),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'T2: deterministic record ordering, >=48x48dp toggle & filters, trigger/outcome labels, and >=48x48dp onInspectJob callback',
    (tester) async {
      final (summary, plan, report, syncReport) = _buildFullSyncBundle();
      final inspectedJobs = <String>[];

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: summary,
            remediationPlan: plan,
            executionReport: report,
            coordinatorSyncReport: syncReport,
            onInspectJob: inspectedJobs.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final toggleFinder = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.syncToggleKey,
      );
      expect(toggleFinder, findsOneWidget);
      final toggleSize = tester.getSize(toggleFinder);
      expect(toggleSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(
        toggleSize.height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );

      await tester.ensureVisible(toggleFinder);
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      // Verify deterministic ordering of peer records matches syncReport.records.
      final firstPeerY = tester
          .getTopLeft(
            find.byKey(
              Key('cross-device-fleet-sync-record-${syncReport.records[0].peerId}'),
            ),
          )
          .dy;
      final secondPeerY = tester
          .getTopLeft(
            find.byKey(
              Key('cross-device-fleet-sync-record-${syncReport.records[1].peerId}'),
            ),
          )
          .dy;
      expect(firstPeerY, lessThan(secondPeerY));

      // Trigger & outcome labels.
      expect(find.text('隔离触发'), findsWidgets);
      expect(find.text('过期驱逐'), findsWidgets);
      expect(find.text('已下线并重平衡'), findsWidgets);
      expect(find.text('原本已离线'), findsWidgets);
      expect(find.text('调度器未登记'), findsWidgets);

      // Filter buttons meet >= 48x48dp touch target.
      for (final key in const <Key>[
        CrossDeviceFleetDiagnosticsStrip.syncFilterAllKey,
        CrossDeviceFleetDiagnosticsStrip.syncFilterRebalancedKey,
        CrossDeviceFleetDiagnosticsStrip.syncFilterFallbackKey,
      ]) {
        final f = find.byKey(key);
        expect(f, findsOneWidget);
        final sz = tester.getSize(f);
        expect(sz.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(sz.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      }

      // Filter: rebalanced only.
      final rebalancedFilter = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.syncFilterRebalancedKey,
      );
      await tester.ensureVisible(rebalancedFilter);
      await tester.tap(rebalancedFilter);
      await tester.pumpAndSettle();
      expect(find.text('原本已离线'), findsNothing);
      expect(find.text('调度器未登记'), findsNothing);

      // Filter: fallback only.
      final fallbackFilter = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.syncFilterFallbackKey,
      );
      await tester.ensureVisible(fallbackFilter);
      await tester.tap(fallbackFilter);
      await tester.pumpAndSettle();
      expect(find.text('原本已离线'), findsNothing);

      // Switch back to all and tap an inspect-job button.
      final allFilter = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.syncFilterAllKey,
      );
      await tester.ensureVisible(allFilter);
      await tester.tap(allFilter);
      await tester.pumpAndSettle();

      final jobButton = find.byKey(
        const Key('cross-device-fleet-sync-inspect-job-job-1'),
      );
      expect(jobButton, findsOneWidget);
      final jobBtnSize = tester.getSize(jobButton);
      expect(jobBtnSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(
        jobBtnSize.height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );
      await tester.ensureVisible(jobButton);
      await tester.tap(jobButton);
      await tester.pumpAndSettle();
      expect(inspectedJobs, <String>['job-1']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: standalone coordinatorSyncReport renders standalone badge; triple digest mismatches show fail-closed warnings',
    (tester) async {
      final (_, _, _, syncReport) = _buildFullSyncBundle(
        sessionId: 'sess-sync-a',
      );
      final (otherSummary, otherPlan, otherReport, _) = _buildFullSyncBundle(
        sessionId: 'sess-sync-b',
        receiverClosed: false,
      );

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Standalone coordinatorSyncReport view.
      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: null,
            coordinatorSyncReport: syncReport,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WorkbenchStateView), findsNothing);
      expect(find.text('仅调度同步视图'), findsOneWidget);
      expect(
        find.text(CrossDeviceFleetDiagnosticsStrip.directRtcLockLabel),
        findsOneWidget,
      );
      expect(
        find.text(CrossDeviceFleetDiagnosticsStrip.linuxScopeLockLabel),
        findsOneWidget,
      );

      // Triple digest mismatch against another session's summary/plan/report.
      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: otherSummary,
            remediationPlan: otherPlan,
            executionReport: otherReport,
            coordinatorSyncReport: syncReport,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('执行报告摘要不匹配（非当前执行报告）'), findsOneWidget);
      expect(find.text('计划摘要不匹配（非当前处置计划）'), findsOneWidget);
      expect(find.text('摘要不匹配（非当前车队快照）'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: CrossDeviceDispatchDiagnosticsDock mounts strip when only fleetCoordinatorSyncReport is supplied and keeps supportedStripCount == 11',
    (tester) async {
      final (_, _, _, syncReport) = _buildFullSyncBundle();

      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      expect(CrossDeviceDispatchDiagnosticsDock.supportedStripCount, 11);

      final data = CrossDeviceDiagnosticsData(
        initialRole: ComputeSessionRole.coordinator,
        fleetCoordinatorSyncReport: syncReport,
      );
      expect(data.hasAnyArtifact, isTrue);

      await tester.pumpWidget(
        _wrap(
          CrossDeviceDispatchDiagnosticsDock(
            sessionId: 'sess-sync-1',
            localRole: ComputeSessionRole.coordinator,
            connectedPeerCount: 1,
            data: data,
            initiallyExpanded: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CrossDeviceFleetDiagnosticsStrip), findsOneWidget);
      expect(
        find.byKey(CrossDeviceFleetDiagnosticsStrip.syncSectionKey),
        findsOneWidget,
      );
      expect(find.text('仅调度同步视图'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
