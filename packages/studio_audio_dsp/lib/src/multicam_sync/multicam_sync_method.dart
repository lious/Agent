/// Per-camera method actually used to produce an alignment.
/// Web-safe: no dart:io.
library;

/// Recorded on [CameraSyncAlignment.methodUsed].
enum MulticamSyncMethod {
  /// The chosen reference camera (offset is identically zero).
  reference('reference'),

  /// Alignment came from a SMPTE start-timecode difference.
  timecode('timecode'),

  /// Alignment came from audio-envelope normalized cross-correlation.
  audioWaveformXcorr('audio_waveform_xcorr'),

  /// Alignment came from audio NCC and was cross-checked against
  /// SMPTE timecode (hybrid strategy).
  hybridVerify('hybrid_verify');

  const MulticamSyncMethod(this.id);

  /// Stable snake_case wire identifier.
  final String id;

  static const List<MulticamSyncMethod> catalog = <MulticamSyncMethod>[
    MulticamSyncMethod.reference,
    MulticamSyncMethod.timecode,
    MulticamSyncMethod.audioWaveformXcorr,
    MulticamSyncMethod.hybridVerify,
  ];

  static MulticamSyncMethod fromId(String id) {
    return MulticamSyncMethod.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'methodUsed',
        'unknown multicam sync method',
      ),
    );
  }
}
