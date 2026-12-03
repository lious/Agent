/// Immutable rational time, ranges, and frame-rate / timecode helpers.
/// Web-safe: this library does not import the dart IO library.
library;

/// Exact rational frame rate, including common integer and NTSC rates.
final class FrameRate {
  const FrameRate._(this.numerator, this.denominator, this.dropFrame);

  factory FrameRate({
    required int numerator,
    required int denominator,
    bool dropFrame = false,
  }) {
    if (numerator <= 0 || denominator <= 0) {
      throw ArgumentError(
        'FrameRate numerator and denominator must be positive',
      );
    }
    final g = gcd(numerator, denominator);
    return FrameRate._(numerator ~/ g, denominator ~/ g, dropFrame);
  }

  /// 24000/1001 ≈ 23.976 fps, non-drop.
  static const film23976 = FrameRate._(24000, 1001, false);

  /// 24 fps film.
  static const film24 = FrameRate._(24, 1, false);

  /// 25 fps PAL.
  static const pal25 = FrameRate._(25, 1, false);

  /// 30000/1001 ≈ 29.97 fps, drop-frame.
  static const ntsc2997Drop = FrameRate._(30000, 1001, true);

  /// 30000/1001 ≈ 29.97 fps, non-drop.
  static const ntsc2997NonDrop = FrameRate._(30000, 1001, false);

  /// 30 fps.
  static const fps30 = FrameRate._(30, 1, false);

  /// 50 fps PAL.
  static const pal50 = FrameRate._(50, 1, false);

  /// 60000/1001 ≈ 59.94 fps, drop-frame.
  static const ntsc5994Drop = FrameRate._(60000, 1001, true);

  /// 60000/1001 ≈ 59.94 fps, non-drop.
  static const ntsc5994NonDrop = FrameRate._(60000, 1001, false);

  /// 60 fps.
  static const fps60 = FrameRate._(60, 1, false);

  static const List<FrameRate> known = [
    film23976,
    film24,
    pal25,
    ntsc2997Drop,
    ntsc2997NonDrop,
    fps30,
    pal50,
    ntsc5994Drop,
    ntsc5994NonDrop,
    fps60,
  ];

  final int numerator;
  final int denominator;
  final bool dropFrame;

  /// Units per second of the exact timebase (e.g. 24000 for 23.976).
  int get timebase => numerator;

  /// Tick count of one display frame (e.g. 1001 for 23.976).
  int get frameTicks => denominator;

  /// Nominal display fps used in timecode (24, 25, 30, 50, 60).
  int get displayFps {
    final rounded = (numerator + denominator ~/ 2) ~/ denominator;
    if (rounded <= 0) {
      throw StateError('invalid frame rate $numerator/$denominator');
    }
    return rounded;
  }

  double get framesPerSecond => numerator / denominator;

  bool get isNtscFamily => denominator == 1001;

  FrameRate get asDropFrame =>
      dropFrame ? this : FrameRate._(numerator, denominator, true);

  FrameRate get asNonDropFrame =>
      dropFrame ? FrameRate._(numerator, denominator, false) : this;

  /// Recognize a floating fps, mapping NTSC families back to exact rationals.
  static FrameRate fromFps(double fps, {bool dropFrame = false}) {
    if (!(fps > 0) || fps.isNaN || fps.isInfinite) {
      throw ArgumentError('fps must be a finite positive number');
    }
    for (final candidate in known) {
      if ((candidate.framesPerSecond - fps).abs() < 1e-3 &&
          candidate.dropFrame == dropFrame) {
        return candidate;
      }
    }
    for (final candidate in known) {
      if ((candidate.framesPerSecond - fps).abs() < 1e-3) {
        return FrameRate(
          numerator: candidate.numerator,
          denominator: candidate.denominator,
          dropFrame: dropFrame,
        );
      }
    }
    final scaled = (fps * 1000).round();
    return FrameRate(
      numerator: scaled,
      denominator: 1000,
      dropFrame: dropFrame,
    );
  }

  /// Map an OTIO RationalTime rate (units per second) back to a FrameRate.
  static FrameRate fromTimebase(int rate, {bool dropFrame = false}) {
    if (rate <= 0) {
      throw ArgumentError('rate must be positive');
    }
    for (final candidate in known) {
      if (candidate.numerator == rate) {
        return FrameRate(
          numerator: candidate.numerator,
          denominator: candidate.denominator,
          dropFrame: dropFrame,
        );
      }
    }
    return FrameRate(numerator: rate, denominator: 1, dropFrame: dropFrame);
  }

  /// Format a 0-based frame count as SMPTE timecode.
  String formatTimecode(int frames) {
    if (frames < 0) {
      throw ArgumentError('frames must be >= 0');
    }
    final fps = displayFps;
    final nominal = dropFrame ? _dropFrameToNominal(frames, fps) : frames;
    final ff = nominal % fps;
    var seconds = nominal ~/ fps;
    final ss = seconds % 60;
    seconds ~/= 60;
    final mm = seconds % 60;
    final hh = seconds ~/ 60;
    final sep = dropFrame ? ';' : ':';
    return '${_two(hh)}:${_two(mm)}:${_two(ss)}$sep${_two(ff)}';
  }

  /// Parse SMPTE timecode (`HH:MM:SS:FF` or `HH:MM:SS;FF`) to a frame count.
  int parseTimecode(String timecode) {
    final match = _timecodeRegExp.firstMatch(timecode.trim());
    if (match == null) {
      throw FormatException('invalid timecode: $timecode');
    }
    final hh = int.parse(match.group(1)!);
    final mm = int.parse(match.group(2)!);
    final ss = int.parse(match.group(3)!);
    final drop = match.group(4) == ';';
    final ff = int.parse(match.group(5)!);
    if (mm > 59 || ss > 59 || ff >= displayFps) {
      throw FormatException('timecode fields out of range: $timecode');
    }
    if (drop && !dropFrame) {
      throw FormatException('drop-frame timecode used with non-drop rate');
    }
    final fps = displayFps;
    if (dropFrame) {
      return _nominalToDropFrame(
        (((hh * 60) + mm) * 60 + ss) * fps + ff,
        fps,
      );
    }
    return (((hh * 60) + mm) * 60 + ss) * fps + ff;
  }

  /// Convert a drop-frame displayed (nominal) frame number to a pure count.
  static int _nominalToDropFrame(int nominal, int fps) {
    final drop = _dropCount(fps);
    final minutes = nominal ~/ (fps * 60);
    final totalDropped = drop * (minutes - minutes ~/ 10);
    return nominal - totalDropped;
  }

  /// Convert a pure frame count to the drop-frame displayed frame number.
  static int _dropFrameToNominal(int frames, int fps) {
    final drop = _dropCount(fps);
    final framesPer10Min = fps * 60 * 10 - 9 * drop;
    final framesPerMin = fps * 60 - drop;
    final tens = frames ~/ framesPer10Min;
    var remainder = frames % framesPer10Min;
    var extraMinutes = 0;
    if (remainder >= fps * 60) {
      remainder -= fps * 60;
      extraMinutes = 1 + remainder ~/ framesPerMin;
    }
    final dropped = 9 * drop * tens + drop * extraMinutes;
    return frames + dropped;
  }

  static int _dropCount(int fps) {
    if (fps == 30 || fps == 29) {
      return 2;
    }
    if (fps == 60 || fps == 59) {
      return 4;
    }
    throw ArgumentError('drop-frame is only defined for 29.97 and 59.94 fps');
  }

  static final _timecodeRegExp = RegExp(r'^(\d{2}):(\d{2}):(\d{2})([:;])(\d{2})$');

  static String _two(int n) => n.toString().padLeft(2, '0');

  FrameRate copyWith({int? numerator, int? denominator, bool? dropFrame}) {
    return FrameRate(
      numerator: numerator ?? this.numerator,
      denominator: denominator ?? this.denominator,
      dropFrame: dropFrame ?? this.dropFrame,
    );
  }

  Map<String, Object> toJson() => {
        'numerator': numerator,
        'denominator': denominator,
        'dropFrame': dropFrame,
      };

  factory FrameRate.fromJson(Map<String, Object?> json) {
    return FrameRate(
      numerator: json['numerator']! as int,
      denominator: json['denominator']! as int,
      dropFrame: json['dropFrame'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FrameRate &&
      other.numerator == numerator &&
      other.denominator == denominator &&
      other.dropFrame == dropFrame;

  @override
  int get hashCode => Object.hash(numerator, denominator, dropFrame);

  @override
  String toString() =>
      'FrameRate($numerator/$denominator${dropFrame ? ' DF' : ''})';
}

/// Exact rational time in seconds (`numerator / denominator`).
final class InterchangeTime implements Comparable<InterchangeTime> {
  const InterchangeTime._(this.numerator, this.denominator);

  factory InterchangeTime({required int numerator, required int denominator}) {
    return InterchangeTime.rational(numerator, denominator);
  }

  factory InterchangeTime.rational(int numerator, int denominator) {
    if (denominator == 0) {
      throw ArgumentError('denominator must not be 0');
    }
    var n = numerator;
    var d = denominator;
    if (d < 0) {
      n = -n;
      d = -d;
    }
    if (n == 0) {
      return zero;
    }
    final g = gcd(n.abs(), d);
    return InterchangeTime._(n ~/ g, d ~/ g);
  }

  factory InterchangeTime.fromFrames(int frames, FrameRate rate) {
    return InterchangeTime.rational(
      frames * rate.denominator,
      rate.numerator,
    );
  }

  factory InterchangeTime.seconds(int seconds) =>
      InterchangeTime.rational(seconds, 1);

  /// Parse FCPXML time (`0s`, `5s`, `1001/24000s`).
  factory InterchangeTime.parseFcpxml(String text) {
    final raw = text.trim();
    if (!raw.endsWith('s')) {
      throw FormatException('invalid FCPXML time: $text');
    }
    final body = raw.substring(0, raw.length - 1);
    if (body.contains('/')) {
      final parts = body.split('/');
      if (parts.length != 2) {
        throw FormatException('invalid FCPXML time: $text');
      }
      return InterchangeTime.rational(
        _parseInt(parts[0], text),
        _parseInt(parts[1], text),
      );
    }
    if (body.contains('.')) {
      // Rare decimal seconds: keep exact milliseconds when possible.
      final value = double.parse(body);
      final millis = (value * 1000).round();
      return InterchangeTime.rational(millis, 1000);
    }
    return InterchangeTime.rational(_parseInt(body, text), 1);
  }

  static const zero = InterchangeTime._(0, 1);

  final int numerator;
  final int denominator;

  double get seconds => numerator / denominator;

  bool get isZero => numerator == 0;

  bool get isNegative => numerator < 0;

  InterchangeTime operator +(InterchangeTime other) => InterchangeTime.rational(
        numerator * other.denominator + other.numerator * denominator,
        denominator * other.denominator,
      );

  InterchangeTime operator -(InterchangeTime other) => InterchangeTime.rational(
        numerator * other.denominator - other.numerator * denominator,
        denominator * other.denominator,
      );

  InterchangeTime operator -() => InterchangeTime._(-numerator, denominator);

  bool operator <(InterchangeTime other) => compareTo(other) < 0;

  bool operator <=(InterchangeTime other) => compareTo(other) <= 0;

  bool operator >(InterchangeTime other) => compareTo(other) > 0;

  bool operator >=(InterchangeTime other) => compareTo(other) >= 0;

  @override
  int compareTo(InterchangeTime other) {
    final left = numerator * other.denominator;
    final right = other.numerator * denominator;
    return left.compareTo(right);
  }

  int toFrames(FrameRate rate, {bool round = true}) {
    final num = numerator * rate.numerator;
    final den = denominator * rate.denominator;
    if (num % den == 0) {
      return num ~/ den;
    }
    if (!round) {
      throw StateError(
        'time $this is not frame-aligned to $rate',
      );
    }
    return _divRound(num, den);
  }

  bool isFrameAligned(FrameRate rate) {
    final num = numerator * rate.numerator;
    final den = denominator * rate.denominator;
    return num % den == 0;
  }

  /// Canonical FCPXML time: `0s`, `5s`, or reduced `n/ds`.
  String toFcpxml() {
    if (numerator == 0) {
      return '0s';
    }
    if (denominator == 1) {
      return '${numerator}s';
    }
    return '$numerator/${denominator}s';
  }

  /// OTIO RationalTime fields using [rate]'s exact timebase.
  ({int value, int rate}) toRationalTime(FrameRate rate) {
    final value = numerator * rate.numerator;
    final den = denominator;
    if (value % den != 0) {
      // Keep exactness with a scaled timebase when needed.
      return (value: numerator, rate: denominator);
    }
    return (value: value ~/ den, rate: rate.numerator);
  }

  static InterchangeTime fromRationalTime({
    required int value,
    required int rate,
  }) {
    if (rate == 0) {
      throw ArgumentError('RationalTime rate must not be 0');
    }
    return InterchangeTime.rational(value, rate);
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeTime &&
      other.numerator == numerator &&
      other.denominator == denominator;

  @override
  int get hashCode => Object.hash(numerator, denominator);

  @override
  String toString() => 'InterchangeTime($numerator/$denominator)';
}

/// Half-open timeline interval `[start, end)`.
final class InterchangeRange {
  factory InterchangeRange({
    required InterchangeTime start,
    required InterchangeTime end,
  }) {
    if (end < start) {
      throw ArgumentError('range end must be >= start');
    }
    return InterchangeRange._(start, end);
  }

  factory InterchangeRange.fromStartDuration({
    required InterchangeTime start,
    required InterchangeTime duration,
  }) {
    if (duration.isNegative) {
      throw ArgumentError('duration must be >= 0');
    }
    return InterchangeRange._(start, start + duration);
  }

  const InterchangeRange._(this.start, this.end);

  final InterchangeTime start;
  final InterchangeTime end;

  InterchangeTime get duration => end - start;

  bool get isEmpty => end == start;

  bool containsTime(InterchangeTime time) => time >= start && time < end;

  bool overlaps(InterchangeRange other) => start < other.end && other.start < end;

  InterchangeRange? intersection(InterchangeRange other) {
    final s = start > other.start ? start : other.start;
    final e = end < other.end ? end : other.end;
    if (e <= s) {
      return null;
    }
    return InterchangeRange._(s, e);
  }

  /// This range with [other] removed; 0, 1, or 2 remaining spans.
  List<InterchangeRange> subtract(InterchangeRange other) {
    final cut = intersection(other);
    if (cut == null) {
      return [this];
    }
    final parts = <InterchangeRange>[];
    if (start < cut.start) {
      parts.add(InterchangeRange._(start, cut.start));
    }
    if (cut.end < end) {
      parts.add(InterchangeRange._(cut.end, end));
    }
    return parts;
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'InterchangeRange(${start.toFcpxml()}..${end.toFcpxml()})';
}

int gcd(int a, int b) {
  var x = a.abs();
  var y = b.abs();
  while (y != 0) {
    final t = x % y;
    x = y;
    y = t;
  }
  return x == 0 ? 1 : x;
}

int _divRound(int numerator, int denominator) {
  if (denominator <= 0) {
    throw ArgumentError('denominator must be positive');
  }
  if (numerator >= 0) {
    return (numerator + denominator ~/ 2) ~/ denominator;
  }
  return -((-numerator + denominator ~/ 2) ~/ denominator);
}

int _parseInt(String raw, String original) {
  final value = int.tryParse(raw.trim());
  if (value == null) {
    throw FormatException('invalid FCPXML time: $original');
  }
  return value;
}
