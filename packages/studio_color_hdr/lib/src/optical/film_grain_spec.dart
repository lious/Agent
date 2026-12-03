import '../matrix.dart';
import 'optical_codes.dart';
import 'optical_json.dart';
import 'optical_validate.dart';

/// Physical film-gauge scale used to derive relative grain size.
///
/// Smaller gauges produce coarser grain (larger [FilmGrainSpec.grainScale]);
/// larger gauges produce finer grain. Values are original relative
/// scales, not a claim about a particular camera negative.
enum FilmGauge {
  /// Super-8 / Regular-8 class. Coarsest built-in grain.
  mm8,

  /// 16 mm class.
  mm16,

  /// 35 mm class. The reference scale (`grainScale == 1/80` of frame).
  mm35,

  /// 65 mm class. Finest built-in grain.
  mm65,
}

/// Deterministic film-grain specification.
///
/// The sampler is a 32-bit-safe value-noise field (web-safe integer
/// arithmetic only). It does not claim a measured stock grain scan,
/// a vendor plug-in, or a physically developed negative. Web-safe:
/// no `dart:io`.
final class FilmGrainSpec {
  /// Creates a validated grain spec. [seed] must be a non-negative
  /// 31-bit integer in `0 ..= 0x7FFFFFFF`.
  factory FilmGrainSpec({
    double intensity = 0,
    FilmGauge gauge = FilmGauge.mm35,
    double shadowResponse = 1,
    double midtoneResponse = 1,
    double highlightResponse = 1,
    double chromaRatio = 0,
    int seed = 0,
    bool enabled = true,
  }) {
    requireUnitRange(intensity, 'intensity', code: filmGrainSpecInvalid);
    requireRange(
      shadowResponse,
      'shadowResponse',
      code: filmGrainSpecInvalid,
      min: 0,
      max: 2,
    );
    requireRange(
      midtoneResponse,
      'midtoneResponse',
      code: filmGrainSpecInvalid,
      min: 0,
      max: 2,
    );
    requireRange(
      highlightResponse,
      'highlightResponse',
      code: filmGrainSpecInvalid,
      min: 0,
      max: 2,
    );
    requireUnitRange(chromaRatio, 'chromaRatio', code: filmGrainSpecInvalid);
    requireSeedValue(seed, 'seed', code: filmGrainSpecInvalid);
    return FilmGrainSpec._(
      intensity: intensity,
      gauge: gauge,
      shadowResponse: shadowResponse,
      midtoneResponse: midtoneResponse,
      highlightResponse: highlightResponse,
      chromaRatio: chromaRatio,
      seed: seed,
      enabled: enabled,
    );
  }

  const FilmGrainSpec._({
    required this.intensity,
    required this.gauge,
    required this.shadowResponse,
    required this.midtoneResponse,
    required this.highlightResponse,
    required this.chromaRatio,
    required this.seed,
    required this.enabled,
  });

  /// Neutral grain: zero intensity, 35 mm scale, unity envelope.
  static final identity = FilmGrainSpec();

  /// Grain intensity in `[0, 1]`. `0` yields a zero perturbation.
  final double intensity;

  /// Physical gauge that drives [grainScale] / [grainSizePx].
  final FilmGauge gauge;

  /// Envelope weight at luma `0`, in `[0, 2]`.
  final double shadowResponse;

  /// Envelope weight at luma `0.5`, in `[0, 2]`.
  final double midtoneResponse;

  /// Envelope weight at luma `1`, in `[0, 2]`.
  final double highlightResponse;

  /// Chroma grain mix in `[0, 1]`. `0` is pure luma (identical RGB
  /// deltas); `1` is independent RGB chroma grain.
  final double chromaRatio;

  /// Deterministic 31-bit seed in `0 ..= 0x7FFFFFFF`.
  final int seed;

  /// When false the sampler returns a zero delta.
  final bool enabled;

  /// Normalized cell size as a fraction of frame width.
  ///
  /// 8 mm is coarsest (largest cells) and 65 mm is finest. The 35 mm
  /// reference cell is `1/80` of the frame.
  double get grainScale => cellSizeFor(gauge);

  /// Alias of [grainScale] in normalized frame units. Multiply by the
  /// render width in pixels to obtain a pixel size.
  double get grainSizePx => grainScale;

  /// Relative cell size for [gauge]. Monotone: 8 mm > 16 mm > 35 mm >
  /// 65 mm.
  static double cellSizeFor(FilmGauge gauge) {
    switch (gauge) {
      case FilmGauge.mm8:
        return 0.05;
      case FilmGauge.mm16:
        return 0.025;
      case FilmGauge.mm35:
        return 0.0125;
      case FilmGauge.mm65:
        return 0.00625;
    }
  }

  /// Shadow / midtone / highlight envelope at [luma].
  ///
  /// Piecewise-linear: `0 → shadow`, `0.5 → midtone`, `1 → highlight`.
  /// [luma] is clamped into `[0, 1]` after a finite check.
  double envelope(double luma) {
    requireFiniteNumber(luma, 'luma', code: filmGrainSpecInvalid);
    final y = clampUnit(luma);
    if (y <= 0.5) {
      return lerpDouble(shadowResponse, midtoneResponse, y * 2.0);
    }
    return lerpDouble(midtoneResponse, highlightResponse, (y - 0.5) * 2.0);
  }

  /// Deterministic RGB grain perturbation at normalized coordinates
  /// `[x, y]`, animation [frameIndex] and scene [luma].
  ///
  /// The same seed and coordinates always reproduce the same delta.
  /// `intensity == 0` or `enabled == false` yields `(0, 0, 0)`.
  /// `chromaRatio == 0` yields identical channel deltas.
  Rgb sample(double x, double y, int frameIndex, double luma) {
    requireFiniteNumber(x, 'x', code: filmGrainSpecInvalid);
    requireFiniteNumber(y, 'y', code: filmGrainSpecInvalid);
    requireFiniteNumber(luma, 'luma', code: filmGrainSpecInvalid);
    if (!enabled || intensity == 0.0) {
      return const Rgb(0, 0, 0);
    }
    final amplitude = intensity * envelope(luma);
    if (amplitude == 0.0) {
      return const Rgb(0, 0, 0);
    }
    final lumaNoise = _valueNoise(x, y, frameIndex, 0);
    if (chromaRatio == 0.0) {
      final delta = lumaNoise * amplitude;
      return Rgb(delta, delta, delta);
    }
    final nR = _valueNoise(x, y, frameIndex, 1);
    final nG = _valueNoise(x, y, frameIndex, 2);
    final nB = _valueNoise(x, y, frameIndex, 3);
    final inv = 1.0 - chromaRatio;
    return Rgb(
      (lumaNoise * inv + nR * chromaRatio) * amplitude,
      (lumaNoise * inv + nG * chromaRatio) * amplitude,
      (lumaNoise * inv + nB * chromaRatio) * amplitude,
    );
  }

  Map<String, dynamic> toJson() => {
    'chromaRatio': chromaRatio,
    'enabled': enabled,
    'gauge': gauge.name,
    'highlightResponse': highlightResponse,
    'intensity': intensity,
    'midtoneResponse': midtoneResponse,
    'seed': seed,
    'shadowResponse': shadowResponse,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  factory FilmGrainSpec.fromJson(Map<String, dynamic> json) {
    return FilmGrainSpec(
      intensity: requireFinite(
        json['intensity'],
        'intensity',
        code: filmGrainSpecInvalid,
      ),
      gauge: requireEnum(
        json['gauge'],
        'gauge',
        FilmGauge.values,
        code: filmGrainSpecInvalid,
      ),
      shadowResponse: requireFinite(
        json['shadowResponse'],
        'shadowResponse',
        code: filmGrainSpecInvalid,
      ),
      midtoneResponse: json.containsKey('midtoneResponse')
          ? requireFinite(
              json['midtoneResponse'],
              'midtoneResponse',
              code: filmGrainSpecInvalid,
            )
          : 1,
      highlightResponse: requireFinite(
        json['highlightResponse'],
        'highlightResponse',
        code: filmGrainSpecInvalid,
      ),
      chromaRatio: requireFinite(
        json['chromaRatio'],
        'chromaRatio',
        code: filmGrainSpecInvalid,
      ),
      seed: requireSeed(json['seed'], 'seed', code: filmGrainSpecInvalid),
      enabled: json.containsKey('enabled')
          ? requireBool(json['enabled'], 'enabled', code: filmGrainSpecInvalid)
          : true,
    );
  }

  /// Bilinear value noise in `[-1, 1]` with cell size [grainScale].
  double _valueNoise(double x, double y, int frameIndex, int channel) {
    final scale = grainScale;
    final gx = x / scale;
    final gy = y / scale;
    final x0 = gx.floor();
    final y0 = gy.floor();
    final tx = gx - x0;
    final ty = gy - y0;
    final sx = smoothstepUnit(tx);
    final sy = smoothstepUnit(ty);
    final n00 = _signedHash(x0, y0, frameIndex, channel);
    final n10 = _signedHash(x0 + 1, y0, frameIndex, channel);
    final n01 = _signedHash(x0, y0 + 1, frameIndex, channel);
    final n11 = _signedHash(x0 + 1, y0 + 1, frameIndex, channel);
    final xLow = lerpDouble(n00, n10, sx);
    final xHigh = lerpDouble(n01, n11, sx);
    return lerpDouble(xLow, xHigh, sy);
  }

  double _signedHash(int cellX, int cellY, int frameIndex, int channel) {
    final h = _hash32(cellX, cellY, frameIndex, channel);
    // Map the 32-bit word onto `[-1, 1]` via a 2^32 double divisor
    // (a floating literal, not a 64-bit integer literal).
    return (h / 4294967296.0) * 2.0 - 1.0;
  }

  int _hash32(int cellX, int cellY, int frameIndex, int channel) {
    var h = u32(seed ^ 0xA511E9B3);
    h = _xorshift32(mul32(h ^ u32(cellX), 0x9E3779B9));
    h = _xorshift32(mul32(h ^ u32(cellY), 0x85EBCA6B));
    h = _xorshift32(mul32(h ^ u32(frameIndex), 0xC2B2AE35));
    h = _xorshift32(mul32(h ^ u32(channel), 0x27D4EB2D));
    return u32(h);
  }

  static int _xorshift32(int state) {
    var x = u32(state);
    x ^= u32(x << 13);
    x ^= x >> 17;
    x ^= u32(x << 5);
    return u32(x);
  }

  @override
  bool operator ==(Object other) =>
      other is FilmGrainSpec &&
      other.intensity == intensity &&
      other.gauge == gauge &&
      other.shadowResponse == shadowResponse &&
      other.midtoneResponse == midtoneResponse &&
      other.highlightResponse == highlightResponse &&
      other.chromaRatio == chromaRatio &&
      other.seed == seed &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(
    intensity,
    gauge,
    shadowResponse,
    midtoneResponse,
    highlightResponse,
    chromaRatio,
    seed,
    enabled,
  );
}
