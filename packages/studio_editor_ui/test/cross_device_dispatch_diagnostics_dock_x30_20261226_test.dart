import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: child,
      ),
    ),
  );
}

ComputePeerCapabilityProfile _onlinePeer(String id) {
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

ComputeSessionDiagnosticsSnapshot _sampleSnapshot() {
  final coordinator = ComputeSessionCoordinator(
    sessionId: 'sess-x30',
    localRole: ComputeSessionRole.coordinator,
    initialPeers: <ComputePeerCapabilityProfile>[_onlinePeer('p1')],
  );
  return ComputeSessionDiagnosticsAdapter.project(coordinator: coordinator);
}

ComputeSessionDiagnosticsFleetSummary _policyViolationFleet() {
  final pViolation = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-violator',
    sequenceNumber: 1,
    emittedAtMs: 99500,
    snapshotDigest: 'eeeeeeeeeeee11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': true},
    nowMs: 100000,
  );
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-x30-alert',
    peers: <ComputePeerDiagnosticsSummary>[pViolation],
    acceptedEnvelopeCount: 1,
    rejectedEnvelopeCount: 1,
    receiverClosed: false,
    nowMs: 100000,
  );
}

void main() {
  group('Slice X30: CrossDeviceDispatchDiagnosticsDock CapCut polish', () {
    testWidgets(
      'T1: preserves supportedStripCount==11 & legacy Keys, renders 5-state liveRegion statusBadgeKey & Fail-Closed hides copy when standalone',
      (WidgetTester tester) async {
        expect(CrossDeviceDispatchDiagnosticsDock.supportedStripCount, 11);
        final handle = tester.ensureSemantics();
        try {
          // 1. Standalone / not collected -> Fail-Closed hide copySummaryKey
          await tester.pumpWidget(
            _wrap(
              const CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x30-1',
                localRole: ComputeSessionRole.standalone,
                connectedPeerCount: 0,
                data: null,
              ),
            ),
          );
          expect(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.dockKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.statusBadgeKey),
            findsOneWidget,
          );
          expect(find.text('状态：单机未采集'), findsOneWidget);
          expect(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.copySummaryKey),
            findsNothing,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CrossDeviceDispatchDiagnosticsDock.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // 2. Idle ready (coordinator configured, no peers/artifacts yet)
          await tester.pumpWidget(
            _wrap(
              const CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x30-2',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 0,
                data: CrossDeviceDiagnosticsData(
                  initialRole: ComputeSessionRole.coordinator,
                ),
              ),
            ),
          );
          expect(find.text('状态：空载就绪'), findsOneWidget);
          expect(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.copySummaryKey),
            findsOneWidget,
          );

          // 3. Collaborative online (peers present, no alert, no live stream)
          await tester.pumpWidget(
            _wrap(
              CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x30-3',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 1,
                data: CrossDeviceDiagnosticsData(
                  initialRole: ComputeSessionRole.coordinator,
                  peers: <ComputePeerCapabilityProfile>[_onlinePeer('p1')],
                ),
              ),
            ),
          );
          expect(find.text('状态：协同在线'), findsOneWidget);

          // 4. Live stream running
          final notifier = ValueNotifier<CrossDeviceDispatchLiveBundle?>(
            CrossDeviceDispatchLiveBundle(
              data: CrossDeviceDiagnosticsData(
                initialRole: ComputeSessionRole.coordinator,
                peers: <ComputePeerCapabilityProfile>[_onlinePeer('p1')],
              ),
              diagnosticsSnapshot: _sampleSnapshot(),
            ),
          );
          addTearDown(notifier.dispose);
          await tester.pumpWidget(
            _wrap(
              CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x30-4',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 1,
                bundleListenable: notifier,
              ),
            ),
          );
          expect(find.text('状态：实时流运行'), findsOneWidget);

          // 5. Alert (policy violation)
          await tester.pumpWidget(
            _wrap(
              CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x30-5',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 1,
                data: CrossDeviceDiagnosticsData(
                  initialRole: ComputeSessionRole.coordinator,
                  fleetSummary: _policyViolationFleet(),
                ),
              ),
            ),
          );
          expect(find.text('状态：协同告警'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(CrossDeviceDispatchDiagnosticsDock.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: exposes MergeSemantics + Semantics(button, selected) on all 6 interactive controls',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 2000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        var resetTapped = 0;
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrap(
              CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x30-t2',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 1,
                initiallyExpanded: false,
                data: CrossDeviceDiagnosticsData(
                  initialRole: ComputeSessionRole.coordinator,
                  peers: <ComputePeerCapabilityProfile>[_onlinePeer('p1')],
                ),
                diagnosticsSnapshot: _sampleSnapshot(),
                onResetLiveTelemetry: () => resetTapped++,
              ),
            ),
          );

          // 1. toggleHeaderKey
          final toggleFinder = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey,
          );
          expect(
            tester.getSemantics(toggleFinder).flagsCollection.isButton,
            isTrue,
          );
          expect(
            tester.getSemantics(toggleFinder).flagsCollection.isSelected,
            Tristate.isFalse,
          );
          await tester.tap(toggleFinder);
          await tester.pump();
          expect(
            tester.getSemantics(toggleFinder).flagsCollection.isSelected,
            Tristate.isTrue,
          );

          // 2. copySummaryKey
          final copySummaryFinder = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.copySummaryKey,
          );
          expect(
            tester.getSemantics(copySummaryFinder).flagsCollection.isButton,
            isTrue,
          );
          expect(
            tester.getSemantics(copySummaryFinder).flagsCollection.isSelected,
            Tristate.isFalse,
          );

          // 3. resetLiveButtonKey
          final resetFinder = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey,
          );
          expect(
            tester.getSemantics(resetFinder).flagsCollection.isButton,
            isTrue,
          );
          await tester.tap(resetFinder);
          await tester.pump();
          expect(resetTapped, 1);

          // 4. evidenceToggleKey
          final evidenceToggleFinder = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.evidenceToggleKey,
          );
          expect(
            tester.getSemantics(evidenceToggleFinder).flagsCollection.isButton,
            isTrue,
          );
          expect(
            tester
                .getSemantics(evidenceToggleFinder)
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
          await tester.tap(evidenceToggleFinder);
          await tester.pump();
          expect(
            tester
                .getSemantics(evidenceToggleFinder)
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );

          // 5. evidenceCopyButtonKey
          final evidenceCopyFinder = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.evidenceCopyButtonKey,
          );
          expect(
            tester.getSemantics(evidenceCopyFinder).flagsCollection.isButton,
            isTrue,
          );
          expect(
            tester.getSemantics(evidenceCopyFinder).flagsCollection.isSelected,
            Tristate.isFalse,
          );
          await tester.tap(evidenceCopyFinder);
          await tester.pump();
          expect(
            tester.getSemantics(evidenceCopyFinder).flagsCollection.isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CrossDeviceDispatchDiagnosticsDock.evidenceCopiedBadgeKey,
                  ),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // 6. digestToggleKey
          final digestToggleFinder = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.digestToggleKey,
          );
          await tester.ensureVisible(digestToggleFinder);
          await tester.pump();
          expect(
            tester.getSemantics(digestToggleFinder).flagsCollection.isButton,
            isTrue,
          );
          expect(
            tester.getSemantics(digestToggleFinder).flagsCollection.isSelected,
            Tristate.isFalse,
          );
          await tester.tap(digestToggleFinder);
          await tester.pump();
          expect(
            tester.getSemantics(digestToggleFinder).flagsCollection.isSelected,
            Tristate.isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary, one-tap clipboard copy & multi-route timer-free auto-reset',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        String? lastCopied;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            lastCopied = args['text'] as String?;
            return null;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final dataA = CrossDeviceDiagnosticsData(
          initialRole: ComputeSessionRole.coordinator,
          peers: <ComputePeerCapabilityProfile>[_onlinePeer('p1')],
        );
        final det1 =
            CrossDeviceDispatchDiagnosticsDock.buildDeterministicDockSummary(
          dataA,
          isLiveStreamBound: false,
          activeStripCount: 0,
        );
        final det2 =
            CrossDeviceDispatchDiagnosticsDock.buildDeterministicDockSummary(
          dataA,
          isLiveStreamBound: false,
          activeStripCount: 0,
        );
        expect(det1, equals(det2));
        expect(det1, contains('role=coordinator'));
        expect(det1, contains('peerCount=1'));
        for (final lock
            in CrossDeviceDispatchDiagnosticsDock.permanentHonestyLocks) {
          expect(det1, contains(lock));
        }

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrap(
              CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x30-t3',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 1,
                initiallyExpanded: true,
                data: dataA,
                diagnosticsSnapshot: _sampleSnapshot(),
              ),
            ),
          );

          final copyFinder = find.byKey(
            CrossDeviceDispatchDiagnosticsDock.copySummaryKey,
          );
          await tester.tap(copyFinder);
          await tester.pump();
          expect(lastCopied, equals(det1));
          expect(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.copiedBadgeKey),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CrossDeviceDispatchDiagnosticsDock.copiedBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // Route 1: toggling header resets copied badge
          await tester.tap(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey),
          );
          await tester.pump();
          expect(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.copiedBadgeKey),
            findsNothing,
          );

          // Copy again -> Route 2: didUpdateWidget updating data resets copied badge
          await tester.tap(copyFinder);
          await tester.pump();
          expect(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.pumpWidget(
            _wrap(
              CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x30-t3',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 2,
                initiallyExpanded: false,
                data: CrossDeviceDiagnosticsData(
                  initialRole: ComputeSessionRole.coordinator,
                  peers: <ComputePeerCapabilityProfile>[
                    _onlinePeer('p1'),
                    _onlinePeer('p2'),
                  ],
                ),
                diagnosticsSnapshot: _sampleSnapshot(),
              ),
            ),
          );
          expect(
            find.byKey(CrossDeviceDispatchDiagnosticsDock.copiedBadgeKey),
            findsNothing,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrap(
              CrossDeviceDispatchDiagnosticsDock(
                sessionId: 'sess-x30-t4',
                localRole: ComputeSessionRole.coordinator,
                connectedPeerCount: 1,
                initiallyExpanded: true,
                data: CrossDeviceDiagnosticsData(
                  initialRole: ComputeSessionRole.coordinator,
                  peers: <ComputePeerCapabilityProfile>[_onlinePeer('p1')],
                ),
                diagnosticsSnapshot: _sampleSnapshot(),
                onResetLiveTelemetry: () {},
              ),
            ),
          );
          expect(tester.takeException(), isNull);

          for (final key in const <Key>[
            CrossDeviceDispatchDiagnosticsDock.toggleHeaderKey,
            CrossDeviceDispatchDiagnosticsDock.copySummaryKey,
            CrossDeviceDispatchDiagnosticsDock.resetLiveButtonKey,
            CrossDeviceDispatchDiagnosticsDock.evidenceToggleKey,
            CrossDeviceDispatchDiagnosticsDock.evidenceCopyButtonKey,
            CrossDeviceDispatchDiagnosticsDock.digestToggleKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width at $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height at $size',
            );
          }
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test(
      'T5: static Web-safe, redline & 5 permanentHonestyLocks guard',
      () {
        expect(
          CrossDeviceDispatchDiagnosticsDock.permanentHonestyLocks,
          equals(const <String>[
            'directRtcAvailable=false',
            'verifiedOnCloudLinuxOnly=true',
            'sixPlatformVerified=false',
            'physicalDeviceVerified=false',
            'previewExportConsistent=false',
          ]),
        );

        final src = File(
          'lib/cross_device_dispatch_diagnostics_dock.dart',
        ).readAsStringSync();
        final codeLines = src
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');
        final forbidden = <RegExp>[
          RegExp(r'\bdart:io\b'),
          RegExp(r'\bdart:ffi\b'),
          RegExp(r'\bdart:isolate\b'),
          RegExp(r'\bdart:html\b'),
          RegExp(r'package:flutter/material\.dart'),
          RegExp(r'package:studio_sdk/studio_sdk\.dart'),
          RegExp(r'Color\(0x'),
          RegExp(r'\bshowDialog\b'),
          RegExp(r'\bAlertDialog\b'),
          RegExp(r'\bSimpleDialog\b'),
          RegExp(r'\bDialog\b'),
          RegExp(r'\bshowModalBottomSheet\b'),
          RegExp(r'DateTime\.now'),
          RegExp(r'\bTimer\.'),
        ];
        for (final pattern in forbidden) {
          expect(
            pattern.hasMatch(codeLines),
            isFalse,
            reason: 'Forbidden pattern matched: ${pattern.pattern}',
          );
        }
      },
    );
  });
}
