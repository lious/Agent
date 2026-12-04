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

/// Locked long-name key order for the Increment 31.03 `colorspace`
/// graph.
const lockedColorspaceKeys = <String>[
  'all',
  'iall',
  'range',
  'irange',
  'format',
];

List<String> filterKeyOrder(String graph) {
  expect(graph.startsWith('colorspace='), isTrue);
  return [
    for (final part in graph.substring('colorspace='.length).split(':'))
      part.split('=').first,
  ];
}

ColorspaceMatrixRequest request({
  int width = 320,
  int height = 180,
  double frameRate = 24,
  double durationSeconds = 2,
  String? presetId = 'matrix_601_525_to_709',
  String? inputMatrix,
  String? outputMatrix,
  String? inputRange,
  String? outputRange,
}) {
  return ColorspaceMatrixRequest(
    width: width,
    height: height,
    frameRate: frameRate,
    durationSeconds: durationSeconds,
    presetId: presetId,
    inputMatrix: inputMatrix,
    outputMatrix: outputMatrix,
    inputRange: inputRange,
    outputRange: outputRange,
  );
}

void main() {
  const planner = ColorspaceMatrixPlanner();

  group('ColorspaceMatrixPreset catalog', () {
    test('exposes the four Increment 31.03 identifiers in catalog order', () {
      expect(
        [for (final preset in ColorspaceMatrixPreset.catalog) preset.id.id],
        [
          'matrix_601_525_to_709',
          'matrix_601_625_to_709',
          'matrix_709_to_601_525',
          'report_only',
        ],
      );
      expect(ColorspaceMatrixPreset.catalog, hasLength(4));
      expect(
        [for (final id in ColorspaceMatrixPresetId.catalog) id.id],
        [for (final preset in ColorspaceMatrixPreset.catalog) preset.id.id],
      );
      expect(
        [
          for (final preset in ColorspaceMatrixPreset.catalog) preset.id.id,
        ].any((id) => id.contains('range') || id.contains('tv_pc')),
        isFalse,
      );
    });

    test('carries bilingual names and exact locked contracts', () {
      final to709 = ColorspaceMatrixPreset.matrix601525To709;
      final pal = ColorspaceMatrixPreset.matrix601625To709;
      final to601 = ColorspaceMatrixPreset.matrix709To601525;
      final report = ColorspaceMatrixPreset.reportOnlyPreset;

      expect(to709.nameZh, '601/170M 转 709');
      expect(to709.nameEn, '601/170M to 709');
      expect(to709.inputMatrix, ColorspaceMatrixToken.smpte170m);
      expect(to709.outputMatrix, ColorspaceMatrixToken.bt709);
      expect(to709.inputRange, ColorspaceRangeToken.tv);
      expect(to709.outputRange, ColorspaceRangeToken.tv);
      expect(to709.reportOnly, isFalse);
      expect(to709.lockedFilterGraph, colorspaceMatrix601525To709Graph);

      expect(pal.nameZh, '601/625 转 709');
      expect(pal.nameEn, '601/625 to 709');
      expect(pal.inputMatrix, ColorspaceMatrixToken.bt601625);
      expect(pal.inputMatrix!.id, 'bt601-6-625');
      expect(pal.outputMatrix, ColorspaceMatrixToken.bt709);
      expect(pal.lockedFilterGraph, colorspaceMatrix601625To709Graph);
      expect(pal.lockedFilterGraph.contains('bt470bg'), isFalse);

      expect(to601.nameZh, '709 转 601/170M');
      expect(to601.nameEn, '709 to 601/170M');
      expect(to601.inputMatrix, ColorspaceMatrixToken.bt709);
      expect(to601.outputMatrix, ColorspaceMatrixToken.smpte170m);
      expect(to601.lockedFilterGraph, colorspaceMatrix709To601525Graph);

      expect(report.nameZh, '仅报告');
      expect(report.nameEn, 'Report Only');
      expect(report.reportOnly, isTrue);
      expect(report.inputMatrix, isNull);
      expect(report.outputMatrix, isNull);
      expect(report.lockedFilterGraph, isEmpty);
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in ColorspaceMatrixPreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, ColorspaceMatrixPreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          ColorspaceMatrixPreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          ColorspaceMatrixPreset.fromJson(
            preset.toJson(),
          ).toCanonicalJsonString(),
        );
        expect(
          ColorspaceMatrixPreset.fromJson(preset.toJson()).canonicalHash,
          preset.canonicalHash,
        );
      }
    });

    test('unknown preset id throws a stable error code', () {
      expect(
        () => ColorspaceMatrixPreset.fromId('not_a_preset'),
        throwsCode(colorspaceMatrixUnknownPreset),
      );
      expect(
        () => request(presetId: 'not_a_preset'),
        throwsCode(colorspaceMatrixUnknownPreset),
      );
      expect(
        () => request(presetId: 'tv_to_pc'),
        throwsCode(colorspaceMatrixUnknownPreset),
      );
    });

    test('fromJson rejects a matrix that is not the catalog contract', () {
      final json = Map<String, dynamic>.from(
        ColorspaceMatrixPreset.matrix601525To709.toJson(),
      );
      json['inputMatrix'] = 'bt709';
      expect(
        () => ColorspaceMatrixPreset.fromJson(json),
        throwsCode(colorspaceMatrixInvalid),
      );
    });
  });

  group('ColorspaceMatrixRequest validation', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(colorspaceMatrixInvalid));
      expect(() => request(height: 0), throwsCode(colorspaceMatrixInvalid));
      expect(
        () => request(width: colorspaceMatrixMaxDimension + 1),
        throwsCode(colorspaceMatrixInvalid),
      );
    });

    test('rejects out-of-range frame rate, duration, or a still', () {
      expect(() => request(frameRate: 0), throwsCode(colorspaceMatrixInvalid));
      expect(() => request(frameRate: 241), throwsCode(colorspaceMatrixInvalid));
      expect(
        () => request(durationSeconds: 0),
        throwsCode(colorspaceMatrixInvalid),
      );
      expect(
        () => request(
          durationSeconds: colorspaceMatrixMaxDurationSeconds + 1,
        ),
        throwsCode(colorspaceMatrixInvalid),
      );
      expect(
        () => request(
          frameRate: 1,
          durationSeconds: colorspaceMatrixMinDurationSeconds,
        ),
        throwsCode(colorspaceMatrixInvalid),
      );
    });

    test('rejects unknown matrix or range tokens', () {
      expect(
        () => request(inputMatrix: 'auto'),
        throwsCode(colorspaceMatrixInvalid),
      );
      expect(
        () => request(outputMatrix: 'rec709'),
        throwsCode(colorspaceMatrixInvalid),
      );
      expect(
        () => request(inputRange: 'mpeg'),
        throwsCode(colorspaceMatrixInvalid),
      );
      expect(
        () => request(outputRange: 'jpeg'),
        throwsCode(colorspaceMatrixInvalid),
      );
      expect(
        () => request(inputMatrix: 'smpte170m', outputMatrix: 'bt709'),
        isNot(throwsA(anything)),
      );
      expect(
        () => request(inputRange: 'tv', outputRange: 'pc'),
        isNot(throwsA(anything)),
      );
    });

    test('JSON round-trip preserves optional declarations and key order', () {
      final original = request(
        inputMatrix: 'smpte170m',
        outputMatrix: 'bt709',
        inputRange: 'tv',
        outputRange: 'tv',
      );
      expect(original.frameCount, 48);
      expect(original.hasCompleteDeclaration, isTrue);
      expect(original.inputMatrix, 'smpte170m');
      expect(original.outputMatrix, 'bt709');
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, ColorspaceMatrixRequest.jsonKeys);
      final restored = ColorspaceMatrixRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('planner filter graphs', () {
    test('matrix_601_525_to_709 emits the locked colorspace graph', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.presetId, 'matrix_601_525_to_709');
      expect(plan.inputMatrix, 'smpte170m');
      expect(plan.outputMatrix, 'bt709');
      expect(plan.inputRange, 'tv');
      expect(plan.outputRange, 'tv');
      expect(plan.outputFormat, 'yuv420p');
      expect(plan.appliedFilter, isTrue);
      expect(plan.reportOnly, isFalse);
      expect(plan.pixelsUnchanged, isFalse);
      expect(plan.filterNames, ['colorspace']);
      expect(plan.filterGraph, colorspaceMatrix601525To709Graph);
      expect(
        plan.filterGraph,
        'colorspace=all=bt709:iall=smpte170m:range=tv:irange=tv:format=yuv420p',
      );
      expect(filterKeyOrder(plan.filterGraph), lockedColorspaceKeys);
      expect(plan.frameCount, 48);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(colorspaceMatrixApplied),
      );
    });

    test('matrix_601_625_to_709 nails iall=bt601-6-625, not bt470bg', () {
      final plan = planner.plan(request(presetId: 'matrix_601_625_to_709'));
      expect(plan.ok, isTrue);
      expect(plan.inputMatrix, 'bt601-6-625');
      expect(plan.outputMatrix, 'bt709');
      expect(plan.filterGraph, colorspaceMatrix601625To709Graph);
      expect(
        plan.filterGraph,
        'colorspace=all=bt709:iall=bt601-6-625:range=tv:irange=tv:format=yuv420p',
      );
      expect(plan.filterGraph.contains('bt470bg'), isFalse);
      expect(filterKeyOrder(plan.filterGraph), lockedColorspaceKeys);
    });

    test('matrix_709_to_601_525 emits the locked reverse graph', () {
      final plan = planner.plan(request(presetId: 'matrix_709_to_601_525'));
      expect(plan.filterGraph, colorspaceMatrix709To601525Graph);
      expect(
        plan.filterGraph,
        'colorspace=all=smpte170m:iall=bt709:range=tv:irange=tv:format=yuv420p',
      );
      expect(plan.inputMatrix, 'bt709');
      expect(plan.outputMatrix, 'smpte170m');
      expect(filterKeyOrder(plan.filterGraph), lockedColorspaceKeys);
    });

    test('report_only emits no filter and echoes the declared matrix/range', () {
      final plan = planner.plan(
        request(
          presetId: 'report_only',
          inputMatrix: 'smpte170m',
          outputMatrix: 'bt709',
          inputRange: 'tv',
          outputRange: 'tv',
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.inputMatrix, 'smpte170m');
      expect(plan.outputMatrix, 'bt709');
      expect(plan.inputRange, 'tv');
      expect(plan.outputRange, 'tv');
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(colorspaceMatrixReportOnly),
      );
      expect(
        plan.diagnostics.map((item) => item.code),
        isNot(contains(colorspaceMatrixApplied)),
      );
      expect(
        plan.diagnostics.first.messageEn,
        contains('iall=smpte170m'),
      );
      expect(plan.diagnostics.first.messageEn, contains('all=bt709'));
      expect(plan.diagnostics.first.messageEn, contains('irange=tv'));
      expect(plan.diagnostics.first.messageEn, contains('range=tv'));
    });

    test(
      'incomplete declaration returns insufficientColorspaceSpec and an empty graph',
      () {
        final report = planner.plan(request(presetId: 'report_only'));
        expect(report.ok, isFalse);
        expect(report.errorCode, insufficientColorspaceSpec);
        expect(report.errorCode, colorspaceMatrixInsufficientSpec);
        expect(report.filterGraph, isEmpty);
        expect(report.filterGraph.contains('colorspace'), isFalse);
        expect(report.filterNames, isEmpty);
        expect(report.appliedFilter, isFalse);
        expect(report.pixelsUnchanged, isTrue);
        expect(
          report.diagnostics.map((item) => item.code),
          contains(insufficientColorspaceSpec),
        );

        final missing = planner.plan(
          request(
            presetId: null,
            inputMatrix: 'smpte170m',
            outputRange: 'tv',
          ),
        );
        expect(missing.ok, isFalse);
        expect(missing.errorCode, insufficientColorspaceSpec);
        expect(missing.filterGraph, isEmpty);
        expect(missing.preset, isNull);
        expect(missing.filterGraph, isNot(equals('colorspace')));
      },
    );

    test('planPreset matches plan() for every catalog apply id', () {
      for (final preset in ColorspaceMatrixPreset.catalog) {
        if (preset.reportOnly) {
          final direct = planner.plan(
            request(
              presetId: preset.id.id,
              inputMatrix: 'smpte170m',
              outputMatrix: 'bt709',
              inputRange: 'tv',
              outputRange: 'tv',
            ),
          );
          final via = planner.planPreset(
            preset.id,
            width: 320,
            height: 180,
            frameRate: 24,
            durationSeconds: 2,
            inputMatrix: 'smpte170m',
            outputMatrix: 'bt709',
            inputRange: 'tv',
            outputRange: 'tv',
          );
          expect(via.toCanonicalJsonString(), direct.toCanonicalJsonString());
          expect(via.canonicalHash, direct.canonicalHash);
          continue;
        }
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

    test(
      'graphs never impersonate colormatrix, zscale, tonemap, legalize, or looks',
      () {
        for (final preset in ColorspaceMatrixPreset.catalog) {
          final plan = planner.plan(
            request(
              presetId: preset.id.id,
              inputMatrix: preset.reportOnly ? 'smpte170m' : null,
              outputMatrix: preset.reportOnly ? 'bt709' : null,
              inputRange: preset.reportOnly ? 'tv' : null,
              outputRange: preset.reportOnly ? 'tv' : null,
            ),
          );
          final graph = plan.filterGraph;
          expect(graph.contains('colormatrix'), isFalse);
          expect(graph.contains('zscale'), isFalse);
          expect(graph.contains('tonemap'), isFalse);
          expect(graph.contains('limiter'), isFalse);
          expect(graph.contains('eq='), isFalse);
          expect(graph.contains('curves'), isFalse);
          expect(graph.contains('hue'), isFalse);
          expect(graph.contains('colorbalance'), isFalse);
          expect(graph.contains('colortemperature'), isFalse);
          expect(graph.contains('lut3d'), isFalse);
          expect(graph.contains('lut='), isFalse);
          expect(graph.contains('deband'), isFalse);
          expect(graph.contains('deblock'), isFalse);
          expect(graph.contains('enable='), isFalse);
          if (plan.appliedFilter) {
            expect(graph.startsWith('colorspace='), isTrue);
            expect(filterKeyOrder(graph), lockedColorspaceKeys);
            expect(graph.contains('all='), isTrue);
            expect(graph.contains('iall='), isTrue);
            expect(graph.contains('range=tv'), isTrue);
            expect(graph.contains('irange=tv'), isTrue);
            expect(graph.contains('format=yuv420p'), isTrue);
            expect(graph, isNot(equals('colorspace')));
          }
        }
      },
    );

    test('does not invent auto-detect 601 or read container tags', () {
      final plan = planner.plan(request());
      final json = plan.toJson();
      expect(json.containsKey('autoDetect'), isFalse);
      expect(json.containsKey('autoDetect601'), isFalse);
      expect(json.containsKey('containerColorspace'), isFalse);
      expect(json.containsKey('colorPrimaries'), isFalse);
      expect(json.containsKey('shotProfile'), isFalse);
      expect(json.containsKey('detectedMatrix'), isFalse);
      expect(
        plan.toCanonicalJsonString().contains('autoDetect'),
        isFalse,
      );
      expect(
        plan.diagnostics.any(
          (item) =>
              item.code == colorspaceMatrixApplied &&
              item.messageEn.contains('no auto-detect 601 path was invented'),
        ),
        isTrue,
      );
    });

    test('planner is a pure function and does not launch FFmpeg', () {
      final first = planner.plan(
        request(presetId: 'matrix_601_525_to_709'),
      );
      final second = planner.plan(
        request(presetId: 'matrix_601_525_to_709'),
      );
      expect(first.canonicalHash, second.canonicalHash);
      expect(first.filterGraph, second.filterGraph);
      expect(first.filterGraph, isA<String>());
      expect(first.filterNames, ['colorspace']);
      // The planner only returns a graph string; it has no I/O surface
      // and this test file does not import dart:io.
      expect(first.toJson().containsKey('ffmpegPath'), isFalse);
      expect(first.toJson().containsKey('processId'), isFalse);
    });

    test('no TV↔PC stretch preset; non-TV/TV declarations stay empty', () {
      expect(
        ColorspaceMatrixPreset.catalog.map((item) => item.id.id),
        isNot(contains('tv_to_pc')),
      );
      expect(
        ColorspaceMatrixPreset.catalog.map((item) => item.id.id),
        isNot(contains('pc_to_tv')),
      );
      for (final preset in ColorspaceMatrixPreset.catalog.where(
        (item) => !item.reportOnly,
      )) {
        expect(preset.inputRange, ColorspaceRangeToken.tv);
        expect(preset.outputRange, ColorspaceRangeToken.tv);
      }

      final stretch = planner.plan(
        request(
          presetId: null,
          inputMatrix: 'smpte170m',
          outputMatrix: 'bt709',
          inputRange: 'tv',
          outputRange: 'pc',
        ),
      );
      expect(stretch.ok, isFalse);
      expect(stretch.errorCode, colorspaceMatrixInvalid);
      expect(stretch.filterGraph, isEmpty);
      expect(stretch.filterGraph.contains('colorspace'), isFalse);
      expect(stretch.appliedFilter, isFalse);
      expect(stretch.pixelsUnchanged, isTrue);
    });

    test(
      'a complete TV/TV declaration without a preset emits the locked graph',
      () {
        final plan = planner.plan(
          request(
            presetId: null,
            inputMatrix: 'smpte170m',
            outputMatrix: 'bt709',
            inputRange: 'tv',
            outputRange: 'tv',
          ),
        );
        expect(plan.ok, isTrue);
        expect(plan.preset, isNull);
        expect(plan.filterGraph, colorspaceMatrix601525To709Graph);
        expect(filterKeyOrder(plan.filterGraph), lockedColorspaceKeys);
      },
    );
  });

  group('plan JSON, hash and bounds', () {
    test('plan JSON round-trip is deterministic and hashed stably', () {
      final plan = planner.plan(request(presetId: 'matrix_601_525_to_709'));
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, ColorspaceMatrixPlan.jsonKeys);
      expectJsonKeyOrder(
        jsonEncode(plan.diagnostics.first.toJson()),
        ColorspaceMatrixDiagnostic.jsonKeys,
      );
      final rewind = rewindCanonical(
        encoded,
        ColorspaceMatrixPlan.fromJson,
        (value) => jsonEncode(value.toJson()),
      );
      expect(rewind, encoded);
      final restored = ColorspaceMatrixPlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, plan);
      expect(restored.canonicalHash, plan.canonicalHash);
      expect(plan.canonicalHash, startsWith('sha256:'));
      expect(plan.canonicalHash.length, 7 + 64);
      expect(
        planner
            .plan(request(presetId: 'matrix_601_525_to_709'))
            .canonicalHash,
        plan.canonicalHash,
      );
    });

    test('insufficient-spec plans round-trip with the stable error code', () {
      final plan = planner.plan(request(presetId: 'report_only'));
      expect(plan.errorCode, insufficientColorspaceSpec);
      final encoded = jsonEncode(plan.toJson());
      final restored = ColorspaceMatrixPlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored.errorCode, insufficientColorspaceSpec);
      expect(restored.filterGraph, isEmpty);
      expect(restored.canonicalHash, plan.canonicalHash);
    });

    test('rejects an unknown schema version', () {
      final json = planner.plan(request()).toJson();
      json['schemaVersion'] = 'studio.colorspace_matrix.v0';
      expect(
        () => ColorspaceMatrixPlan.fromJson(json),
        throwsCode(colorspaceMatrixInvalid),
      );
    });

    test('parameter bounds stay inside the dart2js-safe ranges', () {
      expect(colorspaceMatrixMaxSafeInt, (1 << 53) - 1);
      expect(colorspaceMatrixMaxDimension, 65535);
      expect(colorspaceMatrixSchemaVersion, 'studio.colorspace_matrix.v1');
      expect(colorspaceMatrixOutputFormat, 'yuv420p');
      expect(insufficientColorspaceSpec, 'insufficientColorspaceSpec');
      expect(colorspaceMatrixInsufficientSpec, insufficientColorspaceSpec);
    });

    test('mismatched explicit preset is a caller error', () {
      expect(
        () => planner.plan(
          request(presetId: 'matrix_601_525_to_709'),
          preset: ColorspaceMatrixPreset.matrix601625To709,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('conflicting caller declaration on an apply preset is invalid', () {
      expect(
        () => planner.plan(
          request(
            presetId: 'matrix_601_525_to_709',
            inputMatrix: 'bt709',
          ),
        ),
        throwsCode(colorspaceMatrixInvalid),
      );
    });
  });
}
