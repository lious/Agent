import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeinterlacePlanner();

  DeinterlaceRequest request({
    DeinterlacePreset preset = DeinterlacePreset.broadcastTff,
    int width = 320,
    int height = 240,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    bool interlacedDeclared = true,
    DeinterlaceParity? fieldParity,
    bool deintMarkedOnly = false,
    DeinterlaceOutputIntent intent = DeinterlaceOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return DeinterlaceRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      interlacedDeclared: interlacedDeclared,
      fieldParity: fieldParity,
      deintMarkedOnly: deintMarkedOnly,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  bool usesOnlyVerifiedFilters(String graph) {
    if (graph.isEmpty) {
      return true;
    }
    const verified = {'bwdif', 'yadif', 'format', 'select', 'eq', 'n'};
    final filterNames = RegExp(
      r'(?:^|[,;[\]])([A-Za-z][A-Za-z0-9_]*)(?==|,|\[|$)',
    ).allMatches(graph).map((match) => match.group(1)!);
    for (final name in filterNames) {
      if (!verified.contains(name)) {
        return false;
      }
    }
    return true;
  }

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(DeinterlacePreset.builtInPresets, hasLength(4));
      expect(DeinterlacePreset.builtInPresets.map((preset) => preset.id), [
        'broadcast_tff',
        'broadcast_bff',
        'archival_yadif',
        'report_only',
      ]);
      expect(
        DeinterlacePreset.byId('broadcast_tff'),
        DeinterlacePreset.broadcastTff,
      );
      expect(
        DeinterlacePreset.byId(' broadcast_bff '),
        DeinterlacePreset.broadcastBff,
      );
      expect(
        DeinterlacePreset.byId('archival_yadif'),
        DeinterlacePreset.archivalYadif,
      );
      expect(DeinterlacePreset.byId('report_only'), DeinterlacePreset.reportOnlyPreset);
    });

    test('broadcast_tff is bwdif send_frame tff all', () {
      const preset = DeinterlacePreset.broadcastTff;
      expect(preset.engine, DeinterlaceEngine.bwdif);
      expect(preset.mode, DeinterlaceMode.sendFrame);
      expect(preset.parity, DeinterlaceParity.tff);
      expect(preset.deint, DeinterlaceDeint.all);
      expect(preset.reportOnly, isFalse);
      expect(
        preset.filterExpression,
        'bwdif=mode=send_frame:parity=tff:deint=all',
      );
    });

    test('broadcast_bff is bwdif send_frame bff all', () {
      const preset = DeinterlacePreset.broadcastBff;
      expect(preset.engine, DeinterlaceEngine.bwdif);
      expect(preset.parity, DeinterlaceParity.bff);
      expect(
        preset.filterExpression,
        'bwdif=mode=send_frame:parity=bff:deint=all',
      );
    });

    test('archival_yadif is yadif send_frame auto all', () {
      const preset = DeinterlacePreset.archivalYadif;
      expect(preset.engine, DeinterlaceEngine.yadif);
      expect(preset.mode, DeinterlaceMode.sendFrame);
      expect(preset.parity, DeinterlaceParity.auto);
      expect(
        preset.filterExpression,
        'yadif=mode=send_frame:parity=auto:deint=all',
      );
    });

    test('report_only has empty filter expression', () {
      const preset = DeinterlacePreset.reportOnlyPreset;
      expect(preset.reportOnly, isTrue);
      expect(preset.filterExpression, isEmpty);
    });

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => DeinterlacePreset.byId('not_a_preset'),
        throwsA(
          isA<DeinterlaceException>().having(
            (error) => error.code,
            'code',
            DeinterlaceErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('planner filter graphs', () {
    test('broadcast_tff export graph uses verified bwdif expression', () {
      final plan = planner.plan(request());
      expect(plan.coreFilter, 'bwdif=mode=send_frame:parity=tff:deint=all');
      expect(plan.exportFilterGraph, 'bwdif=mode=send_frame:parity=tff:deint=all,format=yuv420p');
      expect(plan.filterGraph, plan.exportFilterGraph);
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterNames, ['bwdif', 'format']);
      expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
      expect(plan.outputDurationSeconds, 2.0);
      expect(plan.width, 320);
      expect(plan.height, 240);
    });

    test('broadcast_bff and archival_yadif emit documented cores', () {
      final bff = planner.plan(request(preset: DeinterlacePreset.broadcastBff));
      expect(bff.coreFilter, 'bwdif=mode=send_frame:parity=bff:deint=all');
      final yadif = planner.plan(
        request(preset: DeinterlacePreset.archivalYadif),
      );
      expect(yadif.coreFilter, 'yadif=mode=send_frame:parity=auto:deint=all');
      expect(yadif.filterNames.first, 'yadif');
    });

    test('report_only with undeclared interlaced emits empty graphs', () {
      final plan = planner.plan(
        request(
          preset: DeinterlacePreset.reportOnlyPreset,
          interlacedDeclared: false,
        ),
      );
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph, isEmpty);
      expect(plan.exportFilterGraph, isEmpty);
      expect(plan.previewFilterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.reportOnly, isTrue);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterNames, isEmpty);
      expect(
        plan.warnings.map((warning) => warning.code),
        containsAll([
          DeinterlaceWarningCode.reportOnlyEmpty,
          DeinterlaceWarningCode.interlacedUndeclared,
        ]),
      );
    });

    test('report_only with declared interlaced still empties the graph', () {
      final plan = planner.plan(
        request(preset: DeinterlacePreset.reportOnlyPreset),
      );
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
    });

    test('parity override and deintMarkedOnly change the core filter', () {
      final plan = planner.plan(
        request(
          fieldParity: DeinterlaceParity.bff,
          deintMarkedOnly: true,
        ),
      );
      expect(plan.coreFilter, 'bwdif=mode=send_frame:parity=bff:deint=interlaced');
      expect(plan.parity, DeinterlaceParity.bff);
      expect(plan.deint, DeinterlaceDeint.interlaced);
      expect(
        plan.warnings.map((warning) => warning.code),
        containsAll([
          DeinterlaceWarningCode.parityOverride,
          DeinterlaceWarningCode.deintMarkedOnly,
        ]),
      );
    });

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: DeinterlaceOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 3,
        ),
      );
      expect(plan.filterGraph, plan.previewFilterGraph);
      expect(plan.outputPixelFormat, 'rgb24');
      expect(
        plan.previewFilterGraph,
        'bwdif=mode=send_frame:parity=tff:deint=all,format=rgb24,select=eq(n\\,3)',
      );
      expect(plan.filterNames, ['bwdif', 'format', 'select']);
      expect(usesOnlyVerifiedFilters(plan.previewFilterGraph), isTrue);
    });

    test('undeclared interlaced repair preset warns but still emits', () {
      final plan = planner.plan(request(interlacedDeclared: false));
      expect(plan.appliedFilter, isTrue);
      expect(plan.coreFilter, startsWith('bwdif='));
      expect(
        plan.warnings.map((warning) => warning.code),
        contains(DeinterlaceWarningCode.interlacedUndeclared),
      );
    });

    test('planPreset convenience matches plan()', () {
      final viaHelper = planner.planPreset(
        'archival_yadif',
        width: 640,
        height: 360,
        durationSeconds: 1.5,
        frameRate: 25.0,
      );
      final viaRequest = planner.plan(
        request(
          preset: DeinterlacePreset.archivalYadif,
          width: 640,
          height: 360,
          durationSeconds: 1.5,
          frameRate: 25.0,
        ),
      );
      expect(viaHelper.toCanonicalJson(), viaRequest.toCanonicalJson());
    });

    test('repeated plans are byte-identical', () {
      final a = planner.plan(request());
      final b = planner.plan(request());
      expect(a.toCanonicalJson(), b.toCanonicalJson());
      expect(a, b);
    });

    test('honesty states no forged detection timestamps', () {
      final plan = planner.plan(request());
      expect(plan.honesty, contains('does not invent field-order detection'));
      expect(plan.toMarkdown(), contains('Honesty:'));
      expect(plan.toJson().containsKey('detectedAt'), isFalse);
      expect(plan.toCanonicalJson(), isNot(contains('detectedAt')));
    });
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 321),
        throwsA(
          isA<DeinterlaceException>().having(
            (error) => error.code,
            'code',
            DeinterlaceErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => request(frameRate: 0),
        throwsA(isA<DeinterlaceException>()),
      );
      expect(
        () => request(durationSeconds: double.nan),
        throwsA(isA<DeinterlaceException>()),
      );
      expect(
        () => request(durationSeconds: double.infinity),
        throwsA(isA<DeinterlaceException>()),
      );
    });

    test('rejects yadif-only mode on bwdif', () {
      expect(
        () => DeinterlacePreset(
          id: 'bad',
          nameEn: 'Bad',
          nameZh: '坏',
          engine: DeinterlaceEngine.bwdif,
          mode: DeinterlaceMode.sendFrameNospatial,
          parity: DeinterlaceParity.auto,
          deint: DeinterlaceDeint.all,
        ),
        throwsA(
          isA<DeinterlaceException>().having(
            (error) => error.code,
            'code',
            DeinterlaceErrorCode.unsupportedMode,
          ),
        ),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      // -0.0 is folded to 0.0 by canonicalDouble, then rejected by the
      // positive duration lower bound (never serialized as -0.0).
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(isA<DeinterlaceException>()),
      );
      final plan = planner.plan(request(durationSeconds: 1.0));
      expect(plan.toCanonicalJson(), isNot(contains('-0')));
    });

    test('enum fromId rejects unknowns', () {
      expect(
        () => DeinterlaceEngine.fromId('hqdn3d'),
        throwsA(isA<DeinterlaceException>()),
      );
      expect(
        () => DeinterlaceMode.fromId('blur'),
        throwsA(isA<DeinterlaceException>()),
      );
      expect(
        () => DeinterlaceParity.fromId('middle'),
        throwsA(isA<DeinterlaceException>()),
      );
    });
  });

  group('serialization', () {
    test('preset and request round-trip through canonical JSON', () {
      for (final preset in DeinterlacePreset.builtInPresets) {
        final restored = DeinterlacePreset.fromJson(
          jsonDecode(preset.toCanonicalJson()),
        );
        expect(restored, preset);
        expect(restored.toCanonicalJson(), preset.toCanonicalJson());
      }
      final original = request(
        preset: DeinterlacePreset.archivalYadif,
        fieldParity: DeinterlaceParity.tff,
        deintMarkedOnly: true,
        generatePreviewFrame: true,
        previewFrameIndex: 2,
        intent: DeinterlaceOutputIntent.preview,
      );
      final restored = DeinterlaceRequest.fromJson(
        jsonDecode(original.toCanonicalJson()),
      );
      expect(restored, original);
    });

    test('plan round-trip preserves graphs and warnings', () {
      final plan = planner.plan(
        request(
          interlacedDeclared: false,
          fieldParity: DeinterlaceParity.auto,
        ),
      );
      final restored = DeinterlacePlan.fromJson(
        jsonDecode(plan.toCanonicalJson()),
      );
      expect(restored, plan);
      expect(restored.toCanonicalJson(), plan.toCanonicalJson());
      expect(restored.warnings, isNotEmpty);
    });

    test('custom preset JSON restores non-builtin ids', () {
      final custom = DeinterlacePreset(
        id: 'custom_yadif_field',
        nameEn: 'Custom Yadif Field',
        nameZh: '自定义场输出',
        engine: DeinterlaceEngine.yadif,
        mode: DeinterlaceMode.sendField,
        parity: DeinterlaceParity.bff,
        deint: DeinterlaceDeint.interlaced,
      );
      final restored = DeinterlacePreset.fromJson(
        jsonDecode(custom.toCanonicalJson()),
      );
      expect(restored, custom);
      final plan = planner.plan(request(preset: custom));
      expect(
        plan.coreFilter,
        'yadif=mode=send_field:parity=bff:deint=interlaced',
      );
    });

    test('missing JSON fields throw missingField', () {
      expect(
        () => DeinterlaceRequest.fromJson({'width': 320}),
        throwsA(
          isA<DeinterlaceException>().having(
            (error) => error.code,
            'code',
            DeinterlaceErrorCode.missingField,
          ),
        ),
      );
    });
  });
}
