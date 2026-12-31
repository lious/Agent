import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

audio.AudioBuffer _sineBuf({
  required int frames,
  int sampleRate = 48000,
  bool mono = false,
}) {
  final l = List<double>.generate(
    frames,
    (i) => 0.4 * math.sin(2.0 * math.pi * 440.0 * i / sampleRate),
  );
  if (mono) {
    return audio.AudioBuffer(sampleRate: sampleRate, planes: [l]);
  }
  final r = List<double>.generate(
    frames,
    (i) => -0.25 * math.sin(2.0 * math.pi * 440.0 * i / sampleRate),
  );
  return audio.AudioBuffer.stereo(l, r, sampleRate: sampleRate);
}

void main() {
  group('T6: evaluateTimelineMix & runMixerTwoPassLufs preservePitch parity & non-48kHz', () {
    test('evaluateTimelineMix matches wsolaTimeScaleStereoPcm directly on rate != 1 clip (48kHz & 44.1kHz)', () {
      for (final sr in [48000, 44100]) {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.pcmLoader = (_) async => null;

        session.selectClip('clip-a1');
        session.rateStretchSelected(2.0);
        final clipA1 = session.clips.firstWhere((cl) => cl.id == 'clip-a1');
        expect(clipA1.rate, closeTo(2.0, 1e-6));
        final clipFrames = (clipA1.durationUs * sr / 1e6).round();
        final srcStart = (clipA1.sourceInUs * sr / 1e6).round();
        final srcWindow = (clipFrames * clipA1.rate).round();
        final buf = _sineBuf(frames: srcStart + srcWindow + 2000, sampleRate: sr);
        c.pcm['clip-a1'] = buf;

        c.set('preservePitch', true);
        final mix = c.evaluateTimelineMix()!;

        // Build direct reference via wsolaTimeScaleStereoPcm
        final interleaved = Float32List(srcWindow * 2);
        for (var i = 0; i < srcWindow; i++) {
          interleaved[i * 2] = buf.planes[0][srcStart + i];
          interleaved[i * 2 + 1] = buf.planes[1][srcStart + i];
        }
        final expected = audio.wsolaTimeScaleStereoPcm(
          source: interleaved,
          destFrames: clipFrames,
          sampleRate: sr,
        );
        final startFrame = (clipA1.startUs * sr / 1e6).round();
        for (var i = 0; i < clipFrames; i++) {
          expect(mix.planes[0][startFrame + i], closeTo(expected[i * 2], 1e-6));
          expect(mix.planes[1][startFrame + i], closeTo(expected[i * 2 + 1], 1e-6));
        }

        // Two-pass LUFS also succeeds on preservePitch mix
        c.setMixerTwoPassEnabled(true);
        c.setMixerTwoPassTarget(-16.0);
        c.runMixerTwoPassLufs();
        expect(c.mixerTwoPassBuffer, isNotNull);
        expect(c.mixerTwoPassBuffer!.sampleRate, sr);
      }
    });

    test('mono AudioBuffer duplicates planes[0] to right channel; non-bool fails with CLIP_RETIME_INVALID', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.pcmLoader = (_) async => null;

      session.selectClip('clip-a1');
      session.rateStretchSelected(2.0);
      final clipA1 = session.clips.firstWhere((cl) => cl.id == 'clip-a1');
      final srcStart = (clipA1.sourceInUs * 48000 / 1e6).round();
      final clipFrames = (clipA1.durationUs * 48000 / 1e6).round();
      final srcWindow = (clipFrames * clipA1.rate).round();
      c.pcm['clip-a1'] = _sineBuf(
        frames: srcStart + srcWindow + 2000,
        sampleRate: 48000,
        mono: true,
      );

      c.set('preservePitch', true);
      final mix = c.evaluateTimelineMix()!;
      final startFrame = (clipA1.startUs * 48000 / 1e6).round();
      expect(mix.planes[0][startFrame + 100], closeTo(mix.planes[1][startFrame + 100], 1e-6));

      // Non-bool fails closed with CLIP_RETIME_INVALID
      c.set('preservePitch', 'bad');
      expect(c.evaluateTimelineMix(), isNull);
      expect(c.timelineMixNote, contains('CLIP_RETIME_INVALID'));
    });
  });

  group('T7: Mid-playback preservePitch toggle changes prepare fingerprint & preserves identity video spec', () {
    test('extractClipRetimeByClipId keeps preservePitch-only entry while ClipRetimeSpec.isIdentity stays true', () {
      final extracted = motion.extractClipRetimeByClipId(const {
        'clip-a1': {'preservePitch': true},
      });
      expect(extracted, equals({'clip-a1': {'preservePitch': true}}));
      expect(
        motion.ClipRetimeSpec.fromProfessionalClipConfig(extracted!['clip-a1']).isIdentity,
        isTrue,
      );
      expect(motion.parseClipPreservePitch(extracted['clip-a1']), isTrue);

      final fpOff = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'clip-a1': 0.0},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0.0},
        clipRetimeFingerprint: programClipRetimeFingerprint(null),
      );
      final fpOn = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'clip-a1': 0.0},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0.0},
        clipRetimeFingerprint: programClipRetimeFingerprint(extracted),
      );
      expect(fpOn, isNot(equals(fpOff)));
    });
  });

  group('T8: Honest UI copy, legacy toggles disabled & zero overflow at 390x844 and 1280x800', () {
    for (final size in const [Size(390, 844), Size(1280, 800)]) {
      testWidgets('motion tab copy and layout at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.selectClip('clip-v1');

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    ProfessionalInspector(
                      controller: session.professional,
                      tab: '动效',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('变速保调（该片段节目音频，恒定速率）'), findsOneWidget);
        expect(
          find.text(
            '变速保调使用纯 Dart WSOLA，作用于该片段节目音频：仅恒定速率且速率不为 1 时生效，速率为 1 或定格时不改变输出；变速曲线与分段 timeMap 显式拒绝；短于 20 ms 的片段退化为线性重采样，不保证保调。默认未链接模式下，视频片段的开关不会自动作用于音轨上的独立音频片段。文档级 RateStretch 保调仍拒绝。',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('恒定速率变速保调已接入该片段节目音频（变速曲线与分段 timeMap 保调显式拒绝；'),
          findsOneWidget,
        );
        expect(
          find.textContaining('保调见下方说明。'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('motion-fx-honesty-badge')), findsOneWidget);

        final legacyRev = tester.widget<SwitchListTile>(
          find.byKey(const Key('closed-legacy-reverse-disabled')),
        );
        final legacyFrz = tester.widget<SwitchListTile>(
          find.byKey(const Key('closed-legacy-freeze-disabled')),
        );
        expect(legacyRev.onChanged, isNull);
        expect(legacyFrz.onChanged, isNull);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
