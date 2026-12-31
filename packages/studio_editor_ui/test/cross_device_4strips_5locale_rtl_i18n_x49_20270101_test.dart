import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_chunk_assembly_strip.dart';
import 'package:studio_editor_ui/cross_device_chunk_retry_orchestrator_strip.dart';
import 'package:studio_editor_ui/cross_device_workload_checkpoint_resume_strip.dart';
import 'package:studio_editor_ui/cross_device_workload_partition_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

final RegExp _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

List<ComputePeerCapabilityProfile> _peers() =>
    const <ComputePeerCapabilityProfile>[
      ComputePeerCapabilityProfile(
        peerId: 'peer-alpha',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: false,
        activeJobs: 0,
        maxConcurrentJobs: 2,
      ),
      ComputePeerCapabilityProfile(
        peerId: 'peer-beta',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: false,
        activeJobs: 0,
        maxConcurrentJobs: 2,
      ),
    ];

ComputeWorkloadPartitionRequest _request() =>
    const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-x49',
      kind: ComputeWorkloadKind.proxyTranscode,
      totalDurationUs: 30000000,
      targetChunkDurationUs: 10000000,
      minChunkDurationUs: 1000000,
      maxChunks: 16,
    );

ComputeWorkloadPartitionPlan _makePlan() =>
    ComputeWorkloadPartitionPlanner.plan(
      sessionId: 'sess-x49',
      localRole: ComputeSessionRole.coordinator,
      request: _request(),
      peers: _peers(),
    );

ComputeWorkloadChunkAssembler _makeAssembler(
  ComputeWorkloadPartitionPlan plan,
) {
  final assembler = ComputeWorkloadChunkAssembler.fromPlan(plan);
  final c0 = plan.chunks[0];
  assembler.recordChunkSuccess(
    jobId: c0.jobId,
    startUs: c0.startUs,
    endUs: c0.endUs,
    artifactDigest: 'sha256-x49-c0',
    producedByPeerId: 'peer-alpha',
  );
  assembler.recordChunkFailure(
    jobId: plan.chunks[1].jobId,
    failureReason: 'NODE_DISCONNECTED',
    failedPeerId: 'peer-alpha',
  );
  return assembler;
}

Widget _buildFourStrips() {
  final peers = _peers();
  final req = _request();
  final plan = _makePlan();
  final assembler = _makeAssembler(plan);
  final report = assembler.buildReport();
  return Column(
    key: const Key('x49_all_four_strips'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      CrossDeviceWorkloadPartitionStrip(
        key: const Key('x49_strip_partition'),
        sessionId: 'sess-x49',
        initialRole: ComputeSessionRole.coordinator,
        request: req,
        peers: peers,
      ),
      const SizedBox(height: 8),
      CrossDeviceChunkAssemblyStrip(
        key: const Key('x49_strip_assembly'),
        assembler: assembler,
      ),
      const SizedBox(height: 8),
      CrossDeviceChunkRetryOrchestratorStrip(
        key: const Key('x49_strip_retry'),
        partitionPlan: plan,
        assemblyReport: report,
        localRole: ComputeSessionRole.coordinator,
        availablePeers: peers,
      ),
      const SizedBox(height: 8),
      CrossDeviceWorkloadCheckpointResumeStrip(
        key: const Key('x49_strip_checkpoint'),
        partitionPlan: plan,
        assemblyReport: report,
        availablePeers: peers,
      ),
    ],
  );
}

Widget _wrapNoScope({required Widget child}) {
  return MaterialApp(
    theme: EditingBayTokens.themeDataFor(
      skinMode: EditingBaySkinMode.darkPro,
      accentPreset: EditingBayAccentPreset.iceBlue,
    ),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

Widget _wrapLocalized({
  required WorkbenchLocaleStore store,
  required Widget child,
  EditingBaySkinMode skinMode = EditingBaySkinMode.darkPro,
  EditingBayAccentPreset accentPreset = EditingBayAccentPreset.iceBlue,
  Size surfaceSize = const Size(1280, 900),
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeDataFor(
      skinMode: skinMode,
      accentPreset: accentPreset,
    ),
    home: MediaQuery(
      data: MediaQueryData(size: surfaceSize),
      child: WorkbenchLocaleHost(
        store: store,
        builder: (BuildContext context) {
          return Scaffold(body: SingleChildScrollView(child: child));
        },
      ),
    ),
  );
}

List<String> _collectRenderedTexts(WidgetTester tester, Finder root) {
  final out = <String>[];
  for (final element
      in find.descendant(of: root, matching: find.byType(Text)).evaluate()) {
    final w = element.widget as Text;
    final data = w.data;
    if (data != null && data.isNotEmpty) {
      out.add(data);
    }
  }
  return out;
}

void main() {
  group('Slice X49: 4 Cross-Device Execution Strips 5-Locale & RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy and preserves public Keys',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapNoScope(child: _buildFourStrips()));
        await tester.pumpAndSettle();

        expect(find.text('XD10 同会话跨设备算力分片与槽位路由规划'), findsOneWidget);
        expect(find.text('XD10 跨设备分片产物汇合与待重试收集条'), findsOneWidget);
        expect(find.text('XD10 失败分片重试与故障节点避让编排条'), findsOneWidget);
        expect(find.text('XD10 工作负载检查点与断点恢复条'), findsOneWidget);

        expect(
          find.byKey(const Key('xd10_partition_honesty_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceChunkAssemblyStrip.honestyBannerKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceChunkRetryOrchestratorStrip.honestyBannerKey),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_checkpoint_status_badge')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates all 4 strips with zero CJK in English display layer',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(store.dispose);

        await tester.pumpWidget(
          _wrapLocalized(store: store, child: _buildFourStrips()),
        );
        await tester.pumpAndSettle();

        final root = find.byKey(const Key('x49_all_four_strips'));
        final zhTexts = _collectRenderedTexts(tester, root);
        expect(zhTexts.any((t) => _cjkRegex.hasMatch(t)), isTrue);

        // Switch to English: zero CJK allowed in display layer.
        store.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        final enTexts = _collectRenderedTexts(tester, root);
        final leakedEn = enTexts.where((t) => _cjkRegex.hasMatch(t)).toList();
        expect(
          leakedEn,
          isEmpty,
          reason: 'English display layer leaked CJK: $leakedEn',
        );

        // Switch to Japanese, Spanish, Arabic and verify distinct localized strings.
        store.selectLocale(StudioUiLocale.ja);
        await tester.pumpAndSettle();
        final jaTexts = _collectRenderedTexts(tester, root);
        expect(jaTexts, isNot(equals(enTexts)));
        expect(jaTexts, isNot(equals(zhTexts)));

        store.selectLocale(StudioUiLocale.es);
        await tester.pumpAndSettle();
        final esTexts = _collectRenderedTexts(tester, root);
        final leakedEs = esTexts.where((t) => _cjkRegex.hasMatch(t)).toList();
        expect(
          leakedEs,
          isEmpty,
          reason: 'Spanish display layer leaked CJK: $leakedEs',
        );
        expect(esTexts, isNot(equals(enTexts)));

        store.selectLocale(StudioUiLocale.ar);
        await tester.pumpAndSettle();
        final arTexts = _collectRenderedTexts(tester, root);
        final leakedAr = arTexts.where((t) => _cjkRegex.hasMatch(t)).toList();
        expect(
          leakedAr,
          isEmpty,
          reason: 'Arabic display layer leaked CJK: $leakedAr',
        );
        expect(arTexts, isNot(equals(enTexts)));
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while forcing 4 technical LTR guards',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(store.dispose);

        await tester.pumpWidget(
          _wrapLocalized(store: store, child: _buildFourStrips()),
        );
        await tester.pumpAndSettle();

        final rootContext = tester.element(
          find.byKey(const Key('x49_all_four_strips')),
        );
        expect(Directionality.of(rootContext), TextDirection.rtl);

        const ltrGuardKeys = <Key>[
          Key('x49_partition_technical_ltr'),
          Key('x49_assembly_technical_ltr'),
          Key('x49_retry_technical_ltr'),
          Key('x49_checkpoint_technical_ltr'),
        ];
        for (final key in ltrGuardKeys) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget, reason: 'Missing LTR guard $key');
          final dir = tester.widget<Directionality>(finder);
          expect(
            dir.textDirection,
            TextDirection.ltr,
            reason: 'Guard $key must enforce TextDirection.ltr',
          );
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
      (WidgetTester tester) async {
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(store.dispose);

        const skins = <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ];
        const viewports = <Size>[
          Size(1280, 900),
          Size(1024, 768),
          Size(390, 844),
        ];

        for (final skin in skins) {
          for (final size in viewports) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            await tester.pumpWidget(
              _wrapLocalized(
                store: store,
                skinMode: skin,
                surfaceSize: size,
                child: _buildFourStrips(),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow or exception in $skin @ $size',
            );
          }
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    testWidgets(
      'T5: Fail-Closed state and permanent directRtcAvailable=false honesty locks localize cleanly in English',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(store.dispose);

        final badRequest = const ComputeWorkloadPartitionRequest(
          workloadId: '',
          kind: ComputeWorkloadKind.proxyTranscode,
          totalDurationUs: 0,
          targetChunkDurationUs: 1000,
          minChunkDurationUs: 500,
          maxChunks: 4,
        );

        await tester.pumpWidget(
          _wrapLocalized(
            store: store,
            child: CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-x49-bad',
              initialRole: ComputeSessionRole.coordinator,
              request: badRequest,
              peers: _peers(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_partition_error_block')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('xd10_partition_honesty_banner')),
          findsOneWidget,
        );
        final texts = _collectRenderedTexts(
          tester,
          find.byType(CrossDeviceWorkloadPartitionStrip),
        );
        expect(
          texts.any((t) => t.contains('directRtcAvailable: false')),
          isTrue,
        );
        expect(texts.where((t) => _cjkRegex.hasMatch(t)), isEmpty);
      },
    );

    test(
      'T6: Web-safe & commercial redlines hold across all 4 X49 strips + i18n helper',
      () {
        const files = <String>[
          'lib/cross_device_execution_4strips_i18n.dart',
          'lib/cross_device_workload_partition_strip.dart',
          'lib/cross_device_chunk_assembly_strip.dart',
          'lib/cross_device_chunk_retry_orchestrator_strip.dart',
          'lib/cross_device_workload_checkpoint_resume_strip.dart',
        ];
        final forbidden = <RegExp>[
          RegExp(r'Color\(0x'),
          RegExp(r'package:flutter/material\.dart'),
          RegExp(r'showDialog|AlertDialog|SimpleDialog|showModalBottomSheet'),
          RegExp(r'dart:io|dart:ffi|dart:html'),
          RegExp(r'DateTime\.now|Timer\.'),
          RegExp(r'剪映式'),
          RegExp(
            r'EditingBayTokens\.(canvasBg|panelBg|panelElevated|surfaceHover|borderSubtle|borderStrong|textPrimary|textSecondary|textMuted|accentPrimary|accentInfo|statusOk|statusWarn|statusError|statusInfo)',
          ),
        ];
        for (final rel in files) {
          final f = File(rel);
          expect(f.existsSync(), isTrue, reason: 'Missing required file $rel');
          final src = f.readAsStringSync();
          for (final re in forbidden) {
            expect(
              re.hasMatch(src),
              isFalse,
              reason: '$rel matched forbidden pattern ${re.pattern}',
            );
          }
        }
      },
    );
  });
}
