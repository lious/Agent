import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_workload_partition_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

List<ComputePeerCapabilityProfile> _samplePeers() =>
    const <ComputePeerCapabilityProfile>[
      ComputePeerCapabilityProfile(
        peerId: 'peer-lgpl-gpu',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: false,
        activeJobs: 0,
        maxConcurrentJobs: 2,
      ),
      ComputePeerCapabilityProfile(
        peerId: 'peer-gpl-blocked',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: true,
        activeJobs: 0,
        maxConcurrentJobs: 2,
      ),
    ];

ComputeWorkloadPartitionRequest _sampleRequest({
  String workloadId = 'wl-timeline-01',
  ComputeWorkloadKind kind = ComputeWorkloadKind.proxyTranscode,
  int totalDurationUs = 12000000,
  int targetChunkDurationUs = 4000000,
  int minChunkDurationUs = 1000000,
  int maxChunks = 16,
}) {
  return ComputeWorkloadPartitionRequest(
    workloadId: workloadId,
    kind: kind,
    totalDurationUs: totalDurationUs,
    targetChunkDurationUs: targetChunkDurationUs,
    minChunkDurationUs: minChunkDurationUs,
    maxChunks: maxChunks,
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 960, child: child),
      ),
    ),
  );
}

void main() {
  group('CrossDeviceWorkloadPartitionStrip (P0 UI Batch 12 TDD)', () {
    testWidgets(
      'T1: switches ComputeWorkloadKind & ComputeSessionRole inline, routes LGPL peer offload vs GPL skip vs standalone full localFallback',
      (WidgetTester tester) async {
        ComputeWorkloadPartitionPlan? latestPlan;

        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-xd10-01',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(),
              peers: _samplePeers(),
              onPlanUpdated: (ComputeWorkloadPartitionPlan plan) {
                latestPlan = plan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(latestPlan, isNotNull);
        expect(latestPlan!.directRtcAvailable, isFalse);
        expect(latestPlan!.verifiedOnLinuxOnly, isTrue);
        expect(latestPlan!.chunks.length, 3);
        expect(latestPlan!.peerOffloadChunkCount, 2);
        expect(latestPlan!.localFallbackChunkCount, 1);
        expect(
          latestPlan!.chunks.every(
            (ComputeWorkloadChunkAssignment c) =>
                c.decision.selectedPeerId != 'peer-gpl-blocked',
          ),
          isTrue,
        );

        expect(find.textContaining('studio.computeWorkloadPartition.v1'), findsOneWidget);
        expect(find.textContaining('peer-lgpl-gpu'), findsWidgets);
        expect(find.textContaining('localFallback'), findsWidgets);

        // Switch workload kind inline to audioWaveform.
        await tester.tap(
          find.byKey(const Key('xd10_partition_kind_audioWaveform')),
        );
        await tester.pumpAndSettle();
        expect(latestPlan!.kind, ComputeWorkloadKind.audioWaveform);

        // Switch role inline to standalone -> all chunks must fall back locally.
        await tester.tap(
          find.byKey(const Key('xd10_partition_role_standalone')),
        );
        await tester.pumpAndSettle();
        expect(latestPlan!.localRole, ComputeSessionRole.standalone);
        expect(latestPlan!.peerOffloadChunkCount, 0);
        expect(latestPlan!.localFallbackChunkCount, 3);

        // Re-plan button triggers fresh plan callback.
        await tester.tap(find.byKey(const Key('xd10_partition_replan_button')));
        await tester.pumpAndSettle();
        expect(latestPlan!.localRole, ComputeSessionRole.standalone);
      },
    );

    testWidgets(
      'T2: fail-closed inline error block catches invalid sessionId, duration, min>target, and maxChunks<=0',
      (WidgetTester tester) async {
        String? capturedError;

        // Blank sessionId
        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: '   ',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(),
              peers: _samplePeers(),
              onPlanningError: (String err) => capturedError = err,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(capturedError, isNotNull);
        expect(find.byKey(const Key('xd10_partition_error_block')), findsOneWidget);
        expect(find.textContaining('sessionId'), findsOneWidget);

        // minChunkDurationUs > targetChunkDurationUs
        capturedError = null;
        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-xd10-02',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(
                targetChunkDurationUs: 2000000,
                minChunkDurationUs: 3000000,
              ),
              peers: _samplePeers(),
              onPlanningError: (String err) => capturedError = err,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(capturedError, isNotNull);
        expect(find.byKey(const Key('xd10_partition_error_block')), findsOneWidget);
        expect(find.textContaining('minChunkDurationUs'), findsOneWidget);

        // maxChunks <= 0
        capturedError = null;
        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-xd10-03',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(maxChunks: 0),
              peers: _samplePeers(),
              onPlanningError: (String err) => capturedError = err,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(capturedError, isNotNull);
        expect(find.byKey(const Key('xd10_partition_error_block')), findsOneWidget);
        expect(find.textContaining('maxChunks'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: permanent honesty banner (directRtcAvailable: false, verifiedOnLinuxOnly: true), zero direct-RTC toggle, >=48x48dp touch targets, and zero modal dialogs',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-xd10-01',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(),
              peers: _samplePeers(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('xd10_partition_honesty_banner')), findsOneWidget);
        expect(find.textContaining('directRtcAvailable: false'), findsOneWidget);
        expect(find.textContaining('verifiedOnLinuxOnly: true'), findsOneWidget);

        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);

        const List<Key> interactiveKeys = <Key>[
          Key('xd10_partition_kind_proxyTranscode'),
          Key('xd10_partition_kind_renderSegment'),
          Key('xd10_partition_kind_audioWaveform'),
          Key('xd10_partition_role_coordinator'),
          Key('xd10_partition_role_worker'),
          Key('xd10_partition_role_standalone'),
          Key('xd10_partition_replan_button'),
        ];
        for (final Key key in interactiveKeys) {
          final Size size = tester.getSize(find.byKey(key));
          expect(size.width, greaterThanOrEqualTo(48.0), reason: '$key width');
          expect(size.height, greaterThanOrEqualTo(48.0), reason: '$key height');
        }
      },
    );
  });
}
