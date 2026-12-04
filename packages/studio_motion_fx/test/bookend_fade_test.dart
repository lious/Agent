import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = BookendFadePlanner();

  BookendFadeRequest request({
    BookendFadePreset preset = BookendFadePreset.softBlackInout,
    int width = 320,
    int height = 240,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? fadeInSeconds,
    double? fadeOutSeconds,
    String? color,
    BookendFadeOutputIntent intent = BookendFadeOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return BookendFadeRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      fadeInSeconds: fadeInSeconds,
      fadeOutSeconds: fadeOutSeconds,
      color: color,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  bool usesOnlyVerifiedFilters(String graph) {
    if (graph.isEmpty) {
      return true;
    }
    const verified = {'fade', 'format', 'select', 'eq', 'n', 't', 'st', 'd', 'c'};
    final filterNames = RegExp(
      r'(?:^|[,;[\]])([A-Za-z][A-Za-z0-9_]*)(?==|,|\[|$)',
    ).allMatches(graph).map((match) => match.group(1)!);
    for (final name in filterNames) {
      if (!verified.contains(name)) {
        return false;
      }
    }
    return !graph.contains('xfade') && !graph.contains('fadeblack');
  }

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(BookendFadePreset.builtInPresets, hasLength(4));
      expect(BookendFadePreset.builtInPresets.map((preset) => preset.id), [
        'soft_black_inout',
        'open_from_black',
        'close_to_black',
        'report_only',
      ]);
      expect(
        BookendFadePreset.byId('soft_black_inout'),
        BookendFadePreset.softBlackInout,
      );
      expect(
        BookendFadePreset.byId(' open_from_black '),
        BookendFadePreset.openFromBlack,
      );
      expect(
        BookendFadePreset.byId('close_to_black'),
        BookendFadePreset.closeToBlack,
      );
      expect(
        BookendFadePreset.byId('report_only'),
        BookendFadePreset.reportOnlyPreset,
      );
    });

    test('soft_black_inout is 0.5s in + 0.5s out black', () {
      const preset = BookendFadePreset.softBlackInout;
      expect(preset.fadeInSeconds, 0.5);
      expect(preset.fadeOutSeconds, 0.5);
      expect(preset.color, 'black');
      expect(preset.reportOnly, isFalse);
    });

    test('open_from_black is fade-in only', () {
      const preset = BookendFadePreset.openFromBlack;
      expect(preset.fadeInSeconds, 0.5);
      expect(preset.fadeOutSeconds, 0.0);
      expect(preset.color, 'black');
    });

    test('close_to_black is fade-out only', () {
      const preset = BookendFadePreset.closeToBlack;
      expect(preset.fadeInSeconds, 0.0);
      expect(preset.fadeOutSeconds, 0.5);
      expect(preset.color, 'black');
    });

    test('report_only has zero durations and empty expression path', () {
      const preset = BookendFadePreset.reportOnlyPreset;
      expect(preset.reportOnly, isTrue);
      expect(preset.fadeInSeconds, 0.0);
      expect(preset.fadeOutSeconds, 0.0);
    });

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => BookendFadePreset.byId('not_a_preset'),
        throwsA(
          isA<BookendFadeException>().having(
            (error) => error.code,
            'code',
            BookendFadeErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('planner filter graphs', () {
    test('soft_black_inout export graph chains verified fade in/out', () {
      final plan = planner.plan(request());
      expect(
        plan.coreFilter,
        'fade=t=in:st=0:d=0.5:c=black,fade=t=out:st=1.5:d=0.5:c=black',
      );
      expect(
        plan.exportFilterGraph,
        'fade=t=in:st=0:d=0.5:c=black,fade=t=out:st=1.5:d=0.5:c=black,'
        'format=yuv420p',
      );
      expect(plan.filterGraph, plan.exportFilterGraph);
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.appliedFadeInSeconds, 0.5);
      expect(plan.appliedFadeOutSeconds, 0.5);
      expect(plan.fadeOutStartSeconds, 1.5);
      expect(plan.filterNames, ['fade', 'fade', 'format']);
      expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.width, 320);
      expect(plan.height, 240);
    });

    test('open_from_black and close_to_black emit single fade ends', () {
      final open = planner.plan(
        request(preset: BookendFadePreset.openFromBlack),
      );
      expect(open.coreFilter, 'fade=t=in:st=0:d=0.5:c=black');
      expect(open.appliedFadeOutSeconds, 0.0);
      expect(open.filterNames, ['fade', 'format']);

      final close = planner.plan(
        request(preset: BookendFadePreset.closeToBlack),
      );
      expect(close.coreFilter, 'fade=t=out:st=1.5:d=0.5:c=black');
      expect(close.appliedFadeInSeconds, 0.0);
      expect(close.fadeOutStartSeconds, 1.5);
    });

    test('report_only emits empty graphs and keeps pixels unchanged', () {
      final plan = planner.plan(
        request(preset: BookendFadePreset.reportOnlyPreset),
      );
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph, isEmpty);
      expect(plan.exportFilterGraph, isEmpty);
      expect(plan.previewFilterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.reportOnly, isTrue);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.ok, isTrue);
      expect(plan.filterNames, isEmpty);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(BookendFadeWarningCode.reportOnlyEmpty),
      );
    });

    test('insufficient bookend room returns empty graph and error code', () {
      final plan = planner.plan(
        request(
          durationSeconds: 0.8,
          fadeInSeconds: 0.5,
          fadeOutSeconds: 0.5,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, BookendFadeErrorCode.insufficientBookendRoom);
      expect(plan.filterGraph, isEmpty);
      expect(plan.coreFilter, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(BookendFadeWarningCode.insufficientBookendRoom),
      );
    });

    test('duration overrun is clamped with a warning', () {
      final plan = planner.plan(
        request(
          durationSeconds: 2.0,
          fadeInSeconds: 5.0,
          fadeOutSeconds: 0.0,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedFadeInSeconds, 2.0);
      expect(plan.coreFilter, 'fade=t=in:st=0:d=2:c=black');
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(BookendFadeWarningCode.fadeDurationClamped),
      );
    });

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: BookendFadeOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 3,
        ),
      );
      expect(plan.filterGraph, contains('format=rgb24'));
      expect(plan.filterGraph, contains('select=eq(n\\,3)'));
      expect(plan.outputPixelFormat, 'rgb24');
      expect(usesOnlyVerifiedFilters(plan.filterGraph), isTrue);
    });

    test('color override is applied and warned', () {
      final plan = planner.plan(request(color: 'white'));
      expect(plan.color, 'white');
      expect(plan.coreFilter, contains('c=white'));
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(BookendFadeWarningCode.colorOverride),
      );
    });

    test('planPreset convenience matches plan()', () {
      final viaHelper = planner.planPreset(
        'soft_black_inout',
        width: 320,
        height: 240,
        durationSeconds: 2.0,
      );
      final viaPlan = planner.plan(request());
      expect(viaHelper.coreFilter, viaPlan.coreFilter);
      expect(viaHelper.toCanonicalJson(), viaPlan.toCanonicalJson());
    });

    test('repeated plans are byte-identical', () {
      final first = planner.plan(request());
      final second = planner.plan(request());
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expect(first, second);
    });

    test('honesty states no forged detection timestamps or xfade', () {
      final plan = planner.plan(request());
      expect(plan.honesty, contains('does not invent fade detection'));
      expect(plan.honesty, contains('xfade'));
      expect(plan.toMarkdown(), contains('Bookend fade plan'));
    });

    test('never emits xfade or fadeblack tokens', () {
      for (final preset in BookendFadePreset.builtInPresets) {
        final plan = planner.plan(request(preset: preset));
        expect(plan.coreFilter.contains('xfade'), isFalse);
        expect(plan.coreFilter.contains('fadeblack'), isFalse);
        expect(plan.exportFilterGraph.contains('xfade'), isFalse);
        expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
      }
    });
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 321),
        throwsA(
          isA<BookendFadeException>().having(
            (error) => error.code,
            'code',
            BookendFadeErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => request(frameRate: 0.0),
        throwsA(isA<BookendFadeException>()),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(isA<BookendFadeException>()),
      );
      expect(
        () => request(durationSeconds: -1.0),
        throwsA(isA<BookendFadeException>()),
      );
    });

    test('enum fromId rejects unknowns', () {
      expect(
        () => BookendFadeDirection.fromId('sideways'),
        throwsA(isA<BookendFadeException>()),
      );
      expect(
        () => BookendFadeOutputIntent.fromId('render'),
        throwsA(isA<BookendFadeException>()),
      );
      expect(
        () => BookendFadeWarningCode.fromId('nope'),
        throwsA(isA<BookendFadeException>()),
      );
    });

    test('rejects unsafe color tokens', () {
      expect(
        () => request(color: 'black,format=rgb24'),
        throwsA(isA<BookendFadeException>()),
      );
    });
  });

  group('serialization', () {
    test('preset and request round-trip through canonical JSON', () {
      final original = request(
        fadeInSeconds: 0.25,
        fadeOutSeconds: 0.75,
        color: 'white',
      );
      final restored = BookendFadeRequest.fromJson(
        jsonDecode(original.toCanonicalJson()),
      );
      expect(restored, original);
      expect(restored.toCanonicalJson(), original.toCanonicalJson());

      final plan = planner.plan(original);
      final planRestored = BookendFadePlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(planRestored, plan);
      expect(planRestored.toCanonicalJson(), plan.toCanonicalJson());
    });

    test('insufficient-room plan round-trips with errorCode', () {
      final plan = planner.plan(
        request(durationSeconds: 0.5, fadeInSeconds: 0.4, fadeOutSeconds: 0.4),
      );
      expect(plan.errorCode, BookendFadeErrorCode.insufficientBookendRoom);
      final restored = BookendFadePlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(restored.errorCode, BookendFadeErrorCode.insufficientBookendRoom);
      expect(restored.ok, isFalse);
      expect(restored.filterGraph, isEmpty);
    });
  });
}
