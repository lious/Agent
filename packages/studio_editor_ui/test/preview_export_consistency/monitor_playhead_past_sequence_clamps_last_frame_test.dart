import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:test/test.dart';

void main() {
  test(
    'playhead at or past sequence duration clamps to last delivery frame',
    () {
      // 3 frames @ 30fps → sequence duration = 3/30 s = 100000 us.
      // frameCount = 3; last index = 2.
      const sequenceDurationUs = 100000; // exact 3/30
      const frameCount = 3;

      // Mid-sequence: still floor into frame 1.
      expect(
        monitorDeliveryFrameIndex(
          playheadUs: 50000,
          fpsNumerator: 30,
          fpsDenominator: 1,
          sequenceDurationUs: sequenceDurationUs,
          frameCount: frameCount,
        ),
        1,
      );

      // Exactly at sequence duration → last frame.
      expect(
        monitorDeliveryFrameIndex(
          playheadUs: sequenceDurationUs,
          fpsNumerator: 30,
          fpsDenominator: 1,
          sequenceDurationUs: sequenceDurationUs,
          frameCount: frameCount,
        ),
        frameCount - 1,
      );

      // Past sequence duration (within 10s ruler) → still last frame.
      expect(
        monitorDeliveryFrameIndex(
          playheadUs: 5 * 1000000,
          fpsNumerator: 30,
          fpsDenominator: 1,
          sequenceDurationUs: sequenceDurationUs,
          frameCount: frameCount,
        ),
        frameCount - 1,
      );
    },
  );

  test(
    'frameCount == 0 yields no delivery index (opaque black path)',
    () {
      expect(
        monitorDeliveryFrameIndex(
          playheadUs: 0,
          fpsNumerator: 30,
          fpsDenominator: 1,
          sequenceDurationUs: 0,
          frameCount: 0,
        ),
        isNull,
      );
      expect(
        monitorDeliveryFrameIndex(
          playheadUs: 1000000,
          fpsNumerator: 30,
          fpsDenominator: 1,
          sequenceDurationUs: 0,
          frameCount: 0,
        ),
        isNull,
      );
    },
  );

  test(
    'caption sample time for clamped last frame is frameTime(frameCount-1)',
    () {
      const frameCount = 3;
      final fps = FrameRate(30, 1);
      final sample = captionSampleTimeForMonitorDelivery(
        deliveryFrameIndex: frameCount - 1,
        fpsNumerator: 30,
        fpsDenominator: 1,
      );
      expect(sample, fps.frameTime(BigInt.from(frameCount - 1)));
    },
  );
}
