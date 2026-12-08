import 'package:studio_collab_edit/studio_collab_edit.dart';

/// Hooks the collab panel attaches once a peer session is live.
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

/// Shared by desktop shell + PeerPanel. Not a Flutter ChangeNotifier.
final class CollabPeerSyncBridge {
  CollabLedger? ledger;
  CollabPeerSyncHooks hooks = const CollabPeerSyncHooks();
  void Function(EditProposal proposal)? onRemoteProposal;
  final List<void Function()> _listeners = [];

  void addListener(void Function() listener) => _listeners.add(listener);
  void removeListener(void Function() listener) => _listeners.remove(listener);
  void _notify() {
    for (final l in List.of(_listeners)) {
      l();
    }
  }

  void bindLedger(CollabLedger? value) {
    ledger = value;
    _notify();
  }

  void setHooks(CollabPeerSyncHooks value) {
    hooks = value;
    _notify();
  }

  void clearHooks() {
    hooks = const CollabPeerSyncHooks();
    _notify();
  }

  void deliverRemote(EditProposal proposal) {
    onRemoteProposal?.call(proposal);
  }
}
