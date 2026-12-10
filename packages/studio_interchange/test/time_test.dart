import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  group('FrameRate', () {
    test('known NTSC and integer rates reduce and compare equal', () {
      expect(
        FrameRate(numerator: 24000, denominator: 1001),
        FrameRate.film23976,
      );
      expect(FrameRate(numerator: 48, denominator: 2), FrameRate.film24);
      expect(FrameRate.film23976.framesPerSecond, closeTo(23.976023976, 1e-9));
      expect(FrameRate.ntsc2997Drop.displayFps, 30);
      expect(FrameRate.ntsc5994Drop.displayFps, 60);
      expect(FrameRate.film23976.displayFps, 24);
    });

    test('fromFps maps 23.976 / 29.97 / 59.94 back to exact rationals', () {
      expect(FrameRate.fromFps(23.976), FrameRate.film23976);
      expect(FrameRate.fromFps(29.97, dropFrame: true), FrameRate.ntsc2997Drop);
      expect(
        FrameRate.fromFps(29.97, dropFrame: false),
        FrameRate.ntsc2997NonDrop,
      );
      expect(FrameRate.fromFps(59.94, dropFrame: true), FrameRate.ntsc5994Drop);
      expect(FrameRate.fromFps(24), FrameRate.film24);
    });

    test('fromFps rejects non-finite or non-positive values', () {
      expect(() => FrameRate.fromFps(0), throwsArgumentError);
      expect(() => FrameRate.fromFps(double.nan), throwsArgumentError);
      expect(() => FrameRate.fromFps(double.infinity), throwsArgumentError);
    });

    test('29.97 drop-frame timecode converts through published anchors', () {
      const rate = FrameRate.ntsc2997Drop;
      expect(rate.formatTimecode(0), '00:00:00;00');
      expect(rate.formatTimecode(29), '00:00:00;29');
      expect(rate.formatTimecode(30), '00:00:01;00');
      expect(rate.formatTimecode(1799), '00:00:59;29');
      expect(rate.formatTimecode(1800), '00:01:00;02');
      expect(rate.formatTimecode(17982), '00:10:00;00');
      expect(rate.parseTimecode('00:00:00;00'), 0);
      expect(rate.parseTimecode('00:00:59;29'), 1799);
      expect(rate.parseTimecode('00:01:00;02'), 1800);
      expect(rate.parseTimecode('00:10:00;00'), 17982);
      for (final frame in [
        0,
        1,
        29,
        30,
        1798,
        1799,
        1800,
        3596,
        17982,
        18000,
      ]) {
        expect(rate.parseTimecode(rate.formatTimecode(frame)), frame);
      }
    });

    test('59.94 drop-frame drops four frames each minute except the tenth', () {
      const rate = FrameRate.ntsc5994Drop;
      expect(rate.formatTimecode(0), '00:00:00;00');
      expect(rate.formatTimecode(3599), '00:00:59;59');
      expect(rate.formatTimecode(3600), '00:01:00;04');
      expect(rate.parseTimecode('00:01:00;04'), 3600);
    });

    test('non-drop timecode uses colons and is invertible', () {
      const rate = FrameRate.film24;
      expect(rate.formatTimecode(24 * 60), '00:01:00:00');
      expect(rate.parseTimecode('01:00:00:00'), 24 * 3600);
      expect(
        () => rate.parseTimecode('00:00:00;00'),
        throwsA(isA<FormatException>()),
      );
      expect(() => rate.parseTimecode('nope'), throwsA(isA<FormatException>()));
    });
  });

  group('InterchangeTime', () {
    test('reduces fractions and adds exactly at 23.976', () {
      final a = InterchangeTime.fromFrames(1, FrameRate.film23976);
      expect(a.toFcpxml(), '1001/24000s');
      expect(a + a, InterchangeTime.fromFrames(2, FrameRate.film23976));
      expect(a + a, InterchangeTime.rational(1001, 12000));
      expect((a + a).toFcpxml(), '1001/12000s');
      expect(InterchangeTime.rational(0, 99), InterchangeTime.zero);
      expect(InterchangeTime.rational(10, -5), InterchangeTime.rational(-2, 1));
    });

    test('FCPXML parse/format is canonical and rejects junk', () {
      expect(InterchangeTime.parseFcpxml('0s').toFcpxml(), '0s');
      expect(InterchangeTime.parseFcpxml('5s').toFcpxml(), '5s');
      expect(
        InterchangeTime.parseFcpxml('1001/24000s').toFcpxml(),
        '1001/24000s',
      );
      expect(InterchangeTime.parseFcpxml('2/4s').toFcpxml(), '1/2s');
      expect(() => InterchangeTime.parseFcpxml('12'), throwsFormatException);
      expect(() => InterchangeTime.rational(1, 0), throwsArgumentError);
    });

    test('comparison and ranges cover overlap, subtract, and empty', () {
      final a = InterchangeRange.fromStartDuration(
        start: InterchangeTime.seconds(0),
        duration: InterchangeTime.seconds(10),
      );
      final b = InterchangeRange(
        start: InterchangeTime.seconds(7),
        end: InterchangeTime.seconds(15),
      );
      expect(
        a.intersection(b),
        InterchangeRange(
          start: InterchangeTime.seconds(7),
          end: InterchangeTime.seconds(10),
        ),
      );
      expect(a.subtract(b), [
        InterchangeRange(
          start: InterchangeTime.seconds(0),
          end: InterchangeTime.seconds(7),
        ),
      ]);
      expect(a.overlaps(b), isTrue);
      expect(a.containsTime(InterchangeTime.seconds(0)), isTrue);
      expect(a.containsTime(InterchangeTime.seconds(10)), isFalse);
      expect(
        () => InterchangeRange(
          start: InterchangeTime.seconds(2),
          end: InterchangeTime.seconds(1),
        ),
        throwsArgumentError,
      );
    });

    test('toFrames is exact when aligned and rounds otherwise', () {
      const rate = FrameRate.film24;
      final exact = InterchangeTime.fromFrames(10, rate);
      expect(exact.toFrames(rate, round: false), 10);
      expect(exact.isFrameAligned(rate), isTrue);
      final half = InterchangeTime.rational(1, 48); // half a 24 fps frame
      expect(half.toFrames(rate), 1);
      expect(half.isFrameAligned(rate), isFalse);
      expect(() => half.toFrames(rate, round: false), throwsStateError);
    });
  });
}
