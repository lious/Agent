import 'dart:math' as math;
import 'dart:typed_data';

int _roundTiesToEven(double x) {
  final f = x.floor();
  final diff = x - f;
  if (diff < 0.5) return f;
  if (diff > 0.5) return f + 1;
  return f.isEven ? f : f + 1;
}

/// Deterministic pure-Dart WSOLA time-scale modification for interleaved stereo
/// PCM (`source.length == srcFrames * 2`), preserving pitch while scaling
/// duration to `destFrames` stereo frames at `sampleRate`.
///
/// Web-safe: zero `dart:io`, zero randomness, zero isolate/thread dependence.
///
/// Parameters:
/// - Window length `N = (sampleRate * 0.020).round()` (rounded up to even if
///   odd; at 48 kHz `N = 960`).
/// - Synthesis hop `Hs = N ~/ 2` (at 48 kHz `Hs = 480`).
/// - Stretch factor `alpha = destFrames / srcFrames`, analysis hop
///   `Ha = Hs / alpha`.
/// - Search radius `Delta = (sampleRate * 0.010).round()` (at 48 kHz `480`).
/// - Window: half-sample shifted periodic Hann
///   `w[n] = 0.5 - 0.5 * cos(2 * pi * (n + 0.5) / N)`, strictly positive for all
///   `n in [0, N)` and satisfying exact 50% COLA `w[n] + w[n + N/2] == 1.0`.
///
/// Short-clip boundary: if `srcFrames < N` or `destFrames < N`, falls back to
/// deterministic linear-interpolation resampling (pitch preservation is not
/// guaranteed below 20 ms).
Float32List wsolaTimeScaleStereoPcm({
  required Float32List source,
  required int destFrames,
  required int sampleRate,
}) {
  if (destFrames <= 0) return Float32List(0);
  final srcFrames = source.length ~/ 2;
  if (srcFrames <= 0) return Float32List(destFrames * 2);

  // Sanitize non-finite input samples to 0.0 and build mono similarity signal.
  final cleanL = Float64List(srcFrames);
  final cleanR = Float64List(srcFrames);
  final mono = Float64List(srcFrames);
  for (var i = 0; i < srcFrames; i++) {
    final rawL = source[i * 2];
    final rawR = source[i * 2 + 1];
    final l = rawL.isFinite ? rawL : 0.0;
    final r = rawR.isFinite ? rawR : 0.0;
    cleanL[i] = l;
    cleanR[i] = r;
    mono[i] = 0.5 * (l + r);
  }

  var n = (sampleRate * 0.020).round();
  if (n < 2) n = 2;
  if (n.isOdd) n += 1;
  final hs = n ~/ 2;

  // Short-clip fallback: linear interpolation resampling (same index for L/R).
  if (srcFrames < n || destFrames < n) {
    final out = Float32List(destFrames * 2);
    for (var i = 0; i < destFrames; i++) {
      final pos = i * srcFrames / destFrames;
      var idx0 = pos.floor();
      if (idx0 < 0) {
        idx0 = 0;
      } else if (idx0 >= srcFrames) {
        idx0 = srcFrames - 1;
      }
      final idx1 = idx0 + 1 < srcFrames ? idx0 + 1 : srcFrames - 1;
      final frac = pos - idx0;
      final inv = 1.0 - frac;
      out[i * 2] = cleanL[idx0] * inv + cleanL[idx1] * frac;
      out[i * 2 + 1] = cleanR[idx0] * inv + cleanR[idx1] * frac;
    }
    return out;
  }

  final alpha = destFrames / srcFrames;
  final ha = hs / alpha;
  final delta = (sampleRate * 0.010).round();

  // Half-sample shifted periodic Hann window: w[i] > 0 and exact 50% COLA.
  final win = Float64List(n);
  final twoPiOverN = 2.0 * math.pi / n;
  for (var i = 0; i < n; i++) {
    win[i] = 0.5 - 0.5 * math.cos(twoPiOverN * (i + 0.5));
  }

  final outL = Float64List(destFrames);
  final outR = Float64List(destFrames);
  final weightSum = Float64List(destFrames);

  var prevTau = 0;
  for (var k = 0; k * hs < destFrames; k++) {
    final pk = _roundTiesToEven(k * ha);
    int tau;
    if (k == 0) {
      tau = 0;
    } else {
      final natStart = prevTau + hs;
      // Reference energy over [natStart, natStart + hs), out-of-bounds = 0.0.
      final refStartJ = natStart < 0 ? -natStart : 0;
      final refEndJ = math.min(hs, srcFrames - natStart);
      var refEnergy = 0.0;
      for (var j = refStartJ; j < refEndJ; j++) {
        final v = mono[natStart + j];
        refEnergy += v * v;
      }

      var bestScore = double.negativeInfinity;
      var bestD = 0;
      for (var d = -delta; d <= delta; d++) {
        final c = pk + d;
        final candStartJ = c < 0 ? -c : 0;
        final candEndJ = math.min(hs, srcFrames - c);
        var candEnergy = 0.0;
        for (var j = candStartJ; j < candEndJ; j++) {
          final v = mono[c + j];
          candEnergy += v * v;
        }
        final dotStartJ = math.max(refStartJ, candStartJ);
        final dotEndJ = math.min(refEndJ, candEndJ);
        var dot = 0.0;
        for (var j = dotStartJ; j < dotEndJ; j++) {
          dot += mono[natStart + j] * mono[c + j];
        }
        final score = dot / (math.sqrt(refEnergy * candEnergy) + 1e-12);
        if (score > bestScore ||
            (score == bestScore &&
                (d.abs() < bestD.abs() ||
                    (d.abs() == bestD.abs() && d < bestD)))) {
          bestScore = score;
          bestD = d;
        }
      }
      tau = pk + bestD;
    }
    prevTau = tau;

    final outStart = k * hs;
    final limit = math.min(n, destFrames - outStart);
    for (var j = 0; j < limit; j++) {
      final wj = win[j];
      final srcIdx = tau + j;
      if (srcIdx >= 0 && srcIdx < srcFrames) {
        outL[outStart + j] += cleanL[srcIdx] * wj;
        outR[outStart + j] += cleanR[srcIdx] * wj;
      }
      weightSum[outStart + j] += wj;
    }
  }

  final out = Float32List(destFrames * 2);
  for (var i = 0; i < destFrames; i++) {
    final ws = weightSum[i];
    if (ws < 1e-9) {
      out[i * 2] = 0.0;
      out[i * 2 + 1] = 0.0;
    } else {
      out[i * 2] = outL[i] / ws;
      out[i * 2 + 1] = outR[i] / ws;
    }
  }
  return out;
}

/// One contiguous stereo-frame segment of a piecewise-linear timeMap for
/// [wsolaTimeScalePiecewiseStereoPcm].
final class WsolaPiecewiseSegment {
  const WsolaPiecewiseSegment({
    required this.srcStartFrame,
    required this.srcEndFrame,
    required this.destStartFrame,
    required this.destEndFrame,
  });

  final int srcStartFrame;
  final int srcEndFrame;
  final int destStartFrame;
  final int destEndFrame;
}

/// Deterministic pure-Dart piecewise WSOLA time-scale modification for
/// interleaved stereo PCM (`source.length == srcFrames * 2`), scaling each
/// locally constant-rate segment with [wsolaTimeScaleStereoPcm] (or exact 1x
/// passthrough) and joining segment boundaries with a symmetric complementary
/// raised-cosine crossfade (`w_out + w_in == 1.0`).
///
/// Web-safe: zero `dart:io`, zero randomness.
Float32List wsolaTimeScalePiecewiseStereoPcm({
  required Float32List source,
  required int destFrames,
  required int sampleRate,
  required List<WsolaPiecewiseSegment> segments,
  int? crossfadeFrames,
}) {
  if (destFrames <= 0) return Float32List(0);
  final srcFrames = source.length ~/ 2;
  if (source.length < 2 || segments.isEmpty) {
    return Float32List(destFrames * 2);
  }

  // Validate bounds and contiguous coverage of [0, destFrames).
  if (segments.first.destStartFrame != 0 ||
      segments.last.destEndFrame != destFrames) {
    throw ArgumentError(
      'segments must contiguously cover [0, $destFrames): '
      'got [${segments.first.destStartFrame}, ${segments.last.destEndFrame})',
    );
  }
  for (var i = 0; i < segments.length; i++) {
    final s = segments[i];
    if (s.srcStartFrame < 0 ||
        s.srcStartFrame > s.srcEndFrame ||
        s.srcEndFrame > srcFrames) {
      throw ArgumentError(
        'segment $i source range [${s.srcStartFrame}, ${s.srcEndFrame}) '
        'out of bounds [0, $srcFrames]',
      );
    }
    if (s.destStartFrame < 0 ||
        s.destStartFrame > s.destEndFrame ||
        s.destEndFrame > destFrames) {
      throw ArgumentError(
        'segment $i dest range [${s.destStartFrame}, ${s.destEndFrame}) '
        'out of bounds [0, $destFrames]',
      );
    }
    if (i > 0 && segments[i - 1].destEndFrame != s.destStartFrame) {
      throw ArgumentError(
        'segments must be contiguous: segment ${i - 1} ends at '
        '${segments[i - 1].destEndFrame} != segment $i start ${s.destStartFrame}',
      );
    }
  }

  final active = <WsolaPiecewiseSegment>[
    for (final s in segments)
      if (s.destEndFrame > s.destStartFrame) s,
  ];
  if (active.isEmpty) {
    return Float32List(destFrames * 2);
  }

  // Sanitize entire source buffer once to prevent NaN/Infinity propagation.
  final clean = Float32List(srcFrames * 2);
  for (var i = 0; i < clean.length; i++) {
    final v = source[i];
    clean[i] = v.isFinite ? v : 0.0;
  }

  // Single active segment degeneration: strictly slice [srcStartFrame, srcEndFrame).
  if (active.length == 1) {
    final seg = active.single;
    final segSrcLen = seg.srcEndFrame - seg.srcStartFrame;
    if (segSrcLen == 0) {
      return Float32List(destFrames * 2);
    }
    final sub = Float32List.sublistView(
      clean,
      seg.srcStartFrame * 2,
      seg.srcEndFrame * 2,
    );
    if (segSrcLen == destFrames) {
      return Float32List.fromList(sub);
    }
    return wsolaTimeScaleStereoPcm(
      source: sub,
      destFrames: destFrames,
      sampleRate: sampleRate,
    );
  }

  final kCount = active.length;
  final fadeTotal =
      (crossfadeFrames ?? (sampleRate * 0.005).round()).clamp(0, destFrames);
  final hNom = fadeTotal ~/ 2;

  // Symmetric half-width H[b] at each internal boundary b between active[b] and active[b+1].
  final halfWidths = List<int>.filled(kCount - 1, 0);
  for (var b = 0; b < kCount - 1; b++) {
    final left = active[b];
    final right = active[b + 1];
    final lLeft = left.destEndFrame - left.destStartFrame;
    final lRight = right.destEndFrame - right.destStartFrame;
    final hDest = math.min(hNom, math.min(lLeft ~/ 4, lRight ~/ 4));

    final srcLenLeft = left.srcEndFrame - left.srcStartFrame;
    final srcLenRight = right.srcEndFrame - right.srcStartFrame;
    final rLeft = srcLenLeft / lLeft;
    final rRight = srcLenRight / lRight;
    final hSrcRight =
        rLeft > 0 ? ((srcFrames - left.srcEndFrame) / rLeft).floor() : hDest;
    final hSrcLeft =
        rRight > 0 ? (right.srcStartFrame / rRight).floor() : hDest;
    halfWidths[b] = math.max(0, math.min(hDest, math.min(hSrcRight, hSrcLeft)));
  }

  final outL = Float64List(destFrames);
  final outR = Float64List(destFrames);

  for (var k = 0; k < kCount; k++) {
    final seg = active[k];
    final d0 = seg.destStartFrame;
    final d1 = seg.destEndFrame;
    final lK = d1 - d0;
    final s0 = seg.srcStartFrame;
    final s1 = seg.srcEndFrame;
    final srcLenK = s1 - s0;
    final hL = k > 0 ? halfWidths[k - 1] : 0;
    final hR = k < kCount - 1 ? halfWidths[k] : 0;
    final extDestLen = lK + hL + hR;

    if (srcLenK == 0) {
      continue;
    }

    final Float32List rendered;
    if (srcLenK == lK) {
      // Exact 1x passthrough without Hann OLA.
      rendered = Float32List.sublistView(
        clean,
        (s0 - hL) * 2,
        (s1 + hR) * 2,
      );
    } else {
      final rK = srcLenK / lK;
      final extSrcLead = (hL * rK).round().clamp(0, s0);
      final extSrcTail = (hR * rK).round().clamp(0, srcFrames - s1);
      final slice = Float32List.sublistView(
        clean,
        (s0 - extSrcLead) * 2,
        (s1 + extSrcTail) * 2,
      );
      rendered = wsolaTimeScaleStereoPcm(
        source: slice,
        destFrames: extDestLen,
        sampleRate: sampleRate,
      );
    }

    final fadeInLen = 2 * hL;
    final fadeOutLen = 2 * hR;
    final steadyEnd = extDestLen - fadeOutLen;

    // Left fade-in region: [d0 - hL, d0 + hL)
    for (var j = 0; j < fadeInLen; j++) {
      final w = 0.5 - 0.5 * math.cos(math.pi * (j + 0.5) / fadeInLen);
      final destIdx = d0 - hL + j;
      outL[destIdx] += rendered[j * 2] * w;
      outR[destIdx] += rendered[j * 2 + 1] * w;
    }

    // Segment steady interior: [d0 + hL, d1 - hR)
    for (var j = fadeInLen; j < steadyEnd; j++) {
      final destIdx = d0 - hL + j;
      outL[destIdx] += rendered[j * 2];
      outR[destIdx] += rendered[j * 2 + 1];
    }

    // Right fade-out region: [d1 - hR, d1 + hR)
    for (var m = 0; m < fadeOutLen; m++) {
      final w = 0.5 + 0.5 * math.cos(math.pi * (m + 0.5) / fadeOutLen);
      final j = steadyEnd + m;
      final destIdx = d1 - hR + m;
      outL[destIdx] += rendered[j * 2] * w;
      outR[destIdx] += rendered[j * 2 + 1] * w;
    }
  }

  final out = Float32List(destFrames * 2);
  for (var i = 0; i < destFrames; i++) {
    final l = outL[i];
    final r = outR[i];
    out[i * 2] = l.isFinite ? l : 0.0;
    out[i * 2 + 1] = r.isFinite ? r : 0.0;
  }
  return out;
}
