/// Logic session host for home 「剧组」「剧本杀」entries.
/// Visual presentation remains with art design; this host only attaches
/// PlaySession state and honest persistence/LAN chips.
library;

import 'package:material_ui/material_ui.dart';
import 'workbench_editing_bay_theme.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_play/studio_play.dart';

enum PlayPresentationKind { crew, mystery }

typedef PlaySessionLoad = Future<Map<String, Object?>?> Function(String sessionId);
typedef PlaySessionSave = Future<void> Function(
  String sessionId,
  Map<String, Object?> document,
);

/// Optional peer delivery hooks. Null / blocked => honest local-only session.
final class PlayPeerDeliveryHooks {
  const PlayPeerDeliveryHooks({
    this.sendPlayDeliver,
    this.blockedReason,
  });

  /// POST `play.deliver` through the paired PeerTlsClient (or host loopback).
  final Future<Map<String, Object?>> Function(Map<String, Object?> body)?
      sendPlayDeliver;

  /// When non-null, UI must show this instead of claiming cross-device delivery.
  final String? blockedReason;

  bool get canDeliver => sendPlayDeliver != null && blockedReason == null;
}

/// Shared session host used by both home independent entries.
final class PlayPresentationController extends ChangeNotifier {
  PlayPresentationController({
    required this.kind,
    PlaySession? session,
    this.persisted = false,
    this.loadPersisted,
    this.savePersisted,
    PlayPeerDeliveryHooks? peerDelivery,
  }) : session = session ??
            (kind == PlayPresentationKind.crew
                ? PlaySession.crew(
                    id: 'crew-local',
                    namespace: Namespace('studio', 'local', 'play-crew'),
                    hostPersonId: 'host-person',
                    hostDeviceId: 'host-device',
                )
                : PlaySession.mystery(
                    id: 'mystery-local',
                    namespace: Namespace('studio', 'local', 'play-mystery'),
                    hostPersonId: 'host-person',
                    hostDeviceId: 'host-device',
                  )),
        peerDelivery = peerDelivery ?? const PlayPeerDeliveryHooks() {
    ledger = PlaySessionLedger(
      sessionId: this.session.id,
      mode: kind == PlayPresentationKind.crew ? 'crew' : 'mystery',
      flushEveryEvents: 1,
      flushInterval: Duration.zero,
      onFlush: savePersisted == null
          ? null
          : (doc) async {
              await savePersisted!(doc.sessionId, doc.toJson());
              persisted = true;
              status = '会话已写入独立 sidecar 账本';
              notifyListeners();
            },
    );
    lan = PlayLanEndpoint(
      session: this.session,
      deviceId: this.session.hostDeviceId,
      personId: this.session.hostPersonId,
      grantId: this.session.hostGrantId,
    );
    _refreshPeerStatus();
  }

  final PlayPresentationKind kind;
  final PlaySession session;
  late final PlaySessionLedger ledger;
  late final PlayLanEndpoint lan;
  final PlaySessionLoad? loadPersisted;
  final PlaySessionSave? savePersisted;
  PlayPeerDeliveryHooks peerDelivery;
  PeerPlayLanTransport? _transport;
  PeerPlayDeliveryHost? deliveryHost;
  bool persisted;
  String status = '本机会话已挂载；视觉呈现由美术设计页负责';
  String peerStatus = '本机会话；未接跨设备 peer 递送';

  String get title =>
      kind == PlayPresentationKind.crew ? '剧组呈现页' : '剧本杀呈现页';

  bool get canPersist => savePersisted != null;
  bool get canPeerDeliver => peerDelivery.canDeliver;

  void _refreshPeerStatus() {
    if (peerDelivery.canDeliver) {
      peerStatus =
          '已接配对后的 peer 递送（play.deliver）；机密范围仅当配对 deviceId 已登记为玩法设备时推送，否则只推 public';
      _transport = PeerPlayLanTransport(
        local: lan,
        send: peerDelivery.sendPlayDeliver!,
      );
      deliveryHost = PeerPlayDeliveryHost(lan);
    } else {
      peerStatus = peerDelivery.blockedReason ?? '本机会话；未接跨设备 peer 递送';
      _transport = null;
      deliveryHost = null;
    }
  }

  void attachPeerDelivery(PlayPeerDeliveryHooks hooks) {
    peerDelivery = hooks;
    _refreshPeerStatus();
    notifyListeners();
  }

  Future<void> restoreOrInitialize() async {
    final load = loadPersisted;
    if (load == null) {
      persisted = false;
      status = '当前环境未提供玩法 sidecar；尚未持久（内存会话）';
      notifyListeners();
      return;
    }
    try {
      final raw = await load(session.id);
      if (raw == null) {
        ledger.setSnapshot({
          'sessionId': session.id,
          'mode': ledger.mode,
          'hostPersonId': session.hostPersonId,
          'hostDeviceId': session.hostDeviceId,
        });
        await ledger.flushIfNeeded(force: true);
        return;
      }
      final doc = PlaySessionLedgerDocument.fromJson(raw);
      ledger.restore(doc);
      persisted = true;
      status = '已从 sidecar 恢复玩法会话账本';
      notifyListeners();
    } catch (error) {
      persisted = false;
      status = '账本恢复失败，回退内存会话：$error';
      notifyListeners();
    }
  }

  Future<void> recordHostHeartbeat() async {
    ledger.appendEvent({
      'kind': 'host.heartbeat',
      'sessionId': session.id,
      'atMs': DateTime.now().toUtc().millisecondsSinceEpoch,
    });
    await ledger.flushIfNeeded(force: true);
    notifyListeners();
  }

  /// Compose a play event and POST via peer when attached; otherwise refuse
  /// with an honest local-only status (never claim cross-device delivery).
  Future<void> deliverPeerEvent() async {
    final transport = _transport;
    if (transport == null) {
      status = peerDelivery.blockedReason ??
          '未配对或网页跨设备受阻；仍是本机会话，不能显示成已跨设备递送';
      notifyListeners();
      return;
    }
    final envelope = lan.compose(
      kind: PlayLanMessageKind.event,
      payload: {
        'kind': 'host.heartbeat',
        'sessionId': session.id,
        'atMs': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      sentAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    final accepted = await transport.deliver(envelope);
    status = accepted
        ? '玩法事件已经 peer POST 递送并由主持方校验'
        : 'peer 递送未接受；仍保留本机账本';
    await recordHostHeartbeat();
  }

  /// Apply an envelope pushed from subscribe (host already validated).
  void ingestPushedEnvelope(Map<String, Object?> envelopeJson) {
    try {
      final envelope = PlayLanEnvelope.parse(envelopeJson);
      lan.receive(envelope);
      status = '已接收 peer 推送的玩法信封 seq=${envelope.seq}';
      notifyListeners();
    } catch (error) {
      status = '玩法推送信封被过滤或拒绝：$error';
      notifyListeners();
    }
  }

  /// Explicitly map an already-paired peer offer deviceId onto this play
  /// session. Pairing alone must never call this.
  void registerPairedPeerAsPlayDevice({
    required String deviceId,
    required String personId,
  }) {
    if (session.devices.containsKey(deviceId)) return;
    session.addDevice(
      id: deviceId,
      personId: personId,
      kind: DeviceKind.privateClient,
    );
    status = '已将配对设备 $deviceId 登记为玩法设备';
    notifyListeners();
  }

  void markPersisted(bool value) {
    persisted = value;
    notifyListeners();
  }

  void setStatus(String value) {
    status = value;
    notifyListeners();
  }
}

class PlayPresentationHostPage extends StatelessWidget {
  const PlayPresentationHostPage({
    super.key,
    required this.controller,
    required this.onBack,
    this.pairedPeerDeviceId,
    this.onPairedPeerRegistered,
  });

  final PlayPresentationController controller;
  final VoidCallback onBack;
  /// Offer deviceId from an already-paired peer. Null ⇒ register disabled.
  final String? pairedPeerDeviceId;
  /// Called after an explicit register so the shell can refresh scope maps.
  final VoidCallback? onPairedPeerRegistered;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Material(
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  key: Key(
                    controller.kind == PlayPresentationKind.crew
                        ? 'play-crew-host'
                        : 'play-mystery-host',
                  ),
                  leading: IconButton(
                    key: const Key('play-host-back'),
                    tooltip: '返回',
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  title: Text(controller.title),
                  subtitle: Text(controller.status),
                ),
                ListTile(
                  key: const Key('play-host-persistence'),
                  title: Text(
                    controller.persisted
                        ? '会话已落盘（sidecar）'
                        : '尚未持久（内存会话）',
                  ),
                  subtitle: Text(
                    controller.canPersist
                        ? '不抬升工程库 user_version；账本已接到 PlaySessionLedger'
                        : '未注入 sidecar 读写；不能显示成已经保存',
                  ),
                ),
                ListTile(
                  key: const Key('play-host-peer-delivery'),
                  title: const Text('peer 递送'),
                  subtitle: Text(controller.peerStatus),
                  trailing: OutlinedButton(
                    key: const Key('play-host-peer-deliver'),
                    onPressed: () => controller.deliverPeerEvent(),
                    child: Text(
                      controller.canPeerDeliver ? '经 peer 递送事件' : '本机说明',
                    ),
                  ),
                ),
                ListTile(
                  key: const Key('play-host-session-id'),
                  title: Text('session ${controller.session.id}'),
                  trailing: OutlinedButton(
                    key: const Key('play-host-checkpoint'),
                    onPressed: controller.canPersist
                        ? () => controller.recordHostHeartbeat()
                        : null,
                    child: const Text('写入账本'),
                  ),
                ),
                Builder(
                  builder: (context) {
                    final deviceId = pairedPeerDeviceId;
                    final persons = controller.session.persons;
                    final canRegister = deviceId != null &&
                        deviceId.isNotEmpty &&
                        persons.isNotEmpty &&
                        !controller.session.devices.containsKey(deviceId);
                    final personId = persons.containsKey(
                            controller.session.hostPersonId)
                        ? controller.session.hostPersonId
                        : (persons.isEmpty ? null : persons.keys.first);
                    return ListTile(
                      key: const Key('play-host-register-paired-device'),
                      title: const Text('将已配对设备登记为玩法设备'),
                      subtitle: Text(
                        canRegister
                            ? '登记后才按玩法设备推送机密范围；配对本身不会自动登记'
                            : '未登记时机密玩法不推送；需要已配对 deviceId 与可选人物',
                      ),
                      trailing: OutlinedButton(
                        key: const Key('play-host-register-paired-device-button'),
                        onPressed: !canRegister || personId == null
                            ? null
                            : () {
                                controller.registerPairedPeerAsPlayDevice(
                                  deviceId: deviceId!,
                                  personId: personId,
                                );
                                onPairedPeerRegistered?.call();
                              },
                        child: const Text('登记'),
                      ),
                    );
                  },
                ),
                const Expanded(
                  child: Center(
                    child: Text(
                      key: Key('play-host-visual-deferred'),
                      '角色牌 / 场景标记等视觉由美术设计落地；此处仅会话宿主逻辑挂钩',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
