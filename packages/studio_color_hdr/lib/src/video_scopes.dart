import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'color_math.dart';

/// 100% saturation, 100% amplitude color bars in the conventional
/// order: white, yellow, cyan, green, magenta, red, blue, black.
const colorBarPrimaries = <List<int>>[
  [255, 255, 255],
  [255, 255, 0],
  [0, 255, 255],
  [0, 255, 0],
  [255, 0, 255],
  [255, 0, 0],
  [0, 0, 255],
  [0, 0, 0],
];

/// Tight 8-bar RGBA8 fixture. [width] must be a positive multiple of 8.
Uint8List rgbaColorBars({int width = 80, int height = 16}) {
  if (width <= 0 || height <= 0 || width % 8 != 0) {
    throw const StudioException(videoScopeBufferInvalid, 'colorBars');
  }
  final pixels = width * height;
  final out = Uint8List(pixels * 4);
  final barWidth = width ~/ 8;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final bar = x ~/ barWidth;
      final color = colorBarPrimaries[bar.clamp(0, 7)];
      final offset = (y * width + x) * 4;
      out[offset] = color[0];
      out[offset + 1] = color[1];
      out[offset + 2] = color[2];
      out[offset + 3] = 255;
    }
  }
  return out;
}

Uint8List rgbaSolid({
  required int width,
  required int height,
  required int r,
  required int g,
  required int b,
  int a = 255,
}) {
  if (width <= 0 || height <= 0) {
    throw const StudioException(videoScopeBufferInvalid, 'solid');
  }
  final out = Uint8List(width * height * 4);
  for (var i = 0; i < width * height; i++) {
    final offset = i * 4;
    out[offset] = r;
    out[offset + 1] = g;
    out[offset + 2] = b;
    out[offset + 3] = a;
  }
  return out;
}

/// Column luma distribution. [counts] is packed as
/// `column * binCount + bin` (column-major bins).
final class LumaWaveform {
  const LumaWaveform({
    required this.width,
    required this.binCount,
    required this.counts,
  });

  final int width;
  final int binCount;
  final Uint32List counts;

  int countAt(int column, int bin) {
    if (column < 0 || column >= width || bin < 0 || bin >= binCount) {
      return 0;
    }
    return counts[column * binCount + bin];
  }

  int columnTotal(int column) {
    var total = 0;
    for (var bin = 0; bin < binCount; bin++) {
      total += countAt(column, bin);
    }
    return total;
  }
}

/// Per-channel column distributions, packed like [LumaWaveform].
final class RgbParade {
  const RgbParade({
    required this.width,
    required this.binCount,
    required this.red,
    required this.green,
    required this.blue,
  });

  final int width;
  final int binCount;
  final Uint32List red;
  final Uint32List green;
  final Uint32List blue;

  int countAt(int channel, int column, int bin) {
    final table = switch (channel) {
      0 => red,
      1 => green,
      2 => blue,
      _ => red,
    };
    if (column < 0 || column >= width || bin < 0 || bin >= binCount) {
      return 0;
    }
    return table[column * binCount + bin];
  }
}

/// Cb/Cr scatter histogram. [counts] is packed as `cbBin * size + crBin`,
/// with Rec.709 chroma 0 mapping to [centerBin] on both axes.
final class Vectorscope {
  const Vectorscope({required this.size, required this.counts});

  final int size;
  final Uint32List counts;

  int get centerBin => size ~/ 2;

  int get centerCount => countAt(centerBin, centerBin);

  int countAt(int cbBin, int crBin) {
    if (cbBin < 0 || cbBin >= size || crBin < 0 || crBin >= size) {
      return 0;
    }
    return counts[cbBin * size + crBin];
  }

  /// Quantize Rec.709 Cb/Cr in approximately `[-0.5, 0.5]` into bin
  /// coordinates. Neutral chroma lands on [centerBin].
  (int, int) binsFor(double cb, double cr) => (_chromaBin(cb), _chromaBin(cr));

  int countNear(double cb, double cr) {
    final bins = binsFor(cb, cr);
    return countAt(bins.$1, bins.$2);
  }

  int _chromaBin(double chroma) {
    final t = sanitizeFinite(chroma) + 0.5;
    return (t * size).floor().clamp(0, size - 1);
  }
}

/// 256-bin histograms for R, G, B, and Rec.709 luma.
final class ChannelHistogram {
  const ChannelHistogram({
    required this.red,
    required this.green,
    required this.blue,
    required this.luma,
  });

  final Uint32List red;
  final Uint32List green;
  final Uint32List blue;
  final Uint32List luma;

  int _sum(Uint32List bins) {
    var total = 0;
    for (final value in bins) {
      total += value;
    }
    return total;
  }

  int get redTotal => _sum(red);
  int get greenTotal => _sum(green);
  int get blueTotal => _sum(blue);
  int get lumaTotal => _sum(luma);
}

final class VideoScopeSet {
  const VideoScopeSet({
    required this.width,
    required this.height,
    required this.waveform,
    required this.parade,
    required this.vectorscope,
    required this.histogram,
  });

  final int width;
  final int height;
  final LumaWaveform waveform;
  final RgbParade parade;
  final Vectorscope vectorscope;
  final ChannelHistogram histogram;

  int get pixelCount => width * height;
}

/// Deterministic CPU video scopes from an RGBA8 buffer.
/// Web-safe: no dart:io. Not an HDR display or I-059 qualification.
final class VideoScopesAnalyzer {
  const VideoScopesAnalyzer({this.lumaBins = 256, this.vectorscopeSize = 256});

  final int lumaBins;
  final int vectorscopeSize;

  VideoScopeSet analyzeRgba8(
    Uint8List rgba, {
    required int width,
    required int height,
  }) {
    if (width <= 0 ||
        height <= 0 ||
        lumaBins < 2 ||
        vectorscopeSize < 2 ||
        rgba.length != width * height * 4) {
      throw const StudioException(videoScopeBufferInvalid, 'rgba');
    }
    const paradeBins = 256;
    final wave = Uint32List(width * lumaBins);
    final paradeR = Uint32List(width * paradeBins);
    final paradeG = Uint32List(width * paradeBins);
    final paradeB = Uint32List(width * paradeBins);
    final vectors = Uint32List(vectorscopeSize * vectorscopeSize);
    final histR = Uint32List(256);
    final histG = Uint32List(256);
    final histB = Uint32List(256);
    final histY = Uint32List(256);
    final lastLuma = lumaBins - 1;

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final offset = (y * width + x) * 4;
        final r8 = rgba[offset];
        final g8 = rgba[offset + 1];
        final b8 = rgba[offset + 2];
        final r = r8 / 255.0;
        final g = g8 / 255.0;
        final b = b8 / 255.0;
        final luma = rec709Luma(r, g, b);
        final lumaBin = (luma * lastLuma).round().clamp(0, lastLuma);
        wave[x * lumaBins + lumaBin] += 1;
        paradeR[x * paradeBins + r8] += 1;
        paradeG[x * paradeBins + g8] += 1;
        paradeB[x * paradeBins + b8] += 1;
        histR[r8] += 1;
        histG[g8] += 1;
        histB[b8] += 1;
        histY[(luma * 255.0).round().clamp(0, 255)] += 1;
        final chroma = rec709Chroma(r, g, b);
        final cbBin = _chromaBin(chroma.$1);
        final crBin = _chromaBin(chroma.$2);
        vectors[cbBin * vectorscopeSize + crBin] += 1;
      }
    }

    return VideoScopeSet(
      width: width,
      height: height,
      waveform: LumaWaveform(width: width, binCount: lumaBins, counts: wave),
      parade: RgbParade(
        width: width,
        binCount: paradeBins,
        red: paradeR,
        green: paradeG,
        blue: paradeB,
      ),
      vectorscope: Vectorscope(size: vectorscopeSize, counts: vectors),
      histogram: ChannelHistogram(
        red: histR,
        green: histG,
        blue: histB,
        luma: histY,
      ),
    );
  }

  int _chromaBin(double chroma) {
    final t = sanitizeFinite(chroma) + 0.5;
    return (t * vectorscopeSize).floor().clamp(0, vectorscopeSize - 1);
  }
}
