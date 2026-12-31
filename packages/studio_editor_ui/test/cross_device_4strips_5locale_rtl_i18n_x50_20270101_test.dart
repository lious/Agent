import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_lease_watchdog_strip.dart';
import 'package:studio_editor_ui/cross_device_peer_drain_strip.dart';
import 'package:studio_editor_ui/cross_device_peer_quarantine_strip.dart';
import 'package:studio_editor_ui/cross_device_session_audit_bundle_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_peer_quarantine_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

final RegExp _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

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

Widget _buildFourStrips() {
  const sessionId = 'sess-x50';
  final peers = <ComputePeerCapabilityProfile>[
    _peer('peer-alpha'),
    _peer('peer-beta'),
  ];
  const request = ComputeWorkloadPartitionRequest(
    workloadId: 'wl-x50-01',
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
    key: const Key('x50_all_four_strips'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      CrossDeviceLeaseWatchdogStrip(
        key: const Key('x50_strip_watchdog'),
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
      CrossDevicePeerDrainStrip(
        key: const Key('x50_strip_drain'),
        partitionPlan: plan,
        assemblyReport: assembly,
        availablePeers: peers,
        initialExplicitDrainPeerIds: const <String>{'peer-alpha'},
      ),
      const SizedBox(height: 8),
      CrossDevicePeerQuarantineStrip(
        key: const Key('x50_strip_quarantine'),
        watchdogReport: watchdog,
        peers: peers,
        policy: policy,
      ),
      const SizedBox(height: 8),
      CrossDeviceSessionAuditBundleStrip(
        key: const Key('x50_strip_audit'),
        sessionId: sessionId,
        finalizationReceipts: <ComputeWorkloadFinalizationReceipt>[receipt],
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
  group('Slice X50: 4 Cross-Device Governance & Audit Strips 5-Locale & RTL', () {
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

        expect(find.text('同会话租约看门狗'), findsOneWidget);
        expect(
          find.text(
            '跨端节点排空与在途分片疏散（studio.computeSessionPeerDrainPlan.v1）',
          ),
          findsOneWidget,
        );
        expect(find.text('同会话节点隔离与准入'), findsOneWidget);
        expect(find.text('同会话跨端计算审计证据包'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates all 4 strips with zero CJK in English/Spanish/Arabic display layer',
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

        final root = find.byKey(const Key('x50_all_four_strips'));
        final zhTexts = _collectRenderedTexts(tester, root);
        expect(zhTexts.any((t) => _cjkRegex.hasMatch(t)), isTrue);

        store.selectLocale(StudioUiLocale.en);
        await tester.pumpAndSettle();
        final enTexts = _collectRenderedTexts(tester, root);
        final leakedEn = enTexts.where((t) => _cjkRegex.hasMatch(t)).toList();
        expect(
          leakedEn,
          isEmpty,
          reason: 'English display layer leaked CJK: $leakedEn',
        );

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
          find.byKey(const Key('x50_all_four_strips')),
        );
        expect(Directionality.of(rootContext), TextDirection.rtl);

        const ltrGuardKeys = <Key>[
          Key('x50_watchdog_technical_ltr'),
          Key('x50_drain_technical_ltr'),
          Key('x50_quarantine_technical_ltr'),
          Key('x50_audit_bundle_technical_ltr'),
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
      'T5: Fail-Closed error state localizes cleanly in English with zero CJK leakage',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(store.dispose);

        await tester.pumpWidget(
          _wrapLocalized(
            store: store,
            child: const CrossDeviceSessionAuditBundleStrip.fromBundleJson(
              rawBundleJson: '{"invalid": true}',
            ),
          ),
        );
        await tester.pumpAndSettle();

        final texts = _collectRenderedTexts(
          tester,
          find.byType(CrossDeviceSessionAuditBundleStrip),
        );
        final leaked = texts.where((t) => _cjkRegex.hasMatch(t)).toList();
        expect(
          leaked,
          isEmpty,
          reason: 'English Fail-Closed state leaked CJK: $leaked',
        );
      },
    );

    test(
      'T6: Web-safe & commercial redlines hold across all 4 X50 strips + i18n helper',
      () {
        const files = <String>[
          'lib/cross_device_governance_4strips_i18n.dart',
          'lib/cross_device_lease_watchdog_strip.dart',
          'lib/cross_device_peer_drain_strip.dart',
          'lib/cross_device_peer_quarantine_strip.dart',
          'lib/cross_device_session_audit_bundle_strip.dart',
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
