import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/project_asset_lifecycle_controls.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart' as peer_compute;

final _shaB = 'sha256:${'b' * 64}';
final _shaProxy = 'sha256:${'c' * 64}';
final _shaPts = 'sha256:${'d' * 64}';

Map<String, dynamic> _validAppendAssetPayload(doc.ProjectDocument baseDoc) {
  const assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f999';
  const rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c999';
  final asset = <String, dynamic>{
    'contentFingerprint': _shaB,
    'externalLocator': null,
    'id': assetId,
    'kind': 'video',
    'name': 'lifecycle-extra.mp4',
    'originalBlobHash': _shaB,
    'proxyRefs': <Object>[],
    'rightsId': rightsId,
    'status': 'ready',
    'streams': [
      {
        'channelLayout': null,
        'channels': null,
        'codec': 'h264',
        'color': {
          'alpha': 'none',
          'bitDepth': 8,
          'matrix': 'bt709',
          'primaries': 'bt709',
          'range': 'limited',
          'transfer': 'bt709',
        },
        'duration': {'d': 1, 'n': '3'},
        'height': 180,
        'id': '$assetId:stream-0',
        'nominalFrameRate': {'d': 1, 'n': 30},
        'pixelFormat': 'yuv420p',
        'profile': null,
        'rotationDeg': 0,
        'sampleRate': null,
        'startPTS': '0',
        'timeBase': {'d': 15360, 'n': '1'},
        'type': 'video',
        'variableFrameRate': false,
        'width': 320,
      },
    ],
    'version': '1',
  };

  final rights = <String, dynamic>{
    'allowedUses': <Object>[],
    'assetIds': [assetId],
    'consentId': null,
    'evidenceBlobHash': null,
    'expiresAt': null,
    'holder': 'unknown',
    'id': rightsId,
    'kind': 'license',
    'providerTermsRef': null,
    'statement': 'No license evidence supplied; allow_with_warning.',
    'territories': <Object>[],
    'verified': false,
  };

  final blob = <String, dynamic>{
    'bytes': '91961',
    'hash': _shaB,
    'mime': 'application/octet-stream',
    'packagePath': 'originals/${'b' * 64}',
    'role': 'original',
  };

  return {
    'asset': asset,
    'blob': blob,
    'rights': rights,
    'clipId': '01a21091-0dd7-7ab3-881f-1f870ad6c999',
  };
}

List<Map<String, dynamic>> _validProxyResources(
  String assetId,
  String sourceHash,
) => [
  {
    'assetId': assetId,
    'sourceHash': sourceHash,
    'proxy': {
      'blobHash': _shaProxy,
      'pipelineHash': doc.previewProxyPipelineHash,
      'ptsMapBlobHash': _shaPts,
      'width': 128,
      'height': 72,
      'frameRate': {'n': 30, 'd': 1},
      'colorPolicy': doc.previewProxyColorPolicy,
    },
    'blobs': [
      {
        'bytes': '2048',
        'hash': _shaProxy,
        'mime': 'application/octet-stream',
        'packagePath': 'proxies/${'c' * 64}.rgba',
        'role': 'proxy',
      },
      {
        'bytes': '128',
        'hash': _shaPts,
        'mime': 'application/json',
        'packagePath': 'proxies/${'d' * 64}.pts.json',
        'role': 'ptsMap',
      },
    ],
  },
];

void main() {
  testWidgets(
    'T1: DesktopWorkbenchShell top-bar inline title commits RenameProject with undo/redo and zero modals',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      final drafts = CreationDraftsController();
      final controllers = ShellPanelControllers();
      addTearDown(() {
        session.dispose();
        drafts.dispose();
        controllers.dispose();
      });

      final initialDocTitle = session.professional.nleDocument.toJson()['title'];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopWorkbenchShell(
            session: session,
            drafts: drafts,
            profile: StudioPlatformUxProfile.forKind(
              StudioPlatformUxKind.linuxDesktop,
            ),
            controllers: controllers,
            onBackToHub: () {},
            onOpenSettings: () {},
            ),
          ),
        ),
      );

      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.byKey(const Key('workbench-title')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('workbench-title-field')),
        '年度宣传片终剪',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(session.professional.nleDocument.toJson()['title'], '年度宣传片终剪');

      session.undo();
      await tester.pumpAndSettle();
      expect(session.professional.nleDocument.toJson()['title'], initialDocTitle);

      session.redo();
      await tester.pumpAndSettle();
      expect(session.professional.nleDocument.toJson()['title'], '年度宣传片终剪');
    },
  );

  testWidgets(
    'T2: ProjectAssetLifecycleStrip executes AppendVideoAsset, AttachPreviewProxies, DiscardPreviewProxies inline with >=48dp touch targets and honest fallback',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      // First verify honest inline fallback when no host callback is supplied.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProjectAssetLifecycleStrip(
              session: session,
            ),
          ),
        ),
      );

      final appendBtn = find.byKey(const Key('lifecycle-append-video-asset'));
      expect(appendBtn, findsOneWidget);
      final appendSize = tester.getSize(appendBtn);
      expect(appendSize.height, greaterThanOrEqualTo(48));
      expect(appendSize.width, greaterThanOrEqualTo(48));

      await tester.tap(appendBtn);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.byKey(const Key('lifecycle-inline-feedback')),
        findsOneWidget,
      );

      // Now mount with host callbacks and run full Append -> Attach -> Discard -> Undo/Redo.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProjectAssetLifecycleStrip(
              session: session,
              onRequestAppendVideoAsset: () async {
                final payload = _validAppendAssetPayload(
                  session.professional.nleDocument,
                );
                return AppendVideoAssetRequest(
                  asset: payload['asset'] as Map<String, dynamic>,
                  blob: payload['blob'] as Map<String, dynamic>,
                  rights: payload['rights'] as Map<String, dynamic>,
                  clipId: payload['clipId'] as String,
                );
              },
              onRequestAttachPreviewProxies: (assetId, sourceHash) async =>
                  _validProxyResources(assetId, sourceHash),
            ),
          ),
        ),
      );

      final assetsBefore =
          (session.professional.nleDocument.toJson()['assets'] as List).length;
      await tester.tap(appendBtn);
      await tester.pumpAndSettle();

      final assetsAfterAppend =
          session.professional.nleDocument.toJson()['assets'] as List;
      expect(assetsAfterAppend.length, assetsBefore + 1);
      final newAsset = assetsAfterAppend.singleWhere(
        (a) => (a as Map)['id'] == '01a21091-0dd7-7ab3-881f-1f870ad6f999',
      ) as Map;
      expect((newAsset['proxyRefs'] as List), isEmpty);

      // Select the newly registered asset chip and attach preview proxies.
      await tester.tap(
        find.byKey(const Key('lifecycle-asset-chip-01a21091-0dd7-7ab3-881f-1f870ad6f999')),
      );
      await tester.pumpAndSettle();

      final attachBtn = find.byKey(const Key('lifecycle-attach-proxies'));
      expect(tester.getSize(attachBtn).height, greaterThanOrEqualTo(48));
      await tester.tap(attachBtn);
      await tester.pumpAndSettle();

      final assetWithProxy =
          (session.professional.nleDocument.toJson()['assets'] as List)
                  .singleWhere((a) => (a as Map)['id'] == '01a21091-0dd7-7ab3-881f-1f870ad6f999')
              as Map;
      final fb = tester.widget<Text>(find.byKey(const Key('lifecycle-inline-feedback'))).data;
      expect((assetWithProxy['proxyRefs'] as List).length, 1, reason: 'feedback=$fb');

      // Discard preview proxies inline.
      final discardBtn = find.byKey(const Key('lifecycle-discard-proxies'));
      expect(tester.getSize(discardBtn).height, greaterThanOrEqualTo(48));
      await tester.tap(discardBtn);
      await tester.pumpAndSettle();

      final assetAfterDiscard =
          (session.professional.nleDocument.toJson()['assets'] as List)
                  .singleWhere((a) => (a as Map)['id'] == '01a21091-0dd7-7ab3-881f-1f870ad6f999')
              as Map;
      expect((assetAfterDiscard['proxyRefs'] as List), isEmpty);

      // Undo restores proxy attachment.
      session.undo();
      await tester.pumpAndSettle();
      final assetAfterUndo =
          (session.professional.nleDocument.toJson()['assets'] as List)
                  .singleWhere((a) => (a as Map)['id'] == '01a21091-0dd7-7ab3-881f-1f870ad6f999')
              as Map;
      expect((assetAfterUndo['proxyRefs'] as List).length, 1);
    },
  );

  testWidgets(
    'T3: ShellPanelControllers & StudioDesktopShellApp auto-refresh ComputeScheduleStatusCard via computeScheduleTrigger and computeLiveEvents with fail-closed directRtc protection and clean dispose',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final coordinator = peer_compute.ComputeSessionCoordinator(
        sessionId: 'sess-autofresh',
        localRole: ComputeSessionRole.coordinator,
      );
      final trigger = ChangeNotifier();
      final liveEventsController =
          StreamController<Map<String, Object?>>.broadcast();
      addTearDown(() async {
        trigger.dispose();
        await liveEventsController.close();
      });

      final controllers = ShellPanelControllers(
        computeCoordinator: coordinator,
        computeScheduleTrigger: trigger,
        computeLiveEvents: liveEventsController.stream,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<ComputeSessionScheduleSnapshot>(
              valueListenable: controllers.computeScheduleNotifier,
              builder: (_, snapshot, _) => ComputeScheduleStatusCard(
                snapshot: snapshot,
              ),
            ),
          ),
        ),
      );

      // 1) computeScheduleTrigger auto-refreshes from coordinator.
      coordinator.ingestPeerAdvertisement(
        const <String, Object?>{
          'schema': 'studio.hwCodecCapability.v1',
          'deviceId': 'peer-linux-worker',
          'directRtcAvailable': false,
          'hasAnyRealDeviceVerification': false,
          'platforms': <Map<String, Object?>>[
            <String, Object?>{
              'platform': 'linux',
              'lgplPolicyVerdict': 'lgplCpuFallback',
            },
          ],
        },
        online: true,
        acceptsRemoteJobs: true,
        maxConcurrentJobs: 2,
      );
      trigger.notifyListeners();
      await tester.pumpAndSettle();
      expect(
        controllers.computeScheduleNotifier.value.connectedPeerCount,
        1,
      );
      expect(
        controllers.computeScheduleNotifier.value.availableRemoteWorkerCount,
        1,
      );

      // 2) computeLiveEvents pushes valid live snapshot JSON and updates UI.
      liveEventsController.add(<String, Object?>{
        'sessionId': 'sess-live-stream',
        'localRole': 'coordinator',
        'connectedPeerCount': 1,
        'availableRemoteWorkerCount': 1,
        'directRtcAvailable': false,
        'directRtcPolicyReason':
            ComputeSessionScheduleSnapshot.directRtcUnavailableReason,
        'queuedJobs': 0,
        'runningJobs': 1,
        'completedJobs': 0,
        'cancelledJobs': 0,
        'totalJobs': 1,
        'executionMode': 'peerOffload',
        'fallbackReason': null,
        'jobs': const <Map<String, Object?>>[
          <String, Object?>{
            'jobId': 'node-live-1',
            'state': 'running',
            'assignedPeerId': 'peer-stream-node',
            'lane': 'peerOffload',
          },
        ],
      });
      await tester.pumpAndSettle();
      expect(
        controllers.computeScheduleNotifier.value.sessionId,
        'sess-live-stream',
      );
      expect(
        controllers.computeScheduleNotifier.value.runningJobs,
        1,
      );
      expect(controllers.lastComputeLiveError, isNull);

      // 3) Forged directRtcAvailable: true is rejected fail-closed without polluting valid snapshot.
      liveEventsController.add(<String, Object?>{
        'sessionId': 'sess-forged',
        'localRole': 'coordinator',
        'connectedPeerCount': 1,
        'availableRemoteWorkerCount': 1,
        'directRtcAvailable': true,
        'jobs': const <Object>[],
      });
      await tester.pumpAndSettle();
      expect(
        controllers.computeScheduleNotifier.value.sessionId,
        'sess-live-stream',
      );
      expect(
        controllers.lastComputeLiveError?.code,
        'DIRECT_RTC_POLICY_DISABLED',
      );

      // 4) dispose() cancels stream & trigger cleanly so subsequent events do not throw.
      controllers.dispose();
      trigger.notifyListeners();
      liveEventsController.add({
        'sessionId': 'sess-after-dispose',
        'localRole': 'standalone',
        'directRtcAvailable': false,
        'availablePeers': const <Object>[],
        'jobs': const <Object>[],
      });
      await tester.pumpAndSettle();

      // 5) StudioDesktopShellApp accepts both optional hooks without error.
      final appTrigger = ChangeNotifier();
      final appStream = StreamController<Map<String, Object?>>.broadcast();
      addTearDown(() async {
        appTrigger.dispose();
        await appStream.close();
      });
      await tester.pumpWidget(
        StudioDesktopShellApp(
          computeScheduleTrigger: appTrigger,
          computeLiveEvents: appStream.stream,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StudioDesktopShellApp), findsOneWidget);
    },
  );
}
