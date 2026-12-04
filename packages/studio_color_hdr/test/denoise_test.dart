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

DenoiseRequest request({
  int width = 160,
  int height = 90,
  double frameRate = 24,
  double durationSeconds = 2,
  String presetId = 'interview_light',
  double? noiseIntensity,
}) {
  return DenoiseRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    noiseIntensity: noiseIntensity,
  );
}

void main() {
  const planner = DenoisePlanner();

  group('DenoisePreset catalog', () {
    test('exposes the four Increment 26.03 identifiers in catalog order', () {
      expect(
        [for (final preset in DenoisePreset.catalog) preset.id.id],
        [
          'interview_light',
          'run_and_gun',
          'archival_nlmeans',
          'report_only',
        ],
      );
      expect(DenoisePreset.catalog, hasLength(4));
      expect(
        [for (final id in DenoisePresetId.catalog) id.id],
        [for (final preset in DenoisePreset.catalog) preset.id.id],
      );
    });

    test('carries bilingual names and distinct filter contracts', () {
      final interview = DenoisePreset.interviewLight;
      final runAndGun = DenoisePreset.runAndGun;
      final archival = DenoisePreset.archivalNlmeans;
      final report = DenoisePreset.reportOnlyPreset;

      expect(interview.nameZh, '访谈轻降噪');
      expect(interview.nameEn, 'Interview Light');
      expect(runAndGun.nameZh, '跑动加强');
      expect(runAndGun.nameEn, 'Run and Gun');
      expect(archival.nameZh, '档案非局部均值');
      expect(archival.nameEn, 'Archival Nlmeans');
      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');

      expect(interview.filterKind, DenoiseFilterKind.hqdn3d);
      expect(interview.lumaSpatial, denoiseInterviewLumaSpatial);
      expect(interview.lumaSpatial, 6.0);
      expect(interview.chromaSpatial, 4.5);
      expect(interview.lumaTmp, 2.0);
      expect(interview.chromaTmp, 1.5);
      expect(interview.reportOnly, isFalse);

      expect(runAndGun.filterKind, DenoiseFilterKind.hqdn3d);
      expect(runAndGun.lumaSpatial, 10.0);
      expect(runAndGun.chromaSpatial, 8.0);
      expect(runAndGun.lumaTmp, 12.0);
      expect(runAndGun.chromaTmp, 9.0);
      expect(runAndGun.reportOnly, isFalse);
      expect(runAndGun.lumaSpatial, greaterThan(interview.lumaSpatial));
      expect(runAndGun.lumaTmp, greaterThan(interview.lumaTmp));

      expect(archival.filterKind, DenoiseFilterKind.nlmeans);
      expect(archival.nlmeansStrength, denoiseArchivalNlmeansStrength);
      expect(archival.nlmeansStrength, 6.0);
      expect(archival.nlmeansPatch, denoiseNlmeansDefaultPatch);
      expect(archival.nlmeansResearch, denoiseNlmeansDefaultResearch);
      expect(archival.reportOnly, isFalse);

      expect(report.filterKind, DenoiseFilterKind.none);
      expect(report.reportOnly, isTrue);
    });

    test('FFmpeg filter-kind catalog matches verified 7.1.5 names', () {
      expect(
        [for (final kind in DenoiseFilterKind.catalog) kind.id],
        ['hqdn3d', 'nlmeans', 'none'],
      );
      expect(DenoiseFilterKind.fromId('nlmeans'), DenoiseFilterKind.nlmeans);
      expect(
        () => DenoiseFilterKind.fromId('avgblur'),
        throwsCode(denoiseInvalid),
      );
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in DenoisePreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, DenoisePreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          DenoisePreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          DenoisePreset.fromJson(preset.toJson()).toCanonicalJsonString(),
        );
        expect(
          DenoisePreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown preset id throws a stable error code', () {
      expect(
        () => DenoisePreset.fromId('not_a_preset'),
        throwsCode(denoiseUnknownPreset),
      );
      expect(
        () => request(presetId: 'not_a_preset'),
        throwsCode(denoiseUnknownPreset),
      );
    });

    test(
      'fromJson rejects a strength that is not the catalog contract',
      () {
        final json = Map<String, dynamic>.from(
          DenoisePreset.interviewLight.toJson(),
        );
        json['lumaSpatial'] = 99.0;
        expect(
          () => DenoisePreset.fromJson(json),
          throwsCode(denoiseInvalid),
        );
        json['lumaSpatial'] = 2.0;
        json['filterKind'] = 'nlmeans';
        expect(
          () => DenoisePreset.fromJson(json),
          throwsCode(denoiseInvalid),
        );
      },
    );
  });

  group('DenoiseRequest validation', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(denoiseInvalid));
      expect(() => request(height: 0), throwsCode(denoiseInvalid));
      expect(
        () => request(width: denoiseMaxDimension + 1),
        throwsCode(denoiseInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(denoiseInvalid));
      expect(() => request(frameRate: 241), throwsCode(denoiseInvalid));
      expect(() => request(durationSeconds: 0), throwsCode(denoiseInvalid));
      expect(
        () => request(durationSeconds: denoiseMaxDurationSeconds + 1),
        throwsCode(denoiseInvalid),
      );
      expect(
        () =>
            request(frameRate: 1, durationSeconds: denoiseMinDurationSeconds),
        throwsCode(denoiseInvalid),
      );
    });

    test('rejects a noise intensity outside 0..1', () {
      expect(
        () => request(noiseIntensity: -0.1),
        throwsCode(denoiseInvalid),
      );
      expect(
        () => request(noiseIntensity: 1.1),
        throwsCode(denoiseInvalid),
      );
      expect(
        () => request(noiseIntensity: double.nan),
        throwsCode(denoiseInvalid),
      );
    });

    test('JSON round-trip preserves optional noise intensity and key order', () {
      final original = request(noiseIntensity: 0.42);
      expect(original.frameCount, 48);
      expect(original.noiseIntensity, 0.42);
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, DenoiseRequest.jsonKeys);
      final restored = DenoiseRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
      expect(restored.noiseIntensity, 0.42);
    });
  });

  group('noise hint', () {
    test('flags a near-zero intensity as weak noise', () {
      final hint = DenoiseNoiseHint(intensity: 0.001);
      expect(hint.isWeak, isTrue);
      expect(hint.noiseScore, 0.001);
    });

    test('flags a strong intensity as not weak', () {
      final hint = DenoiseNoiseHint(intensity: 0.25);
      expect(hint.isWeak, isFalse);
      expect(hint.intensity, greaterThan(denoiseWeakNoiseThreshold));
    });
  });

  group('planner filter graphs', () {
    test('interview_light emits a spatial-biased hqdn3d graph', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.presetId, 'interview_light');
      expect(plan.filterKind, DenoiseFilterKind.hqdn3d);
      expect(plan.lumaSpatial, 6.0);
      expect(plan.chromaSpatial, 4.5);
      expect(plan.lumaTmp, 2.0);
      expect(plan.chromaTmp, 1.5);
      expect(plan.appliedFilter, isTrue);
      expect(plan.reportOnly, isFalse);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterNames, ['hqdn3d']);
      expect(
        plan.filterGraph,
        'hqdn3d=luma_spatial=6.0:chroma_spatial=4.5:luma_tmp=2.0:chroma_tmp=1.5',
      );
      expect(plan.frameCount, 48);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(denoiseNoNoiseHint),
      );
    });

    test('run_and_gun emits a stronger hqdn3d with temporal terms', () {
      final plan = planner.plan(request(presetId: 'run_and_gun'));
      expect(plan.filterKind, DenoiseFilterKind.hqdn3d);
      expect(plan.lumaSpatial, 10.0);
      expect(plan.lumaTmp, 12.0);
      expect(plan.chromaTmp, 9.0);
      expect(
        plan.filterGraph,
        'hqdn3d=luma_spatial=10.0:chroma_spatial=8.0:luma_tmp=12.0:chroma_tmp=9.0',
      );
      expect(plan.appliedFilter, isTrue);
    });

    test('archival_nlmeans emits nlmeans at medium strength', () {
      final plan = planner.plan(request(presetId: 'archival_nlmeans'));
      expect(plan.filterKind, DenoiseFilterKind.nlmeans);
      expect(plan.nlmeansStrength, 6.0);
      expect(plan.nlmeansPatch, 7);
      expect(plan.nlmeansResearch, 15);
      expect(plan.filterNames, ['nlmeans']);
      expect(plan.filterGraph, 'nlmeans=s=6.0:p=7:pc=0:r=15:rc=0');
      expect(plan.appliedFilter, isTrue);
    });

    test('report_only emits no filter and does not change pixels', () {
      final plan = planner.plan(
        request(presetId: 'report_only', noiseIntensity: 0.4),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.filterKind, DenoiseFilterKind.none);
      expect(plan.noiseHint, isNotNull);
      expect(plan.noiseScore, closeTo(0.4, 1e-12));
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(denoiseReportOnly),
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        isNot(contains(denoiseNoiseDetected)),
      );
    });

    test('planPreset matches plan() for every catalog id', () {
      for (final preset in DenoisePreset.catalog) {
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

    test('repair graphs never impersonate deflicker, legalize, LUT or blur', () {
      for (final preset in DenoisePreset.catalog) {
        final plan = planner.plan(request(presetId: preset.id.id));
        final graph = plan.filterGraph;
        expect(graph.contains('deflicker'), isFalse);
        expect(graph.contains('limiter'), isFalse);
        expect(graph.contains('lut'), isFalse);
        expect(graph.contains('lut3d'), isFalse);
        expect(graph.contains('tonemap'), isFalse);
        expect(graph.contains('avgblur'), isFalse);
        expect(graph.contains('boxblur'), isFalse);
        expect(graph.contains('curves'), isFalse);
        if (plan.appliedFilter) {
          if (plan.filterKind == DenoiseFilterKind.hqdn3d) {
            expect(graph.startsWith('hqdn3d='), isTrue);
            expect(graph.contains('luma_spatial='), isTrue);
            expect(graph.contains('chroma_spatial='), isTrue);
            expect(graph.contains('luma_tmp='), isTrue);
            expect(graph.contains('chroma_tmp='), isTrue);
          } else if (plan.filterKind == DenoiseFilterKind.nlmeans) {
            expect(graph.startsWith('nlmeans='), isTrue);
            expect(graph.contains('s='), isTrue);
            expect(graph.contains('p='), isTrue);
            expect(graph.contains('r='), isTrue);
          }
        }
      }
    });
  });

  group('planner decisions from noise hints', () {
    test('strong noise on a repair preset emits a filter and a warning', () {
      final plan = planner.plan(request(noiseIntensity: 0.35));
      expect(plan.appliedFilter, isTrue);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterGraph.startsWith('hqdn3d='), isTrue);
      expect(plan.noiseHint!.isWeak, isFalse);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(denoiseNoiseDetected),
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        isNot(contains(denoiseNoiseWeak)),
      );
    });

    test(
      'weak noise withholds the repair filter and leaves pixels unchanged',
      () {
        final plan = planner.plan(request(noiseIntensity: 0.001));
        expect(plan.appliedFilter, isFalse);
        expect(plan.pixelsUnchanged, isTrue);
        expect(plan.filterGraph, isEmpty);
        expect(plan.filterNames, isEmpty);
        expect(plan.reportOnly, isFalse);
        expect(
          plan.diagnostics.map((item) => item.code),
          contains(denoiseNoiseWeak),
        );
      },
    );

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'interview_light'),
          preset: DenoisePreset.archivalNlmeans,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('plan JSON and hash', () {
    test('JSON round-trip is lexicographic and hash-stable', () {
      final plan = planner.plan(
        request(presetId: 'run_and_gun', noiseIntensity: 0.4),
      );
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, DenoisePlan.jsonKeys);
      expectJsonKeyOrder(
        jsonEncode(plan.noiseHint!.toJson()),
        DenoiseNoiseHint.jsonKeys,
      );
      expectJsonKeyOrder(
        jsonEncode(plan.diagnostics.first.toJson()),
        DenoiseDiagnostic.jsonKeys,
      );
      final rewind = rewindCanonical(
        encoded,
        DenoisePlan.fromJson,
        (value) => jsonEncode(value.toJson()),
      );
      expect(rewind, encoded);
      final restored = DenoisePlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, plan);
      expect(restored.canonicalHash, plan.canonicalHash);
      expect(plan.canonicalHash, startsWith('sha256:'));
      expect(plan.canonicalHash.length, 7 + 64);
      expect(
        planner
            .plan(
              request(presetId: 'run_and_gun', noiseIntensity: 0.4),
            )
            .canonicalHash,
        plan.canonicalHash,
      );
    });

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.denoise.v0';
      expect(() => DenoisePlan.fromJson(json), throwsCode(denoiseInvalid));
    });

    test('parameter bounds stay inside the verified FFmpeg ranges', () {
      expect(denoiseNlmeansMinStrength, 1.0);
      expect(denoiseNlmeansMaxStrength, 30.0);
      expect(denoiseNlmeansDefaultStrength, 1.0);
      expect(denoiseNlmeansMinWindow, 0);
      expect(denoiseNlmeansMaxWindow, 99);
      expect(denoiseMaxSafeInt, (1 << 53) - 1);
      expect(
        denoiseArchivalNlmeansStrength,
        inInclusiveRange(denoiseNlmeansMinStrength, denoiseNlmeansMaxStrength),
      );
      expect(denoiseInterviewLumaSpatial, greaterThan(0));
      expect(denoiseRunAndGunLumaTmp, greaterThan(0));
    });
  });
}
