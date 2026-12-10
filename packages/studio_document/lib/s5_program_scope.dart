import 'package:studio_contracts/studio_contracts.dart';

import 'time.dart';

/// Task 11 S5: speed change and multi-video-track are not in the program
/// compositor yet. Call before composing / TimelineVideoGraph admit so the
/// refuse is a StudioException (not a silent drop or StateError).
void admitS5ProgramScope({
  required int videoTrackCount,
  required Iterable<Q> clipRates,
}) {
  if (videoTrackCount > 1) {
    throw const StudioException('S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED');
  }
  for (final rate in clipRates) {
    if (rate != Q.of(1)) {
      throw const StudioException('RETIME_RENDER_NOT_IMPLEMENTED');
    }
  }
}
