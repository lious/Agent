import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  test('rich timeline JSON is invertible and keeps effects and metadata', () {
    final original = richTimeline();
    final copy = InterchangeTimeline.fromJson(original.toJson());
    expect(copy, original);
    expect(clipOf(copy, 'v1-c1')!.effects.single.effectId, 'gaussian_blur');
    expect(copy.metadata['show'], 'pilot');
  });

  test('models reject negative durations and inverted source ranges', () {
    expect(
      () => InterchangeClip(
        id: 'c',
        name: 'c',
        timelineStart: InterchangeTime.seconds(-1),
        duration: InterchangeTime.seconds(1),
        sourceIn: InterchangeTime.zero,
        sourceOut: InterchangeTime.seconds(1),
      ),
      throwsArgumentError,
    );
    expect(
      () => InterchangeClip(
        id: 'c',
        name: 'c',
        timelineStart: InterchangeTime.zero,
        duration: InterchangeTime.seconds(1),
        sourceIn: InterchangeTime.seconds(5),
        sourceOut: InterchangeTime.seconds(1),
      ),
      throwsArgumentError,
    );
    expect(
      () => InterchangeGap(
        id: 'g',
        timelineStart: InterchangeTime.zero,
        duration: InterchangeTime.rational(-1, 1),
      ),
      throwsArgumentError,
    );
  });

  test('computed duration uses the latest track or marker end', () {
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
              name: 'c',
              timelineStart: InterchangeTime.seconds(2),
              duration: InterchangeTime.seconds(3),
              sourceIn: InterchangeTime.zero,
              sourceOut: InterchangeTime.seconds(3),
            ),
          ],
        ),
      ],
      markers: [
        InterchangeMarker(
          id: 'm',
          time: InterchangeTime.seconds(8),
          name: 'end',
          duration: InterchangeTime.seconds(1),
        ),
      ],
    );
    expect(timeline.computedDuration, InterchangeTime.seconds(9));
  });

  test(
    'effect fingerprints are stable regardless of parameter insert order',
    () {
      final a = InterchangeEffect(
        id: 'e',
        effectId: 'blur',
        name: 'Blur',
        parameters: const {'b': '2', 'a': '1'},
      );
      final b = InterchangeEffect(
        id: 'e',
        effectId: 'blur',
        name: 'Blur',
        parameters: const {'a': '1', 'b': '2'},
      );
      expect(a, b);
      expect(a.fingerprintSource, b.fingerprintSource);
      expect(a.fingerprintSource, 'blur:Blur{a=1,b=2}');
    },
  );
}
