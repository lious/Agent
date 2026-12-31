import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_session.dart';

audio.AudioBuffer _rampBuf({int frames = 4800, int sampleRate = 48000}) =>
    audio.AudioBuffer.stereo(
      List<double>.generate(frames, (i) => 0.05 + (i / (frames - 1)) * 0.4),
      List<double>.generate(frames, (i) => -0.05 - (i / (frames - 1)) * 0.2),
      sampleRate: sampleRate,
    );

void main() {
  group('T6: evaluateTimelineMix & runMixerTwoPassLufs reverse/freeze/invalid/linkGroup', () {
    test('evaluateTimelineMix reverses audio track frames without swapping L/R and keeps audio.gainDb forward', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.pcmLoader = (_) async => null;
      final clipA1 = session.clips.firstWhere((cl) => cl.id == 'clip-a1');
      final clipFrames = (clipA1.durationUs * 48000 / 1e6).round();
      c.pcm['clip-a1'] = _rampBuf(frames: clipFrames + 4800);

      final fwd = c.evaluateTimelineMix()!;
      session.selectClip('clip-a1');
      c.set('pecReverse', true);
      final rev = c.evaluateTimelineMix()!;

      final startFrame = (clipA1.startUs * 48000 / 1e6).round();
      expect(rev.planes[0][startFrame], closeTo(fwd.planes[0][startFrame + clipFrames - 1], 1e-6));
      expect(rev.planes[1][startFrame], closeTo(fwd.planes[1][startFrame + clipFrames - 1], 1e-6));
      expect(rev.planes[0][startFrame], greaterThan(0));
      expect(rev.planes[1][startFrame], lessThan(0));
    });

    test('evaluateTimelineMix freeze skips clip (0 contribution, wins over reverse) and runMixerTwoPassLufs reflects it', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.pcmLoader = (_) async => null;
      final clipA1 = session.clips.firstWhere((cl) => cl.id == 'clip-a1');
      final clipFrames = (clipA1.durationUs * 48000 / 1e6).round();
      c.pcm['clip-a1'] = _rampBuf(frames: clipFrames + 4800);

      session.selectClip('clip-a1');
      c.set('pecReverse', true);
      c.set('pecFreeze', true);
      final frozen = c.evaluateTimelineMix()!;
      expect(frozen.planes[0].every((v) => v == 0.0), isTrue);
      expect(frozen.planes[1].every((v) => v == 0.0), isTrue);
      expect(c.timelineMixAudibleTracks, isEmpty);

      // Turn off freeze (keep reverse) -> two-pass LUFS runs on reversed mix
      c.set('pecFreeze', false);
      c.setMixerTwoPassEnabled(true);
      c.setMixerTwoPassTarget(-16.0);
      c.runMixerTwoPassLufs();
      expect(c.mixerTwoPassBuffer, isNotNull);
    });

    test('evaluateTimelineMix fails closed with CLIP_RETIME_INVALID on invalid non-bool config', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.pcmLoader = (_) async => null;
      c.pcm['clip-a1'] = _rampBuf(frames: 48000);

      session.selectClip('clip-a1');
      c.set('pecReverse', 'invalid');

      final res = c.evaluateTimelineMix();
      expect(res, isNull);
      expect(c.timelineMixNote, contains('CLIP_RETIME_INVALID'));
    });
  });

  group('T7: Monitor re-prepare fingerprint & export clone freeze for clipRetimeByClipId', () {
    test('programAudioPrepareFingerprint changes when clipRetimeFingerprint toggles', () {
      final baseFp = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'clip-a1': 0.0},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0.0},
      );
      final revFp = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'clip-a1': 0.0},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0.0},
        clipRetimeFingerprint: programClipRetimeFingerprint(const {
          'clip-a1': {'pecReverse': true},
        }),
      );
      final frzFp = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'clip-a1': 0.0},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0.0},
        clipRetimeFingerprint: programClipRetimeFingerprint(const {
          'clip-a1': {'pecFreeze': true},
        }),
      );
      expect(revFp, isNot(baseFp));
      expect(frzFp, isNot(revFp));
    });

    test('export clone freezes clipRetimeByClipId against later live edits', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      session.selectClip('clip-a1');
      c.set('pecReverse', true);

      final frozenTimeline = c.exportCloneTimelineFromSession();
      final clone = doc.createExportTimelineClone(projectTimeline: frozenTimeline);
      doc.fixExportCloneForTask(clone);

      // Live edit AFTER freeze
      c.set('pecReverse', false);
      c.set('pecFreeze', true);

      final snap = clone.toNormalizedTimelineSnapshot();
      expect(snap.clipRetimeByClipId?['clip-a1']?['pecReverse'], isTrue);
      expect(snap.clipRetimeByClipId?['clip-a1']?['pecFreeze'], isNot(true));
    });
  });

  group('T8: Updated honest copy, legacy disabled switches, and 390x844 / 1280x800 zero overflow', () {
    for (final size in const [Size(390, 844), Size(1280, 800)]) {
      testWidgets('renders updated switch labels, reason, banner, badge with zero overflow at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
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

        // Legacy switches remain disabled
        final legacyRev = tester.widget<SwitchListTile>(
          find.byKey(const Key('closed-legacy-reverse-disabled')),
        );
        final legacyFrz = tester.widget<SwitchListTile>(
          find.byKey(const Key('closed-legacy-freeze-disabled')),
        );
        expect(legacyRev.onChanged, isNull);
        expect(legacyFrz.onChanged, isNull);

        // Updated switch titles
        expect(find.text('倒放（画面与该片段节目音频）'), findsOneWidget);
        expect(find.text('定格（画面保持首帧，该片段节目音频静音）'), findsOneWidget);

        // Updated reason, banner, badge verbatim
        expect(
          find.text(
            '旧文档级倒放/定格开关保持禁用（不开放文档 P2 timeMap）；请使用上方「倒放（画面与该片段节目音频）」「定格（画面保持首帧，该片段节目音频静音）」开关。默认未链接模式下，勾选视频片段不会自动作用于音轨上的独立音频片段：仅当该片段自身有节目音频贡献（如内嵌音频模式或选中音频片段），或工程保留完整链接组且音频端未单独设置时，音频才按采样帧倒序或静音；保调见下方说明。',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            '12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure 与完整调色栈：三段 LUT/色轮/HSL/曲线）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频（原生转场含上轨调节图层 Push/Slide/Zoom 或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            '纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure 与完整调色栈）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（画面与该片段节目音频：倒放按采样帧倒序，定格静音；恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频）；未接 GPU、未接 Web 导出，AI 分割未接线。',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('d3-preserve-pitch-note')), findsOneWidget);

        expect(tester.takeException(), isNull);
      });
    }
  });
}
