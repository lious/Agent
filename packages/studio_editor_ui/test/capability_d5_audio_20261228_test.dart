import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/workbench_session.dart';

audio.AudioBuffer tone(double value, {int frames = 48000, int rate = 48000}) {
  return audio.AudioBuffer(
    sampleRate: rate,
    planes: [
      List<double>.filled(frames, value),
      List<double>.filled(frames, value),
    ],
  );
}

void enableLoader(ProfessionalWorkbenchController c) {
  c.pcmLoader = (source) async => null;
}


Map<String, dynamic> withGain(
  Map<String, dynamic> docJson, {
  required List<Map<String, Object?>> keyframes,
  double parametersGainDb = 0,
}) {
  final effects = List<dynamic>.from(docJson['effects'] as List? ?? []);
  effects.add({
    'id': 'gain-clip-a1',
    'version': '1',
    'type': 'gain',
    'pluginVersion': '1.0.0',
    'enabled': true,
    'owner': {'kind': 'clip', 'id': 'clip-a1'},
    'extensions': <String, dynamic>{},
    'parameters': {'gainDb': parametersGainDb},
    'keyframes': keyframes,
  });
  docJson['effects'] = effects;
  for (final seq in docJson['sequences'] as List) {
    for (final track in (seq as Map)['tracks'] as List) {
      for (final item in (track as Map)['items'] as List) {
        if (item is Map && item['id'] == 'clip-a1') {
          item['effectIds'] = [
            ...(item['effectIds'] as List? ?? []),
            'gain-clip-a1',
          ];
        }
      }
    }
  }
  return docJson;
}


Map<String, dynamic> fixtureClip(
  String id,
  String track, {
  int startUs = 0,
  int durationUs = 1000000,
  int sourceInUs = 0,
  double rate = 1,
  double gainDb = 0,
}) => {
  'id': id,
  'trackId': track,
  'label': id,
  'startUs': startUs,
  'durationUs': durationUs,
  'sourceInUs': sourceInUs,
  'rate': rate,
  'gainDb': gainDb,
  'muted': false,
  'selected': false,
};

DesktopWorkbenchSession fixtureSession(List<Map<String, dynamic>> clips) {
  final session = DesktopWorkbenchSession();
  addTearDown(session.dispose);
  final json = session.toProjectJson();
  final original = Map<String, dynamic>.from((json['tracks'] as List)[1] as Map);
  json['tracks'] = [
    (json['tracks'] as List)[0],
    original,
    {...original, 'id': 'A2'},
  ];
  json['clips'] = clips;
  expect(session.restoreProjectJson(json), isTrue);
  enableLoader(session.professional);
  return session;
}

Map<String, Object?> gainKey(
  String id,
  int numerator,
  int denominator,
  double value,
  String interpolation,
) => {
  'id': id,
  'param': 'gainDb',
  'localTime': doc.Q.of(numerator, denominator).toJson(),
  'value': value,
  'interpolation': interpolation,
  'easing': null,
};

double amp(double db) => math.pow(10, db / 20).toDouble();

audio.AudioBuffer sine({double amplitude = 0.2, int frames = 48000}) {
  final samples = [
    for (var i = 0; i < frames; i++)
      math.sin(2 * math.pi * 1000 * i / 48000) * amplitude,
  ];
  return audio.AudioBuffer(sampleRate: 48000, planes: [samples, List.of(samples)]);
}

String programSnapshot(DesktopWorkbenchSession session) {
  final project = session.professional.workbenchProgramDocument!().toJson();
  final prepared = jsonDecode(jsonEncode(project)) as Map<String, dynamic>;
  doc.patchProductShellClipStaticGains(
    prepared,
    staticDbByClipId: {
      for (final clip in session.clips) clip.id: clip.gainDb,
    },
  );
  final contributions = doc.collectProgramAudioContributions(
    sequence: (prepared['sequences'] as List).first as Map,
    includeEmbeddedAudioInProgramAudio: false,
  );
  return jsonEncode({
    'document': session.professional.data['nleDocument'],
    'program': prepared,
    'contributions': [for (final c in contributions) c.clipId],
    'tracks': [
      for (final t in session.tracks) [t.id, t.gainDb, t.muted, t.solo],
    ],
    'clips': [
      for (final c in session.clips) [c.id, c.gainDb],
    ],
  });
}

void main() {
  test('T1 timeline mix places clips by start time and leaves audition mix unchanged', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    enableLoader(c);
    session.addTrack('A');
    session.scrubTo(2000000);
    session.insertClip(label: 'late', trackId: 'A2', durationUs: 1000000);
    final late = session.clips.firstWhere((clip) => clip.trackId == 'A2');
    c.pcm['clip-a1'] = tone(0.25, frames: 48000 * 8);
    c.pcm[late.id] = tone(0.5, frames: 48000);
    final auditionBefore = c.mix();
    final mixed = c.evaluateTimelineMix();
    expect(mixed, isNotNull);
    final sr = mixed!.sampleRate;
    final early = mixed.planes.first[(0.5 * sr).round()];
    final later = mixed.planes.first[(2.2 * sr).round()];
    expect(early.abs(), greaterThan(0.01));
    expect(later.abs(), greaterThan(early.abs() + 0.01));
    final auditionAfter = c.mix();
    expect(auditionAfter!.frames, auditionBefore!.frames);
    expect(auditionAfter.planes.first.first, auditionBefore.planes.first.first);
    expect(c.timelineMixNote, contains('仅混音页离线求值'));
  });

  test('T2 mute and solo follow trackAudible including muted solo', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    enableLoader(c);
    session.addTrack('A');
    session.insertClip(label: 'second', trackId: 'A2', durationUs: 1000000);
    final second = session.clips.firstWhere((clip) => clip.trackId == 'A2');
    c.pcm['clip-a1'] = tone(0.4, frames: 48000 * 8);
    c.pcm[second.id] = tone(0.4, frames: 48000);
    c.setTrackMuteSolo('A1', solo: true, muted: true);
    expect(session.trackAudible('A1'), isFalse);
    expect(session.trackAudible('A2'), isFalse);
    c.evaluateTimelineMix();
    expect(c.timelineMixAudibleTracks, isEmpty);

    c.setTrackMuteSolo('A1', solo: false, muted: false);
    c.setTrackMuteSolo('A2', solo: true, muted: false);
    expect(session.trackAudible('A1'), isFalse);
    expect(session.trackAudible('A2'), isTrue);
    c.evaluateTimelineMix();
    expect(c.timelineMixAudibleTracks, ['A2']);

    c.setTrackMuteSolo('A2', solo: false, muted: false);
    c.setTrackMuteSolo('A1', muted: true);
    expect(session.trackAudible('A1'), isFalse);
    expect(session.trackAudible('A2'), isTrue);
    c.evaluateTimelineMix();
    expect(c.timelineMixAudibleTracks, ['A2']);
  });

  testWidgets('T2 mixer strip routes visual mute through setTrackMuteSolo', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    await tester.binding.setSurfaceSize(const Size(1280, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AudioMixerKeyframesStrip(controller: session.professional),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final mute = find.byKey(AudioMixerKeyframesStrip.muteKey('V1'));
    expect(mute, findsOneWidget);
    await tester.ensureVisible(mute);
    await tester.tap(mute);
    await tester.pumpAndSettle();
    expect(find.textContaining('FEATURE_NOT_IMPLEMENTED'), findsNothing);
    expect(session.tracks.firstWhere((track) => track.id == 'V1').muted, isTrue);
  });

  test('T3 static clip gain uses session gainDb and keyframes stay document-owned', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    enableLoader(c);
    session.setClipGain('clip-a1', -6);
    c.pcm['clip-a1'] = tone(1, frames: 48000 * 8);
    final sessionGain = session.clips.firstWhere((clip) => clip.id == 'clip-a1').gainDb;
    expect(c.clipStaticGainDbForMixer(session.clips.firstWhere((clip) => clip.id == 'clip-a1')), sessionGain);
    final mixed = c.evaluateTimelineMix()!;
    final expected = math.pow(10, sessionGain / 20).toDouble();
    expect(mixed.planes.first[100].abs(), closeTo(expected, 0.02));
    c.setMixer('A1', 'gain', -6);
    final faded = c.evaluateTimelineMix()!;
    expect(
      faded.planes.first[100].abs(),
      closeTo(expected * math.pow(10, -6 / 20), 0.02),
    );
    c.setMixer('A1', 'gain', 0);
    c.pcm['clip-v1'] = tone(1, frames: 48000 * 4);
    final withoutVideo = c.evaluateTimelineMix()!;
    expect(withoutVideo.planes.first[100].abs(), closeTo(expected, 0.02));

    final docJson = c.nleDocument.toJson();
    final effects = List<dynamic>.from(docJson['effects'] as List? ?? []);
    effects.add({
      'id': 'gain-clip-a1',
      'version': '1',
      'type': 'gain',
      'pluginVersion': '1.0.0',
      'enabled': true,
      'owner': {'kind': 'clip', 'id': 'clip-a1'},
      'extensions': <String, dynamic>{},
      'parameters': {'gainDb': 0},
      'keyframes': [
        {
          'id': 'gain-kf-0',
          'param': 'gainDb',
          'localTime': {'n': '0', 'd': 1},
          'value': -12,
          'interpolation': 'linear',
          'easing': null,
        },
        {
          'id': 'gain-kf-1',
          'param': 'gainDb',
          'localTime': {'n': '1', 'd': 1},
          'value': -12,
          'interpolation': 'hold',
          'easing': null,
        },
      ],
    });
    docJson['effects'] = effects;
    for (final seq in docJson['sequences'] as List) {
      for (final track in (seq as Map)['tracks'] as List) {
        for (final item in (track as Map)['items'] as List) {
          if (item is Map && item['id'] == 'clip-a1') {
            item['effectIds'] = [...(item['effectIds'] as List? ?? []), 'gain-clip-a1'];
          }
        }
      }
    }
    c.bindNleDocument(doc.ProjectDocument.fromJson(docJson));
    expect(c.clipGainKeyframesNonEmpty('clip-a1'), isTrue);
    final keyed = c.evaluateTimelineMix()!;
    final keyedExpected = math.pow(10, -12 / 20).toDouble();
    expect(keyed.planes.first[100].abs(), closeTo(keyedExpected, 0.02));
    expect(session.clips.firstWhere((clip) => clip.id == 'clip-a1').gainDb, sessionGain);
  });

  test('T4 eq compressor gate and automation affect mix, bypass matches unprocessed', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    enableLoader(c);
    c.pcm['clip-a1'] = audio.AudioBuffer(
      sampleRate: 48000,
      planes: [
        [for (var i = 0; i < 48000 * 8; i++) math.sin(2 * math.pi * 1000 * i / 48000) * 0.5],
        [for (var i = 0; i < 48000 * 8; i++) math.sin(2 * math.pi * 1000 * i / 48000) * 0.5],
      ],
    );
    final plain = c.evaluateTimelineMix()!;
    c.setMixer('A1', 'eq', false);
    final bypass = c.evaluateTimelineMix()!;
    expect(bypass.planes.first[200], closeTo(plain.planes.first[200], 1e-9));
    c.setMixer('A1', 'eq', true);
    c.setMixer('A1', 'eqMidGain', 12);
    final eq = c.evaluateTimelineMix()!;
    expect(eq.planes.first[2000], isNot(closeTo(plain.planes.first[2000], 1e-4)));
    c.setMixer('A1', 'eq', false);
    c.setMixer('A1', 'compressor', true);
    c.setMixer('A1', 'compThreshold', -30);
    c.setMixer('A1', 'compRatio', 8);
    final compressed = c.evaluateTimelineMix()!;
    expect(
      compressed.planes.first[2000].abs(),
      isNot(closeTo(plain.planes.first[2000].abs(), 1e-4)),
    );
    c.setMixer('A1', 'compressor', false);
    c.setMixer('A1', 'gate', true);
    c.setMixer('A1', 'gateThreshold', -6);
    final gated = c.evaluateTimelineMix()!;
    expect(gated.planes.first[2400].abs(), lessThan(plain.planes.first[2400].abs()));
    c.setMixer('A1', 'gate', false);
    final restored = c.evaluateTimelineMix()!;
    expect(restored.planes.first[2000], closeTo(plain.planes.first[2000], 1e-6));
  });

  test('T5 beat candidates stay uncommitted until confirm and refuse without loader', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-a1');
    c.pcm['clip-a1'] = audio.AudioBuffer(
      sampleRate: 48000,
      planes: [
        [for (var i = 0; i < 48000 * 2; i++) math.sin(2 * math.pi * 2 * i / 48000) * (i % 12000 < 400 ? 1 : 0.05)],
      ],
    );
    c.proposeBeatCandidates();
    expect(session.markers, isEmpty);
    expect(c.beatCandidates, isEmpty);
    expect(session.editMessage, contains('未生成 PCM，未创建任何节拍候选'));
    enableLoader(c);
    final before = session.undoDepth;
    c.proposeBeatCandidates();
    expect(session.markers, isEmpty);
    expect(c.beatCandidates, isNotEmpty);
    expect(c.beatCandidates.first.containsKey('confidence'), isTrue);
    final count = c.beatCandidates.length;
    c.removeBeatCandidate(0);
    expect(c.beatCandidates.length, count - 1);
    expect(session.markers, isEmpty);
    expect(c.beatCandidates, isNotEmpty);
    c.confirmBeatCandidates();
    expect(session.markers, isNotEmpty);
    expect(session.undoDepth, before + 1);
    session.undo();
    expect(session.markers, isEmpty);
  });

  test('T6 two-pass LUFS defaults off and demo planners do not write undo', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    expect(c.mixerTwoPassEnabled, isFalse);
    enableLoader(c);
    c.pcm['clip-a1'] = tone(0.2, frames: 48000 * 8);
    c.evaluateTimelineMix();
    c.runMixerTwoPassLufs();
    expect(c.mixerTwoPassNote, contains('默认关闭'));
    c.setMixerTwoPassEnabled(true);
    c.runMixerTwoPassLufs();
    expect(c.mixerTwoPassNote, contains('已接入桌面监视器与桌面导出'));
    expect(c.mixerTwoPassBuffer, isNotNull);
    final peak = audio.LoudnessMeter().analyze(c.mixerTwoPassBuffer!).truePeakDbTp;
    expect(peak, isNotNull);
    expect(peak!, lessThanOrEqualTo(-1.0 + 0.05));
    final depth = session.undoDepth;
    c.compileAutoDucking();
    c.planLoudnessConform();
    expect(session.undoDepth, depth);
    expect(c.autoDuckNote, contains('演示规划'));
    expect(c.conformNote, contains('演示测量预设'));
  });


  test('T3 empty gain keyframes keep session gainDb, automation uses clip-local keyframes', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    enableLoader(c);
    session.setClipGain('clip-a1', -6);
    c.pcm['clip-a1'] = tone(1, frames: 48000 * 8);
    c.bindNleDocument(
      doc.ProjectDocument.fromJson(
        withGain(c.nleDocument.toJson(), keyframes: [], parametersGainDb: 3),
      ),
    );
    expect(c.clipGainKeyframesNonEmpty('clip-a1'), isFalse);
    final empty = c.evaluateTimelineMix()!;
    expect(
      empty.planes.first[100].abs(),
      closeTo(math.pow(10, -6 / 20).toDouble(), 0.02),
    );

    final keyedSession = DesktopWorkbenchSession();
    addTearDown(keyedSession.dispose);
    final keyed = keyedSession.professional;
    enableLoader(keyed);
    keyedSession.setClipGain('clip-a1', -6);
    keyed.pcm['clip-a1'] = tone(1, frames: 48000 * 8);
    keyed.bindNleDocument(
      doc.ProjectDocument.fromJson(
        withGain(
          keyed.nleDocument.toJson(),
          parametersGainDb: 0,
          keyframes: [
            {
              'id': 'gain-kf-0',
              'param': 'gainDb',
              'localTime': {'n': '0', 'd': 1},
              'value': 0,
              'interpolation': 'linear',
              'easing': null,
            },
            {
              'id': 'gain-kf-1',
              'param': 'gainDb',
              'localTime': {'n': '1', 'd': 1},
              'value': -12,
              'interpolation': 'hold',
              'easing': null,
            },
          ],
        ),
      ),
    );
    final mixed = keyed.evaluateTimelineMix()!;
    expect(mixed.planes.first[10].abs(), closeTo(1, 0.03));
    expect(
      mixed.planes.first[24000].abs(),
      closeTo(math.pow(10, -6 / 20).toDouble(), 0.03),
    );
    expect(
      mixed.planes.first[48000].abs(),
      closeTo(math.pow(10, -12 / 20).toDouble(), 0.03),
    );
    expect(keyedSession.clips.firstWhere((clip) => clip.id == 'clip-a1').gainDb, -6);
    expect(keyed.mixerAutomationRows('A1'), isNotEmpty);
  });

  test('T1 missing PCM reports the planned refusal text', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    expect(c.evaluateTimelineMix(), isNull);
    expect(c.timelineMixNote, '当前平台未注入 PCM 解码加载器，无法执行离线混音');
    enableLoader(c);
    expect(c.evaluateTimelineMix(), isNull);
    expect(c.timelineMixNote, '无 PCM 解码委托；峰值缓存不能还原真实 PCM');
  });
  testWidgets('T7 denoise unavailable and demo labels', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: session,
            builder: (context, _) => ProfessionalInspector(
              controller: session.professional,
              tab: '混音',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('音频降噪不可用'), findsWidgets);
    expect(find.textContaining('未显示已处理'), findsWidgets);
  });

  test('T1 merges every clip on a track using source offset, duration and rate', () {
    final session = fixtureSession([
      fixtureClip('clip-v1', 'V1', durationUs: 2000000),
      fixtureClip('clip-a1', 'A1', startUs: 250000, durationUs: 250000,
          sourceInUs: 500000, rate: 2),
      fixtureClip('a-second', 'A1', startUs: 1000000, durationUs: 250000),
      fixtureClip('b-first', 'A2', startUs: 1500000, durationUs: 500000),
    ]);
    final c = session.professional;
    c.pcm['clip-a1'] = audio.AudioBuffer(
      sampleRate: 48000,
      planes: [[for (var i = 0; i < 96000; i++) i / 96000.0]],
    );
    c.pcm['a-second'] = tone(0.3, frames: 48000);
    c.pcm['b-first'] = tone(0.4, frames: 48000);
    c.pcm['clip-v1'] = tone(0.9, frames: 96000);
    final programBefore = programSnapshot(session);
    final auditionBefore = c.mix()!;
    final mixed = c.evaluateTimelineMix()!;
    final out = mixed.planes.first;
    expect(mixed.frames, 96000);
    expect(out[0], 0);
    expect(out[11999], 0);
    expect(out[12000], closeTo(24000 / 96000, 1e-9));
    expect(out[12000 + 1000], closeTo(26000 / 96000, 1e-9));
    expect(out[23999], closeTo((24000 + 11999 * 2) / 96000, 1e-9));
    expect(out[24000], 0);
    expect(out[48000], closeTo(0.3, 1e-9));
    expect(out[59999], closeTo(0.3, 1e-9));
    expect(out[60000], 0);
    expect(out[72000], closeTo(0.4, 1e-9));
    expect(mixed.planes[1][72000], closeTo(0.4, 1e-9));
    expect(c.timelineMixAudibleTracks, ['A1', 'A2']);
    for (final label in ['时长=', '峰值=', 'RMS=', '积分响度=', '可听轨=']) {
      expect(c.timelineMixNote, contains(label));
    }
    final auditionAfter = c.mix()!;
    expect(auditionAfter.planes, auditionBefore.planes);
    expect(programSnapshot(session), programBefore);
    expect(c.lastProgramAudioEvaluation, isNull);
  });

  testWidgets('T2 strip caption solo and video mute undo like track header', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.addTrack('C');
    await tester.binding.setSurfaceSize(const Size(1280, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AudioMixerKeyframesStrip(controller: session.professional),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final before = session.undoDepth;
    final solo = find.byKey(AudioMixerKeyframesStrip.soloKey('C1'));
    await tester.ensureVisible(solo);
    await tester.tap(solo);
    await tester.pumpAndSettle();
    expect(session.tracks.firstWhere((t) => t.id == 'C1').solo, isTrue);
    expect(session.undoDepth, before + 1);
    session.undo();
    await tester.pumpAndSettle();
    expect(session.tracks.firstWhere((t) => t.id == 'C1').solo, isFalse);

    final mute = find.byKey(AudioMixerKeyframesStrip.muteKey('V1'));
    await tester.ensureVisible(mute);
    await tester.tap(mute);
    await tester.pumpAndSettle();
    expect(session.tracks.firstWhere((t) => t.id == 'V1').muted, isTrue);
    session.undo();
    await tester.pumpAndSettle();
    expect(session.tracks.firstWhere((t) => t.id == 'V1').muted, isFalse);
    expect(find.textContaining('FEATURE_NOT_IMPLEMENTED'), findsNothing);
  });

  test('T3 gain rules preserve program document and session gains', () {
    final session = fixtureSession([fixtureClip('clip-a1', 'A1')]);
    final c = session.professional;
    c.pcm['clip-a1'] = tone(0.5);
    expect(c.evaluateTimelineMix()!.planes.first[100], closeTo(0.5, 1e-9));

    session.setClipGain('clip-a1', -6);
    c.bindNleDocument(doc.ProjectDocument.fromJson(
      withGain(c.nleDocument.toJson(), keyframes: [], parametersGainDb: 3),
    ));
    final staticBefore = programSnapshot(session);
    c.setMixer('A1', 'gain', -3);
    expect(c.evaluateTimelineMix()!.planes.first[100],
        closeTo(0.5 * amp(-9), 1e-9));
    expect(programSnapshot(session), staticBefore);

    final json = c.nleDocument.toJson();
    final effect = (json['effects'] as List)
        .cast<Map>()
        .firstWhere((e) => e['id'] == 'gain-clip-a1');
    effect['keyframes'] = [gainKey('k0', 0, 1, -12, 'hold')];
    c.bindNleDocument(doc.ProjectDocument.fromJson(json));
    final keyedBefore = programSnapshot(session);
    expect(c.evaluateTimelineMix()!.planes.first[100],
        closeTo(0.5 * amp(-15), 1e-9));
    expect(programSnapshot(session), keyedBefore);
    expect(session.clips.single.gainDb, -6);
  });

  test('T4 each clip uses its own linear and hold automation in its interval', () {
    final session = fixtureSession([
      fixtureClip('clip-a1', 'A1', startUs: 500000, durationUs: 1000000,
          sourceInUs: 250000, rate: 2, gainDb: -3),
      fixtureClip('a-second', 'A1', startUs: 1500000, durationUs: 500000),
    ]);
    final c = session.professional;
    c.pcm['clip-a1'] = tone(0.5, frames: 144000);
    c.pcm['a-second'] = tone(0.5, frames: 24000);
    final json = withGain(c.nleDocument.toJson(), keyframes: [
      gainKey('k0', 0, 1, 0, 'hold'),
      gainKey('k1', 1, 4, -12, 'linear'),
      gainKey('k2', 3, 4, 0, 'hold'),
    ]);
    final second = jsonDecode(jsonEncode(
      (json['effects'] as List).last,
    )) as Map<String, dynamic>;
    second['id'] = 'gain-a-second';
    second['owner'] = {'kind': 'clip', 'id': 'a-second'};
    second['keyframes'] = [gainKey('s0', 0, 1, -6, 'hold')];
    (json['effects'] as List).add(second);
    for (final seq in json['sequences'] as List) {
      for (final track in (seq as Map)['tracks'] as List) {
        for (final item in (track as Map)['items'] as List) {
          if (item is Map && item['id'] == 'a-second') {
            item['effectIds'] = ['gain-a-second'];
          }
        }
      }
    }
    c.bindNleDocument(doc.ProjectDocument.fromJson(json));
    final out = c.evaluateTimelineMix()!.planes.first;
    int at(double seconds) => (seconds * 48000).round();
    expect(out[at(0.25)], 0);
    expect(out[at(0.5)], closeTo(0.5, 1e-9));
    expect(out[at(0.7)], closeTo(0.5, 1e-9));
    expect(out[at(0.75)], closeTo(0.5 * amp(-12), 1e-9));
    expect(out[at(1.0)], closeTo(0.5 * amp(-6), 1e-9));
    expect(out[at(1.25)], closeTo(0.5, 1e-9));
    expect(out[at(1.5)], closeTo(0.5 * amp(-6), 1e-9));
    expect(out[at(1.9)], closeTo(0.5 * amp(-6), 1e-9));
  });

  test('T4 pan and dual-path ducking affect the timeline mix', () {
    final session = fixtureSession([
      fixtureClip('clip-a1', 'A1'),
      fixtureClip('voice', 'A2', startUs: 500000, durationUs: 500000),
    ]);
    final c = session.professional;
    c.pcm['clip-a1'] = tone(0.2);
    c.pcm['voice'] = tone(0.4, frames: 24000);
    c.setMixer('A1', 'pan', -1);
    var mixed = c.evaluateTimelineMix()!;
    expect(mixed.planes[0][1000], closeTo(0.2, 1e-9));
    expect(mixed.planes[1][1000], closeTo(0, 1e-9));
    c.setMixer('A1', 'pan', 1);
    mixed = c.evaluateTimelineMix()!;
    expect(mixed.planes[0][1000], closeTo(0, 1e-9));
    expect(mixed.planes[1][1000], closeTo(0.2, 1e-9));
    c.setMixer('A1', 'pan', 0);
    final plain = c.evaluateTimelineMix()!;
    c.duck(true);
    final ducked = c.evaluateTimelineMix()!;
    expect(ducked.planes[0][1000], closeTo(plain.planes[0][1000], 1e-9));
    expect(ducked.planes[0][46000], lessThan(plain.planes[0][46000] - 0.05));
    expect(ducked.planes[0][46000] - 0.4, closeTo(0.2 * amp(-9), 0.01));
    c.duck(false);
    expect(c.evaluateTimelineMix()!.planes, plain.planes);
  });

  test('T4 mixer parameters are undoable and saved with the project', () {
    final session = fixtureSession([fixtureClip('clip-a1', 'A1')]);
    final c = session.professional;
    const values = <String, double>{
      'eqLowFreq': 120, 'eqLowGain': 3, 'eqLowQ': 0.8,
      'eqMidFreq': 1200, 'eqMidGain': -3, 'eqMidQ': 1.2,
      'eqHighFreq': 7000, 'eqHighGain': 2, 'eqHighQ': 0.9,
      'compThreshold': -24, 'compRatio': 3,
      'compAttack': 5, 'compRelease': 120,
      'gateThreshold': -40,
    };
    for (final entry in values.entries) {
      final before = session.undoDepth;
      c.setMixer('A1', entry.key, entry.value);
      expect(session.undoDepth, before + 1);
      expect((c.data['mixer'] as Map)['A1'][entry.key], entry.value);
      session.undo();
      final mixer = c.data['mixer'];
      final row = mixer is Map ? mixer['A1'] : null;
      expect(row is Map ? row[entry.key] : null, isNull);
      session.redo();
      expect((c.data['mixer'] as Map)['A1'][entry.key], entry.value);
    }
    c.pcmLoader = null;
    c.setMixer('A1', 'gain', -4);
    final saved = jsonDecode(jsonEncode(session.toProjectJson()))
        as Map<String, dynamic>;
    final restored = DesktopWorkbenchSession();
    addTearDown(restored.dispose);
    expect(restored.restoreProjectJson(saved), isTrue);
    final row = (restored.professional.data['mixer'] as Map)['A1'] as Map;
    for (final entry in values.entries) {
      expect(row[entry.key], entry.value);
    }
    expect(row['gain'], -4);
  });

  test('T4 bypassing each effect returns the unprocessed signal', () {
    final session = fixtureSession([fixtureClip('clip-a1', 'A1')]);
    final c = session.professional;
    c.pcm['clip-a1'] = sine(amplitude: 0.5, frames: 4800);
    final plain = c.evaluateTimelineMix()!.planes;
    c.setMixer('A1', 'eqMidGain', 9);
    c.setMixer('A1', 'compThreshold', -30);
    c.setMixer('A1', 'gateThreshold', -3);
    for (final key in ['eq', 'compressor', 'gate']) {
      c.setMixer('A1', key, true);
      final processed = c.evaluateTimelineMix()!.planes;
      var difference = 0.0;
      for (var i = 0; i < 4800; i++) {
        difference = math.max(
          difference,
          (processed[0][i] - plain[0][i]).abs(),
        );
      }
      expect(difference, greaterThan(1e-4), reason: key);
      c.setMixer('A1', key, false);
      expect(c.evaluateTimelineMix()!.planes, plain, reason: key);
    }
  });

  test('T6 two-pass analysis uses current mix and preserves manual gains', () {
    final session = fixtureSession([
      fixtureClip('clip-a1', 'A1', gainDb: -3),
    ]);
    final c = session.professional;
    c.pcm['clip-a1'] = sine(amplitude: 0.1);
    c.setMixer('A1', 'gain', -2);
    final before = programSnapshot(session);
    final initial = c.evaluateTimelineMix()!;
    c.runMixerTwoPassLufs();
    expect(c.mixerTwoPassBuffer, isNull);

    c.setMixerTwoPassEnabled(true);
    c.setMixerTwoPassTarget(-23);
    c.setMixer('A1', 'gain', -6);
    c.runMixerTwoPassLufs();
    final meter = audio.LoudnessMeter();
    final current = c.timelineMixBuffer!;
    expect(current.planes[0][12], closeTo(initial.planes[0][12] * amp(-4), 1e-9));
    final first = meter.analyze(current).integratedLufs!;
    final second = meter.analyze(c.mixerTwoPassBuffer!).integratedLufs!;
    expect(second, closeTo(-23, 0.2));
    expect(c.mixerTwoPassNote, contains('第一遍=${first.toStringAsFixed(2)} LUFS'));

    c.setMixerTwoPassTarget(-14);
    c.pcm['clip-a1'] = audio.AudioBuffer(
      sampleRate: 48000,
      planes: [
        [for (var i = 0; i < 48000; i++) i % 12000 == 0 ? 0.95 : 0.01],
        [for (var i = 0; i < 48000; i++) i % 12000 == 0 ? 0.95 : 0.01],
      ],
    );
    c.setMixer('A1', 'gain', 0);
    c.runMixerTwoPassLufs();
    final limited = meter.analyze(c.mixerTwoPassBuffer!);
    expect(limited.truePeakDbTp, isNotNull);
    expect(limited.truePeakDbTp!, lessThanOrEqualTo(-1.0 + 1e-6));
    expect(programSnapshot(session), before);
    expect(session.clips.single.gainDb, -3);

    c.setMixerTwoPassEnabled(false);
    expect(c.mixerTwoPassBuffer, isNull);
    c.pcm.clear();
    c.setMixerTwoPassEnabled(true);
    c.runMixerTwoPassLufs();
    expect(c.mixerTwoPassBuffer, isNull);
    expect(c.mixerTwoPassNote, '无 PCM 解码委托；峰值缓存不能还原真实 PCM');
  });

  testWidgets('T5 T7 mixer page disables beats without loader and shows selected automation', (tester) async {
    final session = fixtureSession([
      fixtureClip('clip-a1', 'A1'),
      fixtureClip('b-first', 'A2'),
    ]);
    final c = session.professional;
    c.bindNleDocument(doc.ProjectDocument.fromJson(
      withGain(c.nleDocument.toJson(), keyframes: [
        gainKey('k0', 1, 4, -6, 'hold'),
      ]),
    ));
    c.pcmLoader = null;
    session.selectClip('clip-a1');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AnimatedBuilder(
          animation: session,
          builder: (context, _) => ProfessionalInspector(
            controller: c,
            tab: '混音',
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final detect = tester.widget<OutlinedButton>(
      find.byKey(const Key('pro-detect-beats')),
    );
    expect(detect.onPressed, isNull);
    expect(find.text('未生成 PCM，未创建任何节拍候选'), findsOneWidget);
    expect(find.byKey(const Key('d5-automation-A1')), findsOneWidget);
    expect(find.textContaining('clip-a1 @片段内 0.250s -6dB hold'), findsOneWidget);
    expect(find.byKey(const Key('d5-automation-A2')), findsNothing);

    session.selectClip('b-first');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('d5-automation-A1')), findsNothing);
    expect(find.byKey(const Key('d5-automation-A2')), findsOneWidget);

    enableLoader(c);
    session.bumpClosedItems();
    await tester.pumpAndSettle();
    expect(
      tester.widget<OutlinedButton>(find.byKey(const Key('pro-detect-beats'))).onPressed,
      isNotNull,
    );
  });

  testWidgets('T6 demo planner widgets show honesty labels without undo entries', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    final before = session.undoDepth;
    final dataBefore = jsonEncode(c.data);
    c.compileAutoDucking();
    c.planLoudnessConform();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              ...phase15AutoDuckingWidgets(c),
              ...phase21LoudnessConformWidgets(c),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(
      find.text('演示规划（固定 6.0 秒示例与 1.5–3.5 秒语音区间，不读取真实片段 PCM）'),
      findsOneWidget,
    );
    expect(find.text('演示测量预设（非真实 PCM 响度）'), findsOneWidget);
    expect(session.undoDepth, before);
    expect(jsonEncode(c.data), dataBefore);
  });
}
