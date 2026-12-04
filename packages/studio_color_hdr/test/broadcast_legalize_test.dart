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

BroadcastLegalizeRequest request({
  int width = 320,
  int height = 160,
  String presetId = 'broadcast_legal',
  SampleRangeKind sourceRange = SampleRangeKind.full,
  ColorSpaceKind colorSpace = ColorSpaceKind.rec709Srgb,
  BitDepth bitDepth = BitDepth.bit8,
  BroadcastLegalizeScopeSummary? scopeSummary,
}) {
  return BroadcastLegalizeRequest(
    width: width,
    height: height,
    presetId: presetId,
    sourceRange: sourceRange,
    colorSpace: colorSpace,
    bitDepth: bitDepth,
    scopeSummary: scopeSummary,
  );
}

BroadcastLegalizeScopeSummary summary({
  double superBlackRatio = 0,
  double superWhiteRatio = 0,
  double outOfGamutRatio = 0,
  double legalMin = defaultLegalMin,
  double legalMax = defaultLegalMax,
  bool? isBroadcastLegal,
}) {
  return BroadcastLegalizeScopeSummary(
    superBlackRatio: superBlackRatio,
    superWhiteRatio: superWhiteRatio,
    outOfGamutRatio: outOfGamutRatio,
    legalMin: legalMin,
    legalMax: legalMax,
    isBroadcastLegal:
        isBroadcastLegal ??
        (superBlackRatio == 0 && superWhiteRatio == 0 && outOfGamutRatio == 0),
  );
}

void main() {
  const planner = BroadcastLegalizePlanner();

  group('BroadcastLegalizePreset catalog', () {
    test('exposes the four Increment 24.03 identifiers in catalog order', () {
      expect(
        [for (final preset in BroadcastLegalizePreset.catalog) preset.id.id],
        [
          'broadcast_legal',
          'rec709_safe',
          'youtube_limited',
          'web_full_range_audit',
        ],
      );
      expect(BroadcastLegalizePreset.catalog, hasLength(4));
      expect(
        [for (final id in BroadcastLegalizePresetId.catalog) id.id],
        [for (final preset in BroadcastLegalizePreset.catalog) preset.id.id],
      );
    });

    test('carries bilingual names and distinct legal-range contracts', () {
      final broadcast = BroadcastLegalizePreset.broadcastLegal;
      final safe = BroadcastLegalizePreset.rec709Safe;
      final youtube = BroadcastLegalizePreset.youtubeLimited;
      final web = BroadcastLegalizePreset.webFullRangeAudit;

      expect(broadcast.nameZh, '合法广播');
      expect(broadcast.nameEn, 'Broadcast Legal');
      expect(safe.nameZh, 'Rec.709 安全封顶');
      expect(safe.nameEn, 'Rec.709 Safe');
      expect(youtube.nameZh, 'YouTube Limited 交付');
      expect(youtube.nameEn, 'YouTube Limited');
      expect(web.nameZh, '网页 Full Range 审核');
      expect(web.nameEn, 'Web Full-Range Audit');

      expect(broadcast.targetRange, SampleRangeKind.limited);
      expect(safe.targetRange, SampleRangeKind.limited);
      expect(youtube.targetRange, SampleRangeKind.limited);
      expect(web.targetRange, SampleRangeKind.full);

      expect(broadcast.legalMinCode8, 16);
      expect(broadcast.legalMaxCode8, 235);
      expect(youtube.legalMinCode8, 16);
      expect(youtube.legalMaxCode8, 235);
      expect(safe.legalMinCode8, 20);
      expect(safe.legalMaxCode8, 230);
      expect(web.legalMinCode8, 0);
      expect(web.legalMaxCode8, 255);

      expect(broadcast.hardLimit, isTrue);
      expect(safe.hardLimit, isTrue);
      expect(youtube.hardLimit, isTrue);
      expect(web.hardLimit, isFalse);
      expect(web.softShoulder, isTrue);
    });

    test('JSON round-trip is deterministic for every catalog preset', () {
      for (final preset in BroadcastLegalizePreset.catalog) {
        final encoded = jsonEncode(preset.toJson());
        expectJsonKeyOrder(encoded, BroadcastLegalizePreset.jsonKeys);
        final rewind = rewindCanonical(
          encoded,
          BroadcastLegalizePreset.fromJson,
          (value) => jsonEncode(value.toJson()),
        );
        expect(rewind, encoded);
        expect(preset.toCanonicalJsonString(), startsWith('{'));
        expect(
          preset.toCanonicalJsonString(),
          BroadcastLegalizePreset.fromJson(preset.toJson())
              .toCanonicalJsonString(),
        );
      }
    });

    test('unknown preset id throws a stable error code', () {
      expect(
        () => BroadcastLegalizePreset.fromId('not_a_preset'),
        throwsCode(broadcastLegalizeUnknownPreset),
      );
      expect(
        () => request(presetId: 'not_a_preset'),
        throwsCode(broadcastLegalizeUnknownPreset),
      );
    });
  });

  group('BroadcastLegalizeRequest validation', () {
    test('rejects non-positive or oversized frame sizes', () {
      expect(() => request(width: 0), throwsCode(broadcastLegalizeInvalid));
      expect(() => request(height: 0), throwsCode(broadcastLegalizeInvalid));
      expect(
        () => request(width: broadcastLegalizeMaxDimension + 1),
        throwsCode(broadcastLegalizeInvalid),
      );
    });

    test('rejects color spaces other than Rec.709 SDR', () {
      expect(
        () => request(colorSpace: ColorSpaceKind.rec2020Pq),
        throwsCode(broadcastLegalizeUnsupportedColorSpace),
      );
      expect(
        () => request(colorSpace: ColorSpaceKind.displayP3),
        throwsCode(broadcastLegalizeUnsupportedColorSpace),
      );
    });

    test('JSON round-trip preserves optional scopes summary', () {
      final original = request(scopeSummary: summary(superWhiteRatio: 0.25));
      final encoded = jsonEncode(original.toJson());
      expectJsonKeyOrder(encoded, BroadcastLegalizeRequest.jsonKeys);
      final restored = BroadcastLegalizeRequest.fromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(restored, original);
      expect(restored.canonicalHash, original.canonicalHash);
    });
  });

  group('planner filter graphs', () {
    test('broadcast_legal uses 8-bit limiter 16-235 and limited tags', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.errorCode, isNull);
      expect(plan.presetId, 'broadcast_legal');
      expect(plan.targetRange, SampleRangeKind.limited);
      expect(plan.legalMinCode, 16);
      expect(plan.legalMaxCode, 235);
      expect(plan.midGrayCode, 128);
      expect(plan.appliedHardLimit, isTrue);
      expect(plan.appliedSoftShoulder, isFalse);
      expect(plan.midGrayPreserved, isTrue);
      expect(plan.filterNames, ['format', 'limiter', 'scale', 'setparams']);
      expect(
        plan.filterGraph,
        'format=gbrp,limiter=min=16:max=235:planes=15,'
        'scale=w=320:h=160:in_range=limited:out_range=limited:flags=accurate_rnd,'
        'setparams=range=limited',
      );
      expect(plan.diagnostics.map((item) => item.code), [
        broadcastLegalizeNoScopeAudit,
      ]);
    });

    test(
      'youtube_limited shares studio 16-235 but stays a distinct preset',
      () {
        final plan = planner.planPreset(
          BroadcastLegalizePresetId.youtubeLimited,
          width: 320,
          height: 160,
        );
        expect(plan.presetId, 'youtube_limited');
        expect(plan.legalMinCode, 16);
        expect(plan.legalMaxCode, 235);
        expect(plan.targetRange, SampleRangeKind.limited);
        expect(plan.filterGraph, contains('limiter=min=16:max=235:planes=15'));
        expect(plan.filterGraph, contains('out_range=limited'));
        expect(plan.filterGraph, contains('setparams=range=limited'));
      },
    );

    test('rec709_safe uses the tighter 20-230 cap', () {
      final plan = planner.plan(request(presetId: 'rec709_safe'));
      expect(plan.presetId, 'rec709_safe');
      expect(plan.legalMinCode, 20);
      expect(plan.legalMaxCode, 230);
      expect(plan.appliedHardLimit, isTrue);
      expect(plan.filterGraph, contains('limiter=min=20:max=230:planes=15'));
      expect(plan.filterGraph, isNot(contains('eq=')));
    });

    test('web_full_range_audit keeps full range and does not hard-clip', () {
      final plan = planner.plan(request(presetId: 'web_full_range_audit'));
      expect(plan.targetRange, SampleRangeKind.full);
      expect(plan.appliedHardLimit, isFalse);
      expect(plan.appliedSoftShoulder, isFalse);
      expect(plan.filterGraph, isNot(contains('limiter=')));
      expect(plan.filterGraph, isNot(contains('curves=')));
      expect(
        plan.filterGraph,
        'format=gbrp,'
        'scale=w=320:h=160:in_range=full:out_range=full:flags=accurate_rnd,'
        'setparams=range=full',
      );
    });

    test('10-bit broadcast_legal left-shifts limiter codes to 64-940', () {
      final plan = planner.plan(request(bitDepth: BitDepth.bit10));
      expect(plan.legalMinCode, 64);
      expect(plan.legalMaxCode, 940);
      expect(plan.midGrayCode, 512);
      expect(plan.filterGraph, contains('format=gbrp10le'));
      expect(plan.filterGraph, contains('limiter=min=64:max=940:planes=15'));
    });

    test('12-bit rec709_safe left-shifts limiter codes to 320-3680', () {
      final plan = planner.plan(
        request(presetId: 'rec709_safe', bitDepth: BitDepth.bit12),
      );
      expect(plan.legalMinCode, 320);
      expect(plan.legalMaxCode, 3680);
      expect(plan.midGrayCode, 2048);
      expect(plan.filterGraph, contains('format=gbrp12le'));
      expect(plan.filterGraph, contains('limiter=min=320:max=3680:planes=15'));
    });

    test('filter names are restricted to verified FFmpeg 7.1.5 filters', () {
      const allowed = {'format', 'limiter', 'scale', 'setparams', 'curves'};
      for (final preset in BroadcastLegalizePreset.catalog) {
        final plan = planner.plan(request(presetId: preset.id.id));
        expect(plan.filterNames.toSet(), everyElement(isIn(allowed)));
        for (final name in plan.filterNames) {
          expect(plan.filterGraph, contains('$name='));
        }
        expect(plan.filterGraph, isNot(contains('eq=')));
        expect(plan.filterGraph, isNot(contains('colorlevels=')));
      }
    });
  });

  group('super-white, super-black, saturation and mid-gray', () {
    test('hard limiter presses illegal codes and leaves mid-gray still', () {
      final plan = planner.plan(
        request(
          scopeSummary: summary(superBlackRatio: 0.1, superWhiteRatio: 0.2),
        ),
      );
      expect(plan.appliedHardLimit, isTrue);
      expect(plan.mapCode(0), 16);
      expect(plan.mapCode(15), 16);
      expect(plan.mapCode(16), 16);
      expect(plan.mapCode(128), 128);
      expect(plan.mapCode(235), 235);
      expect(plan.mapCode(236), 235);
      expect(plan.mapCode(255), 235);
      expect(plan.mapNormalized(0.5), 0.5);
      expect(plan.midGrayPreserved, isTrue);
      expect(
        plan.diagnostics.map((item) => item.code),
        containsAll([broadcastLegalizeSuperBlack, broadcastLegalizeSuperWhite]),
      );
    });

    test('rec709_safe cap leaves mid-gray and clamps 0 / 255 to 20 / 230', () {
      final plan = planner.plan(request(presetId: 'rec709_safe'));
      expect(plan.mapCode(0), 20);
      expect(plan.mapCode(128), 128);
      expect(plan.mapCode(255), 230);
      expect(plan.mapNormalized(0.5), 0.5);
    });

    test('out-of-gamut scopes evidence is diagnosed and compressed', () {
      final plan = planner.plan(
        request(scopeSummary: summary(outOfGamutRatio: 0.3)),
      );
      expect(plan.appliedHardLimit, isTrue);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(broadcastLegalizeOutOfGamut),
      );
      // Saturated primaries fall to the RGB legal box.
      expect(plan.mapCode(255), 235);
      expect(plan.mapCode(0), 16);
    });

    test(
      'web audit reports illegal samples and only then applies a soft shoulder',
      () {
        final plan = planner.plan(
          request(
            presetId: 'web_full_range_audit',
            scopeSummary: summary(
              outOfGamutRatio: 0.1,
              isBroadcastLegal: false,
            ),
          ),
        );
        expect(plan.appliedHardLimit, isFalse);
        expect(plan.appliedSoftShoulder, isTrue);
        expect(plan.filterGraph, contains('curves=all='));
        expect(plan.filterGraph, contains('interp=pchip'));
        expect(plan.filterGraph, contains('0.5/0.5'));
        expect(plan.filterGraph, isNot(contains('limiter=')));
        expect(plan.mapNormalized(0.5), 0.5);
        expect(plan.mapCode(128), 128);
        expect(plan.mapNormalized(0.15), 0.15);
        expect(plan.mapNormalized(0.85), 0.85);
        expect(plan.mapNormalized(0), closeTo(4 / 255.0, 1e-12));
        expect(plan.mapNormalized(1), closeTo(251 / 255.0, 1e-12));
        expect(
          plan.diagnostics.map((item) => item.code),
          containsAll([
            broadcastLegalizeOutOfGamut,
            broadcastLegalizeSoftShoulder,
          ]),
        );
      },
    );

    test('web audit without out-of-gamut evidence stays a pass-through', () {
      final plan = planner.plan(
        request(presetId: 'web_full_range_audit', scopeSummary: summary()),
      );
      expect(plan.alreadyLegal, isTrue);
      expect(plan.appliedSoftShoulder, isFalse);
      expect(plan.appliedHardLimit, isFalse);
      expect(plan.mapCode(0), 0);
      expect(plan.mapCode(128), 128);
      expect(plan.mapCode(255), 255);
      expect(plan.filterGraph, isNot(contains('curves=')));
    });
  });

  group('diagnostics and unsafe clip', () {
    test('already-legal studio audit still emits the safety limiter', () {
      final plan = planner.plan(request(scopeSummary: summary()));
      expect(plan.alreadyLegal, isTrue);
      expect(plan.appliedHardLimit, isTrue);
      expect(plan.diagnostics.map((item) => item.code), [
        broadcastLegalizeAlreadyLegal,
      ]);
      expect(plan.diagnostics.first.messageZh, isNotEmpty);
      expect(plan.diagnostics.first.messageEn, isNotEmpty);
    });

    test('unsafe full-frame illegal ratio withholds the hard limiter', () {
      final plan = planner.plan(
        request(
          scopeSummary: summary(
            superBlackRatio: 0.4,
            superWhiteRatio: 0.4,
            outOfGamutRatio: 0.2,
            isBroadcastLegal: false,
          ),
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedHardLimit, isFalse);
      expect(plan.appliedSoftShoulder, isFalse);
      expect(plan.filterGraph, isNot(contains('limiter=')));
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(broadcastLegalizeUnsafeClipAvoided),
      );
      // Mid-gray stays because nothing is applied.
      expect(plan.mapCode(128), 128);
      expect(plan.mapCode(0), 0);
    });

    test('consumes BroadcastGamutAudit and VideoScopeReport read-only', () {
      final audit = BroadcastGamutAudit(
        legalMin: defaultLegalMin,
        legalMax: defaultLegalMax,
        superBlackRatio: 0.05,
        superWhiteRatio: 0.15,
        outOfGamutRatio: 0,
        isBroadcastLegal: false,
        diagnostics: const [],
      );
      final fromAudit = BroadcastLegalizeScopeSummary.fromGamutAudit(audit);
      expect(fromAudit.superBlackRatio, 0.05);
      expect(fromAudit.superWhiteRatio, 0.15);

      // Four pixels so the combined illegal ratio stays below the
      // unsafe-clip threshold: one super-black, one super-white, two
      // mid-gray (legal) samples.
      final buffer = ScopeRgbBuffer.fromRgb8(4, 1, <int>[
        0,
        0,
        0,
        255,
        255,
        255,
        128,
        128,
        128,
        128,
        128,
        128,
      ]);
      final report = VideoScopeAnalyzer.withOptions(columns: 4).analyze(buffer);
      final fromReport = BroadcastLegalizeScopeSummary.fromReport(report);
      expect(fromReport.superBlackRatio, greaterThan(0));
      expect(fromReport.superWhiteRatio, greaterThan(0));
      final plan = planner.plan(request(scopeSummary: fromReport));
      expect(plan.appliedHardLimit, isTrue);
      expect(
        plan.diagnostics.map((item) => item.code),
        containsAll([broadcastLegalizeSuperBlack, broadcastLegalizeSuperWhite]),
      );
    });
  });

  group('canonical JSON and hash', () {
    test('SHA-256 helper matches the empty-string test vector', () {
      expect(
        sha256Hex(utf8.encode('')),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        sha256Hex(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('plan JSON key order is lexicographic and round-trips', () {
      final plan = planner.plan(
        request(scopeSummary: summary(superWhiteRatio: 0.2)),
      );
      final encoded = jsonEncode(plan.toJson());
      expectJsonKeyOrder(encoded, BroadcastLegalizePlan.jsonKeys);
      final rewind = rewindCanonical(
        encoded,
        BroadcastLegalizePlan.fromJson,
        (value) => jsonEncode(value.toJson()),
      );
      expect(rewind, encoded);
      expect(plan.toCanonicalJsonString(), startsWith('{'));
      expect(plan.canonicalHash, startsWith('sha256:'));
      expect(plan.canonicalHash, hasLength(7 + 64));
      expect(
        BroadcastLegalizePlan.fromJson(
          Map<String, dynamic>.from(jsonDecode(encoded) as Map),
        ).canonicalHash,
        plan.canonicalHash,
      );
    });

    test('canonical hash changes when the preset changes', () {
      final broadcast = planner.plan(request());
      final youtube = planner.plan(request(presetId: 'youtube_limited'));
      final safe = planner.plan(request(presetId: 'rec709_safe'));
      expect(broadcast.canonicalHash, isNot(youtube.canonicalHash));
      expect(broadcast.canonicalHash, isNot(safe.canonicalHash));
      expect(youtube.canonicalHash, isNot(safe.canonicalHash));
    });

    test('canonical hash is stable across two identical plans', () {
      final first = planner.plan(request(width: 1920, height: 1080));
      final second = planner.plan(request(width: 1920, height: 1080));
      expect(first.canonicalHash, second.canonicalHash);
      expect(first, second);
    });
  });
}
