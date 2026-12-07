import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = SmartblurPlanner();

  SmartblurRequest request({
    SmartblurPreset preset = SmartblurPreset.smartblurMild,
    int width = 320,
    int height = 180,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    double? lumaRadius,
    double? lumaStrength,
    int? lumaThreshold,
    double? chromaRadius,
    double? chromaStrength,
    int? chromaThreshold,
    SmartblurOutputIntent intent = SmartblurOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return SmartblurRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      lumaRadius: lumaRadius,
      lumaStrength: lumaStrength,
      lumaThreshold: lumaThreshold,
      chromaRadius: chromaRadius,
      chromaStrength: chromaStrength,
      chromaThreshold: chromaThreshold,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  SmartblurPreset customPreset({
    String id = 'custom_smartblur',
    double lumaRadius = 1.5,
    double lumaStrength = 0.75,
    int lumaThreshold = 0,
    double chromaRadius = 0.5,
    double chromaStrength = 0.5,
    int chromaThreshold = 0,
    bool reportOnly = false,
  }) {
    return SmartblurPreset(
      id: id,
      nameEn: 'Custom Soft Blur',
      nameZh: '自定义保边柔化',
      lumaRadius: lumaRadius,
      lumaStrength: lumaStrength,
      lumaThreshold: lumaThreshold,
      chromaRadius: chromaRadius,
      chromaStrength: chromaStrength,
      chromaThreshold: chromaThreshold,
      reportOnly: reportOnly,
    );
  }

  bool isLockedSmartblurGraph(String graph, {bool labeled = true}) {
    if (graph.isEmpty) {
      return true;
    }
    if (labeled && (!graph.startsWith('[0:v]') || !graph.endsWith('[vout]'))) {
      return false;
    }
    if (!graph.contains('smartblur=lr=')) {
      return false;
    }
    return graph.contains('ls=') &&
        graph.contains('lt=') &&
        graph.contains('cr=') &&
        graph.contains('cs=') &&
        graph.contains('ct=') &&
        !graph.contains('enable=') &&
        !RegExp(r'(^|[,;[\]])smartblur(,|\[|$)').hasMatch(graph) &&
        !RegExp(
          r'(^|[,;[\]])(gblur|dblur|boxblur|hqdn3d|avgblur)(=|,|\[|$)',
        ).hasMatch(graph);
  }

  const mildCore = 'smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0';
  const strongCore = 'smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0';
  const mildExport =
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]';
  const strongExport =
      '[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]';
  const mildPreview =
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=rgb24[vout]';
  const bareDefaultCore =
      'smartblur=lr=1:ls=1:lt=0:cr=-0.9:cs=-2:ct=-31';

  group('built-in presets', () {
    test('exposes three presets, default suggestion and byId lookups', () {
      expect(SmartblurPreset.builtInPresets, hasLength(3));
      expect(
        SmartblurPreset.byId(smartblurMildId),
        same(SmartblurPreset.smartblurMild),
      );
      expect(
        SmartblurPreset.byId(smartblurStrongId),
        same(SmartblurPreset.smartblurStrong),
      );
      expect(
        SmartblurPreset.byId(smartblurReportOnlyId),
        same(SmartblurPreset.reportOnlyPreset),
      );
      expect(smartblurReportOnlyId, 'report_only');
      expect(smartblurDefaultPresetId, smartblurMildId);
      expect(smartblurDefaultPresetId, 'smartblur_mild');
    });

    test('smartblur_mild locks the documented export graph', () {
      expect(smartblurMildExportGraph, mildExport);
      expect(smartblurMildCore, mildCore);
      expect(SmartblurPreset.smartblurMild.lumaRadius, 1.5);
      expect(SmartblurPreset.smartblurMild.lumaStrength, 0.75);
      expect(SmartblurPreset.smartblurMild.chromaRadius, 0.5);
      expect(SmartblurPreset.smartblurMild.chromaStrength, 0.5);
    });

    test('smartblur_strong locks the documented export graph', () {
      expect(smartblurStrongExportGraph, strongExport);
      expect(smartblurStrongCore, strongCore);
      expect(SmartblurPreset.smartblurStrong.lumaRadius, 2.5);
      expect(SmartblurPreset.smartblurStrong.lumaStrength, 1.0);
      expect(SmartblurPreset.smartblurStrong.chromaRadius, 1.0);
      expect(SmartblurPreset.smartblurStrong.chromaStrength, 0.8);
    });

    test('report_only keeps the report_only wire id and an empty graph', () {
      expect(SmartblurPreset.reportOnlyPreset.reportOnly, isTrue);
      expect(SmartblurPreset.reportOnlyPreset.id, 'report_only');
      expect(SmartblurPreset.reportOnlyPreset.hasZeroLumaStrength, isTrue);
    });

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => SmartblurPreset.byId('nope'),
        throwsA(
          isA<SmartblurException>().having(
            (e) => e.code,
            'code',
            SmartblurErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('planner filter graphs', () {
    test('smartblur_mild emits the locked labeled export graph', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.errorCode, isNull);
      expect(plan.coreFilter, mildCore);
      expect(plan.filterGraph, mildExport);
      expect(plan.exportFilterGraph, mildExport);
      expect(plan.previewFilterGraph, mildPreview);
      expect(plan.filterNames, ['smartblur', 'format']);
      expect(plan.outputWidth, 320);
      expect(plan.outputHeight, 180);
      expect(plan.outputFrameRate, 24.0);
      expect(plan.outputDurationSeconds, 2.0);
      expect(isLockedSmartblurGraph(plan.filterGraph), isTrue);
      expect(plan.filterGraph.contains('enable='), isFalse);
      expect(RegExp(r'(^|[,;[\]])smartblur(,|\[|$)').hasMatch(plan.filterGraph),
          isFalse);
    });

    test('smartblur_strong emits the locked labeled export graph', () {
      final plan = planner.plan(
        request(preset: SmartblurPreset.smartblurStrong),
      );
      expect(plan.filterGraph, strongExport);
      expect(plan.coreFilter, strongCore);
      expect(plan.lumaStrength, 1.0);
      expect(plan.chromaStrength, 0.8);
    });

    test('report_only emits empty graphs and echoes lr/ls/lt/cr/cs/ct', () {
      final plan = planner.plan(
        request(
          preset: SmartblurPreset.reportOnlyPreset,
          lumaRadius: 1.5,
          lumaStrength: 0.75,
          lumaThreshold: 0,
          chromaRadius: 0.5,
          chromaStrength: 0.5,
          chromaThreshold: 0,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.coreFilter, isEmpty);
      expect(plan.exportFilterGraph, isEmpty);
      expect(plan.previewFilterGraph, isEmpty);
      expect(plan.lumaRadius, 1.5);
      expect(plan.lumaStrength, 0.75);
      expect(plan.lumaThreshold, 0);
      expect(plan.chromaRadius, 0.5);
      expect(plan.chromaStrength, 0.5);
      expect(plan.chromaThreshold, 0);
      expect(plan.warnings.map((w) => w.code),
          contains(SmartblurWarningCode.reportOnlyEmpty));
      expect(plan.filterGraph, isNot(contains('smartblur')));
    });

    test('ls=0 emits insufficientSmartblurSpec and an empty graph', () {
      final plan = planner.plan(request(lumaStrength: 0.0));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, SmartblurErrorCode.insufficientSmartblurSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.coreFilter, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.lumaStrength, 0.0);
    });

    test('custom preset with ls=0 is insufficient, not a zero graph', () {
      final plan = planner.plan(
        request(preset: customPreset(lumaStrength: 0.0)),
      );
      expect(plan.errorCode, SmartblurErrorCode.insufficientSmartblurSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test('folded negative zero strength is treated as insufficient', () {
      final plan = planner.plan(request(lumaStrength: -0.0));
      expect(plan.errorCode, SmartblurErrorCode.insufficientSmartblurSpec);
      expect(plan.lumaStrength, 0.0);
      expect(plan.filterGraph, isEmpty);
    });

    test('ls=0 wins over out-of-range radius', () {
      final plan = planner.plan(
        request(lumaRadius: 0.05, lumaStrength: 0.0),
      );
      expect(plan.errorCode, SmartblurErrorCode.insufficientSmartblurSpec);
      expect(plan.filterGraph, isEmpty);
    });

    test('out-of-range luma radius emits invalidSmartblurSpec and is not clamped',
        () {
      final plan = planner.plan(request(lumaRadius: 5.1));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, SmartblurErrorCode.invalidSmartblurSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.lumaRadius, 5.1);
    });

    test('out-of-range luma strength emits invalidSmartblurSpec and is not clamped',
        () {
      final plan = planner.plan(request(lumaStrength: 1.1));
      expect(plan.errorCode, SmartblurErrorCode.invalidSmartblurSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.lumaStrength, 1.1);
    });

    test('boundary lr 0.1 and 5 with non-zero ls are accepted', () {
      final lo = planner.plan(request(lumaRadius: 0.1, lumaStrength: 0.5));
      expect(lo.ok, isTrue);
      expect(lo.coreFilter, contains('lr=0.1'));
      final hi = planner.plan(request(lumaRadius: 5.0, lumaStrength: -1.0));
      expect(hi.ok, isTrue);
      expect(hi.coreFilter, contains('lr=5'));
      expect(hi.coreFilter, contains('ls=-1'));
    });

    test('a request override is honoured and not auto-detected', () {
      final plan = planner.plan(
        request(
          lumaRadius: 2.0,
          lumaStrength: 0.5,
          chromaRadius: 1.0,
          chromaStrength: 0.25,
        ),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.coreFilter,
        'smartblur=lr=2:ls=0.5:lt=0:cr=1:cs=0.25:ct=0',
      );
      expect(
        plan.warnings.map((w) => w.code),
        contains(SmartblurWarningCode.declarationOverride),
      );
    });

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: SmartblurOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 3,
        ),
      );
      expect(plan.filterGraph, contains('format=rgb24'));
      expect(plan.filterGraph, contains('select=eq(n\\,3)'));
      expect(plan.filterNames, ['smartblur', 'format', 'select']);
    });

    test('planPreset convenience matches plan()', () {
      final a = planner.planPreset(
        smartblurMildId,
        width: 320,
        height: 180,
      );
      final b = planner.plan(request());
      expect(a.filterGraph, b.filterGraph);
      expect(a.toCanonicalJson(), b.toCanonicalJson());
    });

    test('repeated plans are byte-identical', () {
      final a = planner.plan(request());
      final b = planner.plan(request());
      expect(a.filterGraph, b.filterGraph);
      expect(a.toCanonicalJson(), b.toCanonicalJson());
    });

    test('honesty forbids detection, bare-smartblur identity, and substitutes',
        () {
      final plan = planner.plan(request());
      expect(plan.honesty, contains('bare smartblur'));
      expect(plan.honesty, contains('ls=0'));
      expect(plan.honesty, contains('gblur'));
      expect(plan.honesty, contains('dblur'));
      expect(plan.honesty, contains('boxblur'));
      expect(plan.honesty, contains('hqdn3d'));
      expect(plan.honesty, contains('avgblur'));
      expect(plan.honesty.toLowerCase(), isNot(contains('auto-detect')));
    });
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 321),
        throwsA(isA<SmartblurException>()),
      );
      expect(
        () => request(frameRate: 0.0),
        throwsA(isA<SmartblurException>()),
      );
      expect(
        () => request(durationSeconds: 0.0),
        throwsA(isA<SmartblurException>()),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(isA<SmartblurException>()),
      );
    });

    test('rejects NaN and infinite values with ArgumentError', () {
      expect(
        () => request(lumaRadius: double.nan),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => request(lumaStrength: double.infinity),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => customPreset(chromaStrength: double.negativeInfinity),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('fromJson rejects non-finite numbers with ArgumentError', () {
      final base = request().toJson();
      base['lumaRadius'] = 'not-a-number';
      expect(
        () => SmartblurRequest.fromJson(base),
        throwsA(isA<SmartblurException>()),
      );
      final encoded = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(request().toJson())) as Map<String, dynamic>,
      );
      encoded['lumaStrength'] = double.nan;
      expect(
        () => SmartblurRequest.fromJson(encoded),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('enum fromId rejects unknowns', () {
      expect(
        () => SmartblurOutputIntent.fromId('nope'),
        throwsA(isA<SmartblurException>()),
      );
      expect(
        () => SmartblurWarningCode.fromId('nope'),
        throwsA(isA<SmartblurException>()),
      );
    });
  });

  group('serialization', () {
    test('preset, request and plan round-trip through canonical JSON', () {
      final plan = planner.plan(request());
      final restored = SmartblurPlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(restored, plan);
      expect(restored.toCanonicalJson(), plan.toCanonicalJson());
      expect(restored.toMarkdown(), plan.toMarkdown());
    });

    test('out-of-range values survive JSON and stay empty graphs', () {
      final plan = planner.plan(request(lumaRadius: 9.0));
      final restored = SmartblurPlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(restored.lumaRadius, 9.0);
      expect(restored.errorCode, SmartblurErrorCode.invalidSmartblurSpec);
      expect(restored.filterGraph, isEmpty);
    });

    test('canonical JSON folds negative zero on duration and strength', () {
      final req = request(lumaStrength: -0.0);
      expect(req.lumaStrength, 0.0);
      final encoded = req.toCanonicalJson();
      expect(encoded.contains('-0'), isFalse);
    });
  });

  group('locked expression helper', () {
    test('compile helpers emit the documented locked graphs', () {
      expect(
        compileSmartblurCore(
          lumaRadius: 1.5,
          lumaStrength: 0.75,
          lumaThreshold: 0,
          chromaRadius: 0.5,
          chromaStrength: 0.5,
          chromaThreshold: 0,
        ),
        mildCore,
      );
      expect(
        compileSmartblurGraph(
          lumaRadius: 1.5,
          lumaStrength: 0.75,
          lumaThreshold: 0,
          chromaRadius: 0.5,
          chromaStrength: 0.5,
          chromaThreshold: 0,
          pixelFormat: 'yuv420p',
        ),
        mildExport,
      );
      expect(
        compileSmartblurGraph(
          lumaRadius: 2.5,
          lumaStrength: 1.0,
          lumaThreshold: 0,
          chromaRadius: 1.0,
          chromaStrength: 0.8,
          chromaThreshold: 0,
          pixelFormat: 'yuv420p',
        ),
        strongExport,
      );
    });

    test('formatSmartblurNumber keeps 0, 1, 1.5, 0.75 and 0.8 literally', () {
      expect(formatSmartblurNumber(0.0), '0');
      expect(formatSmartblurNumber(-0.0), '0');
      expect(formatSmartblurNumber(1.0), '1');
      expect(formatSmartblurNumber(1.5), '1.5');
      expect(formatSmartblurNumber(0.75), '0.75');
      expect(formatSmartblurNumber(0.8), '0.8');
      expect(formatSmartblurNumber(2.5), '2.5');
    });

    test(
      'helpers can format an ls=0 graph but the planner never emits it',
      () {
        final zeroCore = compileSmartblurCore(
          lumaRadius: 0.1,
          lumaStrength: 0.0,
          lumaThreshold: 0,
          chromaRadius: 0.5,
          chromaStrength: 0.5,
          chromaThreshold: 0,
        );
        expect(zeroCore, 'smartblur=lr=0.1:ls=0:lt=0:cr=0.5:cs=0.5:ct=0');
        final plan = planner.plan(request(lumaRadius: 0.1, lumaStrength: 0.0));
        expect(plan.filterGraph, isEmpty);
        expect(plan.coreFilter, isEmpty);
        expect(plan.coreFilter, isNot(zeroCore));
      },
    );

    test(
      'helpers can format the bare-smartblur default but report_only is empty',
      () {
        final bareDefault = compileSmartblurCore(
          lumaRadius: 1.0,
          lumaStrength: 1.0,
          lumaThreshold: 0,
          chromaRadius: -0.9,
          chromaStrength: -2.0,
          chromaThreshold: -31,
        );
        expect(bareDefault, bareDefaultCore);
        final plan = planner.plan(
          request(preset: SmartblurPreset.reportOnlyPreset),
        );
        expect(plan.filterGraph, isEmpty);
        expect(plan.coreFilter, isEmpty);
        expect(plan.coreFilter, isNot(bareDefault));
      },
    );
  });
}
