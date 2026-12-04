import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = ChromaKeyPlanner();

  ChromaKeyRequest request({
    ChromaKeyPreset preset = ChromaKeyPreset.studioGreen,
    ChromaKeyBackground? background,
    int width = 320,
    int height = 240,
    double frameRate = 30.0,
    ChromaKeyOutputIntent intent = ChromaKeyOutputIntent.export,
    bool generatePreviewFrame = true,
    int previewFrameIndex = 0,
  }) {
    return ChromaKeyRequest(
      preset: preset,
      background: background ?? ChromaKeyBackground.defaultSolid,
      width: width,
      height: height,
      frameRate: frameRate,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(ChromaKeyPreset.builtInPresets, hasLength(4));
      expect(
        ChromaKeyPreset.builtInPresets.map((item) => item.id).toList(),
        [
          'studio_green',
          'studio_blue',
          'uneven_green',
          'hair_edge_safe',
        ],
      );
      expect(ChromaKeyPreset.byId('studio_green'), ChromaKeyPreset.studioGreen);
      expect(ChromaKeyPreset.byId(' studio_blue '), ChromaKeyPreset.studioBlue);
      expect(ChromaKeyPreset.byId('uneven_green'), ChromaKeyPreset.unevenGreen);
      expect(
        ChromaKeyPreset.byId('hair_edge_safe'),
        ChromaKeyPreset.hairEdgeSafe,
      );
    });

    test('studio_green and studio_blue differ in screen color and kind', () {
      const green = ChromaKeyPreset.studioGreen;
      const blue = ChromaKeyPreset.studioBlue;
      expect(green.screenKind, ChromaKeyScreenKind.green);
      expect(blue.screenKind, ChromaKeyScreenKind.blue);
      expect(green.screenColor, ChromaKeyRgb.studioGreen);
      expect(blue.screenColor, ChromaKeyRgb.studioBlue);
      expect(green.screenColor.ffmpegColor, '0x00FF00');
      expect(blue.screenColor.ffmpegColor, '0x0000FF');
      expect(green.similarity, blue.similarity);
      expect(green.blend, blue.blend);
      expect(green.despillType, ChromaKeyDespillType.green);
      expect(blue.despillType, ChromaKeyDespillType.blue);
    });

    test('uneven_green uses a wider key and stronger choke / despill', () {
      const studio = ChromaKeyPreset.studioGreen;
      const uneven = ChromaKeyPreset.unevenGreen;
      expect(uneven.screenKind, ChromaKeyScreenKind.green);
      expect(uneven.similarity, greaterThan(studio.similarity));
      expect(uneven.edgeShrink, greaterThan(studio.edgeShrink));
      expect(uneven.edgeShrinkPixels, greaterThan(studio.edgeShrinkPixels));
      expect(uneven.despillStrength, greaterThan(studio.despillStrength));
    });

    test('hair_edge_safe uses a softer blend to reduce hair cut-off', () {
      const studio = ChromaKeyPreset.studioGreen;
      const hair = ChromaKeyPreset.hairEdgeSafe;
      expect(hair.screenKind, ChromaKeyScreenKind.green);
      expect(hair.blend, greaterThan(studio.blend));
      expect(hair.similarity, lessThan(studio.similarity));
      expect(hair.edgeShrink, lessThan(studio.edgeShrink));
    });

    test('each built-in preset survives canonical JSON round-trip', () {
      for (final preset in ChromaKeyPreset.builtInPresets) {
        final encoded = preset.toCanonicalJson();
        final restored = ChromaKeyPreset.fromJson(_decodeObject(encoded));
        expect(restored, preset);
        expect(restored.toCanonicalJson(), encoded);
        final keys = _topLevelKeys(encoded);
        expect(keys, List<String>.from(keys)..sort());
      }
    });

    test('byId rejects an empty or unknown id', () {
      expect(
        () => ChromaKeyPreset.byId(''),
        throwsA(
          isA<ChromaKeyException>().having(
            (error) => error.code,
            'code',
            ChromaKeyErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => ChromaKeyPreset.byId('not_a_preset'),
        throwsA(
          isA<ChromaKeyException>().having(
            (error) => error.code,
            'code',
            ChromaKeyErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('parameter guardrails', () {
    test('accepts a custom RGB screen color and validated parameters', () {
      final preset = ChromaKeyPreset(
        id: 'custom_teal',
        nameEn: 'Custom Teal',
        nameZh: '自定义青绿',
        screenKind: ChromaKeyScreenKind.custom,
        screenColor: ChromaKeyRgb(r: 0, g: 180, b: 140),
        similarity: 0.33,
        blend: 0.15,
        edgeShrink: 0.4,
        despillStrength: 0.55,
      );
      expect(preset.screenColor.ffmpegColor, '0x00B48C');
      expect(preset.despillType, ChromaKeyDespillType.green);
      expect(preset.edgeShrinkPixels, 3);
      expect(preset.toCanonicalJson(), preset.toCanonicalJson());
    });

    test('rejects out-of-range similarity, blend, shrink and despill', () {
      ChromaKeyPreset build({
        double similarity = 0.3,
        double blend = 0.1,
        double edgeShrink = 0.2,
        double despillStrength = 0.4,
      }) {
        return ChromaKeyPreset(
          id: 'custom',
          nameEn: 'Custom',
          nameZh: '自定义',
          screenKind: ChromaKeyScreenKind.custom,
          screenColor: ChromaKeyRgb.studioGreen,
          similarity: similarity,
          blend: blend,
          edgeShrink: edgeShrink,
          despillStrength: despillStrength,
        );
      }

      expect(() => build(similarity: 0.0), throwsA(isA<ChromaKeyException>()));
      expect(() => build(similarity: 1.1), throwsA(isA<ChromaKeyException>()));
      expect(
        () => build(similarity: double.nan),
        throwsA(isA<ChromaKeyException>()),
      );
      expect(
        () => build(similarity: double.infinity),
        throwsA(isA<ChromaKeyException>()),
      );
      expect(() => build(blend: -0.01), throwsA(isA<ChromaKeyException>()));
      expect(() => build(blend: 1.01), throwsA(isA<ChromaKeyException>()));
      expect(() => build(edgeShrink: 1.5), throwsA(isA<ChromaKeyException>()));
      expect(
        () => build(despillStrength: double.negativeInfinity),
        throwsA(isA<ChromaKeyException>()),
      );
      expect(
        () => ChromaKeyPreset(
          id: '  ',
          nameEn: 'Custom',
          nameZh: '自定义',
          screenKind: ChromaKeyScreenKind.custom,
          screenColor: ChromaKeyRgb.studioGreen,
          similarity: 0.3,
          blend: 0.1,
          edgeShrink: 0.2,
          despillStrength: 0.4,
        ),
        throwsA(isA<ChromaKeyException>()),
      );
    });

    test('rejects illegal RGB channels and odd output dimensions', () {
      expect(
        () => ChromaKeyRgb(r: -1, g: 0, b: 0),
        throwsA(isA<ChromaKeyException>()),
      );
      expect(
        () => ChromaKeyRgb(r: 0, g: 256, b: 0),
        throwsA(isA<ChromaKeyException>()),
      );
      expect(
        () => request(width: 321, height: 240),
        throwsA(isA<ChromaKeyException>()),
      );
      expect(
        () => request(width: 0, height: 240),
        throwsA(isA<ChromaKeyException>()),
      );
      expect(() => request(frameRate: 0.0), throwsA(isA<ChromaKeyException>()));
      expect(
        () => request(previewFrameIndex: -1),
        throwsA(isA<ChromaKeyException>()),
      );
      expect(
        () => ChromaKeyBackground.secondInput('  '),
        throwsA(isA<ChromaKeyException>()),
      );
    });

    test('folds -0.0 on unit-range parameters', () {
      final preset = ChromaKeyPreset(
        id: 'zero_blend',
        nameEn: 'Zero Blend',
        nameZh: '零混合',
        screenKind: ChromaKeyScreenKind.green,
        screenColor: ChromaKeyRgb.studioGreen,
        similarity: 0.3,
        blend: -0.0,
        edgeShrink: -0.0,
        despillStrength: -0.0,
      );
      expect(preset.blend, 0.0);
      expect(preset.blend.isNegative, isFalse);
      expect(preset.edgeShrink.isNegative, isFalse);
      expect(preset.despillStrength.isNegative, isFalse);
      expect(preset.toCanonicalJson(), isNot(contains('-0')));
    });
  });

  group('planner filter graphs', () {
    test('export graph contains chromakey and the despill chain', () {
      final plan = planner.plan(request());
      expect(plan.filterGraph, plan.exportFilterGraph);
      expect(plan.exportFilterGraph, contains('chromakey='));
      expect(plan.exportFilterGraph, contains('despill=type=green'));
      expect(plan.exportFilterGraph, contains('colorchannelmixer='));
      expect(plan.exportFilterGraph, contains('format=yuv420p[vout]'));
      expect(plan.exportFilterGraph, contains('color=c=0x2040C0'));
      expect(plan.yuvKeyFilter, startsWith('chromakey=color=0x00FF00'));
      expect(plan.outputPixelFormat, 'yuv420p');
      expect(plan.inputCount, 1);
    });

    test('preview graph contains colorkey and a select frame', () {
      final plan = planner.plan(
        request(intent: ChromaKeyOutputIntent.preview, previewFrameIndex: 3),
      );
      expect(plan.filterGraph, plan.previewFilterGraph);
      expect(plan.previewFilterGraph, contains('colorkey='));
      expect(plan.previewFilterGraph, contains('despill=type=green'));
      expect(plan.previewFilterGraph, contains("select='eq(n,3)'"));
      expect(plan.previewFilterGraph, contains('format=rgb24'));
      expect(plan.rgbKeyFilter, startsWith('colorkey=color=0x00FF00'));
      expect(plan.outputPixelFormat, 'rgb24');
    });

    test('identical requests compile to byte-identical graphs', () {
      final first = planner.plan(request());
      final second = planner.plan(request());
      expect(second.exportFilterGraph, first.exportFilterGraph);
      expect(second.previewFilterGraph, first.previewFilterGraph);
      expect(second.toCanonicalJson(), first.toCanonicalJson());
      expect(second.toMarkdown(), first.toMarkdown());
      expect(first, second);
    });

    test('solid and second-input backgrounds produce distinct graphs', () {
      final solid = planner.plan(request());
      final second = planner.plan(
        request(background: ChromaKeyBackground.secondInput('plate_02')),
      );
      expect(solid.inputCount, 1);
      expect(second.inputCount, 2);
      expect(solid.exportFilterGraph, contains('color=c=0x2040C0'));
      expect(solid.exportFilterGraph, isNot(contains('[1:v]')));
      expect(second.exportFilterGraph, contains('[1:v]scale=320:240'));
      expect(second.exportFilterGraph, isNot(contains('color=c=')));
      expect(second.previewFilterGraph, contains('[1:v]scale=320:240'));
      expect(solid.exportFilterGraph, isNot(equals(second.exportFilterGraph)));
    });

    test('studio_blue despill type is blue in both graphs', () {
      final plan = planner.plan(request(preset: ChromaKeyPreset.studioBlue));
      expect(plan.despillType, ChromaKeyDespillType.blue);
      expect(plan.exportFilterGraph, contains('chromakey=color=0x0000FF'));
      expect(plan.exportFilterGraph, contains('despill=type=blue'));
      expect(plan.previewFilterGraph, contains('colorkey=color=0x0000FF'));
      expect(plan.despillFilter, contains('despill=type=blue'));
    });

    test('zero despill and zero shrink omit those filters', () {
      final preset = ChromaKeyPreset(
        id: 'bare',
        nameEn: 'Bare',
        nameZh: '无抑制',
        screenKind: ChromaKeyScreenKind.green,
        screenColor: ChromaKeyRgb.studioGreen,
        similarity: 0.3,
        blend: 0.0,
        edgeShrink: 0.0,
        despillStrength: 0.0,
      );
      final plan = planner.plan(request(preset: preset));
      expect(plan.despillFilter, isEmpty);
      expect(plan.edgeShrinkPixels, 0);
      expect(plan.exportFilterGraph, isNot(contains('despill=')));
      expect(plan.exportFilterGraph, isNot(contains('colorchannelmixer=')));
      expect(plan.exportFilterGraph, isNot(contains('erosion=')));
      expect(plan.warnings, isNotEmpty);
    });

    test('uneven_green emits more erosion passes than studio_green', () {
      final studio = planner.plan(request());
      final uneven = planner.plan(request(preset: ChromaKeyPreset.unevenGreen));
      expect(studio.edgeShrinkPixels, 2);
      expect(uneven.edgeShrinkPixels, 4);
      expect(
        'erosion='.allMatches(uneven.exportFilterGraph).length,
        greaterThan('erosion='.allMatches(studio.exportFilterGraph).length),
      );
      expect(uneven.warnings, isNotEmpty);
    });
  });

  group('canonical JSON and Markdown', () {
    test('plan JSON round-trips with a stable key order', () {
      final plan = planner.plan(
        request(background: ChromaKeyBackground.secondInput('bg_a')),
      );
      final encoded = plan.toCanonicalJson();
      final restored = ChromaKeyPlan.fromJson(_decodeObject(encoded));
      expect(restored, plan);
      expect(restored.toCanonicalJson(), encoded);
      final keys = _topLevelKeys(encoded);
      expect(keys, List<String>.from(keys)..sort());
      expect(encoded, contains('"version": 1'));
    });

    test('request JSON rejects NaN and non-finite frameRate', () {
      final original = request(frameRate: 24.0);
      final json = Map<String, dynamic>.from(
        _decodeObject(original.toCanonicalJson()),
      );
      json['frameRate'] = double.nan;
      expect(
        () => ChromaKeyRequest.fromJson(json),
        throwsA(isA<ChromaKeyException>()),
      );
      json['frameRate'] = double.infinity;
      expect(
        () => ChromaKeyRequest.fromJson(json),
        throwsA(isA<ChromaKeyException>()),
      );
      json['frameRate'] = 24.0;
      expect(ChromaKeyRequest.fromJson(json).frameRate, 24.0);
    });

    test('Markdown summary is byte-identical across calls', () {
      final plan = planner.plan(request(preset: ChromaKeyPreset.unevenGreen));
      final first = plan.toMarkdown();
      final second = plan.toMarkdown();
      expect(first, second);
      expect(first, startsWith('# Chroma-Key / Despill Plan\n'));
      expect(first, contains('`uneven_green`'));
      expect(first, contains('## Export filter graph'));
      expect(first, contains(plan.exportFilterGraph));
      expect(first, contains('## Warnings'));
      expect(first.endsWith('\n'), isTrue);
    });

    test('custom non-green non-blue color warns and picks a despill type', () {
      final preset = ChromaKeyPreset(
        id: 'magenta_screen',
        nameEn: 'Magenta',
        nameZh: '品红幕',
        screenKind: ChromaKeyScreenKind.custom,
        screenColor: ChromaKeyRgb(r: 200, g: 40, b: 200),
        similarity: 0.3,
        blend: 0.1,
        edgeShrink: 0.2,
        despillStrength: 0.4,
      );
      expect(preset.despillType, ChromaKeyDespillType.blue);
      final plan = planner.plan(request(preset: preset));
      expect(plan.warnings.any((item) => item.contains('0xC828C8')), isTrue);
    });
  });
}

Map<String, dynamic> _decodeObject(String encoded) {
  return Map<String, dynamic>.from(jsonDecode(encoded) as Map);
}

List<String> _topLevelKeys(String encoded) => _decodeObject(encoded).keys.toList();
