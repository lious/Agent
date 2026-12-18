import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

Map<String, Object?> _validLiveJson({
  required String sessionId,
  required String role,
  required int connectedPeers,
  required String mode,
  String? fallbackReason,
}) => <String, Object?>{
  'sessionId': sessionId,
  'localRole': role,
  'connectedPeerCount': connectedPeers,
  'availableRemoteWorkerCount': mode == 'peerOffload' ? 1 : 0,
  'executionMode': mode,
  'directRtcAvailable': false,
  'directRtcPolicyReason': 'MANAGED_NETWORK_DIRECT_RTC_DISABLED',
  'fallbackReason': ?fallbackReason,
  'jobs': <Object?>[],
};

void main() {
  testWidgets(
    'T1: valid computeLiveEvents stream keeps rejectedComputeEventCount=0 and honest directRtcAvailable=false',
    (tester) async {
      final liveEvents = StreamController<Map<String, Object?>>.broadcast();
      addTearDown(liveEvents.close);

      final controllers = ShellPanelControllers(
        computeLiveEvents: liveEvents.stream,
      );
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: controllers.buildPanel(StudioFeatureEntry.devicePairing),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      liveEvents.add(
        _validLiveJson(
          sessionId: 'sess-b7-ok',
          role: 'coordinator',
          connectedPeers: 1,
          mode: 'peerOffload',
        ),
      );
      await tester.pumpAndSettle();

      expect(controllers.rejectedComputeEventCount, 0);
      expect(controllers.lastComputeLiveError, isNull);
      expect(find.textContaining('sess-b7-ok'), findsOneWidget);
      expect(find.textContaining('directRtcAvailable: false'), findsOneWidget);
      expect(find.byKey(const Key('compute-live-alert-banner')), findsNothing);
    },
  );

  testWidgets(
    'T2: forged directRtcAvailable=true and malformed frames increment rejectedComputeEventCount, preserve snapshot, and render alert banner',
    (tester) async {
      final liveEvents = StreamController<Map<String, Object?>>.broadcast();
      addTearDown(liveEvents.close);

      final controllers = ShellPanelControllers(
        computeLiveEvents: liveEvents.stream,
      );
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: controllers.buildPanel(StudioFeatureEntry.devicePairing),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      liveEvents.add(
        _validLiveJson(
          sessionId: 'sess-b7-safe',
          role: 'coordinator',
          connectedPeers: 2,
          mode: 'peerOffload',
        ),
      );
      await tester.pumpAndSettle();

      liveEvents.add(<String, Object?>{
        ..._validLiveJson(
          sessionId: 'sess-forged',
          role: 'coordinator',
          connectedPeers: 2,
          mode: 'peerOffload',
        ),
        'directRtcAvailable': true,
      });
      await tester.pumpAndSettle();

      expect(controllers.rejectedComputeEventCount, 1);
      expect(controllers.lastComputeLiveError?.code, 'DIRECT_RTC_POLICY_DISABLED');
      expect(controllers.computeScheduleNotifier.value.sessionId, 'sess-b7-safe');
      expect(find.byKey(const Key('compute-live-alert-banner')), findsOneWidget);
      expect(find.textContaining('已隔离'), findsOneWidget);
      expect(find.textContaining('1'), findsWidgets);

      liveEvents.add(<String, Object?>{'broken': true});
      await tester.pumpAndSettle();

      expect(controllers.rejectedComputeEventCount, 2);
      expect(controllers.computeScheduleNotifier.value.sessionId, 'sess-b7-safe');
      expect(find.textContaining('sess-b7-safe'), findsOneWidget);
      expect(find.textContaining('sess-forged'), findsNothing);
    },
  );

  testWidgets(
    'T3: clearComputeLiveError clears banner message while retaining cumulative count, manual refresh works with >=48dp targets, and dispose cleans up',
    (tester) async {
      final liveEvents = StreamController<Map<String, Object?>>.broadcast();
      addTearDown(liveEvents.close);

      final controllers = ShellPanelControllers(
        computeLiveEvents: liveEvents.stream,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: controllers.buildPanel(StudioFeatureEntry.devicePairing),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      liveEvents.add(<String, Object?>{
        ..._validLiveJson(
          sessionId: 'sess-bad',
          role: 'coordinator',
          connectedPeers: 1,
          mode: 'peerOffload',
        ),
        'directRtcAvailable': true,
      });
      await tester.pumpAndSettle();

      final clearBtn = find.byKey(const Key('compute-live-clear-error-button'));
      final refreshBtn = find.byKey(const Key('compute-live-refresh-button'));
      expect(clearBtn, findsOneWidget);
      expect(refreshBtn, findsOneWidget);

      expect(tester.getSize(clearBtn).height, greaterThanOrEqualTo(48.0));
      expect(tester.getSize(refreshBtn).height, greaterThanOrEqualTo(48.0));

      await tester.tap(clearBtn);
      await tester.pumpAndSettle();

      expect(controllers.lastComputeLiveError, isNull);
      expect(controllers.rejectedComputeEventCount, 1);

      await tester.tap(refreshBtn);
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      controllers.dispose();
      liveEvents.add(<String, Object?>{'broken': 'after-dispose'});
      await tester.pump();
      expect(controllers.rejectedComputeEventCount, 1);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );
}
