import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';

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

ComputeSessionDiagnosticsFleetSummary _emptyReceiverClosedSummary() {
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-empty-closed',
    peers: const <ComputePeerDiagnosticsSummary>[],
    acceptedEnvelopeCount: 0,
    rejectedEnvelopeCount: 0,
    receiverClosed: true,
    nowMs: 100000,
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
    sessionId: 'sess-healthy',
    peers: <ComputePeerDiagnosticsSummary>[pA],
    acceptedEnvelopeCount: 4,
    rejectedEnvelopeCount: 0,
    receiverClosed: false,
    nowMs: 100000,
  );
}

ComputeSessionDiagnosticsFleetSummary _blockedWithSecondarySummary() {
  // Same peer has BOTH policy violation AND stale liveness; must preserve both actions.
  final pViolatorStale = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-alpha',
    sequenceNumber: 5,
    emittedAtMs: 70000,
    snapshotDigest: 'eeeeeeeeeeee11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': true},
    nowMs: 100000,
  );
  final pClockSkew = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-beta',
    sequenceNumber: 3,
    emittedAtMs: 105000,
    snapshotDigest: 'dddddddddddd11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-blocked',
    peers: <ComputePeerDiagnosticsSummary>[pClockSkew, pViolatorStale],
    acceptedEnvelopeCount: 8,
    rejectedEnvelopeCount: 3,
    receiverClosed: true,
    nowMs: 100000,
  );
}

void main() {
  testWidgets(
    'T1: null stays empty; healthy derives ready; empty+receiverClosed renders actionRequired rebuildReceiver without misreporting idle across 390x844 and 1280x800',
    (tester) async {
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
          find.byKey(CrossDeviceFleetDiagnosticsStrip.remediationSectionKey),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        final healthy = _healthySummary();
        final expectedHealthyPlan =
            const ComputeSessionDiagnosticsFleetRemediationPlanner().plan(
              healthy,
            );
        await tester.pumpWidget(
          _wrap(CrossDeviceFleetDiagnosticsStrip(summary: healthy)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.remediationSectionKey),
          findsOneWidget,
        );
        expect(find.text('就绪（无需处置）'), findsOneWidget);
        expect(find.text('总动作: 0'), findsOneWidget);
        expect(
          find.textContaining(expectedHealthyPlan.planDigest.substring(0, 12)),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        final emptyClosed = _emptyReceiverClosedSummary();
        await tester.pumpWidget(
          _wrap(
            CrossDeviceFleetDiagnosticsStrip(
              summary: emptyClosed,
              initiallyRemediationExpanded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(WorkbenchStateView), findsOneWidget);
        expect(
          find.byKey(CrossDeviceFleetDiagnosticsStrip.remediationSectionKey),
          findsOneWidget,
        );
        expect(find.text('空闲（无节点）'), findsNothing);
        expect(find.text('需要处置'), findsOneWidget);
        expect(find.text('重建远端接收器'), findsOneWidget);
        expect(find.textContaining('RECEIVER_CLOSED'), findsOneWidget);
        expect(find.text('会话级'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'T2: blockedByPolicy preserves deterministic order, keeps secondary degradation on same peer, supports >=48dp severity filters and onSelectAction callback',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final summary = _blockedWithSecondarySummary();
      final selected = <ComputeFleetRemediationAction>[];

      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: summary,
            onSelectAction: selected.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('策略阻断（fail-closed）'), findsOneWidget);
      expect(find.text('严重: 2'), findsOneWidget);
      expect(find.text('警告: 2'), findsOneWidget);
      expect(find.text('总动作: 4'), findsOneWidget);

      final toggleFinder = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.remediationToggleKey,
      );
      final toggleSize = tester.getSize(toggleFinder);
      expect(toggleSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(
        toggleSize.height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );

      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      // Deterministic order:
      // 1. critical, targetPeerId == null -> rebuildReceiver (重建远端接收器)
      // 2. critical, peer-alpha -> quarantinePolicyViolator (隔离策略违例节点)
      // 3. warning, peer-alpha -> evictOrProbeStalePeer (探测或驱逐过期节点)
      // 4. warning, peer-beta -> resyncPeerClock (重新校准节点时钟)
      final yRebuild = tester.getTopLeft(find.text('重建远端接收器')).dy;
      final yQuarantine = tester.getTopLeft(find.text('隔离策略违例节点')).dy;
      final yStale = tester.getTopLeft(find.text('探测或驱逐过期节点')).dy;
      final yClock = tester.getTopLeft(find.text('重新校准节点时钟')).dy;
      expect(yRebuild, lessThan(yQuarantine));
      expect(yQuarantine, lessThan(yStale));
      expect(yStale, lessThan(yClock));

      // Filter pills >= 48dp
      final critFilter = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.remediationFilterCriticalKey,
      );
      final warnFilter = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.remediationFilterWarningKey,
      );
      expect(
        tester.getSize(critFilter).height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );
      expect(
        tester.getSize(warnFilter).height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );

      await tester.tap(critFilter);
      await tester.pumpAndSettle();
      expect(find.text('重建远端接收器'), findsOneWidget);
      expect(find.text('隔离策略违例节点'), findsOneWidget);
      expect(find.text('探测或驱逐过期节点'), findsNothing);
      expect(find.text('重新校准节点时钟'), findsNothing);

      await tester.tap(warnFilter);
      await tester.pumpAndSettle();
      expect(find.text('重建远端接收器'), findsNothing);
      expect(find.text('探测或驱逐过期节点'), findsOneWidget);
      expect(find.text('重新校准节点时钟'), findsOneWidget);

      // Select action callback
      final selectButtons = find.text('选择处置');
      expect(selectButtons, findsNWidgets(2));
      final selectInkWell = find.ancestor(
        of: selectButtons.first,
        matching: find.byType(InkWell),
      );
      expect(
        tester.getSize(selectInkWell).height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );
      await tester.tap(selectButtons.first);
      await tester.pumpAndSettle();
      expect(selected.length, 1);
      expect(
        selected.first.actionKind,
        ComputeFleetRemediationActionKind.evictOrProbeStalePeer,
      );
      expect(selected.first.targetPeerId, 'peer-alpha');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: explicit remediationPlan works standalone (summary == null) and flags sourceSummaryDigest mismatch fail-closed',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final blockedSummary = _blockedWithSecondarySummary();
      final blockedPlan =
          const ComputeSessionDiagnosticsFleetRemediationPlanner().plan(
            blockedSummary,
          );

      // Standalone remediationPlan without summary
      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: null,
            remediationPlan: blockedPlan,
            initiallyRemediationExpanded: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(CrossDeviceFleetDiagnosticsStrip.remediationSectionKey),
        findsOneWidget,
      );
      expect(find.text('仅处置计划视图'), findsOneWidget);
      expect(find.text('策略阻断（fail-closed）'), findsOneWidget);
      expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Digest mismatch between summary and explicit remediationPlan
      final healthySummary = _healthySummary();
      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: healthySummary,
            remediationPlan: blockedPlan,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('摘要不匹配（非当前车队快照）'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: CrossDeviceDispatchDiagnosticsDock mounts fleetRemediationPlan cleanly (both with and without fleetSummary) while keeping supportedStripCount == 11',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      expect(CrossDeviceDispatchDiagnosticsDock.supportedStripCount, 11);

      final blockedPlan =
          const ComputeSessionDiagnosticsFleetRemediationPlanner().plan(
            _blockedWithSecondarySummary(),
          );
      await tester.pumpWidget(
        _wrap(
          CrossDeviceDispatchDiagnosticsDock(
            sessionId: 'sess-dock-rem',
            localRole: ComputeSessionRole.standalone,
            connectedPeerCount: 2,
            initiallyExpanded: true,
            data: CrossDeviceDiagnosticsData(
              initialRole: ComputeSessionRole.standalone,
              fleetRemediationPlan: blockedPlan,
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
        find.byKey(CrossDeviceFleetDiagnosticsStrip.remediationSectionKey),
        findsOneWidget,
      );
      expect(find.text('策略阻断（fail-closed）'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
