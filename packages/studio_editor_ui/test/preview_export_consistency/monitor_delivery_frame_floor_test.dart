import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:test/test.dart';

void main() {
  test(
    'monitor delivery index uses rational floor, not truncated microsecond division',
    () {
      // fps 30: truncated frameUs = 1000000 ~/ 30 = 33333.
      // Near end of delivery frame 1 [1/30, 2/30): us=66666.
      // Integer path: 66666 ~/ 33333 = 2.
      // Rational floor: frameIndex(66666/1e6, floor) = 1.
      const us = 66666;
      final truncated = us ~/ ((1000000 * 1) ~/ 30);
      expect(truncated, 2, reason: 'document the old integer divergence');

      final idx = deliveryFrameIndexFromPlayheadUs(
        playheadUs: us,
        fpsNumerator: 30,
        fpsDenominator: 1,
      );
      expect(idx, 1, reason: 'design 3.5 rational floor stays on frame 1');

      final fps = FrameRate(30, 1);
      final time = Q(BigInt.from(us), BigInt.from(1000000));
      expect(fps.frameIndex(time, Rounding.floor).toInt(), 1);
      expect(fps.frameIndex(time, Rounding.tiesToEven).toInt(), 2);
    },
  );

  test(
    'monitor delivery index rational floor for NTSC 30000/1001',
    () {
      // Truncated frameUs = (1000000 * 1001) ~/ 30000 = 33366.
      // us one below rational frameTime(2): diverges integer→2 vs floor→1.
      const us = 66732; // see design check: integer 2, rational floor 1
      final frameUs = (1000000 * 1001) ~/ 30000;
      expect(us ~/ frameUs, 2);

      final idx = deliveryFrameIndexFromPlayheadUs(
        playheadUs: us,
        fpsNumerator: 30000,
        fpsDenominator: 1001,
      );
      expect(idx, 1);

      expect(deliveryFrameIndexFromPlayheadUs(
        playheadUs: 0,
        fpsNumerator: 30,
        fpsDenominator: 1,
      ), 0);
      expect(deliveryFrameIndexFromPlayheadUs(
        playheadUs: -1,
        fpsNumerator: 30,
        fpsDenominator: 1,
      ), 0);
    },
  );
}
