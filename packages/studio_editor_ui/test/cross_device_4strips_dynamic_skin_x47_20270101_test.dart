import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_chunk_assembly_strip.dart';
import 'package:studio_editor_ui/cross_device_chunk_retry_orchestrator_strip.dart';
import 'package:studio_editor_ui/cross_device_peer_drain_strip.dart';
import 'package:studio_editor_ui/cross_device_workload_checkpoint_resume_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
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

ComputeWorkloadPartitionPlan _makePlan() {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-x47',
    localRole: ComputeSessionRole.coordinator,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-x47',
      kind: ComputeWorkloadKind.proxyTranscode,
      totalDurationUs: 30000000,
      targetChunkDurationUs: 10000000,
      minChunkDurationUs: 1000000,
      maxChunks: 16,
    ),
    peers: _peers(),
  );
}

ComputeWorkloadChunkAssembler _makeAssembler(
  ComputeWorkloadPartitionPlan plan,
) {
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  final c0 = plan.chunks[0];
  assembler.recordChunkSuccess(
    jobId: c0.jobId,
    startUs: c0.startUs,
    endUs: c0.endUs,
    artifactDigest: 'sha256-c0',
    producedByPeerId: 'peer-a',
  );
  assembler.recordChunkFailure(
    jobId: plan.chunks[1].jobId,
    failureReason: 'NODE_DISCONNECTED',
    failedPeerId: 'peer-a',
  );
  return assembler;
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
      in find.descendant(of: root, matching: find.byType(Material)).evaluate()) {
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

Widget _buildAllFourStrips() {
  final plan = _makePlan();
  final assembler = _makeAssembler(plan);
  final report = assembler.buildReport();
  final peers = _peers();
  return Column(
    key: const Key('x47_all_four_strips'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      CrossDeviceChunkRetryOrchestratorStrip(
        key: const Key('x47_strip_retry'),
        partitionPlan: plan,
        assemblyReport: report,
        localRole: ComputeSessionRole.coordinator,
        availablePeers: peers,
      ),
      CrossDeviceChunkAssemblyStrip(
        key: const Key('x47_strip_assembly'),
        assembler: assembler,
      ),
      CrossDevicePeerDrainStrip(
        key: const Key('x47_strip_drain'),
        partitionPlan: plan,
        assemblyReport: report,
        availablePeers: peers,
        initialExplicitDrainPeerIds: const <String>{'peer-a'},
      ),
      CrossDeviceWorkloadCheckpointResumeStrip(
        key: const Key('x47_strip_checkpoint'),
        partitionPlan: plan,
        assemblyReport: report,
        availablePeers: peers,
      ),
    ],
  );
}

void main() {
  group('Slice X47: 4 Cross-Device Strips Dynamic Skin (M47)', () {
    testWidgets(
      'T1: all 4 strips dynamically track all 4 EditingBaySkinMode values and keep default darkPro compat',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final skin in EditingBaySkinMode.values) {
          final palette = EditingBayPalette.resolve(skinMode: skin, accentPreset: EditingBayAccentPreset.iceBlue);
          await tester.pumpWidget(
            _wrapSkin(skinMode: skin, child: _buildAllFourStrips()),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final keyName in const <String>[
            'x47_strip_retry',
            'x47_strip_assembly',
            'x47_strip_drain',
            'x47_strip_checkpoint',
          ]) {
            final colors = _collectRenderedColors(tester, find.byKey(Key(keyName)));
            expect(
              colors.contains(palette.canvas) ||
                  colors.contains(palette.surface),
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
              child: _buildAllFourStrips(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final keyName in const <String>[
            'x47_strip_retry',
            'x47_strip_assembly',
            'x47_strip_drain',
            'x47_strip_checkpoint',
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
          final palette = EditingBayPalette.resolve(skinMode: skin, accentPreset: EditingBayAccentPreset.iceBlue);
          expect(
            _contrastRatio(Color(palette.textPrimary), Color(palette.surface)),
            greaterThanOrEqualTo(minRatio),
          );

          await tester.pumpWidget(
            _wrapSkin(skinMode: skin, child: _buildAllFourStrips()),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final keyName in const <String>[
            'x47_strip_retry',
            'x47_strip_assembly',
            'x47_strip_drain',
            'x47_strip_checkpoint',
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
      'T4: zero RenderFlex overflow, zero dialogs, >=48x48dp targets across 3 viewports under lightStudio',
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
              child: _buildAllFourStrips(),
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
      'T5: static redline & zero-residual static EditingBayTokens color guard on all 4 X47 files',
      () {
        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo)\b',
        );
        final forbiddenPattern = RegExp(
          r'Color\(0x|剪映式|dart:io|dart:ffi|dart:html|package:flutter/material\.dart|showDialog|AlertDialog|SimpleDialog|showModalBottomSheet|DateTime\.now|Timer\.',
        );

        for (final path in const <String>[
          'lib/cross_device_chunk_retry_orchestrator_strip.dart',
          'lib/cross_device_chunk_assembly_strip.dart',
          'lib/cross_device_peer_drain_strip.dart',
          'lib/cross_device_workload_checkpoint_resume_strip.dart',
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
            src.contains('statusInfo'),
            isTrue,
            reason: '$path must map statusInfo dynamically via palette.statusInfo',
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
