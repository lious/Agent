import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryWatermarkPlanner();

  DeliveryWatermarkRequest baseRequest({
    String presetId = 'corner_bug_text',
    DeliveryWatermarkTextPayload? text,
    DeliveryWatermarkLogoGeometry? logo,
  }) {
    return DeliveryWatermarkRequest(
      width: 640,
      height: 360,
      fps: 30,
      durationMs: 8000,
      presetId: presetId,
      text: text,
      logo: logo,
    );
  }

  group('DeliveryWatermarkPreset catalog', () {
    test('exposes four distinguishable grades with stable ids', () {
      expect(DeliveryWatermarkPreset.catalog.map((p) => p.id).toList(), [
        'corner_bug_text',
        'center_watermark',
        'lower_right_logo',
        'report_only',
      ]);
      expect(DeliveryWatermarkPreset.cornerBugText.emitsWatermarkGraph, isTrue);
      expect(DeliveryWatermarkPreset.reportOnly.emitsWatermarkGraph, isFalse);
      expect(
        DeliveryWatermarkPreset.cornerBugText.suppliesTextDefaults,
        isTrue,
      );
      expect(
        DeliveryWatermarkPreset.lowerRightLogo.suppliesLogoDefaults,
        isTrue,
      );
      expect(
        DeliveryWatermarkPreset.lowerRightLogo.suppliesTextDefaults,
        isFalse,
      );

      final corner = DeliveryWatermarkConfig.fromPreset(
        DeliveryWatermarkPreset.cornerBugText,
      );
      final center = DeliveryWatermarkConfig.fromPreset(
        DeliveryWatermarkPreset.centerWatermark,
      );
      final logo = DeliveryWatermarkConfig.fromPreset(
        DeliveryWatermarkPreset.lowerRightLogo,
      );
      expect(corner.defaultText, deliveryWatermarkCornerBugDefaultText);
      expect(corner.defaultFontSize, deliveryWatermarkCornerBugFontSize);
      expect(corner.defaultAlpha, deliveryWatermarkCornerBugAlpha);
      expect(corner.defaultAnchor, DeliveryWatermarkAnchor.lowerRight);
      expect(center.defaultText, deliveryWatermarkCenterDefaultText);
      expect(center.defaultFontSize, deliveryWatermarkCenterFontSize);
      expect(center.defaultAlpha, deliveryWatermarkCenterAlpha);
      expect(center.defaultAnchor, DeliveryWatermarkAnchor.center);
      expect(logo.defaultLogoRightInset, deliveryWatermarkLogoRightInset);
      expect(logo.defaultLogoBottomInset, deliveryWatermarkLogoBottomInset);
      expect(logo.defaultLogoPadName, deliveryWatermarkDefaultLogoPadName);
      expect(
        corner.toCanonicalJsonString(),
        isNot(equals(center.toCanonicalJsonString())),
      );
    });
  });

  group('DeliveryWatermarkPlanner empty / unusable payload', () {
    test(
      'explicit empty text without logo returns insufficientWatermarkPayload',
      () {
        final plan = planner.plan(
          baseRequest(text: DeliveryWatermarkTextPayload(text: '')),
        );
        expect(plan.ok, isFalse);
        expect(plan.filterGraph, isEmpty);
        expect(plan.appliedText, isNull);
        expect(plan.appliedLogo, isNull);
        expect(plan.insufficientPayloadIssue, isNotNull);
        expect(
          plan.insufficientPayloadIssue!.code,
          DeliveryWatermarkIssueCode.insufficientWatermarkPayload,
        );
        expect(plan.filterGraph, isNot(contains('drawtext')));
        expect(plan.filterGraph, isNot(contains('overlay')));
        expect(plan.filterGraph, isNot(contains('[vout]')));
      },
    );

    test('collapsed logo insets are rejected when no text', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'lower_right_logo',
          logo: DeliveryWatermarkLogoGeometry.inset(
            leftInset: 400,
            rightInset: 400,
            topInset: 200,
            bottomInset: 200,
          ),
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(
        plan.insufficientPayloadIssue!.code,
        DeliveryWatermarkIssueCode.insufficientWatermarkPayload,
      );
    });

    test('logo fully outside the frame is rejected when no text', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'lower_right_logo',
          logo: DeliveryWatermarkLogoGeometry.pixel(
            x: 800,
            y: 0,
            width: 64,
            height: 32,
          ),
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.insufficientPayloadIssue, isNotNull);
    });

    test('does not invent detector boxes or bumpers/ASS', () {
      final plan = planner.plan(
        baseRequest(text: DeliveryWatermarkTextPayload(text: '')),
      );
      expect(plan.filterGraph.toLowerCase(), isNot(contains('cropdetect')));
      expect(plan.filterGraph.toLowerCase(), isNot(contains('ass')));
      expect(plan.filterGraph.toLowerCase(), isNot(contains('subtitles')));
      expect(
        plan.insufficientPayloadIssue!.message.toLowerCase(),
        contains('detection'),
      );
    });
  });

  group('DeliveryWatermarkPlanner text graphs', () {
    test('corner_bug_text uses preset lower-right drawtext defaults', () {
      final plan = planner.plan(baseRequest());
      expect(plan.ok, isTrue);
      final text = plan.appliedText!;
      expect(text.text, deliveryWatermarkCornerBugDefaultText);
      expect(text.anchor, DeliveryWatermarkAnchor.lowerRight);
      expect(text.fontSize, deliveryWatermarkCornerBugFontSize);
      expect(text.alpha, deliveryWatermarkCornerBugAlpha);
      expect(text.fromPresetDefaults, isTrue);
      expect(text.xExpr, 'w-tw-$deliveryWatermarkCornerBugMarginX');
      expect(text.yExpr, 'h-th-$deliveryWatermarkCornerBugMarginY');
      expect(plan.filterGraph, contains('drawtext='));
      expect(plan.filterGraph, contains("text='"));
      expect(plan.filterGraph, contains('fontsize=24'));
      expect(plan.filterGraph, contains('fontcolor=white'));
      expect(plan.filterGraph, contains('alpha=0.55'));
      expect(plan.filterGraph, contains('box=1'));
      expect(plan.filterGraph, startsWith('[0:v]drawtext='));
      expect(plan.filterGraph, endsWith('format=yuv420p[vout]'));
      expect(plan.filterNames, ['drawtext', 'format']);
      expect(plan.filterGraph, isNot(contains('overlay')));
      expect(plan.filterGraph, isNot(contains('ass')));
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryWatermarkIssueCode.payloadFromPresetDefaults),
      );
    });

    test('center_watermark uses centered drawtext defaults', () {
      final plan = planner.plan(baseRequest(presetId: 'center_watermark'));
      expect(plan.ok, isTrue);
      final text = plan.appliedText!;
      expect(text.text, deliveryWatermarkCenterDefaultText);
      expect(text.anchor, DeliveryWatermarkAnchor.center);
      expect(text.fontSize, deliveryWatermarkCenterFontSize);
      expect(text.alpha, deliveryWatermarkCenterAlpha);
      expect(text.xExpr, '(w-text_w)/2');
      expect(text.yExpr, '(h-text_h)/2');
      expect(text.drawBox, isFalse);
      expect(plan.filterGraph, contains('fontsize=48'));
      expect(plan.filterGraph, contains('alpha=0.35'));
      expect(plan.filterGraph, isNot(contains('box=1')));
      expect(plan.filterGraph, isNot(contains('overlay')));
    });

    test('caller text overrides preset defaults', () {
      final plan = planner.plan(
        baseRequest(
          text: DeliveryWatermarkTextPayload(
            text: 'CONFIDENTIAL',
            fontSize: 32,
            alpha: 0.4,
            fontColor: 'yellow',
            drawBox: false,
          ),
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedText!.text, 'CONFIDENTIAL');
      expect(plan.appliedText!.fontSize, 32);
      expect(plan.appliedText!.alpha, 0.4);
      expect(plan.appliedText!.fromPresetDefaults, isFalse);
      expect(plan.filterGraph, contains("text='CONFIDENTIAL'"));
      expect(plan.filterGraph, contains('fontsize=32'));
      expect(plan.filterGraph, contains('fontcolor=yellow'));
      expect(
        plan.issues.map((i) => i.code),
        isNot(contains(DeliveryWatermarkIssueCode.payloadFromPresetDefaults)),
      );
    });
  });

  group('DeliveryWatermarkPlanner logo graphs', () {
    test('lower_right_logo uses preset inset overlay defaults', () {
      final plan = planner.plan(baseRequest(presetId: 'lower_right_logo'));
      expect(plan.ok, isTrue);
      expect(plan.appliedText, isNull);
      final logo = plan.appliedLogo!;
      expect(logo.padName, 'wm_logo');
      expect(logo.rightInset, deliveryWatermarkLogoRightInset);
      expect(logo.bottomInset, deliveryWatermarkLogoBottomInset);
      expect(logo.fromPresetDefaults, isTrue);
      expect(logo.xExpr, 'main_w-overlay_w-$deliveryWatermarkLogoRightInset');
      expect(logo.yExpr, 'main_h-overlay_h-$deliveryWatermarkLogoBottomInset');
      expect(plan.filterGraph, startsWith('[0:v][wm_logo]overlay='));
      expect(plan.filterGraph, contains('format=yuv420'));
      expect(plan.filterGraph, endsWith('[vout]'));
      expect(plan.filterNames, ['overlay']);
      expect(plan.filterGraph, isNot(contains('drawtext')));
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryWatermarkIssueCode.geometryFromPresetDefaults),
      );
    });

    test('normalized logo rect is converted to pixel overlay origin', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'lower_right_logo',
          logo: DeliveryWatermarkLogoGeometry.normalized(
            x: 0.8,
            y: 0.85,
            width: 0.15,
            height: 0.1,
          ),
        ),
      );
      expect(plan.ok, isTrue);
      final logo = plan.appliedLogo!;
      expect(logo.x, 512); // 0.8 * 640
      expect(logo.y, 306); // 0.85 * 360
      expect(logo.width, 96); // 0.15 * 640
      expect(logo.height, 36); // 0.1 * 360
      expect(plan.filterGraph, contains('overlay=x=512:y=306:format=yuv420'));
    });

    test('overflow logo geometry is clamped', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'lower_right_logo',
          logo: DeliveryWatermarkLogoGeometry.pixel(
            x: -20,
            y: 300,
            width: 200,
            height: 100,
          ),
        ),
      );
      expect(plan.ok, isTrue);
      final logo = plan.appliedLogo!;
      expect(logo.x, 0);
      expect(logo.y, 300);
      expect(logo.clampedGeometry, isTrue);
      expect(
        plan.issues.map((i) => i.code),
        contains(DeliveryWatermarkIssueCode.geometryClamped),
      );
      // height 100 clamped to frameH-y=60, then even-snapped stays 60
      expect(logo.height, 60);
      expect(logo.width, 200);
    });
  });

  group('DeliveryWatermarkPlanner chaining and report_only', () {
    test('text and logo can be chained in one graph', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'corner_bug_text',
          text: DeliveryWatermarkTextPayload(text: '© Chain'),
          logo: DeliveryWatermarkLogoGeometry.inset(
            rightInset: 16,
            bottomInset: 12,
          ),
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedText, isNotNull);
      expect(plan.appliedLogo, isNotNull);
      expect(plan.filterGraph, contains('drawtext='));
      expect(plan.filterGraph, contains('[wm_txt]'));
      expect(plan.filterGraph, contains('[wm_logo]overlay='));
      expect(plan.filterNames, ['drawtext', 'overlay']);
      expect(plan.filterGraph, isNot(contains('ass')));
      expect(plan.filterGraph, isNot(contains('drawbox')));
    });

    test('report_only echoes payload with empty filter graph', () {
      final plan = planner.plan(baseRequest(presetId: 'report_only'));
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.appliedText, isNotNull);
      expect(plan.appliedText!.text, deliveryWatermarkCornerBugDefaultText);
      expect(plan.appliedText!.fromPresetDefaults, isTrue);
    });

    test('report_only with empty text and no logo is rejected', () {
      final plan = planner.plan(
        baseRequest(
          presetId: 'report_only',
          text: DeliveryWatermarkTextPayload(text: ''),
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.insufficientPayloadIssue, isNotNull);
    });
  });

  group('DeliveryWatermark JSON round-trip and determinism', () {
    test('plan canonical JSON round-trips and is deterministic', () {
      final plan = planner.plan(
        baseRequest(
          text: DeliveryWatermarkTextPayload(text: 'RoundTrip ©'),
          logo: DeliveryWatermarkLogoGeometry.inset(
            rightInset: 20,
            bottomInset: 10,
          ),
        ),
      );
      final json1 = plan.toCanonicalJsonString();
      final json2 = planner
          .plan(
            baseRequest(
              text: DeliveryWatermarkTextPayload(text: 'RoundTrip ©'),
              logo: DeliveryWatermarkLogoGeometry.inset(
                rightInset: 20,
                bottomInset: 10,
              ),
            ),
          )
          .toCanonicalJsonString();
      expect(json1, json2);

      final decoded = jsonDecode(json1) as Map<String, Object?>;
      final restored = DeliveryWatermarkPlan.fromJson(decoded);
      expect(restored.ok, plan.ok);
      expect(restored.filterGraph, plan.filterGraph);
      expect(restored.appliedText!.text, plan.appliedText!.text);
      expect(restored.appliedLogo!.rightInset, plan.appliedLogo!.rightInset);
      expect(restored.toCanonicalJsonString(), json1);

      // Keys are sorted in canonical form.
      expect(json1.indexOf('"ok"'), lessThan(json1.indexOf('"request"')));
    });

    test('drawtext escaping is applied inside compiled graphs', () {
      final plan = planner.plan(
        baseRequest(text: DeliveryWatermarkTextPayload(text: r"A:B'C,D")),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, contains(r"text='A\:B\'C\,D'"));
      // Web-safe ceiling is exercised by request validation.
      expect(
        () => DeliveryWatermarkRequest(
          width: 640,
          height: 360,
          fps: 30,
          durationMs: (1 << 53),
          presetId: 'corner_bug_text',
        ),
        throwsArgumentError,
      );
    });
  });
}
