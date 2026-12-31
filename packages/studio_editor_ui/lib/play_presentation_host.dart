/// Logic session host for home 「剧组」「剧本杀」entries.
/// Visual presentation remains with art design; this host only attaches
/// PlaySession state and honest persistence/LAN chips.
library;

import 'package:flutter/services.dart';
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

enum _PlayHostSectionFilter { all, persistence, peer }

class PlayPresentationHostPage extends StatefulWidget {
  const PlayPresentationHostPage({
    super.key,
    required this.controller,
    required this.onBack,
    this.pairedPeerDeviceId,
    this.onPairedPeerRegistered,
    this.onSummaryCopied,
  });

  final PlayPresentationController controller;
  final VoidCallback onBack;

  /// Offer deviceId from an already-paired peer. Null ⇒ register disabled.
  final String? pairedPeerDeviceId;

  /// Called after an explicit register so the shell can refresh scope maps.
  final VoidCallback? onPairedPeerRegistered;

  /// Optional receipt callback invoked after the deterministic summary is copied.
  final ValueChanged<String>? onSummaryCopied;

  static Key pageKeyFor(PlayPresentationKind kind) => Key(
        kind == PlayPresentationKind.crew
            ? 'play-crew-host'
            : 'play-mystery-host',
      );
  static const Key backButtonKey = Key('play-host-back');
  static const Key statusBadgeKey = Key('play-host-status-badge');
  static const Key copySummaryButtonKey = Key('play-host-copy-summary');
  static const Key copiedBadgeKey = Key('play-host-copied-badge');
  static const Key filterAllKey = Key('play-host-filter-all');
  static const Key filterPersistenceKey = Key('play-host-filter-persistence');
  static const Key filterPeerKey = Key('play-host-filter-peer');
  static const Key persistenceKey = Key('play-host-persistence');
  static const Key sessionIdKey = Key('play-host-session-id');
  static const Key checkpointButtonKey = Key('play-host-checkpoint');
  static const Key peerDeliveryKey = Key('play-host-peer-delivery');
  static const Key peerDeliverButtonKey = Key('play-host-peer-deliver');
  static const Key registerPairedDeviceSectionKey =
      Key('play-host-register-paired-device');
  static const Key registerPairedDeviceButtonKey =
      Key('play-host-register-paired-device-button');
  static const Key visualDeferredKey = Key('play-host-visual-deferred');

  static const String permanentHonestyLocks =
      'visualDeferredToArtDesign=true; '
      'pairingAutoRegistersPlayDevice=false; '
      'userVersionRaised=false; '
      'directRtcAvailable=false; '
      'sixPlatformVerified=false; '
      'previewExportConsistent=false; '
      'i023Closed=false; '
      'physicalPresentationVerified=false';

  /// Deterministic, clock-free host diagnostic summary with permanent honesty locks.
  static String buildDeterministicHostSummary({
    required PlayPresentationController controller,
    String? pairedPeerDeviceId,
  }) {
    final kindLabel =
        controller.kind == PlayPresentationKind.crew ? 'crew' : 'mystery';
    final paired = (pairedPeerDeviceId == null || pairedPeerDeviceId.isEmpty)
        ? 'none'
        : pairedPeerDeviceId;
    return <String>[
      'studio.playPresentationHost.v1',
      'kind=$kindLabel',
      'sessionId=${controller.session.id}',
      'persisted=${controller.persisted}',
      'canPersist=${controller.canPersist}',
      'canPeerDeliver=${controller.canPeerDeliver}',
      'registeredDevices=${controller.session.devices.length}',
      'pairedPeerDeviceId=$paired',
      'visualDeferredToArtDesign=true',
      'pairingAutoRegistersPlayDevice=false',
      'userVersionRaised=false',
      'directRtcAvailable=false',
      'sixPlatformVerified=false',
      'previewExportConsistent=false',
      'i023Closed=false',
      'physicalPresentationVerified=false',
    ].join('; ');
  }

  @override
  State<PlayPresentationHostPage> createState() =>
      _PlayPresentationHostPageState();
}

class _PlayPresentationHostPageState extends State<PlayPresentationHostPage> {
  _PlayHostSectionFilter _filter = _PlayHostSectionFilter.all;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant PlayPresentationHostPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _copiedSummary = false;
    } else if (oldWidget.pairedPeerDeviceId != widget.pairedPeerDeviceId) {
      _copiedSummary = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {
      _copiedSummary = false;
    });
  }

  void _selectFilter(_PlayHostSectionFilter next) {
    if (_filter == next && !_copiedSummary) return;
    setState(() {
      _filter = next;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary() async {
    final summary = PlayPresentationHostPage.buildDeterministicHostSummary(
      controller: widget.controller,
      pairedPeerDeviceId: widget.pairedPeerDeviceId,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) return;
    setState(() {
      _copiedSummary = true;
    });
    widget.onSummaryCopied?.call(summary);
  }

  (String, Color) _statusBadgeSpec(PlayPresentationController controller) {
    if (controller.canPeerDeliver && controller.persisted) {
      return ('已接 peer · 已落盘', Color(EditingBayTokens.statusOk));
    }
    if (controller.canPeerDeliver) {
      return ('已接 peer · 未落盘', Color(EditingBayTokens.statusInfo));
    }
    if (controller.persisted) {
      return ('本机已落盘', Color(EditingBayTokens.statusWarn));
    }
    return ('仅本机内存', Color(EditingBayTokens.statusWarn));
  }

  Widget _buildSurfaceCard({
    Key? key,
    required Widget child,
    Color color = const Color(EditingBayTokens.surface),
    Color borderColor = const Color(EditingBayTokens.hairline),
  }) {
    return Material(
      key: key,
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: child,
      ),
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _PlayHostSectionFilter value,
  }) {
    final selected = _filter == value;
    final bgColor =
        selected ? Color(EditingBayTokens.accent) : Color(EditingBayTokens.surfaceRaised);
    final fgColor =
        selected ? Color(EditingBayTokens.onAccent) : Color(EditingBayTokens.textPrimary);
    final borderColor =
        selected ? Color(EditingBayTokens.accent) : Color(EditingBayTokens.hairline);
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        button: true,
        enabled: true,
        label: label,
        child: Material(
        key: key,
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _selectFilter(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(
                    color: fgColor,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final (badgeLabel, badgeColor) = _statusBadgeSpec(controller);
    final showPersistence = _filter == _PlayHostSectionFilter.all ||
        _filter == _PlayHostSectionFilter.persistence;
    final showPeer = _filter == _PlayHostSectionFilter.all ||
        _filter == _PlayHostSectionFilter.peer;

    final deviceId = widget.pairedPeerDeviceId;
    final persons = controller.session.persons;
    final canRegister = deviceId != null &&
        deviceId.isNotEmpty &&
        persons.isNotEmpty &&
        !controller.session.devices.containsKey(deviceId);
    final personId = persons.containsKey(controller.session.hostPersonId)
        ? controller.session.hostPersonId
        : (persons.isEmpty ? null : persons.keys.first);

    final minButtonStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      side: const BorderSide(color: Color(EditingBayTokens.hairline)),
      foregroundColor: Color(EditingBayTokens.textPrimary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
    );

    return Material(
      color: Color(EditingBayTokens.canvas),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            _buildSurfaceCard(
              key: PlayPresentationHostPage.pageKeyFor(controller.kind),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          enabled: true,
                          child: IconButton(
                            key: PlayPresentationHostPage.backButtonKey,
                            tooltip: '返回',
                            constraints: const BoxConstraints(
                              minWidth: EditingBayTokens.minTouch,
                              minHeight: EditingBayTokens.minTouch,
                            ),
                            onPressed: widget.onBack,
                            icon: const Icon(
                              Icons.arrow_back,
                              color: Color(EditingBayTokens.textPrimary),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        controller.title,
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textPrimary),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Semantics(
                        liveRegion: true,
                        child: Material(
                          key: PlayPresentationHostPage.statusBadgeKey,
                          color: Color(EditingBayTokens.surfaceRaised),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            side: BorderSide(color: badgeColor),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            child: Text(
                              badgeLabel,
                              style: TextStyle(
                                color: badgeColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          enabled: true,
                          child: OutlinedButton.icon(
                            key: PlayPresentationHostPage.copySummaryButtonKey,
                            style: minButtonStyle,
                            onPressed: _copySummary,
                            icon: const Icon(Icons.copy_all, size: 18),
                            label: const Text('复制宿主摘要'),
                          ),
                        ),
                      ),
                      if (_copiedSummary)
                        Semantics(
                          liveRegion: true,
                          child: Material(
                            key: PlayPresentationHostPage.copiedBadgeKey,
                            color: Color(EditingBayTokens.surfaceRaised),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                              side: const BorderSide(
                                color: Color(EditingBayTokens.statusOk),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              child: Text(
                                '已复制宿主摘要',
                                style: TextStyle(
                                  color: Color(EditingBayTokens.statusOk),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    controller.status,
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildFilterChip(
                  key: PlayPresentationHostPage.filterAllKey,
                  label: '全部',
                  value: _PlayHostSectionFilter.all,
                ),
                _buildFilterChip(
                  key: PlayPresentationHostPage.filterPersistenceKey,
                  label: '落盘账本',
                  value: _PlayHostSectionFilter.persistence,
                ),
                _buildFilterChip(
                  key: PlayPresentationHostPage.filterPeerKey,
                  label: '跨端递送与登记',
                  value: _PlayHostSectionFilter.peer,
                ),
              ],
            ),
            if (showPersistence) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: _buildSurfaceCard(
                  key: PlayPresentationHostPage.persistenceKey,
                  borderColor: controller.persisted
                      ? Color(EditingBayTokens.statusOk)
                      : Color(EditingBayTokens.hairline),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.persisted
                            ? '会话已落盘（sidecar）'
                            : '尚未持久（内存会话）',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textPrimary),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        controller.canPersist
                            ? '不抬升工程库 user_version；账本已接到 PlaySessionLedger'
                            : '未注入 sidecar 读写；不能显示成已经保存',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _buildSurfaceCard(
                key: PlayPresentationHostPage.sessionIdKey,
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'session ${controller.session.id}',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: controller.canPersist,
                        child: OutlinedButton(
                          key: PlayPresentationHostPage.checkpointButtonKey,
                          style: minButtonStyle,
                          onPressed: controller.canPersist
                              ? () => controller.recordHostHeartbeat()
                              : null,
                          child: const Text('写入账本'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (showPeer) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: _buildSurfaceCard(
                  key: PlayPresentationHostPage.peerDeliveryKey,
                  borderColor: controller.canPeerDeliver
                      ? Color(EditingBayTokens.statusInfo)
                      : Color(EditingBayTokens.hairline),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'peer 递送',
                            style: TextStyle(
                              color: Color(EditingBayTokens.textPrimary),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          MergeSemantics(
                            child: Semantics(
                              button: true,
                              enabled: true,
                              child: OutlinedButton(
                                key: PlayPresentationHostPage
                                    .peerDeliverButtonKey,
                                style: minButtonStyle,
                                onPressed: () => controller.deliverPeerEvent(),
                                child: Text(
                                  controller.canPeerDeliver
                                      ? '经 peer 递送事件'
                                      : '本机说明',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        controller.peerStatus,
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _buildSurfaceCard(
                key: PlayPresentationHostPage.registerPairedDeviceSectionKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          '将已配对设备登记为玩法设备',
                          style: TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        MergeSemantics(
                          child: Semantics(
                            button: true,
                            enabled: canRegister && personId != null,
                            child: OutlinedButton(
                              key: PlayPresentationHostPage
                                  .registerPairedDeviceButtonKey,
                              style: minButtonStyle,
                              onPressed: !canRegister || personId == null
                                  ? null
                                  : () {
                                      controller.registerPairedPeerAsPlayDevice(
                                        deviceId: deviceId,
                                        personId: personId,
                                      );
                                      widget.onPairedPeerRegistered?.call();
                                    },
                              child: const Text('登记'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      canRegister
                          ? '登记后才按玩法设备推送机密范围；配对本身不会自动登记'
                          : '未登记时机密玩法不推送；需要已配对 deviceId 与可选人物',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textSecondary),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            _buildSurfaceCard(
              color: Color(EditingBayTokens.surfaceRaised),
              child: const Center(
                child: Text(
                  key: PlayPresentationHostPage.visualDeferredKey,
                  '角色牌 / 场景标记等视觉由美术设计落地；此处仅会话宿主逻辑挂钩',
                  style: TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}
