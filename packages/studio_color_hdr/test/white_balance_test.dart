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

WhiteBalanceRequest request({
  int width = 160,
  int height = 90,
  double frameRate = 24,
  double durationSeconds = 2,
  String presetId = 'daylight_5600',
  double? temperatureKelvin,
  double? mix,
  double? pl,
}) {
  return WhiteBalanceRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    temperatureKelvin: temperatureKelvin,
    mix: mix,
    pl: pl,
  );
}

void main() {
  const planner = WhiteBalancePlanner();

  group('WhiteBalancePreset catalog', () {
    test('exposes the four Increment 27.03 identifiers in catalog order', () {
      expect(
        [for (final preset in WhiteBalancePreset.catalog) preset.id.id],
        [
          'daylight_5600',
          'tungsten_3200',
          'cloudy_6500',
          'report_only',
        ],
      );
      expect(WhiteBalancePreset.catalog, hasLength(4));
      expect(
        [for (final id in WhiteBalancePresetId.catalog) id.id],
        [for (final preset in WhiteBalancePreset.catalog) preset.id.id],
      );
    });

    test('carries bilingual names and exact Kelvin / mix / pl contracts', () {
      final daylight = WhiteBalancePreset.daylight5600;
      final tungsten = WhiteBalancePreset.tungsten3200;
      final cloudy = WhiteBalancePreset.cloudy6500;
      final report = WhiteBalancePreset.reportOnlyPreset;

      expect(daylight.nameZh, '日光 5600K');
      expect(daylight.nameEn, 'Daylight 5600K');
      expect(daylight.temperatureKelvin, 5600.0);
      expect(daylight.mix, 1.0);
      expect(daylight.pl, 0.0);
      expect(daylight.reportOnly, isFalse);

      expect(tungsten.nameZh, '钨丝灯 3200K');
      expect(tungsten.nameEn, 'Tungsten 3200K');
      expect(tungsten.temperatureKelvin, 3200.0);
      expect(tungsten.mix, 1.0);
      expect(tungsten.pl, 0.0);
      expect(tungsten.reportOnly, isFalse);

      expect(cloudy.nameZh, '阴天 6500K');
      expect(cloudy.nameEn, 'Cloudy 6500K');
      expect(cloudy.temperatureKelvin, 6500.0);
      expect(cloudy.mix, 1.0);
      expect(cloudy.pl, 0.0);
      expect(cloudy.reportOnly, isFalse);

      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');
      expect(report.reportOnly, isTrue);
      expect(report.temperatureKelvin, whiteBalanceDefaultKelvin);
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in WhiteBalancePreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, WhiteBalancePreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          WhiteBalancePreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          WhiteBalancePreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          WhiteBalancePreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown preset id throws a stable error code', () {
      expect(
        () => WhiteBalancePreset.fromId('not_a_preset'),
        throwsCode(whiteBalanceUnknownPreset),
      );
      expect(
        () => request(presetId: 'not_a_preset'),
        throwsCode(whiteBalanceUnknownPreset),
      );
    });

    test('fromJson rejects a Kelvin that is not the catalog contract', () {
      final json = Map<String, dynamic>.from(
        WhiteBalancePreset.daylight5600.toJson(),
      );
      json['temperatureKelvin'] = 5000.0;
      expect(
        () => WhiteBalancePreset.fromJson(json),
        throwsCode(whiteBalanceInvalid),
      );
    });
  });

  group('WhiteBalanceRequest validation', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(whiteBalanceInvalid));
      expect(() => request(height: 0), throwsCode(whiteBalanceInvalid));
      expect(
        () => request(width: whiteBalanceMaxDimension + 1),
        throwsCode(whiteBalanceInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(whiteBalanceInvalid));
      expect(() => request(frameRate: 241), throwsCode(whiteBalanceInvalid));
      expect(
        () => request(durationSeconds: 0),
        throwsCode(whiteBalanceInvalid),
      );
      expect(
        () => request(durationSeconds: whiteBalanceMaxDurationSeconds + 1),
        throwsCode(whiteBalanceInvalid),
      );
      expect(
        () => request(
          frameRate: 1,
          durationSeconds: whiteBalanceMinDurationSeconds,
        ),
        throwsCode(whiteBalanceInvalid),
      );
    });

    test('rejects non-finite Kelvin / mix / pl overrides', () {
      expect(
        () => request(temperatureKelvin: double.nan),
        throwsCode(whiteBalanceInvalid),
      );
      expect(
        () => request(mix: double.infinity),
        throwsCode(whiteBalanceInvalid),
      );
      expect(
        () => request(pl: double.negativeInfinity),
        throwsCode(whiteBalanceInvalid),
      );
    });

    test('JSON round-trip preserves optional overrides and key order', () {
      final original = request(
        temperatureKelvin: 4800,
        mix: 0.75,
        pl: 0.25,
      );
      expect(original.frameCount, 48);
      expect(original.temperatureKelvin, 4800);
      expect(original.mix, 0.75);
      expect(original.pl, 0.25);
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, WhiteBalanceRequest.jsonKeys);
      final restored = WhiteBalanceRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('planner filter graphs', () {
    test('daylight_5600 emits the verified colortemperature graph', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.presetId, 'daylight_5600');
      expect(plan.temperatureKelvin, 5600.0);
      expect(plan.mix, 1.0);
      expect(plan.pl, 0.0);
      expect(plan.appliedFilter, isTrue);
      expect(plan.reportOnly, isFalse);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterNames, ['colortemperature']);
      expect(
        plan.filterGraph,
        'colortemperature=temperature=5600.0:mix=1.0:pl=0.0',
      );
      expect(plan.frameCount, 48);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(whiteBalanceApplied),
      );
    });

    test('tungsten_3200 and cloudy_6500 emit matching Kelvin graphs', () {
      final tungsten = planner.plan(request(presetId: 'tungsten_3200'));
      expect(
        tungsten.filterGraph,
        'colortemperature=temperature=3200.0:mix=1.0:pl=0.0',
      );
      expect(tungsten.temperatureKelvin, 3200.0);

      final cloudy = planner.plan(request(presetId: 'cloudy_6500'));
      expect(
        cloudy.filterGraph,
        'colortemperature=temperature=6500.0:mix=1.0:pl=0.0',
      );
      expect(cloudy.temperatureKelvin, 6500.0);
    });

    test('report_only emits no filter and does not change pixels', () {
      final plan = planner.plan(
        request(presetId: 'report_only', temperatureKelvin: 4000),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(whiteBalanceReportOnly),
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        isNot(contains(whiteBalanceApplied)),
      );
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in WhiteBalancePreset.catalog) {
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

    test('graphs never impersonate colorbalance, LUT, eq, denoise or deflicker',
        () {
      for (final preset in WhiteBalancePreset.catalog) {
        final plan = planner.plan(request(presetId: preset.id.id));
        final graph = plan.filterGraph;
        expect(graph.contains('colorbalance'), isFalse);
        expect(graph.contains('lut3d'), isFalse);
        expect(graph.contains('lut='), isFalse);
        expect(graph.contains('eq='), isFalse);
        expect(graph.contains('hqdn3d'), isFalse);
        expect(graph.contains('nlmeans'), isFalse);
        expect(graph.contains('deflicker'), isFalse);
        expect(graph.contains('tonemap'), isFalse);
        if (plan.appliedFilter) {
          expect(graph.startsWith('colortemperature='), isTrue);
          expect(graph.contains('temperature='), isTrue);
          expect(graph.contains('mix='), isTrue);
          expect(graph.contains('pl='), isTrue);
        }
      }
    });
  });

  group('Kelvin / mix / pl clamping and overrides', () {
    test('caller Kelvin below the floor is clamped to 1000', () {
      final plan = planner.plan(request(temperatureKelvin: 200));
      expect(plan.temperatureKelvin, whiteBalanceMinKelvin);
      expect(plan.kelvinClamped, isTrue);
      expect(
        plan.filterGraph,
        'colortemperature=temperature=1000.0:mix=1.0:pl=0.0',
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(whiteBalanceKelvinClamped),
      );
    });

    test('caller Kelvin above the ceiling is clamped to 40000', () {
      final plan = planner.plan(request(temperatureKelvin: 90000));
      expect(plan.temperatureKelvin, whiteBalanceMaxKelvin);
      expect(plan.kelvinClamped, isTrue);
      expect(
        plan.filterGraph,
        'colortemperature=temperature=40000.0:mix=1.0:pl=0.0',
      );
    });

    test('in-range Kelvin / mix / pl overrides are applied verbatim', () {
      final plan = planner.plan(
        request(temperatureKelvin: 4500, mix: 0.5, pl: 0.25),
      );
      expect(plan.temperatureKelvin, 4500.0);
      expect(plan.mix, 0.5);
      expect(plan.pl, 0.25);
      expect(plan.kelvinClamped, isFalse);
      expect(plan.mixPlClamped, isFalse);
      expect(
        plan.filterGraph,
        'colortemperature=temperature=4500.0:mix=0.5:pl=0.25',
      );
    });

    test('out-of-range mix / pl are clamped into [0, 1]', () {
      final plan = planner.plan(request(mix: 1.5, pl: -0.25));
      expect(plan.mix, 1.0);
      expect(plan.pl, 0.0);
      expect(plan.mixPlClamped, isTrue);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(whiteBalanceMixPlClamped),
      );
    });

    test('clamp helpers match the FFmpeg-legal bounds', () {
      expect(clampWhiteBalanceKelvin(999), 1000.0);
      expect(clampWhiteBalanceKelvin(40001), 40000.0);
      expect(clampWhiteBalanceKelvin(5600), 5600.0);
      expect(clampWhiteBalanceMixPl(-1, 'mix'), 0.0);
      expect(clampWhiteBalanceMixPl(2, 'pl'), 1.0);
      expect(clampWhiteBalanceMixPl(0.3, 'mix'), 0.3);
    });
  });

  group('no forged AWB timestamps', () {
    test('request and plan JSON never invent detection timestamps', () {
      final plan = planner.plan(
        request(presetId: 'tungsten_3200', temperatureKelvin: 3200),
      );
      final requestJson = plan.request.toJson();
      final planJson = plan.toJson();
      for (final key in [
        'awbDetectedAt',
        'detectedAt',
        'detectionTimestamp',
        'awbTimestamp',
        'autoWhiteBalanceAt',
      ]) {
        expect(requestJson.containsKey(key), isFalse);
        expect(planJson.containsKey(key), isFalse);
      }
      final encoded = plan.toCanonicalJsonString();
      expect(encoded.contains('awbDetectedAt'), isFalse);
      expect(encoded.contains('detectionTimestamp'), isFalse);
      expect(encoded.contains('autoWhiteBalance'), isFalse);
    });
  });

  group('plan JSON and hash', () {
    test('JSON round-trip is lexicographic and hash-stable', () {
      final plan = planner.plan(
        request(presetId: 'cloudy_6500', mix: 0.8, pl: 0.1),
      );
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, WhiteBalancePlan.jsonKeys);
      expectJsonKeyOrder(
        jsonEncode(plan.diagnostics.first.toJson()),
        WhiteBalanceDiagnostic.jsonKeys,
      );
      final rewind = rewindCanonical(
        encoded,
        WhiteBalancePlan.fromJson,
        (value) => jsonEncode(value.toJson()),
      );
      expect(rewind, encoded);
      final restored = WhiteBalancePlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, plan);
      expect(restored.canonicalHash, plan.canonicalHash);
      expect(plan.canonicalHash, startsWith('sha256:'));
      expect(plan.canonicalHash.length, 7 + 64);
      expect(
        planner
            .plan(request(presetId: 'cloudy_6500', mix: 0.8, pl: 0.1))
            .canonicalHash,
        plan.canonicalHash,
      );
    });

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.white_balance.v0';
      expect(
        () => WhiteBalancePlan.fromJson(json),
        throwsCode(whiteBalanceInvalid),
      );
    });

    test('parameter bounds stay inside the verified FFmpeg ranges', () {
      expect(whiteBalanceMinKelvin, 1000.0);
      expect(whiteBalanceMaxKelvin, 40000.0);
      expect(whiteBalanceDefaultKelvin, 6500.0);
      expect(whiteBalanceDaylightKelvin, 5600.0);
      expect(whiteBalanceTungstenKelvin, 3200.0);
      expect(whiteBalanceCloudyKelvin, 6500.0);
      expect(whiteBalanceMaxSafeInt, (1 << 53) - 1);
      expect(whiteBalanceDefaultMix, 1.0);
      expect(whiteBalanceDefaultPl, 0.0);
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'daylight_5600'),
          preset: WhiteBalancePreset.tungsten3200,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
