/// Shared bridge between device pairing and collab edit panel (web-safe).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';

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

final class CollabPeerSyncBridge extends ChangeNotifier {
  CollabLedger? ledger;
  CollabPeerSyncHooks hooks = const CollabPeerSyncHooks();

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
    notifyListeners();
  }
}
