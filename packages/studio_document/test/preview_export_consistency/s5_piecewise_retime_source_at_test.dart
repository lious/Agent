import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Design 3.11 item 10: piecewise uses RetimeMap.sourceAt (video+audio);
/// source-anchored captions use invert → timeline (+ host start).
void main() {
  Map clipPiecewise({
    required List<RetimeKnot> knots,
    Q? timelineStart,
    Q? sourceStart,
  }) {
    final map = RetimeMap.piecewise(knots: knots);
    return {
      'id': 'c1',
      'timelineRange': {
        'start': (timelineStart ?? Q.of(10)).toJson(),
        'duration': map.duration.toJson(),
      },
      'sourceRange': {
        'start': (sourceStart ?? Q.of(0)).toJson(),
        'duration': map.sourceDuration.toJson(),
      },
      'timeMap': map.toJson(),
      'source': {'id': 'a1', 'version': 'v1', 'streamId': 's1'},
      'enabled': true,
    };
  }

  test('RetimeMap.fromClipTimeMap reads piecewise knots', () {
    final clip = clipPiecewise(
      knots: [
        RetimeKnot(Q.of(0), Q.of(0)),
        RetimeKnot(Q.of(2), Q.of(1)),
        RetimeKnot(Q.of(4), Q.of(5)),
      ],
    );
    final map = RetimeMap.fromClipTimeMap(clip);
    expect(map.kind, 'piecewise');
    expect(map.sourceAt(Q.of(3)), Q.of(3));
  });

  test(
    'projectSourceCaptionTimeline uses invert + host timeline start (not linear rate)',
    () {
      final clip = clipPiecewise(
        knots: [
          RetimeKnot(Q.of(0), Q.of(0)),
          RetimeKnot(Q.of(2), Q.of(1)),
          RetimeKnot(Q.of(4), Q.of(5)),
        ],
        timelineStart: Q.of(10),
      );
      // Source-local [1, duration 2] → invert(1)=2, invert(3)=3 → timeline [12, 1]
      final projected = projectSourceCaptionTimeline(
        clip,
        TimeRange(Q.of(1), Q.of(2)),
      );
      expect(projected.start, Q.of(12));
      expect(projected.duration, Q.of(1));
    },
  );

  test(
    'projectSourceCaptionTimeline keeps ANCHOR_OUT_OF_RANGE (not INVALID_RANGE)',
    () {
      final clip = clipPiecewise(
        knots: [
          RetimeKnot(Q.of(0), Q.of(0)),
          RetimeKnot(Q.of(2), Q.of(1)),
          RetimeKnot(Q.of(4), Q.of(5)),
        ],
      );
      expect(
        () => projectSourceCaptionTimeline(
          clip,
          TimeRange(Q.of(4), Q.of(2)), // 4+2=6 > sourceDuration 5
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'ANCHOR_OUT_OF_RANGE',
          ),
        ),
      );
    },
  );

  test('mapRetimeStereoPcm matches sourceAt sample picks', () {
    final map = RetimeMap.piecewise(
      knots: [
        RetimeKnot(Q.of(0), Q.of(0)),
        RetimeKnot(Q.of(1, 48000), Q.of(2, 48000)), // 2x first sample
        RetimeKnot(Q.of(2, 48000), Q.of(3, 48000)),
      ],
    );
    // source: 3 stereo frames with distinct L values 1,2,3
    final source = Float32List.fromList([
      1, 0,
      2, 0,
      3, 0,
    ]);
    final dest = mapRetimeStereoPcm(
      source: source,
      destFrames: 2,
      map: map,
    );
    // i=0 → sourceAt(0)=0 → sample 0 → 1
    // i=1 → sourceAt(1/48000)=2/48000 → sample 2 → 3
    expect(dest[0], 1);
    expect(dest[2], 3);
  });

  test('clipSourceOffsetAt equals RetimeMap.sourceAt for piecewise', () {
    final clip = clipPiecewise(
      knots: [
        RetimeKnot(Q.of(0), Q.of(0)),
        RetimeKnot(Q.of(2), Q.of(1)),
        RetimeKnot(Q.of(4), Q.of(5)),
      ],
    );
    expect(clipSourceOffsetAt(clip, Q.of(3)), Q.of(3));
    expect(clipSourceOffsetAt(clip, Q.of(2)), Q.of(1));
  });

  test('linear clipSourceOffsetAt allows out-of-range local (dissolve sample)', () {
    final clip = {
      'timelineRange': {
        'start': Q.of(0).toJson(),
        'duration': Q.of(2).toJson(),
      },
      'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    };
    // Same formula as pre-item-10 graph: rate * local, even if local > duration.
    expect(clipSourceOffsetAt(clip, Q.of(3)), Q.of(3));
    expect(clipSourceOffsetAt(clip, Q.of(-1)), Q.of(-1));
  });

  group('T1: RetimeMap.toFrameSegments single source of truth', () {
    test('multi-segment rational knots at 48kHz and 44.1kHz preserve exact frame sum and monotonic bounds', () {
      final map = RetimeMap.piecewise(
        knots: [
          RetimeKnot(Q.of(0), Q.of(0)),
          RetimeKnot(Q.of(1, 3), Q.of(1, 6)),
          RetimeKnot(Q.of(2, 3), Q.of(1, 2)),
          RetimeKnot(Q.of(1), Q.of(1)),
        ],
      );
      for (final sr in [48000, 44100]) {
        final srcFrames = sr;
        final destFrames = sr;
        final segs = map.toFrameSegments(
          srcFrames: srcFrames,
          destFrames: destFrames,
          sampleRate: sr,
        );
        expect(segs.length, 3);
        expect(segs.first.destStartFrame, 0);
        expect(segs.last.destEndFrame, destFrames);
        expect(segs.first.srcStartFrame, 0);
        expect(segs.last.srcEndFrame, srcFrames);
        var sumDest = 0;
        for (var i = 0; i < segs.length; i++) {
          final s = segs[i];
          expect(s.destStartFrame, lessThanOrEqualTo(s.destEndFrame));
          expect(s.srcStartFrame, lessThanOrEqualTo(s.srcEndFrame));
          expect(s.srcStartFrame, greaterThanOrEqualTo(0));
          expect(s.srcEndFrame, lessThanOrEqualTo(srcFrames));
          if (i > 0) {
            expect(s.destStartFrame, segs[i - 1].destEndFrame);
            expect(s.srcStartFrame, segs[i - 1].srcEndFrame);
          }
          sumDest += s.destEndFrame - s.destStartFrame;
        }
        expect(sumDest, destFrames);
      }
    });

    test('single-segment and zero-length degenerations are safe', () {
      final linear = RetimeMap.linear(rate: Q.of(2), duration: Q.of(1));
      final single = linear.toFrameSegments(
        srcFrames: 96000,
        destFrames: 48000,
        sampleRate: 48000,
      );
      expect(single.length, 1);
      expect(single.single.srcStartFrame, 0);
      expect(single.single.srcEndFrame, 96000);
      expect(single.single.destStartFrame, 0);
      expect(single.single.destEndFrame, 48000);

      expect(
        linear.toFrameSegments(srcFrames: 0, destFrames: 48000, sampleRate: 48000),
        isEmpty,
      );
      expect(
        linear.toFrameSegments(srcFrames: 96000, destFrames: 0, sampleRate: 48000),
        isEmpty,
      );
    });
  });
}
