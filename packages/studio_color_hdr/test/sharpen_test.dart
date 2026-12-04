import 'dart:convert';

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

String rewindCanonical<T>(
  String encoded,
  T Function(Map<String, dynamic>) parse,
  String Function(T) dump,
) {
  final decoded = jsonDecode(encoded);
  expect(decoded, isA<Map>());
  final restored = parse(Map<String, dynamic>.from(decoded as Map));
  return dump(restored);
}

void expectJsonKeyOrder(String encoded, List<String> expected) {
  final keys = (jsonDecode(encoded) as Map).keys.toList();
  expect(keys, expected);
  final sorted = [...expected]..sort();
  expect(keys, sorted);
}

SharpenRequest request({
  int width = 160,
  int height = 90,
  double frameRate = 24,
  double durationSeconds = 2,
  String presetId = 'subtle_luma',
  int? lumaMsizeX,
  int? lumaMsizeY,
  double? lumaAmount,
  int? chromaMsizeX,
  int? chromaMsizeY,
  double? chromaAmount,
}) {
  return SharpenRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    lumaMsizeX: lumaMsizeX,
    lumaMsizeY: lumaMsizeY,
    lumaAmount: lumaAmount,
    chromaMsizeX: chromaMsizeX,
    chromaMsizeY: chromaMsizeY,
    chromaAmount: chromaAmount,
  );
}

void main() {
  const planner = SharpenPlanner();

  group('SharpenPreset catalog', () {
    test('exposes the four Increment 28.03 identifiers in catalog order', () {
      expect(
        [for (final preset in SharpenPreset.catalog) preset.id.id],
        ['subtle_luma', 'standard_luma', 'strong_luma', 'report_only'],
      );
      expect(SharpenPreset.catalog, hasLength(4));
      expect(
        [for (final id in SharpenPresetId.catalog) id.id],
        [for (final preset in SharpenPreset.catalog) preset.id.id],
      );
    });

    test('carries bilingual names and exact unsharp contracts', () {
      final subtle = SharpenPreset.subtleLuma;
      final standard = SharpenPreset.standardLuma;
      final strong = SharpenPreset.strongLuma;
      final report = SharpenPreset.reportOnlyPreset;

      expect(subtle.nameZh, '轻度亮度锐化');
      expect(subtle.nameEn, 'Subtle Luma');
      expect(subtle.lumaMsizeX, 5);
      expect(subtle.lumaMsizeY, 5);
      expect(subtle.lumaAmount, 0.5);
      expect(subtle.chromaMsizeX, 5);
      expect(subtle.chromaMsizeY, 5);
      expect(subtle.chromaAmount, 0.0);
      expect(subtle.reportOnly, isFalse);

      expect(standard.nameZh, '标准亮度锐化');
      expect(standard.nameEn, 'Standard Luma');
      expect(standard.lumaMsizeX, 5);
      expect(standard.lumaMsizeY, 5);
      expect(standard.lumaAmount, 1.0);
      expect(standard.chromaAmount, 0.0);
      expect(standard.reportOnly, isFalse);

      expect(strong.nameZh, '较强亮度锐化');
      expect(strong.nameEn, 'Strong Luma');
      expect(strong.lumaMsizeX, 5);
      expect(strong.lumaMsizeY, 5);
      expect(strong.lumaAmount, 1.5);
      expect(strong.chromaAmount, 0.0);
      expect(strong.reportOnly, isFalse);

      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');
      expect(report.reportOnly, isTrue);
      expect(report.lumaAmount, sharpenStandardLumaAmount);
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in SharpenPreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, SharpenPreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          SharpenPreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          SharpenPreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          SharpenPreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown preset id throws a stable error code', () {
      expect(
        () => SharpenPreset.fromId('not_a_preset'),
        throwsCode(sharpenUnknownPreset),
      );
      expect(
        () => request(presetId: 'not_a_preset'),
        throwsCode(sharpenUnknownPreset),
      );
    });

    test('fromJson rejects an amount that is not the catalog contract', () {
      final json = Map<String, dynamic>.from(SharpenPreset.subtleLuma.toJson());
      json['lumaAmount'] = 0.75;
      expect(() => SharpenPreset.fromJson(json), throwsCode(sharpenInvalid));
    });
  });

  group('SharpenRequest validation', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(sharpenInvalid));
      expect(() => request(height: 0), throwsCode(sharpenInvalid));
      expect(
        () => request(width: sharpenMaxDimension + 1),
        throwsCode(sharpenInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(sharpenInvalid));
      expect(() => request(frameRate: 241), throwsCode(sharpenInvalid));
      expect(() => request(durationSeconds: 0), throwsCode(sharpenInvalid));
      expect(
        () => request(durationSeconds: sharpenMaxDurationSeconds + 1),
        throwsCode(sharpenInvalid),
      );
      expect(
        () => request(frameRate: 1, durationSeconds: sharpenMinDurationSeconds),
        throwsCode(sharpenInvalid),
      );
    });

    test('rejects non-finite amount overrides', () {
      expect(() => request(lumaAmount: double.nan), throwsCode(sharpenInvalid));
      expect(
        () => request(chromaAmount: double.infinity),
        throwsCode(sharpenInvalid),
      );
    });

    test('JSON round-trip preserves optional overrides and key order', () {
      final original = request(
        lumaMsizeX: 7,
        lumaMsizeY: 9,
        lumaAmount: 1.25,
        chromaMsizeX: 5,
        chromaMsizeY: 5,
        chromaAmount: 0.25,
      );
      expect(original.frameCount, 48);
      expect(original.lumaMsizeX, 7);
      expect(original.lumaAmount, 1.25);
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, SharpenRequest.jsonKeys);
      final restored = SharpenRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('planner filter graphs', () {
    test('subtle_luma emits the verified unsharp graph', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.presetId, 'subtle_luma');
      expect(plan.lumaMsizeX, 5);
      expect(plan.lumaMsizeY, 5);
      expect(plan.lumaAmount, 0.5);
      expect(plan.chromaMsizeX, 5);
      expect(plan.chromaMsizeY, 5);
      expect(plan.chromaAmount, 0.0);
      expect(plan.appliedFilter, isTrue);
      expect(plan.reportOnly, isFalse);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterNames, ['unsharp']);
      expect(plan.filterGraph, 'unsharp=lx=5:ly=5:la=0.5:cx=5:cy=5:ca=0.0');
      expect(plan.frameCount, 48);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(sharpenApplied),
      );
    });

    test('standard_luma and strong_luma emit matching luma amounts', () {
      final standard = planner.plan(request(presetId: 'standard_luma'));
      expect(standard.filterGraph, 'unsharp=lx=5:ly=5:la=1.0:cx=5:cy=5:ca=0.0');
      expect(standard.lumaAmount, 1.0);

      final strong = planner.plan(request(presetId: 'strong_luma'));
      expect(strong.filterGraph, 'unsharp=lx=5:ly=5:la=1.5:cx=5:cy=5:ca=0.0');
      expect(strong.lumaAmount, 1.5);
    });

    test('report_only emits no filter and does not change pixels', () {
      final plan = planner.plan(
        request(presetId: 'report_only', lumaAmount: 1.5),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(sharpenReportOnly),
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        isNot(contains(sharpenApplied)),
      );
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in SharpenPreset.catalog) {
        final direct = planner.plan(request(presetId: preset.id.id));
        final via = planner.planPreset(
          preset.id,
          width: 160,
          height: 90,
          frameRate: 24,
          durationSeconds: 2,
        );
        expect(via.toCanonicalJsonString(), direct.toCanonicalJsonString());
        expect(via.canonicalHash, direct.canonicalHash);
      }
    });

    test(
      'graphs never impersonate denoise, eq, LUT, look, or white-balance',
      () {
        for (final preset in SharpenPreset.catalog) {
          final plan = planner.plan(request(presetId: preset.id.id));
          final graph = plan.filterGraph;
          expect(graph.contains('hqdn3d'), isFalse);
          expect(graph.contains('nlmeans'), isFalse);
          expect(graph.contains('eq='), isFalse);
          expect(graph.contains('curves'), isFalse);
          expect(graph.contains('colorbalance'), isFalse);
          expect(graph.contains('colortemperature'), isFalse);
          expect(graph.contains('lut3d'), isFalse);
          expect(graph.contains('lut='), isFalse);
          expect(graph.contains('tonemap'), isFalse);
          expect(graph.contains('deflicker'), isFalse);
          expect(graph.contains('avgblur'), isFalse);
          expect(graph.contains('boxblur'), isFalse);
          if (plan.appliedFilter) {
            expect(graph.startsWith('unsharp='), isTrue);
            expect(graph.contains('lx='), isTrue);
            expect(graph.contains('ly='), isTrue);
            expect(graph.contains('la='), isTrue);
            expect(graph.contains('cx='), isTrue);
            expect(graph.contains('cy='), isTrue);
            expect(graph.contains('ca='), isTrue);
          }
        }
      },
    );

    test('does not invent a sharpen detection intensity', () {
      final plan = planner.plan(request());
      final json = plan.toJson();
      expect(json.containsKey('detectedAmount'), isFalse);
      expect(json.containsKey('detectionIntensity'), isFalse);
      expect(json.containsKey('detectedStrength'), isFalse);
      expect(json.containsKey('autoSharpen'), isFalse);
      expect(plan.toCanonicalJsonString().contains('detectedAmount'), isFalse);
      expect(
        plan.diagnostics.any(
          (item) =>
              item.code == sharpenApplied &&
              item.messageEn.contains('no sharpen detection was run'),
        ),
        isTrue,
      );
    });
  });

  group('matrix / amount clamping', () {
    test('even matrix sizes snap down to the previous odd', () {
      expect(clampSharpenMatrixSize(4), 3);
      expect(clampSharpenMatrixSize(6), 5);
      expect(clampSharpenMatrixSize(22), 21);
      final plan = planner.plan(
        request(
          lumaMsizeX: 4,
          lumaMsizeY: 6,
          chromaMsizeX: 8,
          chromaMsizeY: 20,
        ),
      );
      expect(plan.lumaMsizeX, 3);
      expect(plan.lumaMsizeY, 5);
      expect(plan.chromaMsizeX, 7);
      expect(plan.chromaMsizeY, 19);
      expect(plan.matrixClamped, isTrue);
      expect(plan.matrixSpanClamped, isFalse);
      expect(plan.filterGraph, 'unsharp=lx=3:ly=5:la=0.5:cx=7:cy=19:ca=0.0');
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(sharpenMatrixClamped),
      );
    });

    test('matrix sizes below 3 or above 23 clamp into the odd range', () {
      expect(clampSharpenMatrixSize(2), 3);
      expect(clampSharpenMatrixSize(1), 3);
      expect(clampSharpenMatrixSize(24), 23);
      expect(clampSharpenMatrixSize(100), 23);
      expect(clampSharpenMatrixSize(3), 3);
      expect(clampSharpenMatrixSize(23), 23);
      expect(clampSharpenMatrixSize(5), 5);
      final plan = planner.plan(request(lumaMsizeX: 2, lumaMsizeY: 24));
      expect(plan.lumaMsizeX, 3);
      expect(plan.lumaMsizeY, 23);
      expect(plan.matrixClamped, isTrue);
      // 3x23 is legal: half-span 1+11=12.
      expect(plan.matrixSpanClamped, isFalse);
      expect(plan.filterGraph, contains('lx=3:ly=23'));
    });

    test('oversized odd pairs shrink to the native half-span cap', () {
      // 15x15 is odd and in [3, 23], but (7+7)*2=28 > 25.
      final pair = clampSharpenMatrixPair(15, 15);
      expect(pair.msizeX, 13);
      expect(pair.msizeY, 13);
      expect(pair.rangeOrParityClamped, isFalse);
      expect(pair.spanClamped, isTrue);
      expect(sharpenMatrixHalfSpan(13, 13), 12);

      final plan = planner.plan(request(lumaMsizeX: 23, lumaMsizeY: 23));
      expect(plan.lumaMsizeX, 13);
      expect(plan.lumaMsizeY, 13);
      expect(plan.matrixClamped, isFalse);
      expect(plan.matrixSpanClamped, isTrue);
      expect(plan.filterGraph, 'unsharp=lx=13:ly=13:la=0.5:cx=5:cy=5:ca=0.0');
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(sharpenMatrixSpanClamped),
      );
    });

    test('even oversized pairs are odd-clamped then span-shrunk', () {
      // 16x16 -> 15x15 -> 13x13.
      final pair = clampSharpenMatrixPair(16, 16);
      expect(pair.msizeX, 13);
      expect(pair.msizeY, 13);
      expect(pair.rangeOrParityClamped, isTrue);
      expect(pair.spanClamped, isTrue);
    });

    test('out-of-range la / ca are clamped into [-2, 5]', () {
      final plan = planner.plan(request(lumaAmount: 9, chromaAmount: -3));
      expect(plan.lumaAmount, sharpenMaxAmount);
      expect(plan.chromaAmount, sharpenMinAmount);
      expect(plan.amountClamped, isTrue);
      expect(plan.filterGraph, 'unsharp=lx=5:ly=5:la=5.0:cx=5:cy=5:ca=-2.0');
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(sharpenAmountClamped),
      );
    });

    test('in-range overrides are applied verbatim', () {
      final plan = planner.plan(
        request(
          lumaMsizeX: 7,
          lumaMsizeY: 9,
          lumaAmount: 1.25,
          chromaMsizeX: 5,
          chromaMsizeY: 5,
          chromaAmount: 0.25,
        ),
      );
      expect(plan.lumaMsizeX, 7);
      expect(plan.lumaMsizeY, 9);
      expect(plan.lumaAmount, 1.25);
      expect(plan.chromaAmount, 0.25);
      expect(plan.matrixClamped, isFalse);
      expect(plan.matrixSpanClamped, isFalse);
      expect(plan.amountClamped, isFalse);
      expect(plan.filterGraph, 'unsharp=lx=7:ly=9:la=1.25:cx=5:cy=5:ca=0.25');
    });

    test('negative amount is mild unsharp soften, not a denoise path', () {
      final plan = planner.plan(request(lumaAmount: -0.5));
      expect(plan.lumaAmount, -0.5);
      expect(plan.amountClamped, isFalse);
      expect(plan.filterNames, ['unsharp']);
      expect(plan.filterGraph, 'unsharp=lx=5:ly=5:la=-0.5:cx=5:cy=5:ca=0.0');
      expect(plan.filterGraph.contains('hqdn3d'), isFalse);
      expect(plan.filterGraph.contains('nlmeans'), isFalse);
      expect(plan.filterGraph.contains('avgblur'), isFalse);
    });
  });

  group('plan JSON, hash and bounds', () {
    test('plan JSON round-trip is deterministic and hashed stably', () {
      final plan = planner.plan(
        request(presetId: 'standard_luma', lumaAmount: 1.25, chromaAmount: 0.1),
      );
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, SharpenPlan.jsonKeys);
      expectJsonKeyOrder(
        jsonEncode(plan.diagnostics.first.toJson()),
        SharpenDiagnostic.jsonKeys,
      );
      final rewind = rewindCanonical(
        encoded,
        SharpenPlan.fromJson,
        (value) => jsonEncode(value.toJson()),
      );
      expect(rewind, encoded);
      final restored = SharpenPlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, plan);
      expect(restored.canonicalHash, plan.canonicalHash);
      expect(plan.canonicalHash, startsWith('sha256:'));
      expect(plan.canonicalHash.length, 7 + 64);
      expect(
        planner
            .plan(
              request(
                presetId: 'standard_luma',
                lumaAmount: 1.25,
                chromaAmount: 0.1,
              ),
            )
            .canonicalHash,
        plan.canonicalHash,
      );
    });

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.sharpen.v0';
      expect(() => SharpenPlan.fromJson(json), throwsCode(sharpenInvalid));
    });

    test('parameter bounds stay inside the verified FFmpeg ranges', () {
      expect(sharpenMinMatrixSize, 3);
      expect(sharpenMaxMatrixSize, 23);
      expect(sharpenDefaultMatrixSize, 5);
      expect(sharpenMaxMatrixHalfSpan, 12);
      expect(sharpenMinAmount, -2.0);
      expect(sharpenMaxAmount, 5.0);
      expect(sharpenSubtleLumaAmount, 0.5);
      expect(sharpenStandardLumaAmount, 1.0);
      expect(sharpenStrongLumaAmount, 1.5);
      expect(sharpenDefaultChromaAmount, 0.0);
      expect(sharpenMaxSafeInt, (1 << 53) - 1);
      expect(sharpenSchemaVersion, 'studio.sharpen.v1');
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'subtle_luma'),
          preset: SharpenPreset.standardLuma,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
