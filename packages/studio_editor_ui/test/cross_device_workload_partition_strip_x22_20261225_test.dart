import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_workload_partition_strip.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

List<ComputePeerCapabilityProfile> _mixedPeers() =>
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

List<ComputePeerCapabilityProfile> _fullPeerPeers() =>
    const <ComputePeerCapabilityProfile>[
      ComputePeerCapabilityProfile(
        peerId: 'peer-lgpl-gpu-a',
        online: true,
        acceptsRemoteJobs: true,
        hasLgplHardwareLane: true,
        hasLgplCpuLane: true,
        gplBlocked: false,
        activeJobs: 0,
        maxConcurrentJobs: 4,
      ),
    ];

ComputeWorkloadPartitionRequest _sampleRequest({
  String workloadId = 'wl-x22-01',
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
  group('CrossDeviceWorkloadPartitionStrip (Slice X22 TDD)', () {
    testWidgets(
      'T1: preserves legacy Keys, 4-state statusBadgeKey, selector Semantics(selected) & Fail-Closed hides copy controls',
      (WidgetTester tester) async {
        // 1) All peer offload
        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-x22-full',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(),
              peers: _fullPeerPeers(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('xd10_partition_strip_root')), findsOneWidget);
        expect(find.byKey(const Key('xd10_partition_replan_button')), findsOneWidget);
        expect(find.byKey(const Key('xd10_partition_honesty_banner')), findsOneWidget);
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.statusBadgeKey), findsOneWidget);
        expect(find.text('全量远端卸载'), findsOneWidget);
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copySummaryKey), findsOneWidget);

        // Verify Semantics(button: true, selected: ...) on selected kind & role chips
        final Semantics kindSemantics = tester.widget<Semantics>(
          find
              .ancestor(
                of: find.byKey(const Key('xd10_partition_kind_proxyTranscode')),
                matching: find.byType(Semantics),
              )
              .first,
        );
        expect(kindSemantics.properties.button, isTrue);
        expect(kindSemantics.properties.selected, isTrue);

        final Semantics unselectedKindSemantics = tester.widget<Semantics>(
          find
              .ancestor(
                of: find.byKey(const Key('xd10_partition_kind_audioWaveform')),
                matching: find.byType(Semantics),
              )
              .first,
        );
        expect(unselectedKindSemantics.properties.button, isTrue);
        expect(unselectedKindSemantics.properties.selected, isFalse);

        // 2) Mixed routing (2 peer + 1 fallback)
        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-x22-mixed',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(),
              peers: _mixedPeers(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('混合回退路由'), findsOneWidget);

        // 3) Full local fallback (standalone)
        await tester.tap(find.byKey(const Key('xd10_partition_role_standalone')));
        await tester.pumpAndSettle();
        expect(find.text('全量本地回退'), findsOneWidget);

        // 4) Fail-Closed parameter block hides copySummaryKey & copiedBadgeKey
        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: '   ',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(),
              peers: _mixedPeers(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_partition_error_block')), findsOneWidget);
        expect(find.text('参数阻断'), findsOneWidget);
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copySummaryKey), findsNothing);
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T2: 3-state PartitionRouteFilter with live counts & inline filterEmptyKey card',
      (WidgetTester tester) async {
        expect(
          PartitionRouteFilter.values,
          const <PartitionRouteFilter>[
            PartitionRouteFilter.all,
            PartitionRouteFilter.peerOffload,
            PartitionRouteFilter.localFallback,
          ],
        );

        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-x22-filter',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(),
              peers: _mixedPeers(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.filterAllKey), findsOneWidget);
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.filterPeerKey), findsOneWidget);
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.filterFallbackKey), findsOneWidget);
        expect(find.text('全部 (3)'), findsOneWidget);
        expect(find.text('远端卸载 (2)'), findsOneWidget);
        expect(find.text('本地回退 (1)'), findsOneWidget);
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.filterEmptyKey), findsNothing);

        // Filter to peerOffload -> #0 and #1 visible, #2 hidden
        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.filterPeerKey));
        await tester.pumpAndSettle();
        expect(find.text('#0'), findsOneWidget);
        expect(find.text('#1'), findsOneWidget);
        expect(find.text('#2'), findsNothing);

        // Filter to localFallback -> #2 visible, #0 hidden
        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.filterFallbackKey));
        await tester.pumpAndSettle();
        expect(find.text('#2'), findsOneWidget);
        expect(find.text('#0'), findsNothing);

        // Switch to standalone (all localFallback), then filter peerOffload (0) -> inline empty card
        await tester.tap(find.byKey(const Key('xd10_partition_role_standalone')));
        await tester.pumpAndSettle();
        expect(find.text('远端卸载 (0)'), findsOneWidget);
        expect(find.text('本地回退 (3)'), findsOneWidget);

        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.filterPeerKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.filterEmptyKey), findsOneWidget);
        expect(find.text('#0'), findsNothing);

        // Back to all -> restores chunks
        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.filterAllKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.filterEmptyKey), findsNothing);
        expect(find.text('#0'), findsOneWidget);
        expect(find.text('#2'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic zero-clock summary, one-tap clipboard copy & multi-route timer-free auto-reset',
      (WidgetTester tester) async {
        expect(
          CrossDeviceWorkloadPartitionStrip.permanentHonestyLocks,
          const <String>[
            'directRtcAvailable=false',
            'sixPlatformVerified=false',
            'previewExportConsistent=false',
            'i023Closed=false',
            'physicalDeviceVerified=false',
          ],
        );

        String? clipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform,
                (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            final Map<dynamic, dynamic> args =
                call.arguments as Map<dynamic, dynamic>;
            clipboardText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        ComputeWorkloadPartitionPlan? latestPlan;
        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-x22-copy',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(),
              peers: _mixedPeers(),
              onPlanUpdated: (ComputeWorkloadPartitionPlan plan) {
                latestPlan = plan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(latestPlan, isNotNull);

        final String summaryA =
            CrossDeviceWorkloadPartitionStrip.buildDeterministicPartitionSummary(
          latestPlan!,
        );
        final String summaryB =
            CrossDeviceWorkloadPartitionStrip.buildDeterministicPartitionSummary(
          latestPlan!,
        );
        expect(summaryA, equals(summaryB));
        expect(summaryA, contains('schema=${ComputeWorkloadPartitionPlan.schemaId}'));
        expect(summaryA, contains('sessionId=sess-x22-copy'));
        expect(summaryA, contains('workloadId=wl-x22-01'));
        expect(summaryA, contains('kind=proxyTranscode'));
        expect(summaryA, contains('localRole=coordinator'));
        expect(summaryA, contains('coveredDurationUs=12000000'));
        expect(summaryA, contains('totalDurationUs=12000000'));
        expect(summaryA, contains('chunkCount=3'));
        expect(summaryA, contains('peerOffloadChunkCount=2'));
        expect(summaryA, contains('localFallbackChunkCount=1'));
        for (final String lock
            in CrossDeviceWorkloadPartitionStrip.permanentHonestyLocks) {
          expect(summaryA, contains(lock));
        }

        // Tap copy -> clipboard written & copiedBadgeKey visible
        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(clipboardText, equals(summaryA));
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsOneWidget);

        // Route 1: filter switch resets copiedBadgeKey
        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.filterPeerKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsNothing);

        // Route 2: kind switch resets copiedBadgeKey
        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(const Key('xd10_partition_kind_audioWaveform')));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsNothing);

        // Route 3: role switch resets copiedBadgeKey
        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(const Key('xd10_partition_role_standalone')));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsNothing);

        // Route 4: replan resets copiedBadgeKey
        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(const Key('xd10_partition_replan_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsNothing);

        // Route 5: didUpdateWidget resets copiedBadgeKey
        await tester.tap(find.byKey(CrossDeviceWorkloadPartitionStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsOneWidget);
        await tester.pumpWidget(
          _wrap(
            CrossDeviceWorkloadPartitionStrip(
              sessionId: 'sess-x22-copy-updated',
              initialRole: ComputeSessionRole.coordinator,
              request: _sampleRequest(),
              peers: _mixedPeers(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDeviceWorkloadPartitionStrip.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow on 1280x800, 390x844, 844x390 & >=48x48dp on all interactive controls',
      (WidgetTester tester) async {
        const List<Size> viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final Size viewport in viewports) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CrossDeviceWorkloadPartitionStrip(
                    sessionId: 'sess-x22-vp',
                    initialRole: ComputeSessionRole.coordinator,
                    request: _sampleRequest(),
                    peers: _mixedPeers(),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final List<Key> controlKeys = <Key>[
            const Key('xd10_partition_replan_button'),
            CrossDeviceWorkloadPartitionStrip.copySummaryKey,
            CrossDeviceWorkloadPartitionStrip.filterAllKey,
            CrossDeviceWorkloadPartitionStrip.filterPeerKey,
            CrossDeviceWorkloadPartitionStrip.filterFallbackKey,
            for (final ComputeWorkloadKind kind in ComputeWorkloadKind.values)
              Key('xd10_partition_kind_${kind.name}'),
            for (final ComputeSessionRole role in ComputeSessionRole.values)
              Key('xd10_partition_role_${role.name}'),
          ];
          for (final Key key in controlKeys) {
            final Size size = tester.getSize(find.byKey(key));
            expect(
              size.width,
              greaterThanOrEqualTo(48.0),
              reason: '$key width ${size.width} < 48 on $viewport',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(48.0),
              reason: '$key height ${size.height} < 48 on $viewport',
            );
          }
        }
      },
    );

    test(
      'T5: static Web-safe & UI redline guard on lib/cross_device_workload_partition_strip.dart',
      () {
        final File file = File('lib/cross_device_workload_partition_strip.dart');
        expect(file.existsSync(), isTrue);
        final String raw = file.readAsStringSync();
        final String codeOnly = raw
            .split('\n')
            .where((String line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        final List<RegExp> forbidden = <RegExp>[
          RegExp(r'dart:io'),
          RegExp(r'dart:ffi'),
          RegExp(r'dart:html'),
          RegExp(r'package:flutter/material\.dart'),
          RegExp(r'showDialog'),
          RegExp(r'AlertDialog'),
          RegExp(r'SimpleDialog'),
          RegExp(r'\bDialog\b'),
          RegExp(r'showModalBottomSheet'),
          RegExp(r'Color\(0x'),
          RegExp(r'DateTime\.now'),
          RegExp(r'Timer\.'),
          RegExp(r'studio_sdk/studio_sdk\.dart'),
        ];
        for (final RegExp pattern in forbidden) {
          expect(
            pattern.hasMatch(codeOnly),
            isFalse,
            reason: 'Forbidden pattern matched: ${pattern.pattern}',
          );
        }

        for (final String lock
            in CrossDeviceWorkloadPartitionStrip.permanentHonestyLocks) {
          expect(raw, contains(lock));
        }
      },
    );
  });
}
