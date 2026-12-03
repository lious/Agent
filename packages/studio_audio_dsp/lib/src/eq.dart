/// Three-band parametric EQ (low shelf, mid peaking, high shelf)
/// using RBJ Audio EQ Cookbook biquads. Web-safe: no dart:io.
library;

import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import 'biquad.dart';
import 'buffer.dart';
import 'codes.dart';
import 'dsp_math.dart';

enum EqBandType { lowShelf, midPeak, highShelf }

/// Settings for one of the three EQ bands.
///
/// [q] is the RBJ Q. For shelves, [slope] (S in the Cookbook) may be
/// supplied instead; when both are set, [slope] wins for shelf bands
/// and is ignored for the mid peak.
final class EqBandSettings {
  const EqBandSettings({
    required this.type,
    required this.frequencyHz,
    this.gainDb = 0,
    this.q = 0.7071067811865476,
    this.slope,
    this.bypassed = false,
  });

  final EqBandType type;
  final double frequencyHz;
  final double gainDb;
  final double q;
  final double? slope;
  final bool bypassed;

  EqBandSettings copyWith({
    EqBandType? type,
    double? frequencyHz,
    double? gainDb,
    double? q,
    double? slope,
    bool? bypassed,
    bool clearSlope = false,
  }) {
    return EqBandSettings(
      type: type ?? this.type,
      frequencyHz: frequencyHz ?? this.frequencyHz,
      gainDb: gainDb ?? this.gainDb,
      q: q ?? this.q,
      slope: clearSlope ? null : (slope ?? this.slope),
      bypassed: bypassed ?? this.bypassed,
    );
  }
}

/// RBJ cookbook coefficients normalized for [Biquad].
final class RbjBiquad {
  static Biquad design({
    required EqBandType type,
    required int sampleRate,
    required double frequencyHz,
    required double gainDb,
    double q = 0.7071067811865476,
    double? slope,
  }) {
    if (sampleRate <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'eq.sampleRate');
    }
    if (!frequencyHz.isFinite || frequencyHz <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'eq.frequencyHz');
    }
    if (!gainDb.isFinite) {
      throw const StudioException(dspNonFiniteInput, 'eq.gainDb');
    }
    if (!q.isFinite || q <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'eq.q');
    }
    if (slope != null && (!slope.isFinite || slope <= 0)) {
      throw const StudioException(dspUnsupportedLayout, 'eq.slope');
    }
    final nyquist = sampleRate / 2.0;
    final f0 = math.min(frequencyHz, nyquist * 0.99);
    final w0 = 2 * math.pi * f0 / sampleRate;
    final cosw0 = math.cos(w0);
    final sinw0 = math.sin(w0);
    final a = math.pow(10, gainDb / 40).toDouble();
    final double alpha;
    if (slope != null && type != EqBandType.midPeak) {
      alpha = sinw0 / 2 * math.sqrt((a + 1 / a) * (1 / slope - 1) + 2);
    } else {
      alpha = sinw0 / (2 * q);
    }
    late final double b0, b1, b2, a0, a1, a2;
    switch (type) {
      case EqBandType.midPeak:
        b0 = 1 + alpha * a;
        b1 = -2 * cosw0;
        b2 = 1 - alpha * a;
        a0 = 1 + alpha / a;
        a1 = -2 * cosw0;
        a2 = 1 - alpha / a;
      case EqBandType.lowShelf:
        final twoSqrtAAlpha = 2 * math.sqrt(a) * alpha;
        b0 = a * ((a + 1) - (a - 1) * cosw0 + twoSqrtAAlpha);
        b1 = 2 * a * ((a - 1) - (a + 1) * cosw0);
        b2 = a * ((a + 1) - (a - 1) * cosw0 - twoSqrtAAlpha);
        a0 = (a + 1) + (a - 1) * cosw0 + twoSqrtAAlpha;
        a1 = -2 * ((a - 1) + (a + 1) * cosw0);
        a2 = (a + 1) + (a - 1) * cosw0 - twoSqrtAAlpha;
      case EqBandType.highShelf:
        final twoSqrtAAlpha = 2 * math.sqrt(a) * alpha;
        b0 = a * ((a + 1) + (a - 1) * cosw0 + twoSqrtAAlpha);
        b1 = -2 * a * ((a - 1) + (a + 1) * cosw0);
        b2 = a * ((a + 1) + (a - 1) * cosw0 - twoSqrtAAlpha);
        a0 = (a + 1) - (a - 1) * cosw0 + twoSqrtAAlpha;
        a1 = 2 * ((a - 1) - (a + 1) * cosw0);
        a2 = (a + 1) - (a - 1) * cosw0 - twoSqrtAAlpha;
    }
    return Biquad(b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0);
  }

  /// Linear magnitude of a cookbook biquad at [frequencyHz].
  static double magnitudeLinear(
    Biquad biquad,
    double frequencyHz,
    int sampleRate,
  ) {
    final w = 2 * math.pi * frequencyHz / sampleRate;
    final cw = math.cos(w);
    final sw = math.sin(w);
    final z1r = cw;
    final z1i = -sw;
    final z2r = cw * cw - sw * sw;
    final z2i = -2 * cw * sw;
    final nr = biquad.b0 + biquad.b1 * z1r + biquad.b2 * z2r;
    final ni = biquad.b1 * z1i + biquad.b2 * z2i;
    final dr = 1 + biquad.a1 * z1r + biquad.a2 * z2r;
    final di = biquad.a1 * z1i + biquad.a2 * z2i;
    final den = dr * dr + di * di;
    if (den == 0) return 0;
    final hr = (nr * dr + ni * di) / den;
    final hi = (ni * dr - nr * di) / den;
    return math.sqrt(hr * hr + hi * hi);
  }

  static double magnitudeDb(Biquad biquad, double frequencyHz, int sampleRate) {
    return linearToDb(magnitudeLinear(biquad, frequencyHz, sampleRate));
  }
}

/// Mono three-band EQ. Use [fresh] or [processBuffer] for extra channels.
final class ThreeBandParametricEq {
  ThreeBandParametricEq({
    required this.sampleRate,
    EqBandSettings? low,
    EqBandSettings? mid,
    EqBandSettings? high,
    this.bypassed = false,
  }) : low =
           low ??
           const EqBandSettings(type: EqBandType.lowShelf, frequencyHz: 100),
       mid =
           mid ??
           const EqBandSettings(
             type: EqBandType.midPeak,
             frequencyHz: 1000,
             q: 1,
           ),
       high =
           high ??
           const EqBandSettings(type: EqBandType.highShelf, frequencyHz: 8000) {
    _rebuild();
  }

  final int sampleRate;
  EqBandSettings low;
  EqBandSettings mid;
  EqBandSettings high;
  bool bypassed;

  late Biquad _low;
  late Biquad _mid;
  late Biquad _high;
  final List<ThreeBandParametricEq> _channelBank = [];

  void _rebuild() {
    _low = RbjBiquad.design(
      type: EqBandType.lowShelf,
      sampleRate: sampleRate,
      frequencyHz: low.frequencyHz,
      gainDb: low.gainDb,
      q: low.q,
      slope: low.slope,
    );
    _mid = RbjBiquad.design(
      type: EqBandType.midPeak,
      sampleRate: sampleRate,
      frequencyHz: mid.frequencyHz,
      gainDb: mid.gainDb,
      q: mid.q,
    );
    _high = RbjBiquad.design(
      type: EqBandType.highShelf,
      sampleRate: sampleRate,
      frequencyHz: high.frequencyHz,
      gainDb: high.gainDb,
      q: high.q,
      slope: high.slope,
    );
    for (var i = 1; i < _channelBank.length; i++) {
      _channelBank[i].low = low;
      _channelBank[i].mid = mid;
      _channelBank[i].high = high;
      _channelBank[i].bypassed = bypassed;
      _channelBank[i]._rebuildBare();
    }
  }

  void _rebuildBare() {
    _low = RbjBiquad.design(
      type: EqBandType.lowShelf,
      sampleRate: sampleRate,
      frequencyHz: low.frequencyHz,
      gainDb: low.gainDb,
      q: low.q,
      slope: low.slope,
    );
    _mid = RbjBiquad.design(
      type: EqBandType.midPeak,
      sampleRate: sampleRate,
      frequencyHz: mid.frequencyHz,
      gainDb: mid.gainDb,
      q: mid.q,
    );
    _high = RbjBiquad.design(
      type: EqBandType.highShelf,
      sampleRate: sampleRate,
      frequencyHz: high.frequencyHz,
      gainDb: high.gainDb,
      q: high.q,
      slope: high.slope,
    );
  }

  EqBandSettings settingsFor(EqBandType type) {
    switch (type) {
      case EqBandType.lowShelf:
        return low;
      case EqBandType.midPeak:
        return mid;
      case EqBandType.highShelf:
        return high;
    }
  }

  void setBand(EqBandSettings settings) {
    switch (settings.type) {
      case EqBandType.lowShelf:
        low = settings;
      case EqBandType.midPeak:
        mid = settings;
      case EqBandType.highShelf:
        high = settings;
    }
    _rebuild();
  }

  void reset() {
    _low.reset();
    _mid.reset();
    _high.reset();
    for (var i = 1; i < _channelBank.length; i++) {
      _channelBank[i].reset();
    }
  }

  void _ensureChannels(int channels) {
    if (_channelBank.isEmpty) _channelBank.add(this);
    while (_channelBank.length < channels) {
      _channelBank.add(fresh());
    }
  }

  /// New instance with the same settings and zeroed filter state.
  ThreeBandParametricEq fresh() {
    return ThreeBandParametricEq(
      sampleRate: sampleRate,
      low: low,
      mid: mid,
      high: high,
      bypassed: bypassed,
    );
  }

  double process(double x) {
    if (bypassed) return finiteOrZero(x);
    var y = finiteOrZero(x);
    if (!low.bypassed) y = _low.process(y);
    if (!mid.bypassed) y = _mid.process(y);
    if (!high.bypassed) y = _high.process(y);
    return finiteOrZero(y);
  }

  /// Independent per-channel copies; does not mutate [input].
  AudioBuffer processBuffer(AudioBuffer input) {
    if (input.sampleRate != sampleRate) {
      throw const StudioException(dspUnsupportedLayout, 'eq.sampleRate');
    }
    if (bypassed) return input.copy();
    _ensureChannels(input.channels);
    return AudioBuffer(
      sampleRate: sampleRate,
      planes: [
        for (var c = 0; c < input.channels; c++)
          [
            for (final sample in input.planes[c])
              _channelBank[c].process(sample),
          ],
      ],
    );
  }

  /// Cascaded analytic magnitude (linear) at [frequencyHz].
  double magnitudeLinearAt(double frequencyHz) {
    var mag = 1.0;
    if (!bypassed && !low.bypassed) {
      mag *= RbjBiquad.magnitudeLinear(_low, frequencyHz, sampleRate);
    }
    if (!bypassed && !mid.bypassed) {
      mag *= RbjBiquad.magnitudeLinear(_mid, frequencyHz, sampleRate);
    }
    if (!bypassed && !high.bypassed) {
      mag *= RbjBiquad.magnitudeLinear(_high, frequencyHz, sampleRate);
    }
    return mag;
  }

  double magnitudeDbAt(double frequencyHz) =>
      linearToDb(magnitudeLinearAt(frequencyHz));
}
