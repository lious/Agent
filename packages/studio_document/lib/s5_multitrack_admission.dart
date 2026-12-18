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

/// PEC G17: Returns true iff [trackId] is a non-bottom visible video track
/// carrying a cross-dissolve transition (routed through the pure-Dart
/// coverage-preserving dissolve path).
bool upperTrackDissolveAdmitted({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool isCrossDissolve,
}) =>
    isCrossDissolve &&
    !isBottomVisibleVideoTrack(
      visibleVideoTracks: visibleVideoTracks,
      trackId: trackId,
    );

/// PEC G18: Returns true iff [trackId] is a non-bottom visible video track
/// carrying a directional wipe transition (routed through the pure-Dart
/// coverage-preserving hard-edge wipe path).
bool upperTrackWipeAdmitted({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool isWipeTransition,
}) =>
    isWipeTransition &&
    !isBottomVisibleVideoTrack(
      visibleVideoTracks: visibleVideoTracks,
      trackId: trackId,
    );

/// PEC G19: Returns true iff [trackId] is a non-bottom visible video track
/// carrying a directional push transition (routed through the pure-Dart
/// coverage-preserving push displacement path).
bool upperTrackPushAdmitted({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool isPushTransition,
}) =>
    isPushTransition &&
    !isBottomVisibleVideoTrack(
      visibleVideoTracks: visibleVideoTracks,
      trackId: trackId,
    );

/// PEC G20: Returns true iff [trackId] is a non-bottom visible video track
/// carrying a directional slide transition (routed through the pure-Dart
/// coverage-preserving slide-over path).
bool upperTrackSlideAdmitted({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool isSlideTransition,
}) =>
    isSlideTransition &&
    !isBottomVisibleVideoTrack(
      visibleVideoTracks: visibleVideoTracks,
      trackId: trackId,
    );

/// PEC G21: Returns true iff [trackId] is a non-bottom visible video track
/// carrying a dipToColor transition (routed through the pure-Dart
/// coverage-preserving two-phase dip-to-color path).
bool upperTrackDipToColorAdmitted({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool isDipToColorTransition,
}) =>
    isDipToColorTransition &&
    !isBottomVisibleVideoTrack(
      visibleVideoTracks: visibleVideoTracks,
      trackId: trackId,
    );

/// PEC G22: Returns true iff [trackId] is a non-bottom visible video track
/// carrying an irisWipe transition (routed through the pure-Dart
/// coverage-preserving hard-edge circular iris path).
bool upperTrackIrisWipeAdmitted({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool isIrisWipeTransition,
}) =>
    isIrisWipeTransition &&
    !isBottomVisibleVideoTrack(
      visibleVideoTracks: visibleVideoTracks,
      trackId: trackId,
    );

/// PEC G23: Returns true iff [trackId] is a non-bottom visible video track
/// carrying a clockWipe transition (routed through the pure-Dart
/// coverage-preserving hard-edge polar sector path).
bool upperTrackClockWipeAdmitted({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool isClockWipeTransition,
}) =>
    isClockWipeTransition &&
    !isBottomVisibleVideoTrack(
      visibleVideoTracks: visibleVideoTracks,
      trackId: trackId,
    );

/// PEC G24: Returns true iff [trackId] is a non-bottom visible video track
/// carrying a lumaWipe transition (routed through the pure-Dart
/// coverage-preserving linear-light lumaWipe path).
bool upperTrackLumaWipeAdmitted({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool isLumaWipeTransition,
}) =>
    isLumaWipeTransition &&
    !isBottomVisibleVideoTrack(
      visibleVideoTracks: visibleVideoTracks,
      trackId: trackId,
    );

/// PEC G25: Returns true iff [trackId] is a non-bottom visible video track
/// carrying a zoom transition (routed through the pure-Dart coverage-preserving
/// premultiplied bilinear zoom path).
bool upperTrackZoomAdmitted({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool isZoomTransition,
}) =>
    isZoomTransition &&
    !isBottomVisibleVideoTrack(
      visibleVideoTracks: visibleVideoTracks,
      trackId: trackId,
    );

/// PEC G12 §3.6 + G17 §2.1: non-dissolve transitions on non-bottom visible
/// video tracks are refused identically on preview and export with
/// S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED.
///
/// Bottom visible video track transitions are admitted as an opaque layer
/// (C = 255). Upper-track cross-dissolve (isCrossDissolve: true) is admitted
/// for coverage-preserving pure-Dart dissolve compositing.
void admitMultiTrackLayerTransition({
  required List<Map<String, dynamic>> visibleVideoTracks,
  required String trackId,
  required bool hasTransition,
  bool isCrossDissolve = false,
  bool isWipeTransition = false,
  bool isPushTransition = false,
  bool isSlideTransition = false,
  bool isDipToColorTransition = false,
  bool isIrisWipeTransition = false,
  bool isClockWipeTransition = false,
  bool isLumaWipeTransition = false,
  bool isZoomTransition = false,
}) {
  if (!hasTransition) return;
  if (isCrossDissolve) return;
  if (isWipeTransition) return;
  if (isPushTransition) return;
  if (isSlideTransition) return;
  if (isDipToColorTransition) return;
  if (isIrisWipeTransition) return;
  if (isClockWipeTransition) return;
  if (isLumaWipeTransition) return;
  if (isZoomTransition) return;
  if (!isBottomVisibleVideoTrack(
    visibleVideoTracks: visibleVideoTracks,
    trackId: trackId,
  )) {
    throw const StudioException('S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED');
  }
}
