/// Time-signature identifiers used for downbeat marking.
/// Web-safe: no dart:io.
library;

/// Supported meters for [AudioBeatEnergyDetector] downbeat annotation.
///
/// Wire identifiers are the conventional `4/4` and `3/4` strings.
enum BeatTimeSignature {
  fourFour('4/4', 4),
  threeFour('3/4', 3);

  const BeatTimeSignature(this.id, this.beatsPerBar);

  /// Stable wire identifier (`4/4` or `3/4`).
  final String id;

  /// Number of beats that make one bar, used to flag downbeats.
  final int beatsPerBar;

  static const List<BeatTimeSignature> catalog = <BeatTimeSignature>[
    BeatTimeSignature.fourFour,
    BeatTimeSignature.threeFour,
  ];

  static BeatTimeSignature fromId(String id) {
    return BeatTimeSignature.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'timeSignature',
        'unknown beat time signature',
      ),
    );
  }
}
