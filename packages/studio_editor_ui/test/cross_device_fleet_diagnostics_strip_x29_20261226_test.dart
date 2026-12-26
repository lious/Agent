import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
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

ComputeSessionDiagnosticsFleetSummary _emptySummary() {
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-x29-empty',
    peers: const <ComputePeerDiagnosticsSummary>[],
    acceptedEnvelopeCount: 0,
    rejectedEnvelopeCount: 0,
    receiverClosed: false,
    nowMs: 100000,
  );
}

ComputeSessionDiagnosticsFleetSummary _healthySummary({
  String sessionId = 'sess-x29-healthy',
}) {
  final pA = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-alpha',
    sequenceNumber: 7,
    emittedAtMs: 99000,
    snapshotDigest: 'aaaaaaaaaaaa11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final pB = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-beta',
    sequenceNumber: 4,
    emittedAtMs: 98500,
    snapshotDigest: 'bbbbbbbbbbbb11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: sessionId,
    peers: <ComputePeerDiagnosticsSummary>[pA, pB],
    acceptedEnvelopeCount: 12,
    rejectedEnvelopeCount: 0,
    receiverClosed: false,
    nowMs: 100000,
  );
}

ComputeSessionDiagnosticsFleetSummary _degradedNoViolationSummary() {
  final pFresh = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-fresh',
    sequenceNumber: 3,
    emittedAtMs: 99200,
    snapshotDigest: 'cccccccccccc11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final pStale = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-stale',
    sequenceNumber: 2,
    emittedAtMs: 60000,
    snapshotDigest: 'dddddddddddd11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-x29-degraded',
    peers: <ComputePeerDiagnosticsSummary>[pFresh, pStale],
    acceptedEnvelopeCount: 9,
    rejectedEnvelopeCount: 1,
    receiverClosed: false,
    nowMs: 100000,
  );
}

ComputeSessionDiagnosticsFleetSummary _policyViolationSummary() {
  final pViolation = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-violator',
    sequenceNumber: 5,
    emittedAtMs: 99500,
    snapshotDigest: 'eeeeeeeeeeee11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': true},
    nowMs: 100000,
  );
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-x29-violation',
    peers: <ComputePeerDiagnosticsSummary>[pViolation],
    acceptedEnvelopeCount: 5,
    rejectedEnvelopeCount: 2,
    receiverClosed: false,
    nowMs: 100000,
  );
}

void main() {
  group('Slice X29: CrossDeviceFleetDiagnosticsStrip CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 5-state liveRegion statusBadgeKey & Fail-Closed hides copy when summary is null',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          // 1. null summary -> Fail-Closed hide copySummaryKey
          await tester.pumpWidget(
            _wrap(const CrossDeviceFleetDiagnosticsStrip(summary: null)),
          );
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.stripKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.statusBadgeKey),
            findsOneWidget,
          );
          expect(find.text('状态：暂无集群摘要'), findsOneWidget);
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.copySummaryKey),
            findsNothing,
          );
          final nullBadgeNode = tester.getSemantics(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.statusBadgeKey),
          );
          expect(nullBadgeNode.flagsCollection.isLiveRegion, isTrue);

          // 2. empty summary
          await tester.pumpWidget(
            _wrap(CrossDeviceFleetDiagnosticsStrip(summary: _emptySummary())),
          );
          expect(find.text('状态：集群空载'), findsOneWidget);
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.copySummaryKey),
            findsOneWidget,
          );

          // 3. healthy summary
          await tester.pumpWidget(
            _wrap(CrossDeviceFleetDiagnosticsStrip(summary: _healthySummary())),
          );
          expect(find.text('状态：集群健康'), findsOneWidget);
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.toggleKey),
            findsOneWidget,
          );

          // 4. degraded summary (no policy violation)
          await tester.pumpWidget(
            _wrap(
              CrossDeviceFleetDiagnosticsStrip(
                summary: _degradedNoViolationSummary(),
              ),
            ),
          );
          expect(find.text('状态：集群降级'), findsOneWidget);

          // 5. policyViolation summary
          await tester.pumpWidget(
            _wrap(
              CrossDeviceFleetDiagnosticsStrip(
                summary: _policyViolationSummary(),
              ),
            ),
          );
          expect(find.text('状态：策略违例阻断'), findsOneWidget);
          final vioBadgeNode = tester.getSemantics(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.statusBadgeKey),
          );
          expect(vioBadgeNode.flagsCollection.isLiveRegion, isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: exposes MergeSemantics + Semantics(button, selected) on toggle, filter chips & copy button',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrap(
              CrossDeviceFleetDiagnosticsStrip(
                summary: _degradedNoViolationSummary(),
                initiallyExpanded: false,
              ),
            ),
          );

          final toggleFinder = find.byKey(
            CrossDeviceFleetDiagnosticsStrip.toggleKey,
          );
          var toggleSem = tester.getSemantics(toggleFinder);
          expect(toggleSem.flagsCollection.isButton, isTrue);
          expect(toggleSem.flagsCollection.isSelected, Tristate.isFalse);

          await tester.tap(toggleFinder);
          await tester.pump();

          toggleSem = tester.getSemantics(toggleFinder);
          expect(toggleSem.flagsCollection.isSelected, Tristate.isTrue);

          final allFinder = find.byKey(
            CrossDeviceFleetDiagnosticsStrip.filterAllKey,
          );
          final anomalyFinder = find.byKey(
            CrossDeviceFleetDiagnosticsStrip.filterAnomalyKey,
          );
          expect(
            tester.getSemantics(allFinder).flagsCollection.isButton,
            isTrue,
          );
          expect(
            tester.getSemantics(allFinder).flagsCollection.isSelected,
            Tristate.isTrue,
          );
          expect(
            tester.getSemantics(anomalyFinder).flagsCollection.isSelected,
            Tristate.isFalse,
          );

          await tester.tap(anomalyFinder);
          await tester.pump();

          expect(
            tester.getSemantics(allFinder).flagsCollection.isSelected,
            Tristate.isFalse,
          );
          expect(
            tester.getSemantics(anomalyFinder).flagsCollection.isSelected,
            Tristate.isTrue,
          );

          final copyFinder = find.byKey(
            CrossDeviceFleetDiagnosticsStrip.copySummaryKey,
          );
          expect(
            tester.getSemantics(copyFinder).flagsCollection.isButton,
            isTrue,
          );
          expect(
            tester.getSemantics(copyFinder).flagsCollection.isSelected,
            Tristate.isFalse,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary, one-tap clipboard copy & multi-route timer-free auto-reset',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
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

        final summaryA = _degradedNoViolationSummary();
        final det1 =
            CrossDeviceFleetDiagnosticsStrip.buildDeterministicFleetSummary(
          summaryA,
        );
        final det2 =
            CrossDeviceFleetDiagnosticsStrip.buildDeterministicFleetSummary(
          summaryA,
        );
        expect(det1, equals(det2));
        expect(det1, contains('sessionId=${summaryA.sessionId}'));
        expect(det1, contains('fleetHealth=degraded'));
        expect(det1, contains('summaryDigest=${summaryA.summaryDigest}'));
        for (final lock
            in CrossDeviceFleetDiagnosticsStrip.permanentHonestyLocks) {
          expect(det1, contains(lock));
        }

        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrap(
              CrossDeviceFleetDiagnosticsStrip(
                summary: summaryA,
                initiallyExpanded: true,
              ),
            ),
          );

          final copyFinder = find.byKey(
            CrossDeviceFleetDiagnosticsStrip.copySummaryKey,
          );
          await tester.tap(copyFinder);
          await tester.pump();

          expect(lastCopied, equals(det1));
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.copiedBadgeKey),
            findsOneWidget,
          );
          final copiedNode = tester.getSemantics(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.copiedBadgeKey),
          );
          expect(copiedNode.flagsCollection.isLiveRegion, isTrue);

          // Route 1: switching filter chip resets copied badge without Timer
          await tester.tap(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.filterAnomalyKey),
          );
          await tester.pump();
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again -> Route 2: toggling expand/collapse resets copied badge
          await tester.tap(copyFinder);
          await tester.pump();
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.toggleKey),
          );
          await tester.pump();
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again -> Route 3: didUpdateWidget updating summary resets copied badge
          await tester.tap(copyFinder);
          await tester.pump();
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.pumpWidget(
            _wrap(
              CrossDeviceFleetDiagnosticsStrip(
                summary: _healthySummary(sessionId: 'sess-x29-updated'),
                initiallyExpanded: false,
              ),
            ),
          );
          expect(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.copiedBadgeKey),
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
        final summary = _degradedNoViolationSummary();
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
              CrossDeviceFleetDiagnosticsStrip(
                summary: summary,
                initiallyExpanded: true,
              ),
            ),
          );
          expect(tester.takeException(), isNull);

          for (final key in const <Key>[
            CrossDeviceFleetDiagnosticsStrip.copySummaryKey,
            CrossDeviceFleetDiagnosticsStrip.toggleKey,
            CrossDeviceFleetDiagnosticsStrip.filterAllKey,
            CrossDeviceFleetDiagnosticsStrip.filterAnomalyKey,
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
          CrossDeviceFleetDiagnosticsStrip.permanentHonestyLocks,
          equals(const <String>[
            'directRtcAvailable=false',
            'verifiedOnCloudLinuxOnly=true',
            'sixPlatformVerified=false',
            'physicalDeviceVerified=false',
            'previewExportConsistent=false',
          ]),
        );

        final src = File(
          'lib/cross_device_fleet_diagnostics_strip.dart',
        ).readAsStringSync();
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
            pattern.hasMatch(src),
            isFalse,
            reason: 'Forbidden pattern matched: ${pattern.pattern}',
          );
        }
      },
    );
  });
}
