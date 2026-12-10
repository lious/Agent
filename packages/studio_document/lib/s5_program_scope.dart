import 'package:studio_contracts/studio_contracts.dart';

import 'time.dart';

/// Task 11 S5: TimelineVideoGraph remains single-video-track (multi-track uses
/// the encodeS1 stack path). Constant linear rate is admitted here; piecewise /
/// speed-curve kinds are refused at the clip timeMap.kind checks.
void admitS5ProgramScope({
  required int videoTrackCount,
  required Iterable<Q> clipRates,
}) {
  if (videoTrackCount > 1) {
    throw const StudioException('S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED');
  }
  for (final rate in clipRates) {
    if (rate <= Q.of(0)) {
      throw const StudioException('TIME_MAP_MISMATCH');
    }
  }
}
