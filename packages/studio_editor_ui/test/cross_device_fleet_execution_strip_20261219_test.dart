import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_executor.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_remote_receiver.dart';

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

ComputeSessionDiagnosticsFleetSummary _healthySummary() {
  final pA = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-alpha',
    sequenceNumber: 7,
    emittedAtMs: 98500,
    snapshotDigest: 'aaaaaaaaaaaa11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-exec-other',
    peers: <ComputePeerDiagnosticsSummary>[pA],
    acceptedEnvelopeCount: 2,
    rejectedEnvelopeCount: 0,
    receiverClosed: false,
    nowMs: 100000,
  );
}

(
  ComputeSessionDiagnosticsFleetSummary,
  ComputeSessionFleetRemediationPlan,
  ComputeSessionFleetRemediationExecutionReport,
) _buildFullExecutionBundle({bool allowAutoEvictStale = false}) {
  final receiver = ComputeSessionDiagnosticsRemoteReceiver(
    sessionId: 'sess-exec-1',
  );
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
  final pClockSkew = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-gamma',
    sequenceNumber: 3,
    emittedAtMs: 105000,
    snapshotDigest: 'dddddddddddd11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final summary = ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-exec-1',
    peers: <ComputePeerDiagnosticsSummary>[pClockSkew, pViolator, pStale],
    acceptedEnvelopeCount: 6,
    rejectedEnvelopeCount: 2,
    receiverClosed: true,
    nowMs: 100000,
  );
  final plan =
      const ComputeSessionDiagnosticsFleetRemediationPlanner().plan(summary);
  final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
  final report = executor.execute(
    plan: plan,
    receiver: receiver,
    executedAtMs: 100500,
    allowAutoEvictStale: allowAutoEvictStale,
  );
  return (summary, plan, report);
}

void main() {
  testWidgets(
    'T1: all-null stays empty; execution report renders summary counts, reportDigest prefix, requiresRebuild badge, and honesty locks across 390x844 and 1280x800',
    (tester) async {
      final (summary, plan, report) = _buildFullExecutionBundle();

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
          find.byKey(CrossDeviceFleetDiagnosticsStrip.executionSectionKey),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: summary,
              remediationPlan: plan,
              executionReport: report,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.executionSectionKey),
          findsOneWidget,
        );
        expect(find.text('需要重建会话接收器'), findsOneWidget);
        expect(find.text('已执行: ${report.appliedCount}'), findsOneWidget);
        expect(find.text('已跳过: ${report.skippedCount}'), findsOneWidget);
        expect(find.text('已延后: ${report.deferredCount}'), findsOneWidget);
        expect(find.text('仅建议: ${report.advisoryCount}'), findsOneWidget);
        expect(find.text('需重建: ${report.requiresRebuildCount}'), findsOneWidget);
        expect(find.text('自动驱逐过期: 关闭'), findsOneWidget);
        expect(
          find.textContaining(report.reportDigest.substring(0, 12)),
          findsOneWidget,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
        expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'T2: preserves deterministic record order, >=48dp expand & outcome filters, quarantined peer list and >=48dp onReleaseQuarantine callback',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (summary, plan, report) = _buildFullExecutionBundle();
      final released = <String>[];

      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: summary,
            remediationPlan: plan,
            executionReport: report,
            onReleaseQuarantine: released.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Quarantined peer + release button >= 48dp
      expect(find.text('已隔离'), findsOneWidget);
      final releaseText = find.text('解除隔离');
      expect(releaseText, findsOneWidget);
      final releaseInkWell = find.ancestor(
        of: releaseText,
        matching: find.byType(InkWell),
      );
      expect(
        tester.getSize(releaseInkWell).height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );
      await tester.tap(releaseText);
      await tester.pumpAndSettle();
      expect(released, const <String>['peer-alpha']);

      // Expand execution records
      final toggleFinder = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.executionToggleKey,
      );
      expect(
        tester.getSize(toggleFinder).height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      // Deterministic order:
      // 1. rebuildReceiver -> 需重建接收器
      // 2. quarantinePolicyViolator -> 已执行
      // 3. evictOrProbeStalePeer -> 已延后 (allowAutoEvictStale: false)
      // 4. resyncPeerClock -> 仅建议
      final yRebuild = tester.getTopLeft(find.text('需重建接收器')).dy;
      final yApplied = tester.getTopLeft(find.text('已执行')).dy;
      final yDeferred = tester.getTopLeft(find.text('已延后')).dy;
      final yAdvisory = tester.getTopLeft(find.text('仅建议')).dy;
      expect(yRebuild, lessThan(yApplied));
      expect(yApplied, lessThan(yDeferred));
      expect(yDeferred, lessThan(yAdvisory));

      // Outcome filters >= 48dp
      final appliedFilter = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.executionFilterAppliedKey,
      );
      final pendingFilter = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.executionFilterPendingKey,
      );
      expect(
        tester.getSize(appliedFilter).height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );
      expect(
        tester.getSize(pendingFilter).height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );

      await tester.tap(appliedFilter);
      await tester.pumpAndSettle();
      expect(find.text('已执行'), findsOneWidget);
      expect(find.text('需重建接收器'), findsNothing);
      expect(find.text('已延后'), findsNothing);
      expect(find.text('仅建议'), findsNothing);

      await tester.tap(pendingFilter);
      await tester.pumpAndSettle();
      expect(find.text('需重建接收器'), findsOneWidget);
      expect(find.text('已延后'), findsOneWidget);
      expect(find.text('仅建议'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: standalone executionReport renders 仅执行报告视图 and flags both plan and summary digest mismatches fail-closed',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final (_, _, report) = _buildFullExecutionBundle();

      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: null,
            executionReport: report,
            initiallyExecutionExpanded: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(CrossDeviceFleetDiagnosticsStrip.executionSectionKey),
        findsOneWidget,
      );
      expect(find.text('仅执行报告视图'), findsOneWidget);
      expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final otherSummary = _healthySummary();
      final otherPlan = const ComputeSessionDiagnosticsFleetRemediationPlanner()
          .plan(otherSummary);
      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: otherSummary,
            remediationPlan: otherPlan,
            executionReport: report,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('计划摘要不匹配（非当前处置计划）'), findsOneWidget);
      expect(find.text('摘要不匹配（非当前车队快照）'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: CrossDeviceDispatchDiagnosticsDock mounts standalone fleetExecutionReport while keeping supportedStripCount == 11',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      expect(CrossDeviceDispatchDiagnosticsDock.supportedStripCount, 11);

      final (_, _, report) = _buildFullExecutionBundle();
      await tester.pumpWidget(
        _wrap(
          CrossDeviceDispatchDiagnosticsDock(
            sessionId: 'sess-dock-exec',
            localRole: ComputeSessionRole.standalone,
            connectedPeerCount: 2,
            initiallyExpanded: true,
            data: CrossDeviceDiagnosticsData(
              initialRole: ComputeSessionRole.standalone,
              fleetExecutionReport: report,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CrossDeviceFleetDiagnosticsStrip.stripKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CrossDeviceFleetDiagnosticsStrip.executionSectionKey),
        findsOneWidget,
      );
      expect(find.text('需要重建会话接收器'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
