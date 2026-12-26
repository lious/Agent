import 'dart:ui' show Tristate;
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_lease_watchdog_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputePeerCapabilityProfile _makePeer(String id) {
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

ComputeWorkloadPartitionPlan _buildPlan(
  List<ComputePeerCapabilityProfile> peers,
) {
  return ComputeWorkloadPartitionPlanner.plan(
    sessionId: 'sess-wd-x23',
    localRole: ComputeSessionRole.coordinator,
    peers: peers,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-wd-x23',
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 3000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
      maxChunks: 4,
    ),
  );
}

Widget _wrapViewport(Widget child, {double width = 1280, double height = 800}) {
  return MaterialApp(
    home: Scaffold(
      backgroundColor: const Color(EditingBayTokens.canvas),
      body: SizedBox(
        width: width,
        height: height,
        child: SingleChildScrollView(child: child),
      ),
    ),
  );
}

void main() {
  group('Slice X23 CrossDeviceLeaseWatchdogStrip TDD', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 4-state live statusBadgeKey & Fail-Closed hides copy controls',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[
          _makePeer('peer-a'),
          _makePeer('peer-b'),
        ];
        final plan = _buildPlan(peers);
        final assembly = ComputeWorkloadChunkAssembler.fromPlan(
          plan,
        ).buildReport();
        final firstJob = plan.chunks.first.jobId;

        // State 1: 全员健康
        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: const <ComputePeerHeartbeatSample>[
                ComputePeerHeartbeatSample(
                  peerId: 'peer-a',
                  lastHeartbeatMs: 9800,
                ),
                ComputePeerHeartbeatSample(
                  peerId: 'peer-b',
                  lastHeartbeatMs: 9700,
                ),
              ],
              activeLeases: <ComputeChunkLeaseSample>[
                ComputeChunkLeaseSample(
                  jobId: firstJob,
                  assignedPeerId: 'peer-a',
                  leasedAtMs: 9000,
                ),
              ],
              nowMs: 10000,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('xd10_lease_watchdog_strip')),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceLeaseWatchdogStrip.statusBadgeKey),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(CrossDeviceLeaseWatchdogStrip.statusBadgeKey),
            matching: find.text('全员健康'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceLeaseWatchdogStrip.copySummaryKey),
          findsOneWidget,
        );

        // State 2: 租约预警 (healthy heartbeats, but expired lease -> no evacuation, expired lease warning)
        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: const <ComputePeerHeartbeatSample>[
                ComputePeerHeartbeatSample(
                  peerId: 'peer-a',
                  lastHeartbeatMs: 9800,
                ),
                ComputePeerHeartbeatSample(
                  peerId: 'peer-b',
                  lastHeartbeatMs: 9700,
                ),
              ],
              activeLeases: <ComputeChunkLeaseSample>[
                ComputeChunkLeaseSample(
                  jobId: firstJob,
                  assignedPeerId: 'peer-a',
                  leasedAtMs: 1000,
                ),
              ],
              nowMs: 10000,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(CrossDeviceLeaseWatchdogStrip.statusBadgeKey),
            matching: find.text('租约预警'),
          ),
          findsOneWidget,
        );

        // State 3: 需撤离告警 (stale peer -> evacuation triggered)
        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: const <ComputePeerHeartbeatSample>[
                ComputePeerHeartbeatSample(
                  peerId: 'peer-a',
                  lastHeartbeatMs: 9800,
                ),
                ComputePeerHeartbeatSample(
                  peerId: 'peer-b',
                  lastHeartbeatMs: 1000,
                ),
              ],
              activeLeases: <ComputeChunkLeaseSample>[
                ComputeChunkLeaseSample(
                  jobId: firstJob,
                  assignedPeerId: 'peer-b',
                  leasedAtMs: 1000,
                ),
              ],
              nowMs: 10000,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(CrossDeviceLeaseWatchdogStrip.statusBadgeKey),
            matching: find.text('需撤离告警'),
          ),
          findsOneWidget,
        );

        // State 4: Fail-Closed 校验阻断 (invalid timeout <= 0)
        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: const <ComputePeerHeartbeatSample>[],
              activeLeases: const <ComputeChunkLeaseSample>[],
              nowMs: 10000,
              heartbeatTimeoutMs: 0,
              chunkLeaseTtlMs: 4000,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('xd10_lease_watchdog_error_card')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(CrossDeviceLeaseWatchdogStrip.statusBadgeKey),
            matching: find.text('校验阻断'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(CrossDeviceLeaseWatchdogStrip.copySummaryKey),
          findsNothing,
        );
        expect(
          find.byKey(CrossDeviceLeaseWatchdogStrip.copiedBadgeKey),
          findsNothing,
        );
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 5-state filter Semantics(button, selected) & inline filterEmptyKey card on zero hits',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[
          _makePeer('peer-a'),
          _makePeer('peer-b'),
        ];
        final plan = _buildPlan(peers);
        final assembly = ComputeWorkloadChunkAssembler.fromPlan(
          plan,
        ).buildReport();

        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: const <ComputePeerHeartbeatSample>[
                ComputePeerHeartbeatSample(
                  peerId: 'peer-a',
                  lastHeartbeatMs: 9800,
                ),
                ComputePeerHeartbeatSample(
                  peerId: 'peer-b',
                  lastHeartbeatMs: 9600,
                ),
              ],
              activeLeases: const <ComputeChunkLeaseSample>[],
              nowMs: 10000,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final allChip = find.byKey(const Key('xd10_lease_watchdog_filter_all'));
        final evacuateChip = find.byKey(
          const Key('xd10_lease_watchdog_filter_evacuate'),
        );
        final allSem = tester.getSemantics(allChip);
        expect(allSem.flagsCollection.isButton, isTrue);
        expect(allSem.flagsCollection.isSelected, Tristate.isTrue);
        final evacSemBefore = tester.getSemantics(evacuateChip);
        expect(evacSemBefore.flagsCollection.isButton, isTrue);
        expect(evacSemBefore.flagsCollection.isSelected, Tristate.isFalse);

        await tester.tap(evacuateChip);
        await tester.pumpAndSettle();

        final evacSemAfter = tester.getSemantics(evacuateChip);
        expect(evacSemAfter.flagsCollection.isButton, isTrue);
        expect(evacSemAfter.flagsCollection.isSelected, Tristate.isTrue);
        expect(
          find.byKey(CrossDeviceLeaseWatchdogStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(find.text('当前筛选条件下暂无节点判定记录。'), findsOneWidget);

        await tester.tap(allChip);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDeviceLeaseWatchdogStrip.filterEmptyKey),
          findsNothing,
        );
        expect(find.text('peer-a'), findsOneWidget);
        expect(find.text('peer-b'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic zero-clock watchdog summary, clipboard copy & multi-path timer-free auto-reset',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[
          _makePeer('peer-a'),
          _makePeer('peer-b'),
        ];
        final plan = _buildPlan(peers);
        final assembly = ComputeWorkloadChunkAssembler.fromPlan(
          plan,
        ).buildReport();
        final firstJob = plan.chunks.first.jobId;
        final heartbeats = const <ComputePeerHeartbeatSample>[
          ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 9500),
          ComputePeerHeartbeatSample(peerId: 'peer-b', lastHeartbeatMs: 1000),
        ];
        final leases = <ComputeChunkLeaseSample>[
          ComputeChunkLeaseSample(
            jobId: firstJob,
            assignedPeerId: 'peer-b',
            leasedAtMs: 1000,
          ),
        ];

        final report = ComputeSessionLeaseWatchdog.evaluate(
          partitionPlan: plan,
          assemblyReport: assembly,
          peers: peers,
          heartbeats: heartbeats,
          activeLeases: leases,
          nowMs: 10000,
          heartbeatTimeoutMs: 3000,
          chunkLeaseTtlMs: 4000,
        );

        final s1 = CrossDeviceLeaseWatchdogStrip
            .buildDeterministicWatchdogSummary(report);
        final s2 = CrossDeviceLeaseWatchdogStrip
            .buildDeterministicWatchdogSummary(report);
        expect(s1, s2);
        expect(s1, contains(report.watchdogSha256));
        expect(s1, contains(report.drainPlan.planSha256));
        for (final lock
            in CrossDeviceLeaseWatchdogStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (
              MethodCall call,
            ) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                copiedText = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: heartbeats,
              activeLeases: leases,
              nowMs: 10000,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final copyBtn = find.byKey(
          CrossDeviceLeaseWatchdogStrip.copySummaryKey,
        );
        final copiedBadge = find.byKey(
          CrossDeviceLeaseWatchdogStrip.copiedBadgeKey,
        );
        expect(copiedBadge, findsNothing);

        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedText, s1);
        expect(copiedBadge, findsOneWidget);

        // Reset path 1: switch filter
        await tester.tap(
          find.byKey(const Key('xd10_lease_watchdog_filter_healthy')),
        );
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);

        // Copy again, reset path 2: role toggle
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedBadge, findsOneWidget);
        await tester.tap(
          find.byKey(const Key('xd10_lease_watchdog_role_toggle')),
        );
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);

        // Copy again, reset path 3: hash toggle
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedBadge, findsOneWidget);
        await tester.tap(
          find.byKey(const Key('xd10_lease_watchdog_hash_toggle')),
        );
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);

        // Copy again, reset path 4: didUpdateWidget with new nowMs
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedBadge, findsOneWidget);
        await tester.pumpWidget(
          _wrapViewport(
            CrossDeviceLeaseWatchdogStrip(
              partitionPlan: plan,
              assemblyReport: assembly,
              peers: peers,
              heartbeats: heartbeats,
              activeLeases: leases,
              nowMs: 10500,
              heartbeatTimeoutMs: 3000,
              chunkLeaseTtlMs: 4000,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(copiedBadge, findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[
          _makePeer('peer-a'),
          _makePeer('peer-b'),
        ];
        final plan = _buildPlan(peers);
        final assembly = ComputeWorkloadChunkAssembler.fromPlan(
          plan,
        ).buildReport();
        final heartbeats = const <ComputePeerHeartbeatSample>[
          ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 9500),
          ComputePeerHeartbeatSample(peerId: 'peer-b', lastHeartbeatMs: 1000),
        ];

        final viewports = <(double, double)>[
          (1280, 800),
          (390, 844),
          (844, 390),
        ];
        for (final (w, h) in viewports) {
          await tester.binding.setSurfaceSize(Size(w, h));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrapViewport(
              CrossDeviceLeaseWatchdogStrip(
                partitionPlan: plan,
                assemblyReport: assembly,
                peers: peers,
                heartbeats: heartbeats,
                activeLeases: const <ComputeChunkLeaseSample>[],
                nowMs: 10000,
                heartbeatTimeoutMs: 3000,
                chunkLeaseTtlMs: 4000,
              ),
              width: w,
              height: h,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final keys = <Key>[
            const Key('xd10_lease_watchdog_role_toggle'),
            CrossDeviceLeaseWatchdogStrip.copySummaryKey,
            const Key('xd10_lease_watchdog_hash_toggle'),
            const Key('xd10_lease_watchdog_filter_all'),
            const Key('xd10_lease_watchdog_filter_evacuate'),
            const Key('xd10_lease_watchdog_filter_stale'),
            const Key('xd10_lease_watchdog_filter_expired'),
            const Key('xd10_lease_watchdog_filter_healthy'),
            const Key('xd10_lease_watchdog_peer_peer-a'),
          ];
          for (final k in keys) {
            final size = tester.getSize(find.byKey(k));
            expect(size.width, greaterThanOrEqualTo(48.0), reason: '$k @$w×$h');
            expect(
              size.height,
              greaterThanOrEqualTo(48.0),
              reason: '$k @$w×$h',
            );
          }
        }
      },
    );

    test(
      'T5: static Web-safe, EditingBayTokens & UI redline guard on cross_device_lease_watchdog_strip.dart',
      () {
        final raw = File(
          'lib/cross_device_lease_watchdog_strip.dart',
        ).readAsStringSync();
        final codeOnly = raw
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        expect(codeOnly, isNot(contains('dart:io')));
        expect(codeOnly, isNot(contains('dart:ffi')));
        expect(codeOnly, isNot(contains('dart:isolate')));
        expect(codeOnly, isNot(contains('dart:html')));
        expect(codeOnly, isNot(contains('package:flutter/material.dart')));
        expect(codeOnly, isNot(contains('package:studio_sdk/studio_sdk.dart')));
        expect(codeOnly, isNot(contains('Color(0x')));
        expect(codeOnly, isNot(contains('showDialog')));
        expect(codeOnly, isNot(contains('AlertDialog')));
        expect(codeOnly, isNot(contains('SimpleDialog')));
        expect(codeOnly, isNot(contains('showModalBottomSheet')));
        expect(codeOnly, isNot(contains('DateTime.now')));
        expect(codeOnly, isNot(contains('Timer.')));
        expect(
          CrossDeviceLeaseWatchdogStrip.permanentHonestyLocks,
          containsAll(<String>[
            'directRtcAvailable=false',
            'sixPlatformVerified=false',
            'previewExportConsistent=false',
            'i023Closed=false',
            'physicalDeviceVerified=false',
          ]),
        );
      },
    );
  });
}
