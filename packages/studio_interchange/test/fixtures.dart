import 'package:studio_interchange/studio_interchange.dart';

InterchangeTimeline richTimeline({
  FrameRate frameRate = FrameRate.film23976,
  bool includeSecondVideo = true,
  bool includeEffects = true,
  bool includeCaption = true,
  bool includeMetadata = true,
}) {
  InterchangeTime f(int frames) =>
      InterchangeTime.fromFrames(frames, frameRate);
  final videoA = InterchangeClip(
    id: 'v1-c1',
    name: 'Interview A',
    timelineStart: f(0),
    duration: f(48),
    sourceIn: f(24),
    sourceOut: f(72),
    media: MediaReference(
      mediaId: 'asset-a',
      name: 'INT_A',
      targetUrl: 'file:///media/int_a.mov',
      availableStart: f(0),
      availableDuration: f(240),
    ),
    effects: includeEffects
        ? [
            InterchangeEffect(
              id: 'fx-blur',
              effectId: 'gaussian_blur',
              name: 'Gaussian Blur',
              parameters: const {'radius': '12', 'sigma': '3.5'},
            ),
          ]
        : const [],
    metadata: includeMetadata ? const {'scene': '1', 'take': '3'} : const {},
  );
  final videoB = InterchangeClip(
    id: 'v1-c2',
    name: 'Interview B',
    timelineStart: f(48),
    duration: f(48),
    sourceIn: f(0),
    sourceOut: f(48),
    media: const MediaReference(
      mediaId: 'asset-b',
      name: 'INT_B',
      targetUrl: 'file:///media/int_b.mov',
    ),
  );
  final dissolve = InterchangeTransition(
    id: 'v1-d1',
    name: 'Cross Dissolve',
    type: TransitionType.dissolve,
    timelineStart: f(36),
    duration: f(24),
    outgoingClipId: 'v1-c1',
    incomingClipId: 'v1-c2',
  );
  final video2 = InterchangeClip(
    id: 'v2-c1',
    name: 'B-roll',
    timelineStart: f(12),
    duration: f(36),
    sourceIn: f(0),
    sourceOut: f(36),
    media: const MediaReference(
      mediaId: 'asset-c',
      name: 'BROLL',
      targetUrl: 'file:///media/broll.mov',
    ),
  );
  final audio1 = InterchangeClip(
    id: 'a1-c1',
    name: 'Boom',
    timelineStart: f(0),
    duration: f(96),
    sourceIn: f(24),
    sourceOut: f(120),
    media: const MediaReference(
      mediaId: 'asset-a',
      name: 'INT_A',
      targetUrl: 'file:///media/int_a.mov',
    ),
  );
  final audio2 = InterchangeClip(
    id: 'a2-c1',
    name: 'Music',
    timelineStart: f(24),
    duration: f(48),
    sourceIn: f(0),
    sourceOut: f(48),
    media: const MediaReference(
      mediaId: 'asset-m',
      name: 'MUSIC',
      targetUrl: 'file:///media/music.wav',
    ),
    effects: includeEffects
        ? [
            InterchangeEffect(
              id: 'fx-eq',
              effectId: 'parametric_eq',
              name: 'EQ',
              parameters: const {'low': '-2', 'high': '1'},
            ),
          ]
        : const [],
  );
  return InterchangeTimeline(
    id: 'tl-rich',
    name: 'Rich Cut',
    frameRate: frameRate,
    width: 1920,
    height: 1080,
    startTimecode: InterchangeTime.zero,
    duration: f(96),
    metadata: includeMetadata ? const {'show': 'pilot'} : const {},
    markers: [
      InterchangeMarker(
        id: 'mk-1',
        time: f(12),
        name: 'Beat',
        duration: f(1),
        color: 'RED',
        comment: 'Downbeat',
        trackId: 'v1',
      ),
    ],
    tracks: [
      InterchangeTrack(
        id: 'v1',
        name: 'V1',
        kind: TrackKind.video,
        items: [videoA, dissolve, videoB],
      ),
      if (includeSecondVideo)
        InterchangeTrack(
          id: 'v2',
          name: 'V2',
          kind: TrackKind.video,
          items: [video2],
        ),
      InterchangeTrack(
        id: 'a1',
        name: 'A1',
        kind: TrackKind.audio,
        items: [audio1],
      ),
      InterchangeTrack(
        id: 'a2',
        name: 'A2',
        kind: TrackKind.audio,
        items: [audio2],
      ),
      if (includeCaption)
        InterchangeTrack(
          id: 'cc1',
          name: 'Captions',
          kind: TrackKind.caption,
          items: [
            InterchangeClip(
              id: 'cc-c1',
              name: 'Hello',
              timelineStart: f(0),
              duration: f(24),
              sourceIn: InterchangeTime.zero,
              sourceOut: f(24),
            ),
          ],
        ),
    ],
  );
}

InterchangeClip? clipOf(InterchangeTimeline timeline, String id) {
  for (final track in timeline.tracks) {
    for (final clip in track.clips) {
      if (clip.id == id) {
        return clip;
      }
    }
  }
  return null;
}
