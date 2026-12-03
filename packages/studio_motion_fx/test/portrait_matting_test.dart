import 'dart:convert';
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

/// Representative `studio.localPortraitMatte.v1` document matching the
/// field set emitted by `tools/local_matting/matte_portrait.py`.
Map<String, dynamic> sampleRunnerReport({
  bool available = true,
  bool performsModelInference = true,
  String runnerId = 'studio.local_matting.matte_portrait.v1',
  String modelId = 'opencv-zoo/human_segmentation_pphumanseg_2023mar',
  int frameCount = 24,
  double meanForegroundRatio = 0.2814,
  String mode = 'solidColor',
  String? reasonCode,
}) => {
  'schemaVersion': localPortraitMatteSchemaVersion,
  'available': available,
  'status': available ? 'available' : 'unavailable',
  'runnerId': runnerId,
  'modelId': modelId,
  'modelLicense': 'Apache-2.0',
  'backend': 'onnxruntime',
  'performsModelInference': performsModelInference,
  'frameCount': frameCount,
  'width': 640,
  'height': 800,
  'fps': 12.0,
  'meanForegroundRatio': meanForegroundRatio,
  'featherRadius': 2.0,
  'backgroundReplacement': {
    'mode': mode,
    if (mode == 'solidColor') 'solidColor': '#00FF00',
    if (mode == 'gaussianBlur') 'blurRadius': 21.0,
    if (mode == 'customImage') 'imageRef': 'bg-studio-check.png',
  },
  'outputRef': 'portrait_solid.png',
  'mediaRef': 'portrait_source.png',
  'honestyNote': PortraitMatteResult.inferenceHonesty,
  'message': 'Matted 24 frames with OpenCV Zoo PP-HumanSeg.',
  'reasonCode': ?reasonCode,
  'frames': [
    {'index': 0, 'timeMs': 0, 'foregroundRatio': 0.2791},
    {'index': 1, 'timeMs': 83, 'foregroundRatio': 0.2837},
  ],
};

void main() {
  group('BackgroundReplacementSpec', () {
    test(
      'solidColor, gaussianBlur and customImage validate and round-trip',
      () {
        final solid = BackgroundReplacementSpec.solidColor('#00ffaa');
        expect(solid.mode, BackgroundReplacementMode.solidColor);
        expect(solid.solidColor, '#00FFAA');
        final solidCopy = BackgroundReplacementSpec.fromJson(
          jsonDecode(jsonEncode(solid.toJson())) as Map<String, dynamic>,
        );
        expect(solidCopy, solid);
        expect(solidCopy.toJson(), solid.toJson());

        final blur = BackgroundReplacementSpec.gaussianBlur(blurRadius: 21);
        expect(blur.mode, BackgroundReplacementMode.gaussianBlur);
        expect(blur.blurRadius, 21);
        final blurCopy = BackgroundReplacementSpec.fromJson(
          jsonDecode(jsonEncode(blur.toJson())) as Map<String, dynamic>,
        );
        expect(blurCopy, blur);

        final custom = BackgroundReplacementSpec.customImage(
          imageRef: 'assets/bg.png',
        );
        expect(custom.mode, BackgroundReplacementMode.customImage);
        final customCopy = BackgroundReplacementSpec.fromJson(
          jsonDecode(jsonEncode(custom.toJson())) as Map<String, dynamic>,
        );
        expect(customCopy, custom);
        expect(custom == blur, isFalse);
      },
    );

    test('accepts snake_case mode aliases from the Python runner', () {
      expect(
        BackgroundReplacementSpec.fromJson({
          'mode': 'solid_color',
          'solid_color': '#112233',
        }).solidColor,
        '#112233',
      );
      expect(
        BackgroundReplacementSpec.fromJson({
          'mode': 'gaussian_blur',
          'blur_radius': 3.5,
        }).blurRadius,
        3.5,
      );
      expect(
        BackgroundReplacementSpec.fromJson({
          'mode': 'custom_image',
          'image_ref': 'bg.jpg',
        }).imageRef,
        'bg.jpg',
      );
    });

    test('rejects illegal colors, radii and empty image refs', () {
      expect(
        () => BackgroundReplacementSpec.solidColor('00FF00'),
        throwsArgumentError,
      );
      expect(
        () => BackgroundReplacementSpec.solidColor('#FFF'),
        throwsArgumentError,
      );
      expect(
        () => BackgroundReplacementSpec.solidColor('#GG0000'),
        throwsArgumentError,
      );
      expect(
        () => BackgroundReplacementSpec.gaussianBlur(blurRadius: 0),
        throwsArgumentError,
      );
      expect(
        () => BackgroundReplacementSpec.gaussianBlur(blurRadius: -1),
        throwsArgumentError,
      );
      expect(
        () =>
            BackgroundReplacementSpec.gaussianBlur(blurRadius: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => BackgroundReplacementSpec.customImage(imageRef: ''),
        throwsArgumentError,
      );
      expect(
        () => BackgroundReplacementSpec.fromJson({'mode': 'unknown'}),
        throwsFormatException,
      );
    });
  });

  group('PortraitMatteRequest', () {
    test('validates and JSON round-trips with optional fields', () {
      final request = PortraitMatteRequest(
        mediaRef: 'clip-portrait',
        background: BackgroundReplacementSpec.solidColor('#FF00FF'),
        featherRadius: 2.5,
        targetFps: 12,
        maxFrames: 48,
        preferredModelId: 'opencv-zoo/human_segmentation_pphumanseg_2023mar',
      );
      request.validate();
      final copy = PortraitMatteRequest.fromJson(
        jsonDecode(jsonEncode(request.toJson())) as Map<String, dynamic>,
      );
      expect(copy.toJson(), request.toJson());
      expect(copy.background, request.background);
      expect(copy.featherRadius, 2.5);
      expect(copy.maxFrames, 48);
    });

    test('rejects empty media, negative feather and illegal optionals', () {
      final bg = BackgroundReplacementSpec.gaussianBlur(blurRadius: 8);
      expect(
        () => PortraitMatteRequest(mediaRef: '', background: bg),
        throwsArgumentError,
      );
      expect(
        () => PortraitMatteRequest(
          mediaRef: 'x',
          background: bg,
          featherRadius: -0.1,
        ),
        throwsArgumentError,
      );
      expect(
        () => PortraitMatteRequest(
          mediaRef: 'x',
          background: bg,
          featherRadius: double.nan,
        ),
        throwsArgumentError,
      );
      expect(
        () => PortraitMatteRequest(mediaRef: 'x', background: bg, targetFps: 0),
        throwsArgumentError,
      );
      expect(
        () => PortraitMatteRequest(mediaRef: 'x', background: bg, maxFrames: 0),
        throwsArgumentError,
      );
    });
  });

  group('PortraitMatteResult parser and anti-forgery guards', () {
    test('parses studio.localPortraitMatte.v1 and round-trips', () {
      final json = sampleRunnerReport();
      final parsed = LocalPortraitMatteJsonParser.parse(json);
      expect(parsed.canClaimModelInference, isTrue);
      expect(parsed.available, isTrue);
      expect(parsed.status, PortraitMatteStatus.available);
      expect(parsed.runnerId, 'studio.local_matting.matte_portrait.v1');
      expect(
        parsed.modelId,
        'opencv-zoo/human_segmentation_pphumanseg_2023mar',
      );
      expect(parsed.modelLicense, 'Apache-2.0');
      expect(parsed.backend, 'onnxruntime');
      expect(parsed.performsModelInference, isTrue);
      expect(parsed.frameCount, 24);
      expect(parsed.meanForegroundRatio, closeTo(0.2814, 1e-12));
      expect(parsed.featherRadius, 2);
      expect(parsed.width, 640);
      expect(parsed.height, 800);
      expect(parsed.fps, 12);
      expect(
        parsed.backgroundReplacement.mode,
        BackgroundReplacementMode.solidColor,
      );
      expect(parsed.backgroundReplacement.solidColor, '#00FF00');
      expect(parsed.outputRef, 'portrait_solid.png');
      expect(parsed.frames, hasLength(2));
      expect(parsed.frames.first.foregroundRatio, closeTo(0.2791, 1e-12));
      expect(parsed.frames[1].timeMs, 83);

      final viaString = LocalPortraitMatteJsonParser.parseString(
        jsonEncode(json),
      );
      expect(viaString.toJson(), parsed.toJson());
      final copy = PortraitMatteResult.fromJson(
        jsonDecode(jsonEncode(parsed.toJson())) as Map<String, dynamic>,
      );
      expect(copy.toJson(), parsed.toJson());
    });

    test('parses gaussianBlur and customImage reports from the runner', () {
      final blur = LocalPortraitMatteJsonParser.parse(
        sampleRunnerReport(mode: 'gaussianBlur'),
      );
      expect(
        blur.backgroundReplacement.mode,
        BackgroundReplacementMode.gaussianBlur,
      );
      expect(blur.backgroundReplacement.blurRadius, 21);
      final custom = LocalPortraitMatteJsonParser.parse(
        sampleRunnerReport(mode: 'customImage'),
      );
      expect(
        custom.backgroundReplacement.mode,
        BackgroundReplacementMode.customImage,
      );
      expect(custom.backgroundReplacement.imageRef, 'bg-studio-check.png');
    });

    test('rejects forged inference claims and illegal numeric ranges', () {
      expect(
        () => LocalPortraitMatteJsonParser.parse({
          'schemaVersion': 'studio.localPortraitMatte.v0',
          'backgroundReplacement': {
            'mode': 'solidColor',
            'solidColor': '#000000',
          },
        }),
        throwsFormatException,
      );
      expect(
        () => LocalPortraitMatteJsonParser.parse(
          sampleRunnerReport(
            performsModelInference: true,
            runnerId: '',
            modelId: '',
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => LocalPortraitMatteJsonParser.parse(
          sampleRunnerReport(performsModelInference: true, frameCount: 0),
        ),
        throwsArgumentError,
      );
      expect(
        () => LocalPortraitMatteJsonParser.parse(
          sampleRunnerReport(available: false, performsModelInference: true),
        ),
        throwsArgumentError,
      );
      expect(
        () => LocalPortraitMatteJsonParser.parse(
          sampleRunnerReport(meanForegroundRatio: 1.2),
        ),
        throwsArgumentError,
      );
      expect(
        () => LocalPortraitMatteJsonParser.parse(
          sampleRunnerReport()..['featherRadius'] = -1,
        ),
        throwsArgumentError,
      );
      expect(
        () => PortraitMatteResult(
          available: true,
          status: PortraitMatteStatus.unavailable,
          runnerId: 'r',
          modelId: 'm',
          performsModelInference: false,
          frameCount: 1,
          meanForegroundRatio: 0.1,
          featherRadius: 0,
          backgroundReplacement: BackgroundReplacementSpec.solidColor(
            '#000000',
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  test('UnavailableLocalPortraitMatter degrades honestly without inventing a matte', () async {
    const matter = UnavailableLocalPortraitMatter();
    expect(matter.isAvailable, isFalse);
    expect(matter.performsModelInference, isFalse);
    final result = await matter.matte(
      PortraitMatteRequest(
        mediaRef: 'web-clip',
        background: BackgroundReplacementSpec.solidColor('#123456'),
        featherRadius: 1.5,
      ),
    );
    expect(result.available, isFalse);
    expect(result.status, PortraitMatteStatus.unavailable);
    expect(result.performsModelInference, isFalse);
    expect(result.canClaimModelInference, isFalse);
    expect(result.frameCount, 0);
    expect(result.meanForegroundRatio, 0);
    expect(result.frames, isEmpty);
    expect(
      result.reasonCode,
      PortraitMatteUnavailableReasons.runnerUnavailable,
    );
    expect(result.mediaRef, 'web-clip');
    expect(result.featherRadius, 1.5);
    expect(result.backgroundReplacement.solidColor, '#123456');
    expect(result.honestyNote, contains('No alpha mask'));
    expect(result.message, contains('not available'));
  });

  test('parses a real matte_portrait.py report when STUDIO_LOCAL_MATTING_E2E_JSON is set', () {
    const envName = 'STUDIO_LOCAL_MATTING_E2E_JSON';
    final path = Platform.environment[envName];
    if (path == null || path.isEmpty) {
      return;
    }
    final paths = path
        .split(RegExp(r'[;,]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    for (final item in paths) {
      final file = File(item);
      expect(file.existsSync(), isTrue, reason: 'missing report $item');
      final parsed = LocalPortraitMatteJsonParser.parseString(
        file.readAsStringSync(),
      );
      expect(parsed.schemaVersion, localPortraitMatteSchemaVersion);
      expect(parsed.available, isTrue, reason: item);
      expect(parsed.performsModelInference, isTrue, reason: item);
      expect(parsed.canClaimModelInference, isTrue, reason: item);
      expect(parsed.runnerId, isNotEmpty);
      expect(parsed.modelId, isNotEmpty);
      expect(parsed.modelLicense, isNotEmpty);
      expect(parsed.backend, isNotEmpty);
      expect(parsed.frameCount, greaterThan(0));
      expect(parsed.meanForegroundRatio, greaterThan(0));
      expect(parsed.meanForegroundRatio, lessThan(1));
      expect(parsed.featherRadius, greaterThanOrEqualTo(0));
      final again = PortraitMatteResult.fromJson(
        jsonDecode(jsonEncode(parsed.toJson())) as Map<String, dynamic>,
      );
      expect(again.toJson(), parsed.toJson());
    }
  });
}
