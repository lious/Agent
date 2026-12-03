import 'dart:math' as math;

import '../matrix.dart';
import 'color_match_codes.dart';
import 'color_match_validate.dart';

/// Canonical working encodings covered by Increment 11.03.
///
/// `genericLog` is a parameterized mathematical log encoding, not a
/// camera-vendor LUT or a named product curve.
enum ColorEncodingId {
  rec709,
  srgb,
  displayP3,
  rec2020Hlg,
  rec2020Pq,
  genericLog,
}

/// Primaries used by a [ColorEncodingId]. sRGB and Rec.709 share
/// BT.709 / sRGB primaries. Generic Log defaults to Rec.709 primaries.
enum ColorGamutId { rec709, displayP3, rec2020 }

/// Transfer / non-linear encoding. Display P3 uses the sRGB transfer.
enum TransferFunctionId { bt709, srgb, hlgAribB67, pqSt2084, genericLog }

/// Severity of a documented gamut or dynamic-range mapping risk.
enum GamutWarningLevel { none, info, warning, high }

/// Parameterized generic log curve (not a camera-vendor LUT).
///
/// Mid-grey [midGreyLinear] encodes at 0.5. Scene-linear is recovered
/// with a symmetric [stopRange] about mid-grey:
/// `linear = midGreyLinear * 2^((encoded - 0.5) * stopRange)`.
final class GenericLogParams {
  const GenericLogParams._({
    required this.stopRange,
    required this.midGreyLinear,
  });

  factory GenericLogParams({
    double stopRange = defaultStopRange,
    double midGreyLinear = defaultMidGreyLinear,
  }) {
    if (!stopRange.isFinite || stopRange <= 0) {
      throwInvalid(colorSpaceTransformInvalid, 'logParams.stopRange');
    }
    if (!midGreyLinear.isFinite || midGreyLinear <= 0) {
      throwInvalid(colorSpaceTransformInvalid, 'logParams.midGreyLinear');
    }
    return GenericLogParams._(
      stopRange: stopRange,
      midGreyLinear: midGreyLinear,
    );
  }

  static const defaultStopRange = 16.0;
  static const defaultMidGreyLinear = 0.18;
  static const standard = GenericLogParams._(
    stopRange: defaultStopRange,
    midGreyLinear: defaultMidGreyLinear,
  );

  /// Exposure range in stops spanning encoded `[0, 1]`.
  final double stopRange;

  /// Scene-linear mid-grey that encodes at 0.5.
  final double midGreyLinear;

  /// Honest: this is a mathematical specification, never a vendor LUT.
  bool get isVendorLut => false;

  double toLinear(double encoded) {
    final code = requireFinite(
      encoded,
      'logEncoded',
      code: colorSpaceTransformInvalid,
    );
    return midGreyLinear * _pow2((code - 0.5) * stopRange);
  }

  double fromLinear(double linear) {
    final value = requireFinite(
      linear,
      'logLinear',
      code: colorSpaceTransformInvalid,
    );
    if (value <= 0) {
      throwInvalid(colorSpaceTransformInvalid, 'logLinear');
    }
    return 0.5 + _log2(value / midGreyLinear) / stopRange;
  }

  Map<String, dynamic> toJson() => {
    'curveId': 'genericLog',
    'stopRange': stopRange,
    'midGreyLinear': midGreyLinear,
    'isVendorLut': false,
    'descriptionEn':
        'Parameterized generic log-to-linear curve, not a camera-vendor LUT.',
    'descriptionZh': '通用参数化 Log 曲线到线性的数学变换规格，并非某相机厂商专有 LUT。',
  };

  factory GenericLogParams.fromJson(Map<String, dynamic> json) {
    final curveId = json['curveId'];
    if (curveId != null && curveId != 'genericLog') {
      throwInvalid(colorSpaceTransformInvalid, 'logParams.curveId');
    }
    if (json['isVendorLut'] == true) {
      throwInvalid(colorSpaceTransformInvalid, 'logParams.isVendorLut');
    }
    return GenericLogParams(
      stopRange: json.containsKey('stopRange')
          ? requireFinite(
              json['stopRange'],
              'logParams.stopRange',
              code: colorSpaceTransformInvalid,
            )
          : defaultStopRange,
      midGreyLinear: json.containsKey('midGreyLinear')
          ? requireFinite(
              json['midGreyLinear'],
              'logParams.midGreyLinear',
              code: colorSpaceTransformInvalid,
            )
          : defaultMidGreyLinear,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GenericLogParams &&
      other.stopRange == stopRange &&
      other.midGreyLinear == midGreyLinear;

  @override
  int get hashCode => Object.hash(stopRange, midGreyLinear);
}

/// Mapping specification between two [ColorEncodingId] values, including
/// gamut-warning metadata for wide-to-narrow and HDR-to-SDR paths.
///
/// This is a documented mathematical / parameterization spec. It does
/// not claim compatibility with any camera vendor LUT.
final class ColorSpaceTransformSpec {
  ColorSpaceTransformSpec._({
    required this.id,
    required this.source,
    required this.destination,
    required this.logParams,
    required this.gamutCompressionRequired,
    required this.hdrToneMappingRequired,
    required this.transferConversionRequired,
    required this.gamutWarningCode,
    required this.gamutWarningLevel,
    required this.warningMessageEn,
    required this.warningMessageZh,
  });

  /// Build a deterministic spec from a source / destination encoding.
  factory ColorSpaceTransformSpec({
    required ColorEncodingId source,
    required ColorEncodingId destination,
    String? id,
    GenericLogParams? logParams,
  }) {
    final resolvedId = (id == null || id.isEmpty)
        ? canonicalId(source, destination)
        : id;
    if (resolvedId.isEmpty) {
      throwInvalid(colorSpaceTransformInvalid, 'id');
    }
    final usesLog =
        source == ColorEncodingId.genericLog ||
        destination == ColorEncodingId.genericLog;
    if (!usesLog && logParams != null) {
      throwInvalid(colorSpaceTransformInvalid, 'logParams');
    }
    final resolvedLog = usesLog ? (logParams ?? GenericLogParams.standard) : null;
    final sourceGamut = gamutOf(source);
    final destGamut = gamutOf(destination);
    final sourceTransfer = transferOf(source);
    final destTransfer = transferOf(destination);
    final gamutCompressionRequired = _rank(sourceGamut) > _rank(destGamut);
    final hdrToneMappingRequired = isHdrEncoding(source) && !isHdrEncoding(destination);
    final transferConversionRequired = sourceTransfer != destTransfer;
    final widerDest = _rank(destGamut) > _rank(sourceGamut) && !hdrToneMappingRequired;
    final warning = _warning(
      source: source,
      destination: destination,
      gamutCompressionRequired: gamutCompressionRequired,
      hdrToneMappingRequired: hdrToneMappingRequired,
      widerDest: widerDest,
    );
    return ColorSpaceTransformSpec._(
      id: resolvedId,
      source: source,
      destination: destination,
      logParams: resolvedLog,
      gamutCompressionRequired: gamutCompressionRequired,
      hdrToneMappingRequired: hdrToneMappingRequired,
      transferConversionRequired: transferConversionRequired,
      gamutWarningCode: warning.code,
      gamutWarningLevel: warning.level,
      warningMessageEn: warning.en,
      warningMessageZh: warning.zh,
    );
  }

  factory ColorSpaceTransformSpec.between(
    ColorEncodingId source,
    ColorEncodingId destination, {
    String? id,
    GenericLogParams? logParams,
  }) => ColorSpaceTransformSpec(
    source: source,
    destination: destination,
    id: id,
    logParams: logParams,
  );

  /// Rec.709 / BT.709 SDR identity.
  static final rec709 = ColorSpaceTransformSpec(
    source: ColorEncodingId.rec709,
    destination: ColorEncodingId.rec709,
  );

  /// sRGB identity (same primaries as Rec.709, sRGB transfer).
  static final srgb = ColorSpaceTransformSpec(
    source: ColorEncodingId.srgb,
    destination: ColorEncodingId.srgb,
  );

  /// Display P3 identity (wide-gamut SDR).
  static final displayP3 = ColorSpaceTransformSpec(
    source: ColorEncodingId.displayP3,
    destination: ColorEncodingId.displayP3,
  );

  /// Rec.2020 HLG identity (BT.2020 + ARIB STD-B67).
  static final rec2020Hlg = ColorSpaceTransformSpec(
    source: ColorEncodingId.rec2020Hlg,
    destination: ColorEncodingId.rec2020Hlg,
  );

  /// Rec.2020 PQ identity (BT.2020 + ST 2084).
  static final rec2020Pq = ColorSpaceTransformSpec(
    source: ColorEncodingId.rec2020Pq,
    destination: ColorEncodingId.rec2020Pq,
  );

  /// Generic Log → Rec.709. Parameterized math spec, not a vendor LUT.
  static final logToRec709 = ColorSpaceTransformSpec(
    source: ColorEncodingId.genericLog,
    destination: ColorEncodingId.rec709,
    id: 'log-to-rec709',
  );

  static final srgbToRec709 = ColorSpaceTransformSpec(
    source: ColorEncodingId.srgb,
    destination: ColorEncodingId.rec709,
  );

  static final rec709ToSrgb = ColorSpaceTransformSpec(
    source: ColorEncodingId.rec709,
    destination: ColorEncodingId.srgb,
  );

  static final displayP3ToRec709 = ColorSpaceTransformSpec(
    source: ColorEncodingId.displayP3,
    destination: ColorEncodingId.rec709,
  );

  static final rec709ToDisplayP3 = ColorSpaceTransformSpec(
    source: ColorEncodingId.rec709,
    destination: ColorEncodingId.displayP3,
  );

  static final rec2020HlgToRec709 = ColorSpaceTransformSpec(
    source: ColorEncodingId.rec2020Hlg,
    destination: ColorEncodingId.rec709,
  );

  static final rec2020PqToRec709 = ColorSpaceTransformSpec(
    source: ColorEncodingId.rec2020Pq,
    destination: ColorEncodingId.rec709,
  );

  static final rec2020HlgToSrgb = ColorSpaceTransformSpec(
    source: ColorEncodingId.rec2020Hlg,
    destination: ColorEncodingId.srgb,
  );

  static final rec2020PqToSrgb = ColorSpaceTransformSpec(
    source: ColorEncodingId.rec2020Pq,
    destination: ColorEncodingId.srgb,
  );

  static final displayP3ToSrgb = ColorSpaceTransformSpec(
    source: ColorEncodingId.displayP3,
    destination: ColorEncodingId.srgb,
  );

  /// The six canonical specs named by this increment.
  static final canonicalSpecs = List<ColorSpaceTransformSpec>.unmodifiable([
    rec709,
    srgb,
    displayP3,
    rec2020Hlg,
    rec2020Pq,
    logToRec709,
  ]);

  /// Built-in registry of identity, SDR↔SDR, wide→Rec.709, HDR→Rec.709
  /// and Log→Rec.709 presets.
  static final builtInPresets = Map<String, ColorSpaceTransformSpec>.unmodifiable({
    rec709.id: rec709,
    srgb.id: srgb,
    displayP3.id: displayP3,
    rec2020Hlg.id: rec2020Hlg,
    rec2020Pq.id: rec2020Pq,
    genericLogIdentity.id: genericLogIdentity,
    logToRec709.id: logToRec709,
    srgbToRec709.id: srgbToRec709,
    rec709ToSrgb.id: rec709ToSrgb,
    displayP3ToRec709.id: displayP3ToRec709,
    rec709ToDisplayP3.id: rec709ToDisplayP3,
    rec2020HlgToRec709.id: rec2020HlgToRec709,
    rec2020PqToRec709.id: rec2020PqToRec709,
    rec2020HlgToSrgb.id: rec2020HlgToSrgb,
    rec2020PqToSrgb.id: rec2020PqToSrgb,
    displayP3ToSrgb.id: displayP3ToSrgb,
  });

  static final genericLogIdentity = ColorSpaceTransformSpec(
    source: ColorEncodingId.genericLog,
    destination: ColorEncodingId.genericLog,
  );

  static ColorSpaceTransformSpec preset(String id) {
    final spec = builtInPresets[id];
    if (spec == null) {
      throwInvalid(colorSpaceTransformInvalid, 'preset');
    }
    return spec;
  }

  static const encodings = ColorEncodingId.values;

  final String id;
  final ColorEncodingId source;
  final ColorEncodingId destination;
  final GenericLogParams? logParams;
  final bool gamutCompressionRequired;
  final bool hdrToneMappingRequired;
  final bool transferConversionRequired;
  final String gamutWarningCode;
  final GamutWarningLevel gamutWarningLevel;
  final String warningMessageEn;
  final String warningMessageZh;

  ColorGamutId get sourceGamut => gamutOf(source);
  ColorGamutId get destinationGamut => gamutOf(destination);
  TransferFunctionId get sourceTransfer => transferOf(source);
  TransferFunctionId get destinationTransfer => transferOf(destination);

  bool get isIdentity => source == destination;
  bool get isVendorLut => false;
  bool get isParameterizedMathSpec => true;
  bool get hasGamutWarning => gamutWarningLevel != GamutWarningLevel.none;

  List<List<double>> get linearGamutMatrix =>
      _matrixFor(sourceGamut, destinationGamut);

  /// Convert a scene-linear RGB sample from source primaries to
  /// destination primaries. No tone-map or transfer is applied.
  Rgb convertLinearRgb(Rgb sourceLinear) {
    final rgb = Rgb(
      requireFinite(sourceLinear.r, 'r', code: colorSpaceTransformInvalid),
      requireFinite(sourceLinear.g, 'g', code: colorSpaceTransformInvalid),
      requireFinite(sourceLinear.b, 'b', code: colorSpaceTransformInvalid),
    );
    return multiplyMatrix(linearGamutMatrix, rgb);
  }

  /// Encoded / working-domain legal range check: every channel in `[0, 1]`.
  bool isInLegalRange(Rgb rgb) =>
      rgb.isFinite &&
      rgb.r >= 0 &&
      rgb.g >= 0 &&
      rgb.b >= 0 &&
      rgb.r <= 1 &&
      rgb.g <= 1 &&
      rgb.b <= 1;

  /// Diagnose a scene-linear sample expressed in the source primaries
  /// after conversion into the destination primaries.
  GamutSampleReport diagnoseLinearSample(Rgb sourceLinear) {
    final converted = convertLinearRgb(sourceLinear);
    final inSourceLegal = isInLegalRange(sourceLinear);
    final inDestLegal = isInLegalRange(converted);
    final clipped = converted.clip();
    final clippedChannels =
        converted.negativeChannels + converted.overRangeChannels;
    String warningCode = '';
    if (!inDestLegal && gamutCompressionRequired && hdrToneMappingRequired) {
      warningCode = gamutAndHdrMappingRequiredCode;
    } else if (!inDestLegal && hdrToneMappingRequired) {
      warningCode = hdrToneMappingRequiredCode;
    } else if (!inDestLegal && gamutCompressionRequired) {
      warningCode = gamutCompressionRequiredCode;
    } else if (!inDestLegal) {
      warningCode = 'OUT_OF_DESTINATION_GAMUT';
    }
    return GamutSampleReport(
      input: sourceLinear,
      converted: converted,
      clipped: clipped,
      outOfSourceLegalRange: !inSourceLegal,
      outOfDestinationGamut: !inDestLegal,
      clippedChannels: clippedChannels,
      warningCode: warningCode,
    );
  }

  /// Decode a generic-log channel to scene-linear when this spec uses
  /// the parameterized log curve. Other transfers are treated as already
  /// scene-linear working values.
  double decodeToLinear(double encoded) {
    final value = requireFinite(
      encoded,
      'encoded',
      code: colorSpaceTransformInvalid,
    );
    if (sourceTransfer != TransferFunctionId.genericLog) {
      return value;
    }
    return (logParams ?? GenericLogParams.standard).toLinear(value);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'source': source.name,
    'destination': destination.name,
    'sourceGamut': sourceGamut.name,
    'destinationGamut': destinationGamut.name,
    'sourceTransfer': sourceTransfer.name,
    'destinationTransfer': destinationTransfer.name,
    'isIdentity': isIdentity,
    'isVendorLut': false,
    'isParameterizedMathSpec': true,
    'gamutCompressionRequired': gamutCompressionRequired,
    'hdrToneMappingRequired': hdrToneMappingRequired,
    'transferConversionRequired': transferConversionRequired,
    'gamutWarningCode': gamutWarningCode,
    'gamutWarningLevel': gamutWarningLevel.name,
    'warningMessageEn': warningMessageEn,
    'warningMessageZh': warningMessageZh,
    if (logParams != null) 'logParams': logParams!.toJson(),
  };

  factory ColorSpaceTransformSpec.fromJson(Map<String, dynamic> json) {
    final source = requireEnum(
      json['source'],
      'source',
      ColorEncodingId.values,
      code: colorSpaceTransformInvalid,
    );
    final destination = requireEnum(
      json['destination'],
      'destination',
      ColorEncodingId.values,
      code: colorSpaceTransformInvalid,
    );
    final id = json.containsKey('id')
        ? requireNonEmptyString(json['id'], 'id', code: colorSpaceTransformInvalid)
        : null;
    GenericLogParams? logParams;
    if (json['logParams'] != null) {
      logParams = GenericLogParams.fromJson(
        requireObject(
          json['logParams'],
          'logParams',
          code: colorSpaceTransformInvalid,
        ),
      );
    }
    final spec = ColorSpaceTransformSpec(
      source: source,
      destination: destination,
      id: id,
      logParams: logParams,
    );
    if (json['isVendorLut'] == true) {
      throwInvalid(colorSpaceTransformInvalid, 'isVendorLut');
    }
    return spec;
  }

  static String canonicalId(
    ColorEncodingId source,
    ColorEncodingId destination,
  ) {
    if (source == ColorEncodingId.genericLog &&
        destination == ColorEncodingId.rec709) {
      return 'log-to-rec709';
    }
    if (source == destination) {
      return _encodingKebab(source);
    }
    return '${_encodingKebab(source)}-to-${_encodingKebab(destination)}';
  }

  static ColorGamutId gamutOf(ColorEncodingId encoding) => switch (encoding) {
    ColorEncodingId.rec709 ||
    ColorEncodingId.srgb ||
    ColorEncodingId.genericLog => ColorGamutId.rec709,
    ColorEncodingId.displayP3 => ColorGamutId.displayP3,
    ColorEncodingId.rec2020Hlg ||
    ColorEncodingId.rec2020Pq => ColorGamutId.rec2020,
  };

  static TransferFunctionId transferOf(ColorEncodingId encoding) =>
      switch (encoding) {
        ColorEncodingId.rec709 => TransferFunctionId.bt709,
        ColorEncodingId.srgb ||
        ColorEncodingId.displayP3 => TransferFunctionId.srgb,
        ColorEncodingId.rec2020Hlg => TransferFunctionId.hlgAribB67,
        ColorEncodingId.rec2020Pq => TransferFunctionId.pqSt2084,
        ColorEncodingId.genericLog => TransferFunctionId.genericLog,
      };

  static bool isHdrEncoding(ColorEncodingId encoding) => switch (encoding) {
    ColorEncodingId.rec2020Hlg ||
    ColorEncodingId.rec2020Pq ||
    ColorEncodingId.genericLog => true,
    ColorEncodingId.rec709 ||
    ColorEncodingId.srgb ||
    ColorEncodingId.displayP3 => false,
  };

  static String labelOf(ColorEncodingId encoding) => switch (encoding) {
    ColorEncodingId.rec709 => 'Rec.709',
    ColorEncodingId.srgb => 'sRGB',
    ColorEncodingId.displayP3 => 'Display P3',
    ColorEncodingId.rec2020Hlg => 'Rec.2020 HLG',
    ColorEncodingId.rec2020Pq => 'Rec.2020 PQ',
    ColorEncodingId.genericLog => 'Generic Log',
  };

  @override
  bool operator ==(Object other) =>
      other is ColorSpaceTransformSpec &&
      other.id == id &&
      other.source == source &&
      other.destination == destination &&
      other.logParams == logParams &&
      other.gamutCompressionRequired == gamutCompressionRequired &&
      other.hdrToneMappingRequired == hdrToneMappingRequired &&
      other.transferConversionRequired == transferConversionRequired &&
      other.gamutWarningCode == gamutWarningCode &&
      other.gamutWarningLevel == gamutWarningLevel &&
      other.warningMessageEn == warningMessageEn &&
      other.warningMessageZh == warningMessageZh;

  @override
  int get hashCode => Object.hash(
    id,
    source,
    destination,
    logParams,
    gamutCompressionRequired,
    hdrToneMappingRequired,
    transferConversionRequired,
    gamutWarningCode,
    gamutWarningLevel,
  );
}

/// Per-sample legal-gamut diagnostic for a [ColorSpaceTransformSpec].
final class GamutSampleReport {
  const GamutSampleReport({
    required this.input,
    required this.converted,
    required this.clipped,
    required this.outOfSourceLegalRange,
    required this.outOfDestinationGamut,
    required this.clippedChannels,
    required this.warningCode,
  });

  final Rgb input;
  final Rgb converted;
  final Rgb clipped;
  final bool outOfSourceLegalRange;
  final bool outOfDestinationGamut;
  final int clippedChannels;
  final String warningCode;

  bool get hasWarning =>
      outOfDestinationGamut || outOfSourceLegalRange || warningCode.isNotEmpty;
}

String _encodingKebab(ColorEncodingId encoding) => switch (encoding) {
  ColorEncodingId.rec709 => 'rec709',
  ColorEncodingId.srgb => 'srgb',
  ColorEncodingId.displayP3 => 'display-p3',
  ColorEncodingId.rec2020Hlg => 'rec2020-hlg',
  ColorEncodingId.rec2020Pq => 'rec2020-pq',
  ColorEncodingId.genericLog => 'generic-log',
};

int _rank(ColorGamutId gamut) => switch (gamut) {
  ColorGamutId.rec709 => 0,
  ColorGamutId.displayP3 => 1,
  ColorGamutId.rec2020 => 2,
};

/// Linear Display P3 → Rec.709, D65, from CIE xy primaries.
const _displayP3ToRec709 = [
  [1.224940176280560, -0.224940176280560, 0.0],
  [-0.042056954709688, 1.042056954709688, 0.0],
  [-0.019637554590334, -0.078636045550632, 1.098273600140966],
];

const _rec709ToDisplayP3 = [
  [0.822461968714362, 0.177538031285638, 0.0],
  [0.033194198850962, 0.966805801149038, 0.0],
  [0.017082630721120, 0.072397440663963, 0.910519928614916],
];

const _rec2020ToDisplayP3 = [
  [1.343578252584332, -0.282179670526136, -0.061398582058196],
  [-0.065297452789119, 1.075787915848574, -0.010490463059455],
  [0.002821787261701, -0.019598494524494, 1.016776707262793],
];

const _displayP3ToRec2020 = [
  [0.753833034361722, 0.198597369052616, 0.047569596585662],
  [0.045743848965358, 0.941777219811694, 0.012478931222948],
  [-0.001210340354518, 0.017601717301090, 0.983608623053428],
];

const _rec709ToRec2020 = [
  [0.627403895934699, 0.329283038377884, 0.043313065687417],
  [0.069097289358232, 0.919540395075459, 0.011362315566309],
  [0.016391438875150, 0.088013307877226, 0.895595253247624],
];

const _identityMatrix = [
  [1.0, 0.0, 0.0],
  [0.0, 1.0, 0.0],
  [0.0, 0.0, 1.0],
];

List<List<double>> _matrixFor(ColorGamutId source, ColorGamutId destination) {
  if (source == destination) return _identityMatrix;
  return switch ((source, destination)) {
    (ColorGamutId.displayP3, ColorGamutId.rec709) => _displayP3ToRec709,
    (ColorGamutId.rec709, ColorGamutId.displayP3) => _rec709ToDisplayP3,
    (ColorGamutId.rec2020, ColorGamutId.rec709) => GamutConverter.rec2020ToRec709,
    (ColorGamutId.rec709, ColorGamutId.rec2020) => _rec709ToRec2020,
    (ColorGamutId.rec2020, ColorGamutId.displayP3) => _rec2020ToDisplayP3,
    (ColorGamutId.displayP3, ColorGamutId.rec2020) => _displayP3ToRec2020,
    _ => _identityMatrix,
  };
}

final class _Warning {
  const _Warning(this.code, this.level, this.en, this.zh);
  final String code;
  final GamutWarningLevel level;
  final String en;
  final String zh;
}

_Warning _warning({
  required ColorEncodingId source,
  required ColorEncodingId destination,
  required bool gamutCompressionRequired,
  required bool hdrToneMappingRequired,
  required bool widerDest,
}) {
  final src = ColorSpaceTransformSpec.labelOf(source);
  final dst = ColorSpaceTransformSpec.labelOf(destination);
  if (gamutCompressionRequired && hdrToneMappingRequired) {
    return _Warning(
      gamutAndHdrMappingRequiredCode,
      GamutWarningLevel.high,
      '$src is a wide-gamut high-dynamic-range encoding. Mapping to $dst '
          'requires gamut compression or clipping and HDR tone mapping.',
      '$src 为宽色域高动态范围编码，映射到 $dst 需要色域压缩或截断，以及 HDR 色调映射。',
    );
  }
  if (hdrToneMappingRequired && source == ColorEncodingId.genericLog) {
    return _Warning(
      logToRec709TransferCode,
      GamutWarningLevel.warning,
      'Generic parameterized log-to-$dst transfer (not a camera-vendor LUT). '
          'Decoded scene-linear highlights can exceed $dst legal SDR range '
          'and require tone mapping.',
      '通用参数化 Log 到 $dst 的数学变换规格（并非某相机厂商专有 LUT）。'
          '解码后的场景线性高光可能超出 $dst 合法 SDR 范围，需要色调映射。',
    );
  }
  if (hdrToneMappingRequired) {
    return _Warning(
      hdrToneMappingRequiredCode,
      GamutWarningLevel.warning,
      '$src is a high-dynamic-range encoding. Mapping to $dst requires '
          'HDR tone mapping.',
      '$src 为高动态范围编码，映射到 $dst 需要 HDR 色调映射。',
    );
  }
  if (gamutCompressionRequired) {
    return _Warning(
      gamutCompressionRequiredCode,
      GamutWarningLevel.warning,
      '$src is wider than $dst. Mapping may compress or clip out-of-gamut '
          'colors.',
      '$src 色域宽于 $dst，映射时可能发生色域压缩或截断。',
    );
  }
  if (widerDest) {
    return _Warning(
      destinationWiderGamutCode,
      GamutWarningLevel.info,
      'Destination $dst is wider than source $src. Legal source colors stay '
          'inside the destination gamut.',
      '目标 $dst 的色域宽于源 $src，合法的源色彩会落在目标色域内。',
    );
  }
  return const _Warning('', GamutWarningLevel.none, '', '');
}

double _pow2(double x) => math.pow(2.0, x).toDouble();

double _log2(double x) => math.log(x) / math.ln2;
