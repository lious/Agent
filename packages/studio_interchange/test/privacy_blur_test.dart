import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = PrivacyBlurPlanner();
  const width = 640;
  const height = 360;
  const fps = 30.0;
  const durationMs = 8000;

  PrivacyBlurRegion pixelRegion({
    String id = 'face_box',
    double x = 80,
    double y = 60,
    double w = 192,
    double h = 128,
    int startMs = 2000,
    int endMs = 6000,
  }) {
    return PrivacyBlurRegion(
      id: id,
      rect: PrivacyBlurRect(x: x, y: y, width: w, height: h),
      startMs: startMs,
      endMs: endMs,
      coordinateSpace: PrivacyBlurCoordinateSpace.pixel,
    );
  }

  PrivacyBlurRequest request({
    String presetId = 'boxblur_soft',
    List<PrivacyBlurRegion>? regions,
    int? barRed,
    int? barGreen,
    int? barBlue,
  }) {
    return PrivacyBlurRequest(
      width: width,
      height: height,
      fps: fps,
      durationMs: durationMs,
      presetId: presetId,
      regions: regions ?? [pixelRegion()],
      barRed: barRed,
      barGreen: barGreen,
      barBlue: barBlue,
    );
  }

  group('PrivacyBlurPreset catalog', () {
    test('exposes four distinguishable grades with stable ids', () {
      expect(PrivacyBlurPreset.catalog, [
        PrivacyBlurPreset.boxblurSoft,
        PrivacyBlurPreset.boxblurHeavy,
        PrivacyBlurPreset.pixelMosaic,
        PrivacyBlurPreset.solidBar,
      ]);
      expect(
        PrivacyBlurPreset.fromId('boxblur_soft'),
        PrivacyBlurPreset.boxblurSoft,
      );
      expect(
        PrivacyBlurPreset.fromId('boxblur_heavy'),
        PrivacyBlurPreset.boxblurHeavy,
      );
      expect(
        PrivacyBlurPreset.fromId('pixel_mosaic'),
        PrivacyBlurPreset.pixelMosaic,
      );
      expect(PrivacyBlurPreset.fromId('solid_bar'), PrivacyBlurPreset.solidBar);
      expect(
        () => PrivacyBlurPreset.fromId('face_detector'),
        throwsArgumentError,
      );

      final soft = PrivacyBlurConfig.fromPreset(PrivacyBlurPreset.boxblurSoft);
      final heavy = PrivacyBlurConfig.fromPreset(
        PrivacyBlurPreset.boxblurHeavy,
      );
      final mosaic = PrivacyBlurConfig.fromPreset(
        PrivacyBlurPreset.pixelMosaic,
      );
      final bar = PrivacyBlurConfig.fromPreset(PrivacyBlurPreset.solidBar);

      expect(soft.effectKind, PrivacyBlurEffectKind.boxblur);
      expect(soft.boxblurRadius, privacyBlurSoftRadius);
      expect(soft.boxblurPower, privacyBlurSoftPower);
      expect(heavy.effectKind, PrivacyBlurEffectKind.boxblur);
      expect(heavy.boxblurRadius, privacyBlurHeavyRadius);
      expect(heavy.boxblurPower, privacyBlurHeavyPower);
      expect(heavy.boxblurRadius, greaterThan(soft.boxblurRadius));
      expect(heavy.boxblurPower, greaterThan(soft.boxblurPower));
      expect(mosaic.effectKind, PrivacyBlurEffectKind.mosaic);
      expect(mosaic.mosaicBlockSize, privacyBlurMosaicBlockSize);
      expect(bar.effectKind, PrivacyBlurEffectKind.solidBar);
      expect(bar.barRed, privacyBlurSolidBarRed);
      expect(bar.barGreen, privacyBlurSolidBarGreen);
      expect(bar.barBlue, privacyBlurSolidBarBlue);
      expect(bar.barHex, '#101010');
    });
  });

  group('PrivacyBlurPlanner empty input', () {
    test(
      'empty region list returns insufficientPrivacyRegions and no graph',
      () {
        final plan = planner.plan(request(regions: const []));
        expect(plan.ok, isFalse);
        expect(plan.hasErrors, isTrue);
        expect(plan.filterGraph, isEmpty);
        expect(plan.appliedRegions, isEmpty);
        expect(plan.filterNames, isEmpty);
        expect(plan.insufficientRegionsIssue, isNotNull);
        expect(
          plan.insufficientRegionsIssue!.code,
          PrivacyBlurIssueCode.insufficientPrivacyRegions,
        );
        expect(
          plan.insufficientRegionsIssue!.severity,
          PrivacyBlurIssueSeverity.error,
        );
        expect(plan.filterGraph, isNot(contains('overlay')));
        expect(plan.filterGraph, isNot(contains('[vout]')));
      },
    );

    test(
      'fully outside rectangle is dropped and rejected, never a pass-through',
      () {
        final plan = planner.plan(
          request(
            regions: [
              pixelRegion(id: 'offscreen', x: 800, y: 400, w: 40, h: 40),
            ],
          ),
        );
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(
          plan.issues.map((issue) => issue.code),
          containsAll([
            PrivacyBlurIssueCode.regionDroppedEmpty,
            PrivacyBlurIssueCode.insufficientPrivacyRegions,
          ]),
        );
        expect(
          plan.appliedRegions,
          isEmpty,
          reason: 'the planner must not invent a cover region',
        );
      },
    );

    test('empty time window is dropped and rejected', () {
      final plan = planner.plan(
        request(
          regions: [pixelRegion(id: 'past', startMs: -4000, endMs: -1000)],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(
        plan.issues.map((issue) => issue.code),
        contains(PrivacyBlurIssueCode.timeWindowDroppedEmpty),
      );
    });
  });

  group('PrivacyBlurPlanner cover graphs', () {
    test('boxblur_soft compiles crop + boxblur + overlay with enable', () {
      final plan = planner.plan(request());
      expect(plan.ok, isTrue);
      expect(plan.preset, PrivacyBlurPreset.boxblurSoft);
      expect(plan.appliedRegions, hasLength(1));
      final applied = plan.appliedRegions.single;
      expect(applied.x, 80);
      expect(applied.y, 60);
      expect(applied.width, 192);
      expect(applied.height, 128);
      expect(applied.width, greaterThan(0));
      expect(applied.height, greaterThan(0));
      expect(applied.startMs, 2000);
      expect(applied.endMs, 6000);
      expect(applied.clampedGeometry, isFalse);
      expect(applied.enableExpr, 'between(t,2.000,6.000)');
      expect(applied.coverFilter, contains('crop=192:128:80:60'));
      expect(
        applied.coverFilter,
        contains(
          'boxblur=lr=$privacyBlurSoftRadius:lp=$privacyBlurSoftPower'
          ':cr=$privacyBlurSoftRadius:cp=$privacyBlurSoftPower',
        ),
      );
      expect(plan.filterGraph, contains('[0:v]split=2[pb_base][pb_s0]'));
      expect(plan.filterGraph, contains('format=gbrp,crop=192:128:80:60'));
      expect(plan.filterGraph, contains("enable='between(t,2.000,6.000)'"));
      expect(plan.filterGraph, contains('overlay=x=80:y=60'));
      expect(plan.filterGraph, endsWith('format=yuv420p[vout]'));
      expect(plan.filterNames, [
        'split',
        'format',
        'crop',
        'boxblur',
        'overlay',
      ]);
      expect(plan.workingPixelFormat, 'gbrp');
      expect(plan.schemaVersion, privacyBlurSchemaVersion);
    });

    test('boxblur_heavy uses a larger radius and power than soft', () {
      final soft = planner.plan(request());
      final heavy = planner.plan(request(presetId: 'boxblur_heavy'));
      expect(heavy.ok, isTrue);
      expect(
        heavy.appliedRegions.single.boxblurRadius,
        greaterThan(soft.appliedRegions.single.boxblurRadius),
      );
      expect(
        heavy.appliedRegions.single.boxblurPower,
        greaterThan(soft.appliedRegions.single.boxblurPower),
      );
      expect(
        heavy.filterGraph,
        contains(
          'boxblur=lr=$privacyBlurHeavyRadius:lp=$privacyBlurHeavyPower'
          ':cr=$privacyBlurHeavyRadius:cp=$privacyBlurHeavyPower',
        ),
      );
      expect(heavy.filterGraph, isNot(equals(soft.filterGraph)));
    });

    test('pixel_mosaic compiles a geq mosaic with escaped commas', () {
      final plan = planner.plan(request(presetId: 'pixel_mosaic'));
      expect(plan.ok, isTrue);
      expect(plan.filterNames, ['split', 'format', 'crop', 'geq', 'overlay']);
      expect(plan.filterGraph, contains('crop=192:128:80:60'));
      expect(
        plan.filterGraph,
        contains("geq=r='r(trunc(X/16)*16\\,trunc(Y/16)*16)'"),
      );
      expect(
        plan.filterGraph,
        contains("g='g(trunc(X/16)*16\\,trunc(Y/16)*16)'"),
      );
      expect(
        plan.filterGraph,
        contains("b='b(trunc(X/16)*16\\,trunc(Y/16)*16)'"),
      );
      expect(plan.filterGraph, contains('interpolation=nearest'));
      expect(plan.filterGraph, isNot(contains('boxblur=')));
    });

    test('solid_bar compiles a constant-RGB geq cover', () {
      final plan = planner.plan(
        request(presetId: 'solid_bar', barRed: 8, barGreen: 16, barBlue: 32),
      );
      expect(plan.ok, isTrue);
      expect(plan.config.barHex, '#081020');
      expect(
        plan.filterGraph,
        contains('geq=r=8:g=16:b=32:interpolation=nearest'),
      );
      expect(plan.filterNames, contains('geq'));
      expect(plan.filterGraph, isNot(contains('boxblur=')));
    });

    test('multiple regions chain overlays in caller order', () {
      final plan = planner.plan(
        request(
          regions: [
            pixelRegion(
              id: 'a',
              x: 16,
              y: 16,
              w: 64,
              h: 48,
              startMs: 0,
              endMs: 4000,
            ),
            pixelRegion(
              id: 'b',
              x: 400,
              y: 200,
              w: 80,
              h: 80,
              startMs: 3000,
              endMs: 8000,
            ),
          ],
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedRegions.map((region) => region.id), ['a', 'b']);
      expect(plan.filterGraph, contains('split=3[pb_base][pb_s0][pb_s1]'));
      expect(plan.filterGraph, contains('overlay=x=16:y=16'));
      expect(plan.filterGraph, contains('overlay=x=400:y=200'));
      expect(plan.filterGraph, contains("enable='between(t,0.000,4.000)'"));
      expect(plan.filterGraph, contains("enable='between(t,3.000,8.000)'"));
    });

    test('normalized coordinates match the equivalent pixel rectangle', () {
      final pixel = planner.plan(request());
      final normalized = planner.plan(
        request(
          regions: [
            PrivacyBlurRegion(
              id: 'face_box',
              rect: PrivacyBlurRect(
                x: 80 / 640,
                y: 60 / 360,
                width: 192 / 640,
                height: 128 / 360,
              ),
              startMs: 2000,
              endMs: 6000,
              coordinateSpace: PrivacyBlurCoordinateSpace.normalized,
            ),
          ],
        ),
      );
      expect(normalized.ok, isTrue);
      expect(normalized.appliedRegions.single.x, pixel.appliedRegions.single.x);
      expect(normalized.appliedRegions.single.y, pixel.appliedRegions.single.y);
      expect(
        normalized.appliedRegions.single.width,
        pixel.appliedRegions.single.width,
      );
      expect(
        normalized.appliedRegions.single.height,
        pixel.appliedRegions.single.height,
      );
    });
  });

  group('PrivacyBlurPlanner clamping', () {
    test('out-of-bounds rectangle is clamped to a non-negative size', () {
      final plan = planner.plan(
        request(
          regions: [
            pixelRegion(id: 'overflow', x: -40, y: -20, w: 200, h: 160),
          ],
        ),
      );
      expect(plan.ok, isTrue);
      final applied = plan.appliedRegions.single;
      expect(applied.x, 0);
      expect(applied.y, 0);
      expect(applied.width, 160);
      expect(applied.height, 140);
      expect(applied.width, greaterThan(0));
      expect(applied.height, greaterThan(0));
      expect(applied.coverFilter, isNot(contains('crop=-')));
      expect(applied.coverFilter, startsWith('crop=160:140:0:0'));
      expect(
        plan.issues.map((issue) => issue.code),
        contains(PrivacyBlurIssueCode.regionClamped),
      );
    });

    test('inverted rectangle is normalized then applied', () {
      final plan = planner.plan(
        request(
          regions: [pixelRegion(id: 'flipped', x: 200, y: 180, w: -80, h: -40)],
        ),
      );
      expect(plan.ok, isTrue);
      final applied = plan.appliedRegions.single;
      expect(applied.x, 120);
      expect(applied.y, 140);
      expect(applied.width, 80);
      expect(applied.height, 40);
      expect(
        plan.issues.map((issue) => issue.code),
        contains(PrivacyBlurIssueCode.regionInverted),
      );
    });

    test(
      'time window is clamped to the clip and inverted windows are swapped',
      () {
        final plan = planner.plan(
          request(
            regions: [pixelRegion(id: 'late', startMs: 9000, endMs: 5000)],
          ),
        );
        expect(plan.ok, isTrue);
        expect(plan.appliedRegions.single.startMs, 5000);
        expect(plan.appliedRegions.single.endMs, 8000);
        expect(plan.appliedRegions.single.enableExpr, 'between(t,5.000,8.000)');
        expect(
          plan.issues.map((issue) => issue.code),
          containsAll([
            PrivacyBlurIssueCode.timeWindowInverted,
            PrivacyBlurIssueCode.timeWindowClamped,
          ]),
        );
      },
    );

    test('boxblur radius is clamped to min(w,h)/2', () {
      final plan = planner.plan(
        request(
          presetId: 'boxblur_heavy',
          regions: [pixelRegion(id: 'tiny', x: 10, y: 10, w: 20, h: 12)],
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedRegions.single.boxblurRadius, 6);
      expect(plan.appliedRegions.single.clampedEffect, isTrue);
      expect(
        plan.filterGraph,
        contains(
          'boxblur=lr=6:lp=$privacyBlurHeavyPower'
          ':cr=6:cp=$privacyBlurHeavyPower',
        ),
      );
      expect(
        plan.issues.map((issue) => issue.code),
        contains(PrivacyBlurIssueCode.boxblurRadiusClamped),
      );
    });

    test('mosaic block size is clamped to the region edge', () {
      final plan = planner.plan(
        request(
          presetId: 'pixel_mosaic',
          regions: [pixelRegion(id: 'tiny', x: 10, y: 10, w: 10, h: 8)],
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedRegions.single.mosaicBlockSize, 8);
      expect(plan.filterGraph, contains('trunc(X/8)*8'));
      expect(
        plan.issues.map((issue) => issue.code),
        contains(PrivacyBlurIssueCode.mosaicBlockClamped),
      );
    });

    test(
      'one-pixel boxblur region is dropped rather than emitting radius 0',
      () {
        final plan = planner.plan(
          request(regions: [pixelRegion(id: 'speck', x: 8, y: 8, w: 1, h: 1)]),
        );
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(
          plan.issues.map((issue) => issue.code),
          containsAll([
            PrivacyBlurIssueCode.regionDroppedEmpty,
            PrivacyBlurIssueCode.insufficientPrivacyRegions,
          ]),
        );
      },
    );
  });

  group('PrivacyBlurPlan determinism and validation', () {
    test('equal requests produce identical plans and canonical JSON', () {
      final a = planner.plan(request(presetId: 'pixel_mosaic'));
      final b = planner.plan(request(presetId: 'pixel_mosaic'));
      expect(a, equals(b));
      expect(a.toCanonicalJsonString(), b.toCanonicalJsonString());
      expect(a.toCanonicalJsonString(), a.toCanonicalJsonString());
      final decoded = PrivacyBlurPlan.fromJson(
        Map<String, Object?>.from(jsonDecode(a.toCanonicalJsonString()) as Map),
      );
      expect(decoded, equals(a));
      expect(decoded.toCanonicalJsonString(), a.toCanonicalJsonString());
      expect(a.toCanonicalJsonString(), startsWith('{"appliedRegions":['));
    });

    test('canonical JSON folds -0.0 in rectangles and sorts keys', () {
      final rect = PrivacyBlurRect(x: -0.0, y: 1.5, width: -0.0, height: 2.0);
      expect(rect.x, 0.0);
      expect(rect.width, 0.0);
      expect(
        rect.toCanonicalJsonString(),
        '{"height":2.0,"width":0.0,"x":0.0,"y":1.5}',
      );
    });

    test('request rejects unknown presets, duplicate ids, and unsafe ints', () {
      expect(() => request(presetId: 'detect_faces'), throwsArgumentError);
      expect(
        () => request(
          regions: [
            pixelRegion(id: 'same'),
            pixelRegion(id: 'same'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => PrivacyBlurRequest(
          width: width,
          height: height,
          fps: fps,
          durationMs: (1 << 53),
          presetId: 'boxblur_soft',
        ),
        throwsArgumentError,
      );
      expect(
        () => PrivacyBlurRequest(
          width: 65536,
          height: height,
          fps: fps,
          durationMs: durationMs,
          presetId: 'boxblur_soft',
        ),
        throwsArgumentError,
      );
      expect(
        () => PrivacyBlurRequest(
          width: width,
          height: height,
          fps: 0,
          durationMs: durationMs,
          presetId: 'boxblur_soft',
        ),
        throwsArgumentError,
      );
    });

    test('plan() is deterministic and does not invent detector regions', () {
      final plan = planner.plan(request());
      expect(plan.appliedRegions.map((region) => region.id), ['face_box']);
      expect(plan.request.regions, hasLength(1));
      expect(plan.appliedRegions, hasLength(plan.request.regions.length));
      final again = planner.plan(request());
      expect(again.appliedRegions, hasLength(1));
      expect(again.toCanonicalJsonString(), plan.toCanonicalJsonString());
    });
  });
}
