import 'package:studio_collab_edit/studio_collab_edit.dart';

/// Hooks the collab panel attaches once a peer session is live.
final class CollabPeerSyncHooks {
  const CollabPeerSyncHooks({
    this.submit,
    this.catchUp,
    this.fetchById,
  });

  final Future<void> Function(EditProposal proposal)? submit;
  final Future<List<Map<String, Object?>>> Function(int sinceSeq)? catchUp;
  final Future<EditProposal?> Function(String proposalId)? fetchById;

  bool get isLive => submit != null || catchUp != null;
}

/// Shared by desktop shell + PeerPanel. Not a Flutter ChangeNotifier.
final class CollabPeerSyncBridge {
  CollabLedger? ledger;
  CollabPeerSyncHooks hooks = const CollabPeerSyncHooks();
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
}
