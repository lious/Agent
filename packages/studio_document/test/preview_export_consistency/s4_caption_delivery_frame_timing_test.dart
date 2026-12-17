import 'package:studio_document/caption_delivery_frame.dart';
import 'package:studio_document/time.dart';
import 'package:test/test.dart';

void main() {
  final fps30 = FrameRate(30, 1);
  final fpsNtsc = FrameRate(30000, 1001);

  group('captionCoversDeliveryFrame', () {
    test('left-closed right-open on exact rationals', () {
      final range = TimeRange(Q.of(1, 30), Q.of(2, 30)); // [1/30, 3/30)
      expect(
        captionCoversDeliveryFrame(
          captionStart: range.start,
          captionEnd: range.end,
          sequenceFps: fps30,
          deliveryFrameIndex: 0,
        ),
        isFalse,
      );
      expect(
        captionCoversDeliveryFrame(
          captionStart: range.start,
          captionEnd: range.end,
          sequenceFps: fps30,
          deliveryFrameIndex: 1,
        ),
        isTrue,
      );
      expect(
        captionCoversDeliveryFrame(
          captionStart: range.start,
          captionEnd: range.end,
          sequenceFps: fps30,
          deliveryFrameIndex: 2,
        ),
        isTrue,
      );
      expect(
        captionCoversDeliveryFrame(
          captionStart: range.start,
          captionEnd: range.end,
          sequenceFps: fps30,
          deliveryFrameIndex: 3,
        ),
        isFalse,
        reason: 'frameTime(3)=3/30 == end → not covered',
      );
    });

    test('NTSC frameTime compare without us rounding for hit test', () {
      // caption [0, 1001/30000) covers only delivery frame 0 at 30000/1001
      expect(
        captionCoversDeliveryFrame(
          captionStart: Q.of(0),
          captionEnd: Q(BigInt.from(1001), BigInt.from(30000)),
          sequenceFps: fpsNtsc,
          deliveryFrameIndex: 0,
        ),
        isTrue,
      );
      expect(
        captionCoversDeliveryFrame(
          captionStart: Q.of(0),
          captionEnd: Q(BigInt.from(1001), BigInt.from(30000)),
          sequenceFps: fpsNtsc,
          deliveryFrameIndex: 1,
        ),
        isFalse,
      );
    });
  });

  group('captionLocalTimeUs / captionDurationUs', () {
    test('one tiesToEven on rational difference (not two us truncations)', () {
      // frame 1 at 30fps → 1/30 s; caption start 0 → local = 1/30 s = 33333.333... us
      // tiesToEven on n/d * 1e6: (1*1e6)/(30) = 33333.333 → rem*2 vs den → 33333
      expect(
        captionLocalTimeUs(
          captionStart: Q.of(0),
          sequenceFps: fps30,
          deliveryFrameIndex: 1,
        ),
        33333,
      );
      // duration 1/30 → same 33333
      expect(
        captionDurationUs(
          captionStart: Q.of(0),
          captionEnd: Q.of(1, 30),
        ),
        33333,
      );
    });

    test('half-up ties-to-even at exact half microsecond boundary', () {
      // Choose diff such that us = k+0.5 exactly for even/odd k.
      // 1/2000000 s * 1e6 = 0.5 us → ties to even → 0
      expect(
        captionDurationUs(
          captionStart: Q.of(0),
          captionEnd: Q.of(1, 2000000),
        ),
        0,
      );
      // 3/2000000 s * 1e6 = 1.5 → ties to even → 2
      expect(
        captionDurationUs(
          captionStart: Q.of(0),
          captionEnd: Q.of(3, 2000000),
        ),
        2,
      );
    });

    test('hit path localTimeUs is non-negative', () {
      final start = Q.of(1, 30);
      expect(
        captionCoversDeliveryFrame(
          captionStart: start,
          captionEnd: Q.of(5, 30),
          sequenceFps: fps30,
          deliveryFrameIndex: 1,
        ),
        isTrue,
      );
      expect(
        captionLocalTimeUs(
          captionStart: start,
          sequenceFps: fps30,
          deliveryFrameIndex: 1,
        ),
        0,
      );
    });
  });
}
