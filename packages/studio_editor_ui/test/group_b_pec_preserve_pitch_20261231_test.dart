import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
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

    test('T6 piecewise (mean rate == 1.0, 0.5x->2.0x) matches wsolaTimeScalePiecewiseStereoPcm at 48kHz & 44.1kHz and succeeds in runMixerTwoPassLufs', () {
      for (final sr in [48000, 44100]) {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.pcmLoader = (_) async => null;

        session.selectClip('clip-a1');
        final clipA1 = session.clips.firstWhere((cl) => cl.id == 'clip-a1');
        expect(clipA1.rate, closeTo(1.0, 1e-6));

        // Patch clip-a1 timeMap to piecewise with overall mean rate == 1.0 (first 2/3 at 0.5x, last 1/3 at 2.0x)
        final rawDoc = c.nleDocument.toJson();
        final seqs = rawDoc['sequences'] as List;
        Map<String, dynamic>? targetClip;
        for (final seq in seqs) {
          for (final tr in (seq as Map)['tracks'] as List) {
            for (final cl in (tr as Map)['items'] as List) {
              if ((cl as Map)['id'] == 'clip-a1') {
                targetClip = cl as Map<String, dynamic>;
              }
            }
          }
        }
        expect(targetClip, isNotNull);
        final durQ = doc.Q.fromJson(targetClip!['timelineRange']['duration']);
        // 2/3 * dur -> 1/3 * dur (0.5x); remaining 1/3 * dur -> 2/3 * dur (2.0x); total src == dur (mean rate == 1.0)
        final midU = durQ * doc.Q.of(2, 3);
        final midV = durQ * doc.Q.of(1, 3);
        targetClip['timeMap'] = {
          'kind': 'piecewise',
          'interpolation': 'linear',
          'knots': [
            {'u': doc.Q.of(0).toJson(), 'v': doc.Q.of(0).toJson()},
            {'u': midU.toJson(), 'v': midV.toJson()},
            {'u': durQ.toJson(), 'v': durQ.toJson()},
          ],
        };
        targetClip['sourceRange']['duration'] = durQ.toJson();
        session.professionalPanelPreview['nleDocument'] = rawDoc;

        final clipFrames = (clipA1.durationUs * sr / 1e6).round();
        final srcStart = (clipA1.sourceInUs * sr / 1e6).round();
        final pwMap = doc.RetimeMap.fromClipTimeMap(targetClip);
        final pwSrcWindow = doc.sampleIndex(pwMap.sourceDuration, sr, doc.Rounding.tiesToEven).toInt();
        final buf = _sineBuf(frames: srcStart + pwSrcWindow + 2000, sampleRate: sr);
        c.pcm['clip-a1'] = buf;

        c.set('preservePitch', true);
        final mix = c.evaluateTimelineMix()!;

        final interleaved = Float32List(pwSrcWindow * 2);
        for (var i = 0; i < pwSrcWindow; i++) {
          interleaved[i * 2] = buf.planes[0][srcStart + i];
          interleaved[i * 2 + 1] = buf.planes[1][srcStart + i];
        }
        final expected = audio.wsolaTimeScalePiecewiseStereoPcm(
          source: interleaved,
          destFrames: clipFrames,
          sampleRate: sr,
          segments: [
            for (final s in pwMap.toFrameSegments(
              srcFrames: pwSrcWindow,
              destFrames: clipFrames,
              sampleRate: sr,
            ))
              audio.WsolaPiecewiseSegment(
                srcStartFrame: s.srcStartFrame,
                srcEndFrame: s.srcEndFrame,
                destStartFrame: s.destStartFrame,
                destEndFrame: s.destEndFrame,
              ),
          ],
        );
        final startFrame = (clipA1.startUs * sr / 1e6).round();
        for (var i = 0; i < clipFrames; i++) {
          expect(mix.planes[0][startFrame + i], closeTo(expected[i * 2], 1e-6));
          expect(mix.planes[1][startFrame + i], closeTo(expected[i * 2 + 1], 1e-6));
        }

        // Two-pass LUFS also succeeds
        c.setMixerTwoPassEnabled(true);
        c.setMixerTwoPassTarget(-16.0);
        c.runMixerTwoPassLufs();
        expect(c.mixerTwoPassBuffer, isNotNull);
        expect(c.mixerTwoPassBuffer!.sampleRate, sr);
      }
    });

    test('T6 piecewise (mean rate != 1.0 + pecReverse + mono + pecFreeze) & T7 studio.fx/speedCurve + preservePitch (48kHz & 44.1kHz, meanRate==1.0, pecReverse, LUFS)', () {
      const sr = 48000;
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.pcmLoader = (_) async => null;

      session.selectClip('clip-a1');
      session.rateStretchSelected(2.0);
      final clipA1 = session.clips.firstWhere((cl) => cl.id == 'clip-a1');
      expect(clipA1.rate, closeTo(2.0, 1e-6));

      final rawDoc = c.nleDocument.toJson();
      final seqs = rawDoc['sequences'] as List;
      Map<String, dynamic>? targetClip;
      for (final seq in seqs) {
        for (final tr in (seq as Map)['tracks'] as List) {
          for (final cl in (tr as Map)['items'] as List) {
            if ((cl as Map)['id'] == 'clip-a1') {
              targetClip = cl as Map<String, dynamic>;
            }
          }
        }
      }
      final durQ = doc.Q.fromJson(targetClip!['timelineRange']['duration']);
      final srcDurQ = durQ * doc.Q.of(2); // mean rate 2.0 != 1.0
      final midU = durQ * doc.Q.of(1, 2);
      final midV = durQ * doc.Q.of(1, 2); // seg 0: 1.0x, seg 1: 3.0x
      targetClip['timeMap'] = {
        'kind': 'piecewise',
        'interpolation': 'linear',
        'knots': [
          {'u': doc.Q.of(0).toJson(), 'v': doc.Q.of(0).toJson()},
          {'u': midU.toJson(), 'v': midV.toJson()},
          {'u': durQ.toJson(), 'v': srcDurQ.toJson()},
        ],
      };
      targetClip['sourceRange']['duration'] = srcDurQ.toJson();
      session.professionalPanelPreview['nleDocument'] = rawDoc;

      final clipFrames = (clipA1.durationUs * sr / 1e6).round();
      final srcStart = (clipA1.sourceInUs * sr / 1e6).round();
      final pwMap = doc.RetimeMap.fromClipTimeMap(targetClip);
      final pwSrcWindow = doc.sampleIndex(pwMap.sourceDuration, sr, doc.Rounding.tiesToEven).toInt();
      final buf = _sineBuf(frames: srcStart + pwSrcWindow + 2000, sampleRate: sr, mono: true);
      c.pcm['clip-a1'] = buf;

      c.set('preservePitch', true);
      c.set('pecReverse', true);
      final mix = c.evaluateTimelineMix()!;

      final interleaved = Float32List(pwSrcWindow * 2);
      for (var i = 0; i < pwSrcWindow; i++) {
        interleaved[i * 2] = buf.planes[0][srcStart + i];
        interleaved[i * 2 + 1] = buf.planes[0][srcStart + i];
      }
      final forwardExpected = audio.wsolaTimeScalePiecewiseStereoPcm(
        source: interleaved,
        destFrames: clipFrames,
        sampleRate: sr,
        segments: [
          for (final s in pwMap.toFrameSegments(
            srcFrames: pwSrcWindow,
            destFrames: clipFrames,
            sampleRate: sr,
          ))
            audio.WsolaPiecewiseSegment(
              srcStartFrame: s.srcStartFrame,
              srcEndFrame: s.srcEndFrame,
              destStartFrame: s.destStartFrame,
              destEndFrame: s.destEndFrame,
            ),
        ],
      );
      final startFrame = (clipA1.startUs * sr / 1e6).round();
      for (var i = 0; i < clipFrames; i++) {
        final mirror = clipFrames - 1 - i;
        expect(mix.planes[0][startFrame + i], closeTo(forwardExpected[mirror * 2], 1e-6));
        expect(mix.planes[1][startFrame + i], closeTo(forwardExpected[mirror * 2 + 1], 1e-6));
      }

      // pecFreeze silences cleanly
      c.set('pecFreeze', true);
      final frozenMix = c.evaluateTimelineMix()!;
      for (var i = 0; i < clipFrames; i++) {
        expect(frozenMix.planes[0][startFrame + i], closeTo(0.0, 1e-6));
      }
      c.set('pecFreeze', false);
      c.set('pecReverse', false);

      // T7: studio.fx/speedCurve + preservePitch succeeds at 48 kHz & 44.1 kHz,
      // handles averageRate == 1.0 (not skipped by usePreservePitch gate),
      // averageRate != 1.0 + pecReverse, matches program audio quantization sample-for-sample,
      // and passes two-pass LUFS.
      Map<String, dynamic> attachSpeedCurve(
        Map<String, dynamic> baseDoc,
        List<doc.SpeedCurvePoint> pts,
      ) {
        final cloned = jsonDecode(jsonEncode(baseDoc)) as Map<String, dynamic>;
        final effects = (cloned['effects'] as List?)?.cast<Map<String, dynamic>>() ??
            <Map<String, dynamic>>[];
        effects.removeWhere((e) => e['id'] == 'fx-speed-curve-1');
        effects.add({
          'id': 'fx-speed-curve-1',
          'type': 'studio.fx/speedCurve',
          'version': '1',
          'pluginVersion': '1.0.0',
          'owner': {'kind': 'clip', 'id': 'clip-a1'},
          'enabled': true,
          'parameters': {
            'points': [for (final p in pts) p.toJson()],
          },
          'keyframes': <Object?>[],
          'extensions': <String, Object?>{},
        });
        cloned['effects'] = effects;
        final scMap = doc.SpeedCurveMap.fromPoints(pts);
        for (final seq in cloned['sequences'] as List) {
          for (final tr in (seq as Map)['tracks'] as List) {
            for (final cl in (tr as Map)['items'] as List) {
              if ((cl as Map)['id'] == 'clip-a1') {
                final eids = (cl['effectIds'] as List);
                if (!eids.contains('fx-speed-curve-1')) {
                  eids.add('fx-speed-curve-1');
                }
                cl['timeMap'] = {
                  'kind': 'linear',
                  'rate': scMap.averageRate.toJson(),
                };
              }
            }
          }
        }
        return cloned;
      }

      final baseDocForCurves = c.nleDocument.toJson();
      final curveCases = <({String label, List<doc.SpeedCurvePoint> pts, bool reverse})>[
        (
          label: 'meanRate==1.0 (0.5x->1.5x)',
          pts: [
            doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1, 2)),
            doc.SpeedCurvePoint(durQ, doc.Q.of(3, 2)),
          ],
          reverse: false,
        ),
        (
          label: 'meanRate!=1.0 (1.0x->2.0x) + pecReverse',
          pts: [
            doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1)),
            doc.SpeedCurvePoint(durQ, doc.Q.of(2)),
          ],
          reverse: true,
        ),
      ];

      for (final testSr in const [48000, 44100]) {
        for (final tc in curveCases) {
          c.set('pecReverse', tc.reverse);
          final curveDoc = attachSpeedCurve(baseDocForCurves, tc.pts);
          session.professionalPanelPreview['nleDocument'] = curveDoc;

          final scMap = doc.SpeedCurveMap.fromPoints(tc.pts);
          final tcClipFrames = (clipA1.durationUs * testSr / 1e6).round();
          final tcStartFrame = (clipA1.startUs * testSr / 1e6).round();
          final tcSrcStart = (clipA1.sourceInUs * testSr / 1e6).round();
          final scSrcWindow = doc
              .sampleIndex(scMap.sourceDuration, testSr, doc.Rounding.tiesToEven)
              .toInt();

          final pcmBuf = _sineBuf(
            frames: tcSrcStart + scSrcWindow + 2000,
            sampleRate: testSr,
          );
          c.pcm['clip-a1'] = pcmBuf;

          final sw = Stopwatch()..start();
          final scMix = c.evaluateTimelineMix();
          sw.stop();
          expect(scMix, isNotNull, reason: '${tc.label}@$testSr');
          expect(sw.elapsedMilliseconds, lessThan(15000));

          // Compare sample-for-sample with the shared program-audio WSOLA quantization.
          final inter = Float32List(scSrcWindow * 2);
          final lp = pcmBuf.planes[0];
          final rp = pcmBuf.planes.length > 1 ? pcmBuf.planes[1] : pcmBuf.planes[0];
          for (var s = 0; s < scSrcWindow; s++) {
            final idx = tcSrcStart + s;
            if (idx >= 0 && idx < pcmBuf.frames) {
              inter[s * 2] = lp[idx];
              inter[s * 2 + 1] = rp[idx];
            }
          }
          final expectedFwd = audio.wsolaTimeScalePiecewiseStereoPcm(
            source: inter,
            destFrames: tcClipFrames,
            sampleRate: testSr,
            segments: [
              for (final s in scMap.toFrameSegments(
                srcFrames: scSrcWindow,
                destFrames: tcClipFrames,
                sampleRate: testSr,
              ))
                audio.WsolaPiecewiseSegment(
                  srcStartFrame: s.srcStartFrame,
                  srcEndFrame: s.srcEndFrame,
                  destStartFrame: s.destStartFrame,
                  destEndFrame: s.destEndFrame,
                ),
            ],
          );
          var nonZero = false;
          for (var i = 0; i < tcClipFrames; i++) {
            final srcIdx = tc.reverse ? (tcClipFrames - 1 - i) : i;
            final lVal = scMix!.planes[0][tcStartFrame + i];
            final rVal = scMix.planes[1][tcStartFrame + i];
            if (lVal.abs() > 1e-4) nonZero = true;
            expect(lVal, closeTo(expectedFwd[srcIdx * 2], 1e-6));
            expect(rVal, closeTo(expectedFwd[srcIdx * 2 + 1], 1e-6));
          }
          expect(nonZero, isTrue, reason: '${tc.label}@$testSr must be non-silent');
        }
      }

      // Two-pass LUFS succeeds on speedCurve + preservePitch clip.
      c.set('pecReverse', false);
      session.professionalPanelPreview['nleDocument'] = attachSpeedCurve(
        baseDocForCurves,
        curveCases.first.pts,
      );
      c.setMixerTwoPassEnabled(true);
      c.setMixerTwoPassTarget(-16.0);
      c.runMixerTwoPassLufs();
      expect(c.mixerTwoPassBuffer, isNotNull);
      expect(c.mixerTwoPassBuffer!.sampleRate, 44100);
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

        expect(find.text('变速保调（该片段节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线）'), findsOneWidget);
        expect(
          find.text(
            '变速保调使用纯 Dart WSOLA，作用于该片段节目音频：支持恒定速率（速率不为 1）与分段线性 timeMap（逐段 WSOLA + 段边界 5 ms 淡入淡出衔接），速率为 1 或定格时不改变输出；studio.fx/speedCurve 变速曲线按约 40 ms（不短于 20 ms，慢速区间按速率自适应拉长以满足 20 ms WSOLA 源窗下限）的微段量化后逐段 WSOLA，段边界 5 ms 淡入淡出衔接；曲线微段内部相对真实曲线的时间偏差目标不超过 2 ms，慢速或速率变化极快的区间可能略大。片段自身源或目标时长不足 20 ms（或分段 timeMap 含短于 20 ms 的分段）时退化为线性重采样，不保证保调。默认未链接模式下，视频片段的开关不会自动作用于音轨上的独立音频片段。文档级 RateStretch 保调仍拒绝。',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频（'),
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
