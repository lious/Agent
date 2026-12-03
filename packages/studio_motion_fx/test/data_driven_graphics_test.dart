import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void expectCode(DataGraphicErrorCode code, void Function() body) {
  expect(
    body,
    throwsA(
      isA<DataGraphicException>().having((error) => error.code, 'code', code),
    ),
  );
}

void expectNear(double actual, double expected, {double eps = 1e-9}) {
  expect(
    (actual - expected).abs(),
    lessThan(eps),
    reason: 'expected $expected, got $actual',
  );
}

void expectCanonicalRoundTripSpec(DataGraphicWidgetSpec spec) {
  final encoded = spec.toCanonicalJson();
  final restored = DataGraphicWidgetSpec.fromJson(jsonDecode(encoded));
  expect(restored.toCanonicalJson(), encoded);
  expect(restored, spec);
}

void expectCanonicalRoundTripFrame(DataGraphicFrameState state) {
  final encoded = state.toCanonicalJson();
  final restored = DataGraphicFrameState.fromJson(jsonDecode(encoded));
  expect(restored.toCanonicalJson(), encoded);
  expect(restored, state);
}

DataGraphicFrameState evaluate(
  DataGraphicWidgetSpec spec, {
  required int timeMs,
  DataGraphicAspectRatio aspectRatio = DataGraphicAspectRatio.landscape16x9,
  int? canvasWidthPx,
  int? canvasHeightPx,
}) {
  return const DataGraphicEvaluator().evaluate(
    spec: spec,
    timeMs: timeMs,
    aspectRatio: aspectRatio,
    canvasWidthPx: canvasWidthPx,
    canvasHeightPx: canvasHeightPx,
  );
}

void expectPixelCorrespondence(DataGraphicFrameState state) {
  final expected = state.normRect.toPixelRect(
    state.canvasWidthPx,
    state.canvasHeightPx,
  );
  expect(state.pixelRect, expected);
  expectNear(state.pixelRect.left / state.canvasWidthPx, state.normRect.left);
  expectNear(state.pixelRect.top / state.canvasHeightPx, state.normRect.top);
  expectNear(state.pixelRect.width / state.canvasWidthPx, state.normRect.width);
  expectNear(
    state.pixelRect.height / state.canvasHeightPx,
    state.normRect.height,
  );
}

void main() {
  group('built-in DataGraphicWidgetSpec presets', () {
    test('four unique ids, kinds, and bilingual names', () {
      final presets = DataGraphicWidgetSpec.builtInPresets;
      expect(presets, hasLength(4));
      expect(presets.map((spec) => spec.id).toSet(), {
        'chapter_progress_bar',
        'countdown_timer',
        'lower_third_stat_card',
        'live_metric_counter',
      });
      expect(presets.map((spec) => spec.kind).toSet(), {
        DataGraphicWidgetKind.chapterProgressBar,
        DataGraphicWidgetKind.countdownTimer,
        DataGraphicWidgetKind.lowerThirdStatCard,
        DataGraphicWidgetKind.liveMetricCounter,
      });

      final chapter = DataGraphicWidgetSpec.builtInChapterProgressBar;
      expect(chapter.nameEn, 'Chapter Progress Bar');
      expect(chapter.nameZh, '章节进度条');
      expect(chapter.anchor, DataGraphicAnchor.bottomCenter);
      expect(chapter.chapterProgress!.chapters, hasLength(4));
      expect(chapter.startMs, 0);
      expect(chapter.endMs, 20000);

      final countdown = DataGraphicWidgetSpec.builtInCountdownTimer;
      expect(countdown.nameEn, 'Countdown Timer');
      expect(countdown.nameZh, '倒计时器');
      expect(countdown.endMs - countdown.startMs, 15000);
      expect(countdown.countdown!.initialRemainingMs, 15000);
      expect(countdown.countdown!.ceilingSeconds, isTrue);

      final card = DataGraphicWidgetSpec.builtInLowerThirdStatCard;
      expect(card.nameEn, 'Lower-Third Stat Card');
      expect(card.nameZh, '底部数据卡片');
      expect(card.lowerThirdStat!.title, isNotEmpty);
      expect(card.lowerThirdStat!.metricLabel, isNotEmpty);

      final counter = DataGraphicWidgetSpec.builtInLiveMetricCounter;
      expect(counter.nameEn, 'Live Metric Counter');
      expect(counter.nameZh, '滚动数字指标');
      expect(counter.liveMetric!.label, isNotEmpty);

      expect(
        DataGraphicWidgetSpec.byId('countdown_timer'),
        DataGraphicWidgetSpec.builtInCountdownTimer,
      );
      expect(
        DataGraphicWidgetSpec.byKind(DataGraphicWidgetKind.liveMetricCounter),
        DataGraphicWidgetSpec.builtInLiveMetricCounter,
      );
      expectCode(
        DataGraphicErrorCode.unknownPreset,
        () => DataGraphicWidgetSpec.byId('not_a_preset'),
      );
    });

    test(
      'rejects invalid durations, fades, empty ids, and non-finite numbers',
      () {
        expectCode(
          DataGraphicErrorCode.invalidField,
          () => DataGraphicWidgetSpec.countdownTimer(id: '  '),
        );
        expectCode(
          DataGraphicErrorCode.invalidField,
          () => DataGraphicWidgetSpec.countdownTimer(nameEn: ''),
        );
        expectCode(
          DataGraphicErrorCode.invalidField,
          () => DataGraphicWidgetSpec.countdownTimer(nameZh: '   '),
        );
        expectCode(
          DataGraphicErrorCode.invalidDuration,
          () => DataGraphicWidgetSpec.countdownTimer(startMs: -1),
        );
        expectCode(
          DataGraphicErrorCode.invalidDuration,
          () =>
              DataGraphicWidgetSpec.countdownTimer(startMs: 1000, endMs: 1000),
        );
        expectCode(
          DataGraphicErrorCode.invalidDuration,
          () => DataGraphicWidgetSpec.countdownTimer(
            startMs: 0,
            endMs: 1000,
            fadeInMs: 600,
            fadeOutMs: 500,
          ),
        );
        expectCode(
          DataGraphicErrorCode.invalidDuration,
          () => DataGraphicWidgetSpec.countdownTimer(fadeInMs: -1),
        );
        expectCode(
          DataGraphicErrorCode.invalidField,
          () => DataGraphicWidgetSpec.countdownTimer(widthNorm: 0.0),
        );
        expectCode(
          DataGraphicErrorCode.invalidField,
          () => DataGraphicWidgetSpec.countdownTimer(heightNorm: 1.5),
        );
        expectCode(
          DataGraphicErrorCode.invalidField,
          () => DataGraphicWidgetSpec.countdownTimer(offsetXNorm: double.nan),
        );
        expectCode(
          DataGraphicErrorCode.invalidField,
          () => DataGraphicWidgetSpec.liveMetricCounter(
            startValue: double.infinity,
          ),
        );
        expectCode(
          DataGraphicErrorCode.invalidField,
          () => DataGraphicWidgetSpec.lowerThirdStatCard(
            metricEndValue: double.negativeInfinity,
          ),
        );
        expectCode(
          DataGraphicErrorCode.invalidField,
          () => DataGraphicFormatRule(fractionDigits: 7),
        );
        expectCode(
          DataGraphicErrorCode.invalidPayload,
          () => DataGraphicWidgetSpec.chapterProgressBar(
            chapters: [
              DataGraphicChapterSegment(
                id: 'only',
                title: 'Only',
                startMs: 0,
                endMs: 1000,
              ),
            ],
          ),
        );
      },
    );

    test('built-in specs survive canonical JSON round-trip byte for byte', () {
      for (final spec in DataGraphicWidgetSpec.builtInPresets) {
        expectCanonicalRoundTripSpec(spec);
        expect(spec.toCanonicalJson(), spec.toCanonicalJson());
      }
    });
  });

  group('chapter_progress_bar evaluation', () {
    test('default four chapters resolve titles and progress at each time', () {
      final spec = DataGraphicWidgetSpec.chapterProgressBar(
        fadeInMs: 0,
        fadeOutMs: 0,
      );
      final chapters = spec.chapterProgress!.chapters;
      expect(chapters.map((chapter) => chapter.title).toList(), [
        'Intro',
        'Setup',
        'Payoff',
        'Outro',
      ]);
      expect(chapters.first.startMs, 0);
      expect(chapters.last.endMs, 20000);
      expect(chapters[0].endMs, chapters[1].startMs);

      final before = evaluate(spec, timeMs: -1);
      expect(before.isActive, isFalse);
      expect(before.normalizedProgress, 0.0);
      expect(before.activeChapterId, 'ch1');
      expect(before.activeChapterIndex, 0);
      expect(before.activeChapterTitle, 'Intro');
      expect(before.activeChapterProgress, 0.0);

      final introStart = evaluate(spec, timeMs: 0);
      expect(introStart.isActive, isTrue);
      expect(introStart.normalizedProgress, 0.0);
      expect(introStart.activeChapterTitle, 'Intro');
      expect(introStart.activeChapterProgress, 0.0);

      final introMid = evaluate(spec, timeMs: 2500);
      expect(introMid.activeChapterId, 'ch1');
      expect(introMid.activeChapterTitle, 'Intro');
      expectNear(introMid.activeChapterProgress!, 0.5);
      expectNear(introMid.normalizedProgress, 2500 / 20000);

      // Half-open boundary: 5000 belongs to the next chapter.
      final setupStart = evaluate(spec, timeMs: 5000);
      expect(setupStart.activeChapterId, 'ch2');
      expect(setupStart.activeChapterTitle, 'Setup');
      expect(setupStart.activeChapterIndex, 1);
      expect(setupStart.activeChapterProgress, 0.0);
      expectNear(setupStart.normalizedProgress, 0.25);

      final payoff = evaluate(spec, timeMs: 12500);
      expect(payoff.activeChapterTitle, 'Payoff');
      expectNear(payoff.activeChapterProgress!, 0.5);
      expectNear(payoff.normalizedProgress, 0.625);

      final lastTick = evaluate(spec, timeMs: 20000);
      expect(lastTick.isActive, isTrue);
      expect(lastTick.normalizedProgress, 1.0);
      expect(lastTick.activeChapterId, 'ch4');
      expect(lastTick.activeChapterTitle, 'Outro');
      expect(lastTick.activeChapterProgress, 1.0);

      final after = evaluate(spec, timeMs: 20001);
      expect(after.isActive, isFalse);
      expect(after.normalizedProgress, 1.0);
      expect(after.activeChapterTitle, 'Outro');
      expect(after.activeChapterProgress, 1.0);
    });
  });

  group('countdown_timer evaluation', () {
    test(
      '15-second clock shows 00:15 at start, decrements, and 00:00 at end',
      () {
        final spec = DataGraphicWidgetSpec.countdownTimer(
          fadeInMs: 0,
          fadeOutMs: 0,
        );
        final start = evaluate(spec, timeMs: 0);
        expect(start.isActive, isTrue);
        expect(start.remainingMs, 15000);
        expect(start.formattedCountdown, '00:15');

        // 1 ms later still sits in the 15-second remainder bucket.
        expect(evaluate(spec, timeMs: 1).formattedCountdown, '00:15');

        // Just after leaving the 15-second remainder (14000 ms left).
        final fourteen = evaluate(spec, timeMs: 1000);
        expect(fourteen.remainingMs, 14000);
        expect(fourteen.formattedCountdown, '00:14');

        final mid = evaluate(spec, timeMs: 7500);
        expect(mid.remainingMs, 7500);
        expect(mid.formattedCountdown, '00:08'); // ceil(7.5s) = 8

        final one = evaluate(spec, timeMs: 14000);
        expect(one.remainingMs, 1000);
        expect(one.formattedCountdown, '00:01');

        final almost = evaluate(spec, timeMs: 14999);
        expect(almost.remainingMs, 1);
        expect(almost.formattedCountdown, '00:01');

        final end = evaluate(spec, timeMs: 15000);
        expect(end.isActive, isTrue);
        expect(end.remainingMs, 0);
        expect(end.formattedCountdown, '00:00');

        final after = evaluate(spec, timeMs: 16000);
        expect(after.isActive, isFalse);
        expect(after.remainingMs, 0);
        expect(after.formattedCountdown, '00:00');
      },
    );

    test('hhMmSs and mmSsTenth formats, plus floor rounding', () {
      final hours = DataGraphicWidgetSpec.countdownTimer(
        startMs: 0,
        endMs: 3725000,
        fadeInMs: 0,
        fadeOutMs: 0,
        formatRule: DataGraphicFormatRule(
          countdownFormat: DataGraphicCountdownFormat.hhMmSs,
        ),
        initialRemainingMs: 3725000,
      );
      expect(evaluate(hours, timeMs: 0).formattedCountdown, '01:02:05');
      expect(evaluate(hours, timeMs: 5000).formattedCountdown, '01:02:00');
      expect(evaluate(hours, timeMs: 3725000).formattedCountdown, '00:00:00');

      final tenths = DataGraphicWidgetSpec.countdownTimer(
        startMs: 0,
        endMs: 15400,
        fadeInMs: 0,
        fadeOutMs: 0,
        formatRule: DataGraphicFormatRule(
          countdownFormat: DataGraphicCountdownFormat.mmSsTenth,
        ),
        initialRemainingMs: 15400,
      );
      expect(evaluate(tenths, timeMs: 0).formattedCountdown, '00:15.4');
      expect(evaluate(tenths, timeMs: 400).formattedCountdown, '00:15.0');
      expect(evaluate(tenths, timeMs: 401).formattedCountdown, '00:15.0');
      expect(evaluate(tenths, timeMs: 500).formattedCountdown, '00:14.9');
      expect(evaluate(tenths, timeMs: 15400).formattedCountdown, '00:00.0');

      final floored = DataGraphicWidgetSpec.countdownTimer(
        fadeInMs: 0,
        fadeOutMs: 0,
        ceilingSeconds: false,
      );
      expect(evaluate(floored, timeMs: 0).formattedCountdown, '00:15');
      expect(evaluate(floored, timeMs: 1).formattedCountdown, '00:14');
      expect(evaluate(floored, timeMs: 7500).formattedCountdown, '00:07');
      expect(evaluate(floored, timeMs: 15000).formattedCountdown, '00:00');
    });
  });

  group('lower_third_stat_card and live_metric_counter', () {
    test('linear vs easeOut / easeInOut rolling numbers and formatting', () {
      const start = 0.0;
      const end = 12450.0;
      final linear = DataGraphicWidgetSpec.lowerThirdStatCard(
        startMs: 0,
        endMs: 1000,
        fadeInMs: 0,
        fadeOutMs: 0,
        easing: DataGraphicEasing.linear,
        metricStartValue: start,
        metricEndValue: end,
        formatRule: DataGraphicFormatRule(
          useThousandsSeparator: true,
          fractionDigits: 0,
        ),
      );
      final easeOut = DataGraphicWidgetSpec.lowerThirdStatCard(
        startMs: 0,
        endMs: 1000,
        fadeInMs: 0,
        fadeOutMs: 0,
        easing: DataGraphicEasing.easeOut,
        metricStartValue: start,
        metricEndValue: end,
        formatRule: DataGraphicFormatRule(
          useThousandsSeparator: true,
          fractionDigits: 0,
        ),
      );

      final linearMid = evaluate(linear, timeMs: 500);
      final easeOutMid = evaluate(easeOut, timeMs: 500);
      expectNear(linearMid.normalizedProgress, 0.5);
      expectNear(linearMid.easedProgress, 0.5);
      expectNear(linearMid.currentNumericValue!, 6225.0);
      expect(linearMid.formattedMetric, '6,225');
      expect(linearMid.title, 'Worldwide Audience');
      expect(linearMid.subtitle, 'Live source · 2026');
      expect(linearMid.metricLabel, 'Viewers');

      // easeOut(0.5) = 1 - 0.5^2 = 0.75
      expectNear(easeOutMid.easedProgress, 0.75);
      expectNear(easeOutMid.currentNumericValue!, 9337.5);
      expect(easeOutMid.formattedMetric, '9,338'); // 0 fraction digits
      expect(
        easeOutMid.currentNumericValue! > linearMid.currentNumericValue!,
        isTrue,
      );

      final easeInOut = DataGraphicWidgetSpec.liveMetricCounter(
        startMs: 0,
        endMs: 1000,
        fadeInMs: 0,
        fadeOutMs: 0,
        easing: DataGraphicEasing.easeInOut,
        startValue: 0.0,
        endValue: 98.5,
        formatRule: DataGraphicFormatRule(
          prefix: '+',
          suffix: '%',
          fractionDigits: 1,
        ),
      );
      final early = evaluate(easeInOut, timeMs: 250);
      expectNear(early.normalizedProgress, 0.25);
      // easeInOut(0.25) = 2 * 0.25^2 = 0.125
      expectNear(early.easedProgress, 0.125);
      expectNear(early.currentNumericValue!, 98.5 * 0.125);
      expect(early.formattedMetric, '+12.3%');
      expect(early.label, 'Engagement');

      final mid = evaluate(easeInOut, timeMs: 500);
      expectNear(mid.easedProgress, 0.5);
      expect(mid.formattedMetric, '+49.3%');

      final endFrame = evaluate(easeInOut, timeMs: 1000);
      expect(endFrame.formattedMetric, '+98.5%');
      expectNear(endFrame.currentNumericValue!, 98.5);
    });

    test(
      'thousands, decimals, prefixes, suffixes, compact, and reverse counts',
      () {
        final dollars = DataGraphicFormatRule(
          useThousandsSeparator: true,
          fractionDigits: 0,
          prefix: r'$',
        );
        expect(dollars.formatNumber(12450), r'$12,450');
        expect(dollars.formatNumber(-12450), r'$-12,450');
        expect(dollars.formatNumber(-0.0), r'$0');

        final percent = DataGraphicFormatRule(
          prefix: '+',
          suffix: '%',
          fractionDigits: 1,
        );
        expect(percent.formatNumber(98.5), '+98.5%');
        expect(percent.formatNumber(-12.25), '-12.3%');
        expect(percent.formatNumber(0.0), '+0.0%');

        final compact = DataGraphicFormatRule(
          useCompactAbbreviation: true,
          fractionDigits: 1,
          prefix: r'$',
        );
        expect(compact.formatNumber(12500), r'$12.5K');
        expect(compact.formatNumber(1500000), r'$1.5M');
        expect(compact.formatNumber(2000000000), r'$2.0B');

        final fps = DataGraphicFormatRule(suffix: ' FPS', fractionDigits: 0);
        expect(fps.formatNumber(60), '60 FPS');

        final reverse = DataGraphicWidgetSpec.liveMetricCounter(
          startMs: 0,
          endMs: 1000,
          fadeInMs: 0,
          fadeOutMs: 0,
          easing: DataGraphicEasing.linear,
          startValue: 100.0,
          endValue: 40.0,
          formatRule: DataGraphicFormatRule(fractionDigits: 0, suffix: '%'),
        );
        expect(evaluate(reverse, timeMs: 0).formattedMetric, '100%');
        expect(evaluate(reverse, timeMs: 500).currentNumericValue, 70.0);
        expect(evaluate(reverse, timeMs: 500).formattedMetric, '70%');
        expect(evaluate(reverse, timeMs: 1000).formattedMetric, '40%');
      },
    );
  });

  group('opacity envelope', () {
    test('outside the window is inactive at opacity 0', () {
      final spec = DataGraphicWidgetSpec.countdownTimer(
        startMs: 1000,
        endMs: 5000,
        fadeInMs: 400,
        fadeOutMs: 400,
        initialRemainingMs: 4000,
      );
      final before = evaluate(spec, timeMs: 999);
      expect(before.isActive, isFalse);
      expect(before.opacity, 0.0);
      expect(before.normalizedProgress, 0.0);
      expect(before.easedProgress, 0.0);

      final after = evaluate(spec, timeMs: 5001);
      expect(after.isActive, isFalse);
      expect(after.opacity, 0.0);
      expect(after.normalizedProgress, 1.0);
      expect(after.easedProgress, 1.0);
    });

    test('fades in, holds at 1.0, then fades out; zero fades stay at 1.0', () {
      final spec = DataGraphicWidgetSpec.liveMetricCounter(
        startMs: 0,
        endMs: 1000,
        fadeInMs: 200,
        fadeOutMs: 200,
        easing: DataGraphicEasing.linear,
      );
      expect(evaluate(spec, timeMs: 0).opacity, 0.0);
      expect(evaluate(spec, timeMs: 0).isActive, isTrue);
      expectNear(evaluate(spec, timeMs: 50).opacity, 0.25);
      expectNear(evaluate(spec, timeMs: 100).opacity, 0.5);
      expect(evaluate(spec, timeMs: 200).opacity, 1.0);
      expect(evaluate(spec, timeMs: 500).opacity, 1.0);
      expect(evaluate(spec, timeMs: 800).opacity, 1.0);
      expectNear(evaluate(spec, timeMs: 900).opacity, 0.5);
      expectNear(evaluate(spec, timeMs: 950).opacity, 0.25);
      expect(evaluate(spec, timeMs: 1000).opacity, 0.0);
      expect(evaluate(spec, timeMs: 1000).isActive, isTrue);

      // Mid-window opacity is strictly greater than enter / exit ramps.
      expect(evaluate(spec, timeMs: 100).opacity < 1.0, isTrue);
      expect(evaluate(spec, timeMs: 900).opacity < 1.0, isTrue);

      final instant = DataGraphicWidgetSpec.countdownTimer(
        startMs: 0,
        endMs: 1000,
        fadeInMs: 0,
        fadeOutMs: 0,
        initialRemainingMs: 1000,
      );
      expect(evaluate(instant, timeMs: 0).opacity, 1.0);
      expect(evaluate(instant, timeMs: 500).opacity, 1.0);
      expect(evaluate(instant, timeMs: 1000).opacity, 1.0);
      expect(evaluate(instant, timeMs: -1).opacity, 0.0);
      expect(evaluate(instant, timeMs: 1001).opacity, 0.0);
    });
  });

  group('16:9 / 9:16 / 1:1 safe-area clamping', () {
    test('default placement stays inside each aspect and maps to pixels', () {
      final bar = DataGraphicWidgetSpec.chapterProgressBar(
        fadeInMs: 0,
        fadeOutMs: 0,
      );
      for (final aspect in DataGraphicAspectRatio.values) {
        final state = evaluate(bar, timeMs: 10000, aspectRatio: aspect);
        expect(state.clampedToSafeArea, isFalse, reason: aspect.id);
        expect(state.normRect.isInside(state.safeArea.asNormRect), isTrue);
        expect(state.canvasWidthPx, aspect.defaultWidthPx);
        expect(state.canvasHeightPx, aspect.defaultHeightPx);
        expectPixelCorrespondence(state);
      }

      expect(
        DataGraphicAspectRatio.landscape16x9.safeArea.asNormRect,
        DataGraphicNormRect(left: 0.05, top: 0.05, width: 0.90, height: 0.90),
      );
      expect(
        DataGraphicAspectRatio.portrait9x16.safeArea.asNormRect,
        DataGraphicNormRect(left: 0.08, top: 0.12, width: 0.84, height: 0.68),
      );
      expect(
        DataGraphicAspectRatio.square1x1.safeArea.asNormRect,
        DataGraphicNormRect(left: 0.08, top: 0.08, width: 0.84, height: 0.84),
      );
    });

    test('out-of-range offsets are clamped and flagged on every aspect', () {
      final runaway = DataGraphicWidgetSpec.countdownTimer(
        anchor: DataGraphicAnchor.topLeft,
        offsetXNorm: -0.5,
        offsetYNorm: -0.5,
        widthNorm: 0.20,
        heightNorm: 0.10,
        fadeInMs: 0,
        fadeOutMs: 0,
      );

      final landscape = evaluate(
        runaway,
        timeMs: 0,
        aspectRatio: DataGraphicAspectRatio.landscape16x9,
      );
      expect(landscape.clampedToSafeArea, isTrue);
      expect(landscape.normRect.left, 0.05);
      expect(landscape.normRect.top, 0.05);
      expect(landscape.normRect.width, 0.20);
      expect(landscape.normRect.height, 0.10);
      expectPixelCorrespondence(landscape);
      expect(landscape.pixelRect.left, 0.05 * 1920);
      expect(landscape.pixelRect.top, 0.05 * 1080);

      final portrait = evaluate(
        runaway,
        timeMs: 0,
        aspectRatio: DataGraphicAspectRatio.portrait9x16,
      );
      expect(portrait.clampedToSafeArea, isTrue);
      expect(portrait.normRect.left, 0.08);
      expect(portrait.normRect.top, 0.12);
      expectPixelCorrespondence(portrait);
      expect(portrait.pixelRect.left, 0.08 * 1080);
      expect(portrait.pixelRect.top, 0.12 * 1920);

      final square = evaluate(
        runaway,
        timeMs: 0,
        aspectRatio: DataGraphicAspectRatio.square1x1,
        canvasWidthPx: 2160,
        canvasHeightPx: 2160,
      );
      expect(square.clampedToSafeArea, isTrue);
      expect(square.normRect.left, 0.08);
      expect(square.normRect.top, 0.08);
      expect(square.canvasWidthPx, 2160);
      expectPixelCorrespondence(square);
      expect(square.pixelRect.left, 0.08 * 2160);
    });

    test('oversized boxes shrink to the safe rectangle', () {
      final huge = DataGraphicWidgetSpec.liveMetricCounter(
        anchor: DataGraphicAnchor.center,
        widthNorm: 1.0,
        heightNorm: 1.0,
        fadeInMs: 0,
        fadeOutMs: 0,
      );
      final state = evaluate(
        huge,
        timeMs: 0,
        aspectRatio: DataGraphicAspectRatio.portrait9x16,
      );
      expect(state.clampedToSafeArea, isTrue);
      expect(state.normRect, state.safeArea.asNormRect);
      expectPixelCorrespondence(state);
    });
  });

  group('DataGraphicFrameState canonical JSON', () {
    test('every kind re-encodes identically after fromJson', () {
      const evaluator = DataGraphicEvaluator();
      final samples = <DataGraphicFrameState>[
        for (final spec in DataGraphicWidgetSpec.builtInPresets)
          for (final aspect in DataGraphicAspectRatio.values)
            evaluator.evaluate(
              spec: spec,
              timeMs: spec.startMs + spec.durationMs ~/ 3,
              aspectRatio: aspect,
            ),
        evaluator.evaluate(
          spec: DataGraphicWidgetSpec.builtInCountdownTimer,
          timeMs: -50,
          aspectRatio: DataGraphicAspectRatio.landscape16x9,
        ),
        evaluator.evaluate(
          spec: DataGraphicWidgetSpec.builtInLiveMetricCounter,
          timeMs: 999999,
          aspectRatio: DataGraphicAspectRatio.square1x1,
        ),
      ];
      for (final state in samples) {
        expectCanonicalRoundTripFrame(state);
      }
    });

    test('identical inputs produce byte-identical encodings twice', () {
      final spec = DataGraphicWidgetSpec.builtInLowerThirdStatCard;
      final first = evaluate(
        spec,
        timeMs: 2400,
        aspectRatio: DataGraphicAspectRatio.portrait9x16,
      );
      final second = evaluate(
        spec,
        timeMs: 2400,
        aspectRatio: DataGraphicAspectRatio.portrait9x16,
      );
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expect(first, second);
    });
  });

  group('easing and fold-zero helpers', () {
    test('easing curves pin endpoints and differ in the interior', () {
      for (final easing in DataGraphicEasing.values) {
        expect(easing.transform(0.0), 0.0);
        expect(easing.transform(1.0), 1.0);
        expect(easing.transform(-0.0), 0.0);
        expect(easing.transform(-1.0), 0.0);
        expect(easing.transform(2.0), 1.0);
      }
      expect(DataGraphicEasing.linear.transform(0.5), 0.5);
      expect(DataGraphicEasing.easeIn.transform(0.5), 0.25);
      expect(DataGraphicEasing.easeOut.transform(0.5), 0.75);
      expect(DataGraphicEasing.easeInOut.transform(0.5), 0.5);
      expectNear(DataGraphicEasing.smoothstep.transform(0.25), 0.15625);
      expect(
        DataGraphicEasing.easeInOut.transform(0.25) <
            DataGraphicEasing.linear.transform(0.25),
        isTrue,
      );
      expectCode(
        DataGraphicErrorCode.invalidField,
        () => DataGraphicEasing.linear.transform(double.nan),
      );
    });
  });
}
