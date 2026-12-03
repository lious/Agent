/// Built-in data-driven motion-graphic kinds.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'data_graphic_exceptions.dart';

/// Identifiers for the four built-in data-driven graphic widgets.
///
/// Stable wire ids are snake_case (`chapter_progress_bar`, …).
enum DataGraphicWidgetKind {
  /// Chapter progress bar / 章节进度条.
  chapterProgressBar,

  /// Countdown timer / 倒计时器.
  countdownTimer,

  /// Lower-third stat card / 底部数据卡片.
  lowerThirdStatCard,

  /// Live metric counter / 滚动数字指标.
  liveMetricCounter;

  /// Stable wire id, for example `chapter_progress_bar`.
  String get id => dataGraphicWidgetKindId(this);

  /// Parses a stable wire id. Unknown or empty values are rejected.
  static DataGraphicWidgetKind parse(String raw, {String name = 'kind'}) {
    return dataGraphicWidgetKindFromId(raw, name: name);
  }
}

/// Stable wire id for [kind].
String dataGraphicWidgetKindId(DataGraphicWidgetKind kind) => switch (kind) {
  DataGraphicWidgetKind.chapterProgressBar => 'chapter_progress_bar',
  DataGraphicWidgetKind.countdownTimer => 'countdown_timer',
  DataGraphicWidgetKind.lowerThirdStatCard => 'lower_third_stat_card',
  DataGraphicWidgetKind.liveMetricCounter => 'live_metric_counter',
};

/// Parses a [DataGraphicWidgetKind] from its stable wire id.
DataGraphicWidgetKind dataGraphicWidgetKindFromId(
  String id, {
  String name = 'kind',
}) {
  switch (id) {
    case 'chapter_progress_bar':
    case 'chapterProgressBar':
      return DataGraphicWidgetKind.chapterProgressBar;
    case 'countdown_timer':
    case 'countdownTimer':
      return DataGraphicWidgetKind.countdownTimer;
    case 'lower_third_stat_card':
    case 'lowerThirdStatCard':
      return DataGraphicWidgetKind.lowerThirdStatCard;
    case 'live_metric_counter':
    case 'liveMetricCounter':
      return DataGraphicWidgetKind.liveMetricCounter;
    default:
      throw DataGraphicException(
        DataGraphicErrorCode.unknownKind,
        'Unknown $name: $id',
      );
  }
}
