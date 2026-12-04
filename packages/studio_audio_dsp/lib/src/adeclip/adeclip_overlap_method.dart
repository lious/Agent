/// FFmpeg 7.1.5 `adeclip` overlap-method identifiers.
/// Web-safe: no dart:io.
library;

/// Overlap methods verified with `ffmpeg -hide_banner -h filter=adeclip`
/// on FFmpeg 7.1.5: `method` / `m` is an enum from 0 to 1 (default
/// `add`). `add` / `a` is overlap-add; `save` / `s` is overlap-save.
enum AdeclipOverlapMethod {
  add('add', 'add', '重叠相加', 'Overlap-Add'),
  save('save', 'save', '重叠保存', 'Overlap-Save');

  const AdeclipOverlapMethod(
    this.id,
    this.ffmpegName,
    this.nameZh,
    this.nameEn,
  );

  /// Stable snake_case identifier used in JSON.
  final String id;

  /// FFmpeg 7.1.5 `method` / `m` name written into the filter graph.
  final String ffmpegName;

  final String nameZh;
  final String nameEn;

  static const List<AdeclipOverlapMethod> catalog = <AdeclipOverlapMethod>[
    AdeclipOverlapMethod.add,
    AdeclipOverlapMethod.save,
  ];

  static AdeclipOverlapMethod fromId(String id) {
    return AdeclipOverlapMethod.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'overlapMethod',
        'unknown adeclip overlap method (expected add or save)',
      ),
    );
  }
}
