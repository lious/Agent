import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = DblurPlanner();

  DblurRequest request({
    DblurPreset preset = DblurPreset.dblurHorizontal,
    int width = 320,
    int height = 180,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    double? angle,
    double? radius,
    DblurOutputIntent intent = DblurOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return DblurRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      angle: angle,
      radius: radius,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  DblurPreset customPreset({
    String id = 'custom_dblur',
    double angle = 0.0,
    double radius = 5.0,
    bool reportOnly = false,
  }) {
    return DblurPreset(
      id: id,
      nameEn: 'Custom Directional Blur',
      nameZh: '自定义方向模糊',
      angle: angle,
      radius: radius,
      reportOnly: reportOnly,
    );
  }

  bool isLockedDblurGraph(String graph, {bool labeled = true}) {
    if (graph.isEmpty) {
      return true;
    }
    if (labeled && (!graph.startsWith('[0:v]') || !graph.endsWith('[vout]'))) {
      return false;
    }
    if (!graph.contains('dblur=angle=')) {
      return false;
    }
    return graph.contains('radius=') &&
        graph.contains('planes=15') &&
        !graph.contains('enable=') &&
        !RegExp(r'(^|[,;[\]])dblur(,|\[|$)').hasMatch(graph) &&
        !RegExp(r'(^|[,;[\]])(gblur|avgblur|boxblur|tmix|mpdecimate)(=|,|\[|$)')
            .hasMatch(graph);
  }

  const horizontalCore = 'dblur=angle=0:radius=5:planes=15';
  const diagonalCore = 'dblur=angle=45:radius=5:planes=15';
  const verticalCore = 'dblur=angle=90:radius=5:planes=15';
  const strongCore = 'dblur=angle=45:radius=12:planes=15';
  const horizontalExport =
      '[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]';
  const diagonalExport =
      '[0:v]dblur=angle=45:radius=5:planes=15,format=yuv420p[vout]';
  const verticalExport =
      '[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]';
  const strongExport =
      '[0:v]dblur=angle=45:radius=12:planes=15,format=yuv420p[vout]';
  const horizontalPreview =
      '[0:v]dblur=angle=0:radius=5:planes=15,format=rgb24[vout]';

  group('built-in presets', () {
    test('exposes five presets, default suggestion and byId lookups', () {
      expect(DblurPreset.builtInPresets, hasLength(5));
      expect(
        DblurPreset.byId(dblurHorizontalId),
        same(DblurPreset.dblurHorizontal),
      );
      expect(
        DblurPreset.byId(dblurDiagonalId),
        same(DblurPreset.dblurDiagonal),
      );
      expect(
        DblurPreset.byId(dblurVerticalId),
        same(DblurPreset.dblurVertical),
      );
      expect(DblurPreset.byId(dblurStrongId), same(DblurPreset.dblurStrong));
      expect(
        DblurPreset.byId(dblurReportOnlyId),
        same(DblurPreset.reportOnlyPreset),
      );
      expect(dblurReportOnlyId, 'report_only');
      expect(dblurHorizontalId, 'dblur_horizontal');
      expect(dblurDiagonalId, 'dblur_diagonal');
      expect(dblurVerticalId, 'dblur_vertical');
      expect(dblurStrongId, 'dblur_strong');
      expect(dblurDefaultPresetId, dblurHorizontalId);
      expect(dblurLockedPlanes, 15);
    });

    test('dblur_horizontal locks the documented export graph', () {
      final preset = DblurPreset.dblurHorizontal;
      expect(preset.reportOnly, isFalse);
      expect(preset.angle, 0.0);
      expect(preset.radius, 5.0);
      expect(preset.filterExpression, horizontalCore);
      expect(preset.exportFilterGraph, horizontalExport);
      expect(preset.exportFilterGraph, dblurHorizontalExportGraph);
    });

    test('dblur_diagonal locks the documented export graph', () {
      final preset = DblurPreset.dblurDiagonal;
      expect(preset.angle, 45.0);
      expect(preset.radius, 5.0);
      expect(preset.filterExpression, diagonalCore);
      expect(preset.exportFilterGraph, diagonalExport);
      expect(preset.exportFilterGraph, dblurDiagonalExportGraph);
    });

    test('dblur_vertical locks the documented export graph', () {
      final preset = DblurPreset.dblurVertical;
      expect(preset.angle, 90.0);
      expect(preset.radius, 5.0);
      expect(preset.filterExpression, verticalCore);
      expect(preset.exportFilterGraph, verticalExport);
      expect(preset.exportFilterGraph, dblurVerticalExportGraph);
    });

    test('dblur_strong locks the documented export graph', () {
      final preset = DblurPreset.dblurStrong;
      expect(preset.angle, 45.0);
      expect(preset.radius, 12.0);
      expect(preset.filterExpression, strongCore);
      expect(preset.exportFilterGraph, strongExport);
      expect(preset.exportFilterGraph, dblurStrongExportGraph);
    });

    test('report_only keeps the report_only wire id and an empty graph', () {
      final preset = DblurPreset.reportOnlyPreset;
      expect(preset.id, 'report_only');
      expect(preset.reportOnly, isTrue);
      expect(preset.filterExpression, isEmpty);
      expect(preset.exportFilterGraph, isEmpty);
    });

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => DblurPreset.byId('not_a_preset'),
        throwsA(
          isA<DblurException>().having(
            (error) => error.code,
            'code',
            DblurErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('planner filter graphs', () {
    test('dblur_horizontal emits the locked labeled export graph', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.reportOnly, isFalse);
      expect(plan.errorCode, isNull);
      expect(plan.coreFilter, horizontalCore);
      expect(plan.filterGraph, horizontalExport);
      expect(plan.exportFilterGraph, horizontalExport);
      expect(plan.previewFilterGraph, horizontalPreview);
      expect(plan.angle, 0.0);
      expect(plan.radius, 5.0);
      expect(plan.planes, 15);
      expect(plan.outputWidth, 320);
      expect(plan.outputHeight, 180);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.sourceFrameRate, 24.0);
      expect(plan.outputFrameRate, 24.0);
      expect(plan.filterNames, ['dblur', 'format']);
      expect(isLockedDblurGraph(plan.exportFilterGraph), isTrue);
    });

    test('dblur_diagonal emits the locked labeled export graph', () {
      final plan = planner.plan(request(preset: DblurPreset.dblurDiagonal));
      expect(plan.filterGraph, diagonalExport);
      expect(plan.coreFilter, diagonalCore);
      expect(plan.angle, 45.0);
      expect(plan.radius, 5.0);
      expect(plan.outputFrameRate, 24.0);
      expect(isLockedDblurGraph(plan.filterGraph), isTrue);
    });

    test('dblur_vertical emits the locked labeled export graph', () {
      final plan = planner.plan(request(preset: DblurPreset.dblurVertical));
      expect(plan.filterGraph, verticalExport);
      expect(plan.coreFilter, verticalCore);
      expect(plan.angle, 90.0);
      expect(plan.radius, 5.0);
      expect(isLockedDblurGraph(plan.filterGraph), isTrue);
    });

    test('dblur_strong emits the locked labeled export graph', () {
      final plan = planner.plan(request(preset: DblurPreset.dblurStrong));
      expect(plan.filterGraph, strongExport);
      expect(plan.coreFilter, strongCore);
      expect(plan.angle, 45.0);
      expect(plan.radius, 12.0);
      expect(isLockedDblurGraph(plan.filterGraph), isTrue);
    });

    test(
      'applied graphs always write all three keys and forbid substitutes',
      () {
        for (final preset in [
          DblurPreset.dblurHorizontal,
          DblurPreset.dblurDiagonal,
          DblurPreset.dblurVertical,
          DblurPreset.dblurStrong,
        ]) {
          final plan = planner.plan(request(preset: preset));
          expect(
            isLockedDblurGraph(plan.coreFilter, labeled: false),
            isTrue,
            reason: plan.coreFilter,
          );
          for (final graph in [
            plan.filterGraph,
            plan.exportFilterGraph,
            plan.previewFilterGraph,
          ]) {
            expect(isLockedDblurGraph(graph), isTrue, reason: graph);
            expect(graph.contains('enable='), isFalse);
            expect(graph.contains('dblur=angle='), isTrue);
            expect(graph.contains('radius='), isTrue);
            expect(graph.contains('planes=15'), isTrue);
            expect(
              RegExp(r'(^|[,;[\]])dblur(,|\[|$)').hasMatch(graph),
              isFalse,
            );
          }
        }
      },
    );

    test('report_only emits empty graphs and echoes angle/radius/planes', () {
      final plan = planner.plan(
        request(preset: DblurPreset.reportOnlyPreset, angle: 45.0, radius: 5.0),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.exportFilterGraph, isEmpty);
      expect(plan.previewFilterGraph, isEmpty);
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.angle, 45.0);
      expect(plan.radius, 5.0);
      expect(plan.planes, 15);
      expect(plan.outputFrameRate, 24.0);
      expect(plan.outputDurationSeconds, 2.0);
      expect(
        plan.warnings.map((item) => item.code),
        contains(DblurWarningCode.reportOnlyEmpty),
      );
      expect(plan.declarationSummary, contains('angle=45'));
      expect(plan.declarationSummary, contains('radius=5'));
      expect(plan.declarationSummary, contains('planes=15'));
      expect(plan.declarationSummary, contains('size=320x180'));
      expect(plan.filterGraph, isNot(diagonalExport));
      expect(plan.coreFilter, isNot(diagonalCore));
    });

    test('radius=0 emits insufficientDblurSpec and an empty graph', () {
      final plan = planner.plan(
        request(preset: customPreset(angle: 45.0, radius: 0.0)),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, DblurErrorCode.insufficientDblurSpec);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.exportFilterGraph, isEmpty);
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph.contains('dblur'), isFalse);
      expect(plan.radius, 0.0);
      expect(
        plan.warnings.map((item) => item.code),
        contains(DblurWarningCode.insufficientDblurSpec),
      );
    });

    test('overriding radius to zero is insufficient, not a zero graph', () {
      final plan = planner.plan(request(radius: 0.0));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, DblurErrorCode.insufficientDblurSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.coreFilter, isEmpty);
      expect(plan.radius, 0.0);
      expect(plan.angle, 0.0);
    });

    test('folded negative zero radius is treated as insufficient', () {
      final plan = planner.plan(request(radius: -0.0));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, DblurErrorCode.insufficientDblurSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.radius, 0.0);
    });

    test('out-of-range angle emits invalidDblurSpec and is not clamped', () {
      final high = planner.plan(request(angle: 360.1, radius: 5.0));
      expect(high.ok, isFalse);
      expect(high.errorCode, DblurErrorCode.invalidDblurSpec);
      expect(high.filterGraph, isEmpty);
      expect(high.angle, 360.1);
      expect(high.radius, 5.0);
      final low = planner.plan(
        request(preset: customPreset(angle: -0.1, radius: 5.0)),
      );
      expect(low.ok, isFalse);
      expect(low.errorCode, DblurErrorCode.invalidDblurSpec);
      expect(low.filterGraph, isEmpty);
      expect(low.angle, -0.1);
    });

    test('out-of-range radius emits invalidDblurSpec and is not clamped', () {
      final high = planner.plan(request(radius: 8192.1));
      expect(high.ok, isFalse);
      expect(high.errorCode, DblurErrorCode.invalidDblurSpec);
      expect(high.filterGraph, isEmpty);
      expect(high.radius, 8192.1);
      final low = planner.plan(
        request(preset: customPreset(angle: 45.0, radius: -0.1)),
      );
      expect(low.ok, isFalse);
      expect(low.errorCode, DblurErrorCode.invalidDblurSpec);
      expect(low.filterGraph, isEmpty);
      expect(low.radius, -0.1);
    });

    test('boundary angle 0 and 360 with a positive radius are accepted', () {
      final zero = planner.plan(
        request(preset: customPreset(angle: 0.0, radius: 5.0)),
      );
      expect(zero.ok, isTrue);
      expect(zero.filterGraph, horizontalExport);
      final full = planner.plan(
        request(preset: customPreset(angle: 360.0, radius: 5.0)),
      );
      expect(full.ok, isTrue);
      expect(full.filterGraph, contains('angle=360'));
      expect(full.filterGraph, contains('radius=5'));
      expect(full.filterGraph, contains('planes=15'));
      expect(isLockedDblurGraph(full.filterGraph), isTrue);
    });

    test('boundary radius 8192 is accepted and written in full', () {
      final plan = planner.plan(
        request(preset: customPreset(angle: 45.0, radius: 8192.0)),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, contains('angle=45'));
      expect(plan.filterGraph, contains('radius=8192'));
      expect(plan.filterGraph, contains('planes=15'));
      expect(isLockedDblurGraph(plan.filterGraph), isTrue);
    });

    test('a request override is honoured and not auto-detected', () {
      final plan = planner.plan(request(angle: 30.0, radius: 8.0));
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]dblur=angle=30:radius=8:planes=15,format=yuv420p[vout]',
      );
      expect(
        plan.warnings.map((item) => item.code),
        contains(DblurWarningCode.declarationOverride),
      );
    });

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: DblurOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 3,
        ),
      );
      expect(plan.filterGraph, contains('format=rgb24'));
      expect(plan.filterGraph, contains(r'select=eq(n\,3)'));
      expect(plan.filterGraph.startsWith('[0:v]'), isTrue);
      expect(plan.filterGraph.endsWith('[vout]'), isTrue);
      expect(plan.outputPixelFormat, 'rgb24');
      expect(plan.filterNames, ['dblur', 'format', 'select']);
      expect(isLockedDblurGraph(plan.filterGraph), isTrue);
    });

    test('planPreset convenience matches plan()', () {
      final direct = planner.plan(request());
      final viaId = planner.planPreset(
        dblurHorizontalId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24.0,
      );
      expect(viaId, direct);
    });

    test('repeated plans are byte-identical', () {
      final first = planner.plan(request());
      final second = planner.plan(request());
      expect(second.toCanonicalJson(), first.toCanonicalJson());
      expect(second, first);
    });

    test('honesty forbids detection, bare-dblur identity, and substitutes', () {
      final plan = planner.plan(request());
      expect(plan.honesty, contains('does not invent automatic'));
      expect(plan.honesty, contains('does not run FFmpeg'));
      expect(plan.honesty, contains('not identity'));
      expect(plan.honesty, contains('gblur, avgblur, boxblur, tmix'));
      expect(plan.honesty, contains('mpdecimate'));
      expect(plan.honesty, contains('radius=0'));
      expect(plan.toMarkdown(), contains(horizontalExport));
      expect(plan.toMarkdown(), contains('Honesty:'));
    });
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 321),
        throwsA(
          isA<DblurException>().having(
            (error) => error.code,
            'code',
            DblurErrorCode.invalidField,
          ),
        ),
      );
      expect(() => request(frameRate: 0.0), throwsA(isA<DblurException>()));
      expect(
        () => request(durationSeconds: 0.0),
        throwsA(isA<DblurException>()),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(
          isA<DblurException>().having(
            (error) => error.message,
            'message',
            contains('must be in'),
          ),
        ),
      );
    });

    test('rejects NaN and infinite values with ArgumentError', () {
      expect(() => request(angle: double.nan), throwsA(isA<ArgumentError>()));
      expect(
        () => request(radius: double.infinity),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => request(frameRate: double.nan),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => customPreset(angle: double.negativeInfinity),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('fromJson rejects non-finite numbers with ArgumentError', () {
      final payload =
          jsonDecode(request().toCanonicalJson()) as Map<String, dynamic>;
      payload['angle'] = double.nan;
      expect(
        () => DblurRequest.fromJson(payload),
        throwsA(isA<ArgumentError>()),
      );
    });

    test(
      'fromJson rejects integers outside the dart2js-safe integer range',
      () {
        final payload =
            jsonDecode(request().toCanonicalJson()) as Map<String, dynamic>;
        payload['width'] = (1 << 53);
        expect(
          () => DblurRequest.fromJson(payload),
          throwsA(
            isA<DblurException>().having(
              (error) => error.code,
              'code',
              DblurErrorCode.invalidField,
            ),
          ),
        );
      },
    );

    test('enum fromId rejects unknowns', () {
      expect(
        () => DblurOutputIntent.fromId('delivery'),
        throwsA(isA<DblurException>()),
      );
      expect(
        () => DblurWarningCode.fromId('not_a_warning'),
        throwsA(isA<DblurException>()),
      );
      expect(DblurOutputIntent.values.map((item) => item.id), [
        'export',
        'preview',
      ]);
    });
  });

  group('serialization', () {
    test('preset, request and plan round-trip through canonical JSON', () {
      final plan = planner.plan(request());
      final encoded = plan.toCanonicalJson();
      final decoded = DblurPlan.fromJson(jsonDecode(encoded));
      expect(decoded, plan);
      expect(decoded.toCanonicalJson(), encoded);
      final keys = (jsonDecode(encoded) as Map<String, dynamic>).keys.toList();
      final sorted = [...keys]..sort();
      expect(keys, sorted);
    });

    test('out-of-range values survive JSON and stay empty graphs', () {
      final original = planner.plan(request(angle: 400.0, radius: 5.0));
      final decoded = DblurPlan.fromJson(
        jsonDecode(original.toCanonicalJson()),
      );
      expect(decoded.ok, isFalse);
      expect(decoded.errorCode, DblurErrorCode.invalidDblurSpec);
      expect(decoded.filterGraph, isEmpty);
      expect(decoded.angle, 400.0);
    });

    test('canonical JSON folds negative zero on duration and radius', () {
      final encoded = request().toCanonicalJson();
      expect(encoded.contains('-0.0'), isFalse);
      final zeroPlan = planner.plan(request(angle: -0.0, radius: -0.0));
      expect(zeroPlan.toCanonicalJson().contains('-0.0'), isFalse);
    });
  });

  group('locked expression helper', () {
    test('compile helpers emit the documented locked graphs', () {
      expect(compileDblurCore(angle: 0.0, radius: 5.0), horizontalCore);
      expect(
        compileDblurGraph(angle: 0.0, radius: 5.0, pixelFormat: 'yuv420p'),
        horizontalExport,
      );
      expect(
        compileDblurGraph(angle: 45.0, radius: 5.0, pixelFormat: 'yuv420p'),
        diagonalExport,
      );
      expect(
        compileDblurGraph(angle: 90.0, radius: 5.0, pixelFormat: 'yuv420p'),
        verticalExport,
      );
      expect(
        compileDblurGraph(angle: 45.0, radius: 12.0, pixelFormat: 'yuv420p'),
        strongExport,
      );
    });

    test('formatDblurNumber keeps 0, 5, 12 and 45 literally', () {
      expect(formatDblurNumber(0.0), '0');
      expect(formatDblurNumber(-0.0), '0');
      expect(formatDblurNumber(5.0), '5');
      expect(formatDblurNumber(12.0), '12');
      expect(formatDblurNumber(45.0), '45');
      expect(formatDblurNumber(0.15), '0.15');
    });

    test(
      'helpers can format a radius=0 graph but the planner never emits it',
      () {
        final zeroCore = compileDblurCore(angle: 45.0, radius: 0.0);
        expect(zeroCore, 'dblur=angle=45:radius=0:planes=15');
        final plan = planner.plan(request(angle: 45.0, radius: 0.0));
        expect(plan.filterGraph, isEmpty);
        expect(plan.coreFilter, isEmpty);
        expect(plan.coreFilter, isNot(zeroCore));
      },
    );

    test(
      'helpers can format the bare-dblur default but report_only is empty',
      () {
        final bareDefault = compileDblurCore(angle: 45.0, radius: 5.0);
        expect(bareDefault, diagonalCore);
        final plan = planner.plan(
          request(preset: DblurPreset.reportOnlyPreset),
        );
        expect(plan.filterGraph, isEmpty);
        expect(plan.coreFilter, isEmpty);
        expect(plan.coreFilter, isNot(bareDefault));
      },
    );
  });
}
