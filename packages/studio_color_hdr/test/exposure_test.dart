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

/// Locked long-name key order for the Increment 34.03 `exposure`
/// graph.
const lockedExposureKeys = <String>['exposure', 'black'];

String innerExposureGraph(String graph) {
  expect(graph.startsWith('[0:v]exposure='), isTrue, reason: graph);
  expect(graph.endsWith('[vout]'), isTrue, reason: graph);
  expect(graph.contains('format=yuv420p'), isFalse, reason: graph);
  return graph.substring('[0:v]'.length, graph.length - '[vout]'.length);
}

List<String> filterKeyOrder(String graph) {
  final inner = innerExposureGraph(graph);
  expect(inner.startsWith('exposure='), isTrue);
  return [
    for (final part in inner.substring('exposure='.length).split(':'))
      part.split('=').first,
  ];
}

ExposureRequest request({
  int width = 320,
  int height = 180,
  double frameRate = 24,
  double durationSeconds = 2,
  String? presetId = 'exposure_plus_half',
  double? exposure,
  double? black,
}) {
  return ExposureRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    exposure: exposure,
    black: black,
  );
}

const forbiddenFilters = <String>[
  'eq=',
  'vibrance',
  'curves',
  'hue=',
  'colorbalance',
  'enable=',
  'format=yuv420p',
];

void expectNoForbiddenFilters(String graph) {
  for (final token in forbiddenFilters) {
    expect(graph.contains(token), isFalse, reason: 'found $token in $graph');
  }
  if (graph.isNotEmpty) {
    expect(graph.contains('exposure=exposure='), isTrue, reason: graph);
    expect(graph == 'exposure', isFalse);
    expect(RegExp(r'(^|[\],])exposure($|[\[]|,)').hasMatch(graph), isFalse);
  }
}

void main() {
  const planner = ExposurePlanner();

  group('ExposurePreset catalog', () {
    test('exposes the four Increment 34.03 identifiers in catalog order', () {
      expect(
        [for (final preset in ExposurePreset.catalog) preset.id.id],
        [
          'exposure_plus_half',
          'exposure_plus_1',
          'exposure_minus_1',
          'report_only',
        ],
      );
      expect(ExposurePreset.catalog, hasLength(4));
      expect(
        [for (final id in ExposurePresetId.catalog) id.id],
        [for (final preset in ExposurePreset.catalog) preset.id.id],
      );
      expect(exposureDefaultPresetId, 'exposure_plus_half');
      expect(ExposurePreset.workbenchDefault, ExposurePreset.exposurePlusHalf);
      expect(ExposurePreset.workbenchDefault.id.id, exposureDefaultPresetId);
    });

    test('carries bilingual names and exact exposure contracts', () {
      final half = ExposurePreset.exposurePlusHalf;
      final plusOne = ExposurePreset.exposurePlusOne;
      final minusOne = ExposurePreset.exposureMinusOne;
      final report = ExposurePreset.reportOnlyPreset;

      expect(half.nameZh, '半挡过曝');
      expect(half.nameEn, 'Plus Half-Stop Exposure');
      expect(half.exposure, 0.5);
      expect(half.black, 0);
      expect(half.reportOnly, isFalse);

      expect(plusOne.nameZh, '一挡过曝');
      expect(plusOne.nameEn, 'Plus One-Stop Exposure');
      expect(plusOne.exposure, 1);
      expect(plusOne.black, 0);
      expect(plusOne.reportOnly, isFalse);

      expect(minusOne.nameZh, '一挡欠曝');
      expect(minusOne.nameEn, 'Minus One-Stop Exposure');
      expect(minusOne.exposure, -1);
      expect(minusOne.black, 0);
      expect(minusOne.reportOnly, isFalse);

      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');
      expect(report.reportOnly, isTrue);
      expect(report.exposure, 0);
      expect(report.black, 0);
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in ExposurePreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, ExposurePreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          ExposurePreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          ExposurePreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          ExposurePreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown catalog id throws a stable error code', () {
      expect(
        () => ExposurePreset.fromId('not_a_preset'),
        throwsCode(exposureUnknownPreset),
      );
      expect(
        () => ExposurePreset.fromId('chroma_shift_mild'),
        throwsCode(exposureUnknownPreset),
      );
    });

    test('fromJson rejects a value that is not the catalog contract', () {
      final json = Map<String, dynamic>.from(
        ExposurePreset.exposurePlusHalf.toJson(),
      );
      json['exposure'] = 0.6;
      expect(() => ExposurePreset.fromJson(json), throwsCode(exposureInvalid));
    });
  });

  group('ExposureRequest', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(exposureInvalid));
      expect(() => request(height: 0), throwsCode(exposureInvalid));
      expect(
        () => request(width: exposureMaxDimension + 1),
        throwsCode(exposureInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(exposureInvalid));
      expect(() => request(frameRate: 241), throwsCode(exposureInvalid));
      expect(
        () => request(durationSeconds: 1 / 24, frameRate: 24),
        throwsCode(exposureInvalid),
      );
      expect(
        () => request(durationSeconds: double.nan),
        throwsCode(exposureInvalid),
      );
    });

    test('JSON round-trip preserves optional overrides and key order', () {
      final original = request(
        presetId: 'exposure_plus_half',
        exposure: 0.75,
        black: 0.05,
      );
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, ExposureRequest.jsonKeys);
      final restored = ExposureRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('ExposurePlanner graphs', () {
    test('catalog presets emit the locked full-key exposure graphs', () {
      final half = planner.plan(request(presetId: 'exposure_plus_half'));
      final plusOne = planner.plan(request(presetId: 'exposure_plus_1'));
      final minusOne = planner.plan(request(presetId: 'exposure_minus_1'));

      expect(half.filterGraph, exposurePlusHalfGraph);
      expect(plusOne.filterGraph, exposurePlusOneGraph);
      expect(minusOne.filterGraph, exposureMinusOneGraph);
      expect(
        half.filterGraph,
        '[0:v]exposure=exposure=0.5:black=0[vout]',
      );
      expect(
        plusOne.filterGraph,
        '[0:v]exposure=exposure=1:black=0[vout]',
      );
      expect(
        minusOne.filterGraph,
        '[0:v]exposure=exposure=-1:black=0[vout]',
      );
      expect(half.exposure, 0.5);
      expect(plusOne.exposure, 1);
      expect(minusOne.exposure, -1);
      for (final plan in [half, plusOne, minusOne]) {
        expect(plan.ok, isTrue);
        expect(plan.appliedFilter, isTrue);
        expect(plan.reportOnly, isFalse);
        expect(plan.pixelsUnchanged, isFalse);
        expect(plan.filterNames, ['exposure']);
        expect(plan.black, 0);
        expect(filterKeyOrder(plan.filterGraph), lockedExposureKeys);
        expect(plan.filterGraph.contains('enable='), isFalse);
        expect(plan.filterGraph.contains('format=yuv420p'), isFalse);
        expectNoForbiddenFilters(plan.filterGraph);
        expect(plan.diagnostics.map((item) => item.code), [exposureApplied]);
      }
    });

    test('report_only emits no filter and echoes exposure, black and size', () {
      final plan = planner.plan(request(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.filterGraph.contains('exposure'), isFalse);
      expect(plan.exposure, 0);
      expect(plan.black, 0);
      expect(plan.width, 320);
      expect(plan.height, 180);
      expect(plan.diagnostics.map((item) => item.code), [exposureReportOnly]);
      expect(plan.diagnostics.first.messageEn, contains('exposure=0'));
      expect(plan.diagnostics.first.messageEn, contains('black=0'));
      expect(plan.diagnostics.first.messageEn, contains('320x180'));
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in ExposurePreset.catalog) {
        final direct = planner.plan(request(presetId: preset.id.id));
        final via = planner.planPreset(
          preset.id,
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
        );
        expect(via.canonicalHash, direct.canonicalHash);
        expect(via.filterGraph, direct.filterGraph);
      }
    });

    test('graphs never impersonate eq, vibrance, curves, hue or colorbalance', () {
      for (final preset in ExposurePreset.catalog) {
        final plan = planner.plan(request(presetId: preset.id.id));
        expectNoForbiddenFilters(plan.filterGraph);
        if (plan.appliedFilter) {
          expect(plan.filterGraph.startsWith('[0:v]exposure='), isTrue);
          expect(filterKeyOrder(plan.filterGraph), lockedExposureKeys);
        }
      }
    });

    test('does not invent auto exposure metering or reuse sibling keys', () {
      final plan = planner.plan(request());
      final json = plan.toJson();
      expect(json.containsKey('detectedEv'), isFalse);
      expect(json.containsKey('autoExposure'), isFalse);
      expect(json.containsKey('meteredExposure'), isFalse);
      expect(plan.toCanonicalJsonString().contains('autoExposure'), isFalse);
      expect(
        plan.diagnostics.any(
          (item) =>
              item.code == exposureApplied &&
              item.messageEn.contains('no automatic exposure metering was run'),
        ),
        isTrue,
      );
      expect(exposureCompStatePrefix, 'exposureComp');
      expect(exposureWorkbenchPrefix, 'p34-exposure-');
      expect(exposureCompStatePrefix.startsWith('chromaShift'), isFalse);
      expect(exposureCompStatePrefix.startsWith('chromaNr'), isFalse);
      expect(exposureCompStatePrefix.startsWith('denoise'), isFalse);
      expect(exposureWorkbenchPrefix.startsWith('chromaShift'), isFalse);
      expect(exposureWorkbenchPrefix.startsWith('p33-chromashift'), isFalse);
      expect(exposureWorkbenchPrefix.startsWith('chromaNr'), isFalse);
      expect(exposureWorkbenchPrefix.startsWith('p32-chromanr'), isFalse);
      expect(exposureWorkbenchPrefix.startsWith('denoise'), isFalse);
      expect(exposureInvalid, isNot(chromashiftInvalid));
      expect(exposureUnknownPreset, isNot(chromashiftUnknownPreset));
      expect(exposureApplied, isNot(chromashiftApplied));
      expect(exposureReportOnly, isNot(chromashiftReportOnly));
      expect(invalidExposureSpec, 'invalidExposureSpec');
      expect(insufficientExposureSpec, 'insufficientExposureSpec');
      expect(exposureInvalidSpec, invalidExposureSpec);
      expect(exposureInsufficientSpec, insufficientExposureSpec);
      expect(exposureInvalid, isNot(chromanrInvalid));
      expect(exposureInvalid, isNot(denoiseInvalid));
      expect(
        plan.diagnostics.every(
          (item) =>
              !item.code.startsWith('CHROMASHIFT') &&
              !item.code.startsWith('CHROMANR') &&
              !item.code.startsWith('DENOISE') &&
              !item.code.startsWith('chromaShift') &&
              !item.code.startsWith('chromaNr'),
        ),
        isTrue,
      );
      expect(plan.errorCode, isNull);
    });

    test('planner is a pure function and does not launch FFmpeg', () {
      final first = planner.plan(request(presetId: 'exposure_plus_half'));
      final second = planner.plan(request(presetId: 'exposure_plus_half'));
      expect(first.canonicalHash, second.canonicalHash);
      expect(first.filterGraph, second.filterGraph);
      expect(first.filterGraph, isA<String>());
      expect(first.filterNames, ['exposure']);
      // The planner only returns a graph string; it has no I/O surface
      // and this test file does not import dart:io.
      expect(first.toJson().containsKey('ffmpegPath'), isFalse);
      expect(first.toJson().containsKey('processId'), isFalse);
    });

    test(
      'unknown preset returns invalidExposureSpec and an empty graph',
      () {
        final plan = planner.plan(request(presetId: 'not_a_preset'));
        expect(plan.ok, isFalse);
        expect(plan.errorCode, invalidExposureSpec);
        expect(plan.filterGraph, isEmpty);
        expect(plan.filterNames, isEmpty);
        expect(plan.appliedFilter, isFalse);
        expect(plan.pixelsUnchanged, isTrue);
        expect(plan.diagnostics.map((item) => item.code), [
          invalidExposureSpec,
        ]);
        expectNoForbiddenFilters(plan.filterGraph);
      },
    );

    test(
      'out-of-range or non-finite values return invalidExposureSpec and an empty graph',
      () {
        final low = planner.plan(request(presetId: null, exposure: -3.1));
        final high = planner.plan(request(presetId: null, exposure: 3.1));
        final blackHigh = planner.plan(
          request(presetId: 'exposure_plus_half', black: 1.1),
        );
        final blackLow = planner.plan(request(presetId: null, black: -1.1));
        final nanEv = planner.plan(
          request(presetId: null, exposure: double.nan),
        );
        final infBlack = planner.plan(
          request(presetId: null, exposure: 0.5, black: double.infinity),
        );
        for (final plan in [low, high, blackHigh, blackLow, nanEv, infBlack]) {
          expect(plan.ok, isFalse);
          expect(plan.errorCode, invalidExposureSpec);
          expect(plan.filterGraph, isEmpty);
          expect(plan.appliedFilter, isFalse);
          expect(plan.pixelsUnchanged, isTrue);
          expect(plan.filterGraph.contains('exposure'), isFalse);
        }
        expect(low.exposure, -3.1);
        expect(high.exposure, 3.1);
        expect(blackHigh.black, 1.1);
        expect(blackLow.black, -1.1);
      },
    );

    test('missing declaration returns insufficientExposureSpec', () {
      final plan = planner.plan(request(presetId: null));
      expect(plan.ok, isFalse);
      expect(plan.errorCode, insufficientExposureSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
      expect(plan.reportOnly, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
    });

    test(
      'double-zero returns insufficientExposureSpec, not report_only or an applied identity',
      () {
        final explicit = planner.plan(
          request(presetId: null, exposure: 0, black: 0),
        );
        final exposureOnly = planner.plan(
          request(presetId: null, exposure: 0),
        );
        final override = planner.plan(
          request(presetId: 'exposure_plus_half', exposure: 0, black: 0),
        );
        for (final plan in [explicit, exposureOnly, override]) {
          expect(plan.ok, isFalse);
          expect(plan.errorCode, insufficientExposureSpec);
          expect(plan.filterGraph, isEmpty);
          expect(plan.appliedFilter, isFalse);
          expect(plan.reportOnly, isFalse);
          expect(plan.pixelsUnchanged, isTrue);
          expect(plan.exposure, 0);
          expect(plan.black, 0);
          expect(plan.filterGraph.contains('exposure'), isFalse);
        }
      },
    );

    test(
      'a caller-declared non-zero exposure or black without a preset emits every locked key',
      () {
        final fromEv = planner.plan(request(presetId: null, exposure: 0.5));
        expect(fromEv.ok, isTrue);
        expect(fromEv.preset, isNull);
        expect(fromEv.filterGraph, exposurePlusHalfGraph);
        expect(fromEv.black, 0);
        expect(filterKeyOrder(fromEv.filterGraph), lockedExposureKeys);

        final fromBlack = planner.plan(request(presetId: null, black: 0.05));
        expect(fromBlack.ok, isTrue);
        expect(fromBlack.preset, isNull);
        expect(fromBlack.exposure, 0);
        expect(fromBlack.black, 0.05);
        expect(
          fromBlack.filterGraph,
          '[0:v]exposure=exposure=0:black=0.05[vout]',
        );
        expect(filterKeyOrder(fromBlack.filterGraph), lockedExposureKeys);

        final plusOneBlack = planner.plan(
          request(presetId: null, exposure: 1, black: 0.05),
        );
        expect(
          plusOneBlack.filterGraph,
          '[0:v]exposure=exposure=1:black=0.05[vout]',
        );
        expect(plusOneBlack.filterGraph, isNot(exposurePlusOneGraph));
      },
    );

    test('in-range overrides are applied verbatim in locked order', () {
      final plan = planner.plan(
        request(presetId: 'exposure_plus_half', exposure: -0.5, black: 0.25),
      );
      expect(plan.ok, isTrue);
      expect(plan.exposure, -0.5);
      expect(plan.black, 0.25);
      expect(filterKeyOrder(plan.filterGraph), lockedExposureKeys);
      expect(
        plan.filterGraph,
        '[0:v]exposure=exposure=-0.5:black=0.25[vout]',
      );
    });

    test('exposure and black boundaries are applied verbatim', () {
      final lowEv = planner.plan(request(presetId: null, exposure: -3));
      final highEv = planner.plan(request(presetId: null, exposure: 3));
      final lowBlack = planner.plan(
        request(presetId: null, exposure: 0, black: -1),
      );
      final highBlack = planner.plan(
        request(presetId: null, exposure: 0, black: 1),
      );
      expect(lowEv.filterGraph, '[0:v]exposure=exposure=-3:black=0[vout]');
      expect(highEv.filterGraph, '[0:v]exposure=exposure=3:black=0[vout]');
      expect(lowBlack.filterGraph, '[0:v]exposure=exposure=0:black=-1[vout]');
      expect(highBlack.filterGraph, '[0:v]exposure=exposure=0:black=1[vout]');
      for (final plan in [lowEv, highEv, lowBlack, highBlack]) {
        expect(plan.ok, isTrue);
        expect(filterKeyOrder(plan.filterGraph), lockedExposureKeys);
      }
    });
  });

  group('plan JSON, hash and bounds', () {
    test('plan JSON round-trip is deterministic and hashed stably', () {
      final plan = planner.plan(request(presetId: 'exposure_plus_half'));
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, ExposurePlan.jsonKeys);
      final restored = ExposurePlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, plan);
      expect(restored.canonicalHash, plan.canonicalHash);
      expect(plan.canonicalHash, startsWith('sha256:'));
      expect(plan.canonicalHash.length, 7 + 64);
      expect(
        planner.plan(request(presetId: 'exposure_plus_half')).canonicalHash,
        plan.canonicalHash,
      );
    });

    test(
      'invalid and insufficient plans round-trip with stable error codes',
      () {
        final invalid = planner.plan(request(presetId: 'unknown_exposure'));
        expect(invalid.errorCode, invalidExposureSpec);
        final invalidEncoded = jsonEncode(invalid.toJson());
        final invalidRestored = ExposurePlan.fromJson(
          Map<String, dynamic>.from(jsonDecode(invalidEncoded) as Map),
        );
        expect(invalidRestored.errorCode, invalidExposureSpec);
        expect(invalidRestored.filterGraph, isEmpty);
        expect(invalidRestored.canonicalHash, invalid.canonicalHash);

        final insufficient = planner.plan(
          request(presetId: null, exposure: 0, black: 0),
        );
        expect(insufficient.errorCode, insufficientExposureSpec);
        final insufficientRestored = ExposurePlan.fromJson(
          Map<String, dynamic>.from(
            jsonDecode(jsonEncode(insufficient.toJson())) as Map,
          ),
        );
        expect(insufficientRestored.errorCode, insufficientExposureSpec);
        expect(insufficientRestored.filterGraph, isEmpty);
        expect(insufficientRestored.canonicalHash, insufficient.canonicalHash);
      },
    );

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.exposure.v0';
      expect(() => ExposurePlan.fromJson(json), throwsCode(exposureInvalid));
    });

    test('parameter bounds stay inside the dart2js-safe FFmpeg ranges', () {
      expect(exposureMaxSafeInt, (1 << 53) - 1);
      expect(exposureMaxDimension, 65535);
      expect(exposureMinExposure, -3);
      expect(exposureMaxExposure, 3);
      expect(exposureMinBlack, -1);
      expect(exposureMaxBlack, 1);
      expect(exposureSchemaVersion, 'studio.exposure.v1');
      expect(invalidExposureSpec, 'invalidExposureSpec');
      expect(exposureInvalidSpec, invalidExposureSpec);
      expect(insufficientExposureSpec, 'insufficientExposureSpec');
      expect(
        exposurePlusHalfGraph,
        '[0:v]exposure=exposure=0.5:black=0[vout]',
      );
      expect(exposurePlusOneGraph, '[0:v]exposure=exposure=1:black=0[vout]');
      expect(
        exposureMinusOneGraph,
        '[0:v]exposure=exposure=-1:black=0[vout]',
      );
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'exposure_plus_half'),
          preset: ExposurePreset.exposurePlusOne,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
