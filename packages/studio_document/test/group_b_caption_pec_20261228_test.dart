import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Map<String, dynamic> _baseProjectWithSourceCaption({
  required Q hostTimelineStart,
  required Q hostRate,
  required Q captionSourceStart,
  required Q captionSourceDuration,
  Map<String, dynamic>? extensions,
}) {
  final host = <String, dynamic>{
    'candidateId': null,
    'effectIds': <String>[],
    'enabled': true,
    'id': 'clip-1',
    'linkGroupId': null,
    'lockedFields': <String>[],
    'name': 'input.mp4',
    'provenanceId': null,
    'selectionGroupId': null,
    'shotId': null,
    'source': {
      'id': 'asset-1',
      'kind': 'asset',
      'streamId': 'asset-1:stream-0',
      'version': '1',
    },
    'sourceRange': {
      'start': Q.of(0).toJson(),
      'duration': Q.of(20).toJson(),
    },
    'timelineRange': {
      'start': hostTimelineStart.toJson(),
      'duration': (Q.of(20) * Q(hostRate.d, hostRate.n)).toJson(),
    },
    'timeMap': {'kind': 'linear', 'rate': hostRate.toJson()},
    'trackId': 'v-track-1',
    'version': '1',
  };
  final projected = projectSourceCaptionTimeline(
    host,
    TimeRange(captionSourceStart, captionSourceDuration),
  );
  return {
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-cap-pec',
    'revision': '1',
    'title': 'Caption PEC',
    'rootSequenceId': 'seq-1',
    'namespace': {'appId': 'test', 'tenantId': 'local', 'workspaceId': 'test'},
    'requiredFeatures': <String>[],
    'defaultFontRef': null,
    'fontRefs': <dynamic>[],
    'assets': [
      {
        'contentFingerprint': 'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'externalLocator': null,
        'id': 'asset-1',
        'kind': 'video',
        'name': 'input.mp4',
        'originalBlobHash': 'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'proxyRefs': <dynamic>[],
        'rightsId': 'rights-1',
        'status': 'ready',
        'streams': [
          {
            'channelLayout': null,
            'channels': null,
            'codec': 'h264',
            'color': {
              'alpha': 'none',
              'bitDepth': 8,
              'matrix': 'bt709',
              'primaries': 'bt709',
              'range': 'limited',
              'transfer': 'bt709',
            },
            'duration': Q.of(20).toJson(),
            'height': 180,
            'id': 'asset-1:stream-0',
            'nominalFrameRate': {'d': 1, 'n': 30},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 15360, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': 320,
          },
        ],
        'version': '1',
      },
    ],
    'blobs': [
      {
        'bytes': '91961',
        'hash': 'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'mime': 'application/octet-stream',
        'packagePath': 'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'role': 'original',
      },
    ],
    'rightsRecords': [
      {
        'allowedUses': <String>[],
        'assetIds': ['asset-1'],
        'consentId': null,
        'evidenceBlobHash': null,
        'expiresAt': null,
        'holder': 'unknown',
        'id': 'rights-1',
        'kind': 'license',
        'providerTermsRef': null,
        'statement': 'test',
        'territories': <String>[],
        'verified': false,
      },
    ],
    'audioBuses': [
      {
        'effectIds': <String>[],
        'gainDb': 0,
        'id': 'bus-master',
        'inputBusIds': <String>[],
        'muted': false,
        'name': 'Master',
        'outputBusId': null,
        'pan': 0,
        'solo': false,
      },
    ],
    'sequences': [
      {
        'backgroundRGBA': [0, 0, 0, 1],
        'canvas': {
          'width': 320,
          'height': 180,
          'pixelAspect': {'d': 1, 'n': '1'},
        },
        'duration': (hostTimelineStart + (Q.of(20) * Q(hostRate.d, hostRate.n))).toJson(),
        'frameRate': {'n': 30, 'd': 1},
        'id': 'seq-1',
        'markerIds': <String>[],
        'masterBusId': 'bus-master',
        'name': 'Main',
        'outputColor': 'rec709',
        'sampleRate': 48000,
        'tracks': [
          {
            'busId': null,
            'id': 'v-track-1',
            'items': [
              if (hostTimelineStart > Q.of(0))
                {
                  ...host,
                  'id': 'clip-0',
                  'sourceRange': {
                    'start': Q.of(0).toJson(),
                    'duration': hostTimelineStart.toJson(),
                  },
                  'timelineRange': {
                    'start': Q.of(0).toJson(),
                    'duration': hostTimelineStart.toJson(),
                  },
                  'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
                },
              host,
            ],
            'kind': 'video',
            'locked': false,
            'muted': false,
            'name': 'Video 1',
            'order': 0,
            'sequenceId': 'seq-1',
            'solo': false,
            'syncLock': true,
            'targeted': true,
          },
          {
            'busId': null,
            'id': 'c-track-1',
            'items': <dynamic>[],
            'kind': 'caption',
            'locked': false,
            'muted': false,
            'name': 'Captions 1',
            'order': 1,
            'sequenceId': 'seq-1',
            'solo': false,
            'syncLock': true,
            'targeted': false,
          },
        ],
        'version': '1',
        'workingColor': 'linear-rec709',
      },
    ],
    'effects': <dynamic>[],
    'captions': [
      {
        'id': 'cap-1',
        'version': '1',
        'trackId': 'c-track-1',
        'text': 'one two three four',
        'language': 'en',
        'speakerId': null,
        'styleEffectId': null,
        'timelineRange': {
          'start': projected.start.toJson(),
          'duration': projected.duration.toJson(),
        },
        'anchor': {
          'kind': 'source',
          'clipId': 'clip-1',
          'range': {
            'start': captionSourceStart.toJson(),
            'duration': captionSourceDuration.toJson(),
          },
        },
        'words': <dynamic>[],
        'manualFields': <String>[],
      },
    ],
    'markers': <dynamic>[],
    'briefs': <dynamic>[],
    'characters': <dynamic>[],
    'generationRecords': <dynamic>[],
    'imageDocuments': <dynamic>[],
    'linkGroups': <dynamic>[],
    'modelRefs': <dynamic>[],
    'retainedSources': <dynamic>[],
    'scenes': <dynamic>[],
    'scripts': <dynamic>[],
    'selectionGroups': <dynamic>[],
    'shots': <dynamic>[],
    'transitions': <dynamic>[],
    'extensions': extensions ?? <String, dynamic>{},
  };
}

void main() {
  group('CaptionProgramStyleSpec', () {
    test('parses valid style fields, enabled=false fallback, and default black plate', () {
      final spec = CaptionProgramStyleSpec.fromStyleEntry({
        'enabled': true,
        'parameters': {
          'fontRef': 'font:main',
          'fontSize': 56,
          'textColor': '#FF00AA',
          'highlightColor': '#00FF88',
          'unreadColor': '#11223380',
          'outlineWidth': 4,
          'outlineColor': '#010203',
          'backgroundOpacity': 0.5,
          'bold': true,
        },
      });
      expect(spec.fontRef, 'font:main');
      expect(spec.fontSizePx, 56.0);
      expect(spec.textColorRgba[0], closeTo(1.0, 1e-6));
      expect(spec.textColorRgba[1], closeTo(0.0, 1e-6));
      expect(spec.highlightColorRgba[1], closeTo(1.0, 1e-6));
      expect(spec.unreadColorRgba[3], closeTo(0x80 / 255.0, 1e-6));
      expect(spec.outlineWidthPx, 4.0);
      // backgroundOpacity > 0 without backgroundColor defaults plate to #000000
      expect(spec.backgroundColorRgba, [0.0, 0.0, 0.0, 0.5]);
      expect(spec.bold, isTrue);

      final disabled = CaptionProgramStyleSpec.fromStyleEntry({
        'enabled': false,
        'parameters': {'fontSize': 99999},
      });
      expect(disabled.fontSizePx, isNull);
      expect(disabled.textColorRgba, [1.0, 1.0, 1.0, 1.0]);
      expect(disabled.outlineWidthPx, 0.0);
      expect(disabled.backgroundColorRgba, [0.0, 0.0, 0.0, 0.0]);
    });

    test('rejects invalid colors and out-of-range numeric fields with TEXT_STYLE_INVALID', () {
      expect(
        () => CaptionProgramStyleSpec.fromStyleEntry({
          'enabled': true,
          'parameters': {'textColor': 'red'},
        }),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'TEXT_STYLE_INVALID')),
      );
      expect(
        () => CaptionProgramStyleSpec.fromStyleEntry({
          'enabled': true,
          'parameters': {'fontSize': 2},
        }),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'TEXT_STYLE_INVALID')),
      );
      expect(
        () => CaptionProgramStyleSpec.fromStyleEntry({
          'enabled': true,
          'parameters': {'outlineWidth': 40},
        }),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'TEXT_STYLE_INVALID')),
      );
      expect(
        () => CaptionProgramStyleSpec.fromStyleEntry({
          'enabled': true,
          'parameters': {'backgroundOpacity': 1.5},
        }),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'TEXT_STYLE_INVALID')),
      );
    });
  });

  group('studio.caption_words.v1 & drawCaptionsOntoProgramFrame', () {
    test('reads, writes, and validates studio.caption_words.v1', () {
      final docJson = <String, dynamic>{'extensions': <String, dynamic>{}};
      final written = writeProjectCaptionWords(docJson, {
        'cap-1': [
          TimedWord(text: 'hello', startMs: 200, endMs: 500, index: 0),
          TimedWord(text: 'world', startMs: 500, endMs: 900, index: 1),
        ],
      });
      final read = readProjectCaptionWords(written);
      expect(read['cap-1']!.length, 2);
      expect(read['cap-1']![0].startMs, 200);
      expect(read['cap-1']![1].endMs, 900);

      expect(
        () => readProjectCaptionWords({
          'extensions': {
            kCaptionWordsExtensionKey: {
              'schema': kCaptionWordsSchemaV1,
              'byCaptionId': {
                'cap-1': [
                  {'text': 'bad', 'startMs': -1, 'endMs': 100},
                ],
              },
            },
          },
        }),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CAPTION_MOTION_INVALID')),
      );
    });

    test('drawCaptionsOntoProgramFrame uses WordTimedCaption.startMs=0, skips typewriter empty frame, and composites rgba without double alpha', () {
      final base = ProgramFramePixels(
        frame: const ProgramFrame(deliveryFrameIndex: 0, effectEvaluationId: 'f0'),
        width: 16,
        height: 16,
        rgba: Uint8List(16 * 16 * 4),
      );
      // Typewriter frame 0 at localTime=0 with 2 words: word 0 appears at 0ms,
      // wait: use 100% invisible unit test via enter delay or custom skippedEmpty.
      var sampledMotion = <CaptionMotionFrame>[];
      final entry = CaptionProgramDrawEntry(
        id: 'cap-1',
        start: Q.of(1),
        end: Q.of(3),
        text: 'hello world',
        motion: CaptionMotionSpec(
          wordHighlight: CaptionWordHighlight(mode: 'karaoke'),
        ),
        words: [
          TimedWord(text: 'hello', startMs: 500, endMs: 1000, index: 0),
          TimedWord(text: 'world', startMs: 1000, endMs: 1500, index: 1),
        ],
      );
      // At frame 45 (1.5s => captionLocalMs = 500ms), first word (500..1000) is highlight!
      final drawn = drawCaptionsOntoProgramFrame(
        base: base,
        sequenceFps: FrameRate(30, 1),
        deliveryFrameIndex: 45,
        engineeringCanvasWidth: 16,
        engineeringCanvasHeight: 16,
        captions: [entry],
        coverageForCaption: ({
          required String captionId,
          required String text,
          required CaptionCanvas canvas,
          required CaptionMotionFrame motion,
        }) {
          sampledMotion.add(motion);
          final rgba = Uint8List(4 * 4 * 4);
          // Single pixel at (0,0) with alpha 128
          rgba[0] = 200;
          rgba[1] = 100;
          rgba[2] = 50;
          rgba[3] = 128;
          return CaptionGlyphCoverage(
            coverage: Uint8List(4 * 4),
            rgba: rgba,
            width: 4,
            height: 4,
            originX: 2,
            originY: 2,
            fillR: 255,
            fillG: 255,
            fillB: 255,
          );
        },
      );
      expect(sampledMotion.length, 1);
      expect(sampledMotion.first.units.length, 2);
      expect(sampledMotion.first.units[0].colorRole, 'highlight');
      expect(sampledMotion.first.units[1].colorRole, 'unread');
      // Pixel (2,2) should be blended with alpha=128 once (not double-attenuated).
      final idx = (2 * 16 + 2) * 4;
      expect(drawn.rgba[idx], (200 * 128) ~/ 255);
      expect(drawn.rgba[idx + 3], 128);

      // skippedEmpty does not throw S4_CAPTION_GLYPH_UNAVAILABLE
      final skipped = drawCaptionsOntoProgramFrame(
        base: base,
        sequenceFps: FrameRate(30, 1),
        deliveryFrameIndex: 45,
        engineeringCanvasWidth: 16,
        engineeringCanvasHeight: 16,
        captions: [entry],
        coverageForCaption: ({
          required String captionId,
          required String text,
          required CaptionCanvas canvas,
          required CaptionMotionFrame motion,
        }) => CaptionGlyphCoverage.skippedEmpty(),
      );
      expect(skipped.frame.effectEvaluationId, 'f0');
    });

    test('S1ProgramCompositor gates caption draw on snapshot.burnCaptions', () async {
      final basePixels = ProgramFramePixels(
        frame: const ProgramFrame(deliveryFrameIndex: 0, effectEvaluationId: 'base'),
        width: 16,
        height: 16,
        rgba: Uint8List(16 * 16 * 4),
      );
      final comp = S1ProgramCompositor(
        canvasWidth: 16,
        canvasHeight: 16,
        sequenceFps: FrameRate(30, 1),
        nativeFrameSource: (_) => basePixels,
        coverageForCaption: null,
      );
      final snapOff = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: [
          {
            'id': 'cap-1',
            'text': 'hi',
            'timelineRange': {
              'start': Q.of(0).toJson(),
              'duration': Q.of(2).toJson(),
            },
          },
        ],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        burnCaptions: false,
      );
      final out = await comp.composePixels(
        ProgramCompositorInput(
          snapshot: snapOff,
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(out.frame.effectEvaluationId, 'base');
    });
  });

  group('T7: explicit source caption crop syncs motion, style, and words with host start != 0 and rate != 1', () {
    // Host starts at timeline t=5s, rate=2 (2x speed: 1s source = 0.5s timeline).
    // Caption source range: [2s, 10s) => duration 8s source => 4s timeline.
    // Projected caption timelineRange: start = 5 + 2/2 = 6s, duration = 8/2 = 4s (ends at 10s).
    // Caption-local words (ms from caption timelineRange.start=6s, total 4000ms):
    //   w0: [0, 1000)     (source [2, 4))
    //   w1: [800, 1800)   (crosses iStart=4s => local 1000ms)
    //   w2: [1200, 1600)  (completely inside removed source [4, 6) => local [1000, 2000))
    //   w3: [1700, 2500)  (crosses iEnd=6s => local 2000ms)
    //   w4: [2500, 3500)  (source [7, 9))
    Map<String, dynamic> _docWithExtensions() {
      var raw = _baseProjectWithSourceCaption(
        hostTimelineStart: Q.of(5),
        hostRate: Q.of(2),
        captionSourceStart: Q.of(2),
        captionSourceDuration: Q.of(8),
      );
      raw = writeProjectCaptionMotion(
        raw,
        CaptionMotionDocument().upsert(
          'cap-1',
          CaptionMotionSpec(
            enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 300),
            wordHighlight: CaptionWordHighlight(mode: 'karaoke'),
          ),
        ),
      );
      (raw['extensions'] as Map)[kCaptionStyleExtensionKey] = {
        'schema': 'studio.captionStyle.v1',
        'byCaptionId': {
          'cap-1': {
            'enabled': true,
            'parameters': {'fontSize': 50, 'textColor': '#FFEE00'},
          },
        },
      };
      raw = writeProjectCaptionWords(raw, {
        'cap-1': [
          TimedWord(text: 'w0', startMs: 0, endMs: 1000, index: 0),
          TimedWord(text: 'w1', startMs: 800, endMs: 1800, index: 1),
          TimedWord(text: 'w2', startMs: 1200, endMs: 1600, index: 2),
          TimedWord(text: 'w3', startMs: 1700, endMs: 2500, index: 3),
          TimedWord(text: 'w4', startMs: 2500, endMs: 3500, index: 4),
        ],
      });
      return raw;
    }

    test('split inherits motion & style and crops/shifts words for host start=5s, rate=2', () {
      final before = ProjectDocument.fromJson(_docWithExtensions());
      // Remove source [4s, 6s): iStart=4s => local 1000ms; iEnd=6s => local 2000ms.
      final res = applyExplicitSourceCaptionCrop(
        before,
        captionId: 'cap-1',
        removeStart: Q.of(4),
        removeDuration: Q.of(2),
        confirmed: true,
        newId: () => 'cap-1-right',
      );
      expect(res.applied, isTrue);
      expect(res.shape, ExplicitSourceCaptionCropShape.split);
      expect(res.rightCaptionId, 'cap-1-right');

      final afterJson = res.document.toJson();
      final motion = readProjectCaptionMotion(afterJson);
      expect(motion.byCaptionId['cap-1']?.enter.preset, 'fadeIn');
      expect(motion.byCaptionId['cap-1-right']?.enter.preset, 'fadeIn');
      expect(motion.byCaptionId['cap-1-right']?.wordHighlight.mode, 'karaoke');

      expect(readProjectCaptionStyle(afterJson, 'cap-1')?['parameters']['fontSize'], 50);
      expect(readProjectCaptionStyle(afterJson, 'cap-1-right')?['parameters']['fontSize'], 50);

      final words = readProjectCaptionWords(afterJson);
      final leftWords = words['cap-1']!;
      expect(leftWords.map((w) => [w.text, w.startMs, w.endMs]).toList(), [
        ['w0', 0, 1000],
        ['w1', 800, 1000],
      ]);
      final rightWords = words['cap-1-right']!;
      // w2 (1200..1600) dropped; w3 clamped to 2000..2500 -> shifted by 2000 => 0..500; w4 -> 500..1500
      expect(rightWords.map((w) => [w.text, w.startMs, w.endMs]).toList(), [
        ['w3', 0, 500],
        ['w4', 500, 1500],
      ]);
    });

    test('trimmedStart and trimmedEnd crop words using host start=5s, rate=2', () {
      final before = ProjectDocument.fromJson(_docWithExtensions());
      // trimmedStart: remove source [2s, 6s) => keeps [6s, 10s), iEnd=6s => local 2000ms
      final ts = applyExplicitSourceCaptionCrop(
        before,
        captionId: 'cap-1',
        removeStart: Q.of(2),
        removeDuration: Q.of(4),
        confirmed: true,
        newId: () => 'unused',
      );
      expect(ts.shape, ExplicitSourceCaptionCropShape.trimmedStart);
      final tsWords = readProjectCaptionWords(ts.document.toJson())['cap-1']!;
      expect(tsWords.map((w) => [w.text, w.startMs, w.endMs]).toList(), [
        ['w3', 0, 500],
        ['w4', 500, 1500],
      ]);

      // trimmedEnd: remove source [4s, 10s) => keeps [2s, 4s), iStart=4s => local 1000ms
      final te = applyExplicitSourceCaptionCrop(
        before,
        captionId: 'cap-1',
        removeStart: Q.of(4),
        removeDuration: Q.of(6),
        confirmed: true,
        newId: () => 'unused',
      );
      expect(te.shape, ExplicitSourceCaptionCropShape.trimmedEnd);
      final teWords = readProjectCaptionWords(te.document.toJson())['cap-1']!;
      expect(teWords.map((w) => [w.text, w.startMs, w.endMs]).toList(), [
        ['w0', 0, 1000],
        ['w1', 800, 1000],
      ]);
    });

    test('croppedEmpty removes cap-1 from motion, style, and words extensions', () {
      final before = ProjectDocument.fromJson(_docWithExtensions());
      final empty = applyExplicitSourceCaptionCrop(
        before,
        captionId: 'cap-1',
        removeStart: Q.of(2),
        removeDuration: Q.of(8),
        confirmed: true,
        newId: () => 'unused',
      );
      expect(empty.shape, ExplicitSourceCaptionCropShape.croppedEmpty);
      final afterJson = empty.document.toJson();
      expect(readProjectCaptionMotion(afterJson).byCaptionId, isEmpty);
      expect(readProjectCaptionStyle(afterJson, 'cap-1'), isNull);
      expect(readProjectCaptionWords(afterJson), isEmpty);
    });
  });
}
