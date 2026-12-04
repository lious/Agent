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

/// Locked long-name key order for the Increment 30.03 `deblock` graph.
/// `planes` is appended only when it is not the native default `15`.
const lockedDeblockKeys = <String>[
  'filter',
  'block',
  'alpha',
  'beta',
  'gamma',
  'delta',
];

const lockedDeblockKeysWithPlanes = <String>[
  'filter',
  'block',
  'alpha',
  'beta',
  'gamma',
  'delta',
  'planes',
];

List<String> filterKeyOrder(String graph) {
  expect(graph.startsWith('deblock='), isTrue);
  return [
    for (final part in graph.substring('deblock='.length).split(':'))
      part.split('=').first,
  ];
}

DeblockRequest request({
  int width = 320,
  int height = 180,
  double frameRate = 24,
  double durationSeconds = 2,
  String presetId = 'subtle_deblock',
  String? filter,
  int? block,
  double? alpha,
  double? beta,
  double? gamma,
  double? delta,
  int? planes,
}) {
  return DeblockRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    filter: filter,
    block: block,
    alpha: alpha,
    beta: beta,
    gamma: gamma,
    delta: delta,
    planes: planes,
  );
}

void main() {
  const planner = DeblockPlanner();

  group('DeblockPreset catalog', () {
    test('exposes the four Increment 30.03 identifiers in catalog order', () {
      expect(
        [for (final preset in DeblockPreset.catalog) preset.id.id],
        ['subtle_deblock', 'medium_deblock', 'strong_deblock', 'report_only'],
      );
      expect(DeblockPreset.catalog, hasLength(4));
      expect(
        [for (final id in DeblockPresetId.catalog) id.id],
        [for (final preset in DeblockPreset.catalog) preset.id.id],
      );
    });

    test('carries bilingual names and exact deblock contracts', () {
      final subtle = DeblockPreset.subtleDeblock;
      final medium = DeblockPreset.mediumDeblock;
      final strong = DeblockPreset.strongDeblock;
      final report = DeblockPreset.reportOnlyPreset;

      expect(subtle.nameZh, '轻度去块');
      expect(subtle.nameEn, 'Subtle Deblock');
      expect(subtle.filter, DeblockFilterType.weak);
      expect(subtle.block, 8);
      expect(subtle.alpha, 0.098);
      expect(subtle.beta, 0.05);
      expect(subtle.gamma, 0.05);
      expect(subtle.delta, 0.05);
      expect(subtle.planes, 15);
      expect(subtle.reportOnly, isFalse);

      expect(medium.nameZh, '中度去块');
      expect(medium.nameEn, 'Medium Deblock');
      expect(medium.filter, DeblockFilterType.strong);
      expect(medium.block, 8);
      expect(medium.alpha, 0.098);
      expect(medium.beta, 0.05);
      expect(medium.gamma, 0.05);
      expect(medium.delta, 0.05);
      expect(medium.planes, 15);
      expect(medium.reportOnly, isFalse);

      expect(strong.nameZh, '强度去块');
      expect(strong.nameEn, 'Strong Deblock');
      expect(strong.filter, DeblockFilterType.strong);
      expect(strong.block, 8);
      expect(strong.alpha, 0.15);
      expect(strong.beta, 0.08);
      expect(strong.gamma, 0.08);
      expect(strong.delta, 0.08);
      expect(strong.planes, 15);
      expect(strong.reportOnly, isFalse);
      expect(strong.alpha, lessThanOrEqualTo(deblockMaxThreshold));
      expect(strong.beta, lessThanOrEqualTo(deblockMaxThreshold));

      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');
      expect(report.reportOnly, isTrue);
      expect(report.filter, DeblockFilterType.strong);
      expect(report.block, deblockDefaultBlock);
      expect(report.alpha, deblockDefaultAlpha);
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in DeblockPreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, DeblockPreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          DeblockPreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          DeblockPreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          DeblockPreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown preset id throws a stable error code', () {
      expect(
        () => DeblockPreset.fromId('not_a_preset'),
        throwsCode(deblockUnknownPreset),
      );
      expect(
        () => request(presetId: 'not_a_preset'),
        throwsCode(deblockUnknownPreset),
      );
    });

    test('fromJson rejects a threshold that is not the catalog contract', () {
      final json = Map<String, dynamic>.from(
        DeblockPreset.subtleDeblock.toJson(),
      );
      json['alpha'] = 0.2;
      expect(() => DeblockPreset.fromJson(json), throwsCode(deblockInvalid));
    });
  });

  group('DeblockRequest validation', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(deblockInvalid));
      expect(() => request(height: 0), throwsCode(deblockInvalid));
      expect(
        () => request(width: deblockMaxDimension + 1),
        throwsCode(deblockInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(deblockInvalid));
      expect(() => request(frameRate: 241), throwsCode(deblockInvalid));
      expect(() => request(durationSeconds: 0), throwsCode(deblockInvalid));
      expect(
        () => request(durationSeconds: deblockMaxDurationSeconds + 1),
        throwsCode(deblockInvalid),
      );
      expect(
        () => request(frameRate: 1, durationSeconds: deblockMinDurationSeconds),
        throwsCode(deblockInvalid),
      );
    });

    test('rejects non-finite threshold overrides and unknown filter names', () {
      expect(() => request(alpha: double.nan), throwsCode(deblockInvalid));
      expect(() => request(beta: double.infinity), throwsCode(deblockInvalid));
      expect(() => request(filter: 'blur'), throwsCode(deblockInvalid));
      expect(() => request(filter: '0'), throwsCode(deblockInvalid));
      expect(() => request(filter: 'strong'), isNot(throwsA(anything)));
      expect(() => request(filter: 'weak'), isNot(throwsA(anything)));
    });

    test('JSON round-trip preserves optional overrides and key order', () {
      final original = request(
        filter: 'strong',
        block: 16,
        alpha: 0.2,
        beta: 0.1,
        gamma: 0.12,
        delta: 0.14,
        planes: 7,
      );
      expect(original.frameCount, 48);
      expect(original.filter, 'strong');
      expect(original.block, 16);
      expect(original.alpha, 0.2);
      expect(original.planes, 7);
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, DeblockRequest.jsonKeys);
      final restored = DeblockRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('planner filter graphs', () {
    test('subtle_deblock emits the locked long-name deblock graph', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.presetId, 'subtle_deblock');
      expect(plan.filter, DeblockFilterType.weak);
      expect(plan.block, 8);
      expect(plan.alpha, 0.098);
      expect(plan.beta, 0.05);
      expect(plan.gamma, 0.05);
      expect(plan.delta, 0.05);
      expect(plan.planes, 15);
      expect(plan.appliedFilter, isTrue);
      expect(plan.reportOnly, isFalse);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterNames, ['deblock']);
      expect(
        plan.filterGraph,
        'deblock=filter=weak:block=8:alpha=0.098:beta=0.05:gamma=0.05:delta=0.05',
      );
      expect(filterKeyOrder(plan.filterGraph), lockedDeblockKeys);
      expect(plan.filterGraph.contains('planes='), isFalse);
      expect(plan.frameCount, 48);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(deblockApplied),
      );
    });

    test('medium_deblock and strong_deblock raise type and thresholds', () {
      final medium = planner.plan(request(presetId: 'medium_deblock'));
      expect(
        medium.filterGraph,
        'deblock=filter=strong:block=8:alpha=0.098:beta=0.05:gamma=0.05:delta=0.05',
      );
      expect(medium.filter, DeblockFilterType.strong);
      expect(medium.block, 8);
      expect(medium.alpha, 0.098);
      expect(filterKeyOrder(medium.filterGraph), lockedDeblockKeys);
      expect(medium.filterGraph.contains('planes='), isFalse);

      final strong = planner.plan(request(presetId: 'strong_deblock'));
      expect(
        strong.filterGraph,
        'deblock=filter=strong:block=8:alpha=0.15:beta=0.08:gamma=0.08:delta=0.08',
      );
      expect(strong.filter, DeblockFilterType.strong);
      expect(strong.alpha, 0.15);
      expect(strong.beta, 0.08);
      expect(filterKeyOrder(strong.filterGraph), lockedDeblockKeys);
      expect(strong.filterGraph.contains('planes='), isFalse);
    });

    test('report_only emits no filter and does not change pixels', () {
      final plan = planner.plan(
        request(presetId: 'report_only', filter: 'weak', block: 16, alpha: 0.2),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(deblockReportOnly),
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        isNot(contains(deblockApplied)),
      );
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in DeblockPreset.catalog) {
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

    test('graphs never impersonate deband, denoise, sharpen, eq, LUT, or white-balance', () {
      for (final preset in DeblockPreset.catalog) {
        final plan = planner.plan(request(presetId: preset.id.id));
        final graph = plan.filterGraph;
        expect(graph.contains('deband'), isFalse);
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
        expect(graph.contains('avgblur'), isFalse);
        expect(graph.contains('boxblur'), isFalse);
        if (plan.appliedFilter) {
          expect(graph.startsWith('deblock='), isTrue);
          expect(filterKeyOrder(graph), lockedDeblockKeys);
          expect(graph.contains('filter='), isTrue);
          expect(graph.contains('block='), isTrue);
          expect(graph.contains('alpha='), isTrue);
          expect(graph.contains('beta='), isTrue);
          expect(graph.contains('gamma='), isTrue);
          expect(graph.contains('delta='), isTrue);
          expect(graph.contains('=f='), isFalse);
          expect(graph.contains(':f='), isFalse);
          expect(graph.contains(':a='), isFalse);
          expect(graph.contains(':b='), isFalse);
          expect(graph.contains(':g='), isFalse);
          expect(graph.contains(':d='), isFalse);
          expect(graph.contains(':p='), isFalse);
          expect(graph.contains('enable='), isFalse);
        }
      }
    });

    test('does not invent a block-artifact detection intensity', () {
      final plan = planner.plan(request());
      final json = plan.toJson();
      expect(json.containsKey('detectedBlocking'), isFalse);
      expect(json.containsKey('detectionIntensity'), isFalse);
      expect(json.containsKey('detectedStrength'), isFalse);
      expect(json.containsKey('blockingScore'), isFalse);
      expect(json.containsKey('autoDeblock'), isFalse);
      expect(
        plan.toCanonicalJsonString().contains('detectedBlocking'),
        isFalse,
      );
      expect(
        plan.diagnostics.any(
          (item) =>
              item.code == deblockApplied &&
              item.messageEn.contains('no block-artifact detection was run'),
        ),
        isTrue,
      );
    });

    test('planner is a pure function and does not launch FFmpeg', () {
      final first = planner.plan(request(presetId: 'medium_deblock'));
      final second = planner.plan(request(presetId: 'medium_deblock'));
      expect(first.canonicalHash, second.canonicalHash);
      expect(first.filterGraph, second.filterGraph);
      expect(first.filterGraph, isA<String>());
      expect(first.filterNames, ['deblock']);
      // The planner only returns a graph string; it has no I/O surface
      // and this test file does not import dart:io.
      expect(first.toJson().containsKey('ffmpegPath'), isFalse);
      expect(first.toJson().containsKey('processId'), isFalse);
    });

    test('planes is omitted at the default and emitted when non-default', () {
      final def = planner.plan(request(planes: 15));
      expect(def.planes, 15);
      expect(def.planesClamped, isFalse);
      expect(def.filterGraph.contains('planes='), isFalse);
      expect(filterKeyOrder(def.filterGraph), lockedDeblockKeys);

      final custom = planner.plan(request(planes: 7));
      expect(custom.planes, 7);
      expect(custom.filterGraph.endsWith(':planes=7'), isTrue);
      expect(
        custom.filterGraph,
        'deblock=filter=weak:block=8:alpha=0.098:beta=0.05:gamma=0.05:delta=0.05:planes=7',
      );
      expect(filterKeyOrder(custom.filterGraph), lockedDeblockKeysWithPlanes);
    });
  });

  group('filter / block / threshold / planes clamps', () {
    test('out-of-range block clamps into [4, 512]', () {
      expect(clampDeblockBlock(3), deblockMinBlock);
      expect(clampDeblockBlock(513), deblockMaxBlock);
      expect(clampDeblockBlock(0), deblockMinBlock);
      expect(clampDeblockBlock(10000), deblockMaxBlock);
      final low = planner.plan(request(block: 3));
      expect(low.block, deblockMinBlock);
      expect(low.blockClamped, isTrue);
      expect(low.filterGraph, contains('block=4'));
      expect(
        low.diagnostics.map((item) => item.code),
        contains(deblockBlockClamped),
      );
      final high = planner.plan(request(block: 513));
      expect(high.block, deblockMaxBlock);
      expect(high.blockClamped, isTrue);
      expect(high.filterGraph, contains('block=512'));
    });

    test('block boundaries 4 and 512 are applied verbatim', () {
      expect(clampDeblockBlock(deblockMinBlock), 4);
      expect(clampDeblockBlock(8), 8);
      expect(clampDeblockBlock(deblockMaxBlock), 512);
      final plan = planner.plan(request(block: 4));
      expect(plan.block, 4);
      expect(plan.blockClamped, isFalse);
      expect(plan.filterGraph, contains('block=4'));
      final top = planner.plan(request(block: 512));
      expect(top.block, 512);
      expect(top.blockClamped, isFalse);
      expect(top.filterGraph, contains('block=512'));
    });

    test('out-of-range thresholds clamp into [0, 1]', () {
      expect(clampDeblockThreshold(-0.1, 'alpha'), deblockMinThreshold);
      expect(clampDeblockThreshold(1.1, 'alpha'), deblockMaxThreshold);
      final plan = planner.plan(
        request(alpha: -1, beta: 1.5, gamma: -0.01, delta: 2),
      );
      expect(plan.alpha, deblockMinThreshold);
      expect(plan.beta, deblockMaxThreshold);
      expect(plan.gamma, deblockMinThreshold);
      expect(plan.delta, deblockMaxThreshold);
      expect(plan.thresholdClamped, isTrue);
      expect(plan.blockClamped, isFalse);
      expect(plan.planesClamped, isFalse);
      expect(
        plan.filterGraph,
        'deblock=filter=weak:block=8:alpha=0.0:beta=1.0:gamma=0.0:delta=1.0',
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(deblockThresholdClamped),
      );
    });

    test('threshold boundaries 0 and 1 are applied verbatim', () {
      expect(clampDeblockThreshold(deblockMinThreshold, 'alpha'), 0.0);
      expect(clampDeblockThreshold(deblockMaxThreshold, 'alpha'), 1.0);
      expect(clampDeblockThreshold(0.098, 'alpha'), 0.098);
      final plan = planner.plan(
        request(alpha: 0, beta: 1, gamma: 0.05, delta: 1),
      );
      expect(plan.alpha, 0);
      expect(plan.beta, 1);
      expect(plan.thresholdClamped, isFalse);
      expect(
        plan.filterGraph,
        'deblock=filter=weak:block=8:alpha=0.0:beta=1.0:gamma=0.05:delta=1.0',
      );
    });

    test('out-of-range planes clamps into [0, 15]', () {
      expect(clampDeblockPlanes(-1), deblockMinPlanes);
      expect(clampDeblockPlanes(16), deblockMaxPlanes);
      final low = planner.plan(request(planes: -1));
      expect(low.planes, deblockMinPlanes);
      expect(low.planesClamped, isTrue);
      expect(low.filterGraph, endsWith(':planes=0'));
      expect(
        low.diagnostics.map((item) => item.code),
        contains(deblockPlanesClamped),
      );
      final high = planner.plan(request(planes: 16));
      expect(high.planes, deblockMaxPlanes);
      expect(high.planesClamped, isTrue);
      // Default 15 is omitted even when the raw value was clamped to it.
      expect(high.filterGraph.contains('planes='), isFalse);
    });

    test('planes boundaries 0 and 15, and in-range overrides, stay exact', () {
      expect(clampDeblockPlanes(0), 0);
      expect(clampDeblockPlanes(15), 15);
      expect(clampDeblockPlanes(7), 7);
      final zero = planner.plan(request(planes: 0));
      expect(zero.planes, 0);
      expect(zero.planesClamped, isFalse);
      expect(filterKeyOrder(zero.filterGraph), lockedDeblockKeysWithPlanes);
      final inRange = planner.plan(
        request(
          filter: 'strong',
          block: 16,
          alpha: 0.2,
          beta: 0.1,
          gamma: 0.12,
          delta: 0.14,
          planes: 1,
        ),
      );
      expect(inRange.filter, DeblockFilterType.strong);
      expect(inRange.block, 16);
      expect(inRange.alpha, 0.2);
      expect(inRange.beta, 0.1);
      expect(inRange.gamma, 0.12);
      expect(inRange.delta, 0.14);
      expect(inRange.planes, 1);
      expect(inRange.blockClamped, isFalse);
      expect(inRange.thresholdClamped, isFalse);
      expect(inRange.planesClamped, isFalse);
      expect(
        inRange.filterGraph,
        'deblock=filter=strong:block=16:alpha=0.2:beta=0.1:gamma=0.12:delta=0.14:planes=1',
      );
      expect(filterKeyOrder(inRange.filterGraph), lockedDeblockKeysWithPlanes);
    });
  });

  group('plan JSON, hash and bounds', () {
    test('plan JSON round-trip is deterministic and hashed stably', () {
      final plan = planner.plan(
        request(presetId: 'medium_deblock', block: 16, alpha: 0.2, planes: 7),
      );
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, DeblockPlan.jsonKeys);
      expectJsonKeyOrder(
        jsonEncode(plan.diagnostics.first.toJson()),
        DeblockDiagnostic.jsonKeys,
      );
      final rewind = rewindCanonical(
        encoded,
        DeblockPlan.fromJson,
        (value) => jsonEncode(value.toJson()),
      );
      expect(rewind, encoded);
      final restored = DeblockPlan.fromJson(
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
                presetId: 'medium_deblock',
                block: 16,
                alpha: 0.2,
                planes: 7,
              ),
            )
            .canonicalHash,
        plan.canonicalHash,
      );
    });

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.deblock.v0';
      expect(() => DeblockPlan.fromJson(json), throwsCode(deblockInvalid));
    });

    test('parameter bounds stay inside the verified FFmpeg ranges', () {
      expect(deblockMinBlock, 4);
      expect(deblockMaxBlock, 512);
      expect(deblockDefaultBlock, 8);
      expect(deblockMinThreshold, 0.0);
      expect(deblockMaxThreshold, 1.0);
      expect(deblockDefaultAlpha, 0.098);
      expect(deblockDefaultBeta, 0.05);
      expect(deblockDefaultGamma, 0.05);
      expect(deblockDefaultDelta, 0.05);
      expect(deblockStrongAlpha, 0.15);
      expect(deblockStrongBeta, 0.08);
      expect(deblockStrongGamma, 0.08);
      expect(deblockStrongDelta, 0.08);
      expect(deblockMinPlanes, 0);
      expect(deblockMaxPlanes, 15);
      expect(deblockDefaultPlanes, 15);
      expect(deblockMaxSafeInt, (1 << 53) - 1);
      expect(deblockSchemaVersion, 'studio.deblock.v1');
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'subtle_deblock'),
          preset: DeblockPreset.mediumDeblock,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
