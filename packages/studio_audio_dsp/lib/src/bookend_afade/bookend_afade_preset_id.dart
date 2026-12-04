/// Built-in program bookend afade preset identifiers.
/// Web-safe: no dart:io.
library;

/// Four catalogued program-level bookend afade styles for
/// [BookendAfadePlanner]. Identifiers are stable snake_case strings
/// matching the Increment 27.04 brief.
enum BookendAfadePresetId {
  softHsinInout('soft_hsin_inout', '柔和半正弦书签', 'Soft Hsin In/Out'),
  linearTriInout('linear_tri_inout', '线性三角书签', 'Linear Tri In/Out'),
  musicExpOut('music_exp_out', '音乐指数淡出', 'Music Exp Out'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const BookendAfadePresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<BookendAfadePresetId> catalog = <BookendAfadePresetId>[
    BookendAfadePresetId.softHsinInout,
    BookendAfadePresetId.linearTriInout,
    BookendAfadePresetId.musicExpOut,
    BookendAfadePresetId.reportOnly,
  ];

  /// True when this preset must not emit a fade filter.
  bool get reportsOnly => this == BookendAfadePresetId.reportOnly;

  static BookendAfadePresetId fromId(String id) {
    return BookendAfadePresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'presetId',
        'unknown program bookend afade preset',
      ),
    );
  }
}
