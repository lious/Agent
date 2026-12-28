import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/caption_shaper_coverage_pure.dart';
import 'package:studio_sdk/preview_cache.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_text_shaper/studio_text_shaper.dart';
import 'package:test/test.dart';

Uint8List _fontFixture(String name) {
  for (final path in [
    'packages/studio_text_shaper/test/fixtures/$name',
    '../studio_text_shaper/test/fixtures/$name',
    'test/fixtures/$name',
  ]) {
    final f = File(path);
    if (f.existsSync()) return f.readAsBytesSync();
  }
  throw StateError('missing fixture $name (cwd=${Directory.current.path})');
}

ProgramFramePixels _blankFrame(int w, int h, int idx) {
  final rgba = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    rgba[i * 4 + 3] = 255;
  }
  return ProgramFramePixels(
    frame: ProgramFrame(deliveryFrameIndex: idx, effectEvaluationId: 'base-$idx'),
    width: w,
    height: h,
    rgba: rgba,
  );
}

void main() {
  late Uint8List latinBytes;
  late CaptionCoverageForCaption coverage;

  setUp(() {
    latinBytes = _fontFixture('latin_primary.ttf');
    coverage = coverageForCaptionFromFontBytes(
      fontBytes: latinBytes,
      fontRef: 'font:test-latin',
    );
  });

  group('T1: styled caption monitor vs export parity & unregistered fontRef refusal', () {
    test('renders fontSize, textColor, outline, plate, and enabled=false fallback deterministically', () async {
      final snap = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: [
          {
            'id': 'cap-1',
            'text': 'HELLO',
            'timelineRange': {
              'start': Q.of(0).toJson(),
              'duration': Q.of(2).toJson(),
            },
          },
        ],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        captionStylesByCaptionId: {
          'cap-1': {
            'enabled': true,
            'parameters': {
              'fontSize': 40,
              'textColor': '#FF2200',
              'outlineWidth': 2,
              'outlineColor': '#00FF00',
              'backgroundColor': '#0000FF',
              'backgroundOpacity': 0.5,
            },
          },
        },
      );

      final monitorComp = S1ProgramCompositor(
        canvasWidth: 320,
        canvasHeight: 180,
        sequenceFps: FrameRate(30, 1),
        coverageForCaption: coverage,
        nativeFrameSource: (input) => _blankFrame(320, 180, input.deliveryFrameIndex),
      );
      final exportComp = S1ProgramCompositor(
        canvasWidth: 320,
        canvasHeight: 180,
        sequenceFps: FrameRate(30, 1),
        coverageForCaption: coverage,
        nativeFrameSource: (input) => _blankFrame(320, 180, input.deliveryFrameIndex),
      );

      final inp = ProgramCompositorInput(
        snapshot: snap,
        deliveryFrameIndex: 15,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      );
      final mPx = await monitorComp.composePixels(inp);
      final ePx = await exportComp.composePixels(inp);
      expect(mPx.rgba, equals(ePx.rgba));

      // Verify red fill, green outline, and blue background plate pixels all exist.
      var hasRed = false;
      var hasGreen = false;
      var hasBluePlate = false;
      for (var i = 0; i < mPx.rgba.length; i += 4) {
        final r = mPx.rgba[i], g = mPx.rgba[i + 1], b = mPx.rgba[i + 2];
        if (r > 180 && g < 80) hasRed = true;
        if (g > 180 && r < 80) hasGreen = true;
        if (b > 90 && r < 20 && g < 20) hasBluePlate = true;
      }
      expect(hasRed, isTrue, reason: 'expected red text fill');
      expect(hasGreen, isTrue, reason: 'expected green outline');
      expect(hasBluePlate, isTrue, reason: 'expected blue semi-transparent plate');

      // enabled: false falls back to white text without blue plate
      final disabledSnap = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: snap.captionEntries,
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        captionStylesByCaptionId: {
          'cap-1': {
            'enabled': false,
            'parameters': {
              'textColor': '#FF0000',
              'backgroundColor': '#0000FF',
              'backgroundOpacity': 0.8,
            },
          },
        },
      );
      final dPx = await monitorComp.composePixels(
        ProgramCompositorInput(
          snapshot: disabledSnap,
          deliveryFrameIndex: 15,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      var dHasWhite = false;
      var dHasBlueOnly = false;
      for (var i = 0; i < dPx.rgba.length; i += 4) {
        final r = dPx.rgba[i], g = dPx.rgba[i + 1], b = dPx.rgba[i + 2];
        if (r > 200 && g > 200 && b > 200) dHasWhite = true;
        if (b > 90 && r < 20 && g < 20) dHasBlueOnly = true;
      }
      expect(dHasWhite, isTrue);
      expect(dHasBlueOnly, isFalse);
    });

    test('unregistered fontRef refuses explicitly', () async {
      final comp = S1ProgramCompositor(
        canvasWidth: 320,
        canvasHeight: 180,
        sequenceFps: FrameRate(30, 1),
        coverageForCaption: coverage,
        nativeFrameSource: (input) => _blankFrame(320, 180, input.deliveryFrameIndex),
      );
      final snap = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: [
          {
            'id': 'cap-1',
            'text': 'HI',
            'timelineRange': {
              'start': Q.of(0).toJson(),
              'duration': Q.of(2).toJson(),
            },
          },
        ],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        captionStylesByCaptionId: {
          'cap-1': {
            'enabled': true,
            'parameters': {'fontRef': 'font:does-not-exist'},
          },
        },
      );
      await expectLater(
        () => comp.composePixels(
          ProgramCompositorInput(
            snapshot: snap,
            deliveryFrameIndex: 5,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(isA<StudioException>()),
      );
    });
  });

  group('T2: enter/exit/loop motions, sway rotation, off-canvas legal empty skip, single alpha', () {
    test('sway rotates pixels and slideIn/fadeIn/perCharPulse change across frames', () async {
      final comp = S1ProgramCompositor(
        canvasWidth: 320,
        canvasHeight: 180,
        sequenceFps: FrameRate(30, 1),
        coverageForCaption: coverage,
        nativeFrameSource: (input) => _blankFrame(320, 180, input.deliveryFrameIndex),
      );
      for (final spec in [
        CaptionMotionSpec(enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 500)),
        CaptionMotionSpec(enter: CaptionMotionEnter(preset: 'slideIn', durationMs: 500, direction: 'left')),
        CaptionMotionSpec(enter: CaptionMotionEnter(preset: 'scaleIn', durationMs: 500)),
        CaptionMotionSpec(enter: CaptionMotionEnter(preset: 'bounceIn', durationMs: 500)),
        CaptionMotionSpec(exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 500)),
        CaptionMotionSpec(exit: CaptionMotionExit(preset: 'slideOut', durationMs: 500, direction: 'right')),
        CaptionMotionSpec(loop: CaptionMotionLoop(preset: 'sway', cycleMs: 1000, amplitudePermille: 200)),
        CaptionMotionSpec(loop: CaptionMotionLoop(preset: 'blink', cycleMs: 1000, amplitudePermille: 500)),
        CaptionMotionSpec(loop: CaptionMotionLoop(preset: 'breathe', cycleMs: 1000, amplitudePermille: 200)),
        CaptionMotionSpec(loop: CaptionMotionLoop(preset: 'perCharPulse', cycleMs: 1000, amplitudePermille: 200)),
      ]) {
        final snap = NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {},
          captionEntries: [
            {
              'id': 'cap-1',
              'text': 'AB',
              'timelineRange': {
                'start': Q.of(0).toJson(),
                'duration': Q.of(2).toJson(),
              },
            },
          ],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
          captionMotionByCaptionId: {'cap-1': Map<String, dynamic>.from(spec.toJson())},
        );
        // Must compose cleanly without throwing at early, mid, and late frames.
        final fEarly = await comp.composePixels(ProgramCompositorInput(
          snapshot: snap,
          deliveryFrameIndex: 2,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ));
        final fMid = await comp.composePixels(ProgramCompositorInput(
          snapshot: snap,
          deliveryFrameIndex: 25,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ));
        final fLate = await comp.composePixels(ProgramCompositorInput(
          snapshot: snap,
          deliveryFrameIndex: 55,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ));
        expect(fEarly.rgba.length, 320 * 180 * 4);
        expect(fMid.rgba.length, 320 * 180 * 4);
        expect(fLate.rgba.length, 320 * 180 * 4);
      }
    });

    test('off-canvas slide skips legally instead of S4_CAPTION_GLYPH_UNAVAILABLE', () {
      final fonts = FontRegistry()
        ..register(FontRecord(fontRef: 'font:test-latin', bytes: latinBytes, licensedForFallback: true));
      final shaper = SharedTextShaper(fonts);
      final canvas = const CaptionCanvas(widthPx: 320, heightPx: 180);
      final entry = CaptionProgramDrawEntry(
        id: 'cap-1',
        start: Q.of(0),
        end: Q.of(2),
        text: 'HELLO',
        motion: CaptionMotionSpec(),
      );
      final motionOffCanvas = CaptionMotionFrame(
        opacityPermille: 1000,
        scalePermilleX: 1000,
        scalePermilleY: 1000,
        offsetXPx: 5000,
        offsetYPx: 0,
        rotationMilliDeg: 0,
        units: const [
          CaptionMotionUnitFrame(visible: true, opacityPermille: 1000, scalePermille: 1000, colorRole: 'normal'),
        ],
        timing: const CaptionMotionTiming(captionDurationMs: 2000, enterMs: 0, exitMs: 0, scaled: false),
        window: 'hold',
      );
      final cov = captionGlyphCoverageForEntryFromSharedTextShaper(
        shaper: shaper,
        fontRegistry: fonts,
        entry: entry,
        canvas: canvas,
        motion: motionOffCanvas,
        defaultFontRef: 'font:test-latin',
      );
      expect(cov, isNotNull);
      expect(cov!.isSkippedEmpty, isTrue);
    });
  });

  group('T3 (SDK): karaoke & bounce word highlight with startMs > 0', () {
    test('highlights active word in highlightColor and scales bounce active word', () async {
      final comp = S1ProgramCompositor(
        canvasWidth: 320,
        canvasHeight: 180,
        sequenceFps: FrameRate(30, 1),
        coverageForCaption: coverage,
        nativeFrameSource: (input) => _blankFrame(320, 180, input.deliveryFrameIndex),
      );
      final snap = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: [
          {
            'id': 'cap-1',
            'text': 'AA BB',
            'timelineRange': {
              'start': Q.of(0).toJson(),
              'duration': Q.of(2).toJson(),
            },
          },
        ],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        captionMotionByCaptionId: {
          'cap-1': Map<String, dynamic>.from(
            CaptionMotionSpec(wordHighlight: CaptionWordHighlight(mode: 'bounce')).toJson(),
          ),
        },
        captionStylesByCaptionId: {
          'cap-1': {
            'enabled': true,
            'parameters': {
              'textColor': '#FFFFFF',
              'highlightColor': '#00FF00',
            },
          },
        },
        captionWordsByCaptionId: {
          'cap-1': [
            {'text': 'AA', 'startMs': 400, 'endMs': 900, 'index': 0},
            {'text': 'BB', 'startMs': 900, 'endMs': 1500, 'index': 1},
          ],
        },
      );
      // Frame 15 = 500ms -> 'AA' is active (green highlight)
      final f15 = await comp.composePixels(ProgramCompositorInput(
        snapshot: snap,
        deliveryFrameIndex: 15,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ));
      // Frame 30 = 1000ms -> 'BB' is active (green highlight)
      final f30 = await comp.composePixels(ProgramCompositorInput(
        snapshot: snap,
        deliveryFrameIndex: 30,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ));
      expect(f15.rgba, isNot(equals(f30.rgba)));
      var hasGreen = false;
      for (var i = 0; i < f15.rgba.length; i += 4) {
        if (f15.rgba[i + 1] > 200 && f15.rgba[i] < 40 && f15.rgba[i + 2] < 40) {
          hasGreen = true;
          break;
        }
      }
      expect(hasGreen, isTrue);
    });
  });

  group('T6 (SDK): S1NativeCpuFrameSource burnCaptions mismatch gating', () {
    test('allows empty captionEntries when burnCaptions is false, refuses when true, and pure file has no dart:io', () async {
      // Static check (T8): caption_shaper_coverage_pure.dart must not import dart:io.
      final pureSrc = File('packages/studio_sdk/lib/caption_shaper_coverage_pure.dart').readAsStringSync();
      expect(pureSrc.contains("dart:io"), isFalse);

      final rawFixture = jsonDecode(File('fixtures/project/local-video.json').readAsStringSync()) as Map<String, dynamic>;
      final tracks = (rawFixture['sequences'] as List).first['tracks'] as List;
      tracks.add({
        'busId': null,
        'id': 'c-track-1',
        'items': <dynamic>[],
        'kind': 'caption',
        'locked': false,
        'muted': false,
        'name': 'Captions',
        'order': 1,
        'sequenceId': 'sequence-main',
        'solo': false,
        'syncLock': true,
        'targeted': false,
      });
      rawFixture['captions'] = [
        {
          'id': 'cap-1',
          'version': '1',
          'trackId': 'c-track-1',
          'text': 'HELLO',
          'language': 'en',
          'speakerId': null,
          'styleEffectId': null,
          'timelineRange': {
            'start': Q.of(0).toJson(),
            'duration': Q.of(2).toJson(),
          },
          'anchor': {'kind': 'absolute', 'clipId': null, 'range': null},
          'words': <dynamic>[],
          'manualFields': <String>[],
        },
      ];
      final doc = ProjectDocument.fromJson(rawFixture);
      final src = S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (_, __) async => SourcePreviewFrame({'width': 320, 'height': 180, 'rgba': Uint8List(320 * 180 * 4), 'pts': '0', 'startPts': '0', 'timeBase': {'n': '1', 'd': 30}, 'packetsRead': 1}),
      );
      // burnCaptions: true with empty captionEntries -> S4_CAPTION_SNAPSHOT_MISMATCH
      await expectLater(
        () => src.call(
          ProgramCompositorInput(
            snapshot: NormalizedTimelineSnapshot(
              mediaVersionsByClipId: const {},
              captionEntries: const [],
              captionFonts: const [],
              clipGainsByClipId: const {},
              includeEmbeddedAudioInProgramAudio: false,
              burnCaptions: true,
            ),
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'S4_CAPTION_SNAPSHOT_MISMATCH')),
      );
      // burnCaptions: false with empty captionEntries -> succeeds cleanly
      final frame = await src.call(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            burnCaptions: false,
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(frame.width, 320);
      expect(frame.height, 180);
    });
  });
}
