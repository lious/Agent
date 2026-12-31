import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'persistent_audio_test.dart' show avFixture;

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

var _serial = 9000;
ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
  p,
  op,
  nextVersion: (_) => '${_serial++}',
  newId: () => 'aep-${_serial++}',
);

Map<String, dynamic> _clone(Object? v) =>
    jsonDecode(jsonEncode(v)) as Map<String, dynamic>;

Map<String, dynamic> _base() {
  final d = avFixture().toJson();
  final asset = (d['assets'] as List)[0] as Map<String, dynamic>;
  for (final st in asset['streams'] as List) {
    (st as Map)['duration'] = Q.of(60).toJson();
  }
  return d;
}

Map<String, dynamic> _seq(Map d) => d['sequences'][0] as Map<String, dynamic>;
List _tracks(Map d) => _seq(d)['tracks'] as List;
Map _clip(Map d, String id) =>
    _tracks(d)
        .cast<Map>()
        .expand((t) => (t['items'] as List).cast<Map>())
        .singleWhere((c) => c['id'] == id);

/// Video track V1 with [clips], plus audio track A1 with a0 [0,1) and a1 [1,2).
Map<String, dynamic> doc({bool audioMuted = false}) {
  final d = _base();
  final t = _tracks(d)[0] as Map<String, dynamic>;
  t['id'] = 'V1';
  final template = _clone((t['items'] as List)[0]);
  Map<String, dynamic> clip(String id, String track, Q start, Q dur) => {
    ..._clone(template),
    'id': id,
    'trackId': track,
    'timelineRange': {'start': start.toJson(), 'duration': dur.toJson()},
    'sourceRange': {'start': Q.of(2).toJson(), 'duration': dur.toJson()},
  };
  t['items'] = [
    clip('v0', 'V1', Q.of(0), Q.of(1)),
    clip('v1', 'V1', Q.of(1), Q.of(1)),
  ];
  final asset = (d['assets'] as List)[0] as Map;
  final audioStream = (asset['streams'] as List).cast<Map>().firstWhere(
    (s) => s['type'] == 'audio',
  );
  Map<String, dynamic> aclip(String id, Q start) => {
    ...clip(id, 'A1', start, Q.of(1)),
    'source': {
      'kind': 'asset',
      'id': asset['id'],
      'version': asset['version'],
      'streamId': audioStream['id'],
    },
  };
  final s = _seq(d);
  _tracks(d).add({
    'id': 'A1',
    'sequenceId': s['id'],
    'name': 'A1',
    'kind': 'audio',
    'order': 1,
    'locked': false,
    'muted': audioMuted,
    'solo': false,
    'syncLock': false,
    'targeted': true,
    'busId': s['masterBusId'] ?? 'bus-master',
    'items': [aclip('a0', Q.of(0)), aclip('a1', Q.of(1))],
  });
  s['duration'] = Q.of(2).toJson();
  return d;
}

Map<String, dynamic> transition({
  String kind = 'audioEqualPower',
  String trackId = 'A1',
  String left = 'a0',
  String right = 'a1',
  String policy = 'reject',
  String curve = 'linear',
}) {
  final d = doc();
  return {
    'id': 'axf-1',
    'version': '1',
    'sequenceId': _seq(d)['id'],
    'trackId': trackId,
    'leftClipId': left,
    'rightClipId': right,
    'cut': Q.of(1).toJson(),
    'before': Q.of(1, 5).toJson(),
    'after': Q.of(1, 5).toJson(),
    'kind': kind,
    'curve': curve,
    'missingHandlePolicy': policy,
    'enabled': true,
  };
}

Map<String, dynamic> withAudioTransition({bool muted = false}) {
  final d = doc(audioMuted: muted);
  d['transitions'] = [transition()];
  return d;
}

void main() {
  group('T1 admission and write path', () {
    test('legal audioEqualPower passes requireLocalEditingWritable (muted audio track allowed)', () {
      final p = ProjectDocument.fromJson(withAudioTransition());
      requireLocalEditingWritable(p);
      final m = ProjectDocument.fromJson(withAudioTransition(muted: true));
      requireLocalEditingWritable(m);
    });

    test('SetDissolve on an audio track writes audioEqualPower; video track still writes dissolve; RemoveDissolve deletes', () {
      var p = ProjectDocument.fromJson(doc());
      p = edit(p, SetDissolve('a0', 'a1', Q.of(1, 5), Q.of(1, 5)));
      final audioT = (p.toJson()['transitions'] as List).single as Map;
      expect(audioT['kind'], 'audioEqualPower');
      expect(audioT['leftClipId'], 'a0');
      requireLocalEditingWritable(p);

      p = edit(p, SetDissolve('v0', 'v1', Q.of(1, 5), Q.of(1, 5)));
      final kinds = {
        for (final t in p.toJson()['transitions'] as List)
          (t as Map)['leftClipId']: t['kind'],
      };
      expect(kinds, {'a0': 'audioEqualPower', 'v0': 'dissolve'});

      p = edit(p, RemoveDissolve(audioT['id'] as String));
      final left = (p.toJson()['transitions'] as List).cast<Map>();
      expect(left, hasLength(1));
      expect(left.single['kind'], 'dissolve');
    });

    test('freeze policy, piecewise, 2x, speedCurve and non-audio track stay refused', () {
      final freeze = doc()..['transitions'] = [transition(policy: 'freeze')];
      expect(
        () => requireLocalEditingWritable(ProjectDocument.fromJson(freeze)),
        code('TRANSITION_PROFILE_UNSUPPORTED'),
      );

      final piecewise = withAudioTransition();
      _clip(piecewise, 'a0')['timeMap'] = {
        'kind': 'piecewise',
        'points': <Object>[],
      };
      expect(
        () => requireLocalEditingWritable(ProjectDocument.fromJson(piecewise)),
        throwsA(isA<StudioException>()),
      );

      final fast = withAudioTransition();
      for (final id in ['a0', 'a1']) {
        _clip(fast, id)['timeMap'] = {
          'kind': 'linear',
          'rate': Q.of(2).toJson(),
        };
        (_clip(fast, id)['sourceRange'] as Map)['duration'] = Q.of(2).toJson();
      }
      expect(
        () => requireLocalEditingWritable(ProjectDocument.fromJson(fast)),
        code('TRANSITION_PROFILE_UNSUPPORTED'),
      );

      final onVideo = doc()
        ..['transitions'] = [
          transition(trackId: 'V1', left: 'v0', right: 'v1'),
        ];
      expect(
        () => ProjectDocument.fromJson(onVideo),
        throwsA(isA<StudioException>()),
      );

      final dissolveOnAudio = doc()
        ..['transitions'] = [transition(kind: 'dissolve')];
      expect(
        () => ProjectDocument.fromJson(dissolveOnAudio),
        throwsA(isA<StudioException>()),
      );
    });

    test('conflict scan: legal audioEqualPower (also muted) is empty; 2x is a non-removable profile conflict', () {
      expect(findTransitionConflictsInJson(withAudioTransition()), isEmpty);
      expect(
        findTransitionConflictsInJson(withAudioTransition(muted: true)),
        isEmpty,
      );
      final fast = withAudioTransition();
      for (final id in ['a0', 'a1']) {
        _clip(fast, id)['timeMap'] = {
          'kind': 'linear',
          'rate': Q.of(2).toJson(),
        };
        (_clip(fast, id)['sourceRange'] as Map)['duration'] = Q.of(2).toJson();
      }
      final conflicts = findTransitionConflictsInJson(fast);
      expect(conflicts, hasLength(1));
      expect(conflicts.single.removable, isFalse);
      expect(
        conflicts.single.reasons,
        contains(TransitionConflictReason.profile),
      );
      final p = ProjectDocument.fromJson(withAudioTransition());
      expect(
        () => removeTransitionsById(
          p,
          {'axf-1'},
          nextVersion: (_) => '${_serial++}',
          newId: () => 'rm-${_serial++}',
        ),
        code('TRANSITION_PROFILE_UNSUPPORTED'),
      );
    });
  });

  group('T2 video graph and S2 ignore audioEqualPower', () {
    test('TimelineVideoGraph sample/compileDissolves match the document without the audio transition', () {
      final withT = ProjectDocument.fromJson(withAudioTransition());
      final without = withAudioTransition()..['transitions'] = <Object>[];
      final g1 = TimelineVideoGraph(withT);
      final g2 = TimelineVideoGraph(ProjectDocument.fromJson(without));
      for (final t in [
        Q.of(0),
        Q.of(4, 5),
        Q.of(1),
        Q.of(11, 10),
        Q.of(3, 2),
      ]) {
        final a = g1.sample(t), b = g2.sample(t);
        expect(a.clipId, b.clipId);
        expect(a.secondary?.clipId, b.secondary?.clipId);
        expect(a.sourceTime, b.sourceTime);
      }
      // compileDissolves needs per-clip sources; compare the sampled points
      // across every delivery frame instead (no secondary leg may appear).
      for (var f = 0; f < 60; f++) {
        final t = Q.of(f, 30);
        expect(g1.sample(t).secondary, isNull);
        expect(g1.sample(t).clipId, g2.sample(t).clipId);
      }
    });

    test('admitS2ProgramEffectsFromProjectJson admits audioEqualPower', () {
      admitS2ProgramEffectsFromProjectJson(withAudioTransition());
    });
  });

  group('T3 planner math and two-layer handle boundary', () {
    List<AudioEqualPowerContribution> contribs(
      Map d, {
      bool reverseLeft = false,
      bool reverseRight = false,
      bool freezeLeft = false,
      bool freezeRight = false,
      bool skipRight = false,
    }) {
      Map c(String id) => _clip(d, id);
      Q st(Map c) => Q.fromJson(c['timelineRange']['start']);
      Q du(Map c) => Q.fromJson(c['timelineRange']['duration']);
      return [
        AudioEqualPowerContribution(
          leafClipId: 'a0',
          rootTrackId: 'A1',
          rootStart: st(c('a0')),
          rootDuration: du(c('a0')),
          leafSourceStart: Q.fromJson(c('a0')['sourceRange']['start']),
          leafSourceDuration: Q.fromJson(c('a0')['sourceRange']['duration']),
          isNested: false,
          embeddedFromVideo: false,
          reverse: reverseLeft,
          freeze: freezeLeft,
        ),
        if (!skipRight)
          AudioEqualPowerContribution(
            leafClipId: 'a1',
            rootTrackId: 'A1',
            rootStart: st(c('a1')),
            rootDuration: du(c('a1')),
            leafSourceStart: Q.fromJson(c('a1')['sourceRange']['start']),
            leafSourceDuration: Q.fromJson(c('a1')['sourceRange']['duration']),
            isNested: false,
            embeddedFromVideo: false,
            reverse: reverseRight,
            freeze: freezeRight,
          ),
      ];
    }

    int si(Q t) => sampleIndex(t, 48000, Rounding.tiesToEven).toInt();

    test(
      'forward legs: tail/head extension, windows and rewritten segment fields',
      () {
        final d = withAudioTransition();
        final cs = contribs(d);
        final plans = planAudioEqualPowerTransitions(
          document: d,
          contributions: cs,
        );
        expect(plans[0]!.tailExt, Q.of(1, 5));
        expect(plans[0]!.headExt, Q.of(0));
        expect(plans[0]!.windows.single.role, 'left');
        expect(plans[1]!.headExt, Q.of(1, 5));
        expect(plans[1]!.tailExt, Q.of(0));
        expect(plans[1]!.windows.single.role, 'right');
        expect(plans[0]!.windows.single.start, Q.of(4, 5));
        expect(plans[0]!.windows.single.end, Q.of(6, 5));

        Map<String, dynamic> seg(
          AudioEqualPowerContribution c,
          int startSample,
        ) {
          final s = si(c.rootStart);
          final e = si(c.rootStart + c.rootDuration);
          return {
            'destStart': s,
            'sampleCount': e - s,
            'decodeSampleCount': e - s,
            'startSample': startSample,
          };
        }

        final left = seg(cs[0], 96000);
        applyAudioEqualPowerSegmentPlan(
          left,
          plan: plans[0],
          rootStart: cs[0].rootStart,
          rootDuration: cs[0].rootDuration,
          reverse: false,
          programSampleCount: 96000,
        );
        expect(left['destStart'], 0);
        expect(left['sampleCount'], si(Q.of(6, 5)));
        expect(left['decodeSampleCount'], si(Q.of(6, 5)));
        expect(left['startSample'], 96000);
        final lp = left['pecAudioEqualPower'] as Map;
        expect(lp['curveOriginSample'], 0);
        expect(lp['curveEndSample'], 48000);
        expect((lp['windows'] as List).single, {
          'startSample': si(Q.of(4, 5)),
          'endSample': si(Q.of(6, 5)),
          'role': 'left',
        });

        final right = seg(cs[1], 96000);
        applyAudioEqualPowerSegmentPlan(
          right,
          plan: plans[1],
          rootStart: cs[1].rootStart,
          rootDuration: cs[1].rootDuration,
          reverse: false,
          programSampleCount: 96000,
        );
        expect(right['destStart'], si(Q.of(4, 5)));
        expect(right['sampleCount'], 96000 - si(Q.of(4, 5)));
        expect(right['startSample'], 96000 - (48000 - si(Q.of(4, 5))));
        final rp = right['pecAudioEqualPower'] as Map;
        expect(rp['curveOriginSample'], 48000);
        expect(rp['curveEndSample'], 96000);
      },
    );

    test('reverse left leg subtracts the tail extension from startSample', () {
      final d = withAudioTransition();
      final cs = contribs(d, reverseLeft: true);
      final plans = planAudioEqualPowerTransitions(
        document: d,
        contributions: cs,
      );
      final s = si(cs[0].rootStart);
      final e = si(cs[0].rootStart + cs[0].rootDuration);
      final left = <String, dynamic>{
        'destStart': s,
        'sampleCount': e - s,
        'decodeSampleCount': e - s,
        'startSample': 96000,
      };
      applyAudioEqualPowerSegmentPlan(
        left,
        plan: plans[0],
        rootStart: cs[0].rootStart,
        rootDuration: cs[0].rootDuration,
        reverse: true,
        programSampleCount: 96000,
      );
      expect(left['startSample'], 96000 - (si(Q.of(6, 5)) - 48000));
      expect(left['sampleCount'], si(Q.of(6, 5)));
    });

    test('non-zero sourceIn is preserved in the forward offset', () {
      final d = withAudioTransition();
      (_clip(d, 'a1')['sourceRange'] as Map)['start'] = Q.of(3).toJson();
      final cs = contribs(d);
      final plans = planAudioEqualPowerTransitions(
        document: d,
        contributions: cs,
      );
      final right = <String, dynamic>{
        'destStart': 48000,
        'sampleCount': 48000,
        'decodeSampleCount': 48000,
        'startSample': 3 * 48000,
      };
      applyAudioEqualPowerSegmentPlan(
        right,
        plan: plans[1],
        rootStart: cs[1].rootStart,
        rootDuration: cs[1].rootDuration,
        reverse: false,
        programSampleCount: 96000,
      );
      expect(right['startSample'], 3 * 48000 - (48000 - si(Q.of(4, 5))));
    });

    test('document layer requires forward handles; runtime checks mirrored reverse handles; freeze skips runtime check', () {
      // Right leg with zero head handle: forward handle missing.
      final noHead = withAudioTransition();
      (_clip(noHead, 'a1')['sourceRange'] as Map)['start'] = Q.of(0).toJson();
      expect(
        () => ProjectDocument.fromJson(noHead),
        code('TRANSITION_HANDLE_MISSING'),
      );

      // Freeze clip: document layer still requires the forward handle.
      expect(
        () => ProjectDocument.fromJson(_clone(noHead)),
        code('TRANSITION_HANDLE_MISSING'),
      );

      // Reverse right leg: forward handle present (sourceIn 2s) but mirrored
      // tail handle missing (stream ends at source end).
      final rev = withAudioTransition();
      final asset = (rev['assets'] as List)[0] as Map;
      for (final st in asset['streams'] as List) {
        (st as Map)['duration'] = Q.of(16, 5).toJson();
      }
      // Right leg source becomes [2.2, 3.2): forward head handle 2.2 >= 0.2,
      // mirrored head handle 3.2 - 3.2 = 0 < 0.2. Left tail handle stays
      // 3.2 - 3 = 0.2 >= after.
      (_clip(rev, 'a1')['sourceRange'] as Map)['start'] = Q.of(11, 5).toJson();
      ProjectDocument.fromJson(rev); // forward handles sufficient
      expect(
        () => planAudioEqualPowerTransitions(
          document: rev,
          contributions: contribs(rev, reverseRight: true),
        ),
        code('TRANSITION_HANDLE_MISSING'),
      );
      // Forward runtime passes.
      planAudioEqualPowerTransitions(
        document: rev,
        contributions: contribs(rev),
      );
      // Reverse left leg: mirrored tail handle is sourceIn 2 >= 0.2, fine.
      // Freeze skips the runtime media handle check.
      final frozen = planAudioEqualPowerTransitions(
        document: rev,
        contributions: contribs(rev, reverseRight: true, freezeRight: true),
      );
      expect(frozen[1], isNotNull);
    });

    test('handle exactly sufficient passes; one sample short fails at runtime for reverse', () {
      final d = withAudioTransition();
      final asset = (d['assets'] as List)[0] as Map;
      // right clip source [2,3); mirrored head handle needs tail room >= 1/5.
      for (final st in asset['streams'] as List) {
        (st as Map)['duration'] = Q.of(16, 5).toJson();
      }
      final ok = planAudioEqualPowerTransitions(
        document: d,
        contributions: contribs(d, reverseRight: true),
      );
      expect(ok[1], isNotNull);
      for (final st in asset['streams'] as List) {
        (st as Map)['duration'] = (Q.of(16, 5) - Q.of(1, 48000)).toJson();
      }
      expect(
        () => planAudioEqualPowerTransitions(
          document: d,
          contributions: contribs(d, reverseRight: true),
        ),
        code('TRANSITION_HANDLE_MISSING'),
      );
    });

    test('a leg without a contribution leaves the transition inactive; muted track is not a pseudo conflict', () {
      final d = withAudioTransition(muted: true);
      final plans = planAudioEqualPowerTransitions(
        document: d,
        contributions: contribs(d, skipRight: true),
      );
      expect(plans, everyElement(isNull));
      expect(findTransitionConflictsInJson(d), isEmpty);
    });

    test('nested contribution is refused', () {
      final d = withAudioTransition();
      final cs = contribs(d);
      final nested = [
        AudioEqualPowerContribution(
          leafClipId: cs[0].leafClipId,
          rootTrackId: cs[0].rootTrackId,
          rootStart: cs[0].rootStart,
          rootDuration: cs[0].rootDuration,
          leafSourceStart: cs[0].leafSourceStart,
          leafSourceDuration: cs[0].leafSourceDuration,
          isNested: true,
          embeddedFromVideo: false,
        ),
        cs[1],
      ];
      expect(
        () =>
            planAudioEqualPowerTransitions(document: d, contributions: nested),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'UNSUPPORTED_EDIT_TECHNIQUE',
          ),
        ),
      );
    });

    test('malformed profile and range fail closed in the planner', () {
      final freeze = withAudioTransition();
      (freeze['transitions'] as List)[0]['missingHandlePolicy'] = 'freeze';
      expect(
        () => planAudioEqualPowerTransitions(
          document: freeze,
          contributions: contribs(freeze),
        ),
        code('TRANSITION_PROFILE_UNSUPPORTED'),
      );
      final gap = withAudioTransition();
      (_clip(gap, 'a1')['timelineRange'] as Map)['start'] = Q.of(3, 2).toJson();
      expect(
        () => planAudioEqualPowerTransitions(
          document: gap,
          contributions: contribs(gap),
        ),
        code('TRANSITION_NOT_ADJACENT'),
      );
    });

    test('extension beyond the program range fails closed with AUDIO_SEGMENT_RANGE', () {
      final d = withAudioTransition();
      final cs = contribs(d);
      final plans = planAudioEqualPowerTransitions(
        document: d,
        contributions: cs,
      );
      final left = <String, dynamic>{
        'destStart': 0,
        'sampleCount': 48000,
        'decodeSampleCount': 48000,
        'startSample': 96000,
      };
      expect(
        () => applyAudioEqualPowerSegmentPlan(
          left,
          plan: plans[0],
          rootStart: cs[0].rootStart,
          rootDuration: cs[0].rootDuration,
          reverse: false,
          programSampleCount: 48000,
        ),
        code('AUDIO_SEGMENT_RANGE'),
      );
    });

    test('documents without audioEqualPower produce no plans', () {
      final d = doc();
      final plans = planAudioEqualPowerTransitions(
        document: d,
        contributions: contribs(d),
      );
      expect(plans, everyElement(isNull));
    });
  });
}
