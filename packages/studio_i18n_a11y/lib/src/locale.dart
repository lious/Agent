/// Supported UI locales and chrome text direction. Timeline time still
/// advances on a logical LTR axis so media time is unambiguous.
library;

enum StudioUiLocale { en, zhHans, ja, es, ar }

enum StudioTextDirection { ltr, rtl }

extension StudioUiLocaleApi on StudioUiLocale {
  String get bcp47 => switch (this) {
    StudioUiLocale.en => 'en',
    StudioUiLocale.zhHans => 'zh-Hans',
    StudioUiLocale.ja => 'ja',
    StudioUiLocale.es => 'es',
    StudioUiLocale.ar => 'ar',
  };

  bool get isRtl => this == StudioUiLocale.ar;

  static StudioUiLocale fromBcp47(String tag) {
    return StudioUiLocale.values.firstWhere(
      (item) => item.bcp47 == tag,
      orElse: () => StudioUiLocale.en,
    );
  }
}

final class DirectionPolicy {
  const DirectionPolicy();

  /// Chrome (panels, padding, alignment) follows the locale, or a QA
  /// RTL preview toggle.
  StudioTextDirection chromeDirection({
    required StudioUiLocale locale,
    bool forceRtlPreview = false,
  }) {
    if (forceRtlPreview || locale.isRtl) return StudioTextDirection.rtl;
    return StudioTextDirection.ltr;
  }

  /// Playback time always increases toward the media end. The time
  /// axis is not mirrored with chrome.
  StudioTextDirection get timelineTimeAxis => StudioTextDirection.ltr;

  bool get playbackProgressesForward => true;
}
