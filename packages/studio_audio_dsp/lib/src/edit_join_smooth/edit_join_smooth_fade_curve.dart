/// Fade-curve identifiers compiled to FFmpeg 7.1.5 `acrossfade`
/// `c1` / `c2` (and `afade` `curve`) names. Web-safe: no dart:io.
library;

/// The two curves required by Increment 24.04.
///
/// Verified with `ffmpeg -hide_banner -h filter=acrossfade` and
/// `ffmpeg -hide_banner -h filter=afade` on FFmpeg 7.1.5:
///   * `tri` is "linear slope" (the default).
///   * `hsin` is "half of sine wave". A half-sine fade-out paired
///     with a half-sine fade-in is constant-power
///     (`sin^2 + cos^2 = 1`), which is the equal-power law.
enum EditJoinSmoothFadeCurve {
  linear('linear', 'tri', '线性', 'Linear'),
  equalPower('equal_power', 'hsin', '等功率', 'Equal Power');

  const EditJoinSmoothFadeCurve(
    this.id,
    this.ffmpegName,
    this.nameZh,
    this.nameEn,
  );

  /// Stable snake_case identifier used in JSON.
  final String id;

  /// FFmpeg 7.1.5 curve name written to `c1` / `c2` / `curve`.
  final String ffmpegName;

  final String nameZh;
  final String nameEn;

  static const List<EditJoinSmoothFadeCurve> catalog =
      <EditJoinSmoothFadeCurve>[
        EditJoinSmoothFadeCurve.linear,
        EditJoinSmoothFadeCurve.equalPower,
      ];

  static EditJoinSmoothFadeCurve fromId(String id) {
    return EditJoinSmoothFadeCurve.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'fadeCurve',
        'unknown edit-join fade curve (expected linear or equal_power)',
      ),
    );
  }
}
