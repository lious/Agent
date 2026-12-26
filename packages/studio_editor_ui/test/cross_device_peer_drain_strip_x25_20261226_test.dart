import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_peer_drain_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_peer_drain_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputePeerCapabilityProfile _peer(
  String peerId, {
  bool online = true,
  bool acceptsRemoteJobs = true,
  bool gplBlocked = false,
  int maxConcurrentJobs = 2,
}) {
  return ComputePeerCapabilityProfile(
    peerId: peerId,
    online: online,
    acceptsRemoteJobs: acceptsRemoteJobs,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: gplBlocked,
    activeJobs: 0,
    maxConcurrentJobs: maxConcurrentJobs,
  );
}

({
  ComputeWorkloadPartitionPlan partitionPlan,
  ComputeWorkloadAssemblyReport assemblyReport,
  List<ComputePeerCapabilityProfile> peers,
}) _buildFixture({
  String workloadId = 'wl-x25-01',
  int peerBMaxJobs = 2,
  bool addIdlePeerC = false,
}) {
  final peers = <ComputePeerCapabilityProfile>[
    _peer('peer-a', maxConcurrentJobs: 3),
    _peer('peer-b', maxConcurrentJobs: peerBMaxJobs),
    if (addIdlePeerC) _peer('peer-c', maxConcurrentJobs: 2),
  ];
  final planPeers = peers.where((p) => p.peerId != 'peer-c').toList();
  final partitionPlan = ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-x25-01',
    localRole: ComputeSessionRole.coordinator,
    peers: planPeers,
    request: ComputeWorkloadPartitionRequest(
      workloadId: workloadId,
      kind: ComputeWorkloadKind.proxyTranscode,
      totalDurationUs: 5000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 1000000,
    ),
  );
  final peerAChunks = partitionPlan.chunks
      .where((c) => c.decision.selectedPeerId == 'peer-a')
      .toList();
  final peerBChunks = partitionPlan.chunks
      .where((c) => c.decision.selectedPeerId == 'peer-b')
      .toList();

  final assembler = ComputeWorkloadChunkAssembler.fromPlan(partitionPlan);
  assembler.recordChunkSuccess(
    jobId: peerAChunks[0].jobId,
    startUs: peerAChunks[0].startUs,
    endUs: peerAChunks[0].endUs,
    artifactDigest: 'sha256:x25-a0',
    producedByPeerId: 'peer-a',
  );
  assembler.recordChunkFailure(
    jobId: peerBChunks[0].jobId,
    failureReason: 'worker timeout',
  );
  return (
    partitionPlan: partitionPlan,
    assemblyReport: assembler.buildReport(),
    peers: peers,
  );
}

Widget _wrap(Widget child, {double width = 960}) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

void main() {
  group('Slice X25: CrossDevicePeerDrainStrip CapCut dark bay & deterministic summary', () {
    testWidgets(
      'T1: renders all 5 statusBadgeKey states & Fail-Closed hides copy controls',
      (WidgetTester tester) async {
        // 1. 全部稳定
        final fStable = _buildFixture();
        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fStable.partitionPlan,
              assemblyReport: fStable.assemblyReport,
              availablePeers: fStable.peers,
            ),
          ),
        );
        expect(find.byKey(CrossDevicePeerDrainStrip.statusBadgeKey), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(CrossDevicePeerDrainStrip.statusBadgeKey),
            matching: find.text('全部稳定'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(CrossDevicePeerDrainStrip.copySummaryKey), findsOneWidget);

        // 2. 排空已就绪 (peer-c explicitly drained with 0 pending chunks)
        final fReady = _buildFixture(addIdlePeerC: true);
        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fReady.partitionPlan,
              assemblyReport: fReady.assemblyReport,
              availablePeers: fReady.peers,
              initialExplicitDrainPeerIds: const <String>{'peer-c'},
            ),
          ),
        );
        expect(
          find.descendant(
            of: find.byKey(CrossDevicePeerDrainStrip.statusBadgeKey),
            matching: find.text('排空已就绪'),
          ),
          findsOneWidget,
        );

        // 3. 全量节点转交 (peer-b has ample capacity -> all evacuated reassign to peer-b)
        final fReassign = _buildFixture(peerBMaxJobs: 6);
        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fReassign.partitionPlan,
              assemblyReport: fReassign.assemblyReport,
              availablePeers: fReassign.peers,
              initialExplicitDrainPeerIds: const <String>{'peer-a'},
            ),
          ),
        );
        expect(
          find.descendant(
            of: find.byKey(CrossDevicePeerDrainStrip.statusBadgeKey),
            matching: find.text('全量节点转交'),
          ),
          findsOneWidget,
        );

        // 4. 存在本地回落 (peer-b capacity tight -> at least 1 localFallback)
        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fStable.partitionPlan,
              assemblyReport: fStable.assemblyReport,
              availablePeers: fStable.peers,
              initialExplicitDrainPeerIds: const <String>{'peer-a'},
            ),
          ),
        );
        expect(
          find.descendant(
            of: find.byKey(CrossDevicePeerDrainStrip.statusBadgeKey),
            matching: find.text('存在本地回落'),
          ),
          findsOneWidget,
        );

        // 5. 校验阻断 (Fail-Closed: mismatched workload assemblyReport)
        final fMismatch = _buildFixture(workloadId: 'wl-x25-other');
        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fStable.partitionPlan,
              assemblyReport: fMismatch.assemblyReport,
              availablePeers: fStable.peers,
            ),
          ),
        );
        expect(find.byKey(const Key('xd10_drain_error_card')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(CrossDevicePeerDrainStrip.statusBadgeKey),
            matching: find.text('校验阻断'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(CrossDevicePeerDrainStrip.copySummaryKey), findsNothing);
        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T2: exposes Semantics(button: true, selected) on toggle/peer/filter chips & renders filterEmptyKey',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          final fixture = _buildFixture();
          await tester.pumpWidget(
            _wrap(
              CrossDevicePeerDrainStrip(
                partitionPlan: fixture.partitionPlan,
                assemblyReport: fixture.assemblyReport,
                availablePeers: fixture.peers,
              ),
            ),
          );

          // Initially no evacuations -> filterEmptyKey visible
          expect(find.byKey(CrossDevicePeerDrainStrip.filterEmptyKey), findsOneWidget);
          expect(find.text('当前筛选条件下无待疏散分片。'), findsOneWidget);

          SemanticsData flagsFor(Key key) =>
              tester.getSemantics(find.byKey(key)).getSemanticsData();

          expect(
            flagsFor(const Key('xd10_drain_toggle_auto_evacuate'))
                .flagsCollection
                .isButton,
            isTrue,
          );
          expect(
            flagsFor(const Key('xd10_drain_toggle_auto_evacuate'))
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            flagsFor(const Key('xd10_drain_peer_chip_peer-a'))
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
          expect(
            flagsFor(const Key('xd10_drain_filter_all'))
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            flagsFor(const Key('xd10_drain_filter_local_fallback'))
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          // Tap peer-a drain chip & localFallback filter
          await tester.tap(find.byKey(const Key('xd10_drain_peer_chip_peer-a')));
          await tester.pumpAndSettle();
          expect(
            flagsFor(const Key('xd10_drain_peer_chip_peer-a'))
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(find.byKey(CrossDevicePeerDrainStrip.filterEmptyKey), findsNothing);

          await tester.tap(find.byKey(const Key('xd10_drain_filter_local_fallback')));
          await tester.pumpAndSettle();
          expect(
            flagsFor(const Key('xd10_drain_filter_local_fallback'))
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            flagsFor(const Key('xd10_drain_filter_all'))
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary, one-tap clipboard copy & multi-route timer-free auto-reset',
      (WidgetTester tester) async {
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final fixture = _buildFixture();
        final plan = ComputeSessionPeerDrainPlanner.planDrain(
          partitionPlan: fixture.partitionPlan,
          assemblyReport: fixture.assemblyReport,
          availablePeers: fixture.peers,
          explicitDrainPeerIds: const <String>{'peer-a'},
        );

        final s1 = CrossDevicePeerDrainStrip.buildDeterministicDrainSummary(plan);
        final s2 = CrossDevicePeerDrainStrip.buildDeterministicDrainSummary(plan);
        expect(s1, equals(s2));
        expect(s1, contains(plan.planSha256));
        expect(s1, contains('reassigned=${plan.reassignedToHealthyPeerCount}'));
        expect(s1, contains('localFallback=${plan.evacuatedToLocalFallbackCount}'));
        for (final lock in CrossDevicePeerDrainStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }
        expect(CrossDevicePeerDrainStrip.permanentHonestyLocks.length, 5);

        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: fixture.partitionPlan,
              assemblyReport: fixture.assemblyReport,
              availablePeers: fixture.peers,
              initialExplicitDrainPeerIds: const <String>{'peer-a'},
            ),
          ),
        );

        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsNothing);
        await tester.tap(find.byKey(CrossDevicePeerDrainStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(copiedText, equals(s1));
        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsOneWidget);

        // Route 1: filter tap resets copiedBadgeKey
        await tester.tap(find.byKey(const Key('xd10_drain_filter_reassigned')));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsNothing);

        // Copy again -> Route 2: auto-evacuate toggle resets copiedBadgeKey
        await tester.tap(find.byKey(CrossDevicePeerDrainStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(const Key('xd10_drain_toggle_auto_evacuate')));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsNothing);

        // Copy again -> Route 3: peer drain chip tap resets copiedBadgeKey
        await tester.tap(find.byKey(CrossDevicePeerDrainStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(const Key('xd10_drain_peer_chip_peer-a')));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsNothing);

        // Copy again -> Route 4: didUpdateWidget resets copiedBadgeKey
        await tester.tap(find.byKey(CrossDevicePeerDrainStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsOneWidget);
        final updated = _buildFixture(workloadId: 'wl-x25-02');
        await tester.pumpWidget(
          _wrap(
            CrossDevicePeerDrainStrip(
              partitionPlan: updated.partitionPlan,
              assemblyReport: updated.assemblyReport,
              availablePeers: updated.peers,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerDrainStrip.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final fixture = _buildFixture();
        final mismatch = _buildFixture(workloadId: 'wl-x25-mismatch');
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final vp in viewports) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrap(
              CrossDevicePeerDrainStrip(
                partitionPlan: fixture.partitionPlan,
                assemblyReport: fixture.assemblyReport,
                availablePeers: fixture.peers,
                initialExplicitDrainPeerIds: const <String>{'peer-a'},
              ),
              width: vp.width,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            const Key('xd10_drain_toggle_auto_evacuate'),
            const Key('xd10_drain_peer_chip_peer-a'),
            const Key('xd10_drain_filter_all'),
            const Key('xd10_drain_filter_reassigned'),
            const Key('xd10_drain_filter_local_fallback'),
            CrossDevicePeerDrainStrip.copySummaryKey,
          ]) {
            final size = tester.getSize(find.byKey(key));
            expect(size.width, greaterThanOrEqualTo(48.0), reason: '$key @ $vp');
            expect(size.height, greaterThanOrEqualTo(48.0), reason: '$key @ $vp');
          }

          // Fail-Closed state at same viewport
          await tester.pumpWidget(
            _wrap(
              CrossDevicePeerDrainStrip(
                partitionPlan: fixture.partitionPlan,
                assemblyReport: mismatch.assemblyReport,
                availablePeers: fixture.peers,
              ),
              width: vp.width,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );

    test('T5: static Web-safe & UI redline guard on lib/cross_device_peer_drain_strip.dart', () {
      final file = File('lib/cross_device_peer_drain_strip.dart');
      expect(file.existsSync(), isTrue);
      final raw = file.readAsStringSync();
      final code = raw
          .split('\n')
          .map((l) => l.split('//').first)
          .join('\n');

      for (final forbidden in <RegExp>[
        RegExp(r'dart:io'),
        RegExp(r'dart:ffi'),
        RegExp(r'dart:isolate'),
        RegExp(r'dart:html'),
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r'package:studio_sdk/'),
        RegExp(r'Color\s*\(\s*0x'),
        RegExp(r'\b(showDialog|AlertDialog|SimpleDialog|Dialog|showModalBottomSheet)\b'),
        RegExp(r'DateTime\.now|Timer\.'),
      ]) {
        expect(forbidden.hasMatch(code), isFalse, reason: 'Forbidden: $forbidden');
      }

      for (final lock in CrossDevicePeerDrainStrip.permanentHonestyLocks) {
        expect(raw, contains(lock));
      }
    });
  });
}
