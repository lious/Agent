import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';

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

ComputeSessionDiagnosticsFleetSummary _emptySummary() {
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-empty',
    peers: const <ComputePeerDiagnosticsSummary>[],
    acceptedEnvelopeCount: 0,
    rejectedEnvelopeCount: 0,
    receiverClosed: false,
    nowMs: 100000,
  );
}

ComputeSessionDiagnosticsFleetSummary _healthySummary() {
  final pB = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-beta',
    sequenceNumber: 4,
    emittedAtMs: 99000,
    snapshotDigest: 'bbbbbbbbbbbb11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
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
    peers: <ComputePeerDiagnosticsSummary>[pB, pA],
    acceptedEnvelopeCount: 11,
    rejectedEnvelopeCount: 0,
    receiverClosed: false,
    nowMs: 100000,
  );
}

ComputeSessionDiagnosticsFleetSummary _degradedSummary() {
  final pStale = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-stale',
    sequenceNumber: 2,
    emittedAtMs: 70000,
    snapshotDigest: 'cccccccccccc11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final pSkew = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-skew',
    sequenceNumber: 3,
    emittedAtMs: 105000,
    snapshotDigest: 'dddddddddddd11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final pViolation = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-violator',
    sequenceNumber: 5,
    emittedAtMs: 99500,
    snapshotDigest: 'eeeeeeeeeeee11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': true},
    nowMs: 100000,
  );
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-degraded',
    peers: <ComputePeerDiagnosticsSummary>[pViolation, pSkew, pStale],
    acceptedEnvelopeCount: 9,
    rejectedEnvelopeCount: 2,
    receiverClosed: true,
    nowMs: 100000,
  );
}

void main() {
  testWidgets(
    'T1: null and empty summaries render WorkbenchStateView.empty with non-dismissible honesty locks and zero overflow across 390x844 and 1280x800',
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
        expect(find.text('暂无多端车队诊断摘要'), findsOneWidget);
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
        expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _wrap(CrossDeviceFleetDiagnosticsStrip(summary: _emptySummary())),
        );
        await tester.pumpAndSettle();

        expect(find.byType(WorkbenchStateView), findsOneWidget);
        expect(find.text('暂无多端车队诊断摘要'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'T2: healthy fleet displays metrics, digest prefix, >=48dp inline expand/filter, sorted peer rows, and empty anomaly filter',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final summary = _healthySummary();
      await tester.pumpWidget(
        _wrap(CrossDeviceFleetDiagnosticsStrip(summary: summary)),
      );
      await tester.pumpAndSettle();

      expect(find.text('正常'), findsOneWidget);
      expect(find.textContaining('sess-healthy'), findsOneWidget);
      expect(
        find.textContaining(summary.summaryDigest.substring(0, 12)),
        findsOneWidget,
      );

      final toggle = find.byKey(CrossDeviceFleetDiagnosticsStrip.toggleKey);
      expect(toggle, findsOneWidget);
      final toggleSize = tester.getSize(toggle);
      expect(toggleSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(
        toggleSize.height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();

      final alphaPos = tester.getTopLeft(find.text('peer-alpha'));
      final betaPos = tester.getTopLeft(find.text('peer-beta'));
      expect(alphaPos.dy, lessThan(betaPos.dy));

      final anomalyFilter = find.byKey(
        CrossDeviceFleetDiagnosticsStrip.filterAnomalyKey,
      );
      expect(anomalyFilter, findsOneWidget);
      final filterSize = tester.getSize(anomalyFilter);
      expect(filterSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(
        filterSize.height,
        greaterThanOrEqualTo(EditingBayTokens.minTouch),
      );

      await tester.tap(anomalyFilter);
      await tester.pumpAndSettle();

      expect(find.text('当前筛选无异常节点'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: degraded fleet surfaces POLICY_VIOLATION, receiverClosed, stale/clockSkewed peers, and hard-locked directRtcAvailable false without modal',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final summary = _degradedSummary();
      await tester.pumpWidget(
        _wrap(
          CrossDeviceFleetDiagnosticsStrip(
            summary: summary,
            initiallyExpanded: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('降级'), findsOneWidget);
      expect(find.text('POLICY_VIOLATION'), findsWidgets);
      expect(find.text('接收器已关闭'), findsOneWidget);
      expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
      expect(find.text('peer-skew'), findsOneWidget);
      expect(find.text('peer-stale'), findsOneWidget);
      expect(find.text('peer-violator'), findsOneWidget);
      expect(find.text('时钟偏移'), findsOneWidget);
      expect(find.text('已过期'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: CrossDeviceDispatchDiagnosticsDock mounts CrossDeviceFleetDiagnosticsStrip when fleetSummary is provided',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final summary = _healthySummary();
      await tester.pumpWidget(
        _wrap(
          CrossDeviceDispatchDiagnosticsDock(
            sessionId: 'sess-healthy',
            localRole: ComputeSessionRole.standalone,
            connectedPeerCount: 2,
            initiallyExpanded: true,
            data: CrossDeviceDiagnosticsData(
              initialRole: ComputeSessionRole.standalone,
              fleetSummary: summary,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CrossDeviceFleetDiagnosticsStrip), findsOneWidget);
      expect(find.text('正常'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
