import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

List<ComputePeerCapabilityProfile> _samplePeers() => const [
  ComputePeerCapabilityProfile(
    peerId: 'peer-linux-a',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: false,
    hasLgplCpuLane: true,
    activeJobs: 0,
    maxConcurrentJobs: 2,
  ),
  ComputePeerCapabilityProfile(
    peerId: 'peer-mac-b',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    activeJobs: 0,
    maxConcurrentJobs: 3,
  ),
];

ComputeSessionTelemetryInputs _sampleTelemetry({int snapshotAtMs = 5000}) {
  final plan = ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-x10',
    localRole: ComputeSessionRole.coordinator,
    peers: _samplePeers(),
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-x10',
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 2000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
    ),
  );
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  return ComputeSessionTelemetryInputs(
    snapshotAtMs: snapshotAtMs,
    activePartitionPlan: plan,
    activeAssemblyReport: assembler.buildReport(),
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

void main() {
  group('Slice X10: CrossDeviceDispatchDiagnosticsDock deterministic JSON evidence', () {
    test('T1: deterministic JSON & all 7 permanent cross-device honesty locks', () {
      final empty1 = CrossDeviceDispatchDiagnosticsDock.buildDeterministicEvidenceJson(null);
      final empty2 = CrossDeviceDispatchDiagnosticsDock.buildDeterministicEvidenceJson(null);
      expect(empty1, equals(empty2));

      final emptyDecoded = jsonDecode(empty1) as Map<String, dynamic>;
      expect(emptyDecoded['schema'], 'studio.crossDeviceDispatchEvidenceSummary.v1');
      expect(emptyDecoded['liveBound'], isFalse);
      expect(emptyDecoded['hasAnyArtifact'], isFalse);
      expect(emptyDecoded['initialRole'], 'standalone');
      expect(emptyDecoded['peerCount'], 0);
      expect(emptyDecoded['activeStripIds'], isEmpty);

      final locks = emptyDecoded['honestyLocks'] as Map<String, dynamic>;
      expect(locks['directRtcAvailable'], isFalse);
      expect(locks['sixPlatformVerified'], isFalse);
      expect(locks['previewExportConsistent'], isFalse);
      expect(locks['physicalPresentationVerified'], isFalse);
      expect(locks['verifiedOnCloudLinuxOnly'], isTrue);
      expect(locks['i016ToI019Status'], 'planned');
      expect(locks['i020Status'], 'partial');

      final liveData = CrossDeviceDiagnosticsData.fromSessionTelemetry(
        sessionId: 'sess-x10',
        localRole: ComputeSessionRole.coordinator,
        peers: _samplePeers(),
        telemetry: _sampleTelemetry(),
      )!;
      final liveJson1 = liveData.toDeterministicEvidenceJson(liveBound: true);
      final liveJson2 = CrossDeviceDispatchDiagnosticsDock.buildDeterministicEvidenceJson(
        liveData,
        liveBound: true,
      );
      expect(liveJson1, equals(liveJson2));
      final liveDecoded = jsonDecode(liveJson1) as Map<String, dynamic>;
      expect(liveDecoded['liveBound'], isTrue);
      expect(liveDecoded['hasAnyArtifact'], isTrue);
      expect(liveDecoded['initialRole'], 'coordinator');
      expect(liveDecoded['peerCount'], 2);
      expect(liveDecoded['onlinePeerCount'], 2);
      expect(liveDecoded['acceptsRemotePeerCount'], 2);
      expect((liveDecoded['activeStripIds'] as List), isNotEmpty);
    });

    testWidgets(
      'T2: inline JSON preview toggle, one-click clipboard copy, and zero dialogs',
      (WidgetTester tester) async {
        String? copiedText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map)['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        await tester.pumpWidget(
          _wrap(
            const CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-x10',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
              initiallyExpanded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.evidenceJsonPreviewKey),
          findsNothing,
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.evidenceCopiedBadgeKey),
          findsNothing,
        );

        await tester.tap(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.evidenceToggleKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.evidenceJsonPreviewKey),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);

        await tester.tap(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.evidenceCopyButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          copiedText,
          CrossDeviceDispatchDiagnosticsDock.buildDeterministicEvidenceJson(null),
        );
        expect(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.evidenceCopiedBadgeKey),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T3: liveBundleListenable publish and reset synchronize expanded JSON preview',
      (WidgetTester tester) async {
        final controller = CrossDeviceDispatchLiveSessionController(
          sessionId: 'sess-x10',
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _wrap(
            CrossDeviceDispatchDiagnosticsDock(
              sessionId: 'sess-x10',
              localRole: ComputeSessionRole.standalone,
              connectedPeerCount: 0,
              bundleListenable: controller.bundleListenable,
              onResetLiveTelemetry: controller.resetToStandalone,
              initiallyExpanded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.evidenceToggleKey),
        );
        await tester.pumpAndSettle();

        SelectableText readPreview() => tester.widget<SelectableText>(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.evidenceJsonPreviewKey),
        );

        expect(
          (jsonDecode(readPreview().data!) as Map)['hasAnyArtifact'],
          isFalse,
        );

        controller.publishTelemetry(
          peers: _samplePeers(),
          telemetry: _sampleTelemetry(snapshotAtMs: 7000),
          localRole: ComputeSessionRole.coordinator,
        );
        await tester.pumpAndSettle();

        final afterPublish = jsonDecode(readPreview().data!) as Map<String, dynamic>;
        expect(afterPublish['liveBound'], isTrue);
        expect(afterPublish['hasAnyArtifact'], isTrue);
        expect(afterPublish['peerCount'], 2);

        await tester.tap(
          find.byKey(CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey),
        );
        await tester.pumpAndSettle();

        final afterReset = jsonDecode(readPreview().data!) as Map<String, dynamic>;
        expect(afterReset['hasAnyArtifact'], isFalse);
        expect(afterReset['peerCount'], 0);
      },
    );

    testWidgets(
      'T4: zero overflow and >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final liveData = CrossDeviceDiagnosticsData.fromSessionTelemetry(
          sessionId: 'sess-x10',
          localRole: ComputeSessionRole.coordinator,
          peers: _samplePeers(),
          telemetry: _sampleTelemetry(),
        );

        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrap(
              CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x10',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 2,
                data: liveData,
                initiallyExpanded: true,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final toggleFinder = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.evidenceToggleKey,
          );
          final copyFinder = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.evidenceCopyButtonKey,
          );
          final toggleSize = tester.getSize(toggleFinder);
          final copySize = tester.getSize(copyFinder);
          expect(toggleSize.width, greaterThanOrEqualTo(48));
          expect(toggleSize.height, greaterThanOrEqualTo(48));
          expect(copySize.width, greaterThanOrEqualTo(48));
          expect(copySize.height, greaterThanOrEqualTo(48));

          await tester.tap(toggleFinder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test('T5: static Web-safe and redline guard on cross_device_dispatch_diagnostics_dock.dart', () {
      final src = File('lib/cross_device_dispatch_diagnostics_dock.dart')
          .readAsStringSync();
      for (final forbidden in const [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'Timer.',
        'DateTime.now',
        'syncLock',
      ]) {
        expect(src.contains(forbidden), isFalse, reason: 'Found forbidden $forbidden');
      }
    });
  });
}
