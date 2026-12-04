import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = ShearPlanner();

  ShearRequest request({
    ShearPreset preset = ShearPreset.shearHorizontal,
    int width = 320,
    int height = 180,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    double? shx,
    double? shy,
    String? fillColor,
    String? interpolation,
    ShearOutputIntent intent = ShearOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return ShearRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      shx: shx,
      shy: shy,
      fillColor: fillColor,
      interpolation: interpolation,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  ShearPreset customPreset({
    String id = 'custom_shear',
    double shx = 0.15,
    double shy = 0.0,
    String fillColor = 'black',
    String interpolation = 'bilinear',
    bool reportOnly = false,
  }) {
    return ShearPreset(
      id: id,
      nameEn: 'Custom Shear',
      nameZh: '自定义错切',
      shx: shx,
      shy: shy,
      fillColor: fillColor,
      interpolation: interpolation,
      reportOnly: reportOnly,
    );
  }

  bool isLockedShearGraph(String graph, {bool labeled = true}) {
    if (graph.isEmpty) {
      return true;
    }
    if (labeled && (!graph.startsWith('[0:v]') || !graph.endsWith('[vout]'))) {
      return false;
    }
    if (!graph.contains('shear=shx=')) {
      return false;
    }
    return graph.contains('shy=') &&
        graph.contains('fillcolor=') &&
        graph.contains('interp=') &&
        !graph.contains('enable=') &&
        !RegExp(r'(^|[,:])c=').hasMatch(graph) &&
        !RegExp(r'(^|[,;[\]])shear(,|\[|$)').hasMatch(graph) &&
        !RegExp(r'(^|[,;[\]])(rotate|perspective|pad|crop|setsar)(=|,|\[|$)')
            .hasMatch(graph);
  }

  const horizontalCore = 'shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear';
  const verticalCore = 'shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear';
  const horizontalExport =
      '[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]';
  const verticalExport =
      '[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]';
  const horizontalPreview =
      '[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=rgb24[vout]';

  group('built-in presets', () {
    test('exposes three presets and byId lookups', () {
      expect(ShearPreset.builtInPresets, hasLength(3));
      expect(
        ShearPreset.byId(shearHorizontalId),
        same(ShearPreset.shearHorizontal),
      );
      expect(
        ShearPreset.byId(shearVerticalId),
        same(ShearPreset.shearVertical),
      );
      expect(
        ShearPreset.byId(shearReportOnlyId),
        same(ShearPreset.reportOnlyPreset),
      );
      expect(shearReportOnlyId, 'report_only');
      expect(shearHorizontalId, 'shear_horizontal');
      expect(shearVerticalId, 'shear_vertical');
      expect(shearLockedFillColor, 'black');
      expect(shearLockedInterpolation, ShearInterpolation.bilinear);
    });

    test('shear_horizontal locks the documented export graph', () {
      final preset = ShearPreset.shearHorizontal;
      expect(preset.reportOnly, isFalse);
      expect(preset.shx, 0.15);
      expect(preset.shy, 0.0);
      expect(preset.fillColor, 'black');
      expect(preset.interpolation, ShearInterpolation.bilinear);
      expect(preset.filterExpression, horizontalCore);
      expect(preset.exportFilterGraph, horizontalExport);
      expect(preset.exportFilterGraph, shearHorizontalExportGraph);
    });

    test('shear_vertical locks the documented export graph', () {
      final preset = ShearPreset.shearVertical;
      expect(preset.shx, 0.0);
      expect(preset.shy, 0.10);
      expect(preset.filterExpression, verticalCore);
      expect(preset.exportFilterGraph, verticalExport);
      expect(preset.exportFilterGraph, shearVerticalExportGraph);
    });

    test('report_only keeps the report_only wire id and an empty graph', () {
      final preset = ShearPreset.reportOnlyPreset;
      expect(preset.id, 'report_only');
      expect(preset.reportOnly, isTrue);
      expect(preset.filterExpression, isEmpty);
      expect(preset.exportFilterGraph, isEmpty);
    });

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => ShearPreset.byId('not_a_preset'),
        throwsA(
          isA<ShearException>().having(
            (error) => error.code,
            'code',
            ShearErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('planner filter graphs', () {
    test('shear_horizontal emits the locked labeled export graph', () {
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
      expect(plan.shx, 0.15);
      expect(plan.shy, 0.0);
      expect(plan.fillColor, 'black');
      expect(plan.interpolation, ShearInterpolation.bilinear);
      expect(plan.outputWidth, 320);
      expect(plan.outputHeight, 180);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.sourceFrameRate, 24.0);
      expect(plan.outputFrameRate, 24.0);
      expect(plan.filterNames, ['shear', 'format']);
      expect(isLockedShearGraph(plan.exportFilterGraph), isTrue);
    });

    test('shear_vertical emits the locked labeled export graph', () {
      final plan = planner.plan(request(preset: ShearPreset.shearVertical));
      expect(plan.filterGraph, verticalExport);
      expect(plan.coreFilter, verticalCore);
      expect(plan.shx, 0.0);
      expect(plan.shy, 0.10);
      expect(plan.outputFrameRate, 24.0);
      expect(isLockedShearGraph(plan.filterGraph), isTrue);
    });

    test(
      'applied graphs always write all four keys and forbid substitutes',
      () {
        for (final preset in [
          ShearPreset.shearHorizontal,
          ShearPreset.shearVertical,
        ]) {
          final plan = planner.plan(request(preset: preset));
          expect(
            isLockedShearGraph(plan.coreFilter, labeled: false),
            isTrue,
            reason: plan.coreFilter,
          );
          for (final graph in [
            plan.filterGraph,
            plan.exportFilterGraph,
            plan.previewFilterGraph,
          ]) {
            expect(isLockedShearGraph(graph), isTrue, reason: graph);
            expect(graph.contains('enable='), isFalse);
            expect(graph.contains('shear=shx='), isTrue);
            expect(graph.contains('fillcolor='), isTrue);
            expect(graph, isNot(contains('c=')));
          }
        }
      },
    );

    test('report_only emits empty graphs and echoes shx/shy/fill/interp', () {
      final plan = planner.plan(
        request(preset: ShearPreset.reportOnlyPreset, shx: 0.15, shy: 0.10),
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
      expect(plan.shx, 0.15);
      expect(plan.shy, 0.10);
      expect(plan.fillColor, 'black');
      expect(plan.interpolationToken, 'bilinear');
      expect(plan.outputFrameRate, 24.0);
      expect(plan.outputDurationSeconds, 2.0);
      expect(
        plan.warnings.map((item) => item.code),
        contains(ShearWarningCode.reportOnlyEmpty),
      );
      expect(plan.declarationSummary, contains('shx=0.15'));
      expect(plan.declarationSummary, contains('shy=0.10'));
      expect(plan.declarationSummary, contains('fillcolor=black'));
      expect(plan.declarationSummary, contains('interp=bilinear'));
      expect(plan.declarationSummary, contains('size=320x180'));
    });

    test('zero factors emit insufficientShearSpec and an empty graph', () {
      final plan = planner.plan(
        request(preset: customPreset(shx: 0.0, shy: 0.0)),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ShearErrorCode.insufficientShearSpec);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.exportFilterGraph, isEmpty);
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph.contains('shear'), isFalse);
      expect(
        plan.warnings.map((item) => item.code),
        contains(ShearWarningCode.insufficientShearSpec),
      );
    });

    test(
      'overriding both factors to zero is insufficient, not a zero graph',
      () {
        final plan = planner.plan(request(shx: 0.0, shy: 0.0));
        expect(plan.ok, isFalse);
        expect(plan.errorCode, ShearErrorCode.insufficientShearSpec);
        expect(plan.filterGraph, isEmpty);
        expect(plan.coreFilter, isEmpty);
        expect(plan.shx, 0.0);
        expect(plan.shy, 0.0);
      },
    );

    test('folded negative zero is treated as a zero-factor declaration', () {
      final plan = planner.plan(request(shx: -0.0, shy: -0.0));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ShearErrorCode.insufficientShearSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.shx, 0.0);
      expect(plan.shy, 0.0);
    });

    test('out-of-range factors emit invalidShearSpec and are not clamped', () {
      final high = planner.plan(request(shx: 2.1, shy: 0.0));
      expect(high.ok, isFalse);
      expect(high.errorCode, ShearErrorCode.invalidShearSpec);
      expect(high.filterGraph, isEmpty);
      expect(high.shx, 2.1);
      expect(high.shy, 0.0);
      final low = planner.plan(
        request(preset: customPreset(shx: -2.1, shy: 0.5)),
      );
      expect(low.ok, isFalse);
      expect(low.errorCode, ShearErrorCode.invalidShearSpec);
      expect(low.filterGraph, isEmpty);
      expect(low.shx, -2.1);
    });

    test(
      'illegal interpolation emits invalidShearSpec, not a rewritten key',
      () {
        final plan = planner.plan(request(interpolation: 'cubic'));
        expect(plan.ok, isFalse);
        expect(plan.errorCode, ShearErrorCode.invalidShearSpec);
        expect(plan.filterGraph, isEmpty);
        expect(plan.interpolation, isNull);
        expect(plan.interpolationToken, 'cubic');
        expect(plan.filterGraph.contains('interp='), isFalse);
      },
    );

    test('illegal fillcolor emits invalidShearSpec and an empty graph', () {
      final plan = planner.plan(request(fillColor: 'black:invalid'));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ShearErrorCode.invalidShearSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.fillColor, 'black:invalid');
    });

    test('boundary factors at ±2 are accepted and written in full', () {
      final plan = planner.plan(
        request(preset: customPreset(shx: -2.0, shy: 2.0)),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, contains('shx=-2'));
      expect(plan.filterGraph, contains('shy=2'));
      expect(plan.filterGraph, contains('fillcolor=black'));
      expect(plan.filterGraph, contains('interp=bilinear'));
      expect(isLockedShearGraph(plan.filterGraph), isTrue);
    });

    test('custom nearest interpolation is written explicitly', () {
      final plan = planner.plan(
        request(preset: customPreset(interpolation: 'nearest')),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=nearest,format=yuv420p[vout]',
      );
      expect(plan.interpolation, ShearInterpolation.nearest);
    });

    test('a request override is honoured and not auto-detected', () {
      final plan = planner.plan(request(shx: 0.25, shy: 0.05));
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:v]shear=shx=0.25:shy=0.05:fillcolor=black:interp=bilinear,format=yuv420p[vout]',
      );
      expect(
        plan.warnings.map((item) => item.code),
        contains(ShearWarningCode.declarationOverride),
      );
    });

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: ShearOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 3,
        ),
      );
      expect(plan.filterGraph, contains('format=rgb24'));
      expect(plan.filterGraph, contains(r'select=eq(n\,3)'));
      expect(plan.filterGraph.startsWith('[0:v]'), isTrue);
      expect(plan.filterGraph.endsWith('[vout]'), isTrue);
      expect(plan.outputPixelFormat, 'rgb24');
      expect(plan.filterNames, ['shear', 'format', 'select']);
      expect(isLockedShearGraph(plan.filterGraph), isTrue);
    });

    test('planPreset convenience matches plan()', () {
      final direct = planner.plan(request());
      final viaId = planner.planPreset(
        shearHorizontalId,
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

    test(
      'honesty forbids detection, zero-factor identity, and substitutes',
      () {
        final plan = planner.plan(request());
        expect(
          plan.honesty,
          contains('does not invent automatic skew detection'),
        );
        expect(plan.honesty, contains('does not read a stabilization'));
        expect(plan.honesty, contains('does not run FFmpeg'));
        expect(plan.honesty, contains('not identity'));
        expect(plan.honesty, contains('never the c alias'));
        expect(plan.honesty, contains('rotate, perspective, pad, crop'));
        expect(plan.toMarkdown(), contains(horizontalExport));
        expect(plan.toMarkdown(), contains('Honesty:'));
      },
    );
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 321),
        throwsA(
          isA<ShearException>().having(
            (error) => error.code,
            'code',
            ShearErrorCode.invalidField,
          ),
        ),
      );
      expect(() => request(frameRate: 0.0), throwsA(isA<ShearException>()));
      expect(
        () => request(durationSeconds: 0.0),
        throwsA(isA<ShearException>()),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(
          isA<ShearException>().having(
            (error) => error.message,
            'message',
            contains('must be in'),
          ),
        ),
      );
    });

    test('rejects NaN and infinite values with ArgumentError', () {
      expect(() => request(shx: double.nan), throwsA(isA<ArgumentError>()));
      expect(
        () => request(shy: double.infinity),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => request(frameRate: double.nan),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => customPreset(shx: double.negativeInfinity),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('fromJson rejects non-finite numbers with ArgumentError', () {
      final payload =
          jsonDecode(request().toCanonicalJson()) as Map<String, dynamic>;
      payload['shx'] = double.nan;
      expect(
        () => ShearRequest.fromJson(payload),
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
          () => ShearRequest.fromJson(payload),
          throwsA(
            isA<ShearException>().having(
              (error) => error.code,
              'code',
              ShearErrorCode.invalidField,
            ),
          ),
        );
      },
    );

    test('enum fromId rejects unknowns', () {
      expect(
        () => ShearInterpolation.fromId('cubic'),
        throwsA(
          isA<ShearException>().having(
            (error) => error.code,
            'code',
            ShearErrorCode.invalidShearSpec,
          ),
        ),
      );
      expect(ShearInterpolation.tryFromId('cubic'), isNull);
      expect(ShearInterpolation.values.map((item) => item.id), [
        'bilinear',
        'nearest',
      ]);
      expect(
        () => ShearOutputIntent.fromId('delivery'),
        throwsA(isA<ShearException>()),
      );
      expect(
        () => ShearWarningCode.fromId('not_a_warning'),
        throwsA(isA<ShearException>()),
      );
    });
  });

  group('serialization', () {
    test('preset, request and plan round-trip through canonical JSON', () {
      final plan = planner.plan(request());
      final encoded = plan.toCanonicalJson();
      final decoded = ShearPlan.fromJson(jsonDecode(encoded));
      expect(decoded, plan);
      expect(decoded.toCanonicalJson(), encoded);
      final keys = (jsonDecode(encoded) as Map<String, dynamic>).keys.toList();
      final sorted = [...keys]..sort();
      expect(keys, sorted);
    });

    test('illegal tokens survive JSON and stay empty graphs', () {
      final original = planner.plan(request(interpolation: 'cubic', shx: 0.2));
      final decoded = ShearPlan.fromJson(
        jsonDecode(original.toCanonicalJson()),
      );
      expect(decoded.ok, isFalse);
      expect(decoded.errorCode, ShearErrorCode.invalidShearSpec);
      expect(decoded.filterGraph, isEmpty);
      expect(decoded.interpolationToken, 'cubic');
    });

    test('canonical JSON folds negative zero on duration and factors', () {
      final encoded = request().toCanonicalJson();
      expect(encoded.contains('-0.0'), isFalse);
      final zeroPlan = planner.plan(request(shx: -0.0, shy: -0.0));
      expect(zeroPlan.toCanonicalJson().contains('-0.0'), isFalse);
    });
  });

  group('locked expression helper', () {
    test(
      'compile helpers emit the documented horizontal and vertical graphs',
      () {
        expect(
          compileShearCore(
            shx: 0.15,
            shy: 0.0,
            fillColor: 'black',
            interpolation: ShearInterpolation.bilinear,
          ),
          horizontalCore,
        );
        expect(
          compileShearGraph(
            shx: 0.15,
            shy: 0.0,
            fillColor: 'black',
            interpolation: ShearInterpolation.bilinear,
            pixelFormat: 'yuv420p',
          ),
          horizontalExport,
        );
        expect(
          compileShearGraph(
            shx: 0.0,
            shy: 0.10,
            fillColor: 'black',
            interpolation: ShearInterpolation.bilinear,
            pixelFormat: 'yuv420p',
          ),
          verticalExport,
        );
      },
    );

    test('formatShearFactor keeps 0, 0.15 and 0.10 literally', () {
      expect(formatShearFactor(0.0), '0');
      expect(formatShearFactor(-0.0), '0');
      expect(formatShearFactor(0.15), '0.15');
      expect(formatShearFactor(0.10), '0.10');
      expect(formatShearFactor(-2.0), '-2');
    });

    test(
      'helpers can format a zero-factor graph but the planner never emits it',
      () {
        final zeroCore = compileShearCore(
          shx: 0.0,
          shy: 0.0,
          fillColor: 'black',
          interpolation: ShearInterpolation.bilinear,
        );
        expect(zeroCore, 'shear=shx=0:shy=0:fillcolor=black:interp=bilinear');
        final plan = planner.plan(request(shx: 0.0, shy: 0.0));
        expect(plan.filterGraph, isEmpty);
        expect(plan.coreFilter, isEmpty);
        expect(plan.coreFilter, isNot(zeroCore));
      },
    );
  });
}
