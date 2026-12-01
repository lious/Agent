import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  test('logical clocks order by ticks then device id and are not a CRDT merge', () {
    final a = LogicalClock(1, 'device-a');
    final b = LogicalClock(1, 'device-b');
    final c = LogicalClock(2, 'device-a');
    expect(a < b, isTrue);
    expect(b < c, isTrue);
    expect(a.observe(c).ticks, 3);
    expect(a.tick().deviceId, 'device-a');
  });

  test('non-overlapping clips, parameters, and caption ranges do not collide', () {
    final clipA = CollabTarget.clip('clip-a');
    final clipB = CollabTarget.clip('clip-b');
    final opacity = CollabTarget.parameter('clip-a', 'opacity');
    final crop = CollabTarget.parameter('clip-a', 'crop');
    final early = CollabTarget.caption(
      'cue-1',
      range: TimeRange(Q.of(0), Q.of(1)),
    );
    final late = CollabTarget.caption(
      'cue-2',
      range: TimeRange(Q.of(2), Q.of(1)),
    );
    expect(clipA.overlaps(clipB), isFalse);
    expect(clipA.overlaps(opacity), isFalse);
    expect(opacity.overlaps(crop), isFalse);
    expect(early.overlaps(late), isFalse);
  });

  test('same clip, overlapping caption ranges, and collection targets collide', () {
    final clipA = CollabTarget.clip('clip-a');
    final early = CollabTarget.caption(
      'cue-1',
      range: TimeRange(Q.of(0), Q.of(2)),
    );
    final mid = CollabTarget.caption(
      'cue-2',
      range: TimeRange(Q.of(1), Q.of(2)),
    );
    expect(clipA.overlaps(CollabTarget.clip('clip-a')), isTrue);
    expect(early.overlaps(mid), isTrue);
    expect(overlapCode(early, mid), rangeOverlap);
    expect(
      CollabTarget.captionsCollection().overlaps(early),
      isTrue,
    );
    expect(CollabTarget.documentWide().overlaps(clipA), isTrue);
    expect(
      CollabTarget.aiWriteback(
        id: 'cue-1',
        range: TimeRange(Q.of(0), Q.of(1)),
      ).overlaps(early),
      isTrue,
    );
  });
}
