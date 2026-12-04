/// Fade-curve identifiers compiled to FFmpeg 7.1.5 `afade` `curve`.
/// Web-safe: no dart:io.
library;

/// Curves required by Increment 27.04 and available on FFmpeg 7.1.5.
///
/// Verified with `ffmpeg -hide_banner -h filter=afade` on FFmpeg 7.1.5:
///   * `tri` is "linear slope" (the default).
///   * `hsin` is "half of sine wave".
///   * `exp` is "exponential".
///   * `qsin` is "quarter of sine wave".
///   * `log` is "logarithmic".
enum BookendAfadeCurve {
  tri('tri', '线性三角', 'Tri / Linear'),
  hsin('hsin', '半正弦', 'Half Sine'),
  exp('exp', '指数', 'Exponential'),
  qsin('qsin', '四分之一正弦', 'Quarter Sine'),
  log('log', '对数', 'Logarithmic');

  const BookendAfadeCurve(this.ffmpegName, this.nameZh, this.nameEn);

  /// FFmpeg 7.1.5 `curve` name written to the compiled graph.
  final String ffmpegName;

  /// Stable snake_case / FFmpeg wire id (same as [ffmpegName]).
  String get id => ffmpegName;

  final String nameZh;
  final String nameEn;

  static const List<BookendAfadeCurve> catalog = <BookendAfadeCurve>[
    BookendAfadeCurve.tri,
    BookendAfadeCurve.hsin,
    BookendAfadeCurve.exp,
    BookendAfadeCurve.qsin,
    BookendAfadeCurve.log,
  ];

  static BookendAfadeCurve fromId(String id) {
    return BookendAfadeCurve.values.firstWhere(
      (value) => value.id == id || value.ffmpegName == id,
      orElse: () => throw ArgumentError.value(
        id,
        'curve',
        'unknown bookend afade curve '
            '(expected tri, hsin, exp, qsin, or log)',
      ),
    );
  }
}
