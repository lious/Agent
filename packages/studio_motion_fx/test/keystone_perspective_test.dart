import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = KeystonePerspectivePlanner();

  KeystonePerspectiveRequest request({
    KeystonePerspectivePreset preset = KeystonePerspectivePreset.keystoneMild,
    int width = 640,
    int height = 360,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    KeystoneQuad? corners,
    KeystonePerspectiveInterpolation? interpolation,
    KeystonePerspectiveOutputIntent intent =
        KeystonePerspectiveOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return KeystonePerspectiveRequest(
      preset: preset,
      width: width,
      height: height,
      durationSeconds: durationSeconds,
      frameRate: frameRate,
      corners: corners,
      interpolation: interpolation,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
    );
  }

  KeystonePerspectivePreset callerCornersPreset() {
    return KeystonePerspectivePreset(
      id: 'custom_caller_corners',
      nameEn: 'Custom Caller Corners',
      nameZh: '调用方角点',
      requireCallerCorners: true,
    );
  }

  bool usesOnlyVerifiedFilters(String graph) {
    if (graph.isEmpty) {
      return true;
    }
    const verified = {
      'perspective',
      'format',
      'select',
      'eq',
      'n',
      'x0',
      'y0',
      'x1',
      'y1',
      'x2',
      'y2',
      'x3',
      'y3',
      'interpolation',
      'sense',
      'eval',
    };
    final filterNames = RegExp(
      r'(?:^|[,;[\]])([A-Za-z][A-Za-z0-9_]*)(?==|,|\[|$)',
    ).allMatches(graph).map((match) => match.group(1)!);
    for (final name in filterNames) {
      if (!verified.contains(name)) {
        return false;
      }
    }
    return !graph.contains('rotate') &&
        !graph.contains('transpose') &&
        !graph.contains('deskew') &&
        !graph.contains('lenscorrection') &&
        !graph.contains('perspectiveDepth') &&
        !RegExp(r'(^|[,\[\]])pad=').hasMatch(graph) &&
        !RegExp(r'(^|[,\[\]])crop=').hasMatch(graph) &&
        !graph.contains('W-1') &&
        !graph.contains('H-1') &&
        !RegExp(r'(=|:)[WH](?=:|,|$)').hasMatch(graph);
  }

  const mildCore =
      'perspective=x0=0:y0=0:x1=640:y1=0:x2=16:y2=360:x3=624:y3=360:'
      'interpolation=linear:sense=source:eval=init';
  const mediumCore =
      'perspective=x0=0:y0=0:x1=640:y1=0:x2=40:y2=360:x3=600:y3=360:'
      'interpolation=linear:sense=source:eval=init';
  const strongCore =
      'perspective=x0=16:y0=0:x1=624:y1=0:x2=64:y2=360:x3=576:y3=360:'
      'interpolation=linear:sense=source:eval=init';
  const identityCore =
      'perspective=x0=0:y0=0:x1=640:y1=0:x2=0:y2=360:x3=640:y3=360:'
      'interpolation=linear:sense=source:eval=init';

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(KeystonePerspectivePreset.builtInPresets, hasLength(4));
      expect(
        KeystonePerspectivePreset.builtInPresets.map((preset) => preset.id),
        [
          keystoneMildId,
          keystoneMediumId,
          keystoneStrongId,
          keystonePerspectiveReportOnlyId,
        ],
      );
      expect(
        KeystonePerspectivePreset.byId('keystone_mild'),
        same(KeystonePerspectivePreset.keystoneMild),
      );
      expect(
        KeystonePerspectivePreset.byId(' report_only '),
        same(KeystonePerspectivePreset.reportOnlyPreset),
      );
      expect(keystonePerspectiveReportOnlyId, 'report_only');
    });

    test('keystone_mild documents a 16 px bottom inset on 640x360', () {
      expect(KeystonePerspectivePreset.keystoneMild.topInsetPx, 0.0);
      expect(KeystonePerspectivePreset.keystoneMild.bottomInsetPx, 16.0);
      expect(
        KeystonePerspectivePreset.keystoneMild.interpolation,
        KeystonePerspectiveInterpolation.linear,
      );
      final corners = keystonePerspectiveInsetQuad(
        width: 640,
        height: 360,
        topInsetPx: keystoneMildTopInsetPx,
        bottomInsetPx: keystoneMildBottomInsetPx,
      );
      expect(
        corners,
        KeystoneQuad(
          x0: 0,
          y0: 0,
          x1: 640,
          y1: 0,
          x2: 16,
          y2: 360,
          x3: 624,
          y3: 360,
        ),
      );
    });

    test('keystone_medium documents a 40 px bottom inset on 640x360', () {
      expect(KeystonePerspectivePreset.keystoneMedium.topInsetPx, 0.0);
      expect(KeystonePerspectivePreset.keystoneMedium.bottomInsetPx, 40.0);
      final corners = keystonePerspectiveInsetQuad(
        width: 640,
        height: 360,
        topInsetPx: keystoneMediumTopInsetPx,
        bottomInsetPx: keystoneMediumBottomInsetPx,
      );
      expect(
        corners,
        KeystoneQuad(
          x0: 0,
          y0: 0,
          x1: 640,
          y1: 0,
          x2: 40,
          y2: 360,
          x3: 600,
          y3: 360,
        ),
      );
    });

    test('keystone_strong documents a 16 px top and 64 px bottom inset', () {
      expect(KeystonePerspectivePreset.keystoneStrong.topInsetPx, 16.0);
      expect(KeystonePerspectivePreset.keystoneStrong.bottomInsetPx, 64.0);
      final corners = keystonePerspectiveInsetQuad(
        width: 640,
        height: 360,
        topInsetPx: keystoneStrongTopInsetPx,
        bottomInsetPx: keystoneStrongBottomInsetPx,
      );
      expect(
        corners,
        KeystoneQuad(
          x0: 16,
          y0: 0,
          x1: 624,
          y1: 0,
          x2: 64,
          y2: 360,
          x3: 576,
          y3: 360,
        ),
      );
    });

    test(
      'report_only has a distinct dart name and an empty expression path',
      () {
        expect(KeystonePerspectivePreset.reportOnlyPreset.id, 'report_only');
        expect(KeystonePerspectivePreset.reportOnlyPreset.reportOnly, isTrue);
        expect(
          KeystonePerspectivePreset.reportOnlyPreset.hasDocumentedInsets,
          isFalse,
        );
      },
    );

    test('unknown preset id throws unknownPreset', () {
      expect(
        () => KeystonePerspectivePreset.byId('deskew_ccw_1deg'),
        throwsA(
          isA<KeystonePerspectiveException>().having(
            (error) => error.code,
            'code',
            KeystonePerspectiveErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('planner filter graphs', () {
    test(
      'keystone_mild emits the documented 640x360 literals and locked options',
      () {
        final plan = planner.plan(request());
        expect(plan.ok, isTrue);
        expect(plan.appliedFilter, isTrue);
        expect(plan.pixelsUnchanged, isFalse);
        expect(plan.coreFilter, mildCore);
        expect(plan.filterGraph, '$mildCore,format=yuv420p');
        expect(plan.exportFilterGraph, plan.filterGraph);
        expect(plan.outputWidth, 640);
        expect(plan.outputHeight, 360);
        expect(plan.outputDurationSeconds, 2.0);
        expect(plan.sense, 'source');
        expect(plan.eval, 'init');
        expect(plan.interpolation, KeystonePerspectiveInterpolation.linear);
        expect(plan.filterNames, ['perspective', 'format']);
        expect(usesOnlyVerifiedFilters(plan.filterGraph), isTrue);
      },
    );

    test('keystone_medium and keystone_strong emit documented corners', () {
      final medium = planner.plan(
        request(preset: KeystonePerspectivePreset.keystoneMedium),
      );
      final strong = planner.plan(
        request(preset: KeystonePerspectivePreset.keystoneStrong),
      );
      expect(medium.coreFilter, mediumCore);
      expect(strong.coreFilter, strongCore);
      expect(medium.outputWidth, 640);
      expect(strong.outputHeight, 360);
    });

    test(
      'insets scale with frame width so 1280x720 mild uses a 32 px bottom',
      () {
        final plan = planner.plan(request(width: 1280, height: 720));
        expect(
          plan.coreFilter,
          'perspective=x0=0:y0=0:x1=1280:y1=0:x2=32:y2=720:x3=1248:y3=720:'
          'interpolation=linear:sense=source:eval=init',
        );
        expect(plan.outputWidth, 1280);
        expect(plan.outputHeight, 720);
      },
    );

    test('cubic interpolation override is emitted explicitly', () {
      final plan = planner.plan(
        request(interpolation: KeystonePerspectiveInterpolation.cubic),
      );
      expect(plan.coreFilter, contains('interpolation=cubic'));
      expect(plan.coreFilter, isNot(contains('interpolation=linear')));
      expect(plan.interpolation, KeystonePerspectiveInterpolation.cubic);
    });

    test('report_only emits empty graphs and keeps source size', () {
      final plan = planner.plan(
        request(preset: KeystonePerspectivePreset.reportOnlyPreset),
      );
      expect(plan.ok, isTrue);
      expect(plan.reportOnly, isTrue);
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph, isEmpty);
      expect(plan.exportFilterGraph, isEmpty);
      expect(plan.previewFilterGraph, isEmpty);
      expect(plan.filterNames, isEmpty);
      expect(plan.outputWidth, 640);
      expect(plan.outputHeight, 360);
      expect(
        plan.appliedCorners,
        KeystoneQuad.identity(width: 640, height: 360),
      );
      expect(
        plan.warnings.single.code,
        KeystonePerspectiveWarningCode.reportOnlyEmpty,
      );
      expect(plan.filterGraph.contains('perspective'), isFalse);
    });

    test('report_only echoes caller corners without emitting a graph', () {
      final corners = KeystoneQuad(
        x0: 8,
        y0: 0,
        x1: 632,
        y1: 0,
        x2: 24,
        y2: 360,
        x3: 616,
        y3: 360,
      );
      final plan = planner.plan(
        request(
          preset: KeystonePerspectivePreset.reportOnlyPreset,
          corners: corners,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedCorners, corners);
      expect(plan.cornerSummary, contains('x2=24'));
    });

    test('missing caller corners emit insufficientKeystoneSpec, not identity perspective', () {
      final plan = planner.plan(request(preset: callerCornersPreset()));
      expect(plan.ok, isFalse);
      expect(
        plan.errorCode,
        KeystonePerspectiveErrorCode.insufficientKeystoneSpec,
      );
      expect(plan.appliedFilter, isFalse);
      expect(plan.pixelsUnchanged, isTrue);
      expect(plan.coreFilter, isEmpty);
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterGraph.contains('perspective'), isFalse);
      expect(
        plan.warnings.single.code,
        KeystonePerspectiveWarningCode.insufficientKeystoneSpec,
      );
    });

    test('a crossed quad emits invalidKeystoneSpec and an empty graph', () {
      final plan = planner.plan(
        request(
          corners: KeystoneQuad(
            x0: 0,
            y0: 0,
            x1: 640,
            y1: 0,
            x2: 624,
            y2: 360,
            x3: 16,
            y3: 360,
          ),
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, KeystonePerspectiveErrorCode.invalidKeystoneSpec);
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliedFilter, isFalse);
    });

    test(
      'an explicit identity quad uses width/height literals, never width-1',
      () {
        final plan = planner.plan(
          request(corners: KeystoneQuad.identity(width: 640, height: 360)),
        );
        expect(plan.ok, isTrue);
        expect(plan.coreFilter, identityCore);
        expect(plan.coreFilter, isNot(contains('639')));
        expect(plan.coreFilter, isNot(contains('359')));
        expect(plan.coreFilter, isNot(contains('W')));
        expect(plan.coreFilter, isNot(contains('H-1')));
        expect(plan.appliedCorners.x3, 640);
        expect(plan.appliedCorners.y3, 360);
      },
    );

    test('preview intent can select a single rgb24 frame', () {
      final plan = planner.plan(
        request(
          intent: KeystonePerspectiveOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 3,
        ),
      );
      expect(plan.filterGraph, '$mildCore,format=rgb24,select=eq(n\\,3)');
      expect(plan.outputPixelFormat, 'rgb24');
      expect(plan.filterNames, ['perspective', 'format', 'select']);
    });

    test('planPreset convenience matches plan()', () {
      final direct = planner.plan(request());
      final via = planner.planPreset('keystone_mild', width: 640, height: 360);
      expect(via.coreFilter, direct.coreFilter);
      expect(via.filterGraph, direct.filterGraph);
      expect(via.appliedCorners, direct.appliedCorners);
    });

    test('repeated plans are byte-identical', () {
      final first = planner.plan(request());
      final second = planner.plan(request());
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expect(first.filterGraph, second.filterGraph);
    });

    test('honesty locks sense=source and forbids corner detection', () {
      final plan = planner.plan(request());
      expect(plan.honesty, contains('sense=source'));
      expect(plan.honesty, contains('eval=init'));
      expect(plan.honesty, contains('does not invent corner detection'));
      expect(plan.honesty, contains('does not read EXIF'));
      expect(plan.honesty, contains('does not run FFmpeg'));
      expect(plan.honesty, contains('not width-1 or height-1'));
    });

    test(
      'never emits rotate, transpose, pad, crop, lenscorrection or W/H tokens',
      () {
        final plan = planner.plan(
          request(preset: KeystonePerspectivePreset.keystoneStrong),
        );
        expect(usesOnlyVerifiedFilters(plan.filterGraph), isTrue);
        expect(usesOnlyVerifiedFilters(plan.exportFilterGraph), isTrue);
        expect(usesOnlyVerifiedFilters(plan.previewFilterGraph), isTrue);
        expect(plan.coreFilter.startsWith('perspective='), isTrue);
        expect(plan.coreFilter, contains('sense=source'));
        expect(plan.coreFilter, contains('eval=init'));
      },
    );
  });

  group('validation', () {
    test('rejects odd dimensions and out-of-range rates', () {
      expect(
        () => request(width: 641),
        throwsA(
          isA<KeystonePerspectiveException>().having(
            (error) => error.code,
            'code',
            KeystonePerspectiveErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => request(frameRate: 0.0),
        throwsA(isA<KeystonePerspectiveException>()),
      );
    });

    test('folds negative zero then rejects non-positive duration', () {
      expect(request(durationSeconds: 1.0).durationSeconds, 1.0);
      expect(
        () => request(durationSeconds: 0.0),
        throwsA(isA<KeystonePerspectiveException>()),
      );
      expect(
        () => request(durationSeconds: -0.0),
        throwsA(isA<KeystonePerspectiveException>()),
      );
    });

    test('rejects NaN and infinite corner coordinates at construction', () {
      expect(
        () => KeystoneQuad(
          x0: double.nan,
          y0: 0,
          x1: 640,
          y1: 0,
          x2: 0,
          y2: 360,
          x3: 640,
          y3: 360,
        ),
        throwsA(
          isA<KeystonePerspectiveException>().having(
            (error) => error.code,
            'code',
            KeystonePerspectiveErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => KeystoneQuad(
          x0: 0,
          y0: 0,
          x1: double.infinity,
          y1: 0,
          x2: 0,
          y2: 360,
          x3: 640,
          y3: 360,
        ),
        throwsA(isA<KeystonePerspectiveException>()),
      );
    });

    test('rejects coordinates outside the dart2js-safe integer range', () {
      final limit = ((1 << 53) - 1).toDouble();
      expect(
        KeystoneQuad(
          x0: 0,
          y0: 0,
          x1: limit,
          y1: 0,
          x2: 0,
          y2: 360,
          x3: 640,
          y3: 360,
        ).x1,
        limit,
      );
      expect(
        () => KeystoneQuad(
          x0: 0,
          y0: 0,
          x1: limit + 1,
          y1: 0,
          x2: 0,
          y2: 360,
          x3: 640,
          y3: 360,
        ),
        throwsA(isA<KeystonePerspectiveException>()),
      );
    });

    test('enum fromId rejects unknowns', () {
      expect(
        () => KeystonePerspectiveInterpolation.fromId('nearest'),
        throwsA(isA<KeystonePerspectiveException>()),
      );
      expect(
        () => KeystonePerspectiveOutputIntent.fromId('render'),
        throwsA(isA<KeystonePerspectiveException>()),
      );
    });

    test('negative zero coordinates are folded to 0.0', () {
      final corners = KeystoneQuad(
        x0: -0.0,
        y0: -0.0,
        x1: 640,
        y1: 0,
        x2: -0.0,
        y2: 360,
        x3: 640,
        y3: 360,
      );
      expect(corners.x0, 0.0);
      expect(1 / corners.x0, double.infinity);
      expect(corners.y0, 0.0);
    });
  });

  group('serialization', () {
    test('preset and request round-trip through canonical JSON', () {
      final original = request(
        preset: KeystonePerspectivePreset.keystoneStrong,
        interpolation: KeystonePerspectiveInterpolation.cubic,
        corners: KeystoneQuad(
          x0: 16,
          y0: 0,
          x1: 624,
          y1: 0,
          x2: 64,
          y2: 360,
          x3: 576,
          y3: 360,
        ),
      );
      final encoded = original.toCanonicalJson();
      expect(encoded, contains('\n  "preset": {'));
      expect(jsonDecode(encoded), isA<Map<String, dynamic>>());
      final restored = KeystonePerspectiveRequest.fromJson(jsonDecode(encoded));
      expect(restored, original);
      expect(restored.toCanonicalJson(), encoded);
    });

    test(
      'report-only and insufficient-spec plans round-trip with empty graphs',
      () {
        final report = planner.plan(
          request(preset: KeystonePerspectivePreset.reportOnlyPreset),
        );
        final missing = planner.plan(request(preset: callerCornersPreset()));
        final reportRoundTrip = KeystonePerspectivePlan.fromJson(
          jsonDecode(report.toCanonicalJson()),
        );
        final missingRoundTrip = KeystonePerspectivePlan.fromJson(
          jsonDecode(missing.toCanonicalJson()),
        );
        expect(reportRoundTrip, report);
        expect(missingRoundTrip, missing);
        expect(reportRoundTrip.filterGraph, isEmpty);
        expect(
          missingRoundTrip.errorCode,
          KeystonePerspectiveErrorCode.insufficientKeystoneSpec,
        );
      },
    );
  });

  group('locked expression helper', () {
    test(
      'compileKeystonePerspectiveExpression uses the locked parameter order',
      () {
        final expression = compileKeystonePerspectiveExpression(
          corners: KeystoneQuad(
            x0: 0,
            y0: 0,
            x1: 640,
            y1: 0,
            x2: 16,
            y2: 360,
            x3: 624,
            y3: 360,
          ),
          interpolation: KeystonePerspectiveInterpolation.linear,
        );
        expect(expression, mildCore);
        expect(
          expression,
          matches(
            RegExp(
              r'^perspective=x0=.*:y0=.*:x1=.*:y1=.*:x2=.*:y2=.*:x3=.*:y3=.*:'
              r'interpolation=linear:sense=source:eval=init$',
            ),
          ),
        );
      },
    );

    test('formatKeystoneCoordinate emits integers for whole values', () {
      expect(formatKeystoneCoordinate(16.0), '16');
      expect(formatKeystoneCoordinate(0.0), '0');
      expect(formatKeystoneCoordinate(-0.0), '0');
      expect(formatKeystoneCoordinate(12.5), '12.5');
    });
  });
}
