import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

audio.AudioBuffer _constBuf(double v, {int frames = 48000, int sampleRate = 48000}) =>
    audio.AudioBuffer.stereo(
      List<double>.filled(frames, v),
      List<double>.filled(frames, v),
      sampleRate: sampleRate,
    );

void main() {
  group('T2: Cosine pan three-way alignment & [-96, -60) fader fallback', () {
    test('evaluateTimelineMix uses cosine pan (pan=0.5 -> left ~0.707) and accepts -72 dB track gainDb', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.pcmLoader = (_) async => null;
      c.pcm['clip-a1'] = _constBuf(0.5, frames: 4800);
      c.setMixer('A1', 'pan', 0.5);
      final mixed = c.evaluateTimelineMix()!;
      expect(mixed.planes[0][10], closeTo(0.5 * math.cos(0.5 * math.pi / 2), 1e-6));
      expect(mixed.planes[1][10], closeTo(0.5, 1e-6));

      // Track gainDb = -72 dB fallback is legal ([-96, 12])
      final spec = c.buildProgramAudioMixerSpec(
        professionalData: const {},
        trackGainDbByTrackId: const {'A1': -72.0},
      );
      expect(spec.tracksById['A1']!.faderDb, -72.0);
    });
  });

  group('T5: Bus routing topology, reciprocal links, persistence, undo/redo', () {
    test('create, assign track, legal reparent, legal delete, cycle refusal, and AudioBusGraph validation', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;

      // Create Dialogue sub-bus with omitted outputBusId -> defaults to masterBusId
      final r1 = c.createAudioSubBus(id: 'bus-dialogue', name: '对白');
      expect(r1.ok, isTrue);
      final r2 = c.createAudioSubBus(id: 'bus-music', name: '音乐');
      expect(r2.ok, isTrue);
      final r3 = c.createAudioSubBus(
        id: 'bus-dx-sub',
        name: '对白子组',
        outputBusId: 'bus-dialogue',
      );
      expect(r3.ok, isTrue);

      // Assign A1 to bus-dx-sub and verify nleDocument rebuild does NOT overwrite busId
      final rTrack = c.setTrackAudioBus('A1', 'bus-dx-sub');
      expect(rTrack.ok, isTrue);
      expect(c.trackBusId('A1'), 'bus-dx-sub');
      // Rebuild nleDocument again and assert busId persisted
      final rebuilt = c.nleDocument.toJson();
      final a1Json = ((rebuilt['sequences'] as List).first['tracks'] as List)
          .firstWhere((t) => t['id'] == 'A1') as Map;
      expect(a1Json['busId'], 'bus-dx-sub');

      // Legal reparent: move bus-dx-sub from bus-dialogue to bus-music
      final reparent = c.setAudioBusRouting('bus-dx-sub', 'bus-music');
      expect(reparent.ok, isTrue, reason: reparent.message);
      final busesAfterReparent = c.audioBuses;
      final graphAfterReparent = doc.AudioBusGraph([
        for (final b in busesAfterReparent) doc.AudioBus.fromJson(b),
      ], c.masterAudioBusId);
      expect(graphAfterReparent.buses['bus-dx-sub']!.output, 'bus-music');
      expect(graphAfterReparent.buses['bus-music']!.inputs, contains('bus-dx-sub'));
      expect(graphAfterReparent.buses['bus-dialogue']!.inputs, isNot(contains('bus-dx-sub')));

      // Undo restores original reciprocal links
      session.undo();
      final busesAfterUndo = c.audioBuses;
      final graphAfterUndo = doc.AudioBusGraph([
        for (final b in busesAfterUndo) doc.AudioBus.fromJson(b),
      ], c.masterAudioBusId);
      expect(graphAfterUndo.buses['bus-dx-sub']!.output, 'bus-dialogue');
      expect(graphAfterUndo.buses['bus-dialogue']!.inputs, contains('bus-dx-sub'));
      expect(graphAfterUndo.buses['bus-music']!.inputs, isNot(contains('bus-dx-sub')));

      // Cycle attempt: routing bus-dialogue into its child bus-dx-sub -> AUDIO_ROUTE_CYCLE, doc unchanged
      final beforeCycle = c.nleDocument.canonicalJson;
      final cycle = c.setAudioBusRouting('bus-dialogue', 'bus-dx-sub');
      expect(cycle.ok, isFalse);
      expect(cycle.code, 'AUDIO_ROUTE_CYCLE');
      expect(c.nleDocument.canonicalJson, beforeCycle);

      // Cannot delete master bus
      final delMaster = c.deleteAudioSubBus(c.masterAudioBusId);
      expect(delMaster.ok, isFalse);
      expect(delMaster.code, 'AUDIO_MASTER_INVALID');

      // Legal delete: delete bus-dialogue (which has child bus-dx-sub) and also assign A1 to bus-dialogue first
      c.setTrackAudioBus('A1', 'bus-dialogue');
      final delSub = c.deleteAudioSubBus('bus-dialogue');
      expect(delSub.ok, isTrue, reason: delSub.message);
      final busesAfterDel = c.audioBuses;
      final graphAfterDel = doc.AudioBusGraph([
        for (final b in busesAfterDel) doc.AudioBus.fromJson(b),
      ], c.masterAudioBusId);
      expect(graphAfterDel.buses.containsKey('bus-dialogue'), isFalse);
      expect(graphAfterDel.buses['bus-dx-sub']!.output, c.masterAudioBusId);
      expect(graphAfterDel.buses[c.masterAudioBusId]!.inputs, contains('bus-dx-sub'));
      expect(graphAfterDel.buses[c.masterAudioBusId]!.inputs, isNot(contains('bus-dialogue')));
      expect(c.trackBusId('A1'), c.masterAudioBusId);

      // Residual reciprocal mismatch directly via SetAudioBusRoutes -> AUDIO_ROUTE_MISMATCH, doc unchanged
      final beforeMismatch = c.nleDocument.canonicalJson;
      expect(
        () => doc.SetAudioBusRoutes(
          buses: [
            {
              'id': c.masterAudioBusId,
              'name': 'Master',
              'inputBusIds': <String>[], // missing bus-music!
              'gainDb': 0.0,
              'pan': 0.0,
              'effectIds': <String>[],
              'muted': false,
              'solo': false,
            },
            {
              'id': 'bus-music',
              'name': '音乐',
              'inputBusIds': <String>[],
              'gainDb': 0.0,
              'pan': 0.0,
              'effectIds': <String>[],
              'muted': false,
              'solo': false,
              'outputBusId': c.masterAudioBusId,
            },
          ],
          masterId: c.masterAudioBusId,
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'AUDIO_ROUTE_MISMATCH')),
      );
      expect(c.nleDocument.canonicalJson, beforeMismatch);
    });
  });

  group('T6: Two-pass LUFS persistence & undo', () {
    test('defaults off, persists in data[mixerTwoPass], and supports undo', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      expect(c.mixerTwoPassEnabled, isFalse);
      expect(c.mixerTwoPassTargetLufs, -14.0);

      c.setMixerTwoPassEnabled(true);
      expect(c.mixerTwoPassEnabled, isTrue);
      expect((c.data['mixerTwoPass'] as Map)['enabled'], isTrue);

      c.setMixerTwoPassTarget(-23.0);
      expect(c.mixerTwoPassTargetLufs, -23.0);

      session.undo();
      expect(c.mixerTwoPassTargetLufs, -14.0);
      session.undo();
      expect(c.mixerTwoPassEnabled, isFalse);
    });
  });

  group('T7: Damaged audio.gainDb curve mapped to StudioException at all entry points', () {
    test('exportCloneTimelineFromSession, monitor extract helper, and evaluateTimelineMix throw StudioException', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.pcmLoader = (_) async => null;
      c.pcm['clip-a1'] = _constBuf(0.3, frames: 4800);

      // Inject damaged audio.gainDb curve bucket (empty keys)
      final damaged = Map<String, dynamic>.from(c.data);
      damaged['clips'] = {
        'clip-a1': {
          'curve': {
            'audio.gainDb': {
              'property': 'audio.gainDb',
              'schema': motion.AnimatedPropertySchema.registered('audio.gainDb').toJson(),
              'keys': <Map<String, dynamic>>[],
            },
          },
        },
      };
      session.commitProfessional(damaged, message: 'inject damaged audio curve');

      expect(
        () => c.exportCloneTimelineFromSession(),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_MOTION_CURVE_INVALID')),
      );
      expect(
        () => extractMappedClipAudioGainCurvesByClipId(
          session.professionalPanelPreview['clips'],
          clipIds: {'clip-a1'},
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_MOTION_CURVE_INVALID')),
      );
      expect(
        () => c.evaluateTimelineMix(),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_MOTION_CURVE_INVALID')),
      );
    });
  });

  group('T8 & T9: Monitor fingerprint, export clone freeze, and muted clip exclusion', () {
    test('programAudioPrepareFingerprint reacts to mixer, bus graph, and audio.gainDb curve changes', () {
      final base = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'clip-a1': 0.0},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0.0},
        mixerConfigFingerprint: 'mx1',
        audioBusGraphFingerprint: 'bg1',
        clipAudioGainCurvesFingerprint: '',
      );
      final diffMixer = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'clip-a1': 0.0},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0.0},
        mixerConfigFingerprint: 'mx2',
        audioBusGraphFingerprint: 'bg1',
        clipAudioGainCurvesFingerprint: '',
      );
      final diffBus = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'clip-a1': 0.0},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0.0},
        mixerConfigFingerprint: 'mx1',
        audioBusGraphFingerprint: 'bg2',
        clipAudioGainCurvesFingerprint: '',
      );
      final diffCurve = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'clip-a1': 0.0},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0.0},
        mixerConfigFingerprint: 'mx1',
        audioBusGraphFingerprint: 'bg1',
        clipAudioGainCurvesFingerprint: 'clip-a1={...}',
      );
      expect(diffMixer, isNot(base));
      expect(diffBus, isNot(base));
      expect(diffCurve, isNot(base));
    });

    test('export clone freezes mixerConfig, twoPassLufs, and clips[].muted against later live edits', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.setMixer('A1', 'gain', -4.0);
      c.setMixer('A1', 'pan', 0.5);
      c.setMixerTwoPassEnabled(true);
      c.setMixerTwoPassTarget(-16.0);

      final frozenTimeline = c.exportCloneTimelineFromSession();
      final clone = doc.createExportTimelineClone(projectTimeline: frozenTimeline);
      doc.fixExportCloneForTask(clone);

      // Live edits AFTER freeze
      c.setMixer('A1', 'gain', 6.0);
      c.setMixerTwoPassTarget(-23.0);
      session.selectClip('clip-a1'); session.toggleMuteSelected();

      final snap = clone.toNormalizedTimelineSnapshot();
      expect(snap.programAudioMixerConfig, isNotNull);
      final frozenSpec = audio.ProgramAudioMixerSpec.fromJson(snap.programAudioMixerConfig);
      expect(frozenSpec.tracksById['A1']!.faderDb, -4.0);
      expect(frozenSpec.tracksById['A1']!.pan, 0.5);
      expect(frozenSpec.twoPassLufs.enabled, isTrue);
      expect(frozenSpec.twoPassLufs.targetLufs, -16.0);
      expect(doc.mutedClipIdsFromExportCloneTimeline(clone.taskFixedContent!.timeline), isEmpty);
    });

    test('evaluateTimelineMix excludes muted clips (clip.muted == true)', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.pcmLoader = (_) async => null;
      c.pcm['clip-a1'] = _constBuf(0.5, frames: 4800);

      final unmuted = c.evaluateTimelineMix()!;
      expect(unmuted.planes[0][10], closeTo(0.5, 1e-6));

      session.selectClip('clip-a1'); session.toggleMuteSelected();
      final muted = c.evaluateTimelineMix()!;
      expect(muted.planes[0][10], 0.0);
      expect(muted.planes[1][10], 0.0);
      expect(c.timelineMixAudibleTracks, isEmpty);
    });
  });

  group('T10: Web safety static checks & updated UI copy', () {
    test('studio_audio_dsp, studio_motion_fx, and wasm_program_compositor do not import dart:io', () {
      final repoRoot = Directory.current.parent.parent;
      final dspDir = Directory('${repoRoot.path}/packages/studio_audio_dsp/lib');
      final motionDir = Directory('${repoRoot.path}/packages/studio_motion_fx/lib');
      for (final dir in [dspDir, motionDir]) {
        for (final entity in dir.listSync(recursive: true)) {
          if (entity is File && entity.path.endsWith('.dart')) {
            final content = entity.readAsStringSync();
            expect(content.contains("import 'dart:io'"), isFalse, reason: entity.path);
          }
        }
      }
      final wasmFile = File('${repoRoot.path}/apps/studio_web/lib/wasm_program_compositor.dart');
      expect(wasmFile.existsSync(), isTrue);
      expect(wasmFile.readAsStringSync().contains("import 'dart:io'"), isFalse);
    });

    testWidgets('d3-motion-curve-banner and mixer bus routing controls render with updated copy', (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.selectClip('clip-v1');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '动效',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('d3-motion-curve-banner')), findsOneWidget);
      expect(find.textContaining('audio.gainDb 曲线已接入节目音频'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfessionalInspector(
              controller: session.professional,
              tab: '混音',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('d5-bus-routing-header')), findsOneWidget);
      expect(find.byKey(const Key('d5-bus-add-dialogue')), findsOneWidget);
      expect(find.byKey(const Key('d5-mixer-scope-note')), findsOneWidget);
      expect(find.textContaining('audio.gainDb 曲线已接入桌面监视器与桌面离线导出'), findsOneWidget);
    });
  });
}
