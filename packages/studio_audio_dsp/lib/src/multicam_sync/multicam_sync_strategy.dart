/// Multicam alignment strategy identifiers. Web-safe: no dart:io.
library;

/// How [MulticamSyncEngine] chooses between SMPTE timecode and
/// audio-envelope normalized cross-correlation.
enum MulticamSyncStrategy {
  /// Prefer SMPTE start-timecode offsets; fall back to audio NCC
  /// when a camera has no usable timecode.
  timecodeFirst('timecode_first'),

  /// Always estimate the delay with audio-envelope NCC.
  audioWaveformXcorr('audio_waveform_xcorr'),

  /// Compute both offsets when both are available, use audio NCC as
  /// the reported alignment when it is usable, and emit a drift
  /// warning when the two disagree (or when the first / second half
  /// of the overlap disagree) by more than the configured threshold.
  hybridVerify('hybrid_verify');

  const MulticamSyncStrategy(this.id);

  /// Stable snake_case wire identifier.
  final String id;

  static const List<MulticamSyncStrategy> catalog = <MulticamSyncStrategy>[
    MulticamSyncStrategy.timecodeFirst,
    MulticamSyncStrategy.audioWaveformXcorr,
    MulticamSyncStrategy.hybridVerify,
  ];

  static MulticamSyncStrategy fromId(String id) {
    return MulticamSyncStrategy.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'strategy',
        'unknown multicam sync strategy',
      ),
    );
  }
}
