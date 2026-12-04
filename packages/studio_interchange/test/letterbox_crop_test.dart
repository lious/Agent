import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = LetterboxCropPlanner();

  LetterboxCropRequest baseRequest({
    String presetId = 'cinema_letterbox_unwrap',
    LetterboxCropRect? cropRect,
    LetterboxCropInsets? insets,
    double? topRatio,
    double? bottomRatio,
    double? leftRatio,
    double? rightRatio,
  }) {
    return LetterboxCropRequest(
      width: 640,
      height: 360,
      fps: 30,
      durationMs: 8000,
      presetId: presetId,
      cropRect: cropRect,
      insets: insets,
      topRatio: topRatio,
      bottomRatio: bottomRatio,
      leftRatio: leftRatio,
      rightRatio: rightRatio,
    );
  }

  group('LetterboxCropPreset catalog', () {
    test('exposes four distinguishable grades with stable ids', () {
      expect(LetterboxCropPreset.catalog.map((p) => p.id).toList(), [
        'cinema_letterbox_unwrap',
        'pillarbox_unwrap',
        'square_matte_unwrap',
        'report_only',
      ]);
      expect(LetterboxCropPreset.cinemaLetterboxUnwrap.emitsCropGraph, isTrue);
      expect(LetterboxCropPreset.reportOnly.emitsCropGraph, isFalse);

      final cinema = LetterboxCropConfig.fromPreset(
        LetterboxCropPreset.cinemaLetterboxUnwrap,
      );
      final pillar = LetterboxCropConfig.fromPreset(
        LetterboxCropPreset.pillarboxUnwrap,
      );
      final square = LetterboxCropConfig.fromPreset(
        LetterboxCropPreset.squareMatteUnwrap,
      );
      expect(cinema.defaultTopRatio, letterboxCropCinemaTopRatio);
      expect(cinema.defaultBottomRatio, letterboxCropCinemaBottomRatio);
      expect(cinema.defaultLeftRatio, 0.0);
      expect(pillar.defaultLeftRatio, letterboxCropPillarboxLeftRatio);
      expect(pillar.defaultRightRatio, letterboxCropPillarboxRightRatio);
      expect(pillar.defaultTopRatio, 0.0);
      expect(square.defaultLeftRatio, letterboxCropSquareLeftRatio);
      expect(square.defaultRightRatio, letterboxCropSquareRightRatio);
      expect(
        cinema.toCanonicalJsonString(),
        isNot(equals(pillar.toCanonicalJsonString())),
      );
    });
  });

  group('LetterboxCropPlanner empty / unusable geometry', () {
    test(
      'full-frame zero insets returns insufficientCropGeometry and no graph',
      () {
        final plan = planner.plan(
          baseRequest(
            insets: LetterboxCropInsets(
              top: 0,
              bottom: 0,
              left: 0,
              right: 0,
            ),
          ),
        );
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.appliedCrop, isNull);
        expect(plan.insufficientGeometryIssue, isNotNull);
        expect(
          plan.insufficientGeometryIssue!.code,
          LetterboxCropIssueCode.insufficientCropGeometry,
        );
        expect(
          plan.issues.map((i) => i.code),
          contains(LetterboxCropIssueCode.geometryNoOpFullFrame),
        );
        expect(plan.filterGraph, isNot(contains('crop=')));
        expect(plan.filterGraph, isNot(contains('[vout]')));
      },
    );

    test('collapsed over-large insets are rejected', () {
      final plan = planner.plan(
        baseRequest(
          insets: LetterboxCropInsets(
            top: 200,
            bottom: 200,
            left: 0,
            right: 0,
          ),
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(
        plan.insufficientGeometryIssue!.code,
        LetterboxCropIssueCode.insufficientCropGeometry,
      );
    });

    test('crop rect fully outside the frame is rejected', () {
      final plan = planner.plan(
        baseRequest(
          cropRect: LetterboxCropRect(x: 800, y: 0, width: 100, height: 100),
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.insufficientGeometryIssue, isNotNull);
    });
  });

  group('LetterboxCropPlanner crop graphs', () {
    test('cinema_letterbox_unwrap uses preset top/bottom ratios', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      final crop = plan.appliedCrop!;
      // 0.125 * 360 = 45 → content 640x270 at y=45
      expect(crop.x, 0);
      expect(crop.y, 45);
      expect(crop.width, 640);
      expect(crop.height, 270);
      expect(crop.width.isEven, isTrue);
      expect(crop.height.isEven, isTrue);
      expect(crop.fromPresetDefaults, isTrue);
      expect(plan.filterGraph, contains('crop=640:270:0:45'));
      expect(plan.filterGraph, contains('setsar=1'));
      expect(plan.filterGraph, startsWith('[0:v]crop='));
      expect(plan.filterGraph, endsWith('format=yuv420p[vout]'));
      expect(plan.filterNames, ['crop', 'setsar', 'format']);
      expect(
        plan.issues.map((i) => i.code),
        contains(LetterboxCropIssueCode.geometryFromPresetDefaults),
      );
    });

    test('pillarbox_unwrap uses preset left/right ratios', () {
      final plan = planner.plan(baseRequest(presetId: 'pillarbox_unwrap'));
      expect(plan.ok, isTrue);
      final crop = plan.appliedCrop!;
      // 0.125 * 640 = 80 → content 480x360 at x=80
      expect(crop.x, 80);
      expect(crop.y, 0);
      expect(crop.width, 480);
      expect(crop.height, 360);
      expect(plan.filterGraph, contains('crop=480:360:80:0'));
    });

    test('square_matte_unwrap yields a centered square on 16:9', () {
      final plan = planner.plan(baseRequest(presetId: 'square_matte_unwrap'));
      expect(plan.ok, isTrue);
      final crop = plan.appliedCrop!;
      // 0.21875 * 640 = 140 → 360x360
      expect(crop.x, 140);
      expect(crop.y, 0);
      expect(crop.width, 360);
      expect(crop.height, 360);
      expect(plan.filterGraph, contains('crop=360:360:140:0'));
    });

    test('report_only echoes geometry with an empty filter graph', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.appliedCrop, isNotNull);
      expect(plan.appliedCrop!.width, 640);
      expect(plan.appliedCrop!.height, 270);
      expect(plan.appliedCrop!.cropFilter, 'crop=640:270:0:45');
    });

    test('explicit pixel insets override preset defaults', () {
      final plan = planner.plan(
        baseRequest(
          insets: LetterboxCropInsets(
            top: 40,
            bottom: 40,
            left: 0,
            right: 0,
          ),
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedCrop!.y, 40);
      expect(plan.appliedCrop!.height, 280);
      expect(plan.appliedCrop!.fromPresetDefaults, isFalse);
      expect(plan.filterGraph, contains('crop=640:280:0:40'));
      expect(
        plan.issues.map((i) => i.code),
        isNot(contains(LetterboxCropIssueCode.geometryFromPresetDefaults)),
      );
    });

    test('explicit crop rectangle is honored', () {
      final plan = planner.plan(
        baseRequest(
          cropRect: LetterboxCropRect(x: 16, y: 20, width: 600, height: 300),
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedCrop!.x, 16);
      expect(plan.appliedCrop!.y, 20);
      expect(plan.appliedCrop!.width, 600);
      expect(plan.appliedCrop!.height, 300);
      expect(plan.filterGraph, contains('crop=600:300:16:20'));
    });

    test('explicit inset ratios multiply the frame size', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'pillarbox_unwrap',
          leftRatio: 0.1,
          rightRatio: 0.1,
        ),
      );
      expect(plan.ok, isTrue);
      // 0.1 * 640 = 64 → content 512x360
      expect(plan.appliedCrop!.x, 64);
      expect(plan.appliedCrop!.width, 512);
      expect(plan.appliedCrop!.fromPresetDefaults, isFalse);
    });
  });

  group('LetterboxCropPlanner clamping and even snap', () {
    test('out-of-bounds insets are clamped to a positive even size', () {
      final plan = planner.plan(
        baseRequest(
          insets: LetterboxCropInsets(
            top: -10,
            bottom: 50,
            left: -20,
            right: 20,
          ),
        ),
      );
      // Negative top/left clamp to 0; content stays positive even.
      expect(plan.ok, isTrue);
      final crop = plan.appliedCrop!;
      expect(crop.x, 0);
      expect(crop.y, 0);
      expect(crop.width, 620);
      expect(crop.height, 310);
      expect(crop.width.isEven, isTrue);
      expect(crop.height.isEven, isTrue);
      expect(crop.x + crop.width, lessThanOrEqualTo(640));
      expect(crop.y + crop.height, lessThanOrEqualTo(360));
      expect(
        plan.issues.map((i) => i.code),
        contains(LetterboxCropIssueCode.geometryClamped),
      );
      expect(plan.filterGraph, isNot(contains('crop=-')));
    });

    test('odd crop size is snapped to positive even integers', () {
      final plan = planner.plan(
        baseRequest(
          cropRect: LetterboxCropRect(x: 10, y: 11, width: 401, height: 301),
        ),
      );
      expect(plan.ok, isTrue);
      final crop = plan.appliedCrop!;
      expect(crop.width.isEven, isTrue);
      expect(crop.height.isEven, isTrue);
      expect(crop.width, lessThanOrEqualTo(401));
      expect(crop.height, lessThanOrEqualTo(301));
      expect(
        plan.issues.map((i) => i.code),
        contains(LetterboxCropIssueCode.geometrySnappedEven),
      );
    });

    test('inverted crop rectangle is normalized then applied', () {
      final plan = planner.plan(
        baseRequest(
          cropRect: LetterboxCropRect(x: 200, y: 100, width: -120, height: -80),
        ),
      );
      expect(plan.ok, isTrue);
      final crop = plan.appliedCrop!;
      expect(crop.width, greaterThan(0));
      expect(crop.height, greaterThan(0));
      expect(
        plan.issues.map((i) => i.code),
        contains(LetterboxCropIssueCode.geometryInverted),
      );
    });
  });

  group('LetterboxCropPlan determinism and validation', () {
    test('equal requests produce identical plans and canonical JSON', () {
      final a = planner.plan(baseRequest());
      final b = planner.plan(baseRequest());
      expect(a, equals(b));
      expect(a.toCanonicalJsonString(), equals(b.toCanonicalJsonString()));
      expect(a.filterGraph, equals(b.filterGraph));
    });

    test('canonical JSON folds -0.0 and sorts keys', () {
      final plan = planner.plan(
        baseRequest(
          insets: LetterboxCropInsets(
            top: -0.0,
            bottom: 40,
            left: -0.0,
            right: 0,
          ),
        ),
      );
      final json = plan.request.toCanonicalJsonString();
      expect(json, isNot(contains('-0')));
      expect(json.indexOf('"bottom"'), lessThan(json.indexOf('"top"')));
    });

    test('request rejects unknown presets and unsafe ints', () {
      expect(
        () => LetterboxCropRequest(
          width: 640,
          height: 360,
          fps: 30,
          durationMs: 8000,
          presetId: 'not_a_preset',
        ),
        throwsArgumentError,
      );
      expect(
        () => LetterboxCropRequest(
          width: 640,
          height: 360,
          fps: 30,
          durationMs: ((1 << 53) - 1) + 1,
          presetId: 'cinema_letterbox_unwrap',
        ),
        throwsArgumentError,
      );
    });

    test('plan() is deterministic and does not invent cropdetect boxes', () {
      final plan = planner.plan(baseRequest());
      expect(plan.filterGraph.toLowerCase(), isNot(contains('cropdetect')));
      expect(plan.toCanonicalJsonString(), isNot(contains('cropdetect')));
      // Second call byte-identical.
      expect(
        planner.plan(baseRequest()).toCanonicalJsonString(),
        plan.toCanonicalJsonString(),
      );
    });

    test('plan JSON round-trips', () {
      final plan = planner.plan(baseRequest(presetId: 'pillarbox_unwrap'));
      final restored = LetterboxCropPlan.fromJson(
        Map<String, Object?>.from(
          jsonDecode(plan.toCanonicalJsonString()) as Map,
        ),
      );
      expect(restored, equals(plan));
      expect(restored.filterGraph, plan.filterGraph);
    });

    test('docs: does not invent cropdetect or pass-through masters', () {
      final plan = planner.plan(
        baseRequest(
          insets: LetterboxCropInsets(
            top: 0,
            bottom: 0,
            left: 0,
            right: 0,
          ),
        ),
      );
      expect(
        plan.insufficientGeometryIssue!.message,
        contains('cropdetect'),
      );
      expect(plan.filterGraph, isEmpty);
    });
  });
}
