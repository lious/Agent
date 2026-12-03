import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  var previous = -1;
  for (final key in keys) {
    final token = '"$key"';
    final index = encoded.indexOf(token);
    expect(index, greaterThan(-1), reason: 'missing key $key in $encoded');
    expect(index, greaterThan(previous), reason: 'key order broke at $key');
    previous = index;
  }
}

Map<String, Object?> decodeMap(String encoded) {
  return jsonDecode(encoded) as Map<String, Object?>;
}

void expectCanonicalRoundTrip(
  String encoded,
  List<String> keys,
  String Function(Map<String, Object?> json) restore,
) {
  expectKeyOrder(encoded, keys);
  expect(restore(decodeMap(encoded)), encoded);
  expect(restore(decodeMap(restore(decodeMap(encoded)))), encoded);
}

List<StemTrackInput> sampleTracks({
  bool includeAmbience = false,
  bool withNominals = true,
}) {
  return [
    StemTrackInput(
      id: 'vox',
      inputIndex: 0,
      role: AudioStemRole.dialogue,
      nominalPeakDb: withNominals ? -2.0 : null,
      nominalRmsDb: withNominals ? -5.0 : null,
    ),
    StemTrackInput(
      id: 'bed',
      inputIndex: 1,
      role: AudioStemRole.music,
      nominalPeakDb: withNominals ? -10.0 : null,
      nominalRmsDb: withNominals ? -13.0 : null,
    ),
    StemTrackInput(
      id: 'hit',
      inputIndex: 2,
      role: AudioStemRole.sfx,
      nominalPeakDb: withNominals ? -8.0 : null,
      nominalRmsDb: withNominals ? -20.0 : null,
    ),
    if (includeAmbience)
      StemTrackInput(
        id: 'room',
        inputIndex: 3,
        role: AudioStemRole.ambience,
        nominalPeakDb: withNominals ? -18.0 : null,
        nominalRmsDb: withNominals ? -22.0 : null,
      ),
  ];
}

void main() {
  const planner = StemMasteringPlanner();

  group('AudioStemRole', () {
    test('wire strings and bilingual names are stable', () {
      expect(AudioStemRole.catalog, hasLength(4));
      expect(AudioStemRole.catalog.map((role) => role.id).toList(), [
        'dialogue',
        'music',
        'sfx',
        'ambience',
      ]);
      expect(AudioStemRole.dialogue.nameZh, '对白');
      expect(AudioStemRole.dialogue.nameEn, 'Dialogue');
      expect(AudioStemRole.music.nameZh, '音乐');
      expect(AudioStemRole.sfx.nameEn, 'SFX');
      expect(AudioStemRole.ambience.nameZh, '环境声');
      expect(AudioStemRole.dialogue.includedInMusicAndEffects, isFalse);
      expect(AudioStemRole.music.includedInMusicAndEffects, isTrue);
      expect(AudioStemRole.fromId('sfx'), AudioStemRole.sfx);
      expect(() => AudioStemRole.fromId('vocal'), throwsArgumentError);
    });
  });

  group('StemMixTemplate', () {
    test('four catalogued presets keep stable ids and bilingual names', () {
      expect(StemMixTemplate.catalog, hasLength(4));
      expect(StemMixTemplate.catalog.map((template) => template.id).toList(), [
        'youtube_creator_mix',
        'podcast_dialogue_first',
        'cinematic_trailer_wide',
        'short_form_punchy',
      ]);
      expect(StemMixTemplate.youtubeCreatorMix.nameZh, 'YouTube 创作者混音');
      expect(StemMixTemplate.youtubeCreatorMix.nameEn, 'YouTube Creator Mix');
      expect(StemMixTemplate.podcastDialogueFirst.nameZh, '播客人声优先');
      expect(StemMixTemplate.podcastDialogueFirst.nameEn, 'Podcast Dialogue First');
      expect(StemMixTemplate.cinematicTrailerWide.nameZh, '电影预告宽声场');
      expect(StemMixTemplate.cinematicTrailerWide.nameEn, 'Cinematic Trailer Wide');
      expect(StemMixTemplate.shortFormPunchy.nameZh, '短视频强冲击');
      expect(StemMixTemplate.shortFormPunchy.nameEn, 'Short Form Punchy');
      expect(StemMixTemplate.youtubeCreatorMix.masterTruePeakCeilingDbTp, -1.0);
      expect(StemMixTemplate.podcastDialogueFirst.masterTruePeakCeilingDbTp, -1.5);
      expect(StemMixTemplate.shortFormPunchy.masterGainDb, 1.0);
      for (final template in StemMixTemplate.catalog) {
        expect(StemMixTemplate.fromId(template.id), template);
        expect(template.channels, hasLength(4));
        expect(
          template.channels.map((rule) => rule.role).toList(),
          AudioStemRole.values,
        );
        expect(
          template.masterTruePeakCeilingDbTp,
          inInclusiveRange(-24.0, 0.0),
        );
        expect(
          template.masterLimiterLimitLinear,
          closeTo(math.pow(10, template.masterTruePeakCeilingDbTp / 20), 1e-12),
        );
        expect(
          template.masterLimiterLimitLinear,
          inInclusiveRange(0.0625, 1.0),
        );
      }
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      for (final template in StemMixTemplate.catalog) {
        final encoded = template.toCanonicalJson();
        expectCanonicalRoundTrip(
          encoded,
          StemMixTemplate.jsonKeys,
          (json) => StemMixTemplate.fromJson(json).toCanonicalJson(),
        );
        expect(StemMixTemplate.fromJson(decodeMap(encoded)), template);
        final firstChannel = template.channels.first.toCanonicalJson();
        expectCanonicalRoundTrip(
          firstChannel,
          StemChannelRule.jsonKeys,
          (json) => StemChannelRule.fromJson(json).toCanonicalJson(),
        );
      }
    });

    test('rejects incomplete, duplicate, or inverted filter rules', () {
      expect(
        () => StemMixTemplate(
          id: 'bad',
          nameZh: '坏',
          nameEn: 'Bad',
          masterTruePeakCeilingDbTp: -1.0,
          channels: [
            StemChannelRule(role: AudioStemRole.dialogue, gainDb: 0),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => StemChannelRule(
          role: AudioStemRole.music,
          gainDb: 0,
          highPassHz: 8000,
          lowPassHz: 200,
        ),
        throwsArgumentError,
      );
      expect(
        () => StemChannelRule(role: AudioStemRole.sfx, gainDb: 0, pan: 1.5),
        throwsArgumentError,
      );
      expect(() => StemMixTemplate.fromId('missing'), throwsArgumentError);
    });

    test('custom templates with disabled filters round-trip nulls', () {
      final template = StemMixTemplate(
        id: 'custom_dry',
        nameZh: '自定义干声',
        nameEn: 'Custom Dry',
        masterTruePeakCeilingDbTp: -0.5,
        masterGainDb: -1.0,
        channels: [
          for (final role in AudioStemRole.values)
            StemChannelRule(role: role, gainDb: 0, pan: 0),
        ],
      );
      final encoded = template.toCanonicalJson();
      expect(encoded, contains('"highPassHz":null'));
      expect(encoded, contains('"lowPassHz":null'));
      expectCanonicalRoundTrip(
        encoded,
        StemMixTemplate.jsonKeys,
        (json) => StemMixTemplate.fromJson(json).toCanonicalJson(),
      );
      expect(StemMixTemplate.fromJson(decodeMap(encoded)), template);
    });
  });

  group('StemTrackInput', () {
    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final track = StemTrackInput(
        id: 'vox',
        inputIndex: 0,
        role: AudioStemRole.dialogue,
        gainOffsetDb: 1.0,
        panOffset: -0.25,
        muted: false,
        nominalPeakDb: -2.0,
        nominalRmsDb: -5.0,
      );
      final encoded = track.toCanonicalJson();
      expectCanonicalRoundTrip(
        encoded,
        StemTrackInput.jsonKeys,
        (json) => StemTrackInput.fromJson(json).toCanonicalJson(),
      );
      expect(StemTrackInput.fromJson(decodeMap(encoded)), track);
    });

    test('optional nominals and default offsets round-trip', () {
      final track = StemTrackInput(
        id: 'bed',
        inputIndex: 1,
        role: AudioStemRole.music,
      );
      final encoded = track.toCanonicalJson();
      expect(encoded, contains('"gainOffsetDb":0.0'));
      expect(encoded, contains('"nominalPeakDb":null'));
      expect(StemTrackInput.fromJson(decodeMap(encoded)), track);
    });

    test('rejects empty ids, negative indexes, and RMS above peak', () {
      expect(
        () => StemTrackInput(id: '', inputIndex: 0, role: AudioStemRole.sfx),
        throwsArgumentError,
      );
      expect(
        () => StemTrackInput(id: 'x', inputIndex: -1, role: AudioStemRole.sfx),
        throwsArgumentError,
      );
      expect(
        () => StemTrackInput(
          id: 'x',
          inputIndex: 0,
          role: AudioStemRole.sfx,
          nominalPeakDb: -12,
          nominalRmsDb: -6,
        ),
        throwsArgumentError,
      );
    });
  });

  group('StemMasteringPlanner graphs', () {
    test('Full Master compiles highpass/lowpass, volume, amix and alimiter', () {
      final graph = planner.compileFullMaster(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: sampleTracks(),
      );
      expect(graph.kind, CompiledStemMixKind.fullMaster);
      expect(graph.outputPad, 'master');
      expect(graph.isEmpty, isFalse);
      expect(graph.includedTrackIds, ['vox', 'bed', 'hit']);
      expect(graph.filterGraph, contains('[0:a]highpass=f=80.0,volume=1.5dB[t0]'));
      expect(
        graph.filterGraph,
        contains('[1:a]highpass=f=40.0,lowpass=f=16000.0,volume=-6.0dB[t1]'),
      );
      expect(
        graph.filterGraph,
        contains('[2:a]highpass=f=80.0,lowpass=f=16000.0,volume=-1.0dB[t2]'),
      );
      expect(
        graph.filterGraph,
        contains('amix=inputs=3:duration=longest:normalize=0'),
      );
      expect(graph.filterGraph, isNot(contains('normalize=1')));
      expect(
        graph.filterGraph,
        contains('alimiter=limit=0.89125094:level=false:latency=true[master]'),
      );
      expect(graph.filterGraph, isNot(contains('pan=')));
      expect(
        graph.filterGraph,
        '[0:a]highpass=f=80.0,volume=1.5dB[t0];'
        '[1:a]highpass=f=40.0,lowpass=f=16000.0,volume=-6.0dB[t1];'
        '[2:a]highpass=f=80.0,lowpass=f=16000.0,volume=-1.0dB[t2];'
        '[t0][t1][t2]amix=inputs=3:duration=longest:normalize=0,'
        'alimiter=limit=0.89125094:level=false:latency=true[master]',
      );
    });

    test('single active stem skips amix and still applies the limiter', () {
      final graph = planner.compileFullMaster(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: [
          StemTrackInput(id: 'vox', inputIndex: 0, role: AudioStemRole.dialogue),
        ],
      );
      expect(graph.filterGraph, isNot(contains('amix=')));
      expect(
        graph.filterGraph,
        '[0:a]highpass=f=80.0,volume=1.5dB,'
        'alimiter=limit=0.89125094:level=false:latency=true[master]',
      );
    });

    test('centre pan is skipped and non-zero pan uses constant-power law', () {
      final graph = planner.compileFullMaster(
        template: StemMixTemplate.cinematicTrailerWide,
        tracks: [
          StemTrackInput(id: 'hit', inputIndex: 2, role: AudioStemRole.sfx),
        ],
      );
      const pan = 0.25;
      final gainL = math.sqrt(2) * math.cos((pan + 1) * math.pi / 4);
      final gainR = math.sqrt(2) * math.sin((pan + 1) * math.pi / 4);
      expect(graph.filterGraph, contains('pan=stereo|'));
      expect(graph.filterGraph, contains('c0='));
      expect(graph.filterGraph, contains('*c0|c1='));
      expect(graph.filterGraph, contains('*c1,'));
      final match = RegExp(
        r'pan=stereo\|c0=([0-9.]+)\*c0\|c1=([0-9.]+)\*c1',
      ).firstMatch(graph.filterGraph);
      expect(match, isNotNull);
      expect(double.parse(match!.group(1)!), closeTo(gainL, 1e-8));
      expect(double.parse(match.group(2)!), closeTo(gainR, 1e-8));
      expect(graph.filterGraph, startsWith('[2:a]highpass=f=50.0,pan=stereo|'));
    });

    test('M&E drops dialogue and keeps music / sfx / ambience', () {
      final graph = planner.compileMusicAndEffects(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: sampleTracks(includeAmbience: true),
      );
      expect(graph.kind, CompiledStemMixKind.musicAndEffects);
      expect(graph.outputPad, 'me');
      expect(graph.isEmpty, isFalse);
      expect(graph.includedTrackIds, ['bed', 'hit', 'room']);
      expect(graph.includedRoles, isNot(contains(AudioStemRole.dialogue)));
      expect(graph.filterGraph, isNot(contains('[0:a]')));
      expect(graph.filterGraph, contains('[1:a]'));
      expect(graph.filterGraph, contains('[2:a]'));
      expect(graph.filterGraph, contains('[3:a]'));
      expect(
        graph.filterGraph,
        contains('amix=inputs=3:duration=longest:normalize=0'),
      );
      expect(graph.filterGraph, endsWith('[me]'));
      expect(
        graph.filterGraph,
        contains('alimiter=limit=0.89125094:level=false:latency=true[me]'),
      );
    });

    test('all-dialogue M&E is a documented silent duration-matched bus', () {
      final graph = planner.compileMusicAndEffects(
        template: StemMixTemplate.podcastDialogueFirst,
        tracks: [
          StemTrackInput(id: 'vox-a', inputIndex: 2, role: AudioStemRole.dialogue),
          StemTrackInput(id: 'vox-b', inputIndex: 5, role: AudioStemRole.dialogue),
        ],
      );
      expect(graph.isEmpty, isTrue);
      expect(graph.includedTrackIds, isEmpty);
      // Lowest input index is used so duration / sample-rate follow input 2.
      expect(
        graph.filterGraph,
        '[2:a]volume=0,alimiter=limit=0.84139514:level=false:latency=true[me]',
      );
      expect(graph.filterGraph, isNot(contains('anullsrc')));
    });

    test('muted stems are omitted and all-muted Full Master is silent', () {
      final tracks = [
        StemTrackInput(
          id: 'vox',
          inputIndex: 0,
          role: AudioStemRole.dialogue,
          muted: true,
        ),
        StemTrackInput(id: 'bed', inputIndex: 1, role: AudioStemRole.music),
      ];
      final full = planner.compileFullMaster(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: tracks,
      );
      expect(full.includedTrackIds, ['bed']);
      expect(full.filterGraph, isNot(contains('[0:a]')));
      expect(full.filterGraph, startsWith('[1:a]'));
      expect(full.filterGraph, isNot(contains('amix=')));

      final silent = planner.compileFullMaster(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: [
          tracks.first,
          tracks.last.copyWith(muted: true),
        ],
      );
      expect(silent.isEmpty, isTrue);
      expect(silent.filterGraph, startsWith('[0:a]volume=0,alimiter='));
    });

    test('gain and pan offsets are applied and out-of-range pan is rejected', () {
      final graph = planner.compileStemExport(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: [
          StemTrackInput(
            id: 'vox',
            inputIndex: 0,
            role: AudioStemRole.dialogue,
            gainOffsetDb: -1.5,
            panOffset: 0.2,
          ),
        ],
        trackId: 'vox',
      );
      // Template dialogue gain is +1.5; offset −1.5 cancels the volume filter.
      expect(graph.filterGraph, isNot(contains('volume=')));
      expect(graph.filterGraph, contains('pan=stereo|'));
      expect(
        () => planner.compileFullMaster(
          template: StemMixTemplate.cinematicTrailerWide,
          tracks: [
            StemTrackInput(
              id: 'hit',
              inputIndex: 0,
              role: AudioStemRole.sfx,
              panOffset: 0.9, // template pan is already +0.25
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('stem export by role or id applies the limiter guard', () {
      final byRole = planner.compileStemExport(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: sampleTracks(),
        role: AudioStemRole.music,
      );
      expect(byRole.kind, CompiledStemMixKind.stemExport);
      expect(byRole.outputPad, 'stem');
      expect(byRole.includedTrackIds, ['bed']);
      expect(
        byRole.filterGraph,
        '[1:a]highpass=f=40.0,lowpass=f=16000.0,volume=-6.0dB,'
        'alimiter=limit=0.89125094:level=false:latency=true[stem]',
      );

      final byId = planner.compileStemExport(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: sampleTracks(),
        trackId: 'hit',
      );
      expect(byId.includedTrackIds, ['hit']);
      expect(byId.filterGraph, contains('[2:a]'));
      expect(byId.filterGraph, endsWith('[stem]'));

      expect(
        () => planner.compileStemExport(
          template: StemMixTemplate.youtubeCreatorMix,
          tracks: sampleTracks(),
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.compileStemExport(
          template: StemMixTemplate.youtubeCreatorMix,
          tracks: sampleTracks(),
          role: AudioStemRole.music,
          trackId: 'bed',
        ),
        throwsArgumentError,
      );

      final missing = planner.compileStemExport(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: sampleTracks(),
        role: AudioStemRole.ambience,
      );
      expect(missing.isEmpty, isTrue);
      expect(missing.filterGraph, startsWith('[0:a]volume=0,'));
    });

    test('short-form preset inserts master gain before alimiter', () {
      final graph = planner.compileFullMaster(
        template: StemMixTemplate.shortFormPunchy,
        tracks: [
          StemTrackInput(id: 'vox', inputIndex: 0, role: AudioStemRole.dialogue),
        ],
      );
      expect(
        graph.filterGraph,
        contains('volume=2.0dB,volume=1.0dB,alimiter=limit=0.89125094'),
      );
    });

    test('podcast ceiling uses the -1.5 dBTP linear limit', () {
      final graph = planner.compileFullMaster(
        template: StemMixTemplate.podcastDialogueFirst,
        tracks: sampleTracks(),
      );
      expect(
        graph.filterGraph,
        contains('alimiter=limit=0.84139514:level=false:latency=true[master]'),
      );
    });

    test('compile is deterministic and planPreset matches plan', () {
      final tracks = sampleTracks(includeAmbience: true);
      final first = planner.plan(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: tracks,
      );
      final second = planner.planPreset(
        templateId: 'youtube_creator_mix',
        tracks: tracks,
      );
      expect(second.fullMaster.filterGraph, first.fullMaster.filterGraph);
      expect(
        second.musicAndEffects.filterGraph,
        first.musicAndEffects.filterGraph,
      );
      expect(second.toCanonicalJson(), first.toCanonicalJson());
      expect(
        planner
            .compileFullMaster(
              template: StemMixTemplate.youtubeCreatorMix,
              tracks: tracks,
            )
            .filterGraph,
        first.fullMaster.filterGraph,
      );
    });

    test('duplicate track ids or input indexes are rejected', () {
      expect(
        () => planner.plan(
          template: StemMixTemplate.youtubeCreatorMix,
          tracks: [
            StemTrackInput(id: 'vox', inputIndex: 0, role: AudioStemRole.dialogue),
            StemTrackInput(id: 'vox', inputIndex: 1, role: AudioStemRole.music),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.plan(
          template: StemMixTemplate.youtubeCreatorMix,
          tracks: [
            StemTrackInput(id: 'a', inputIndex: 0, role: AudioStemRole.dialogue),
            StemTrackInput(id: 'b', inputIndex: 0, role: AudioStemRole.music),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.plan(
          template: StemMixTemplate.youtubeCreatorMix,
          tracks: const [],
        ),
        throwsArgumentError,
      );
    });
  });

  group('StemMasteringAuditReport', () {
    test('hot stems report high clipping risk and limiter reduction', () {
      final report = planner.audit(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: sampleTracks(),
      );
      // youtube gains: dialogue -2+1.5=-0.5, music -10-6=-16, sfx -8-1=-9
      final dialogue = math.pow(10, -0.5 / 20).toDouble();
      final music = math.pow(10, -16.0 / 20).toDouble();
      final sfx = math.pow(10, -9.0 / 20).toDouble();
      final mixPeak = 20 * math.log(dialogue + music + sfx) / math.ln10;
      expect(report.estimatedMixPeakDb, closeTo(mixPeak, 1e-7));
      expect(report.masterTruePeakCeilingDbTp, -1.0);
      expect(report.headroomDb, closeTo(-1.0 - mixPeak, 1e-7));
      expect(report.estimatedLimiterReductionDb, closeTo(mixPeak + 1.0, 1e-7));
      expect(report.estimatedLimiterReductionDb, greaterThan(3.0));
      expect(report.clippingRisk, StemClippingRisk.high);
      expect(report.status, StemMasteringStatus.fail);
      expect(
        report.findings.map((finding) => finding.code),
        contains('clipping_risk_high'),
      );
      expect(report.dialogueClarityDb, closeTo((-0.5) - (-16.0), 1e-9));
      expect(report.activeStemCount, 3);
      expect(report.assumedNominalPeaks, isFalse);
    });

    test('quiet stems with headroom pass at low clipping risk', () {
      final report = planner.audit(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: [
          StemTrackInput(
            id: 'vox',
            inputIndex: 0,
            role: AudioStemRole.dialogue,
            nominalPeakDb: -18,
            nominalRmsDb: -22,
          ),
          StemTrackInput(
            id: 'bed',
            inputIndex: 1,
            role: AudioStemRole.music,
            nominalPeakDb: -24,
            nominalRmsDb: -28,
          ),
        ],
      );
      expect(report.clippingRisk, StemClippingRisk.low);
      expect(report.status, StemMasteringStatus.pass);
      expect(report.estimatedLimiterReductionDb, 0);
      expect(report.headroomDb, greaterThanOrEqualTo(3.0));
      expect(report.findings, isEmpty);
    });

    test('missing nominal peaks are assumed at 0 dBFS and warn', () {
      final report = planner.audit(
        template: StemMixTemplate.podcastDialogueFirst,
        tracks: sampleTracks(withNominals: false),
      );
      expect(report.assumedNominalPeaks, isTrue);
      expect(
        report.findings.map((finding) => finding.code),
        contains('nominal_peaks_assumed'),
      );
    });

    test('buried dialogue fails the clarity check', () {
      final report = planner.audit(
        template: StemMixTemplate(
          id: 'music_heavy',
          nameZh: '音乐偏重',
          nameEn: 'Music Heavy',
          masterTruePeakCeilingDbTp: -1.0,
          channels: [
            StemChannelRule(role: AudioStemRole.dialogue, gainDb: -12),
            StemChannelRule(role: AudioStemRole.music, gainDb: 0),
            StemChannelRule(role: AudioStemRole.sfx, gainDb: -20),
            StemChannelRule(role: AudioStemRole.ambience, gainDb: -20),
          ],
        ),
        tracks: [
          StemTrackInput(
            id: 'vox',
            inputIndex: 0,
            role: AudioStemRole.dialogue,
            nominalPeakDb: -6,
            nominalRmsDb: -10,
          ),
          StemTrackInput(
            id: 'bed',
            inputIndex: 1,
            role: AudioStemRole.music,
            nominalPeakDb: -6,
            nominalRmsDb: -10,
          ),
        ],
      );
      expect(report.dialogueClarityDb, lessThan(0));
      expect(report.status, StemMasteringStatus.fail);
      expect(
        report.findings.map((finding) => finding.code),
        contains('dialogue_buried'),
      );
    });

    test('all-muted session fails with no_active_stems', () {
      final report = planner.audit(
        template: StemMixTemplate.youtubeCreatorMix,
        tracks: [
          StemTrackInput(
            id: 'vox',
            inputIndex: 0,
            role: AudioStemRole.dialogue,
            muted: true,
            nominalPeakDb: -2,
          ),
        ],
      );
      expect(report.activeStemCount, 0);
      expect(report.status, StemMasteringStatus.fail);
      expect(
        report.findings.map((finding) => finding.code),
        contains('no_active_stems'),
      );
    });
  });

  group('StemMasteringPlan JSON', () {
    test('plan, graphs and audit round-trip with fixed key order', () {
      final plan = planner.plan(
        template: StemMixTemplate.cinematicTrailerWide,
        tracks: sampleTracks(includeAmbience: true),
      );
      final encoded = plan.toCanonicalJson();
      expectCanonicalRoundTrip(
        encoded,
        StemMasteringPlan.jsonKeys,
        (json) => StemMasteringPlan.fromJson(json).toCanonicalJson(),
      );
      expect(StemMasteringPlan.fromJson(decodeMap(encoded)), plan);
      expectCanonicalRoundTrip(
        plan.fullMaster.toCanonicalJson(),
        CompiledStemMixGraph.jsonKeys,
        (json) => CompiledStemMixGraph.fromJson(json).toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.musicAndEffects.toCanonicalJson(),
        CompiledStemMixGraph.jsonKeys,
        (json) => CompiledStemMixGraph.fromJson(json).toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.audit.toCanonicalJson(),
        StemMasteringAuditReport.jsonKeys,
        (json) => StemMasteringAuditReport.fromJson(json).toCanonicalJson(),
      );
      expectKeyOrder(
        plan.audit.contributions.first.toCanonicalJson(),
        StemPeakContribution.jsonKeys,
      );
      expectKeyOrder(
        plan.resolved.first.toCanonicalJson(),
        ResolvedStemChannel.jsonKeys,
      );
    });
  });

  group('web safety and symbol isolation', () {
    test(
      'stems library sources do not import dart:io or use 64-bit literals',
      () {
        final root = Directory('packages/studio_audio_dsp/lib/src/stems');
        final fallback = Directory('lib/src/stems');
        final dir = root.existsSync() ? root : fallback;
        expect(dir.existsSync(), isTrue, reason: 'missing ${dir.path}');
        final dartFiles = dir
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList();
        expect(dartFiles, isNotEmpty);
        final forbidden = RegExp(
          r"""import\s+['\"]dart:io['\"]|0x7fffffffffffffff|1\s*<<\s*6[2-9]|922337203685477""",
        );
        for (final file in dartFiles) {
          final source = file.readAsStringSync();
          expect(
            forbidden.hasMatch(source),
            isFalse,
            reason: '${file.path} contains a web-unsafe construct',
          );
        }
      },
    );

    test('existing limiter and ducking symbols remain distinct', () {
      final limiter = AudioFxLimiterSpec(limitDb: -1.0);
      final duckSpec = AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue);
      final template = StemMixTemplate.podcastDialogueFirst;
      expect(limiter.limitDb, -1.0);
      expect(duckSpec.duckAmountDb, 12);
      expect(template.masterTruePeakCeilingDbTp, -1.5);
      expect(limiter.toFilterFragment(), isNot(template.youtubeLimiterFragment));
    });
  });
}

extension on StemMixTemplate {
  String get youtubeLimiterFragment =>
      'alimiter=limit=0.89125094:level=false:latency=true';
}
