// ignore_for_file: implementation_imports

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_i023_closure_evidence_gate_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_delivery_package_strip.dart';
import 'package:studio_editor_ui/cross_device_peer_quarantine_strip.dart';
import 'package:studio_editor_ui/sequence_background_rgba_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_peer_quarantine_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

Widget _wrapEditingBay(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      backgroundColor: const Color(EditingBayTokens.canvas),
      body: SingleChildScrollView(
        child: SizedBox(width: 960, child: child),
      ),
    ),
  );
}

CrossDevicePeerQuarantineStrip _buildCrossDeviceStrip() {
  const peer = ComputePeerCapabilityProfile(
    peerId: 'peer-linux-01',
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: false,
    activeJobs: 0,
    maxConcurrentJobs: 4,
    realDeviceVerified: false,
  );
  final plan = ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-p0b-tokens',
    localRole: ComputeSessionRole.coordinator,
    peers: const <ComputePeerCapabilityProfile>[peer],
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-p0b-01',
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 2000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
      maxChunks: 4,
    ),
  );
  final assembly = ComputeWorkloadChunkAssembler.fromPlan(plan).buildReport();
  final watchdog = ComputeSessionLeaseWatchdog.evaluate(
    partitionPlan: plan,
    assemblyReport: assembly,
    peers: const <ComputePeerCapabilityProfile>[peer],
    heartbeats: const <ComputePeerHeartbeatSample>[
      ComputePeerHeartbeatSample(peerId: 'peer-linux-01', lastHeartbeatMs: 49500),
    ],
    activeLeases: const <ComputeChunkLeaseSample>[],
    nowMs: 50000,
    heartbeatTimeoutMs: 3000,
    chunkLeaseTtlMs: 4000,
  );
  return CrossDevicePeerQuarantineStrip(
    watchdogReport: watchdog,
    peers: const <ComputePeerCapabilityProfile>[peer],
    policy: const ComputePeerQuarantinePolicy(
      baseCooldownMs: 5000,
      maxCooldownMs: 60000,
      requiredHealthyHeartbeatsForReadmission: 2,
      maxEvacuationsBeforeManualHold: 4,
      probationMaxConcurrentJobs: 1,
    ),
  );
}

CaptionSidecarDeliveryPackageStrip _buildCaptionStrip() {
  final styleAudit = doc.auditCaptionStyleSubsetCompatibility(
    profile: doc.CaptionStyleProfileInput(
      fontFamily: 'DejaVu Sans',
      fontSize: 42,
      hasOutlineOrShadow: true,
      sampleText: 'Hello',
    ),
    formats: const <doc.CaptionFormat>[doc.CaptionFormat.srt],
    assFontPolicy: doc.AssFontLayoutPolicy(
      requestedFontFamily: 'DejaVu Sans',
      availableFontFamilies: const <String>{'DejaVu Sans'},
    ),
  );
  final fpsAudit = doc.auditCaptionFpsQuantization(
    frameRate: doc.CaptionRationalFrameRate.fps2997,
    cues: const <doc.CaptionTimingCueInput>[
      doc.CaptionTimingCueInput(cueId: 'c1', startUs: 1000000, endUs: 2000000),
    ],
    formats: const <doc.CaptionFormat>[doc.CaptionFormat.srt],
    maxAllowedDriftUs: 5000,
  );
  final gate = doc.evaluateCaptionExportReadinessGate(
    label: 'p0b-tokens-ready',
    styleAudit: styleAudit,
    fpsAudit: fpsAudit,
  );
  final manifest = doc.buildCaptionSidecarDeliveryManifest(
    deliveryLabel: 'p0b-tokens-delivery',
    readinessGate: gate,
  );
  final preflight = doc.CaptionSidecarPreflightReport(
    format: doc.CaptionFormat.srt,
    includeMotion: false,
    exportReady: true,
    blockingIssues: const <doc.CaptionSidecarPreflightIssue>[],
    warnings: const <String>{},
    warningDescriptions: const <String>[],
    overlaps: const [],
    detectedScripts: const <String>['Latn'],
    hasRtl: false,
    hasEmoji: false,
    hasMultiline: false,
    hasNonIntegerTimecodes: false,
  );
  final bundle = doc.CaptionSidecarBundleResult(
    allReady: true,
    requestedFormats: const <doc.CaptionFormat>[doc.CaptionFormat.srt],
    blockingFormats: const <doc.CaptionFormat>[],
    entries: <doc.CaptionFormat, doc.CaptionSidecarBundleEntry>{
      doc.CaptionFormat.srt: doc.CaptionSidecarBundleEntry(
        format: doc.CaptionFormat.srt,
        preflight: preflight,
        export: doc.CaptionExport(
          '1\n00:00:01,000 --> 00:00:02,000\nHello\n',
          const <String>{},
        ),
      ),
    },
    assFontAudit: null,
  );
  return CaptionSidecarDeliveryPackageStrip(
    baseFileName: 'demo',
    manifest: manifest,
    bundle: bundle,
  );
}

AudioI023ClosureEvidenceGateStrip _buildAudioStrip() {
  final soak = I023PulseMultiRunSoakReport(
    totalRuns: 5,
    minRequiredRuns: 5,
    passedRuns: 5,
    failedRuns: 0,
    intermittencyRate: 0.0,
    soakGatePassed: true,
    failureReasons: const <String>[],
    phaseSummaries: const <I023PulseLifecyclePhase, I023PulsePhaseSoakSummary>{
      I023PulseLifecyclePhase.startup: I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.startup,
        affectedRunCount: 0,
        affectedRunIds: <String>[],
        totalUnderruns: 0,
        maxSingleRunUnderruns: 0,
      ),
      I023PulseLifecyclePhase.resume: I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.resume,
        affectedRunCount: 0,
        affectedRunIds: <String>[],
        totalUnderruns: 0,
        maxSingleRunUnderruns: 0,
      ),
      I023PulseLifecyclePhase.seek: I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.seek,
        affectedRunCount: 0,
        affectedRunIds: <String>[],
        totalUnderruns: 0,
        maxSingleRunUnderruns: 0,
      ),
      I023PulseLifecyclePhase.deviceRebind: I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.deviceRebind,
        affectedRunCount: 0,
        affectedRunIds: <String>[],
        totalUnderruns: 0,
        maxSingleRunUnderruns: 0,
      ),
      I023PulseLifecyclePhase.steadyState: I023PulsePhaseSoakSummary(
        phase: I023PulseLifecyclePhase.steadyState,
        affectedRunCount: 0,
        affectedRunIds: <String>[],
        totalUnderruns: 0,
        maxSingleRunUnderruns: 0,
      ),
    },
  );
  return AudioI023ClosureEvidenceGateStrip(soakReport: soak);
}

SequenceBackgroundRgbaStrip _buildSequenceBackgroundStrip() {
  final project = doc.ProjectDocument.empty(
    projectId: 'proj-p0b-tokens',
    namespace: Namespace('studio', 'local', 'test'),
    title: 'P0-B EditingBayTokens Conformance',
  );
  return SequenceBackgroundRgbaStrip(
    document: project,
    onEmitOperation: (_) {},
  );
}

Set<int> _collectBoxColors(WidgetTester tester, Finder root) {
  final found = <int>{};
  final boxes = find.descendant(of: root, matching: find.byType(DecoratedBox));
  for (final elem in boxes.evaluate()) {
    final widget = elem.widget as DecoratedBox;
    final dec = widget.decoration;
    if (dec is BoxDecoration) {
      if (dec.color != null) found.add(dec.color!.toARGB32());
      final border = dec.border;
      if (border is Border) {
        found.add(border.top.color.toARGB32());
      }
    }
  }
  return found;
}

void main() {
  group('P0-B Batch 25 EditingBayTokens conformance (2026-12-19)', () {
    testWidgets(
      'T1: representative 4-domain strips use EditingBayTokens canvas/surface/hairline and zero legacy hardcoded chrome colors',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 2000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const legacyChromeColors = <int>{
          0xFF12151C,
          0xFF1B202B,
          0xFF2B3344,
        };

        final strips = <(String, Widget)>[
          ('cross_device', _buildCrossDeviceStrip()),
          ('caption', _buildCaptionStrip()),
          ('audio', _buildAudioStrip()),
          ('sequence_background', _buildSequenceBackgroundStrip()),
        ];

        for (final entry in strips) {
          await tester.pumpWidget(_wrapEditingBay(entry.$2));
          await tester.pumpAndSettle();

          final colors = _collectBoxColors(
            tester,
            find.byWidget(entry.$2),
          );
          expect(
            colors.contains(EditingBayTokens.canvas),
            isTrue,
            reason: '${entry.$1} strip must use EditingBayTokens.canvas',
          );
          expect(
            colors.contains(EditingBayTokens.hairline),
            isTrue,
            reason: '${entry.$1} strip must use EditingBayTokens.hairline',
          );
          for (final legacy in legacyChromeColors) {
            // SequenceBackgroundRgbaStrip includes an explicit business data
            // swatch preset ("影院深灰 #12151C" = 0xFF12151C) distinct from UI chrome.
            if (entry.$1 == 'sequence_background' && legacy == 0xFF12151C) {
              continue;
            }
            expect(
              colors.contains(legacy),
              isFalse,
              reason:
                  '${entry.$1} strip still renders legacy hardcoded color 0x${legacy.toRadixString(16).toUpperCase()}',
            );
          }
        }
      },
    );

    test('T2: EditingBayTokens WCAG AA contrast audit remains clean', () {
      expect(EditingBayTokens.auditContrast, returnsNormally);
    });

    testWidgets(
      'T3: representative 4-domain strips preserve honesty locks and key labels under EditingBayTokens theme',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 2000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_wrapEditingBay(_buildCrossDeviceStrip()));
        await tester.pumpAndSettle();
        expect(find.textContaining('直接 RTC 不可用'), findsWidgets);

        await tester.pumpWidget(_wrapEditingBay(_buildAudioStrip()));
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioI023ClosureEvidenceGateStrip.honestyBannerKey),
          findsOneWidget,
        );

        await tester.pumpWidget(_wrapEditingBay(_buildCaptionStrip()));
        await tester.pumpAndSettle();
        expect(find.textContaining('永不烧录字幕进 MP4 或预览'), findsOneWidget);

        await tester.pumpWidget(
          _wrapEditingBay(_buildSequenceBackgroundStrip()),
        );
        await tester.pumpAndSettle();
        expect(find.byType(SequenceBackgroundRgbaStrip), findsOneWidget);
      },
    );
  });
}
