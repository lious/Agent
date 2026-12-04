/// FFmpeg 7.1.5 `adeclick` overlap-method identifiers.
/// Web-safe: no dart:io.
library;

/// Overlap methods verified with `ffmpeg -hide_banner -h filter=adeclick`
/// on FFmpeg 7.1.5: `method` / `m` is an enum from 0 to 1 (default
/// `add`). `add` / `a` is overlap-add; `save` / `s` is overlap-save.
enum DeclickOverlapMethod {
  add('add', 'add', '重叠相加', 'Overlap-Add'),
  save('save', 'save', '重叠保存', 'Overlap-Save');

  const DeclickOverlapMethod(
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

  static const List<DeclickOverlapMethod> catalog = <DeclickOverlapMethod>[
    DeclickOverlapMethod.add,
    DeclickOverlapMethod.save,
  ];

  static DeclickOverlapMethod fromId(String id) {
    return DeclickOverlapMethod.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'overlapMethod',
        'unknown adeclick overlap method (expected add or save)',
      ),
    );
  }
}
