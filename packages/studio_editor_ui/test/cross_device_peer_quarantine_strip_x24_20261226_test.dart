import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_peer_quarantine_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_peer_quarantine_planner.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

ComputePeerCapabilityProfile _peer(String id, {int maxJobs = 4}) {
  return ComputePeerCapabilityProfile(
    peerId: id,
    online: true,
    acceptsRemoteJobs: true,
    hasLgplHardwareLane: true,
    hasLgplCpuLane: true,
    gplBlocked: false,
    activeJobs: 0,
    maxConcurrentJobs: maxJobs,
    realDeviceVerified: false,
  );
}

ComputeSessionLeaseWatchdogReport _watchdog({
  required List<ComputePeerCapabilityProfile> peers,
  required List<ComputePeerHeartbeatSample> heartbeats,
  int nowMs = 20000,
  String sessionId = 'sess-x24',
}) {
  final plan = ComputeWorkloadPartitionPlanner.plan(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
    peers: peers,
    request: const ComputeWorkloadPartitionRequest(
      workloadId: 'wl-x24-01',
      kind: ComputeWorkloadKind.renderSegment,
      totalDurationUs: 2000000,
      targetChunkDurationUs: 1000000,
      minChunkDurationUs: 500000,
      maxChunks: 4,
    ),
  );
  final assembly = ComputeWorkloadChunkAssembler.fromPlan(plan).buildReport();
  return ComputeSessionLeaseWatchdog.evaluate(
    partitionPlan: plan,
    assemblyReport: assembly,
    peers: peers,
    heartbeats: heartbeats,
    activeLeases: const <ComputeChunkLeaseSample>[],
    nowMs: nowMs,
    heartbeatTimeoutMs: 3000,
    chunkLeaseTtlMs: 4000,
  );
}

const _defaultPolicy = ComputePeerQuarantinePolicy(
  baseCooldownMs: 5000,
  maxCooldownMs: 60000,
  requiredHealthyHeartbeatsForReadmission: 3,
  maxEvacuationsBeforeManualHold: 3,
  probationMaxConcurrentJobs: 1,
);

Widget _wrapBay(Widget child, {double width = 1000, double height = 900}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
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
  group('Slice X24: CrossDevicePeerQuarantineStrip CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 5-state statusBadgeKey with liveRegion & Fail-Closed hides copy controls',
      (WidgetTester tester) async {
        // 1. All eligible -> 全员可调度
        final eligiblePeers = <ComputePeerCapabilityProfile>[_peer('peer-ok')];
        final eligibleWd = _watchdog(
          peers: eligiblePeers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-ok', lastHeartbeatMs: 19500),
          ],
        );
        await tester.pumpWidget(
          _wrapBay(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: eligibleWd,
              peers: eligiblePeers,
              policy: _defaultPolicy,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_peer_quarantine_strip')), findsOneWidget);
        expect(find.byKey(CrossDevicePeerQuarantineStrip.statusBadgeKey), findsOneWidget);
        expect(find.text('全员可调度'), findsOneWidget);
        expect(find.byKey(CrossDevicePeerQuarantineStrip.copySummaryKey), findsOneWidget);
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
        expect(find.text('仅限云端 Linux 本机验证'), findsOneWidget);
        expect(find.text('未完成六端真机验收'), findsOneWidget);

        // Verify liveRegion Semantics on statusBadgeKey.
        final statusSemantics = tester.widget<Semantics>(
          find.ancestor(
            of: find.byKey(CrossDevicePeerQuarantineStrip.statusBadgeKey),
            matching: find.byType(Semantics),
          ).first,
        );
        expect(statusSemantics.properties.liveRegion, isTrue);

        // 2. Probation present -> 观察期受限
        final probPeers = <ComputePeerCapabilityProfile>[
          _peer('peer-ok'),
          _peer('peer-prob'),
        ];
        final probWd = _watchdog(
          peers: probPeers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-ok', lastHeartbeatMs: 19500),
            ComputePeerHeartbeatSample(peerId: 'peer-prob', lastHeartbeatMs: 19500),
          ],
        );
        await tester.pumpWidget(
          _wrapBay(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: probWd,
              peers: probPeers,
              priorHistories: const <ComputePeerQuarantineHistory>[
                ComputePeerQuarantineHistory(
                  peerId: 'peer-prob',
                  consecutiveEvacuations: 1,
                  consecutiveHealthyHeartbeats: 1,
                  quarantinedUntilMs: 15000,
                  lastEvacuatedAtMs: 10000,
                ),
              ],
              policy: _defaultPolicy,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('观察期受限'), findsOneWidget);

        // 3. Quarantined present -> 隔离退避中
        final quarPeers = <ComputePeerCapabilityProfile>[
          _peer('peer-ok'),
          _peer('peer-q'),
        ];
        final quarWd = _watchdog(
          peers: quarPeers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-ok', lastHeartbeatMs: 19500),
            ComputePeerHeartbeatSample(peerId: 'peer-q', lastHeartbeatMs: 1000),
          ],
        );
        await tester.pumpWidget(
          _wrapBay(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: quarWd,
              peers: quarPeers,
              policy: _defaultPolicy,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(CrossDevicePeerQuarantineStrip.statusBadgeKey),
            matching: find.text('隔离退避中'),
          ),
          findsOneWidget,
        );

        // 4. Manual hold present -> 存在人工冻结
        final holdPeers = <ComputePeerCapabilityProfile>[
          _peer('peer-ok'),
          _peer('peer-hold'),
        ];
        final holdWd = _watchdog(
          peers: holdPeers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-ok', lastHeartbeatMs: 19500),
            ComputePeerHeartbeatSample(peerId: 'peer-hold', lastHeartbeatMs: 1000),
          ],
        );
        await tester.pumpWidget(
          _wrapBay(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: holdWd,
              peers: holdPeers,
              priorHistories: const <ComputePeerQuarantineHistory>[
                ComputePeerQuarantineHistory(
                  peerId: 'peer-hold',
                  consecutiveEvacuations: 2,
                  consecutiveHealthyHeartbeats: 0,
                  quarantinedUntilMs: 18000,
                  lastEvacuatedAtMs: 12000,
                ),
              ],
              policy: _defaultPolicy,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('存在人工冻结'), findsOneWidget);

        // 5. Fail-Closed invalid policy -> 校验阻断, hides copySummaryKey & copiedBadgeKey
        await tester.pumpWidget(
          _wrapBay(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: eligibleWd,
              peers: eligiblePeers,
              policy: const ComputePeerQuarantinePolicy(
                baseCooldownMs: 0,
                maxCooldownMs: 60000,
                requiredHealthyHeartbeatsForReadmission: 2,
                maxEvacuationsBeforeManualHold: 3,
                probationMaxConcurrentJobs: 1,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('xd10_peer_quarantine_error_card')), findsOneWidget);
        expect(find.byKey(CrossDevicePeerQuarantineStrip.statusBadgeKey), findsOneWidget);
        expect(find.text('校验阻断'), findsOneWidget);
        expect(find.byKey(CrossDevicePeerQuarantineStrip.copySummaryKey), findsNothing);
        expect(find.byKey(CrossDevicePeerQuarantineStrip.copiedBadgeKey), findsNothing);
        expect(find.text('直接 RTC 不可用（托管网络策略）'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 5-state filter chips expose Semantics(button, selected) & render surfaceRaised filterEmptyKey on zero match',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[_peer('peer-a')];
        final wd = _watchdog(
          peers: peers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-a', lastHeartbeatMs: 19500),
          ],
        );

        await tester.pumpWidget(
          _wrapBay(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: wd,
              peers: peers,
              policy: _defaultPolicy,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final allChip = find.byKey(const Key('xd10_peer_quarantine_filter_all'));
        final holdChip = find.byKey(
          const Key('xd10_peer_quarantine_filter_manual_hold'),
        );

        Semantics semanticsFor(Finder f) => tester.widget<Semantics>(
              find.ancestor(of: f, matching: find.byType(Semantics)).first,
            );
        expect(semanticsFor(allChip).properties.button, isTrue);
        expect(semanticsFor(allChip).properties.selected, isTrue);
        expect(semanticsFor(holdChip).properties.selected, isFalse);

        await tester.tap(holdChip);
        await tester.pumpAndSettle();

        expect(semanticsFor(holdChip).properties.selected, isTrue);
        expect(
          find.byKey(CrossDevicePeerQuarantineStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(find.text('peer-a'), findsNothing);

        await tester.tap(allChip);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CrossDevicePeerQuarantineStrip.filterEmptyKey),
          findsNothing,
        );
        expect(find.text('peer-a'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic zero-clock quarantine summary, one-tap copy & multi-route timer-free auto-reset',
      (WidgetTester tester) async {
        String? copiedClipboard;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedClipboard = (call.arguments as Map<dynamic, dynamic>)['text']
                as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final peers = <ComputePeerCapabilityProfile>[
          _peer('peer-ok'),
          _peer('peer-prob'),
        ];
        final wd1 = _watchdog(
          peers: peers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-ok', lastHeartbeatMs: 19500),
            ComputePeerHeartbeatSample(peerId: 'peer-prob', lastHeartbeatMs: 19500),
          ],
          nowMs: 20000,
        );
        final priorHistories = const <ComputePeerQuarantineHistory>[
          ComputePeerQuarantineHistory(
            peerId: 'peer-prob',
            consecutiveEvacuations: 1,
            consecutiveHealthyHeartbeats: 1,
            quarantinedUntilMs: 15000,
            lastEvacuatedAtMs: 10000,
          ),
        ];

        final report = ComputeSessionPeerQuarantinePlanner.evaluate(
          watchdogReport: wd1,
          peers: peers,
          priorHistories: priorHistories,
          policy: _defaultPolicy,
        );
        final summaryA =
            CrossDevicePeerQuarantineStrip.buildDeterministicQuarantineSummary(
          report,
        );
        final summaryB =
            CrossDevicePeerQuarantineStrip.buildDeterministicQuarantineSummary(
          report,
        );
        expect(summaryA, equals(summaryB));
        expect(summaryA, contains(report.quarantineSha256));
        expect(summaryA, contains(report.sourceWatchdogSha256));
        expect(summaryA, contains('peer-ok'));
        expect(summaryA, contains('peer-prob'));
        for (final lock in CrossDevicePeerQuarantineStrip.permanentHonestyLocks) {
          expect(summaryA, contains(lock));
        }

        await tester.pumpWidget(
          _wrapBay(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: wd1,
              peers: peers,
              priorHistories: priorHistories,
              policy: _defaultPolicy,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap copy -> clipboard receives summary & copiedBadgeKey appears.
        await tester.tap(find.byKey(CrossDevicePeerQuarantineStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(copiedClipboard, equals(summaryA));
        expect(find.byKey(CrossDevicePeerQuarantineStrip.copiedBadgeKey), findsOneWidget);

        // Route 1: switching filter resets copiedBadgeKey.
        await tester.tap(
          find.byKey(const Key('xd10_peer_quarantine_filter_probation')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerQuarantineStrip.copiedBadgeKey), findsNothing);

        // Copy again -> Route 2: toggling SHA-256 resets copiedBadgeKey.
        await tester.tap(find.byKey(CrossDevicePeerQuarantineStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerQuarantineStrip.copiedBadgeKey), findsOneWidget);
        await tester.tap(find.byKey(const Key('xd10_peer_quarantine_hash_toggle')));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerQuarantineStrip.copiedBadgeKey), findsNothing);

        // Copy again -> Route 3: didUpdateWidget resets copiedBadgeKey.
        await tester.tap(find.byKey(CrossDevicePeerQuarantineStrip.copySummaryKey));
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerQuarantineStrip.copiedBadgeKey), findsOneWidget);

        final wd2 = _watchdog(
          peers: peers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-ok', lastHeartbeatMs: 20500),
            ComputePeerHeartbeatSample(peerId: 'peer-prob', lastHeartbeatMs: 20500),
          ],
          nowMs: 21000,
        );
        await tester.pumpWidget(
          _wrapBay(
            CrossDevicePeerQuarantineStrip(
              watchdogReport: wd2,
              peers: peers,
              priorHistories: priorHistories,
              policy: _defaultPolicy,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(CrossDevicePeerQuarantineStrip.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final peers = <ComputePeerCapabilityProfile>[
          _peer('peer-ok'),
          _peer('peer-prob'),
          _peer('peer-q'),
        ];
        final wd = _watchdog(
          peers: peers,
          heartbeats: const <ComputePeerHeartbeatSample>[
            ComputePeerHeartbeatSample(peerId: 'peer-ok', lastHeartbeatMs: 19500),
            ComputePeerHeartbeatSample(peerId: 'peer-prob', lastHeartbeatMs: 19500),
            ComputePeerHeartbeatSample(peerId: 'peer-q', lastHeartbeatMs: 1000),
          ],
        );
        final histories = const <ComputePeerQuarantineHistory>[
          ComputePeerQuarantineHistory(
            peerId: 'peer-prob',
            consecutiveEvacuations: 1,
            consecutiveHealthyHeartbeats: 1,
            quarantinedUntilMs: 15000,
            lastEvacuatedAtMs: 10000,
          ),
        ];

        final touchKeys = <Key>[
          CrossDevicePeerQuarantineStrip.copySummaryKey,
          const Key('xd10_peer_quarantine_hash_toggle'),
          const Key('xd10_peer_quarantine_filter_all'),
          const Key('xd10_peer_quarantine_filter_eligible'),
          const Key('xd10_peer_quarantine_filter_probation'),
          const Key('xd10_peer_quarantine_filter_quarantined'),
          const Key('xd10_peer_quarantine_filter_manual_hold'),
          const Key('xd10_peer_quarantine_peer_peer-ok'),
        ];

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrapBay(
              CrossDevicePeerQuarantineStrip(
                watchdogReport: wd,
                peers: peers,
                priorHistories: histories,
                policy: _defaultPolicy,
              ),
              width: size.width,
              height: size.height,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'overflow at $size');
          for (final k in touchKeys) {
            final s = tester.getSize(find.byKey(k));
            expect(s.width, greaterThanOrEqualTo(48.0), reason: '$k width at $size');
            expect(s.height, greaterThanOrEqualTo(48.0), reason: '$k height at $size');
          }
        }
      },
    );

    test('T5: static Web-safe & UI redline guard on lib/cross_device_peer_quarantine_strip.dart', () {
      final file = File('lib/cross_device_peer_quarantine_strip.dart');
      expect(file.existsSync(), isTrue);
      final raw = file.readAsStringSync();
      final noComments = raw
          .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
          .replaceAll(RegExp(r'//.*'), '');

      final forbidden = <RegExp>[
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r'dart:io'),
        RegExp(r'dart:ffi'),
        RegExp(r'dart:isolate'),
        RegExp(r'dart:html'),
        RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        RegExp(r'showDialog'),
        RegExp(r'AlertDialog'),
        RegExp(r'SimpleDialog'),
        RegExp(r'showModalBottomSheet'),
        RegExp(r'\bDialog\b'),
        RegExp(r'Color\(0x'),
        RegExp(r'DateTime\.now'),
        RegExp(r'Timer\.'),
      ];
      for (final pattern in forbidden) {
        expect(
          pattern.hasMatch(noComments),
          isFalse,
          reason: 'Forbidden pattern matched: ${pattern.pattern}',
        );
      }

      expect(
        CrossDevicePeerQuarantineStrip.permanentHonestyLocks,
        containsAll(const <String>[
          'directRtcAvailable=false',
          'sixPlatformVerified=false',
          'previewExportConsistent=false',
          'i023Closed=false',
          'physicalDeviceVerified=false',
        ]),
      );
    });
  });
}
