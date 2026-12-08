/// Shared bridge between device pairing and collab/play panels (web-safe).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';

final class CollabPeerSyncHooks {
  const CollabPeerSyncHooks({
    this.submit,
    this.catchUp,
    this.fetchById,
    this.pushSubscribed = false,
  });

  final Future<void> Function(EditProposal proposal)? submit;
  final Future<List<Map<String, Object?>>> Function(int sinceSeq)? catchUp;
  final Future<EditProposal?> Function(String proposalId)? fetchById;
  final bool pushSubscribed;

  bool get isLive => submit != null || catchUp != null || pushSubscribed;
}

final class CollabPeerSyncBridge extends ChangeNotifier {
  CollabLedger? ledger;
  CollabPeerSyncHooks hooks = const CollabPeerSyncHooks();
  void Function(EditProposal proposal)? onRemoteProposal;

  /// Paired `play.deliver` sender (joiner client or host local applicator).
  Future<Map<String, Object?>> Function(Map<String, Object?> body)? playSend;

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
    notifyListeners();
  }

  void deliverRemote(EditProposal proposal) {
    onRemoteProposal?.call(proposal);
  }

  void deliverPlayEnvelope(Map<String, Object?> envelope) {
    onPlayEnvelope?.call(envelope);
  }

  void setPlaySend(
    Future<Map<String, Object?>> Function(Map<String, Object?> body)? send,
  ) {
    playSend = send;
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
