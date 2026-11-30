/// Display-only I-006 leftover availability: video muted/solo on
/// SetTrackState, and the still-unadded TrimPlanner surface.
/// Not a SetTrackState muted/solo write path, not a TrimPlanner
/// runtime, not a new invert algebra, and not a FoundationApp
/// four-zone rewrite.
library;

import 'package:studio_contracts/studio_contracts.dart';

const trackVideoMuteSoloNotOpened = 'TRACK_VIDEO_MUTE_SOLO_NOT_OPENED';
const trimPlannerSurfaceNotAdded = 'TRIM_PLANNER_SURFACE_NOT_ADDED';
const syncMustNotBreakSilently = 'SYNC_MUST_NOT_BREAK_SILENTLY';
const invertAlgebraNotInvented = 'INVERT_ALGEBRA_NOT_INVENTED';
const featureNotImplemented = 'FEATURE_NOT_IMPLEMENTED';
const syncLocked = 'SYNC_LOCKED';

/// Official planned I-006 deliverable path. This slice does not add it.
const plannedTrimPlannerFile = 'packages/studio_document/lib/trim_planner.dart';

enum TrackEditAvailability { admitted, refused }

final class TrackEditTechniqueView {
  const TrackEditTechniqueView({
    required this.id,
    required this.availability,
    this.reasonCode,
  });

  final String id;
  final TrackEditAvailability availability;
  final String? reasonCode;
  bool get presentedAsAvailable =>
      availability == TrackEditAvailability.admitted;
}

final class TrackEditAvailabilityView {
  TrackEditAvailabilityView({required List<TrackEditTechniqueView> techniques})
    : techniques = List.unmodifiable(techniques);

  final List<TrackEditTechniqueView> techniques;

  bool get lockedMetaOpAvailable => true;
  bool get syncLockMetaOpAvailable => true;
  bool get ownLockBlocksMetaOp => false;
  bool get videoMutedOpenedOnSetTrackState => false;
  bool get videoSoloOpenedOnSetTrackState => false;
  bool get audioMutedSoloStayOnSetAudioTrackState => true;
  bool get captionSoloMutesPicture => false;
  bool get captionSoloOpenedOnSetTrackState => false;
  bool get trimPlannerSurfaceAdded => false;
  String get plannedTrimPlannerPath => plannedTrimPlannerFile;
  bool get silentlyBreakingSyncAllowed => false;
  bool get halfWriteOnSyncLockedMove => false;
  bool get newInvertAlgebraInvented => false;
  String get inversePatchKind => 'restoreSnapshot';
  bool get remappingRuntimeOpened => false;
  bool get nestRuntimeOpened => false;
  bool get p2Implemented => false;
  bool get lumaWipeRuntimeOpened => false;
  bool get i059Opened => false;
  bool get i060Opened => false;
  bool get widgetTreeInvented => false;
  bool get semanticTreeWidgetInvented => false;
  bool get foundationAppRewritten => false;
  bool get i004AssetAttachOpened => false;
  bool get imageDocumentOperatorsInvented => false;
  int get documentWrites => 0;
  int get userVersion => 9;

  TrackEditTechniqueView technique(String id) =>
      techniques.firstWhere((t) => t.id == id);
}

final class TrackEditAvailabilityDisplay {
  const TrackEditAvailabilityDisplay();

  TrackEditAvailabilityView present() {
    return TrackEditAvailabilityView(
      techniques: const [
        TrackEditTechniqueView(
          id: 'locked',
          availability: TrackEditAvailability.admitted,
        ),
        TrackEditTechniqueView(
          id: 'syncLock',
          availability: TrackEditAvailability.admitted,
        ),
        TrackEditTechniqueView(
          id: 'videoMuted',
          availability: TrackEditAvailability.refused,
          reasonCode: trackVideoMuteSoloNotOpened,
        ),
        TrackEditTechniqueView(
          id: 'videoSolo',
          availability: TrackEditAvailability.refused,
          reasonCode: trackVideoMuteSoloNotOpened,
        ),
        TrackEditTechniqueView(
          id: 'audioMutedSoloViaSetTrackState',
          availability: TrackEditAvailability.refused,
          reasonCode: trackVideoMuteSoloNotOpened,
        ),
        TrackEditTechniqueView(
          id: 'captionSolo',
          availability: TrackEditAvailability.refused,
          reasonCode: trackVideoMuteSoloNotOpened,
        ),
        TrackEditTechniqueView(
          id: 'trimPlanner',
          availability: TrackEditAvailability.refused,
          reasonCode: trimPlannerSurfaceNotAdded,
        ),
        TrackEditTechniqueView(
          id: 'silentDesync',
          availability: TrackEditAvailability.refused,
          reasonCode: syncMustNotBreakSilently,
        ),
        TrackEditTechniqueView(
          id: 'newInvertAlgebra',
          availability: TrackEditAvailability.refused,
          reasonCode: invertAlgebraNotInvented,
        ),
      ],
    );
  }

  Never refuseVideoMuteSoloWritePath() {
    throw const StudioException(trackVideoMuteSoloNotOpened, 'setTrackState');
  }

  Never refuseVideoMuteSoloAdmission() {
    throw const StudioException(featureNotImplemented, 'video-mute-solo');
  }

  Never refuseTrimPlannerSurface() {
    throw const StudioException(trimPlannerSurfaceNotAdded);
  }

  Never refuseSilentDesync() {
    throw const StudioException(syncMustNotBreakSilently);
  }

  Never refuseLockedSyncLockMove() {
    throw const StudioException(syncLocked);
  }

  Never refuseNewInvertAlgebra() {
    throw const StudioException(invertAlgebraNotInvented);
  }
}
