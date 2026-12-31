/// Logic session host for home 「剧组」「剧本杀」entries.
/// Visual presentation remains with art design; this host only attaches
/// PlaySession state and honest persistence/LAN chips.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_inspector_task_play_3panels_i18n.dart';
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
              _setStatus(Workbench3PanelsI18n.zhHans.statusSidecarWritten, (i) => i.statusSidecarWritten);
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
  String status = Workbench3PanelsI18n.zhHans.statusMountedLocal;
  String Function(Workbench3PanelsI18n) _statusBuilder =
      (i) => i.statusMountedLocal;
  String peerStatus = Workbench3PanelsI18n.zhHans.peerStatusLocalOnly;
  String Function(Workbench3PanelsI18n) _peerStatusBuilder =
      (i) => i.peerStatusLocalOnly;

  void _setStatus(
    String zhText,
    String Function(Workbench3PanelsI18n) builder,
  ) {
    status = zhText;
    _statusBuilder = builder;
  }

  String localizedTitle(Workbench3PanelsI18n i18n) =>
      kind == PlayPresentationKind.crew ? i18n.crewHostTitle : i18n.mysteryHostTitle;

  String localizedStatus(Workbench3PanelsI18n i18n) => _statusBuilder(i18n);

  String localizedPeerStatus(Workbench3PanelsI18n i18n) =>
      _peerStatusBuilder(i18n);

  String get title => localizedTitle(Workbench3PanelsI18n.zhHans);

  bool get canPersist => savePersisted != null;
  bool get canPeerDeliver => peerDelivery.canDeliver;

  void _refreshPeerStatus() {
    if (peerDelivery.canDeliver) {
      peerStatus = Workbench3PanelsI18n.zhHans.peerStatusConnected;
      _peerStatusBuilder = (i) => i.peerStatusConnected;
      _transport = PeerPlayLanTransport(
        local: lan,
        send: peerDelivery.sendPlayDeliver!,
      );
      deliveryHost = PeerPlayDeliveryHost(lan);
    } else {
      final blocked = peerDelivery.blockedReason;
      peerStatus = blocked ?? Workbench3PanelsI18n.zhHans.peerStatusLocalOnly;
      _peerStatusBuilder = (i) => blocked ?? i.peerStatusLocalOnly;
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
      _setStatus(Workbench3PanelsI18n.zhHans.statusNoSidecar, (i) => i.statusNoSidecar);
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
      _setStatus(Workbench3PanelsI18n.zhHans.statusRestoredSidecar, (i) => i.statusRestoredSidecar);
      notifyListeners();
    } catch (error) {
      persisted = false;
      final errText = '$error';
      _setStatus(Workbench3PanelsI18n.zhHans.statusRestoreFailed(errText), (i) => i.statusRestoreFailed(errText));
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
      final blocked = peerDelivery.blockedReason;
      _setStatus(blocked ?? Workbench3PanelsI18n.zhHans.statusPeerBlocked, (i) => blocked ?? i.statusPeerBlocked);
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
    _setStatus(accepted ? Workbench3PanelsI18n.zhHans.statusPeerAccepted : Workbench3PanelsI18n.zhHans.statusPeerRejected, (i) => accepted ? i.statusPeerAccepted : i.statusPeerRejected);
    await recordHostHeartbeat();
  }

  /// Apply an envelope pushed from subscribe (host already validated).
  void ingestPushedEnvelope(Map<String, Object?> envelopeJson) {
    try {
      final envelope = PlayLanEnvelope.parse(envelopeJson);
      lan.receive(envelope);
      final seq = envelope.seq;
      _setStatus(Workbench3PanelsI18n.zhHans.statusEnvelopeReceived(seq), (i) => i.statusEnvelopeReceived(seq));
      notifyListeners();
    } catch (error) {
      final errText = '$error';
      _setStatus(Workbench3PanelsI18n.zhHans.statusEnvelopeRejected(errText), (i) => i.statusEnvelopeRejected(errText));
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
    _setStatus(Workbench3PanelsI18n.zhHans.statusPeerRegistered(deviceId), (i) => i.statusPeerRegistered(deviceId));
    notifyListeners();
  }

  void markPersisted(bool value) {
    persisted = value;
    notifyListeners();
  }

  void setStatus(String value) {
    _setStatus(value, (_) => value);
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

  (String, Color) _statusBadgeSpec(
    PlayPresentationController controller,
    Workbench3PanelsI18n i18n,
  ) {
    final palette = EditingBayPalette.of(context);
    if (controller.canPeerDeliver && controller.persisted) {
      return (i18n.badgePeerPersisted, Color(palette.statusOk));
    }
    if (controller.canPeerDeliver) {
      return (i18n.badgePeerMemory, Color(palette.statusInfo));
    }
    if (controller.persisted) {
      return (i18n.badgeLocalPersisted, Color(palette.statusWarn));
    }
    return (i18n.badgeLocalMemory, Color(palette.statusWarn));
  }

  Widget _buildSurfaceCard({
    Key? key,
    required Widget child,
    Color? color,
    Color? borderColor,
  }) {
    final palette = EditingBayPalette.of(context);
    return Material(
      key: key,
      color: color ?? Color(palette.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: borderColor ?? Color(palette.hairline)),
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
    final palette = EditingBayPalette.of(context);
    final selected = _filter == value;
    final bgColor =
        selected ? Color(palette.accent) : Color(palette.surfaceRaised);
    final fgColor =
        selected ? Color(palette.onAccent) : Color(palette.textPrimary);
    final borderColor =
        selected ? Color(palette.accent) : Color(palette.hairline);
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
    final palette = EditingBayPalette.of(context);
    final controller = widget.controller;
    final i18n = Workbench3PanelsI18n.of(context);
    final (badgeLabel, badgeColor) = _statusBadgeSpec(controller, i18n);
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
      side: BorderSide(color: Color(palette.hairline)),
      foregroundColor: Color(palette.textPrimary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
    );

    return Material(
      color: Color(palette.canvas),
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
                            tooltip: i18n.backTooltip,
                            constraints: const BoxConstraints(
                              minWidth: EditingBayTokens.minTouch,
                              minHeight: EditingBayTokens.minTouch,
                            ),
                            onPressed: widget.onBack,
                            icon: Icon(
                              Icons.arrow_back,
                              color: Color(palette.textPrimary),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        controller.localizedTitle(i18n),
                        style: TextStyle(
                          color: Color(palette.textPrimary),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Directionality(
                        key: const Key('m63_play_host_technical_ltr'),
                        textDirection: TextDirection.ltr,
                        child: Text(
                          controller.session.id,
                          style: TextStyle(
                            color: Color(palette.textSecondary),
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Semantics(
                        liveRegion: true,
                        child: Material(
                          key: PlayPresentationHostPage.statusBadgeKey,
                          color: Color(palette.surfaceRaised),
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
                            label: Text(i18n.copyHostSummary),
                          ),
                        ),
                      ),
                      if (_copiedSummary)
                        Semantics(
                          liveRegion: true,
                          child: Material(
                            key: PlayPresentationHostPage.copiedBadgeKey,
                            color: Color(palette.surfaceRaised),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                              side: BorderSide(
                                color: Color(palette.statusOk),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              child: Text(
                                i18n.copiedHostSummary,
                                style: TextStyle(
                                  color: Color(palette.statusOk),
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
                    controller.localizedStatus(i18n),
                    style: TextStyle(
                      color: Color(palette.textSecondary),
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
                  label: i18n.filterAll,
                  value: _PlayHostSectionFilter.all,
                ),
                _buildFilterChip(
                  key: PlayPresentationHostPage.filterPersistenceKey,
                  label: i18n.filterLedger,
                  value: _PlayHostSectionFilter.persistence,
                ),
                _buildFilterChip(
                  key: PlayPresentationHostPage.filterPeerKey,
                  label: i18n.filterPeer,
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
                      ? Color(palette.statusOk)
                      : Color(palette.hairline),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.persisted
                            ? i18n.ledgerPersisted
                            : i18n.ledgerMemoryOnly,
                        style: TextStyle(
                          color: Color(palette.textPrimary),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        controller.canPersist
                            ? i18n.ledgerAttachedNote
                            : i18n.ledgerUnattachedNote,
                        style: TextStyle(
                          color: Color(palette.textSecondary),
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
                      style: TextStyle(
                        color: Color(palette.textPrimary),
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
                          child: Text(i18n.writeLedger),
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
                      ? Color(palette.statusInfo)
                      : Color(palette.hairline),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            i18n.peerDeliverySection,
                            style: TextStyle(
                              color: Color(palette.textPrimary),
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
                                      ? i18n.deliverViaPeer
                                      : i18n.localNotes,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        controller.localizedPeerStatus(i18n),
                        style: TextStyle(
                          color: Color(palette.textSecondary),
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
                        Text(
                          i18n.registerPeerTitle,
                          style: TextStyle(
                            color: Color(palette.textPrimary),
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
                              child: Text(i18n.registerButton),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      canRegister
                          ? i18n.registerReadyHint
                          : i18n.registerDisabledHint,
                      style: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            _buildSurfaceCard(
              color: Color(palette.surfaceRaised),
              child: Center(
                child: Text(
                  key: PlayPresentationHostPage.visualDeferredKey,
                  i18n.visualOwnershipFooter,
                  style: TextStyle(
                    color: Color(palette.textSecondary),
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
