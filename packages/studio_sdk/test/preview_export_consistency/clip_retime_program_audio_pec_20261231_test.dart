import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:test/test.dart';

Map<String, dynamic> _q(int n, [int d = 1]) => {'n': '$n', 'd': d};

Float32List _rampStereo(
  int frames, {
  double lStart = 0.05,
  double lEnd = 0.45,
  double rStart = -0.05,
  double rEnd = -0.25,
}) {
  final out = Float32List(frames * 2);
  for (var i = 0; i < frames; i++) {
    final t = frames <= 1 ? 0.0 : i / (frames - 1);
    out[i * 2] = lStart + (lEnd - lStart) * t;
    out[i * 2 + 1] = rStart + (rEnd - rStart) * t;
  }
  return out;
}

Map<String, dynamic> _audioClip({
  required String id,
  required String trackId,
  required String assetId,
  int startNum = 0,
  int startDen = 1,
  int durNum = 1,
  int durDen = 10,
  bool muted = false,
  bool enabled = true,
  String sourceKind = 'asset',
}) => {
      'id': id,
      'trackId': trackId,
      'enabled': enabled,
      'muted': muted,
      'source': {
        'kind': sourceKind,
        'id': assetId,
        'version': '1',
      },
      'timeMap': {
        'kind': 'linear',
        'rate': _q(1),
      },
      'timelineRange': {
        'start': _q(startNum, startDen),
        'duration': _q(durNum, durDen),
      },
      'sourceRange': {
        'start': _q(0, 1),
        'duration': _q(durNum, durDen),
      },
      'effectIds': <String>[],
    };

Map<String, dynamic> _baseProjectDoc({
  required List<Map<String, dynamic>> sequences,
  List<Map<String, dynamic>>? linkGroups,
  List<Map<String, dynamic>>? transitions,
  List<Map<String, dynamic>>? effects,
  List<Map<String, dynamic>>? audioBuses,
}) => {
      'rootSequenceId': sequences.first['id'],
      'assets': <Map<String, dynamic>>[],
      'sequences': sequences,
      'audioBuses': audioBuses ??
          [
            {
              'id': 'bus-master',
              'name': 'Master',
              'inputBusIds': <String>[],
              'gainDb': 0.0,
              'pan': 0.0,
              'muted': false,
              'solo': false,
              'effectIds': <String>[],
            },
          ],
      'linkGroups': linkGroups ?? <Map<String, dynamic>>[],
      'transitions': transitions ?? <Map<String, dynamic>>[],
      'effects': effects ?? <Map<String, dynamic>>[],
    };

/// Runs the exact shared evaluator plan + audio_pipeline PEC retime + mixer
/// pipeline to produce sample-exact interleaved 48 kHz Float32 stereo mix PCM.
Float32List _evaluateMixedPcm({
  required Map<String, dynamic> projectDocument,
  required bool includeEmbeddedAudioInProgramAudio,
  required Map<String, Float32List> pcmByAssetId,
  required int sampleCount,
}) {
  final planned = planProductShellProgramAudioRetime(
    projectDocument: projectDocument,
    includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
  );
  final rawCurves = projectDocument['_clipAudioGainCurvesByClipId'];
  final curves = rawCurves is Map ? rawCurves : const <String, dynamic>{};

  final segments = <Map<String, dynamic>>[];
  final pcmByIndex = <Float32List?>[];
  for (final item in planned) {
    final c = item.contribution;
    final start = sampleIndex(c.rootStart, 48000, Rounding.tiesToEven).toInt();
    final end = sampleIndex(
      c.rootStart + c.rootDuration,
      48000,
      Rounding.tiesToEven,
    ).toInt();
    final destN = end - start;
    var pcm = Float32List.fromList(pcmByAssetId[c.leafAssetId]!);
    pcm = applyPecAudioRetimeStereoPcm(
      pcm,
      destFrames: destN,
      mode: item.pecAudioRetime,
    );
    pcmByIndex.add(pcm);
    segments.add({
      'destStart': start,
      'sampleCount': destN,
      'trackId': c.rootTrackId,
      'busId': c.busId,
      'gainDb': c.composedGainDb,
      if (!c.isNested && curves[c.leafClipId] != null)
        'audioGainCurve': curves[c.leafClipId],
      'pecAudioRetime': ?item.pecAudioRetime,
    });
  }

  final seq = (projectDocument['sequences'] as List).first as Map;
  final masterId = seq['masterBusId'] as String;
  final graph = AudioBusGraph(
    [
      for (final b in projectDocument['audioBuses'] as List)
        AudioBus.fromJson(Map<String, dynamic>.from(b as Map)),
    ],
    masterId,
  );
  final out = Float32List(sampleCount * 2);
  var offset = 0;
  mixProgramAudioSegmentsWithMixerToSink(
    graph: graph,
    segments: segments,
    pcmByIndex: pcmByIndex,
    sampleCount: sampleCount,
    onBlock: (block) {
      out.setRange(offset, offset + block.length, block);
      offset += block.length;
    },
  );
  return out;
}

void main() {
  group('T3: audio.gainDb curve stays on forward local time after reverse + mute/solo/bus isolation', () {
    test('gainDb curve ramps forward in local time on reversed PCM and bus/mute/solo stay isolated', () {
      const frames = 4800; // 0.1s at 48kHz
      final pcmA = _rampStereo(frames);
      final pcmB = _rampStereo(
        frames,
        lStart: 0.1,
        lEnd: 0.1,
        rStart: -0.1,
        rEnd: -0.1,
      );

      Map<String, dynamic> makeDoc({
        required bool reverseA,
        required bool includeCurve,
        bool muteB = false,
      }) {
        final d = _baseProjectDoc(
          audioBuses: [
            {
              'id': 'bus-sub',
              'name': 'Sub',
              'inputBusIds': <String>[],
              'outputBusId': 'bus-master',
              'gainDb': 0.0,
              'pan': 0.0,
              'muted': false,
              'solo': false,
              'effectIds': <String>[],
            },
            {
              'id': 'bus-master',
              'name': 'Master',
              'inputBusIds': ['bus-sub'],
              'gainDb': 0.0,
              'pan': 0.0,
              'muted': false,
              'solo': false,
              'effectIds': <String>[],
            },
          ],
          sequences: [
            {
              'id': 'seq-root',
              'duration': _q(1, 10),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'busId': 'bus-sub',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a'),
                  ],
                },
                {
                  'id': 'A2',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': muteB,
                  'solo': false,
                  'items': [
                    _audioClip(id: 'clip-a2', trackId: 'A2', assetId: 'asset-b'),
                  ],
                },
              ],
            },
          ],
        );
        if (reverseA) {
          patchProductShellClipRetime(
            d,
            clipRetimeByClipId: const {
              'clip-a1': {'pecReverse': true},
            },
          );
        }
        if (includeCurve) {
          final gainTrack = KeyframeTrack(
            property: 'audio.gainDb',
            keys: [
              BezierKeyframe(time: 0.0, value: -24.0),
              BezierKeyframe(time: 0.1, value: 0.0),
            ],
          );
          patchProductShellClipAudioGainCurves(
            d,
            audioGainCurvesByClipId: {
              'clip-a1': gainTrack.toJson(),
            },
          );
        }
        return d;
      }

      final assets = {'asset-a': pcmA, 'asset-b': pcmB};
      final revNoCurve = _evaluateMixedPcm(
        projectDocument: makeDoc(reverseA: true, includeCurve: false, muteB: true),
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      final revCurve = _evaluateMixedPcm(
        projectDocument: makeDoc(reverseA: true, includeCurve: true, muteB: true),
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );

      // Reversed PCM at t=0 has highest amplitude (~0.45), attenuated ~0.063x by forward -24 dB
      expect(revNoCurve[0], closeTo(0.45, 1e-6));
      expect(revCurve[0], lessThan(revNoCurve[0] * 0.1));
      // At end of clip (t~0.1s), reversed PCM has lowest amplitude (~0.05), forward ~0 dB preserves it
      final lastL = (frames - 1) * 2;
      expect(revCurve[lastL], closeTo(revNoCurve[lastL], 1e-3));

      // Unmuting A2 adds exact +0.1 L / -0.1 R on top of A1 without altering A1's reverse behavior
      final bothTracks = _evaluateMixedPcm(
        projectDocument: makeDoc(reverseA: true, includeCurve: false, muteB: false),
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      expect(bothTracks[0] - revNoCurve[0], closeTo(0.1, 1e-5));
      expect(bothTracks[1] - revNoCurve[1], closeTo(-0.1, 1e-5));
    });
  });

  group('T4: Monitor vs Export sample-exact PEC, freeze precedence, embedded audio mode', () {
    test('monitor and export clone match byte-for-byte; freeze wins over reverse; embedded audio hits video clip', () {
      const frames = 4800;
      final pcmA = _rampStereo(frames);
      final assets = {'asset-a': pcmA, 'asset-v': pcmA};

      Map<String, dynamic> trackDoc() => _baseProjectDoc(
            sequences: [
              {
                'id': 'seq-root',
                'duration': _q(1, 10),
                'masterBusId': 'bus-master',
                'tracks': [
                  {
                    'id': 'A1',
                    'kind': 'audio',
                    'busId': 'bus-master',
                    'muted': false,
                    'solo': false,
                    'items': [
                      _audioClip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a'),
                    ],
                  },
                ],
              },
            ],
          );

      final monitorDoc = trackDoc();
      final exportDoc = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(trackDoc())) as Map,
      );
      patchProductShellClipRetime(
        monitorDoc,
        clipRetimeByClipId: const {
          'clip-a1': {'pecReverse': true},
        },
      );
      patchProductShellClipRetime(
        exportDoc,
        clipRetimeByClipId: const {
          'clip-a1': {'pecReverse': true},
        },
      );

      final monPcm = _evaluateMixedPcm(
        projectDocument: monitorDoc,
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      final expPcm = _evaluateMixedPcm(
        projectDocument: exportDoc,
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      expect(monPcm.buffer.asUint8List(), equals(expPcm.buffer.asUint8List()));

      // Freeze wins over reverse when both true -> exact 0.0
      final bothTrueDoc = trackDoc();
      patchProductShellClipRetime(
        bothTrueDoc,
        clipRetimeByClipId: const {
          'clip-a1': {'pecReverse': true, 'pecFreeze': true},
        },
      );
      final freezePcm = _evaluateMixedPcm(
        projectDocument: bothTrueDoc,
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      expect(freezePcm.every((s) => s == 0.0), isTrue);

      // Embedded audio mode hits video clip itself
      Map<String, dynamic> embeddedDoc({bool reverse = false}) {
        final d = _baseProjectDoc(
          sequences: [
            {
              'id': 'seq-root',
              'duration': _q(1, 10),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'V1',
                  'kind': 'video',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(id: 'clip-v1', trackId: 'V1', assetId: 'asset-v'),
                  ],
                },
              ],
            },
          ],
        );
        if (reverse) {
          patchProductShellClipRetime(
            d,
            clipRetimeByClipId: const {
              'clip-v1': {'pecReverse': true},
            },
          );
        }
        return d;
      }

      final embFwd = _evaluateMixedPcm(
        projectDocument: embeddedDoc(reverse: false),
        includeEmbeddedAudioInProgramAudio: true,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      final embRev = _evaluateMixedPcm(
        projectDocument: embeddedDoc(reverse: true),
        includeEmbeddedAudioInProgramAudio: true,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      for (var i = 0; i < frames; i++) {
        final mirror = frames - 1 - i;
        expect(embRev[i * 2], embFwd[mirror * 2]);
        expect(embRev[i * 2 + 1], embFwd[mirror * 2 + 1]);
      }
    });
  });

  group('T5: Linked audio matrix (own, unlinked, complete linkGroups inheritance, conflict)', () {
    test('unlinked video does not affect audio; linkGroup inherits; own wins; partner conflict throws CLIP_RETIME_INVALID', () {
      const frames = 2400;
      final assets = {'asset-a': _rampStereo(frames)};

      Map<String, dynamic> buildDoc({
        List<Map<String, dynamic>>? linkGroups,
        Map<String, Map<String, dynamic>>? retime,
      }) {
        final d = _baseProjectDoc(
          linkGroups: linkGroups,
          sequences: [
            {
              'id': 'seq-root',
              'duration': _q(1, 20),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'V1',
                  'kind': 'video',
                  'items': [
                    _audioClip(id: 'clip-v1', trackId: 'V1', assetId: 'asset-a', durNum: 1, durDen: 20),
                  ],
                },
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a', durNum: 1, durDen: 20),
                  ],
                },
              ],
            },
          ],
        );
        patchProductShellClipRetime(d, clipRetimeByClipId: retime);
        return d;
      }

      final fwdPcm = _evaluateMixedPcm(
        projectDocument: buildDoc(),
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );

      // 1. Unlinked (linkGroups: []): video pecReverse does NOT affect clip-a1
      final unlinkedPcm = _evaluateMixedPcm(
        projectDocument: buildDoc(
          retime: const {
            'clip-v1': {'pecReverse': true},
          },
        ),
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      expect(unlinkedPcm, equals(fwdPcm));

      // 2. Own config on clip-a1 takes effect even without linkGroup
      final ownPcm = _evaluateMixedPcm(
        projectDocument: buildDoc(
          retime: const {
            'clip-a1': {'pecReverse': true},
          },
        ),
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      expect(ownPcm[0], fwdPcm[(frames - 1) * 2]);

      // 3. Complete linkGroup inherits video pecReverse when clip-a1 has no own setting
      final linkedPcm = _evaluateMixedPcm(
        projectDocument: buildDoc(
          linkGroups: [
            {
              'id': 'lg-1',
              'anchorClipId': 'clip-v1',
              'members': [
                {'clipId': 'clip-v1', 'offset': _q(0)},
                {'clipId': 'clip-a1', 'offset': _q(0)},
              ],
              'syncPolicy': 'preserve',
            },
          ],
          retime: const {
            'clip-v1': {'pecReverse': true},
          },
        ),
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      expect(linkedPcm, equals(ownPcm));

      // 4. Own config on clip-a1 (freeze) wins over linked video (reverse)
      final ownWinsPcm = _evaluateMixedPcm(
        projectDocument: buildDoc(
          linkGroups: [
            {
              'id': 'lg-1',
              'anchorClipId': 'clip-v1',
              'members': [
                {'clipId': 'clip-v1', 'offset': _q(0)},
                {'clipId': 'clip-a1', 'offset': _q(0)},
              ],
              'syncPolicy': 'preserve',
            },
          ],
          retime: const {
            'clip-v1': {'pecReverse': true},
            'clip-a1': {'pecFreeze': true},
          },
        ),
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: assets,
        sampleCount: frames,
      );
      expect(ownWinsPcm.every((s) => s == 0.0), isTrue);

      // 5. Conflicting partners in a 3-member linkGroup throws CLIP_RETIME_INVALID
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: buildDoc(
            linkGroups: [
              {
                'id': 'lg-conflict',
                'anchorClipId': 'clip-v1',
                'members': [
                  {'clipId': 'clip-v1', 'offset': _q(0)},
                  {'clipId': 'clip-v2', 'offset': _q(0)},
                  {'clipId': 'clip-a1', 'offset': _q(0)},
                ],
                'syncPolicy': 'preserve',
              },
            ],
            retime: const {
              'clip-v1': {'pecReverse': true},
              'clip-v2': {'pecFreeze': true},
            },
          ),
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_INVALID'),
        ),
      );
    });
  });

  group('T7: Fail-closed invalid config, nested path precision (unrelated normal clip allowed), native transitions (incl. link-group inheritance)', () {
    test('invalid non-bool config throws CLIP_RETIME_INVALID', () {
      final d = _baseProjectDoc(
        sequences: [
          {
            'id': 'seq-root',
            'duration': _q(1, 40),
            'masterBusId': 'bus-master',
            'tracks': [
              {
                'id': 'A1',
                'kind': 'audio',
                'busId': 'bus-master',
                'muted': false,
                'solo': false,
                'items': [_audioClip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a', durNum: 1, durDen: 40)],
              },
            ],
          },
        ],
      );
      patchProductShellClipRetime(
        d,
        clipRetimeByClipId: const {
          'clip-a1': {'pecReverse': 'yes'},
        },
      );
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: d,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_INVALID'),
        ),
      );
    });

    test('nested path hit throws UNSUPPORTED_EDIT_TECHNIQUE; unrelated normal clip retimed alongside un-retimed nested audio SUCCEEDS', () {
      Map<String, dynamic> nestedDoc({
        Map<String, Map<String, dynamic>>? retime,
        bool nestClipEnabled = true,
      }) {
        final d = _baseProjectDoc(
          sequences: [
            {
              'id': 'seq-root',
              'duration': _q(1, 20),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(
                      id: 'clip-nest-root',
                      trackId: 'A1',
                      assetId: 'seq-child',
                      durNum: 1,
                      durDen: 20,
                      sourceKind: 'sequence',
                      enabled: nestClipEnabled,
                    ),
                  ],
                },
                {
                  'id': 'A2',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(
                      id: 'clip-normal',
                      trackId: 'A2',
                      assetId: 'asset-norm',
                      durNum: 1,
                      durDen: 20,
                    ),
                  ],
                },
              ],
            },
            {
              'id': 'seq-child',
              'version': '1',
              'duration': _q(1, 20),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'CA1',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(
                      id: 'clip-leaf-in-nest',
                      trackId: 'CA1',
                      assetId: 'asset-nest',
                      durNum: 1,
                      durDen: 20,
                    ),
                  ],
                },
              ],
            },
          ],
        );
        patchProductShellClipRetime(d, clipRetimeByClipId: retime);
        return d;
      }

      // 1. Retiming unrelated normal clip while nested audio is un-retimed MUST SUCCEED
      final plannedOk = planProductShellProgramAudioRetime(
        projectDocument: nestedDoc(
          retime: const {
            'clip-normal': {'pecReverse': true},
          },
        ),
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(plannedOk.length, 2);
      final nestEntry = plannedOk.singleWhere((e) => e.contribution.isNested);
      final normEntry = plannedOk.singleWhere((e) => !e.contribution.isNested);
      expect(nestEntry.contribution.pathClipIds, equals(['clip-nest-root', 'clip-leaf-in-nest']));
      expect(nestEntry.pecAudioRetime, isNull);
      expect(normEntry.contribution.pathClipIds, equals(['clip-normal']));
      expect(normEntry.pecAudioRetime, 'reverse');

      // 2. Retiming the root nested sequence clip throws UNSUPPORTED_EDIT_TECHNIQUE
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: nestedDoc(
            retime: const {
              'clip-nest-root': {'pecReverse': true},
            },
          ),
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE'),
        ),
      );

      // 3. Retiming the inner leaf clip inside the nested sequence throws UNSUPPORTED_EDIT_TECHNIQUE
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: nestedDoc(
            retime: const {
              'clip-leaf-in-nest': {'pecFreeze': true},
            },
          ),
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE'),
        ),
      );

      // 4. Disabled root sequence clip (enabled: false) is skipped
      final disabledOk = planProductShellProgramAudioRetime(
        projectDocument: nestedDoc(
          nestClipEnabled: false,
          retime: const {
            'clip-nest-root': {'pecReverse': true},
          },
        ),
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(disabledOk.length, 1);
      expect(disabledOk.single.contribution.leafClipId, 'clip-normal');
    });

    test('native transition (transitions & effects, direct & via linkGroup inheritance) admits pecReverse & pecFreeze', () {
      Map<String, dynamic> trDoc({
        List<Map<String, dynamic>>? transitions,
        List<Map<String, dynamic>>? effects,
        List<Map<String, dynamic>>? linkGroups,
        Map<String, Map<String, dynamic>>? retime,
      }) {
        final d = _baseProjectDoc(
          transitions: transitions,
          effects: effects,
          linkGroups: linkGroups,
          sequences: [
            {
              'id': 'seq-root',
              'duration': _q(1, 20),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'busId': 'bus-master',
                  'muted': false,
                  'solo': false,
                  'items': [
                    _audioClip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a', durNum: 1, durDen: 40),
                    _audioClip(id: 'clip-a2', trackId: 'A1', assetId: 'asset-a', startNum: 1, startDen: 40, durNum: 1, durDen: 40),
                  ],
                },
              ],
            },
          ],
        );
        patchProductShellClipRetime(d, clipRetimeByClipId: retime);
        return d;
      }

      // 1. Direct transition leg hit on transitions[]
      final directPlan = planProductShellProgramAudioRetime(
        projectDocument: trDoc(
          transitions: [
            {'id': 'tr-1', 'enabled': true, 'leftClipId': 'clip-a1', 'rightClipId': 'clip-a2'},
          ],
          retime: const {
            'clip-a1': {'pecReverse': true},
          },
        ),
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(
        directPlan.singleWhere((p) => p.contribution.leafClipId == 'clip-a1').pecAudioRetime,
        'reverse',
      );
      expect(
        directPlan.singleWhere((p) => p.contribution.leafClipId == 'clip-a2').pecAudioRetime,
        isNull,
      );

      // 2. Link-group inherited leg hit on effects[] transition
      final inheritedPlan = planProductShellProgramAudioRetime(
        projectDocument: trDoc(
          effects: [
            {
              'id': 'fx-tr-1',
              'kind': 'lumaWipe',
              'enabled': true,
              'parameters': {'leftClipId': 'clip-a1', 'rightClipId': 'clip-a2'},
            },
          ],
          linkGroups: [
            {
              'id': 'lg-tr',
              'anchorClipId': 'clip-v2',
              'members': [
                {'clipId': 'clip-v2', 'offset': _q(0)},
                {'clipId': 'clip-a2', 'offset': _q(0)},
              ],
              'syncPolicy': 'preserve',
            },
          ],
          retime: const {
            'clip-v2': {'pecFreeze': true},
          },
        ),
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(
        inheritedPlan.singleWhere((p) => p.contribution.leafClipId == 'clip-a1').pecAudioRetime,
        isNull,
      );
      expect(
        inheritedPlan.singleWhere((p) => p.contribution.leafClipId == 'clip-a2').pecAudioRetime,
        'silence',
      );
    });
  });
}
