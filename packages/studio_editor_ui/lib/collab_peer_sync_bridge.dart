/// Shared bridge between device pairing and collab/play panels (web-safe).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';

final class CollabPeerSyncHooks {
  const CollabPeerSyncHooks({
    this.submit,
    this.catchUp,
    this.fetchById,
    this.fetchPlayById,
    this.pushSubscribed = false,
  });

  final Future<void> Function(EditProposal proposal)? submit;
  final Future<List<Map<String, Object?>>> Function(int sinceSeq)? catchUp;
  final Future<EditProposal?> Function(String proposalId)? fetchById;
  /// Fetch a play envelope body by playEventId (`play.get`).
  final Future<Map<String, Object?>?> Function(String playEventId)? fetchPlayById;
  final bool pushSubscribed;

  bool get isLive => submit != null || catchUp != null || pushSubscribed;
}

final class CollabPeerSyncBridge extends ChangeNotifier {
  CollabLedger? ledger;
  CollabPeerSyncHooks hooks = const CollabPeerSyncHooks();
  void Function(EditProposal proposal)? onRemoteProposal;

  /// Paired `play.deliver` sender (joiner client or host local applicator).
  Future<Map<String, Object?>> Function(Map<String, Object?> body)? playSend;

  /// Offer deviceId of the currently paired peer. Null when unpaired.
  String? pairedPeerDeviceId;

  /// Incoming play.envelope from subscribe pump.
  void Function(Map<String, Object?> envelope)? onPlayEnvelope;

  /// Host-side applicator supplied by the open play presentation page.
  Future<Map<String, dynamic>?> Function(
    String fingerprint,
    Map<String, dynamic> body,
  )? playDeliverHandler;

  /// Web / unpaired honesty override for play presentation.
  String? playDeliveryBlockedReason;

  /// Look up play-session scopes for a peer offer deviceId when that device is
  /// already registered on the open play session. Null / missing ⇒ unmapped
  /// (confidential play must not be pushed). Does not invent bindings.
  Set<String>? Function(String peerDeviceId)? scopesForPlayDeviceId;

  void bindLedger(CollabLedger? value) {
    ledger = value;
    notifyListeners();
  }

  void setHooks(CollabPeerSyncHooks value) {
    hooks = value;
    notifyListeners();
  }

  void clearHooks() {
    hooks = const CollabPeerSyncHooks();
    playSend = null;
    pairedPeerDeviceId = null;
    notifyListeners();
  }

  void deliverRemote(EditProposal proposal) {
    onRemoteProposal?.call(proposal);
  }

  final List<Map<String, Object?>> _pendingPlayEnvelopes = [];

  void deliverPlayEnvelope(Map<String, Object?> envelope) {
    final listener = onPlayEnvelope;
    if (listener == null) {
      _pendingPlayEnvelopes.add(Map<String, Object?>.from(envelope));
      return;
    }
    listener(envelope);
  }

  /// Attach the open play presentation listener and drain envelopes that
  /// arrived while the page was not listening (reconnect catch-up).
  void setPlayEnvelopeListener(
    void Function(Map<String, Object?> envelope)? listener,
  ) {
    onPlayEnvelope = listener;
    if (listener == null) return;
    final pending = List<Map<String, Object?>>.of(_pendingPlayEnvelopes);
    _pendingPlayEnvelopes.clear();
    for (final envelope in pending) {
      listener(envelope);
    }
  }

  /// Set by the shell so a dropped subscribe can refill gaps without
  /// applying queued edit proposals.
  Future<void> Function()? requestGapCatchUp;

  /// Live subscribe confirmed a sync-log seq. Shell forwards to collab watermark.
  void Function(int seq)? onConfirmedSyncSeq;

  void setPlaySend(
    Future<Map<String, Object?>> Function(Map<String, Object?> body)? send, {
    String? pairedPeerDeviceId,
    bool clearPairedDevice = false,
  }) {
    playSend = send;
    if (clearPairedDevice || send == null) {
      this.pairedPeerDeviceId = null;
    } else if (pairedPeerDeviceId != null) {
      this.pairedPeerDeviceId = pairedPeerDeviceId;
    }
    notifyListeners();
  }

  void setPairedPeerDeviceId(String? deviceId) {
    pairedPeerDeviceId = deviceId;
    notifyListeners();
  }

  void setPlayDeliverHandler(
    Future<Map<String, dynamic>?> Function(
      String fingerprint,
      Map<String, dynamic> body,
    )? handler,
  ) {
    // Do not notify: shell sets this while reacting to playSend/hooks notifies.
    // Re-notifying would re-enter _onPeerSyncBridge → attach loop.
    playDeliverHandler = handler;
  }
}
