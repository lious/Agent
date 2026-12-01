/// Guarded erase-session review. This does not call
/// EraseLayerSession.proposeSmartMask, does not invent a real inpaint
/// engine, and does not auto-accept a result.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'snapshot.dart';

final class EraseAuditEntry {
  const EraseAuditEntry({
    required this.action,
    required this.proposalId,
    required this.lockedTiles,
  });

  final String action, proposalId;
  final Set<String> lockedTiles;
}

final class EraseSessionEngine {
  EraseSessionEngine({this.originalHash = 'orig-frame'});

  final String originalHash;
  final Set<String> lockedTiles = {};
  EraseRegionProposal? staged;
  bool reviewedSideBySide = false;
  bool committed = false;
  String? acceptedProposalId;
  final List<EraseAuditEntry> audit = [];
  final List<String?> _undo = [];
  final List<String?> _redo = [];

  bool get i045Claimed => false;
  bool get i043Claimed => false;
  bool get v012Passed => false;
  bool get autoPassEnabled => false;
  bool get autoAccepted => false;
  bool get proposeSmartMaskInvoked => false;
  bool get lockedPixelsUntouched => true;
  int get transactionCount => committed ? 1 : 0;

  void lockTiles(Iterable<String> tiles) {
    lockedTiles.addAll(tiles);
  }

  EraseRegionProposal propose({
    required EraseRegionKind kind,
    required Iterable<String> tileIds,
    String? id,
  }) {
    final tiles = Set<String>.from(tileIds);
    if (tiles.any(lockedTiles.contains)) {
      throw const StudioException(eraseLockedRegionProtected, 'locked');
    }
    staged = EraseRegionProposal(
      id: id ?? 'erase-${kind.name}',
      kind: kind,
      tileIds: tiles,
    );
    reviewedSideBySide = false;
    return staged!;
  }

  void reviewSideBySide() {
    if (staged == null) {
      throw const StudioException(eraseProposalNotFound, 'review');
    }
    reviewedSideBySide = true;
  }

  void autoAccept() {
    throw const StudioException(eraseUngatedAutoAcceptForbidden, 'auto');
  }

  void accept({required bool userAccepted}) {
    if (!userAccepted) {
      throw const StudioException(eraseUngatedAutoAcceptForbidden, 'accept');
    }
    if (staged == null) {
      throw const StudioException(eraseProposalNotFound, 'accept');
    }
    if (!reviewedSideBySide) {
      throw const StudioException(eraseReviewRequired, 'review');
    }
    if (staged!.tileIds.any(lockedTiles.contains)) {
      throw const StudioException(eraseLockedRegionProtected, 'accept');
    }
    _undo.add(acceptedProposalId);
    _redo.clear();
    acceptedProposalId = staged!.id;
    committed = true;
    audit.add(
      EraseAuditEntry(
        action: 'accepted',
        proposalId: staged!.id,
        lockedTiles: {...lockedTiles},
      ),
    );
  }

  void reject() {
    if (staged == null) {
      throw const StudioException(eraseProposalNotFound, 'reject');
    }
    audit.add(
      EraseAuditEntry(
        action: 'rejected',
        proposalId: staged!.id,
        lockedTiles: {...lockedTiles},
      ),
    );
    staged = null;
    reviewedSideBySide = false;
  }

  void undo() {
    if (_undo.isEmpty && !committed) return;
    _redo.add(acceptedProposalId);
    acceptedProposalId = _undo.isEmpty ? null : _undo.removeLast();
    committed = acceptedProposalId != null;
    audit.add(
      EraseAuditEntry(
        action: 'undone',
        proposalId: acceptedProposalId ?? 'none',
        lockedTiles: {...lockedTiles},
      ),
    );
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(acceptedProposalId);
    acceptedProposalId = _redo.removeLast();
    committed = acceptedProposalId != null;
  }
}
