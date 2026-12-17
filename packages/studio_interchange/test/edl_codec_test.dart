import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  const codec = EdlCodec();

  test('export is deterministic and lists structured losses', () {
    final timeline = richTimeline(frameRate: FrameRate.film24);
    final first = codec.export(timeline);
    final second = codec.export(timeline);
    expect(second.document, first.document);
    expect(first.document.startsWith('TITLE: Rich Cut'), isTrue);
    expect(first.document.contains('FCM: NON-DROP FRAME'), isTrue);
    expect(first.document.contains('* FROM CLIP NAME: Interview A'), isTrue);
    expect(first.document.contains('* LOC:'), isTrue);
    final codes = first.warnings.map((w) => w.code).toSet();
    expect(
      codes,
      contains(InterchangeWarningCode.edlUnsupportedMultiVideoTrack),
    );
    expect(codes, contains(InterchangeWarningCode.edlUnsupportedEffect));
    expect(codes, contains(InterchangeWarningCode.edlUnsupportedAudioFilter));
    expect(codes, contains(InterchangeWarningCode.edlUnsupportedCaptionTrack));
    expect(
      codes,
      contains(InterchangeWarningCode.edlUnsupportedNestedMetadata),
    );
    expect(
      first.warnings
          .where(
            (w) =>
                w.code == InterchangeWarningCode.edlUnsupportedMultiVideoTrack,
          )
          .single
          .trackId,
      'v2',
    );
  });

  test(
    '24 fps single-video EDL round-trips names, times, dissolve, and markers',
    () {
      final original = richTimeline(
        frameRate: FrameRate.film24,
        includeSecondVideo: false,
        includeEffects: false,
        includeCaption: false,
        includeMetadata: false,
      );
      final exported = codec.export(original);
      expect(exported.document.contains('D   024'), isTrue);
      final imported = codec.import(exported.document);
      expect(imported.hasErrors, isFalse);
      final round = imported.timeline!;
      expect(round.name, 'Rich Cut');
      expect(round.frameRate, FrameRate.film24);
      expect(round.tracks.length, 3); // V + A + A2
      final videoClips = round.tracks.first.clips;
      expect(videoClips.map((c) => c.name), ['Interview A', 'Interview B']);
      expect(
        videoClips.first.sourceIn,
        InterchangeTime.fromFrames(24, FrameRate.film24),
      );
      expect(videoClips.first.timelineStart, InterchangeTime.zero);
      expect(
        round.tracks.first.transitions.single.type,
        TransitionType.dissolve,
      );
      expect(round.markers.single.name, 'Beat');
      expect(round.markers.single.color, 'RED');
      expect(round.markers.single.comment, 'Downbeat');
    },
  );

  test(
    '29.97 drop-frame EDL uses semicolon timecode and round-trips frames',
    () {
      const rate = FrameRate.ntsc2997Drop;
      InterchangeTime f(int frames) => InterchangeTime.fromFrames(frames, rate);
      final timeline = InterchangeTimeline(
        id: 'df',
        name: 'DF Cut',
        frameRate: rate,
        tracks: [
          InterchangeTrack(
            id: 'v1',
            name: 'V1',
            kind: TrackKind.video,
            items: [
              InterchangeClip(
                id: 'c1',
                name: 'A',
                timelineStart: f(0),
                duration: f(1800),
                sourceIn: f(0),
                sourceOut: f(1800),
                media: const MediaReference(name: 'REEL1'),
              ),
            ],
          ),
        ],
        markers: [
          InterchangeMarker(
            id: 'm',
            time: f(1800),
            name: 'Minute',
            color: 'BLUE',
          ),
        ],
      );
      final exported = codec.export(timeline);
      expect(exported.document.contains('FCM: DROP FRAME'), isTrue);
      expect(exported.document.contains('00:01:00;02'), isTrue);
      expect(
        exported.document.contains('* LOC: 00:01:00;02 BLUE  Minute'),
        isTrue,
      );
      final imported = codec.import(exported.document);
      expect(imported.timeline!.frameRate, rate);
      expect(imported.timeline!.tracks.single.clips.single.duration, f(1800));
      expect(imported.timeline!.markers.single.time, f(1800));
    },
  );

  test(
    'unknown and invalid lines produce warnings; empty title-only EDL imports',
    () {
      const messy = '''
TITLE: Only Title
FCM: NON-DROP FRAME
this is not an event
* LOC: not-a-tc RED  X
''';
      final result = codec.import(messy);
      expect(result.timeline, isNotNull);
      expect(result.timeline!.tracks, isEmpty);
      expect(
        result.warnings.map((w) => w.code),
        containsAll([
          InterchangeWarningCode.edlUnknownLine,
          InterchangeWarningCode.edlInvalidLine,
        ]),
      );
    },
  );

  test('long reel names are truncated with a warning', () {
    final timeline = InterchangeTimeline(
      id: 't',
      name: 't',
      frameRate: FrameRate.film24,
      tracks: [
        InterchangeTrack(
          id: 'v',
          name: 'V',
          kind: TrackKind.video,
          items: [
            InterchangeClip(
              id: 'c',
              name: 'clip',
              timelineStart: InterchangeTime.zero,
              duration: InterchangeTime.seconds(1),
              sourceIn: InterchangeTime.zero,
              sourceOut: InterchangeTime.seconds(1),
              media: const MediaReference(name: 'VERYLONGREELNAME'),
            ),
          ],
        ),
      ],
    );
    final result = codec.export(timeline);
    expect(
      result.warnings.map((w) => w.code),
      contains(InterchangeWarningCode.edlTruncatedReelName),
    );
    expect(result.document.contains('VERYLONG'), isTrue);
  });
}
