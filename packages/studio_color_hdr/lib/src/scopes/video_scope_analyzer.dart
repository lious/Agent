import 'dart:math' as math;

import '../color_math.dart';
import 'scope_rgb_buffer.dart';
import 'scopes_codes.dart';
import 'video_scope_report.dart';

/// Professional video-scope analyzer: Rec.709 luma waveform, RGB
/// parade, Cb/Cr vectorscope (with I-line skin-tone reference) and a
/// broadcast-legal / gamut audit.
///
/// The analyzer is a pure function of the buffer and [config]; the
/// same pixels always produce the same [VideoScopeReport]. Web-safe:
/// no `dart:io`.
final class VideoScopeAnalyzer {
  VideoScopeAnalyzer({VideoScopeAnalysisConfig? config})
    : config = config ?? VideoScopeAnalysisConfig();

  /// Convenience constructor that forwards to [VideoScopeAnalysisConfig].
  factory VideoScopeAnalyzer.withOptions({
    int? columns,
    int lumaBins = defaultLumaBins,
    int hueSectorCount = defaultHueSectorCount,
    int cbCrBins = defaultCbCrBins,
    double legalMin = defaultLegalMin,
    double legalMax = defaultLegalMax,
    double skinToneLineAngleDeg = rec709SkinToneLineAngleDeg,
    double skinToneProximityHalfAngleDeg = defaultSkinToneHalfAngleDeg,
    double skinToneMinChromaRadius = defaultSkinToneMinChromaRadius,
  }) {
    return VideoScopeAnalyzer(
      config: VideoScopeAnalysisConfig(
        columns: columns,
        lumaBins: lumaBins,
        hueSectorCount: hueSectorCount,
        cbCrBins: cbCrBins,
        legalMin: legalMin,
        legalMax: legalMax,
        skinToneLineAngleDeg: skinToneLineAngleDeg,
        skinToneProximityHalfAngleDeg: skinToneProximityHalfAngleDeg,
        skinToneMinChromaRadius: skinToneMinChromaRadius,
      ),
    );
  }

  final VideoScopeAnalysisConfig config;

  VideoScopeReport analyze(ScopeRgbBuffer buffer) {
    final columns = config.resolveColumns(buffer.width);
    final lumaBins = config.lumaBins;
    final hueSectors = config.hueSectorCount;
    final cbCrBins = config.cbCrBins;
    final pixelCount = buffer.pixelCount;

    final minLuma = List<double>.filled(columns, double.infinity);
    final maxLuma = List<double>.filled(columns, -double.infinity);
    final sumLuma = List<double>.filled(columns, 0);
    final colPixels = List<int>.filled(columns, 0);
    final lumaCounts = List.generate(
      columns,
      (_) => List<int>.filled(lumaBins, 0),
    );

    final minR = List<double>.filled(columns, double.infinity);
    final maxR = List<double>.filled(columns, -double.infinity);
    final sumR = List<double>.filled(columns, 0);
    final minG = List<double>.filled(columns, double.infinity);
    final maxG = List<double>.filled(columns, -double.infinity);
    final sumG = List<double>.filled(columns, 0);
    final minB = List<double>.filled(columns, double.infinity);
    final maxB = List<double>.filled(columns, -double.infinity);
    final sumB = List<double>.filled(columns, 0);

    var totalR = 0.0;
    var totalG = 0.0;
    var totalB = 0.0;
    var peakR = -double.infinity;
    var peakG = -double.infinity;
    var peakB = -double.infinity;

    final hueCounts = List<int>.filled(hueSectors, 0);
    final cbCrCounts = List.generate(
      cbCrBins,
      (_) => List<int>.filled(cbCrBins, 0),
    );
    var chromaSum = 0.0;
    var chromaMax = 0.0;
    var cbSum = 0.0;
    var crSum = 0.0;
    var skinCount = 0;
    var superBlack = 0;
    var superWhite = 0;
    var outOfGamut = 0;

    final lastLumaBin = lumaBins - 1;
    final lastChromaBin = cbCrBins - 1;
    final skinAngle = _wrapDegrees(config.skinToneLineAngleDeg);
    final skinHalf = config.skinToneProximityHalfAngleDeg;
    final skinMinR = config.skinToneMinChromaRadius;

    for (var y = 0; y < buffer.height; y++) {
      for (var x = 0; x < buffer.width; x++) {
        final o = (y * buffer.width + x) * 3;
        final r = buffer.rgb[o];
        final g = buffer.rgb[o + 1];
        final b = buffer.rgb[o + 2];
        final col = (x * columns) ~/ buffer.width;

        final luma = rec709Luma(r, g, b);
        colPixels[col] += 1;
        if (luma < minLuma[col]) minLuma[col] = luma;
        if (luma > maxLuma[col]) maxLuma[col] = luma;
        sumLuma[col] += luma;
        final lumaBin = (luma.clamp(0.0, 1.0) * lastLumaBin).floor().clamp(
          0,
          lastLumaBin,
        );
        lumaCounts[col][lumaBin] += 1;

        if (r < minR[col]) minR[col] = r;
        if (r > maxR[col]) maxR[col] = r;
        sumR[col] += r;
        if (g < minG[col]) minG[col] = g;
        if (g > maxG[col]) maxG[col] = g;
        sumG[col] += g;
        if (b < minB[col]) minB[col] = b;
        if (b > maxB[col]) maxB[col] = b;
        sumB[col] += b;
        totalR += r;
        totalG += g;
        totalB += b;
        if (r > peakR) peakR = r;
        if (g > peakG) peakG = g;
        if (b > peakB) peakB = b;

        final cb = rec709Cb(r, g, b);
        final cr = rec709Cr(r, g, b);
        final radius = math.sqrt(cb * cb + cr * cr);
        chromaSum += radius;
        if (radius > chromaMax) chromaMax = radius;
        cbSum += cb;
        crSum += cr;
        if (radius >= skinMinR) {
          final angle = _chromaAngleDeg(cb, cr);
          final sector = (angle / 360.0 * hueSectors).floor().clamp(
            0,
            hueSectors - 1,
          );
          hueCounts[sector] += 1;
          if (_angularDistance(angle, skinAngle) <= skinHalf) {
            skinCount += 1;
          }
        }
        final cbBin = ((cb + 0.5) * cbCrBins).floor().clamp(0, lastChromaBin);
        final crBin = ((cr + 0.5) * cbCrBins).floor().clamp(0, lastChromaBin);
        cbCrCounts[cbBin][crBin] += 1;

        if (luma < config.legalMin) superBlack += 1;
        if (luma > config.legalMax) superWhite += 1;
        if (r < 0.0 || r > 1.0 || g < 0.0 || g > 1.0 || b < 0.0 || b > 1.0) {
          outOfGamut += 1;
        }
      }
    }

    final avgLuma = List<double>.filled(columns, 0);
    final avgR = List<double>.filled(columns, 0);
    final avgG = List<double>.filled(columns, 0);
    final avgB = List<double>.filled(columns, 0);
    for (var c = 0; c < columns; c++) {
      final n = colPixels[c];
      if (n == 0) {
        minLuma[c] = 0;
        maxLuma[c] = 0;
        minR[c] = 0;
        maxR[c] = 0;
        minG[c] = 0;
        maxG[c] = 0;
        minB[c] = 0;
        maxB[c] = 0;
        continue;
      }
      avgLuma[c] = sumLuma[c] / n;
      avgR[c] = sumR[c] / n;
      avgG[c] = sumG[c] / n;
      avgB[c] = sumB[c] / n;
    }

    final invPixels = 1.0 / pixelCount;
    final superBlackRatio = superBlack * invPixels;
    final superWhiteRatio = superWhite * invPixels;
    final outOfGamutRatio = outOfGamut * invPixels;
    final legal = superBlack == 0 && superWhite == 0 && outOfGamut == 0;

    return VideoScopeReport(
      width: buffer.width,
      height: buffer.height,
      config: config,
      lumaWaveform: LumaWaveformData(
        columns: columns,
        lumaBins: lumaBins,
        minLuma: minLuma,
        maxLuma: maxLuma,
        avgLuma: avgLuma,
        binCounts: lumaCounts,
      ),
      rgbParade: RgbParadeData(
        columns: columns,
        red: RgbParadeChannelData(
          min: minR,
          max: maxR,
          avg: avgR,
          mean: totalR * invPixels,
          peak: peakR,
        ),
        green: RgbParadeChannelData(
          min: minG,
          max: maxG,
          avg: avgG,
          mean: totalG * invPixels,
          peak: peakG,
        ),
        blue: RgbParadeChannelData(
          min: minB,
          max: maxB,
          avg: avgB,
          mean: totalB * invPixels,
          peak: peakB,
        ),
      ),
      vectorscope: VectorscopeData(
        skinToneLineAngleDeg: config.skinToneLineAngleDeg,
        skinToneProximityRatio: skinCount * invPixels,
        meanChromaRadius: chromaSum * invPixels,
        maxChromaRadius: chromaMax,
        meanCb: cbSum * invPixels,
        meanCr: crSum * invPixels,
        hueSectorCounts: hueCounts,
        cbCrBins: cbCrBins,
        cbCrCounts: cbCrCounts,
      ),
      gamutAudit: BroadcastGamutAudit(
        legalMin: config.legalMin,
        legalMax: config.legalMax,
        superBlackRatio: superBlackRatio,
        superWhiteRatio: superWhiteRatio,
        outOfGamutRatio: outOfGamutRatio,
        isBroadcastLegal: legal,
        diagnostics: _diagnostics(
          superBlack: superBlack > 0,
          superWhite: superWhite > 0,
          outOfGamut: outOfGamut > 0,
        ),
      ),
    );
  }
}

/// Rec.709 Cb as specified for this increment:
/// `Cb = -0.1146 * R - 0.3854 * G + 0.5 * B`.
double rec709Cb(double r, double g, double b) =>
    -0.1146 * r - 0.3854 * g + 0.5 * b;

/// Rec.709 Cr as specified for this increment:
/// `Cr = 0.5 * R - 0.4542 * G - 0.0458 * B`.
double rec709Cr(double r, double g, double b) =>
    0.5 * r - 0.4542 * g - 0.0458 * b;

double _chromaAngleDeg(double cb, double cr) {
  return _wrapDegrees(math.atan2(cr, cb) * 180.0 / math.pi);
}

double _wrapDegrees(double degrees) {
  var wrapped = degrees % 360.0;
  if (wrapped < 0) wrapped += 360.0;
  return wrapped;
}

double _angularDistance(double a, double b) {
  final delta = (_wrapDegrees(a) - _wrapDegrees(b)).abs();
  return delta > 180.0 ? 360.0 - delta : delta;
}

List<BroadcastGamutDiagnostic> _diagnostics({
  required bool superBlack,
  required bool superWhite,
  required bool outOfGamut,
}) {
  final items = <BroadcastGamutDiagnostic>[];
  if (superBlack) {
    items.add(
      BroadcastGamutDiagnostic(
        code: broadcastSuperBlackCode,
        messageEn:
            'Luma falls below the broadcast legal minimum (super-black clip).',
        messageZh: '亮度低于广播合法下限（超黑削波）。',
      ),
    );
  }
  if (superWhite) {
    items.add(
      BroadcastGamutDiagnostic(
        code: broadcastSuperWhiteCode,
        messageEn:
            'Luma rises above the broadcast legal maximum (super-white clip).',
        messageZh: '亮度高于广播合法上限（超白削波）。',
      ),
    );
  }
  if (outOfGamut) {
    items.add(
      BroadcastGamutDiagnostic(
        code: broadcastOutOfGamutCode,
        messageEn:
            'At least one RGB channel is outside the [0, 1] display gamut.',
        messageZh: '至少一个 RGB 通道超出 [0, 1] 显示色域。',
      ),
    );
  }
  return items;
}
