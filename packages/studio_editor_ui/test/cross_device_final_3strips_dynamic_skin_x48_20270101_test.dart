import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_audit_handoff_comparator_strip.dart';
import 'package:studio_editor_ui/cross_device_execution_finalizer_strip.dart';
import 'package:studio_editor_ui/cross_device_multi_workload_scheduler_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_multi_workload_scheduler.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

List<ComputePeerCapabilityProfile> _peers() =>
    const <ComputePeerCapabilityProfile>[
      ComputePeerCapabilityProfile(
        peerId: 'peer-a',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: false,
        activeJobs: 0,
        maxConcurrentJobs: 2,
      ),
      ComputePeerCapabilityProfile(
        peerId: 'peer-b',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: false,
        activeJobs: 0,
        maxConcurrentJobs: 2,
      ),
    ];

ComputeWorkloadPartitionPlan _makePlan(String workloadId) {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-x48',
    localRole: ComputeSessionRole.coordinator,
    request: ComputeWorkloadPartitionRequest(
      workloadId: workloadId,
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 2000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
      maxChunks: 4,
    ),
    peers: _peers(),
  );
}

ComputeWorkloadAssemblyReport _makeCompletedReport(
  ComputeWorkloadPartitionPlan plan, {
  String digestFill = 'a',
}) {
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  for (final chunk in plan.chunks) {
    assembler.recordChunkSuccess(
      jobId: chunk.jobId,
      startUs: chunk.startUs,
      endUs: chunk.endUs,
      artifactDigest: digestFill * 64,
      producedByPeerId: chunk.decision.selectedPeerId,
      executedViaLocalFallback:
          chunk.decision.executionMode == ComputeExecutionMode.localFallback,
    );
  }
  return assembler.buildReport();
}

Widget _wrapSkin({
  required Widget child,
  required EditingBaySkinMode skinMode,
  EditingBayAccentPreset accentPreset = EditingBayAccentPreset.iceBlue,
  Size surfaceSize = const Size(1280, 800),
}) {
  final palette = EditingBayPalette.resolve(
    skinMode: skinMode,
    accentPreset: accentPreset,
  );
  return MaterialApp(
    theme: EditingBayTokens.themeDataFor(
      skinMode: skinMode,
      accentPreset: accentPreset,
    ),
    home: MediaQuery(
      data: MediaQueryData(size: surfaceSize),
      child: Scaffold(
        backgroundColor: Color(palette.canvas),
        body: SingleChildScrollView(child: child),
      ),
    ),
  );
}

Set<int> _collectRenderedColors(WidgetTester tester, Finder root) {
  final colors = <int>{};
  for (final element
      in find
          .descendant(of: root, matching: find.byType(Container))
          .evaluate()) {
    final container = element.widget as Container;
    final dec = container.decoration;
    if (dec is BoxDecoration) {
      final c = dec.color;
      if (c != null) colors.add(c.toARGB32());
      final border = dec.border;
      if (border is Border) {
        colors.add(border.top.color.toARGB32());
      }
    }
  }
  for (final element
      in find
          .descendant(of: root, matching: find.byType(DecoratedBox))
          .evaluate()) {
    final box = element.widget as DecoratedBox;
    final dec = box.decoration;
    if (dec is BoxDecoration) {
      final c = dec.color;
      if (c != null) colors.add(c.toARGB32());
    }
  }
  for (final element
      in find
          .descendant(of: root, matching: find.byType(Material))
          .evaluate()) {
    final mat = element.widget as Material;
    final c = mat.color;
    if (c != null) colors.add(c.toARGB32());
  }
  for (final element
      in find.descendant(of: root, matching: find.byType(Text)).evaluate()) {
    final text = element.widget as Text;
    final c = text.style?.color;
    if (c != null) colors.add(c.toARGB32());
  }
  return colors;
}

double _relativeLuminance(Color c) {
  double linearize(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linearize(c.r) +
      0.7152 * linearize(c.g) +
      0.0722 * linearize(c.b);
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

Widget _buildAllThreeStrips() {
  final planA = _makePlan('wl-a');
  final planB = _makePlan('wl-b');
  final reportA = _makeCompletedReport(planA);
  final receiptA = ComputeWorkloadExecutionFinalizer.finalize(
    partitionPlan: planA,
    assemblyReport: reportA,
  );
  final receiptB = ComputeWorkloadExecutionFinalizer.finalize(
    partitionPlan: planB,
    assemblyReport: _makeCompletedReport(planB, digestFill: 'b'),
  );
  final baseline = ComputeSessionAuditBundleBuilder.build(
    sessionId: 'sess-x48',
    finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receiptA],
  );
  final candidate = ComputeSessionAuditBundleBuilder.build(
    sessionId: 'sess-x48',
    finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[
      receiptA,
      receiptB,
    ],
  );
  final peers = _peers();
  return Column(
    key: const Key('x48_all_three_strips'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      CrossDeviceMultiWorkloadSchedulerStrip(
        key: const Key('x48_strip_scheduler'),
        sessionId: 'sess-x48',
        initialLocalRole: ComputeSessionRole.coordinator,
        peers: peers,
        workloads: const <ComputePrioritizedWorkloadSpec>[
          ComputePrioritizedWorkloadSpec(
            priority: ComputeWorkloadPriority.high,
            submissionOrder: 0,
            request: ComputeWorkloadPartitionRequest(
              workloadId: 'wl-a',
              kind: ComputeWorkloadKind.proxyTranscode,
              totalDurationUs: 2000000,
              targetChunkDurationUs: 1000000,
              minChunkDurationUs: 500000,
              maxChunks: 4,
            ),
          ),
        ],
      ),
      CrossDeviceExecutionFinalizerStrip(
        key: const Key('x48_strip_finalizer'),
        partitionPlan: planA,
        assemblyReport: reportA,
      ),
      CrossDeviceAuditHandoffComparatorStrip(
        key: const Key('x48_strip_comparator'),
        baseline: baseline,
        candidate: candidate,
      ),
    ],
  );
}

void main() {
  group('Slice X48: Final 3 Cross-Device Strips Dynamic Skin (M47)', () {
    testWidgets(
      'T1: all 3 strips dynamically track all 4 EditingBaySkinMode values and keep default darkPro compat',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final skin in EditingBaySkinMode.values) {
          final palette = EditingBayPalette.resolve(
            skinMode: skin,
            accentPreset: EditingBayAccentPreset.iceBlue,
          );
          await tester.pumpWidget(
            _wrapSkin(skinMode: skin, child: _buildAllThreeStrips()),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final keyName in const <String>[
            'x48_strip_scheduler',
            'x48_strip_finalizer',
            'x48_strip_comparator',
          ]) {
            final colors = _collectRenderedColors(tester, find.byKey(Key(keyName)));
            expect(
              colors.contains(palette.canvas) || colors.contains(palette.surface),
              isTrue,
              reason: '$keyName must render dynamic surface/canvas for $skin',
            );
            expect(
              colors.contains(palette.textPrimary),
              isTrue,
              reason: '$keyName must render dynamic textPrimary for $skin',
            );
          }
        }
      },
    );

    testWidgets(
      'T2: all 4 accent presets (iceBlue, emerald, amber, coral) dynamically update rendered accent colors',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final preset in EditingBayAccentPreset.values) {
          final palette = EditingBayPalette.resolve(
            skinMode: EditingBaySkinMode.lightStudio,
            accentPreset: preset,
          );
          await tester.pumpWidget(
            _wrapSkin(
              skinMode: EditingBaySkinMode.lightStudio,
              accentPreset: preset,
              child: _buildAllThreeStrips(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final keyName in const <String>[
            'x48_strip_scheduler',
            'x48_strip_finalizer',
            'x48_strip_comparator',
          ]) {
            final colors = _collectRenderedColors(tester, find.byKey(Key(keyName)));
            expect(
              colors.contains(palette.accent),
              isTrue,
              reason: '$keyName must render dynamic accent for $preset',
            );
          }
        }
      },
    );

    testWidgets(
      'T3: lightStudio AA >= 4.5:1 & highContrastLight AAA >= 7.0:1 with zero darkPro residuals',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final darkCanvas = const Color(EditingBayTokens.canvas).toARGB32();
        final darkSurface = const Color(EditingBayTokens.surface).toARGB32();

        for (final entry in const <(EditingBaySkinMode, double)>[
          (EditingBaySkinMode.lightStudio, 4.5),
          (EditingBaySkinMode.highContrastLight, 7.0),
        ]) {
          final skin = entry.$1;
          final minRatio = entry.$2;
          final palette = EditingBayPalette.resolve(
            skinMode: skin,
            accentPreset: EditingBayAccentPreset.iceBlue,
          );
          expect(
            _contrastRatio(Color(palette.textPrimary), Color(palette.surface)),
            greaterThanOrEqualTo(minRatio),
          );

          await tester.pumpWidget(
            _wrapSkin(skinMode: skin, child: _buildAllThreeStrips()),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final keyName in const <String>[
            'x48_strip_scheduler',
            'x48_strip_finalizer',
            'x48_strip_comparator',
          ]) {
            final colors = _collectRenderedColors(tester, find.byKey(Key(keyName)));
            expect(
              colors.contains(darkCanvas),
              isFalse,
              reason: '$keyName must have zero darkPro canvas residual under $skin',
            );
            expect(
              colors.contains(darkSurface),
              isFalse,
              reason: '$keyName must have zero darkPro surface residual under $skin',
            );
          }
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow, zero dialogs across 3 viewports under lightStudio',
      (WidgetTester tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (FlutterErrorDetails details) {
          errors.add(details);
        };
        addTearDown(() {
          FlutterError.onError = prevOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final vp in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = vp;
          tester.view.devicePixelRatio = 1.0;
          await tester.pumpWidget(
            _wrapSkin(
              skinMode: EditingBaySkinMode.lightStudio,
              surfaceSize: vp,
              child: _buildAllThreeStrips(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);
        }

        expect(
          errors.where((e) => e.toString().contains('overflowed')),
          isEmpty,
        );
      },
    );

    test(
      'T5: static redline & zero-residual static EditingBayTokens color guard on all 3 X48 files',
      () {
        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo)\b',
        );
        final forbiddenPattern = RegExp(
          r'Color\(0x|剪映式|dart:io|dart:ffi|dart:html|package:flutter/material\.dart|showDialog|AlertDialog|SimpleDialog|showModalBottomSheet|DateTime\.now|Timer\.',
        );

        for (final path in const <String>[
          'lib/cross_device_multi_workload_scheduler_strip.dart',
          'lib/cross_device_execution_finalizer_strip.dart',
          'lib/cross_device_audit_handoff_comparator_strip.dart',
        ]) {
          final src = File(path).readAsStringSync();
          expect(
            staticColorPattern.allMatches(src),
            isEmpty,
            reason: '$path must have zero static EditingBayTokens color refs',
          );
          expect(
            src.contains('EditingBayPalette.of(context)'),
            isTrue,
            reason: '$path must read EditingBayPalette.of(context)',
          );
          expect(
            forbiddenPattern.allMatches(src),
            isEmpty,
            reason: '$path must pass Web-safe & redline guard',
          );
        }
      },
    );
  });
}
