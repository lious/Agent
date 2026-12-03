import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'scopes_codes.dart';

/// Analysis knobs for [VideoScopeAnalyzer]. All numeric fields are
/// validated up front. Web-safe: no `dart:io`.
final class VideoScopeAnalysisConfig {
  factory VideoScopeAnalysisConfig({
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
    if (columns != null) {
      requireIntInRange(
        columns,
        'columns',
        code: videoScopeAnalysisInvalid,
        min: 1,
        max: 0x7FFFFFFF,
      );
    }
    requireIntInRange(
      lumaBins,
      'lumaBins',
      code: videoScopeAnalysisInvalid,
      min: 2,
      max: 0xFFFF,
    );
    requireIntInRange(
      hueSectorCount,
      'hueSectorCount',
      code: videoScopeAnalysisInvalid,
      min: 1,
      max: 0xFFFF,
    );
    requireIntInRange(
      cbCrBins,
      'cbCrBins',
      code: videoScopeAnalysisInvalid,
      min: 2,
      max: 0xFFFF,
    );
    requireFiniteNumber(legalMin, 'legalMin', code: videoScopeAnalysisInvalid);
    requireFiniteNumber(legalMax, 'legalMax', code: videoScopeAnalysisInvalid);
    if (!(legalMin < legalMax)) {
      throwInvalid(videoScopeAnalysisInvalid, 'legalRange');
    }
    requireFiniteNumber(
      skinToneLineAngleDeg,
      'skinToneLineAngleDeg',
      code: videoScopeAnalysisInvalid,
    );
    requireFiniteNumber(
      skinToneProximityHalfAngleDeg,
      'skinToneProximityHalfAngleDeg',
      code: videoScopeAnalysisInvalid,
    );
    if (skinToneProximityHalfAngleDeg < 0.0 ||
        skinToneProximityHalfAngleDeg > 180.0) {
      throwInvalid(videoScopeAnalysisInvalid, 'skinToneProximityHalfAngleDeg');
    }
    requireNonNegative(
      skinToneMinChromaRadius,
      'skinToneMinChromaRadius',
      code: videoScopeAnalysisInvalid,
    );
    return VideoScopeAnalysisConfig._(
      columns: columns,
      lumaBins: lumaBins,
      hueSectorCount: hueSectorCount,
      cbCrBins: cbCrBins,
      legalMin: legalMin,
      legalMax: legalMax,
      skinToneLineAngleDeg: skinToneLineAngleDeg,
      skinToneProximityHalfAngleDeg: skinToneProximityHalfAngleDeg,
      skinToneMinChromaRadius: skinToneMinChromaRadius,
    );
  }

  const VideoScopeAnalysisConfig._({
    required this.columns,
    required this.lumaBins,
    required this.hueSectorCount,
    required this.cbCrBins,
    required this.legalMin,
    required this.legalMax,
    required this.skinToneLineAngleDeg,
    required this.skinToneProximityHalfAngleDeg,
    required this.skinToneMinChromaRadius,
  });

  /// Requested column count, or `null` to use `min(width, 64)`.
  final int? columns;
  final int lumaBins;
  final int hueSectorCount;
  final int cbCrBins;
  final double legalMin;
  final double legalMax;
  final double skinToneLineAngleDeg;
  final double skinToneProximityHalfAngleDeg;
  final double skinToneMinChromaRadius;

  /// Resolve the effective column count for a buffer of [width].
  int resolveColumns(int width) {
    if (width <= 0) {
      throwInvalid(videoScopeAnalysisInvalid, 'width');
    }
    final auto = width < defaultScopeColumnsCap
        ? width
        : defaultScopeColumnsCap;
    final requested = columns ?? auto;
    if (requested < 1 || requested > width) {
      throwInvalid(videoScopeAnalysisInvalid, 'columns');
    }
    return requested;
  }

  Map<String, dynamic> toJson() => {
    'cbCrBins': cbCrBins,
    'columns': columns,
    'hueSectorCount': hueSectorCount,
    'legalMax': legalMax,
    'legalMin': legalMin,
    'lumaBins': lumaBins,
    'skinToneLineAngleDeg': skinToneLineAngleDeg,
    'skinToneMinChromaRadius': skinToneMinChromaRadius,
    'skinToneProximityHalfAngleDeg': skinToneProximityHalfAngleDeg,
  };

  factory VideoScopeAnalysisConfig.fromJson(Map<String, dynamic> json) {
    final rawColumns = json['columns'];
    return VideoScopeAnalysisConfig(
      columns: rawColumns == null
          ? null
          : requireIntInRange(
              rawColumns,
              'columns',
              code: videoScopeAnalysisInvalid,
              min: 1,
              max: 0x7FFFFFFF,
            ),
      lumaBins: requireIntInRange(
        json['lumaBins'],
        'lumaBins',
        code: videoScopeAnalysisInvalid,
        min: 2,
        max: 0xFFFF,
      ),
      hueSectorCount: requireIntInRange(
        json['hueSectorCount'],
        'hueSectorCount',
        code: videoScopeAnalysisInvalid,
        min: 1,
        max: 0xFFFF,
      ),
      cbCrBins: requireIntInRange(
        json['cbCrBins'],
        'cbCrBins',
        code: videoScopeAnalysisInvalid,
        min: 2,
        max: 0xFFFF,
      ),
      legalMin: requireFinite(
        json['legalMin'],
        'legalMin',
        code: videoScopeAnalysisInvalid,
      ),
      legalMax: requireFinite(
        json['legalMax'],
        'legalMax',
        code: videoScopeAnalysisInvalid,
      ),
      skinToneLineAngleDeg: requireFinite(
        json['skinToneLineAngleDeg'],
        'skinToneLineAngleDeg',
        code: videoScopeAnalysisInvalid,
      ),
      skinToneProximityHalfAngleDeg: requireFinite(
        json['skinToneProximityHalfAngleDeg'],
        'skinToneProximityHalfAngleDeg',
        code: videoScopeAnalysisInvalid,
      ),
      skinToneMinChromaRadius: requireFinite(
        json['skinToneMinChromaRadius'],
        'skinToneMinChromaRadius',
        code: videoScopeAnalysisInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VideoScopeAnalysisConfig &&
      other.columns == columns &&
      other.lumaBins == lumaBins &&
      other.hueSectorCount == hueSectorCount &&
      other.cbCrBins == cbCrBins &&
      other.legalMin == legalMin &&
      other.legalMax == legalMax &&
      other.skinToneLineAngleDeg == skinToneLineAngleDeg &&
      other.skinToneProximityHalfAngleDeg == skinToneProximityHalfAngleDeg &&
      other.skinToneMinChromaRadius == skinToneMinChromaRadius;

  @override
  int get hashCode => Object.hash(
    columns,
    lumaBins,
    hueSectorCount,
    cbCrBins,
    legalMin,
    legalMax,
    skinToneLineAngleDeg,
    skinToneProximityHalfAngleDeg,
    skinToneMinChromaRadius,
  );
}

/// Rec.709 luma waveform: per-column min / max / avg traces plus a
/// vertical luma histogram.
final class LumaWaveformData {
  factory LumaWaveformData({
    required int columns,
    required int lumaBins,
    required List<double> minLuma,
    required List<double> maxLuma,
    required List<double> avgLuma,
    required List<List<int>> binCounts,
  }) {
    _requireColumnSeries(minLuma, columns, 'minLuma');
    _requireColumnSeries(maxLuma, columns, 'maxLuma');
    _requireColumnSeries(avgLuma, columns, 'avgLuma');
    if (lumaBins < 2) {
      throwInvalid(videoScopeAnalysisInvalid, 'lumaBins');
    }
    if (binCounts.length != columns) {
      throwInvalid(videoScopeAnalysisInvalid, 'binCounts');
    }
    final counts = <List<int>>[];
    for (var c = 0; c < columns; c++) {
      final col = binCounts[c];
      if (col.length != lumaBins) {
        throwInvalid(videoScopeAnalysisInvalid, 'binCounts');
      }
      final copy = List<int>.filled(lumaBins, 0);
      for (var b = 0; b < lumaBins; b++) {
        if (col[b] < 0) {
          throwInvalid(videoScopeAnalysisInvalid, 'binCounts');
        }
        copy[b] = col[b];
      }
      counts.add(List<int>.unmodifiable(copy));
    }
    return LumaWaveformData._(
      columns: columns,
      lumaBins: lumaBins,
      minLuma: List<double>.unmodifiable(minLuma),
      maxLuma: List<double>.unmodifiable(maxLuma),
      avgLuma: List<double>.unmodifiable(avgLuma),
      binCounts: List<List<int>>.unmodifiable(counts),
    );
  }

  const LumaWaveformData._({
    required this.columns,
    required this.lumaBins,
    required this.minLuma,
    required this.maxLuma,
    required this.avgLuma,
    required this.binCounts,
  });

  final int columns;
  final int lumaBins;
  final List<double> minLuma;
  final List<double> maxLuma;
  final List<double> avgLuma;

  /// Per-column vertical histogram, each of length [lumaBins].
  final List<List<int>> binCounts;

  int countAt(int column, int bin) {
    if (column < 0 || column >= columns || bin < 0 || bin >= lumaBins) {
      return 0;
    }
    return binCounts[column][bin];
  }

  Map<String, dynamic> toJson() => {
    'avgLuma': List<double>.from(avgLuma),
    'binCounts': [for (final col in binCounts) List<int>.from(col)],
    'columns': columns,
    'lumaBins': lumaBins,
    'maxLuma': List<double>.from(maxLuma),
    'minLuma': List<double>.from(minLuma),
  };

  factory LumaWaveformData.fromJson(Map<String, dynamic> json) {
    return LumaWaveformData(
      columns: requireIntInRange(
        json['columns'],
        'columns',
        code: videoScopeAnalysisInvalid,
        min: 1,
        max: 0x7FFFFFFF,
      ),
      lumaBins: requireIntInRange(
        json['lumaBins'],
        'lumaBins',
        code: videoScopeAnalysisInvalid,
        min: 2,
        max: 0xFFFF,
      ),
      minLuma: _requireDoubleList(json['minLuma'], 'minLuma'),
      maxLuma: _requireDoubleList(json['maxLuma'], 'maxLuma'),
      avgLuma: _requireDoubleList(json['avgLuma'], 'avgLuma'),
      binCounts: _requireIntGrid(json['binCounts'], 'binCounts'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LumaWaveformData &&
      other.columns == columns &&
      other.lumaBins == lumaBins &&
      _doubleListEquals(other.minLuma, minLuma) &&
      _doubleListEquals(other.maxLuma, maxLuma) &&
      _doubleListEquals(other.avgLuma, avgLuma) &&
      _intGridEquals(other.binCounts, binCounts);

  @override
  int get hashCode => Object.hash(
    columns,
    lumaBins,
    Object.hashAll(minLuma),
    Object.hashAll(maxLuma),
    Object.hashAll(avgLuma),
    Object.hashAll(binCounts.map(Object.hashAll)),
  );
}

/// One RGB parade channel: per-column traces plus overall mean / peak.
final class RgbParadeChannelData {
  factory RgbParadeChannelData({
    required List<double> min,
    required List<double> max,
    required List<double> avg,
    required double mean,
    required double peak,
  }) {
    final columns = min.length;
    if (columns < 1) {
      throwInvalid(videoScopeAnalysisInvalid, 'columns');
    }
    _requireColumnSeries(min, columns, 'min');
    _requireColumnSeries(max, columns, 'max');
    _requireColumnSeries(avg, columns, 'avg');
    requireFiniteNumber(mean, 'mean', code: videoScopeAnalysisInvalid);
    requireFiniteNumber(peak, 'peak', code: videoScopeAnalysisInvalid);
    return RgbParadeChannelData._(
      min: List<double>.unmodifiable(min),
      max: List<double>.unmodifiable(max),
      avg: List<double>.unmodifiable(avg),
      mean: mean,
      peak: peak,
    );
  }

  const RgbParadeChannelData._({
    required this.min,
    required this.max,
    required this.avg,
    required this.mean,
    required this.peak,
  });

  final List<double> min;
  final List<double> max;
  final List<double> avg;

  /// Mean of every pixel in this channel.
  final double mean;

  /// Maximum of every pixel in this channel.
  final double peak;

  Map<String, dynamic> toJson() => {
    'avg': List<double>.from(avg),
    'max': List<double>.from(max),
    'mean': mean,
    'min': List<double>.from(min),
    'peak': peak,
  };

  factory RgbParadeChannelData.fromJson(Map<String, dynamic> json) {
    return RgbParadeChannelData(
      min: _requireDoubleList(json['min'], 'min'),
      max: _requireDoubleList(json['max'], 'max'),
      avg: _requireDoubleList(json['avg'], 'avg'),
      mean: requireFinite(
        json['mean'],
        'mean',
        code: videoScopeAnalysisInvalid,
      ),
      peak: requireFinite(
        json['peak'],
        'peak',
        code: videoScopeAnalysisInvalid,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RgbParadeChannelData &&
      _doubleListEquals(other.min, min) &&
      _doubleListEquals(other.max, max) &&
      _doubleListEquals(other.avg, avg) &&
      other.mean == mean &&
      other.peak == peak;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(min),
    Object.hashAll(max),
    Object.hashAll(avg),
    mean,
    peak,
  );
}

/// RGB parade: independent R / G / B column traces.
final class RgbParadeData {
  factory RgbParadeData({
    required int columns,
    required RgbParadeChannelData red,
    required RgbParadeChannelData green,
    required RgbParadeChannelData blue,
  }) {
    if (columns < 1) {
      throwInvalid(videoScopeAnalysisInvalid, 'columns');
    }
    if (red.min.length != columns ||
        green.min.length != columns ||
        blue.min.length != columns) {
      throwInvalid(videoScopeAnalysisInvalid, 'columns');
    }
    return RgbParadeData._(
      columns: columns,
      red: red,
      green: green,
      blue: blue,
    );
  }

  const RgbParadeData._({
    required this.columns,
    required this.red,
    required this.green,
    required this.blue,
  });

  final int columns;
  final RgbParadeChannelData red;
  final RgbParadeChannelData green;
  final RgbParadeChannelData blue;

  Map<String, dynamic> toJson() => {
    'blue': blue.toJson(),
    'columns': columns,
    'green': green.toJson(),
    'red': red.toJson(),
  };

  factory RgbParadeData.fromJson(Map<String, dynamic> json) {
    return RgbParadeData(
      columns: requireIntInRange(
        json['columns'],
        'columns',
        code: videoScopeAnalysisInvalid,
        min: 1,
        max: 0x7FFFFFFF,
      ),
      red: RgbParadeChannelData.fromJson(
        requireObject(json['red'], 'red', code: videoScopeAnalysisInvalid),
      ),
      green: RgbParadeChannelData.fromJson(
        requireObject(json['green'], 'green', code: videoScopeAnalysisInvalid),
      ),
      blue: RgbParadeChannelData.fromJson(
        requireObject(json['blue'], 'blue', code: videoScopeAnalysisInvalid),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RgbParadeData &&
      other.columns == columns &&
      other.red == red &&
      other.green == green &&
      other.blue == blue;

  @override
  int get hashCode => Object.hash(columns, red, green, blue);
}

/// Rec.709 Cb/Cr vectorscope statistics, including the I-line
/// (skin-tone) reference angle and the maximum chroma radius.
final class VectorscopeData {
  factory VectorscopeData({
    required double skinToneLineAngleDeg,
    required double skinToneProximityRatio,
    required double meanChromaRadius,
    required double maxChromaRadius,
    required double meanCb,
    required double meanCr,
    required List<int> hueSectorCounts,
    required int cbCrBins,
    required List<List<int>> cbCrCounts,
  }) {
    requireFiniteNumber(
      skinToneLineAngleDeg,
      'skinToneLineAngleDeg',
      code: videoScopeAnalysisInvalid,
    );
    requireUnitRange(
      skinToneProximityRatio,
      'skinToneProximityRatio',
      code: videoScopeAnalysisInvalid,
    );
    requireNonNegative(
      meanChromaRadius,
      'meanChromaRadius',
      code: videoScopeAnalysisInvalid,
    );
    requireNonNegative(
      maxChromaRadius,
      'maxChromaRadius',
      code: videoScopeAnalysisInvalid,
    );
    requireFiniteNumber(meanCb, 'meanCb', code: videoScopeAnalysisInvalid);
    requireFiniteNumber(meanCr, 'meanCr', code: videoScopeAnalysisInvalid);
    if (hueSectorCounts.isEmpty) {
      throwInvalid(videoScopeAnalysisInvalid, 'hueSectorCounts');
    }
    for (final count in hueSectorCounts) {
      if (count < 0) {
        throwInvalid(videoScopeAnalysisInvalid, 'hueSectorCounts');
      }
    }
    if (cbCrBins < 2) {
      throwInvalid(videoScopeAnalysisInvalid, 'cbCrBins');
    }
    if (cbCrCounts.length != cbCrBins) {
      throwInvalid(videoScopeAnalysisInvalid, 'cbCrCounts');
    }
    final grid = <List<int>>[];
    for (var i = 0; i < cbCrBins; i++) {
      final row = cbCrCounts[i];
      if (row.length != cbCrBins) {
        throwInvalid(videoScopeAnalysisInvalid, 'cbCrCounts');
      }
      final copy = List<int>.filled(cbCrBins, 0);
      for (var j = 0; j < cbCrBins; j++) {
        if (row[j] < 0) {
          throwInvalid(videoScopeAnalysisInvalid, 'cbCrCounts');
        }
        copy[j] = row[j];
      }
      grid.add(List<int>.unmodifiable(copy));
    }
    return VectorscopeData._(
      skinToneLineAngleDeg: skinToneLineAngleDeg,
      skinToneProximityRatio: skinToneProximityRatio,
      meanChromaRadius: meanChromaRadius,
      maxChromaRadius: maxChromaRadius,
      meanCb: meanCb,
      meanCr: meanCr,
      hueSectorCounts: List<int>.unmodifiable(hueSectorCounts),
      cbCrBins: cbCrBins,
      cbCrCounts: List<List<int>>.unmodifiable(grid),
    );
  }

  const VectorscopeData._({
    required this.skinToneLineAngleDeg,
    required this.skinToneProximityRatio,
    required this.meanChromaRadius,
    required this.maxChromaRadius,
    required this.meanCb,
    required this.meanCr,
    required this.hueSectorCounts,
    required this.cbCrBins,
    required this.cbCrCounts,
  });

  /// I-line reference angle in degrees (Rec.709 convention: 123°).
  final double skinToneLineAngleDeg;

  /// Fraction of all pixels that sit in the skin-tone angular band
  /// with chroma radius at least the configured minimum.
  final double skinToneProximityRatio;

  final double meanChromaRadius;
  final double maxChromaRadius;
  final double meanCb;
  final double meanCr;
  final List<int> hueSectorCounts;
  final int cbCrBins;

  /// 2-D histogram over Cb (row, `[-0.5, 0.5]`) and Cr (column).
  final List<List<int>> cbCrCounts;

  Map<String, dynamic> toJson() => {
    'cbCrBins': cbCrBins,
    'cbCrCounts': [for (final row in cbCrCounts) List<int>.from(row)],
    'hueSectorCounts': List<int>.from(hueSectorCounts),
    'maxChromaRadius': maxChromaRadius,
    'meanCb': meanCb,
    'meanChromaRadius': meanChromaRadius,
    'meanCr': meanCr,
    'skinToneLineAngleDeg': skinToneLineAngleDeg,
    'skinToneProximityRatio': skinToneProximityRatio,
  };

  factory VectorscopeData.fromJson(Map<String, dynamic> json) {
    return VectorscopeData(
      skinToneLineAngleDeg: requireFinite(
        json['skinToneLineAngleDeg'],
        'skinToneLineAngleDeg',
        code: videoScopeAnalysisInvalid,
      ),
      skinToneProximityRatio: requireFinite(
        json['skinToneProximityRatio'],
        'skinToneProximityRatio',
        code: videoScopeAnalysisInvalid,
      ),
      meanChromaRadius: requireFinite(
        json['meanChromaRadius'],
        'meanChromaRadius',
        code: videoScopeAnalysisInvalid,
      ),
      maxChromaRadius: requireFinite(
        json['maxChromaRadius'],
        'maxChromaRadius',
        code: videoScopeAnalysisInvalid,
      ),
      meanCb: requireFinite(
        json['meanCb'],
        'meanCb',
        code: videoScopeAnalysisInvalid,
      ),
      meanCr: requireFinite(
        json['meanCr'],
        'meanCr',
        code: videoScopeAnalysisInvalid,
      ),
      hueSectorCounts: _requireIntList(
        json['hueSectorCounts'],
        'hueSectorCounts',
      ),
      cbCrBins: requireIntInRange(
        json['cbCrBins'],
        'cbCrBins',
        code: videoScopeAnalysisInvalid,
        min: 2,
        max: 0xFFFF,
      ),
      cbCrCounts: _requireIntGrid(json['cbCrCounts'], 'cbCrCounts'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VectorscopeData &&
      other.skinToneLineAngleDeg == skinToneLineAngleDeg &&
      other.skinToneProximityRatio == skinToneProximityRatio &&
      other.meanChromaRadius == meanChromaRadius &&
      other.maxChromaRadius == maxChromaRadius &&
      other.meanCb == meanCb &&
      other.meanCr == meanCr &&
      _intListEquals(other.hueSectorCounts, hueSectorCounts) &&
      other.cbCrBins == cbCrBins &&
      _intGridEquals(other.cbCrCounts, cbCrCounts);

  @override
  int get hashCode => Object.hash(
    skinToneLineAngleDeg,
    skinToneProximityRatio,
    meanChromaRadius,
    maxChromaRadius,
    meanCb,
    meanCr,
    Object.hashAll(hueSectorCounts),
    cbCrBins,
    Object.hashAll(cbCrCounts.map(Object.hashAll)),
  );
}

/// One structured broadcast / gamut diagnostic.
final class BroadcastGamutDiagnostic {
  factory BroadcastGamutDiagnostic({
    required String code,
    required String messageEn,
    required String messageZh,
  }) {
    if (code.isEmpty) {
      throwInvalid(videoScopeAnalysisInvalid, 'code');
    }
    return BroadcastGamutDiagnostic._(
      code: code,
      messageEn: messageEn,
      messageZh: messageZh,
    );
  }

  const BroadcastGamutDiagnostic._({
    required this.code,
    required this.messageEn,
    required this.messageZh,
  });

  final String code;
  final String messageEn;
  final String messageZh;

  Map<String, dynamic> toJson() => {
    'code': code,
    'messageEn': messageEn,
    'messageZh': messageZh,
  };

  factory BroadcastGamutDiagnostic.fromJson(Map<String, dynamic> json) {
    return BroadcastGamutDiagnostic(
      code: requireNonEmptyString(
        json['code'],
        'code',
        code: videoScopeAnalysisInvalid,
      ),
      messageEn: json['messageEn'] is String
          ? json['messageEn'] as String
          : throwInvalid(videoScopeAnalysisInvalid, 'messageEn'),
      messageZh: json['messageZh'] is String
          ? json['messageZh'] as String
          : throwInvalid(videoScopeAnalysisInvalid, 'messageZh'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BroadcastGamutDiagnostic &&
      other.code == code &&
      other.messageEn == messageEn &&
      other.messageZh == messageZh;

  @override
  int get hashCode => Object.hash(code, messageEn, messageZh);
}

/// Broadcast-legal / gamut audit: super-black, super-white and
/// out-of-gamut ratios plus structured diagnostics.
final class BroadcastGamutAudit {
  factory BroadcastGamutAudit({
    required double legalMin,
    required double legalMax,
    required double superBlackRatio,
    required double superWhiteRatio,
    required double outOfGamutRatio,
    required bool isBroadcastLegal,
    required List<BroadcastGamutDiagnostic> diagnostics,
  }) {
    requireFiniteNumber(legalMin, 'legalMin', code: videoScopeAnalysisInvalid);
    requireFiniteNumber(legalMax, 'legalMax', code: videoScopeAnalysisInvalid);
    if (!(legalMin < legalMax)) {
      throwInvalid(videoScopeAnalysisInvalid, 'legalRange');
    }
    requireUnitRange(
      superBlackRatio,
      'superBlackRatio',
      code: videoScopeAnalysisInvalid,
    );
    requireUnitRange(
      superWhiteRatio,
      'superWhiteRatio',
      code: videoScopeAnalysisInvalid,
    );
    requireUnitRange(
      outOfGamutRatio,
      'outOfGamutRatio',
      code: videoScopeAnalysisInvalid,
    );
    return BroadcastGamutAudit._(
      legalMin: legalMin,
      legalMax: legalMax,
      superBlackRatio: superBlackRatio,
      superWhiteRatio: superWhiteRatio,
      outOfGamutRatio: outOfGamutRatio,
      isBroadcastLegal: isBroadcastLegal,
      diagnostics: List<BroadcastGamutDiagnostic>.unmodifiable(diagnostics),
    );
  }

  const BroadcastGamutAudit._({
    required this.legalMin,
    required this.legalMax,
    required this.superBlackRatio,
    required this.superWhiteRatio,
    required this.outOfGamutRatio,
    required this.isBroadcastLegal,
    required this.diagnostics,
  });

  final double legalMin;
  final double legalMax;
  final double superBlackRatio;
  final double superWhiteRatio;
  final double outOfGamutRatio;
  final bool isBroadcastLegal;
  final List<BroadcastGamutDiagnostic> diagnostics;

  Map<String, dynamic> toJson() => {
    'diagnostics': [for (final item in diagnostics) item.toJson()],
    'isBroadcastLegal': isBroadcastLegal,
    'legalMax': legalMax,
    'legalMin': legalMin,
    'outOfGamutRatio': outOfGamutRatio,
    'superBlackRatio': superBlackRatio,
    'superWhiteRatio': superWhiteRatio,
  };

  factory BroadcastGamutAudit.fromJson(Map<String, dynamic> json) {
    final raw = json['diagnostics'];
    if (raw is! List) {
      throwInvalid(videoScopeAnalysisInvalid, 'diagnostics');
    }
    return BroadcastGamutAudit(
      legalMin: requireFinite(
        json['legalMin'],
        'legalMin',
        code: videoScopeAnalysisInvalid,
      ),
      legalMax: requireFinite(
        json['legalMax'],
        'legalMax',
        code: videoScopeAnalysisInvalid,
      ),
      superBlackRatio: requireFinite(
        json['superBlackRatio'],
        'superBlackRatio',
        code: videoScopeAnalysisInvalid,
      ),
      superWhiteRatio: requireFinite(
        json['superWhiteRatio'],
        'superWhiteRatio',
        code: videoScopeAnalysisInvalid,
      ),
      outOfGamutRatio: requireFinite(
        json['outOfGamutRatio'],
        'outOfGamutRatio',
        code: videoScopeAnalysisInvalid,
      ),
      isBroadcastLegal: json['isBroadcastLegal'] is bool
          ? json['isBroadcastLegal'] as bool
          : throwInvalid(videoScopeAnalysisInvalid, 'isBroadcastLegal'),
      diagnostics: [
        for (var i = 0; i < raw.length; i++)
          BroadcastGamutDiagnostic.fromJson(
            requireObject(
              raw[i],
              'diagnostics[$i]',
              code: videoScopeAnalysisInvalid,
            ),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BroadcastGamutAudit &&
      other.legalMin == legalMin &&
      other.legalMax == legalMax &&
      other.superBlackRatio == superBlackRatio &&
      other.superWhiteRatio == superWhiteRatio &&
      other.outOfGamutRatio == outOfGamutRatio &&
      other.isBroadcastLegal == isBroadcastLegal &&
      _listEquals(other.diagnostics, diagnostics);

  @override
  int get hashCode => Object.hash(
    legalMin,
    legalMax,
    superBlackRatio,
    superWhiteRatio,
    outOfGamutRatio,
    isBroadcastLegal,
    Object.hashAll(diagnostics),
  );
}

/// Immutable four-scope analysis report with canonical JSON.
final class VideoScopeReport {
  factory VideoScopeReport({
    required int width,
    required int height,
    required VideoScopeAnalysisConfig config,
    required LumaWaveformData lumaWaveform,
    required RgbParadeData rgbParade,
    required VectorscopeData vectorscope,
    required BroadcastGamutAudit gamutAudit,
  }) {
    if (width <= 0) {
      throwInvalid(videoScopeAnalysisInvalid, 'width');
    }
    if (height <= 0) {
      throwInvalid(videoScopeAnalysisInvalid, 'height');
    }
    if (lumaWaveform.columns != rgbParade.columns) {
      throwInvalid(videoScopeAnalysisInvalid, 'columns');
    }
    return VideoScopeReport._(
      width: width,
      height: height,
      config: config,
      lumaWaveform: lumaWaveform,
      rgbParade: rgbParade,
      vectorscope: vectorscope,
      gamutAudit: gamutAudit,
    );
  }

  const VideoScopeReport._({
    required this.width,
    required this.height,
    required this.config,
    required this.lumaWaveform,
    required this.rgbParade,
    required this.vectorscope,
    required this.gamutAudit,
  });

  final int width;
  final int height;
  final VideoScopeAnalysisConfig config;
  final LumaWaveformData lumaWaveform;
  final RgbParadeData rgbParade;
  final VectorscopeData vectorscope;
  final BroadcastGamutAudit gamutAudit;

  int get pixelCount => width * height;
  int get columns => lumaWaveform.columns;

  Map<String, dynamic> toJson() => {
    'config': config.toJson(),
    'gamutAudit': gamutAudit.toJson(),
    'height': height,
    'lumaWaveform': lumaWaveform.toJson(),
    'pixelCount': pixelCount,
    'rgbParade': rgbParade.toJson(),
    'vectorscope': vectorscope.toJson(),
    'width': width,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  factory VideoScopeReport.fromJson(Map<String, dynamic> json) {
    final width = requireIntInRange(
      json['width'],
      'width',
      code: videoScopeAnalysisInvalid,
      min: 1,
      max: 0x7FFFFFFF,
    );
    final height = requireIntInRange(
      json['height'],
      'height',
      code: videoScopeAnalysisInvalid,
      min: 1,
      max: 0x7FFFFFFF,
    );
    if (json.containsKey('pixelCount')) {
      final count = requireIntInRange(
        json['pixelCount'],
        'pixelCount',
        code: videoScopeAnalysisInvalid,
        min: 1,
        max: 0x7FFFFFFF,
      );
      if (count != width * height) {
        throwInvalid(videoScopeAnalysisInvalid, 'pixelCount');
      }
    }
    return VideoScopeReport(
      width: width,
      height: height,
      config: VideoScopeAnalysisConfig.fromJson(
        requireObject(
          json['config'],
          'config',
          code: videoScopeAnalysisInvalid,
        ),
      ),
      lumaWaveform: LumaWaveformData.fromJson(
        requireObject(
          json['lumaWaveform'],
          'lumaWaveform',
          code: videoScopeAnalysisInvalid,
        ),
      ),
      rgbParade: RgbParadeData.fromJson(
        requireObject(
          json['rgbParade'],
          'rgbParade',
          code: videoScopeAnalysisInvalid,
        ),
      ),
      vectorscope: VectorscopeData.fromJson(
        requireObject(
          json['vectorscope'],
          'vectorscope',
          code: videoScopeAnalysisInvalid,
        ),
      ),
      gamutAudit: BroadcastGamutAudit.fromJson(
        requireObject(
          json['gamutAudit'],
          'gamutAudit',
          code: videoScopeAnalysisInvalid,
        ),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VideoScopeReport &&
      other.width == width &&
      other.height == height &&
      other.config == config &&
      other.lumaWaveform == lumaWaveform &&
      other.rgbParade == rgbParade &&
      other.vectorscope == vectorscope &&
      other.gamutAudit == gamutAudit;

  @override
  int get hashCode => Object.hash(
    width,
    height,
    config,
    lumaWaveform,
    rgbParade,
    vectorscope,
    gamutAudit,
  );
}

void _requireColumnSeries(List<double> values, int columns, String path) {
  if (values.length != columns) {
    throwInvalid(videoScopeAnalysisInvalid, path);
  }
  for (final value in values) {
    if (!value.isFinite) {
      throwInvalid(videoScopeAnalysisInvalid, path);
    }
  }
}

List<double> _requireDoubleList(Object? value, String path) {
  if (value is! List || value.isEmpty) {
    throwInvalid(videoScopeAnalysisInvalid, path);
  }
  return [
    for (var i = 0; i < value.length; i++)
      requireFinite(value[i], '$path[$i]', code: videoScopeAnalysisInvalid),
  ];
}

List<int> _requireIntList(Object? value, String path) {
  if (value is! List || value.isEmpty) {
    throwInvalid(videoScopeAnalysisInvalid, path);
  }
  return [
    for (var i = 0; i < value.length; i++)
      requireIntInRange(
        value[i],
        '$path[$i]',
        code: videoScopeAnalysisInvalid,
        min: 0,
        max: 0x7FFFFFFF,
      ),
  ];
}

List<List<int>> _requireIntGrid(Object? value, String path) {
  if (value is! List || value.isEmpty) {
    throwInvalid(videoScopeAnalysisInvalid, path);
  }
  final grid = <List<int>>[];
  for (var i = 0; i < value.length; i++) {
    final row = value[i];
    if (row is! List) {
      throwInvalid(videoScopeAnalysisInvalid, path);
    }
    grid.add([
      for (var j = 0; j < row.length; j++)
        requireIntInRange(
          row[j],
          '$path[$i][$j]',
          code: videoScopeAnalysisInvalid,
          min: 0,
          max: 0x7FFFFFFF,
        ),
    ]);
  }
  return grid;
}

bool _doubleListEquals(List<double> a, List<double> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _intListEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _intGridEquals(List<List<int>> a, List<List<int>> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!_intListEquals(a[i], b[i])) return false;
  }
  return true;
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
