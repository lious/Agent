import 'package:studio_contracts/studio_contracts.dart';

/// Returns true iff [trackId] is the bottom-most visible video track (lowest
/// ascending [order] after muted/solo visibility filtering).
bool isBottomVisibleVideoTrack({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
}) {
  if (visibleVideoTracks.isEmpty) return false;
  return visibleVideoTracks.first['id'] == trackId;
}

/// PEC G12 §3.6: transitions on non-bottom visible video tracks are refused
/// identically on preview and export with
/// `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`.
///
/// Bottom visible video track transitions are admitted as an opaque layer
/// (C = 255). Non-transition layers on upper tracks are admitted.
void admitMultiTrackLayerTransition({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool hasTransition,
}) {
  if (!hasTransition) return;
  if (!isBottomVisibleVideoTrack(
    visibleVideoTracks: visibleVideoTracks,
    trackId: trackId,
  )) {
    throw const StudioException('S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED');
  }
}
