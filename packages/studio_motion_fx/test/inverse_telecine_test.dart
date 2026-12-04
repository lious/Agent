import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = InverseTelecinePlanner();

  InverseTelecineRequest request({
    InverseTelecinePreset preset = InverseTelecinePreset.ivtc23Tff,
    int width = 320,
    int height = 180,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    bool telecineDeclared = false,
    InverseTelecineFieldOrder? fieldOrder,
    String? declaredFieldOrder,
    InverseTelecineOutputIntent intent = InverseTelecineOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return InverseTelecineRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      telecineDeclared: telecineDeclared,
      fieldOrder: fieldOrder,
      declaredFieldOrder: declaredFieldOrder,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  InverseTelecinePreset undeclaredPreset() {
    return InverseTelecinePreset(
      id: 'custom_undeclared',
      nameEn: 'Custom Undeclared',
      nameZh: '未声明规格',
    );
  }

  InverseTelecinePreset customTffPreset() {
    return InverseTelecinePreset(
      id: 'custom_23_tff',
      nameEn: 'Custom 2:3 TFF',
      nameZh: '自定义 2:3 顶场',
      fieldOrder: InverseTelecineFieldOrder.tff,
      telecineDeclared: true,
    );
  }

  bool isLockedIvtcGraph(String graph, {bool labeled = true}) {
    if (graph.isEmpty) {
      return true;
    }
    if (labeled && (!graph.startsWith('[0:v]') || !graph.endsWith('[vout]'))) {
      return false;
    }
    if (!graph.contains('fieldmatch=order=tff') &&
        !graph.contains('fieldmatch=order=bff')) {
      return false;
    }
    return graph.contains('mode=pc') &&
        graph.contains('decimate=cycle=5') &&
        !graph.contains('order=auto') &&
        !graph.contains('enable=') &&
        !RegExp(
          r'(^|[,;[\]])(fps|setpts|minterpolate|bwdif|yadif|detelecine)(=|,|\[|$)',
        ).hasMatch(graph);
  }

  const tffCore = 'fieldmatch=order=tff:mode=pc,decimate=cycle=5';
  const bffCore = 'fieldmatch=order=bff:mode=pc,decimate=cycle=5';
  const tffExport =
      '[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout]';
  const bffExport =
      '[0:v]fieldmatch=order=bff:mode=pc,decimate=cycle=5,format=yuv420p[vout]';
  const tffPreview =
      '[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=rgb24[vout]';

  group('built-in presets', () {
    test('exposes three presets and byId lookups', () {
      expect(InverseTelecinePreset.builtInPresets, hasLength(3));
      expect(
        InverseTelecinePreset.byId(ivtc23TffId),
        same(InverseTelecinePreset.ivtc23Tff),
      );
      expect(
        InverseTelecinePreset.byId(ivtc23BffId),
        same(InverseTelecinePreset.ivtc23Bff),
      );
      expect(
        InverseTelecinePreset.byId(inverseTelecineReportOnlyId),
        same(InverseTelecinePreset.reportOnlyPreset),
      );
      expect(inverseTelecineReportOnlyId, 'report_only');
      expect(ivtc23TffId, 'ivtc_23_tff');
      expect(ivtc23BffId, 'ivtc_23_bff');
      expect(inverseTelecineCycle, 5);
      expect(inverseTelecineLockedMode, InverseTelecineMatchMode.pc);
    });

    test('ivtc_23_tff locks the documented TFF export graph', () {
      final preset = InverseTelecinePreset.ivtc23Tff;
      expect(preset.telecineDeclared, isTrue);
      expect(preset.fieldOrder, InverseTelecineFieldOrder.tff);
      expect(preset.reportOnly, isFalse);
      expect(preset.matchMode, InverseTelecineMatchMode.pc);
      expect(preset.cycle, 5);
      expect(preset.filterExpression, tffCore);
      expect(preset.exportFilterGraph, tffExport);
      expect(preset.exportFilterGraph, ivtc23TffExportGraph);
    });

    test('ivtc_23_bff locks the documented BFF export graph', () {
      final preset = InverseTelecinePreset.ivtc23Bff;
      expect(preset.telecineDeclared, isTrue);
      expect(preset.fieldOrder, InverseTelecineFieldOrder.bff);
      expect(preset.filterExpression, bffCore);
      expect(preset.exportFilterGraph, bffExport);
      expect(preset.exportFilterGraph, ivtc23BffExportGraph);
    });

    test('report_only keeps the report_only wire id and an empty graph', () {
      final preset = InverseTelecinePreset.reportOnlyPreset;
      expect(preset.id, 'report_only');
      expect(preset.reportOnly, isTrue);
      expect(preset.telecineDeclared, isFalse);
      expect(preset.fieldOrder, isNull);
      expect(preset.filterExpression, isEmpty);
      expect(preset.exportFilterGraph, isEmpty);
    });

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => InverseTelecinePreset.byId('not_a_preset'),
        throwsA(
          isA<InverseTelecineException>().having(
            (error) => error.code,
            'code',
            InverseTelecineErrorCode.unknownPreset,
          ),
        ),
      );
    });

    test('custom presets reject untested cycle or match mode', () {
      expect(
        () => InverseTelecinePreset(
          id: 'custom_cycle',
          nameEn: 'Custom Cycle',
          nameZh: '自定义周期',
          cycle: 4,
        ),
        throwsA(
          isA<InverseTelecineException>().having(
            (error) => error.code,
            'code',
            InverseTelecineErrorCode.invalidField,
          ),
        ),
      );
    });
  });

  group('planner filter graphs', () {
    test('ivtc_23_tff emits the locked labeled export graph', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.reportOnly, isFalse);
      expect(plan.errorCode, isNull);
      expect(plan.coreFilter, tffCore);
      expect(plan.filterGraph, tffExport);
      expect(plan.exportFilterGraph, tffExport);
      expect(plan.previewFilterGraph, tffPreview);
      expect(plan.fieldOrder, InverseTelecineFieldOrder.tff);
      expect(plan.cycle, 5);
      expect(plan.matchMode, InverseTelecineMatchMode.pc);
      expect(plan.pattern, '23');
      expect(plan.outputWidth, 320);
      expect(plan.outputHeight, 180);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.sourceFrameRate, 30.0);
      expect(plan.outputFrameRate, 24.0);
      expect(plan.filterNames, ['fieldmatch', 'decimate', 'format']);
      expect(isLockedIvtcGraph(plan.exportFilterGraph), isTrue);
    });

    test('ivtc_23_bff emits the locked labeled export graph', () {
      final plan = planner.plan(
        request(preset: InverseTelecinePreset.ivtc23Bff),
      );
      expect(plan.filterGraph, bffExport);
      expect(plan.coreFilter, bffCore);
      expect(plan.fieldOrder, InverseTelecineFieldOrder.bff);
      expect(plan.outputFrameRate, 24.0);
      expect(isLockedIvtcGraph(plan.filterGraph), isTrue);
    });

    test(
      'applied graphs never omit order, use auto, or append forbidden filters',
      () {
        for (final preset in [
          InverseTelecinePreset.ivtc23Tff,
          InverseTelecinePreset.ivtc23Bff,
        ]) {
          final plan = planner.plan(request(preset: preset));
          expect(
            isLockedIvtcGraph(plan.coreFilter, labeled: false),
            isTrue,
            reason: plan.coreFilter,
          );
          for (final graph in [
            plan.filterGraph,
            plan.exportFilterGraph,
            plan.previewFilterGraph,
          ]) {
            expect(isLockedIvtcGraph(graph), isTrue, reason: graph);
            expect(graph.contains('order=auto'), isFalse);
            expect(graph.contains('fieldmatch=order='), isTrue);
          }
        }
      },
    );

    test('report_only emits empty graphs and echoes field order and cycle', () {
      final plan = planner.plan(
        request(
          preset: InverseTelecinePreset.reportOnlyPreset,
          fieldOrder: InverseTelecineFieldOrder.tff,
          telecineDeclared: true,
        ),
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
      expect(plan.fieldOrder, InverseTelecineFieldOrder.tff);
      expect(plan.cycle, 5);
      expect(plan.outputFrameRate, 30.0);
      expect(plan.outputDurationSeconds, 2.0);
      expect(
        plan.warnings.map((item) => item.code),
        contains(InverseTelecineWarningCode.reportOnlyEmpty),
      );
      expect(plan.declarationSummary, contains('fieldOrder=tff'));
      expect(plan.declarationSummary, contains('cycle=5'));
    });

    test('report_only does not invent a field order when none is declared', () {
      final plan = planner.plan(
        request(preset: InverseTelecinePreset.reportOnlyPreset),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.fieldOrder, isNull);
      expect(plan.declarationSummary, contains('fieldOrder=(undeclared)'));
    });

    test(
      'missing telecine and field-order declarations emit insufficientIvtcSpec',
      () {
        final plan = planner.plan(request(preset: undeclaredPreset()));
        expect(plan.ok, isFalse);
        expect(plan.errorCode, InverseTelecineErrorCode.insufficientIvtcSpec);
        expect(plan.appliedFilter, isFalse);
        expect(plan.pixelsUnchanged, isTrue);
        expect(plan.filterGraph, isEmpty);
        expect(plan.exportFilterGraph, isEmpty);
        expect(plan.coreFilter, isEmpty);
        expect(plan.outputFrameRate, 30.0);
        expect(
          plan.warnings.map((item) => item.code),
          contains(InverseTelecineWarningCode.insufficientIvtcSpec),
        );
        expect(plan.filterGraph.contains('fieldmatch'), isFalse);
        expect(plan.filterGraph.contains('detelecine'), isFalse);
      },
    );

    test('telecine declared without a field order is still insufficient', () {
      final plan = planner.plan(
        request(preset: undeclaredPreset(), telecineDeclared: true),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, InverseTelecineErrorCode.insufficientIvtcSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test('illegal field-order tokens emit invalidIvtcSpec, not order=auto', () {
      final plan = planner.plan(
        request(
          preset: InverseTelecinePreset.ivtc23Tff,
          declaredFieldOrder: 'auto',
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, InverseTelecineErrorCode.invalidIvtcSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.fieldOrder, isNull);
      expect(plan.request.illegalFieldOrderToken, 'auto');
      expect(
        plan.warnings.map((item) => item.code),
        contains(InverseTelecineWarningCode.invalidIvtcSpec),
      );
      expect(plan.filterGraph.contains('order=auto'), isFalse);
    });

    test('a wrong but legal field-order override is honoured, not guessed', () {
      final plan = planner.plan(
        request(
          preset: InverseTelecinePreset.ivtc23Tff,
          fieldOrder: InverseTelecineFieldOrder.bff,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, bffExport);
      expect(plan.fieldOrder, InverseTelecineFieldOrder.bff);
      expect(
        plan.warnings.map((item) => item.code),
        contains(InverseTelecineWarningCode.fieldOrderOverride),
      );
    });

    test(
      'a custom 2:3 preset with a declared order emits the locked graph',
      () {
        final plan = planner.plan(request(preset: customTffPreset()));
        expect(plan.ok, isTrue);
        expect(plan.filterGraph, tffExport);
      },
    );

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: InverseTelecineOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 3,
        ),
      );
      expect(plan.filterGraph, contains('format=rgb24'));
      expect(plan.filterGraph, contains(r'select=eq(n\,3)'));
      expect(plan.filterGraph.startsWith('[0:v]'), isTrue);
      expect(plan.filterGraph.endsWith('[vout]'), isTrue);
      expect(plan.outputPixelFormat, 'rgb24');
      expect(plan.filterNames, ['fieldmatch', 'decimate', 'format', 'select']);
      expect(isLockedIvtcGraph(plan.filterGraph), isTrue);
    });

    test('planPreset convenience matches plan()', () {
      final direct = planner.plan(request());
      final viaId = planner.planPreset(
        ivtc23TffId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 30.0,
      );
      expect(viaId, direct);
    });

    test('repeated plans are byte-identical', () {
      final first = planner.plan(request());
      final second = planner.plan(request());
      expect(second.toCanonicalJson(), first.toCanonicalJson());
      expect(second, first);
    });

    test('honesty forbids detection and forbidden substitute filters', () {
      final plan = planner.plan(request());
      expect(plan.honesty, contains('never auto or omitted'));
      expect(plan.honesty, contains('does not invent field-order'));
      expect(plan.honesty, contains('does not read a container field_order'));
      expect(plan.honesty, contains('does not run FFmpeg'));
      expect(plan.honesty, contains('detelecine'));
      expect(plan.toMarkdown(), contains(tffExport));
      expect(plan.toMarkdown(), contains('Honesty:'));
    });
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 321),
        throwsA(
          isA<InverseTelecineException>().having(
            (error) => error.code,
            'code',
            InverseTelecineErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => request(frameRate: 0.0),
        throwsA(isA<InverseTelecineException>()),
      );
      expect(
        () => request(durationSeconds: 0.0),
        throwsA(isA<InverseTelecineException>()),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(
          isA<InverseTelecineException>().having(
            (error) => error.message,
            'message',
            contains('must be in'),
          ),
        ),
      );
    });

    test('rejects NaN and infinite frame rates', () {
      expect(
        () => request(frameRate: double.nan),
        throwsA(isA<InverseTelecineException>()),
      );
      expect(
        () => request(frameRate: double.infinity),
        throwsA(isA<InverseTelecineException>()),
      );
    });

    test(
      'fromJson rejects integers outside the dart2js-safe integer range',
      () {
        final payload =
            jsonDecode(request().toCanonicalJson()) as Map<String, dynamic>;
        payload['width'] = (1 << 53);
        expect(
          () => InverseTelecineRequest.fromJson(payload),
          throwsA(
            isA<InverseTelecineException>().having(
              (error) => error.code,
              'code',
              InverseTelecineErrorCode.invalidField,
            ),
          ),
        );
      },
    );

    test('enum fromId rejects unknowns and has no auto value', () {
      expect(
        () => InverseTelecineFieldOrder.fromId('auto'),
        throwsA(
          isA<InverseTelecineException>().having(
            (error) => error.code,
            'code',
            InverseTelecineErrorCode.invalidIvtcSpec,
          ),
        ),
      );
      expect(InverseTelecineFieldOrder.tryFromId('auto'), isNull);
      expect(InverseTelecineFieldOrder.values.map((item) => item.id), [
        'tff',
        'bff',
      ]);
      expect(
        () => InverseTelecineOutputIntent.fromId('delivery'),
        throwsA(isA<InverseTelecineException>()),
      );
      expect(
        () => InverseTelecineWarningCode.fromId('not_a_warning'),
        throwsA(isA<InverseTelecineException>()),
      );
    });
  });

  group('serialization', () {
    test('preset, request and plan round-trip through canonical JSON', () {
      final plan = planner.plan(request());
      final encoded = plan.toCanonicalJson();
      final decoded = InverseTelecinePlan.fromJson(jsonDecode(encoded));
      expect(decoded, plan);
      expect(decoded.toCanonicalJson(), encoded);
      final keys = (jsonDecode(encoded) as Map<String, dynamic>).keys.toList();
      final sorted = [...keys]..sort();
      expect(keys, sorted);
    });

    test('illegal field-order tokens survive JSON and stay empty graphs', () {
      final original = planner.plan(request(declaredFieldOrder: 'auto'));
      final decoded = InverseTelecinePlan.fromJson(
        jsonDecode(original.toCanonicalJson()),
      );
      expect(decoded.ok, isFalse);
      expect(decoded.errorCode, InverseTelecineErrorCode.invalidIvtcSpec);
      expect(decoded.filterGraph, isEmpty);
      expect(decoded.request.illegalFieldOrderToken, 'auto');
    });

    test('canonical JSON folds negative zero on duration and rate', () {
      final encoded = request().toCanonicalJson();
      expect(encoded.contains('-0.0'), isFalse);
    });
  });

  group('locked expression helper', () {
    test('compile helpers emit the documented TFF and BFF graphs', () {
      expect(
        compileInverseTelecineCore(fieldOrder: InverseTelecineFieldOrder.tff),
        tffCore,
      );
      expect(
        compileInverseTelecineGraph(
          fieldOrder: InverseTelecineFieldOrder.tff,
          pixelFormat: 'yuv420p',
        ),
        tffExport,
      );
      expect(
        compileInverseTelecineGraph(
          fieldOrder: InverseTelecineFieldOrder.bff,
          pixelFormat: 'yuv420p',
        ),
        bffExport,
      );
      expect(inverseTelecineOutputFrameRate(30.0), 24.0);
      expect(inverseTelecineOutputFrameRate(-0.0), 0.0);
    });

    test('output pads are the locked [vout] label, not a deinterlace pad', () {
      expect(inverseTelecineInputPad, '0:v');
      expect(inverseTelecineOutputPad, 'vout');
      expect(tffExport, isNot(contains('[deint]')));
      expect(tffExport, isNot(contains('[deinterlace]')));
    });
  });
}
