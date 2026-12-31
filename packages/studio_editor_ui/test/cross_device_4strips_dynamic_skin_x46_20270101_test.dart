import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_lease_watchdog_strip.dart';
import 'package:studio_editor_ui/cross_device_peer_quarantine_strip.dart';
import 'package:studio_editor_ui/cross_device_session_audit_bundle_strip.dart';
import 'package:studio_editor_ui/cross_device_workload_partition_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_peer_quarantine_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

double _relativeLuminance(Color c) {
  double linearize(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linearize(c.r) +
      0.7152 * linearize(c.g) +
      0.0722 * linearize(c.b);
}

double _contrastRatio(Color a, Color b) {
  final la = _relativeLuminance(a);
  final lb = _relativeLuminance(b);
  final bright = math.max(la, lb);
  final dark = math.min(la, lb);
  return (bright + 0.05) / (dark + 0.05);
}

ComputePeerCapabilityProfile _peer(String id) {
  return ComputePeerCapabilityProfile(
    peerId: id,
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: false,
    activeJobs: 0,
    maxConcurrentJobs: 2,
    realDeviceVerified: false,
  );
}

Widget _buildAllFourStrips() {
  const sessionId = 'sess-x46-skin';
  final peers = <ComputePeerCapabilityProfile>[
    _peer('peer-alpha'),
    _peer('peer-beta'),
  ];
  const request = ComputeWorkloadPartitionRequest(
    workloadId: 'wl-x46-01',
    kind: ComputeWorkloadKind.renderSegment,
    totalDurationUs: 2000000,
    targetChunkDurationUs: 1000000,
    minChunkDurationUs: 500000,
    maxChunks: 4,
  );
  final plan = ComputeWorkloadPartitionPlanner.plan(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    peers: peers,
    request: request,
  );
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  for (final chunk in plan.chunks) {
    assembler.recordChunkSuccess(
      jobId: chunk.jobId,
      startUs: chunk.startUs,
      endUs: chunk.endUs,
      artifactDigest: 'a' * 64,
      producedByPeerId: chunk.decision.selectedPeerId,
      executedViaLocalFallback:
          chunk.decision.executionMode == ComputeExecutionMode.localFallback,
    );
  }
  final assembly = assembler.buildReport();
  const heartbeats = <ComputePeerHeartbeatSample>[
    ComputePeerHeartbeatSample(peerId: 'peer-alpha', lastHeartbeatMs: 19500),
    ComputePeerHeartbeatSample(peerId: 'peer-beta', lastHeartbeatMs: 10000),
  ];
  final watchdog = ComputeSessionLeaseWatchdog.evaluate(
    partitionPlan: plan,
    assemblyReport: assembly,
    peers: peers,
    heartbeats: heartbeats,
    activeLeases: const <ComputeChunkLeaseSample>[],
    nowMs: 20000,
    heartbeatTimeoutMs: 3000,
    chunkLeaseTtlMs: 4000,
  );
  const policy = ComputePeerQuarantinePolicy(
    baseCooldownMs: 5000,
    maxCooldownMs: 60000,
    requiredHealthyHeartbeatsForReadmission: 3,
    maxEvacuationsBeforeManualHold: 3,
    probationMaxConcurrentJobs: 1,
  );
  final receipt = ComputeWorkloadExecutionFinalizer.finalize(
    partitionPlan: plan,
    assemblyReport: assembly,
  );

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      CrossDevicePeerQuarantineStrip(
        watchdogReport: watchdog,
        peers: peers,
        policy: policy,
      ),
      const SizedBox(height: 8),
      CrossDeviceLeaseWatchdogStrip(
        partitionPlan: plan,
        assemblyReport: assembly,
        peers: peers,
        heartbeats: heartbeats,
        activeLeases: const <ComputeChunkLeaseSample>[],
        nowMs: 20000,
        heartbeatTimeoutMs: 3000,
        chunkLeaseTtlMs: 4000,
      ),
      const SizedBox(height: 8),
      CrossDeviceWorkloadPartitionStrip(
        sessionId: sessionId,
        initialRole: ComputeSessionRole.coordinator,
        request: request,
        peers: peers,
      ),
      const SizedBox(height: 8),
      CrossDeviceSessionAuditBundleStrip(
        sessionId: sessionId,
        finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
      ),
    ],
  );
}

Widget _wrapSkin({
  required Widget child,
  EditingBaySkinMode skin = EditingBaySkinMode.darkPro,
  EditingBayAccentPreset accent = EditingBayAccentPreset.iceBlue,
  bool includePalette = true,
}) {
  final theme = includePalette
      ? EditingBayTokens.themeDataFor(skinMode: skin, accentPreset: accent)
      : ThemeData.dark();
  return MaterialApp(
    theme: theme,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: child,
      ),
    ),
  );
}

Set<int> _collectAllRenderedColors(WidgetTester tester) {
  final colors = <int>{};
  for (final m in tester.widgetList<Material>(find.byType(Material))) {
    final c = m.color;
    if (c != null) colors.add(c.toARGB32());
  }
  for (final c in tester.widgetList<Container>(find.byType(Container))) {
    final dec = c.decoration;
    if (dec is BoxDecoration) {
      if (dec.color != null) colors.add(dec.color!.toARGB32());
      final border = dec.border;
      if (border is Border) {
        colors.add(border.top.color.toARGB32());
      }
    }
  }
  for (final t in tester.widgetList<Text>(find.byType(Text))) {
    final c = t.style?.color;
    if (c != null) colors.add(c.toARGB32());
  }
  return colors;
}

void main() {
  group('Slice X46: 4 Cross-Device Strips M47 Dynamic Skin', () {
    testWidgets(
      'T1: all 4 strips dynamically track all 4 EditingBaySkinMode values and preserve default darkPro compatibility',
      (WidgetTester tester) async {
        // Default theme without explicit EditingBayPalette falls back to darkPro.
        await tester.pumpWidget(
          _wrapSkin(child: _buildAllFourStrips(), includePalette: false),
        );
        await tester.pumpAndSettle();
        final defaultPalette = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        final defaultColors = _collectAllRenderedColors(tester);
        expect(defaultColors, contains(defaultPalette.surface));
        expect(defaultColors, contains(defaultPalette.textPrimary));

        for (final skin in EditingBaySkinMode.values) {
          final palette = EditingBayPalette.resolve(
            skinMode: skin,
            accentPreset: EditingBayAccentPreset.iceBlue,
          );
          await tester.pumpWidget(
            _wrapSkin(child: _buildAllFourStrips(), skin: skin),
          );
          await tester.pumpAndSettle();
          final colors = _collectAllRenderedColors(tester);
          expect(
            colors,
            contains(palette.surface),
            reason: 'Rendered colors should include palette.surface for $skin',
          );
          expect(
            colors,
            contains(palette.surfaceRaised),
            reason:
                'Rendered colors should include palette.surfaceRaised for $skin',
          );
          expect(
            colors,
            contains(palette.textPrimary),
            reason:
                'Rendered colors should include palette.textPrimary for $skin',
          );
          expect(
            colors,
            contains(palette.textSecondary),
            reason:
                'Rendered colors should include palette.textSecondary for $skin',
          );
        }
      },
    );

    testWidgets(
      'T2: all 4 EditingBayAccentPreset values (iceBlue, emerald, amber, coral) dynamically update rendered accent colors',
      (WidgetTester tester) async {
        for (final accent in EditingBayAccentPreset.values) {
          final palette = EditingBayPalette.resolve(
            skinMode: EditingBaySkinMode.lightStudio,
            accentPreset: accent,
          );
          await tester.pumpWidget(
            _wrapSkin(
              child: _buildAllFourStrips(),
              skin: EditingBaySkinMode.lightStudio,
              accent: accent,
            ),
          );
          await tester.pumpAndSettle();
          final colors = _collectAllRenderedColors(tester);
          expect(
            colors,
            contains(palette.accent),
            reason: 'Rendered colors should contain palette.accent for $accent',
          );
        }
      },
    );

    testWidgets(
      'T3: lightStudio >= 4.5:1 AA & highContrastLight >= 7.0:1 AAA contrast with zero darkPro surface residuals',
      (WidgetTester tester) async {
        final darkPalette = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        for (final entry in <(EditingBaySkinMode, double)>[
          (EditingBaySkinMode.lightStudio, 4.5),
          (EditingBaySkinMode.highContrastLight, 7.0),
        ]) {
          final skin = entry.$1;
          final minRatio = entry.$2;
          final palette = EditingBayPalette.resolve(
            skinMode: skin,
            accentPreset: EditingBayAccentPreset.iceBlue,
          );
          await tester.pumpWidget(
            _wrapSkin(child: _buildAllFourStrips(), skin: skin),
          );
          await tester.pumpAndSettle();
          final colors = _collectAllRenderedColors(tester);
          expect(colors, contains(palette.surface));
          expect(colors, contains(palette.textPrimary));
          expect(
            colors.contains(darkPalette.surface),
            isFalse,
            reason: 'Zero darkPro surface residual allowed under $skin',
          );
          expect(
            colors.contains(darkPalette.surfaceRaised),
            isFalse,
            reason: 'Zero darkPro surfaceRaised residual allowed under $skin',
          );

          final ratio = _contrastRatio(
            Color(palette.textPrimary),
            Color(palette.surface),
          );
          expect(ratio, greaterThanOrEqualTo(minRatio));
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow, zero dialogs & >=48x48dp interactive targets across 3 viewports under lightStudio',
      (WidgetTester tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevHandler = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        addTearDown(() => FlutterError.onError = prevHandler);

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrapSkin(
              child: _buildAllFourStrips(),
              skin: EditingBaySkinMode.lightStudio,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            errors.where((e) => e.toString().contains('RenderFlex')),
            isEmpty,
            reason: 'Zero RenderFlex overflow at $size',
          );
          expect(find.byType(Dialog), findsNothing);

          for (final key in const <Key>[
            CrossDevicePeerQuarantineStrip.copySummaryKey,
            CrossDeviceLeaseWatchdogStrip.copySummaryKey,
            CrossDeviceWorkloadPartitionStrip.filterAllKey,
            CrossDeviceSessionAuditBundleStrip.copySummaryKey,
          ]) {
            final sz = tester.getSize(find.byKey(key));
            expect(sz.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(sz.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }
      },
    );

    test(
      'T5: static redlines & zero residual static EditingBayTokens color references across all 4 X46 strips',
      () {
        const files = <String>[
          'lib/cross_device_peer_quarantine_strip.dart',
          'lib/cross_device_lease_watchdog_strip.dart',
          'lib/cross_device_workload_partition_strip.dart',
          'lib/cross_device_session_audit_bundle_strip.dart',
        ];
        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(canvas|bg|surface|surfaceRaised|panel|border|hairline|textPrimary|textSecondary|accent|onAccent|statusInfo|statusOk|statusWarn|statusError|success|warning|danger|muted|elevated|divider|chip|track|playhead|badge|hover|selected|shadow|overlay)\b',
        );

        for (final path in files) {
          final source = File(path).readAsStringSync();
          final matches = staticColorPattern
              .allMatches(source)
              .map((m) => m.group(0))
              .toList();
          expect(
            matches,
            isEmpty,
            reason: '$path must have zero static EditingBayTokens color refs',
          );
          expect(source, contains('EditingBayPalette.of(context)'));
          expect(source, isNot(contains('Color(0x')));
          expect(source, isNot(contains('package:flutter/material.dart')));
          expect(source, isNot(contains('showDialog')));
          expect(source, isNot(contains('AlertDialog')));
          expect(source, isNot(contains('showModalBottomSheet')));
          expect(source, isNot(contains('dart:io')));
          expect(source, isNot(contains('DateTime.now')));
          expect(source, isNot(contains('Timer.')));
          expect(source, isNot(contains('剪映式')));
        }
        final partitionSrc = File(
          'lib/cross_device_workload_partition_strip.dart',
        ).readAsStringSync();
        expect(partitionSrc, contains('statusInfo'));
      },
    );
  });
}
