/// Source color volume, transfer, bit depth, and mastering metadata.
/// Instances are immutable so missing HDR capability cannot silently
/// rewrite original parameters.
enum ColorSpaceKind { rec709Srgb, displayP3, rec2020Pq, rec2020Hlg }

enum TransferKind { srgb, pqSt2084, hlgAribB67 }

enum BitDepth { bit8, bit10, bit12 }

enum SampleRangeKind { limited, full }

final class MasteringLuminance {
  const MasteringLuminance({
    this.maxCllNits = 1000,
    this.maxFallNits = 200,
    this.maxLuminanceNits = 1000,
    this.minLuminanceNits = 0.005,
  });

  final double maxCllNits;
  final double maxFallNits;
  final double maxLuminanceNits;
  final double minLuminanceNits;
}

final class ColorVolume {
  const ColorVolume({
    required this.space,
    required this.transfer,
    required this.bitDepth,
    this.range = SampleRangeKind.limited,
    this.mastering = const MasteringLuminance(),
  });

  /// Default 10-bit Rec.2020 PQ fixture used by the editor panel.
  static const rec2020Pq10 = ColorVolume(
    space: ColorSpaceKind.rec2020Pq,
    transfer: TransferKind.pqSt2084,
    bitDepth: BitDepth.bit10,
    range: SampleRangeKind.limited,
    mastering: MasteringLuminance(),
  );

  static const rec709Sdr8 = ColorVolume(
    space: ColorSpaceKind.rec709Srgb,
    transfer: TransferKind.srgb,
    bitDepth: BitDepth.bit8,
    range: SampleRangeKind.full,
    mastering: MasteringLuminance(
      maxCllNits: 100,
      maxFallNits: 100,
      maxLuminanceNits: 100,
      minLuminanceNits: 0.1,
    ),
  );

  final ColorSpaceKind space;
  final TransferKind transfer;
  final BitDepth bitDepth;
  final SampleRangeKind range;
  final MasteringLuminance mastering;

  bool get isHdr =>
      transfer == TransferKind.pqSt2084 || transfer == TransferKind.hlgAribB67;

  bool get isWideGamut =>
      space == ColorSpaceKind.rec2020Pq ||
      space == ColorSpaceKind.rec2020Hlg ||
      space == ColorSpaceKind.displayP3;

  String get label => switch (space) {
    ColorSpaceKind.rec709Srgb => 'Rec.709 / sRGB',
    ColorSpaceKind.displayP3 => 'Display-P3',
    ColorSpaceKind.rec2020Pq => 'Rec.2020 PQ (ST 2084)',
    ColorSpaceKind.rec2020Hlg => 'Rec.2020 HLG (ARIB STD-B67)',
  };
}
