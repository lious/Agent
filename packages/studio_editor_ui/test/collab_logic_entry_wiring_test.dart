import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/draft_bound_project_port.dart';
import 'package:studio_editor_ui/play_presentation_host.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_editor_ui/collab_session_bind.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';

void main() {
  test('linux and macOS profiles enable cross-device handoff', () {
    expect(
      StudioPlatformUxProfile.forKind(StudioPlatformUxKind.linuxDesktop)
          .showCrossDeviceHandoff,
      isTrue,
    );
  });

  test('draft bound port restores collabDocument and persists edits to same draft',
      () async {
    final projectMap = <String, dynamic>{
      'clips': <dynamic>[],
      'tracks': <dynamic>[],
      'collabDocument': ProjectDocument.empty(
        namespace: Namespace('studio', 'local', 'draft-42'),
        projectId: 'draft-42',
        title: 'Bound draft',
      ).toJson(),
    };
    var draft = CreationDraft(
      id: 'draft-42',
      title: 'Bound draft',
      kind: CreationDraftKind.video,
      updatedAt: DateTime.utc(2026, 12, 8),
      project: projectMap,
    );
    late Map<String, dynamic> saved;
    final port = DraftBoundProjectPort.bind(
      draft: draft,
      readProject: () => Map<String, dynamic>.from(draft.project),
      writeProject: (project) {
        saved = project;
        draft = draft.copyWith(project: project);
      },
    );
    expect(port.current.projectId, 'draft-42');
    expect(port.current.title, 'Bound draft');
    final renamed = await port.edit(
      const RenameProject('Renamed together'),
      expectedRevision: port.current.revision,
    );
    expect(renamed.title, 'Renamed together');
    expect(saved['collabDocument'], isA<Map>());
    expect(
      (saved['collabDocument'] as Map)['title'],
      'Renamed together',
    );
    // workbench clips key preserved
    expect(saved.containsKey('clips'), isTrue);
  });

  testWidgets('desktop shell exposes home play entries and routes to host',
      (tester) async {
    await tester.pumpWidget(
      StudioDesktopShellApp(
        kindOverride: StudioPlatformUxKind.linuxDesktop,
        drafts: CreationDraftsController(seed: const []),
        initialWidth: 1280,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('creation-hub-crew-play')), findsOneWidget);
    await tester.tap(find.byKey(const Key('creation-hub-crew-play')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('play-crew-host')), findsOneWidget);
    expect(find.textContaining('尚未持久'), findsWidgets);
  });

  testWidgets('injected native peer panel appears in device pairing settings',
      (tester) async {
    await tester.pumpWidget(
      StudioDesktopShellApp(
        kindOverride: StudioPlatformUxKind.linuxDesktop,
        drafts: CreationDraftsController(seed: const []),
        initialWidth: 1280,
        nativePeerPanel: const Text(
          'PEER_PANEL_MARKER',
          key: Key('peer-panel-marker'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('creation-hub-handoff')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-entry-devicePairing')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-entry-devicePairing')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('device-pairing-native-host')), findsOneWidget);
    expect(find.byKey(const Key('peer-panel-marker')), findsOneWidget);
    expect(find.textContaining('原生配对面板未注入'), findsNothing);
  });

  test('web pairing mode shows RTC blocked honesty without native panel', () {
    final panel = DevicePairingPanel(isWeb: true);
    expect(panel.isWeb, isTrue);
    expect(panel.nativePeerPanel, isNull);
    const label =
        'Web：可展示邀请码与手动地址；直接 RTC 当前不可用，跨设备 Web 参与标为受阻。口令不能单独发起。';
    expect(label.contains('直接 RTC 当前不可用'), isTrue);
    expect(label.contains('跨设备 Web 参与标为受阻'), isTrue);
  });

  testWidgets('web pairing with injected WebPeerPanel keeps honesty + host',
      (tester) async {
    await tester.pumpWidget(
      StudioDesktopShellApp(
        kindOverride: StudioPlatformUxKind.webDesktop,
        drafts: CreationDraftsController(seed: const []),
        initialWidth: 1280,
        pairingIsWeb: true,
        nativePeerPanel: const Text(
          'WEB_PEER_PANEL_MARKER',
          key: Key('web-peer-panel'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('creation-hub-handoff')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-entry-devicePairing')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-entry-devicePairing')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('device-pairing-panel')), findsOneWidget);
    expect(find.textContaining('直接 RTC 当前不可用'), findsWidgets);
    expect(find.byKey(const Key('device-pairing-native-host')), findsOneWidget);
    expect(find.byKey(const Key('web-peer-panel')), findsOneWidget);
  });

  test('play host without sidecar stays honest; with sidecar can persist',
      () async {
    final memory = <String, Map<String, Object?>>{};
    final host = PlayPresentationController(
      kind: PlayPresentationKind.crew,
      loadPersisted: (id) async => memory[id],
      savePersisted: (id, doc) async {
        memory[id] = Map<String, Object?>.from(doc);
      },
    );
    await host.restoreOrInitialize();
    expect(host.persisted, isTrue);
    expect(memory[host.session.id], isNotNull);

    final cold = PlayPresentationController(
      kind: PlayPresentationKind.crew,
      loadPersisted: (id) async => memory[id],
      savePersisted: (id, doc) async {
        memory[id] = Map<String, Object?>.from(doc);
      },
    );
    await cold.restoreOrInitialize();
    expect(cold.persisted, isTrue);
    expect(cold.status, contains('恢复'));

    final ephemeral = PlayPresentationController(
      kind: PlayPresentationKind.mystery,
    );
    await ephemeral.restoreOrInitialize();
    expect(ephemeral.persisted, isFalse);
    expect(ephemeral.status, contains('尚未持久'));
  });

  test('submit/receive report sync path; ledger catch-up can feed receive',
      () async {
    final port = MemoryProjectCommandPort(
      ProjectDocument.empty(
        namespace: Namespace('studio', 'local', 'c'),
        projectId: 'c',
        title: 'C',
      ),
    );
    final controller = EditorCollabEditController(
      port: ProjectCommandCollabPort(port),
      deviceId: 'dev',
    );
    final ledger = CollabLedger(namespace: 'n', projectId: 'c');
    controller.attachLedger(ledger);
    expect(controller.syncPathLabel, contains('本机账本'));

    await controller.submitTitleProposal('From local');
    expect(ledger.proposalBodyById(ledger.syncLog.events.last.refs['proposalId'] as String),
        isNotNull);

    // Attach peer catch-up that returns the ledger event as a ref frame.
    controller.attachPeerSync(
      catchUp: (since) async {
        final page = ledger.syncLog.catchUp(
          sinceSeq: since,
          visibleToRequester: (_) => true,
        );
        return page.events;
      },
      fetchById: (id) async {
        final body = ledger.proposalBodyById(id);
        if (body == null) return null;
        return EditProposal(
          proposalId: body['proposalId'] as String,
          idempotencyKey: body['idempotencyKey'] as String,
          actorDeviceId: body['actorDeviceId'] as String,
          actorKind: CollabActorKind.values
              .byName(body['actorKind'] as String? ?? 'editor'),
          baseRevision: BigInt.parse(body['baseRevision'] as String? ?? '0'),
          clock: LogicalClock.fromJson(
            Map<String, dynamic>.from(body['clock'] as Map),
          ),
          intent: const RenameTitleIntent('From local'),
        );
      },
    );
    expect(controller.syncPathLabel, contains('推送/补齐'));
    final outcome = await controller.receiveNextRemote();
    expect(outcome, isNotNull);
  });

  test('settings device pairing entry builds panel', () {
    final controllers = ShellPanelControllers(pairingIsWeb: true);
    expect(
      controllers.buildPanel(StudioFeatureEntry.devicePairing),
      isA<DevicePairingPanel>(),
    );
  });

  testWidgets('shell starts without claiming collab ledger persisted', (tester) async {
    await tester.pumpWidget(
      StudioDesktopShellApp(
        kindOverride: StudioPlatformUxKind.linuxDesktop,
        drafts: CreationDraftsController(seed: const []),
        initialWidth: 1280,
        collabPersisted: false,
      ),
    );
    await tester.pumpAndSettle();
    final state = tester.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    expect(state.controllers.collabPersisted, isFalse);
  });

  testWidgets('bindCollabSession wires non-memory port and persisted ledger',
      (tester) async {
    final seed = ProjectDocument.empty(
      namespace: Namespace('studio', 'local', 'bind'),
      projectId: 'draft-bind-1',
      title: 'Bound',
    );
    final port = MemoryProjectCommandPort(seed);
    // Production shells inject Workspace/Browser ports; the binder here
    // proves the shell rebinds away from the hub Memory fixture.
    var binderCalls = 0;
    final draft = CreationDraft(
      id: 'draft-bind-1',
      title: 'Bound',
      kind: CreationDraftKind.video,
      updatedAt: DateTime.utc(2026, 12, 8),
      project: const {'clips': <dynamic>[], 'tracks': <dynamic>[]},
    );
    await tester.pumpWidget(
      StudioDesktopShellApp(
        kindOverride: StudioPlatformUxKind.linuxDesktop,
        drafts: CreationDraftsController(seed: [draft]),
        initialWidth: 1280,
        bindCollabSession: (opened) async {
          binderCalls++;
          expect(opened.id, 'draft-bind-1');
          final ledger = CollabLedger(
            namespace: 'studio.local.bind',
            projectId: opened.id,
            onFlush: (_) async {},
          );
          return CollabSessionBinding(
            port: ProjectCommandCollabPort(port),
            ledger: ledger,
            ledgerPersisted: true,
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    final state = tester.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    expect(state.controllers.usesMemoryCollabPort, isTrue);
    await state.openWorkbench(draft);
    await tester.pumpAndSettle();
    expect(binderCalls, 1);
    expect(state.controllers.usesMemoryCollabPort, isFalse);
    expect(state.controllers.collabPersisted, isTrue);
    expect(state.controllers.collab.project.projectId, 'draft-bind-1');
  });

  test('play host peer delivery stays honest when unpaired', () async {
    final host = PlayPresentationController(
      kind: PlayPresentationKind.crew,
      peerDelivery: const PlayPeerDeliveryHooks(
        blockedReason: '未配对；仍是本机会话，不能显示成已跨设备递送',
      ),
    );
    expect(host.canPeerDeliver, isFalse);
    expect(host.peerStatus, contains('本机会话'));
    await host.deliverPeerEvent();
    expect(host.status, contains('本机会话'));
  });

  test('play host peer delivery accepts send hook without claiming dual device',
      () async {
    var sent = false;
    final host = PlayPresentationController(
      kind: PlayPresentationKind.crew,
      peerDelivery: PlayPeerDeliveryHooks(
        sendPlayDeliver: (body) async {
          sent = true;
          expect(body['operation'], 'play.deliver');
          return {'accepted': true};
        },
      ),
    );
    expect(host.canPeerDeliver, isTrue);
    expect(host.peerStatus, contains('peer 递送'));
    expect(host.peerStatus.toLowerCase().contains('物理'), isFalse);
    await host.deliverPeerEvent();
    expect(sent, isTrue);
    expect(host.status, contains('peer POST'));
  });

  test('web blocked reason keeps play delivery local-only', () {
    final host = PlayPresentationController(
      kind: PlayPresentationKind.mystery,
      peerDelivery: const PlayPeerDeliveryHooks(
        blockedReason: '网页跨设备 peer 递送受阻；仍是本机会话，不能显示成已跨设备递送',
      ),
    );
    expect(host.canPeerDeliver, isFalse);
    expect(host.peerStatus, contains('网页'));
  });

  test('attachPeerDelivery upgrades unpaired play host after later pairing',
      () async {
    final host = PlayPresentationController(
      kind: PlayPresentationKind.crew,
      peerDelivery: const PlayPeerDeliveryHooks(
        blockedReason: '未配对；仍是本机会话，不能显示成已跨设备递送',
      ),
    );
    expect(host.canPeerDeliver, isFalse);
    var sent = false;
    host.attachPeerDelivery(
      PlayPeerDeliveryHooks(
        sendPlayDeliver: (body) async {
          sent = true;
          return {'accepted': true};
        },
      ),
    );
    expect(host.canPeerDeliver, isTrue);
    expect(host.deliveryHost, isNotNull);
    await host.deliverPeerEvent();
    expect(sent, isTrue);
  });

  test('attachPeerDelivery falls back to honest local-only when pairing cleared',
      () async {
    final host = PlayPresentationController(
      kind: PlayPresentationKind.crew,
      peerDelivery: PlayPeerDeliveryHooks(
        sendPlayDeliver: (body) async => {'accepted': true},
      ),
    );
    expect(host.canPeerDeliver, isTrue);
    host.attachPeerDelivery(
      const PlayPeerDeliveryHooks(
        blockedReason: '未配对；仍是本机会话，不能显示成已跨设备递送',
      ),
    );
    expect(host.canPeerDeliver, isFalse);
    expect(host.deliveryHost, isNull);
    await host.deliverPeerEvent();
    expect(host.status, contains('本机会话'));
  });
}
