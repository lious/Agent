import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:test/test.dart';

Map<String, dynamic> _withRetime(
  Map<String, dynamic> doc,
  Map<String, Map<String, dynamic>> retime,
) {
  final copy = jsonDecode(jsonEncode(doc)) as Map<String, dynamic>;
  patchProductShellClipRetime(copy, clipRetimeByClipId: retime);
  return copy;
}

Map<String, dynamic> _q(int n, [int d = 1]) => Q.of(n, d).toJson();

Float32List _sineStereo(int frames, {int sampleRate = 48000, double freq = 440.0}) {
  final out = Float32List(frames * 2);
  for (var i = 0; i < frames; i++) {
    final t = i / sampleRate;
    out[i * 2] = 0.5 * math.sin(2.0 * math.pi * freq * t);
    out[i * 2 + 1] = -0.25 * math.sin(2.0 * math.pi * freq * t);
  }
  return out;
}

Map<String, dynamic> _clip({
  required String id,
  required String trackId,
  required String assetId,
  int startNum = 0,
  int startDen = 1,
  int durNum = 1,
  int durDen = 10,
  int rateNum = 2,
  int rateDen = 1,
  bool muted = false,
  bool enabled = true,
  String sourceKind = 'asset',
  List<String>? effectIds,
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
        'rate': _q(rateNum, rateDen),
      },
      'timelineRange': {
        'start': _q(startNum, startDen),
        'duration': _q(durNum, durDen),
      },
      'sourceRange': {
        'start': _q(0, 1),
        'duration': _q(durNum * rateNum, durDen * rateDen),
      },
      'effectIds': effectIds ?? <String>[],
    };

Map<String, dynamic> _baseDoc({
  required List<Map<String, dynamic>> sequences,
  List<Map<String, dynamic>>? linkGroups,
  List<Map<String, dynamic>>? transitions,
  List<Map<String, dynamic>>? effects,
}) => {
      'rootSequenceId': sequences.first['id'],
      'assets': <Map<String, dynamic>>[],
      'sequences': sequences,
      'audioBuses': [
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

Float32List _runPipeline({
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
    final decodeN = sampleIndex(
      c.leafSourceDuration,
      48000,
      Rounding.tiesToEven,
    ).toInt();
    final seg = <String, dynamic>{
      'destStart': start,
      'sampleCount': destN,
      'decodeSampleCount': decodeN,
      'trackId': c.rootTrackId,
      'busId': c.busId,
      'gainDb': c.composedGainDb,
      if (!c.isNested && curves[c.leafClipId] != null)
        'audioGainCurve': curves[c.leafClipId],
      if (item.pecAudioRetime != null) 'pecAudioRetime': item.pecAudioRetime,
      if (item.pecPreservePitch) 'pecPreservePitch': true,
      ...nestedAudioSegmentFields(projectDocument, c),
    };
    final pcm = mapProgramAudioSegmentStereoPcm(
      source: Float32List.fromList(pcmByAssetId[c.leafAssetId]!),
      decodeFrames: decodeN,
      destFrames: destN,
      segment: seg,
    );
    segments.add(seg);
    pcmByIndex.add(pcm);
  }

  final graph = AudioBusGraph(
    [
      for (final b in projectDocument['audioBuses'] as List)
        AudioBus.fromJson(Map<String, dynamic>.from(b as Map)),
    ],
    'bus-master',
  );
  final out = Float32List(sampleCount * 2);
  var cursor = 0;
  mixProgramAudioSegmentsWithMixerToSink(
    graph: graph,
    segments: segments,
    pcmByIndex: pcmByIndex,
    sampleCount: sampleCount,
    onBlock: (block) {
      out.setRange(cursor, cursor + block.length, block);
      cursor += block.length;
    },
  );
  return out;
}

void main() {
  group('T3: audio.gainDb curve & gain envelope act in forward local time after preservePitch', () {
    test('gainDb ramp from -12 dB to 0 dB scales start quieter than end after WSOLA', () {
      const destN = 4800; // 0.1s
      const decodeN = 9600; // 0.2s @ 2x
      final doc = _baseDoc(
        sequences: [
          {
            'id': 'seq-1',
            'duration': _q(1, 10),
            'masterBusId': 'bus-master',
            'tracks': [
              {
                'id': 'A1',
                'kind': 'audio',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'busId': 'bus-master',
                'items': [_clip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a1', rateNum: 2)],
              },
            ],
          },
        ],
      );
      final patched = _withRetime(doc, const {
        'clip-a1': {'preservePitch': true},
      });
      patched['_clipAudioGainCurvesByClipId'] = {
        'clip-a1': KeyframeTrack(
          property: 'audio.gainDb',
          keys: [
            BezierKeyframe(time: 0.0, value: -12.0),
            BezierKeyframe(time: 0.1, value: 0.0),
          ],
        ).toJson(),
      };

      final src = _sineStereo(decodeN);
      final mixed = _runPipeline(
        projectDocument: patched,
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: {'asset-a1': src},
        sampleCount: destN,
      );
      final rawWsola = mapProgramAudioSegmentStereoPcm(
        source: Float32List.fromList(src),
        decodeFrames: decodeN,
        destFrames: destN,
        segment: {
          'rate': Q.of(2).toJson(),
          'pecPreservePitch': true,
        },
      );

      double rms(Float32List pcm, int from, int to) {
        var sum = 0.0;
        for (var i = from; i < to; i++) {
          sum += pcm[i * 2] * pcm[i * 2];
        }
        return math.sqrt(sum / (to - from));
      }

      final startGainRatio = rms(mixed, 0, 480) / rms(rawWsola, 0, 480);
      final endGainRatio = rms(mixed, destN - 480, destN) / rms(rawWsola, destN - 480, destN);
      // -12 dB ~= 0.251, 0 dB = 1.0 -> end is ~3-4x louder than start.
      expect(startGainRatio, lessThan(0.35));
      expect(endGainRatio, greaterThan(0.85));
    });
  });

  group('T4: Monitor vs export (job-pinned clone) sample-exact parity & embedded audio mode', () {
    test('monitor and export job-pinned clone produce bit-identical mix.f32', () {
      const destN = 4800;
      const decodeN = 9600;
      final base = _baseDoc(
        sequences: [
          {
            'id': 'seq-1',
            'duration': _q(1, 10),
            'masterBusId': 'bus-master',
            'tracks': [
              {
                'id': 'A1',
                'kind': 'audio',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'busId': 'bus-master',
                'items': [_clip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a1', rateNum: 2)],
              },
            ],
          },
        ],
      );
      final extracted = extractClipRetimeByClipId(const {
        'clip-a1': {'preservePitch': true},
      });
      expect(extracted, isNotNull);
      expect(ClipRetimeSpec.fromProfessionalClipConfig(extracted!['clip-a1']).isIdentity, isTrue);

      final monitorDoc = _withRetime(
        jsonDecode(jsonEncode(base)) as Map<String, dynamic>,
        extracted,
      );
      final exportCloneDoc = _withRetime(
        jsonDecode(jsonEncode(base)) as Map<String, dynamic>,
        (jsonDecode(jsonEncode(extracted)) as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
        ),
      );
      final src = _sineStereo(decodeN);
      final monPcm = _runPipeline(
        projectDocument: monitorDoc,
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: {'asset-a1': src},
        sampleCount: destN,
      );
      final expPcm = _runPipeline(
        projectDocument: exportCloneDoc,
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: {'asset-a1': src},
        sampleCount: destN,
      );
      expect(monPcm.buffer.asUint32List(), equals(expPcm.buffer.asUint32List()));
    });

    test('embedded audio mode hits video clip itself for preservePitch', () {
      final doc = _baseDoc(
        sequences: [
          {
            'id': 'seq-1',
            'duration': _q(1, 10),
            'masterBusId': 'bus-master',
            'tracks': [
              {
                'id': 'V1',
                'kind': 'video',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'busId': 'bus-master',
                'items': [_clip(id: 'clip-v1', trackId: 'V1', assetId: 'asset-v1', rateNum: 2)],
              },
            ],
          },
        ],
      );
      final patched = _withRetime(doc, const {
        'clip-v1': {'preservePitch': true},
      });
      final planned = planProductShellProgramAudioRetime(
        projectDocument: patched,
        includeEmbeddedAudioInProgramAudio: true,
      );
      expect(planned.length, 1);
      expect(planned.single.contribution.leafClipId, 'clip-v1');
      expect(planned.single.pecPreservePitch, isTrue);
    });
  });

  group('T5: Link group rules (own, unlinked, full linkGroup inheritance, conflict)', () {
    Map<String, dynamic> linkedDoc({required List<Map<String, dynamic>> linkGroups}) =>
        _baseDoc(
          sequences: [
            {
              'id': 'seq-1',
              'duration': _q(1, 10),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'V1',
                  'kind': 'video',
                  'enabled': true,
                  'muted': false,
                  'solo': false,
                  'gainDb': 0.0,
                  'busId': 'bus-master',
                  'items': [_clip(id: 'clip-v1', trackId: 'V1', assetId: 'asset-v1', rateNum: 2)],
                },
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'enabled': true,
                  'muted': false,
                  'solo': false,
                  'gainDb': 0.0,
                  'busId': 'bus-master',
                  'items': [_clip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a1', rateNum: 2)],
                },
              ],
            },
          ],
          linkGroups: linkGroups,
        );

    test('unlinked (no linkGroups): video preservePitch does NOT affect audio clip; audio own setting hits', () {
      final unlinked = _withRetime(
        linkedDoc(linkGroups: const []),
        const {
          'clip-v1': {'preservePitch': true},
        },
      );
      final p1 = planProductShellProgramAudioRetime(
        projectDocument: unlinked,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(p1.single.pecPreservePitch, isFalse);

      final ownAudio = _withRetime(
        linkedDoc(linkGroups: const []),
        const {
          'clip-a1': {'preservePitch': true},
        },
      );
      final p2 = planProductShellProgramAudioRetime(
        projectDocument: ownAudio,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(p2.single.pecPreservePitch, isTrue);
    });

    test('full linkGroup inherits preservePitch from video partner; explicit true/false conflict throws CLIP_RETIME_INVALID', () {
      final withLink = _withRetime(
        linkedDoc(
          linkGroups: const [
            {
              'id': 'lg-1',
              'anchorClipId': 'clip-v1',
              'members': [
                {'clipId': 'clip-v1'},
                {'clipId': 'clip-a1'},
              ],
            },
          ],
        ),
        const {
          'clip-v1': {'preservePitch': true},
        },
      );
      final inherited = planProductShellProgramAudioRetime(
        projectDocument: withLink,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(inherited.single.pecPreservePitch, isTrue);

      final conflict = _withRetime(
        linkedDoc(
          linkGroups: const [
            {
              'id': 'lg-1',
              'anchorClipId': 'clip-v1',
              'members': [
                {'clipId': 'clip-v1'},
                {'clipId': 'clip-v2'},
                {'clipId': 'clip-a1'},
              ],
            },
          ],
        ),
        const {
          'clip-v1': {'preservePitch': true},
          'clip-v2': {'pecReverse': true, 'preservePitch': false},
        },
      );
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: conflict,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_INVALID'),
        ),
      );
    });
  });

  group('T7: Fail-closed invalid config, preservePitch-only nested & transition refusal, unrelated clip allowed', () {
    test('non-bool preservePitch throws CLIP_RETIME_INVALID', () {
      final doc = _withRetime(
        _baseDoc(
          sequences: [
            {
              'id': 'seq-1',
              'duration': _q(1, 10),
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'A1',
                  'kind': 'audio',
                  'enabled': true,
                  'muted': false,
                  'solo': false,
                  'gainDb': 0.0,
                  'busId': 'bus-master',
                  'items': [_clip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a1', rateNum: 2)],
                },
              ],
            },
          ],
        ),
        const {
          'clip-a1': {'preservePitch': 123},
        },
      );
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: doc,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_INVALID'),
        ),
      );
    });

    test('preservePitch-only (no reverse/freeze) on nested path refuses with UNSUPPORTED_EDIT_TECHNIQUE; unrelated clip succeeds', () {
      final childSeq = {
        'id': 'seq-child',
        'version': '1',
        'duration': _q(1, 10),
        'masterBusId': 'bus-master',
        'tracks': [
          {
            'id': 'A-child',
            'kind': 'audio',
            'enabled': true,
            'muted': false,
            'solo': false,
            'gainDb': 0.0,
            'busId': 'bus-master',
            'items': [
              _clip(
                id: 'clip-inner',
                trackId: 'A-child',
                assetId: 'asset-inner',
                rateNum: 2,
              ),
            ],
          },
        ],
      };
      final rootSeq = {
        'id': 'seq-root',
        'duration': _q(2, 10),
        'masterBusId': 'bus-master',
        'tracks': [
          {
            'id': 'A1',
            'kind': 'audio',
            'enabled': true,
            'muted': false,
            'solo': false,
            'gainDb': 0.0,
            'busId': 'bus-master',
            'items': [
              {
                'id': 'clip-nest',
                'trackId': 'A1',
                'enabled': true,
                'muted': false,
                'source': {
                  'kind': 'sequence',
                  'id': 'seq-child',
                  'version': '1',
                },
                'timeMap': {'kind': 'linear', 'rate': _q(1)},
                'timelineRange': {'start': _q(0), 'duration': _q(1, 10)},
                'sourceRange': {'start': _q(0), 'duration': _q(1, 10)},
                'effectIds': <String>[],
              },
              _clip(
                id: 'clip-unrelated',
                trackId: 'A1',
                assetId: 'asset-u',
                startNum: 1,
                startDen: 10,
                durNum: 1,
                durDen: 10,
                rateNum: 2,
              ),
            ],
          },
        ],
      };
      final base = _baseDoc(sequences: [rootSeq, childSeq]);

      // 1) Nested leaf clip has ONLY preservePitch: true (no reverse/freeze) -> MUST refuse.
      final nestedLeafRefused = _withRetime(
        jsonDecode(jsonEncode(base)) as Map<String, dynamic>,
        const {
          'clip-inner': {'preservePitch': true},
        },
      );
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: nestedLeafRefused,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE'),
        ),
      );

      // 2) Nested host sequence item has ONLY preservePitch: true -> MUST refuse.
      final nestedHostRefused = _withRetime(
        jsonDecode(jsonEncode(base)) as Map<String, dynamic>,
        const {
          'clip-nest': {'preservePitch': true},
        },
      );
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: nestedHostRefused,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE'),
        ),
      );

      // 3) Nested audio exists, ONLY unrelated ordinary clip has preservePitch: true -> MUST succeed.
      final unrelatedOk = _withRetime(
        jsonDecode(jsonEncode(base)) as Map<String, dynamic>,
        const {
          'clip-unrelated': {'preservePitch': true},
        },
      );
      final planned = planProductShellProgramAudioRetime(
        projectDocument: unrelatedOk,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(planned.length, 2);
      final unrelatedItem = planned.firstWhere(
        (p) => p.contribution.leafClipId == 'clip-unrelated',
      );
      expect(unrelatedItem.pecPreservePitch, isTrue);
    });

    test('preservePitch-only (no reverse/freeze) on transition endpoint (direct & via linkGroup) refuses with CLIP_RETIME_TRANSITION_UNSUPPORTED', () {
      final base = _baseDoc(
        sequences: [
          {
            'id': 'seq-1',
            'duration': _q(2, 10),
            'masterBusId': 'bus-master',
            'tracks': [
              {
                'id': 'V1',
                'kind': 'video',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'busId': 'bus-master',
                'items': [
                  _clip(id: 'clip-v1', trackId: 'V1', assetId: 'asset-v1', rateNum: 2),
                ],
              },
              {
                'id': 'A1',
                'kind': 'audio',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'busId': 'bus-master',
                'items': [
                  _clip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a1', rateNum: 2),
                  _clip(
                    id: 'clip-a2',
                    trackId: 'A1',
                    assetId: 'asset-a2',
                    startNum: 1,
                    startDen: 10,
                    rateNum: 1,
                  ),
                ],
              },
            ],
          },
        ],
        linkGroups: const [
          {
            'id': 'lg-1',
            'anchorClipId': 'clip-v1',
            'members': [
              {'clipId': 'clip-v1'},
              {'clipId': 'clip-a1'},
            ],
          },
        ],
        transitions: const [
          {
            'id': 'tr-1',
            'enabled': true,
            'leftClipId': 'clip-a1',
            'rightClipId': 'clip-a2',
          },
        ],
      );

      // Direct preservePitch-only on leftClipId (rate 2) -> refuse
      final directRefused = _withRetime(
        jsonDecode(jsonEncode(base)) as Map<String, dynamic>,
        const {
          'clip-a1': {'preservePitch': true},
        },
      );
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: directRefused,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_RETIME_TRANSITION_UNSUPPORTED',
          ),
        ),
      );

      // Inherited via linkGroup from clip-v1 -> refuse
      final inheritedRefused = _withRetime(
        jsonDecode(jsonEncode(base)) as Map<String, dynamic>,
        const {
          'clip-v1': {'preservePitch': true},
        },
      );
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: inheritedRefused,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_RETIME_TRANSITION_UNSUPPORTED',
          ),
        ),
      );

      // preservePitch-only on rate==1 rightClipId (no actual time scaling) -> allowed
      final rate1Allowed = _withRetime(
        jsonDecode(jsonEncode(base)) as Map<String, dynamic>,
        const {
          'clip-a2': {'preservePitch': true},
        },
      );
      final planned = planProductShellProgramAudioRetime(
        projectDocument: rate1Allowed,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(planned.length, 2);
    });
  });

  group('T4 & T5: piecewise timeMap + preservePitch end-to-end PEC & nested/transition fail-closed guards', () {
    Map<String, dynamic> piecewiseClip({
      required String id,
      required String trackId,
      required String assetId,
      int startNum = 0,
      int startDen = 1,
    }) => {
      'id': id,
      'trackId': trackId,
      'enabled': true,
      'muted': false,
      'source': {'kind': 'asset', 'id': assetId, 'version': '1'},
      'timeMap': {
        'kind': 'piecewise',
        'interpolation': 'linear',
        'knots': [
          {'u': _q(0), 'v': _q(0)},
          {'u': _q(1, 20), 'v': _q(1, 40)}, // 0.5x
          {'u': _q(1, 10), 'v': _q(1, 10)}, // 1.5x (overall 1.0x)
        ],
      },
      'timelineRange': {'start': _q(startNum, startDen), 'duration': _q(1, 10)},
      'sourceRange': {'start': _q(0), 'duration': _q(1, 10)},
      'effectIds': <String>[],
    };

    test('T4: piecewise + preservePitch flows through planProductShellProgramAudioRetime + nestedAudioSegmentFields + mapProgramAudioSegmentStereoPcm (standalone, linkGroup, embedded, audio.gainDb) with zero caption side effects', () {
      final base = _baseDoc(
        sequences: [
          {
            'id': 'seq-root',
            'name': 'Root',
            'tracks': [
              {
                'id': 'V1',
                'kind': 'video',
                'name': 'V1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  piecewiseClip(id: 'clip-v1', trackId: 'V1', assetId: 'asset-v1'),
                ],
              },
              {
                'id': 'A1',
                'kind': 'audio',
                'name': 'A1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  piecewiseClip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a1'),
                ],
              },
            ],
            'captions': [
              {
                'id': 'cap-1',
                'text': 'Hello',
                'start': _q(0),
                'end': _q(1, 10),
              },
            ],
          },
        ],
        linkGroups: [
          {'id': 'lg-1', 'anchorClipId': 'clip-v1', 'members': [{'clipId': 'clip-v1'}, {'clipId': 'clip-a1'}]},
        ],
      );

      // LinkGroup inheritance from clip-v1 -> clip-a1 + audio.gainDb curve on forward clip-local time
      final inheritedDoc = _withRetime(base, const {
        'clip-v1': {'preservePitch': true},
      });
      inheritedDoc['_clipAudioGainCurvesByClipId'] = {
        'clip-a1': KeyframeTrack(
          property: 'audio.gainDb',
          keys: [
            BezierKeyframe(time: 0.0, value: -12.0),
            BezierKeyframe(time: 0.1, value: 0.0),
          ],
        ).toJson(),
      };
      final planned = planProductShellProgramAudioRetime(
        projectDocument: inheritedDoc,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(planned.length, 1);
      expect(planned.single.contribution.leafClipId, 'clip-a1');
      expect(planned.single.pecPreservePitch, isTrue);

      final segFields = nestedAudioSegmentFields(
        inheritedDoc,
        planned.single.contribution,
      );
      expect(segFields['timeMap'], isA<Map>());
      expect((segFields['timeMap'] as Map)['kind'], 'piecewise');

      final out = _runPipeline(
        projectDocument: inheritedDoc,
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: {'asset-a1': _sineStereo(4800)},
        sampleCount: 4800,
      );
      expect(out.length, 9600);
      expect(out.every((v) => v.isFinite), isTrue);
      // Forward gainDb ramp (-12 dB -> 0 dB): start RMS quieter than end RMS
      double rms(int startFrame, int endFrame) {
        var sum = 0.0;
        for (var i = startFrame; i < endFrame; i++) {
          final v = out[i * 2];
          sum += v * v;
        }
        return math.sqrt(sum / (endFrame - startFrame));
      }
      expect(rms(200, 1000), lessThan(rms(3800, 4600) * 0.6));

      // Captions untouched
      final seq0 = (inheritedDoc['sequences'] as List).first as Map;
      expect((seq0['captions'] as List).length, 1);

      // Embedded audio mode on video-only clip
      final videoOnlyBase = _baseDoc(
        sequences: [
          {
            'id': 'seq-root',
            'name': 'Root',
            'tracks': [
              {
                'id': 'V1',
                'kind': 'video',
                'name': 'V1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  piecewiseClip(id: 'clip-v1', trackId: 'V1', assetId: 'asset-v1'),
                ],
              },
            ],
          },
        ],
      );
      final embeddedDoc = _withRetime(videoOnlyBase, const {
        'clip-v1': {'preservePitch': true},
      });
      final embeddedPlanned = planProductShellProgramAudioRetime(
        projectDocument: embeddedDoc,
        includeEmbeddedAudioInProgramAudio: true,
      );
      expect(
        embeddedPlanned.any(
          (p) => p.contribution.leafClipId == 'clip-v1' && p.pecPreservePitch,
        ),
        isTrue,
      );

      // LinkGroup explicit partner conflict (clip-v1=true vs clip-v2=false) throws CLIP_RETIME_INVALID
      final conflictBase = jsonDecode(jsonEncode(base)) as Map<String, dynamic>;
      ((conflictBase['linkGroups'] as List).first as Map)['members'] = [
        {'clipId': 'clip-v1'},
        {'clipId': 'clip-v2'},
        {'clipId': 'clip-a1'},
      ];
      final conflictDoc = _withRetime(conflictBase, const {
        'clip-v1': {'preservePitch': true},
        'clip-v2': {'pecReverse': true, 'preservePitch': false},
      });
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: conflictDoc,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'CLIP_RETIME_INVALID')),
      );
    });

    test('T5: piecewise + preservePitch-only refuses in nested sequence and on native transition endpoints (direct & linkGroup)', () {
      // Nested sequence refusal
      final nestedBase = _baseDoc(
        sequences: [
          {
            'id': 'seq-root',
            'name': 'Root',
            'tracks': [
              {
                'id': 'A1',
                'kind': 'audio',
                'name': 'A1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  _clip(
                    id: 'clip-nest',
                    trackId: 'A1',
                    assetId: 'seq-sub',
                    rateNum: 1,
                    rateDen: 1,
                    sourceKind: 'sequence',
                  ),
                ],
              },
            ],
          },
          {
            'id': 'seq-sub',
            'version': '1',
            'name': 'Sub',
            'duration': _q(1, 10),
            'tracks': [
              {
                'id': 'A-sub',
                'kind': 'audio',
                'name': 'A-sub',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  piecewiseClip(id: 'clip-inner', trackId: 'A-sub', assetId: 'asset-a1'),
                ],
              },
            ],
          },
        ],
      );
      final nestedDoc = _withRetime(nestedBase, const {
        'clip-inner': {'preservePitch': true},
      });
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: nestedDoc,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(isA<StudioException>().having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')),
      );

      // Native transition endpoint refusal (direct & inherited via linkGroup)
      final transBase = _baseDoc(
        sequences: [
          {
            'id': 'seq-root',
            'name': 'Root',
            'tracks': [
              {
                'id': 'V1',
                'kind': 'video',
                'name': 'V1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  piecewiseClip(id: 'clip-v1', trackId: 'V1', assetId: 'asset-v1', startNum: 0, startDen: 1),
                ],
              },
              {
                'id': 'A1',
                'kind': 'audio',
                'name': 'A1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  piecewiseClip(id: 'clip-a1', trackId: 'A1', assetId: 'asset-a1', startNum: 0, startDen: 1),
                  _clip(id: 'clip-a2', trackId: 'A1', assetId: 'asset-a2', startNum: 1, startDen: 10, rateNum: 1, rateDen: 1),
                ],
              },
            ],
          },
        ],
        linkGroups: [
          {'id': 'lg-1', 'anchorClipId': 'clip-v1', 'members': [{'clipId': 'clip-v1'}, {'clipId': 'clip-a1'}]},
        ],
        transitions: [
          {
            'id': 'tr-1',
            'enabled': true,
            'trackId': 'A1',
            'leftClipId': 'clip-a1',
            'rightClipId': 'clip-a2',
            'duration': _q(1, 50),
            'kind': 'crossfade',
          },
        ],
      );

      for (final retimeMap in [
        const {'clip-a1': {'preservePitch': true}},
        const {'clip-v1': {'preservePitch': true}},
      ]) {
        final doc = _withRetime(transBase, retimeMap);
        expect(
          () => planProductShellProgramAudioRetime(
            projectDocument: doc,
            includeEmbeddedAudioInProgramAudio: false,
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CLIP_RETIME_TRANSITION_UNSUPPORTED',
            ),
          ),
        );
      }
    });
  });

  group('T5 & T6 (speedCurve): studio.fx/speedCurve + preservePitch end-to-end PEC & fail-closed guards', () {
    Map<String, dynamic> speedCurveClip({
      required String id,
      required String trackId,
      required String assetId,
      required String effectId,
      int startNum = 0,
      int startDen = 1,
    }) => {
      'id': id,
      'trackId': trackId,
      'enabled': true,
      'muted': false,
      'source': {'kind': 'asset', 'id': assetId, 'version': '1'},
      'timeMap': {'kind': 'linear', 'rate': _q(3, 2)},
      'timelineRange': {'start': _q(startNum, startDen), 'duration': _q(1, 10)},
      'sourceRange': {'start': _q(0), 'duration': _q(3, 20)},
      'effectIds': <String>[effectId],
    };

    Map<String, dynamic> speedCurveEffect({
      required String id,
      required String clipId,
    }) => {
      'id': id,
      'type': 'studio.fx/speedCurve',
      'pluginVersion': '1.0.0',
      'owner': {'kind': 'clip', 'id': clipId},
      'enabled': true,
      'parameters': {
        'points': [
          {'u': _q(0), 'rate': _q(1)},
          {'u': _q(1, 10), 'rate': _q(2)},
        ],
      },
      'keyframes': <Object?>[],
      'extensions': <String, Object?>{},
    };

    test('T5: speedCurve + preservePitch preview prepare == export pre-mix PCM sample-for-sample, with linkGroup inheritance & zero caption side effects', () {
      final base = _baseDoc(
        sequences: [
          {
            'id': 'seq-root',
            'name': 'Root',
            'tracks': [
              {
                'id': 'V1',
                'kind': 'video',
                'name': 'V1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  speedCurveClip(
                    id: 'clip-v1',
                    trackId: 'V1',
                    assetId: 'asset-v1',
                    effectId: 'fx-sc-v1',
                  ),
                ],
              },
              {
                'id': 'A1',
                'kind': 'audio',
                'name': 'A1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  speedCurveClip(
                    id: 'clip-a1',
                    trackId: 'A1',
                    assetId: 'asset-a1',
                    effectId: 'fx-sc-a1',
                  ),
                ],
              },
            ],
            'captions': [
              {'id': 'cap-1', 'text': 'Hello', 'start': _q(0), 'end': _q(1, 10)},
            ],
          },
        ],
        linkGroups: [
          {
            'id': 'lg-1',
            'anchorClipId': 'clip-v1',
            'members': [{'clipId': 'clip-v1'}, {'clipId': 'clip-a1'}],
          },
        ],
      );
      base['effects'] = [
        speedCurveEffect(id: 'fx-sc-v1', clipId: 'clip-v1'),
        speedCurveEffect(id: 'fx-sc-a1', clipId: 'clip-a1'),
      ];

      final inheritedDoc = _withRetime(base, const {
        'clip-v1': {'preservePitch': true},
      });
      final planned = planProductShellProgramAudioRetime(
        projectDocument: inheritedDoc,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(planned.length, 1);
      expect(planned.single.contribution.leafClipId, 'clip-a1');
      expect(planned.single.pecPreservePitch, isTrue);

      final segFields = nestedAudioSegmentFields(
        inheritedDoc,
        planned.single.contribution,
      );
      expect(segFields['speedCurvePoints'], isA<List>());
      expect((segFields['speedCurvePoints'] as List).length, 2);

      final srcPcm = _sineStereo(7200);
      final previewPcm = _runPipeline(
        projectDocument: inheritedDoc,
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: {'asset-a1': srcPcm},
        sampleCount: 4800,
      );
      final exportPcm = _runPipeline(
        projectDocument: jsonDecode(jsonEncode(inheritedDoc)) as Map<String, dynamic>,
        includeEmbeddedAudioInProgramAudio: false,
        pcmByAssetId: {'asset-a1': srcPcm},
        sampleCount: 4800,
      );
      expect(previewPcm.length, 9600);
      expect(previewPcm, equals(exportPcm));
      expect(previewPcm.any((v) => v.abs() > 1e-4), isTrue);
      expect(previewPcm.every((v) => v.isFinite), isTrue);
    });

    test('T6: nested speedCurve, nested preservePitch, transition endpoint & non-bool preservePitch remain fail-closed', () {
      // Nested sequence containing a speedCurve clip still throws NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED
      final nestedBase = _baseDoc(
        sequences: [
          {
            'id': 'seq-root',
            'name': 'Root',
            'tracks': [
              {
                'id': 'A1',
                'kind': 'audio',
                'name': 'A1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  _clip(
                    id: 'clip-nest-1',
                    trackId: 'A1',
                    assetId: 'seq-child',
                    rateNum: 1,
                    rateDen: 1,
                    sourceKind: 'sequence',
                  ),
                ],
              },
            ],
          },
          {
            'id': 'seq-child',
            'version': '1',
            'name': 'Child',
            'duration': _q(1, 10),
            'tracks': [
              {
                'id': 'A-child',
                'kind': 'audio',
                'name': 'A-child',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  speedCurveClip(
                    id: 'clip-child-a1',
                    trackId: 'A-child',
                    assetId: 'asset-a1',
                    effectId: 'fx-sc-child',
                  ),
                ],
              },
            ],
          },
        ],
      );
      nestedBase['effects'] = [
        speedCurveEffect(id: 'fx-sc-child', clipId: 'clip-child-a1'),
      ];
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: _withRetime(nestedBase, const {
            'clip-child-a1': {'preservePitch': true},
          }),
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            anyOf(
              'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
              'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
              'UNSUPPORTED_EDIT_TECHNIQUE',
            ),
          ),
        ),
      );
      // Even without preservePitch, nested speedCurve audio segment fails closed with NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED
      expect(
        () {
          final plannedNested = planProductShellProgramAudioRetime(
            projectDocument: nestedBase,
            includeEmbeddedAudioInProgramAudio: false,
          );
          nestedAudioSegmentFields(nestedBase, plannedNested.single.contribution);
        },
        throwsA(
          isA<StudioException>()
              .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')
              .having(
                (e) => e.path,
                'path',
                'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED',
              ),
        ),
      );

      // Transition endpoint with speedCurve + preservePitch still throws CLIP_RETIME_TRANSITION_UNSUPPORTED
      final transBase = _baseDoc(
        sequences: [
          {
            'id': 'seq-root',
            'name': 'Root',
            'tracks': [
              {
                'id': 'A1',
                'kind': 'audio',
                'name': 'A1',
                'enabled': true,
                'muted': false,
                'solo': false,
                'gainDb': 0.0,
                'pan': 0.0,
                'busId': 'bus-master',
                'items': [
                  speedCurveClip(
                    id: 'clip-a1',
                    trackId: 'A1',
                    assetId: 'asset-a1',
                    effectId: 'fx-sc-a1',
                  ),
                  _clip(
                    id: 'clip-a2',
                    trackId: 'A1',
                    assetId: 'asset-a2',
                    startNum: 1,
                    startDen: 10,
                    rateNum: 1,
                    rateDen: 1,
                  ),
                ],
              },
            ],
          },
        ],
        transitions: [
          {
            'id': 'tr-1',
            'enabled': true,
            'trackId': 'A1',
            'leftClipId': 'clip-a1',
            'rightClipId': 'clip-a2',
            'duration': _q(1, 50),
            'kind': 'crossfade',
          },
        ],
      );
      transBase['effects'] = [
        speedCurveEffect(id: 'fx-sc-a1', clipId: 'clip-a1'),
      ];
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: _withRetime(transBase, const {
            'clip-a1': {'preservePitch': true},
          }),
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_RETIME_TRANSITION_UNSUPPORTED',
          ),
        ),
      );

      // Non-bool preservePitch still throws CLIP_RETIME_INVALID
      final invalidDoc = _withRetime(transBase, const {
        'clip-a1': {'preservePitch': 'yes'},
      });
      expect(
        () => planProductShellProgramAudioRetime(
          projectDocument: invalidDoc,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'CLIP_RETIME_INVALID',
          ),
        ),
      );
    });
  });
}
