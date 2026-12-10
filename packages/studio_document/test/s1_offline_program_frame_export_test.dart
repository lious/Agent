import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'dart:typed_data';

import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/s1_offline_program_frame_export.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:test/test.dart';

void main() {
  test('encodeS1ProgramFrameSequence encodes OfflineRenderOutlet composePixels frames',
      () async {
    final compositor = S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) {
        final rgba = Uint8List(16 * 8 * 4);
        for (var i = 0; i < 16 * 8; i++) {
          final o = i * 4;
          rgba[o] = 200;
          rgba[o + 1] = 20;
          rgba[o + 2] = 20;
          rgba[o + 3] = 255;
        }
        return ProgramFramePixels(
          frame: ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'stub-${input.deliveryFrameIndex}',
          ),
          width: 16,
          height: 8,
          rgba: rgba,
        );
      },
    );
    final root = Directory.systemTemp.createTempSync('s1-offline-encode-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final out = '${root.path}/program.mp4';
    final result = await encodeS1ProgramFrameSequence(
      compositor: compositor,
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {'c1': 'rev-a'},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
      ),
      frameCount: 3,
      outputPath: out,
      fpsNum: 30,
      fpsDen: 1,
    );
    expect(File(out).existsSync(), isTrue);
    expect(result['frameCount'], 3);
    expect(result['width'], 16);
    expect(result['height'], 8);
    expect(
      result['encoderNote'],
      contains('OfflineRenderOutlet'),
    );
  });

  test('encodeS1ProgramFrameSequence refuses without native frame source', () async {
    final compositor = S1ProgramCompositor(canvasWidth: 8, canvasHeight: 4);
    await expectLater(
      encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        ),
        frameCount: 1,
        outputPath: '/tmp/unused-s1.mp4',
        fpsNum: 30,
        fpsDen: 1,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S1_NATIVE_COMPOSE_UNAVAILABLE',
        ),
      ),
    );
  });

  test('encodeS1ProgramFrameSequence reports silent program audio when preview cannot play',
      () async {
    final compositor = S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) {
        final rgba = Uint8List(16 * 8 * 4);
        for (var i = 0; i < 16 * 8; i++) {
          final o = i * 4;
          rgba[o] = 10;
          rgba[o + 1] = 20;
          rgba[o + 2] = 30;
          rgba[o + 3] = 255;
        }
        return ProgramFramePixels(
          frame: ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'stub-${input.deliveryFrameIndex}',
          ),
          width: 16,
          height: 8,
          rgba: rgba,
        );
      },
    );
    final root = Directory.systemTemp.createTempSync('s1-offline-silent-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final plan = planProductShellProgramAudio(
      includeEmbeddedAudioInProgramAudio: false,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
      previewCanPlayProgramAudio: false,
    );
    final result = await encodeS1ProgramFrameSequence(
      compositor: compositor,
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {'c1': 'rev-a'},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
      ),
      frameCount: 2,
      outputPath: '${root.path}/silent.mp4',
      fpsNum: 30,
      fpsDen: 1,
      programAudioPlan: plan,
    );
    expect(result['programAudioMuxed'], isFalse);
    expect(result['previewCanPlayProgramAudio'], isFalse);
    expect(result['programAudioGap'], contains('prepareAudio'));
  });

  test('encodeS1ProgramFrameSequence refuses export-only program audio PCM', () async {
    final compositor = S1ProgramCompositor(
      canvasWidth: 8,
      canvasHeight: 4,
      nativeFrameSource: (input) {
        return ProgramFramePixels(
          frame: ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'x',
          ),
          width: 8,
          height: 4,
          rgba: Uint8List(8 * 4 * 4),
        );
      },
    );
    final plan = planProductShellProgramAudio(
      includeEmbeddedAudioInProgramAudio: false,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
      previewCanPlayProgramAudio: false,
    );
    await expectLater(
      encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        ),
        frameCount: 1,
        outputPath: '/tmp/unused-s1-mux.mp4',
        fpsNum: 30,
        fpsDen: 1,
        programAudioPlan: plan,
        programAudioPcmPath: '/tmp/fake-program.f32',
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'PRODUCT_SHELL_PROGRAM_AUDIO_PREVIEW_UNAVAILABLE',
        ),
      ),
    );
  });


  test('encodeS1ProgramFrameSequence muxes shared prepareAudio PCM when preview can play',
      () async {
    final compositor = S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) {
        final rgba = Uint8List(16 * 8 * 4);
        for (var i = 0; i < rgba.length; i++) {
          rgba[i] = 40;
        }
        return ProgramFramePixels(
          frame: ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'mux-${input.deliveryFrameIndex}',
          ),
          width: 16,
          height: 8,
          rgba: rgba,
        );
      },
    );
    final root = Directory.systemTemp.createTempSync('s1-offline-mux-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    // 2 frames @ 30fps ≈ 1/15s; provide matching stereo f32 silence.
    final sampleCount = 48000 ~/ 15;
    final pcm = Float32List(sampleCount * 2);
    final pcmFile = File('${root.path}/mix.f32');
    pcmFile.writeAsBytesSync(
      pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes),
    );
    final plan = planProductShellProgramAudio(
      includeEmbeddedAudioInProgramAudio: false,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
      previewCanPlayProgramAudio: true,
    );
    final result = await encodeS1ProgramFrameSequence(
      compositor: compositor,
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {'c1': 'rev-a'},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
      ),
      frameCount: 2,
      outputPath: '${root.path}/with-audio.mp4',
      fpsNum: 30,
      fpsDen: 1,
      programAudioPlan: plan,
      programAudioPcmPath: pcmFile.path,
      programAudioSampleCount: sampleCount,
    );
    expect(result['programAudioMuxed'], isTrue);
    expect(File('${root.path}/with-audio.mp4').existsSync(), isTrue);
    expect(result['encoderNote'], contains('prepareAudio'));
  });

}
