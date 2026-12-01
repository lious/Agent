/// Finite-safe loudness / true-peak reading. NaN and Inf never appear
/// in [toJson] or in the UI-facing display fields.
library;

final class LoudnessReading {
  const LoudnessReading({
    required this.isSilence,
    this.integratedLufs,
    this.momentaryLufs,
    this.shortTermLufs,
    this.truePeakDbTp,
    this.maxMomentaryLufs,
    this.samplePeakDb,
    this.silenceFloorLufs = -70.0,
    this.shortTermPartial = false,
    this.momentaryPartial = false,
  });

  final double? integratedLufs;
  final double? momentaryLufs;
  final double? shortTermLufs;
  final double? truePeakDbTp;
  final double? maxMomentaryLufs;
  final double? samplePeakDb;
  final bool isSilence;
  final double silenceFloorLufs;
  final bool shortTermPartial;
  final bool momentaryPartial;

  static const displayFloorLufs = -120.0;

  static double? finiteOrNull(double? value) {
    if (value == null || !value.isFinite) return null;
    return value;
  }

  String display(double? value, {String unit = 'LUFS'}) {
    final finite = finiteOrNull(value);
    if (isSilence || finite == null) return 'silence';
    return '${finite.toStringAsFixed(1)} $unit';
  }

  Map<String, Object?> toJson() => {
    'integratedLufs': finiteOrNull(integratedLufs),
    'momentaryLufs': finiteOrNull(momentaryLufs),
    'shortTermLufs': finiteOrNull(shortTermLufs),
    'truePeakDbTp': finiteOrNull(truePeakDbTp),
    'maxMomentaryLufs': finiteOrNull(maxMomentaryLufs),
    'samplePeakDb': finiteOrNull(samplePeakDb),
    'isSilence': isSilence,
    'silenceFloorLufs': silenceFloorLufs,
    'shortTermPartial': shortTermPartial,
    'momentaryPartial': momentaryPartial,
  };
}
