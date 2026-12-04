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

/// Locked long-name key order for the Increment 29.03 `deband` graph.
const lockedDebandKeys = <String>[
  '1thr',
  '2thr',
  '3thr',
  '4thr',
  'range',
  'blur',
  'coupling',
];

List<String> filterKeyOrder(String graph) {
  expect(graph.startsWith('deband='), isTrue);
  return [
    for (final part in graph.substring('deband='.length).split(':'))
      part.split('=').first,
  ];
}

DebandRequest request({
  int width = 320,
  int height = 180,
  double frameRate = 24,
  double durationSeconds = 2,
  String presetId = 'subtle_deband',
  double? planeThr1,
  double? planeThr2,
  double? planeThr3,
  double? planeThr4,
  int? range,
  bool? blur,
  bool? coupling,
}) {
  return DebandRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    planeThr1: planeThr1,
    planeThr2: planeThr2,
    planeThr3: planeThr3,
    planeThr4: planeThr4,
    range: range,
    blur: blur,
    coupling: coupling,
  );
}

void main() {
  const planner = DebandPlanner();

  group('DebandPreset catalog', () {
    test('exposes the four Increment 29.03 identifiers in catalog order', () {
      expect(
        [for (final preset in DebandPreset.catalog) preset.id.id],
        ['subtle_deband', 'medium_deband', 'strong_deband', 'report_only'],
      );
      expect(DebandPreset.catalog, hasLength(4));
      expect(
        [for (final id in DebandPresetId.catalog) id.id],
        [for (final preset in DebandPreset.catalog) preset.id.id],
      );
    });

    test('carries bilingual names and exact deband contracts', () {
      final subtle = DebandPreset.subtleDeband;
      final medium = DebandPreset.mediumDeband;
      final strong = DebandPreset.strongDeband;
      final report = DebandPreset.reportOnlyPreset;

      expect(subtle.nameZh, '轻度去带');
      expect(subtle.nameEn, 'Subtle Deband');
      expect(subtle.planeThr1, 0.02);
      expect(subtle.planeThr2, 0.02);
      expect(subtle.planeThr3, 0.02);
      expect(subtle.planeThr4, 0.02);
      expect(subtle.range, 16);
      expect(subtle.blur, isTrue);
      expect(subtle.coupling, isFalse);
      expect(subtle.reportOnly, isFalse);

      expect(medium.nameZh, '中度去带');
      expect(medium.nameEn, 'Medium Deband');
      expect(medium.planeThr1, 0.04);
      expect(medium.planeThr2, 0.04);
      expect(medium.planeThr3, 0.04);
      expect(medium.planeThr4, 0.04);
      expect(medium.range, 24);
      expect(medium.blur, isTrue);
      expect(medium.coupling, isFalse);
      expect(medium.reportOnly, isFalse);

      expect(strong.nameZh, '强度去带');
      expect(strong.nameEn, 'Strong Deband');
      expect(strong.planeThr1, 0.08);
      expect(strong.planeThr2, 0.08);
      expect(strong.planeThr3, 0.08);
      expect(strong.planeThr4, 0.08);
      expect(strong.range, 32);
      expect(strong.blur, isTrue);
      expect(strong.coupling, isFalse);
      expect(strong.reportOnly, isFalse);

      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');
      expect(report.reportOnly, isTrue);
      expect(report.planeThr1, debandDefaultThreshold);
      expect(report.range, debandDefaultRange);
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in DebandPreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, DebandPreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          DebandPreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          DebandPreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          DebandPreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown preset id throws a stable error code', () {
      expect(
        () => DebandPreset.fromId('not_a_preset'),
        throwsCode(debandUnknownPreset),
      );
      expect(
        () => request(presetId: 'not_a_preset'),
        throwsCode(debandUnknownPreset),
      );
    });

    test('fromJson rejects a threshold that is not the catalog contract', () {
      final json = Map<String, dynamic>.from(
        DebandPreset.subtleDeband.toJson(),
      );
      json['planeThr1'] = 0.03;
      expect(() => DebandPreset.fromJson(json), throwsCode(debandInvalid));
    });
  });

  group('DebandRequest validation', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(debandInvalid));
      expect(() => request(height: 0), throwsCode(debandInvalid));
      expect(
        () => request(width: debandMaxDimension + 1),
        throwsCode(debandInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(debandInvalid));
      expect(() => request(frameRate: 241), throwsCode(debandInvalid));
      expect(() => request(durationSeconds: 0), throwsCode(debandInvalid));
      expect(
        () => request(durationSeconds: debandMaxDurationSeconds + 1),
        throwsCode(debandInvalid),
      );
      expect(
        () => request(frameRate: 1, durationSeconds: debandMinDurationSeconds),
        throwsCode(debandInvalid),
      );
    });

    test('rejects non-finite threshold overrides', () {
      expect(() => request(planeThr1: double.nan), throwsCode(debandInvalid));
      expect(
        () => request(planeThr2: double.infinity),
        throwsCode(debandInvalid),
      );
    });

    test('JSON round-trip preserves optional overrides and key order', () {
      final original = request(
        planeThr1: 0.03,
        planeThr2: 0.04,
        planeThr3: 0.05,
        planeThr4: 0.06,
        range: 20,
        blur: false,
        coupling: true,
      );
      expect(original.frameCount, 48);
      expect(original.planeThr1, 0.03);
      expect(original.range, 20);
      expect(original.blur, isFalse);
      expect(original.coupling, isTrue);
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, DebandRequest.jsonKeys);
      final restored = DebandRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('planner filter graphs', () {
    test('subtle_deband emits the locked long-name deband graph', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.presetId, 'subtle_deband');
      expect(plan.planeThr1, 0.02);
      expect(plan.planeThr2, 0.02);
      expect(plan.planeThr3, 0.02);
      expect(plan.planeThr4, 0.02);
      expect(plan.range, 16);
      expect(plan.blur, isTrue);
      expect(plan.coupling, isFalse);
      expect(plan.appliedFilter, isTrue);
      expect(plan.reportOnly, isFalse);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterNames, ['deband']);
      expect(
        plan.filterGraph,
        'deband=1thr=0.02:2thr=0.02:3thr=0.02:4thr=0.02:range=16:blur=1:coupling=0',
      );
      expect(filterKeyOrder(plan.filterGraph), lockedDebandKeys);
      expect(plan.frameCount, 48);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(debandApplied),
      );
    });

    test('medium_deband and strong_deband raise threshold and range', () {
      final medium = planner.plan(request(presetId: 'medium_deband'));
      expect(
        medium.filterGraph,
        'deband=1thr=0.04:2thr=0.04:3thr=0.04:4thr=0.04:range=24:blur=1:coupling=0',
      );
      expect(medium.planeThr1, 0.04);
      expect(medium.range, 24);
      expect(filterKeyOrder(medium.filterGraph), lockedDebandKeys);

      final strong = planner.plan(request(presetId: 'strong_deband'));
      expect(
        strong.filterGraph,
        'deband=1thr=0.08:2thr=0.08:3thr=0.08:4thr=0.08:range=32:blur=1:coupling=0',
      );
      expect(strong.planeThr1, 0.08);
      expect(strong.range, 32);
      expect(filterKeyOrder(strong.filterGraph), lockedDebandKeys);
    });

    test('report_only emits no filter and does not change pixels', () {
      final plan = planner.plan(
        request(presetId: 'report_only', planeThr1: 0.08, range: 32),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(debandReportOnly),
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        isNot(contains(debandApplied)),
      );
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in DebandPreset.catalog) {
        final direct = planner.plan(request(presetId: preset.id.id));
        final via = planner.planPreset(
          preset.id,
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
        );
        expect(via.toCanonicalJsonString(), direct.toCanonicalJsonString());
        expect(via.canonicalHash, direct.canonicalHash);
      }
    });

    test('graphs never impersonate denoise, sharpen, eq, LUT, deblock, or white-balance', () {
      for (final preset in DebandPreset.catalog) {
        final plan = planner.plan(request(presetId: preset.id.id));
        final graph = plan.filterGraph;
        expect(graph.contains('hqdn3d'), isFalse);
        expect(graph.contains('nlmeans'), isFalse);
        expect(graph.contains('unsharp'), isFalse);
        expect(graph.contains('eq='), isFalse);
        expect(graph.contains('curves'), isFalse);
        expect(graph.contains('hue'), isFalse);
        expect(graph.contains('colorbalance'), isFalse);
        expect(graph.contains('colortemperature'), isFalse);
        expect(graph.contains('lut3d'), isFalse);
        expect(graph.contains('lut='), isFalse);
        expect(graph.contains('tonemap'), isFalse);
        expect(graph.contains('deflicker'), isFalse);
        expect(graph.contains('deblock'), isFalse);
        expect(graph.contains('avgblur'), isFalse);
        expect(graph.contains('boxblur'), isFalse);
        if (plan.appliedFilter) {
          expect(graph.startsWith('deband='), isTrue);
          expect(filterKeyOrder(graph), lockedDebandKeys);
          expect(graph.contains('1thr='), isTrue);
          expect(graph.contains('range='), isTrue);
          expect(graph.contains('blur='), isTrue);
          expect(graph.contains('coupling='), isTrue);
          expect(graph.contains('=r='), isFalse);
          expect(graph.contains(':r='), isFalse);
          expect(graph.contains(':b='), isFalse);
          expect(graph.contains(':c='), isFalse);
          expect(graph.contains('direction='), isFalse);
        }
      }
    });

    test('does not invent a banding detection intensity', () {
      final plan = planner.plan(request());
      final json = plan.toJson();
      expect(json.containsKey('detectedBanding'), isFalse);
      expect(json.containsKey('detectionIntensity'), isFalse);
      expect(json.containsKey('detectedStrength'), isFalse);
      expect(json.containsKey('bandingScore'), isFalse);
      expect(json.containsKey('autoDeband'), isFalse);
      expect(plan.toCanonicalJsonString().contains('detectedBanding'), isFalse);
      expect(
        plan.diagnostics.any(
          (item) =>
              item.code == debandApplied &&
              item.messageEn.contains('no banding detection was run'),
        ),
        isTrue,
      );
    });

    test('planner is a pure function and does not launch FFmpeg', () {
      final first = planner.plan(request(presetId: 'medium_deband'));
      final second = planner.plan(request(presetId: 'medium_deband'));
      expect(first.canonicalHash, second.canonicalHash);
      expect(first.filterGraph, second.filterGraph);
      expect(first.filterGraph, isA<String>());
      expect(first.filterNames, ['deband']);
      // The planner only returns a graph string; it has no I/O surface
      // and this test file does not import dart:io.
      expect(first.toJson().containsKey('ffmpegPath'), isFalse);
      expect(first.toJson().containsKey('processId'), isFalse);
    });
  });

  group('threshold / range / blur / coupling clamps', () {
    test('out-of-range plane thresholds clamp into [3e-05, 0.5]', () {
      expect(clampDebandThreshold(0.00002, 'planeThr1'), debandMinThreshold);
      expect(clampDebandThreshold(0.51, 'planeThr1'), debandMaxThreshold);
      final plan = planner.plan(
        request(
          planeThr1: 0.00001,
          planeThr2: 0.9,
          planeThr3: -1,
          planeThr4: 2,
        ),
      );
      expect(plan.planeThr1, debandMinThreshold);
      expect(plan.planeThr2, debandMaxThreshold);
      expect(plan.planeThr3, debandMinThreshold);
      expect(plan.planeThr4, debandMaxThreshold);
      expect(plan.thresholdClamped, isTrue);
      expect(plan.rangeClamped, isFalse);
      expect(
        plan.filterGraph,
        'deband=1thr=0.00003:2thr=0.5:3thr=0.00003:4thr=0.5:range=16:blur=1:coupling=0',
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(debandThresholdClamped),
      );
    });

    test('threshold boundaries 3e-05 and 0.5 are applied verbatim', () {
      expect(clampDebandThreshold(debandMinThreshold, 'planeThr1'), 0.00003);
      expect(clampDebandThreshold(debandMaxThreshold, 'planeThr1'), 0.5);
      expect(clampDebandThreshold(0.02, 'planeThr1'), 0.02);
      final plan = planner.plan(
        request(
          planeThr1: 0.00003,
          planeThr2: 0.5,
          planeThr3: 0.02,
          planeThr4: 0.5,
        ),
      );
      expect(plan.planeThr1, 0.00003);
      expect(plan.planeThr2, 0.5);
      expect(plan.thresholdClamped, isFalse);
      expect(
        plan.filterGraph,
        'deband=1thr=0.00003:2thr=0.5:3thr=0.02:4thr=0.5:range=16:blur=1:coupling=0',
      );
    });

    test('out-of-range range clamps into [-65535, 65535]', () {
      expect(clampDebandRange(-65536), debandMinRange);
      expect(clampDebandRange(65536), debandMaxRange);
      expect(clampDebandRange(1000000), debandMaxRange);
      final plan = planner.plan(request(range: 70000));
      expect(plan.range, debandMaxRange);
      expect(plan.rangeClamped, isTrue);
      expect(plan.filterGraph, contains('range=65535'));
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(debandRangeClamped),
      );

      final low = planner.plan(request(range: -70000));
      expect(low.range, debandMinRange);
      expect(low.rangeClamped, isTrue);
      expect(low.filterGraph, contains('range=-65535'));
    });

    test('range boundaries including zero and negative exact distance', () {
      expect(clampDebandRange(debandMinRange), -65535);
      expect(clampDebandRange(0), 0);
      expect(clampDebandRange(16), 16);
      expect(clampDebandRange(-16), -16);
      expect(clampDebandRange(debandMaxRange), 65535);
      final zero = planner.plan(request(range: 0));
      expect(zero.range, 0);
      expect(zero.rangeClamped, isFalse);
      expect(zero.filterGraph, contains('range=0'));
      final exact = planner.plan(request(range: -16));
      expect(exact.range, -16);
      expect(exact.rangeClamped, isFalse);
      expect(exact.filterGraph, contains('range=-16'));
    });

    test('blur and coupling boundaries emit 0 or 1 in locked order', () {
      final off = planner.plan(request(blur: false, coupling: false));
      expect(off.blur, isFalse);
      expect(off.coupling, isFalse);
      expect(off.filterGraph, endsWith('blur=0:coupling=0'));
      expect(filterKeyOrder(off.filterGraph), lockedDebandKeys);

      final on = planner.plan(request(blur: true, coupling: true));
      expect(on.blur, isTrue);
      expect(on.coupling, isTrue);
      expect(on.filterGraph, endsWith('blur=1:coupling=1'));
      expect(filterKeyOrder(on.filterGraph), lockedDebandKeys);
    });

    test('in-range overrides are applied verbatim', () {
      final plan = planner.plan(
        request(
          planeThr1: 0.03,
          planeThr2: 0.04,
          planeThr3: 0.05,
          planeThr4: 0.06,
          range: 20,
          blur: false,
          coupling: true,
        ),
      );
      expect(plan.planeThr1, 0.03);
      expect(plan.planeThr2, 0.04);
      expect(plan.planeThr3, 0.05);
      expect(plan.planeThr4, 0.06);
      expect(plan.range, 20);
      expect(plan.blur, isFalse);
      expect(plan.coupling, isTrue);
      expect(plan.thresholdClamped, isFalse);
      expect(plan.rangeClamped, isFalse);
      expect(
        plan.filterGraph,
        'deband=1thr=0.03:2thr=0.04:3thr=0.05:4thr=0.06:range=20:blur=0:coupling=1',
      );
      expect(filterKeyOrder(plan.filterGraph), lockedDebandKeys);
    });
  });

  group('plan JSON, hash and bounds', () {
    test('plan JSON round-trip is deterministic and hashed stably', () {
      final plan = planner.plan(
        request(
          presetId: 'medium_deband',
          planeThr1: 0.05,
          range: 20,
          coupling: true,
        ),
      );
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, DebandPlan.jsonKeys);
      expectJsonKeyOrder(
        jsonEncode(plan.diagnostics.first.toJson()),
        DebandDiagnostic.jsonKeys,
      );
      final rewind = rewindCanonical(
        encoded,
        DebandPlan.fromJson,
        (value) => jsonEncode(value.toJson()),
      );
      expect(rewind, encoded);
      final restored = DebandPlan.fromJson(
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
                presetId: 'medium_deband',
                planeThr1: 0.05,
                range: 20,
                coupling: true,
              ),
            )
            .canonicalHash,
        plan.canonicalHash,
      );
    });

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.deband.v0';
      expect(() => DebandPlan.fromJson(json), throwsCode(debandInvalid));
    });

    test('parameter bounds stay inside the verified FFmpeg ranges', () {
      expect(debandMinThreshold, 0.00003);
      expect(debandMaxThreshold, 0.5);
      expect(debandDefaultThreshold, 0.02);
      expect(debandMediumThreshold, 0.04);
      expect(debandStrongThreshold, 0.08);
      expect(debandMinRange, -65535);
      expect(debandMaxRange, 65535);
      expect(debandDefaultRange, 16);
      expect(debandMediumRange, 24);
      expect(debandStrongRange, 32);
      expect(debandDefaultBlur, isTrue);
      expect(debandDefaultCoupling, isFalse);
      expect(debandMaxSafeInt, (1 << 53) - 1);
      expect(debandSchemaVersion, 'studio.deband.v1');
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'subtle_deband'),
          preset: DebandPreset.mediumDeband,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
