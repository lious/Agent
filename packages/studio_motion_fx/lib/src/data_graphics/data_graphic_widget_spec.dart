/// Immutable data-driven graphic widget specification and built-in presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'data_graphic_anchor.dart';
import 'data_graphic_easing.dart';
import 'data_graphic_exceptions.dart';
import 'data_graphic_format.dart';
import 'data_graphic_json.dart';
import 'data_graphic_kind.dart';
import 'data_graphic_payload.dart';

/// Unified immutable specification for a data-driven motion graphic.
final class DataGraphicWidgetSpec {
  /// Creates a widget specification after applying the documented
  /// guard-rails.
  ///
  /// Exactly one kind-specific payload must be provided and it must
  /// match [kind]. [id], [nameEn], and [nameZh] must be non-empty after
  /// trimming. [startMs] must be `>= 0`, [endMs] must be strictly
  /// greater than [startMs], fade durations must be `>= 0`, and
  /// `fadeInMs + fadeOutMs` must not exceed the widget duration.
  /// [widthNorm] and [heightNorm] must lie in `(0, 1]`. Offsets are
  /// finite (and may push the box outside the safe area; the evaluator
  /// clamps them).
  factory DataGraphicWidgetSpec({
    required String id,
    required DataGraphicWidgetKind kind,
    required String nameEn,
    required String nameZh,
    required DataGraphicAnchor anchor,
    double offsetXNorm = 0.0,
    double offsetYNorm = 0.0,
    required double widthNorm,
    required double heightNorm,
    required int startMs,
    required int endMs,
    int fadeInMs = 0,
    int fadeOutMs = 0,
    DataGraphicEasing easing = DataGraphicEasing.linear,
    DataGraphicFormatRule? formatRule,
    DataGraphicChapterProgressPayload? chapterProgress,
    DataGraphicCountdownPayload? countdown,
    DataGraphicLowerThirdStatPayload? lowerThirdStat,
    DataGraphicLiveMetricPayload? liveMetric,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    requireNonNegativeInt(startMs, 'startMs');
    if (endMs <= startMs) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidDuration,
        'endMs must be > startMs, got startMs=$startMs endMs=$endMs',
      );
    }
    requireNonNegativeInt(fadeInMs, 'fadeInMs');
    requireNonNegativeInt(fadeOutMs, 'fadeOutMs');
    final durationMs = endMs - startMs;
    if (fadeInMs + fadeOutMs > durationMs) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidDuration,
        'fadeInMs + fadeOutMs must be <= endMs - startMs '
        '($fadeInMs + $fadeOutMs > $durationMs)',
      );
    }
    final width = requireRange(widthNorm, 'widthNorm', 0.0, 1.0);
    final height = requireRange(heightNorm, 'heightNorm', 0.0, 1.0);
    if (width <= 0.0 || height <= 0.0) {
      throw const DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'widthNorm and heightNorm must be > 0',
      );
    }
    final ox = canonicalDouble(offsetXNorm, 'offsetXNorm');
    final oy = canonicalDouble(offsetYNorm, 'offsetYNorm');
    _requireMatchingPayload(
      kind: kind,
      chapterProgress: chapterProgress,
      countdown: countdown,
      lowerThirdStat: lowerThirdStat,
      liveMetric: liveMetric,
    );
    return DataGraphicWidgetSpec._(
      id: trimmedId,
      kind: kind,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      anchor: anchor,
      offsetXNorm: ox,
      offsetYNorm: oy,
      widthNorm: width,
      heightNorm: height,
      startMs: startMs,
      endMs: endMs,
      fadeInMs: fadeInMs,
      fadeOutMs: fadeOutMs,
      easing: easing,
      formatRule: formatRule ?? DataGraphicFormatRule.defaults,
      chapterProgress: chapterProgress,
      countdown: countdown,
      lowerThirdStat: lowerThirdStat,
      liveMetric: liveMetric,
    );
  }

  const DataGraphicWidgetSpec._({
    required this.id,
    required this.kind,
    required this.nameEn,
    required this.nameZh,
    required this.anchor,
    required this.offsetXNorm,
    required this.offsetYNorm,
    required this.widthNorm,
    required this.heightNorm,
    required this.startMs,
    required this.endMs,
    required this.fadeInMs,
    required this.fadeOutMs,
    required this.easing,
    required this.formatRule,
    required this.chapterProgress,
    required this.countdown,
    required this.lowerThirdStat,
    required this.liveMetric,
  });

  /// Stable non-empty identifier.
  final String id;

  /// Built-in widget kind.
  final DataGraphicWidgetKind kind;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Safe-area anchor used to place the graphic.
  final DataGraphicAnchor anchor;

  /// Additional normalized X offset applied after the anchor.
  final double offsetXNorm;

  /// Additional normalized Y offset applied after the anchor.
  final double offsetYNorm;

  /// Requested width as a fraction of the canvas, in `(0, 1]`.
  final double widthNorm;

  /// Requested height as a fraction of the canvas, in `(0, 1]`.
  final double heightNorm;

  /// Inclusive start time, in milliseconds. Always `>= 0`.
  final int startMs;

  /// Inclusive end time, in milliseconds. Always `> startMs`.
  final int endMs;

  /// Fade-in duration in milliseconds. Always `>= 0`.
  final int fadeInMs;

  /// Fade-out duration in milliseconds. Always `>= 0`.
  final int fadeOutMs;

  /// Easing applied to content progress (not the opacity envelope).
  final DataGraphicEasing easing;

  /// Numeric / countdown formatting rule.
  final DataGraphicFormatRule formatRule;

  /// Chapter-progress payload, present iff [kind] is
  /// [DataGraphicWidgetKind.chapterProgressBar].
  final DataGraphicChapterProgressPayload? chapterProgress;

  /// Countdown payload, present iff [kind] is
  /// [DataGraphicWidgetKind.countdownTimer].
  final DataGraphicCountdownPayload? countdown;

  /// Lower-third payload, present iff [kind] is
  /// [DataGraphicWidgetKind.lowerThirdStatCard].
  final DataGraphicLowerThirdStatPayload? lowerThirdStat;

  /// Live-metric payload, present iff [kind] is
  /// [DataGraphicWidgetKind.liveMetricCounter].
  final DataGraphicLiveMetricPayload? liveMetric;

  /// Widget duration in milliseconds (`endMs - startMs`).
  int get durationMs => endMs - startMs;

  /// The four built-in presets, in the documented kind order.
  static final List<DataGraphicWidgetSpec> builtInPresets = List.unmodifiable([
    builtInChapterProgressBar,
    builtInCountdownTimer,
    builtInLowerThirdStatCard,
    builtInLiveMetricCounter,
  ]);

  /// Built-in chapter progress bar preset.
  static final DataGraphicWidgetSpec builtInChapterProgressBar =
      chapterProgressBar();

  /// Built-in countdown timer preset (15-second `00:15` clock).
  static final DataGraphicWidgetSpec builtInCountdownTimer = countdownTimer();

  /// Built-in lower-third stat-card preset.
  static final DataGraphicWidgetSpec builtInLowerThirdStatCard =
      lowerThirdStatCard();

  /// Built-in live metric-counter preset.
  static final DataGraphicWidgetSpec builtInLiveMetricCounter =
      liveMetricCounter();

  /// Looks up a built-in preset by stable [id].
  static DataGraphicWidgetSpec byId(String id) {
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    throw DataGraphicException(
      DataGraphicErrorCode.unknownPreset,
      'Unknown data-graphic preset id: $id',
    );
  }

  /// Returns the built-in preset for [kind].
  static DataGraphicWidgetSpec byKind(DataGraphicWidgetKind kind) {
    switch (kind) {
      case DataGraphicWidgetKind.chapterProgressBar:
        return builtInChapterProgressBar;
      case DataGraphicWidgetKind.countdownTimer:
        return builtInCountdownTimer;
      case DataGraphicWidgetKind.lowerThirdStatCard:
        return builtInLowerThirdStatCard;
      case DataGraphicWidgetKind.liveMetricCounter:
        return builtInLiveMetricCounter;
    }
  }

  /// Builds a chapter-progress-bar specification.
  ///
  /// When [chapters] is omitted, four equal contiguous chapters cover
  /// `[[startMs], [endMs]]`.
  static DataGraphicWidgetSpec chapterProgressBar({
    String id = 'chapter_progress_bar',
    String nameEn = 'Chapter Progress Bar',
    String nameZh = '章节进度条',
    DataGraphicAnchor anchor = DataGraphicAnchor.bottomCenter,
    double offsetXNorm = 0.0,
    double offsetYNorm = 0.0,
    double widthNorm = 0.80,
    double heightNorm = 0.06,
    int startMs = 0,
    int endMs = 20000,
    int fadeInMs = 400,
    int fadeOutMs = 400,
    DataGraphicEasing easing = DataGraphicEasing.linear,
    DataGraphicFormatRule? formatRule,
    List<DataGraphicChapterSegment>? chapters,
  }) {
    final resolvedChapters =
        chapters ?? _defaultChapters(startMs: startMs, endMs: endMs);
    return DataGraphicWidgetSpec(
      id: id,
      kind: DataGraphicWidgetKind.chapterProgressBar,
      nameEn: nameEn,
      nameZh: nameZh,
      anchor: anchor,
      offsetXNorm: offsetXNorm,
      offsetYNorm: offsetYNorm,
      widthNorm: widthNorm,
      heightNorm: heightNorm,
      startMs: startMs,
      endMs: endMs,
      fadeInMs: fadeInMs,
      fadeOutMs: fadeOutMs,
      easing: easing,
      formatRule: formatRule,
      chapterProgress: DataGraphicChapterProgressPayload(
        chapters: resolvedChapters,
        rangeStartMs: startMs,
        rangeEndMs: endMs,
      ),
    );
  }

  /// Builds a countdown-timer specification.
  ///
  /// When [initialRemainingMs] is omitted it is derived from
  /// `endMs - startMs`. [ceilingSeconds] defaults to `true` so a
  /// 15-second remainder renders as `00:15` the moment it is entered
  /// and as `00:00` at the end.
  static DataGraphicWidgetSpec countdownTimer({
    String id = 'countdown_timer',
    String nameEn = 'Countdown Timer',
    String nameZh = '倒计时器',
    DataGraphicAnchor anchor = DataGraphicAnchor.topCenter,
    double offsetXNorm = 0.0,
    double offsetYNorm = 0.0,
    double widthNorm = 0.28,
    double heightNorm = 0.10,
    int startMs = 0,
    int endMs = 15000,
    int fadeInMs = 200,
    int fadeOutMs = 200,
    DataGraphicEasing easing = DataGraphicEasing.linear,
    DataGraphicFormatRule? formatRule,
    int? initialRemainingMs,
    bool ceilingSeconds = true,
  }) {
    return DataGraphicWidgetSpec(
      id: id,
      kind: DataGraphicWidgetKind.countdownTimer,
      nameEn: nameEn,
      nameZh: nameZh,
      anchor: anchor,
      offsetXNorm: offsetXNorm,
      offsetYNorm: offsetYNorm,
      widthNorm: widthNorm,
      heightNorm: heightNorm,
      startMs: startMs,
      endMs: endMs,
      fadeInMs: fadeInMs,
      fadeOutMs: fadeOutMs,
      easing: easing,
      formatRule:
          formatRule ??
          DataGraphicFormatRule(
            countdownFormat: DataGraphicCountdownFormat.mmSs,
          ),
      countdown: DataGraphicCountdownPayload(
        initialRemainingMs: initialRemainingMs ?? (endMs - startMs),
        ceilingSeconds: ceilingSeconds,
      ),
    );
  }

  /// Builds a lower-third stat-card specification.
  static DataGraphicWidgetSpec lowerThirdStatCard({
    String id = 'lower_third_stat_card',
    String nameEn = 'Lower-Third Stat Card',
    String nameZh = '底部数据卡片',
    DataGraphicAnchor anchor = DataGraphicAnchor.bottomLeft,
    double offsetXNorm = 0.0,
    double offsetYNorm = 0.0,
    double widthNorm = 0.42,
    double heightNorm = 0.18,
    int startMs = 0,
    int endMs = 8000,
    int fadeInMs = 400,
    int fadeOutMs = 400,
    DataGraphicEasing easing = DataGraphicEasing.easeOut,
    DataGraphicFormatRule? formatRule,
    String title = 'Worldwide Audience',
    String subtitle = 'Live source · 2026',
    String metricLabel = 'Viewers',
    double metricStartValue = 0.0,
    double metricEndValue = 12450.0,
  }) {
    return DataGraphicWidgetSpec(
      id: id,
      kind: DataGraphicWidgetKind.lowerThirdStatCard,
      nameEn: nameEn,
      nameZh: nameZh,
      anchor: anchor,
      offsetXNorm: offsetXNorm,
      offsetYNorm: offsetYNorm,
      widthNorm: widthNorm,
      heightNorm: heightNorm,
      startMs: startMs,
      endMs: endMs,
      fadeInMs: fadeInMs,
      fadeOutMs: fadeOutMs,
      easing: easing,
      formatRule:
          formatRule ??
          DataGraphicFormatRule(useThousandsSeparator: true, fractionDigits: 0),
      lowerThirdStat: DataGraphicLowerThirdStatPayload(
        title: title,
        subtitle: subtitle,
        metricLabel: metricLabel,
        metricStartValue: metricStartValue,
        metricEndValue: metricEndValue,
      ),
    );
  }

  /// Builds a live metric-counter specification.
  static DataGraphicWidgetSpec liveMetricCounter({
    String id = 'live_metric_counter',
    String nameEn = 'Live Metric Counter',
    String nameZh = '滚动数字指标',
    DataGraphicAnchor anchor = DataGraphicAnchor.topRight,
    double offsetXNorm = 0.0,
    double offsetYNorm = 0.0,
    double widthNorm = 0.30,
    double heightNorm = 0.12,
    int startMs = 0,
    int endMs = 10000,
    int fadeInMs = 300,
    int fadeOutMs = 300,
    DataGraphicEasing easing = DataGraphicEasing.easeInOut,
    DataGraphicFormatRule? formatRule,
    String label = 'Engagement',
    double startValue = 0.0,
    double endValue = 98.5,
  }) {
    return DataGraphicWidgetSpec(
      id: id,
      kind: DataGraphicWidgetKind.liveMetricCounter,
      nameEn: nameEn,
      nameZh: nameZh,
      anchor: anchor,
      offsetXNorm: offsetXNorm,
      offsetYNorm: offsetYNorm,
      widthNorm: widthNorm,
      heightNorm: heightNorm,
      startMs: startMs,
      endMs: endMs,
      fadeInMs: fadeInMs,
      fadeOutMs: fadeOutMs,
      easing: easing,
      formatRule:
          formatRule ??
          DataGraphicFormatRule(prefix: '+', suffix: '%', fractionDigits: 1),
      liveMetric: DataGraphicLiveMetricPayload(
        label: label,
        startValue: startValue,
        endValue: endValue,
      ),
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'anchor': anchor.wireKey,
    'easing': easing.wireKey,
    'endMs': endMs,
    'fadeInMs': fadeInMs,
    'fadeOutMs': fadeOutMs,
    'formatRule': formatRule.toJson(),
    'heightNorm': heightNorm,
    'id': id,
    'kind': kind.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'offsetXNorm': offsetXNorm,
    'offsetYNorm': offsetYNorm,
    'payload': _payloadJson(),
    'startMs': startMs,
    'version': 1,
    'widthNorm': widthNorm,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a widget specification.
  factory DataGraphicWidgetSpec.fromJson(Object? json) {
    final map = requireObject(json, 'widgetSpec');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'Unsupported widget-spec version: $version',
      );
    }
    final kind = DataGraphicWidgetKind.parse(
      requireString(requireField(map, 'kind'), 'kind'),
    );
    final startMs = requireInt(requireField(map, 'startMs'), 'startMs');
    final endMs = requireInt(requireField(map, 'endMs'), 'endMs');
    final payloadJson = requireField(map, 'payload');
    return DataGraphicWidgetSpec(
      id: requireString(requireField(map, 'id'), 'id'),
      kind: kind,
      nameEn: requireString(requireField(map, 'nameEn'), 'nameEn'),
      nameZh: requireString(requireField(map, 'nameZh'), 'nameZh'),
      anchor: DataGraphicAnchor.parse(
        requireString(requireField(map, 'anchor'), 'anchor'),
      ),
      offsetXNorm: requireFinite(
        requireField(map, 'offsetXNorm'),
        'offsetXNorm',
      ),
      offsetYNorm: requireFinite(
        requireField(map, 'offsetYNorm'),
        'offsetYNorm',
      ),
      widthNorm: requireFinite(requireField(map, 'widthNorm'), 'widthNorm'),
      heightNorm: requireFinite(requireField(map, 'heightNorm'), 'heightNorm'),
      startMs: startMs,
      endMs: endMs,
      fadeInMs: requireInt(requireField(map, 'fadeInMs'), 'fadeInMs'),
      fadeOutMs: requireInt(requireField(map, 'fadeOutMs'), 'fadeOutMs'),
      easing: DataGraphicEasing.parse(
        requireString(requireField(map, 'easing'), 'easing'),
      ),
      formatRule: DataGraphicFormatRule.fromJson(
        requireField(map, 'formatRule'),
      ),
      chapterProgress: kind == DataGraphicWidgetKind.chapterProgressBar
          ? DataGraphicChapterProgressPayload.fromJson(
              payloadJson,
              rangeStartMs: startMs,
              rangeEndMs: endMs,
            )
          : null,
      countdown: kind == DataGraphicWidgetKind.countdownTimer
          ? DataGraphicCountdownPayload.fromJson(payloadJson)
          : null,
      lowerThirdStat: kind == DataGraphicWidgetKind.lowerThirdStatCard
          ? DataGraphicLowerThirdStatPayload.fromJson(payloadJson)
          : null,
      liveMetric: kind == DataGraphicWidgetKind.liveMetricCounter
          ? DataGraphicLiveMetricPayload.fromJson(payloadJson)
          : null,
    );
  }

  Map<String, dynamic> _payloadJson() {
    switch (kind) {
      case DataGraphicWidgetKind.chapterProgressBar:
        return chapterProgress!.toJson();
      case DataGraphicWidgetKind.countdownTimer:
        return countdown!.toJson();
      case DataGraphicWidgetKind.lowerThirdStatCard:
        return lowerThirdStat!.toJson();
      case DataGraphicWidgetKind.liveMetricCounter:
        return liveMetric!.toJson();
    }
  }

  static void _requireMatchingPayload({
    required DataGraphicWidgetKind kind,
    required DataGraphicChapterProgressPayload? chapterProgress,
    required DataGraphicCountdownPayload? countdown,
    required DataGraphicLowerThirdStatPayload? lowerThirdStat,
    required DataGraphicLiveMetricPayload? liveMetric,
  }) {
    final present = <DataGraphicWidgetKind>[
      if (chapterProgress != null) DataGraphicWidgetKind.chapterProgressBar,
      if (countdown != null) DataGraphicWidgetKind.countdownTimer,
      if (lowerThirdStat != null) DataGraphicWidgetKind.lowerThirdStatCard,
      if (liveMetric != null) DataGraphicWidgetKind.liveMetricCounter,
    ];
    if (present.length != 1 || present.single != kind) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidPayload,
        'kind ${kind.id} requires its matching payload and no other',
      );
    }
  }

  static List<DataGraphicChapterSegment> _defaultChapters({
    required int startMs,
    required int endMs,
  }) {
    final duration = endMs - startMs;
    if (duration <= 0) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidDuration,
        'endMs must be > startMs, got startMs=$startMs endMs=$endMs',
      );
    }
    const titles = <(String, String)>[
      ('ch1', 'Intro'),
      ('ch2', 'Setup'),
      ('ch3', 'Payoff'),
      ('ch4', 'Outro'),
    ];
    int edge(int index) => startMs + (duration * index) ~/ 4;
    return [
      for (var i = 0; i < titles.length; i++)
        DataGraphicChapterSegment(
          id: titles[i].$1,
          title: titles[i].$2,
          startMs: edge(i),
          endMs: edge(i + 1),
        ),
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicWidgetSpec &&
      other.id == id &&
      other.kind == kind &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.anchor == anchor &&
      other.offsetXNorm == offsetXNorm &&
      other.offsetYNorm == offsetYNorm &&
      other.widthNorm == widthNorm &&
      other.heightNorm == heightNorm &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.fadeInMs == fadeInMs &&
      other.fadeOutMs == fadeOutMs &&
      other.easing == easing &&
      other.formatRule == formatRule &&
      other.chapterProgress == chapterProgress &&
      other.countdown == countdown &&
      other.lowerThirdStat == lowerThirdStat &&
      other.liveMetric == liveMetric;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    nameEn,
    nameZh,
    anchor,
    offsetXNorm,
    offsetYNorm,
    widthNorm,
    heightNorm,
    startMs,
    endMs,
    fadeInMs,
    fadeOutMs,
    easing,
    formatRule,
    chapterProgress,
    countdown,
    lowerThirdStat,
    liveMetric,
  );

  @override
  String toString() =>
      'DataGraphicWidgetSpec($id, ${kind.id}, $startMs..$endMs)';
}
