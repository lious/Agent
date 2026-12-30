import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

// Group B: linked A/V pair Slip / Roll / Slide alignment (T1-T5).
// Fixture embedded so this test never imports dart:io.

const fixtureJson = r'''{"assets":[{"contentFingerprint":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"01a21091-0dd7-7ab3-881f-1f870ad6f1c3","kind":"video","name":"input.mp4","originalBlobHash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"01a21091-0dd7-76d9-a000-6df9aee8c220","status":"ready","streams":[{"channelLayout":null,"channels":null,"codec":"h264","color":{"alpha":"none","bitDepth":8,"matrix":"bt709","primaries":"bt709","range":"limited","transfer":"bt709"},"duration":{"d":1,"n":"3"},"height":180,"id":"01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-0","nominalFrameRate":{"d":1,"n":30},"pixelFormat":"yuv420p","profile":null,"rotationDeg":0,"sampleRate":null,"startPTS":"0","timeBase":{"d":15360,"n":"1"},"type":"video","variableFrameRate":false,"width":320}],"version":"1"}],"audioBuses":[{"effectIds":[],"gainDb":0,"id":"bus-master","inputBusIds":[],"muted":false,"name":"Master","outputBusId":null,"pan":0,"solo":false}],"blobs":[{"bytes":"91961","hash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"}],"briefs":[],"captions":[],"characters":[],"defaultFontRef":null,"effects":[],"extensions":{},"fontRefs":[],"generationRecords":[],"imageDocuments":[],"linkGroups":[],"markers":[],"minReaderVersion":"2.0.0","modelRefs":[],"namespace":{"appId":"test","tenantId":"local","workspaceId":"test"},"projectId":"demo-project","requiredFeatures":[],"retainedSources":[],"revision":"0","rightsRecords":[{"allowedUses":[],"assetIds":["01a21091-0dd7-7ab3-881f-1f870ad6f1c3"],"consentId":null,"evidenceBlobHash":null,"expiresAt":null,"holder":"unknown","id":"01a21091-0dd7-76d9-a000-6df9aee8c220","kind":"license","providerTermsRef":null,"statement":"No license evidence supplied; allow_with_warning. No rights verification claimed.","territories":[],"verified":false}],"rootSequenceId":"sequence-main","scenes":[],"schemaVersion":"2.0.0","scripts":[],"selectionGroups":[],"sequences":[{"backgroundRGBA":[0,0,0,1],"canvas":{"height":180,"pixelAspect":{"d":1,"n":"1"},"width":320},"duration":{"d":1,"n":"3"},"frameRate":{"d":1,"n":30},"id":"sequence-main","markerIds":[],"masterBusId":"bus-master","name":"Main","outputColor":"rec709","sampleRate":48000,"tracks":[{"busId":null,"id":"01a21091-0de2-72f8-9c5e-ce09aa53f050","items":[{"candidateId":null,"effectIds":[],"enabled":true,"id":"01a21091-0dd8-7f7c-8f4a-51eef9fa5ccd","linkGroupId":null,"lockedFields":[],"name":"input.mp4","provenanceId":null,"selectionGroupId":null,"shotId":null,"source":{"id":"01a21091-0dd7-7ab3-881f-1f870ad6f1c3","kind":"asset","streamId":"01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-0","version":"1"},"sourceRange":{"duration":{"d":1,"n":"3"},"start":{"d":1,"n":"0"}},"timeMap":{"kind":"linear","rate":{"d":1,"n":"1"}},"timelineRange":{"duration":{"d":1,"n":"3"},"start":{"d":1,"n":"0"}},"trackId":"01a21091-0de2-72f8-9c5e-ce09aa53f050","version":"1"}],"kind":"video","locked":false,"muted":false,"name":"Video 1","order":0,"sequenceId":"sequence-main","solo":false,"syncLock":true,"targeted":true}],"version":"1","workingColor":"linear-rec709"}],"shots":[],"title":"Untitled","transitions":[]}
''';

const engine = NleEngine();
const v0 = '01a21091-0dd8-7f7c-8f4a-51eef9fa5ccd';
const a0 = 'gap-1';
const a1 = 'gap-3';
const a2 = 'gap-5';

var _ids = 0;

ProjectDocument applyDoc(ProjectDocument p, EditOperation op) =>
    applyEdit(p, op, nextVersion: (_) => '2', newId: () => 'gap-${_ids++}');

Map<String, dynamic> avRaw() {
  final raw = jsonDecode(fixtureJson) as Map<String, dynamic>;
  final st = Map<String, dynamic>.from(raw['assets'][0]['streams'][0] as Map)
    ..addAll({
      'id': 'audio-stream',
      'type': 'audio',
      'codec': 'aac',
      'profile': 'LC',
      'width': null,
      'height': null,
      'pixelFormat': null,
      'color': null,
      'nominalFrameRate': null,
      'sampleRate': 48000,
      'channels': 2,
      'channelLayout': 'stereo',
      'timeBase': Q.of(1, 48000).toJson(),
    });
  (raw['assets'][0]['streams'] as List).add(st);
  return raw;
}

/// One linked A/V pair spanning [0, 3).
ProjectDocument linkedPair() {
  _ids = 0;
  return applyDoc(
    ProjectDocument.fromJson(avRaw()),
    ExtractAudioClip(v0, 'audio-stream'),
  );
}

/// Two linked pairs: video [v0 | vb], audio [a0 | a1].
ProjectDocument linkedTwo() =>
    applyDoc(linkedPair(), SplitClip(v0, Q.of(1), 'vb'));

/// Three linked pairs: video [v0 | vb | vc], audio [a0 | a1 | a2].
ProjectDocument linkedThree() =>
    applyDoc(linkedTwo(), SplitClip('vb', Q.of(2), 'vc'));

/// Three unlinked video clips [v0 | b | c].
ProjectDocument unlinkedThree() {
  _ids = 0;
  final p = ProjectDocument.fromJson(
    jsonDecode(fixtureJson) as Map<String, dynamic>,
  );
  return applyDoc(
    applyDoc(p, SplitClip(v0, Q.of(1), 'b')),
    SplitClip('b', Q.of(2), 'c'),
  );
}

Map<String, dynamic> cloneJson(ProjectDocument p) =>
    jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;

ProjectDocument mutate(
  ProjectDocument p,
  void Function(Map<String, dynamic> d) f,
) {
  final d = cloneJson(p);
  f(d);
  return ProjectDocument.fromJson(d);
}

List<Map> mediaClips(Map d) => [
  for (final t in d['sequences'][0]['tracks'] as List)
    for (final c in t['items'] as List)
      if (c['source'] != null) c as Map,
];

Map clipIn(Map d, String id) => mediaClips(d).singleWhere((c) => c['id'] == id);

Map clipOf(ProjectDocument p, String id) => clipIn(p.toJson(), id);

Map trackOfClip(Map<String, dynamic> d, String id) {
  for (final t in d['sequences'][0]['tracks'] as List) {
    for (final c in t['items'] as List) {
      if (c['id'] == id) return t as Map;
    }
  }
  throw StateError(id);
}

Q q(Object? v) => Q.fromJson(Map<String, dynamic>.from(v as Map));

/// Media fields only: timelineRange / sourceRange / timeMap per clip id.
Map<String, Object?> mediaFields(ProjectDocument p) => {
  for (final c in mediaClips(p.toJson()))
    c['id'] as String: {
      'timelineRange': c['timelineRange'],
      'sourceRange': c['sourceRange'],
      'timeMap': c['timeMap'],
    },
};

/// Caption anchors and timing, ignoring version bumps.
List<Object?> captionFields(ProjectDocument p) => [
  for (final c in p.toJson()['captions'] as List)
    {
      'id': c['id'],
      'anchor': c['anchor'],
      'timelineRange': c['timelineRange'],
      'text': c['text'],
    },
];

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void expectRejectedUnchanged(ProjectDocument p, NleOp op, String expected) {
  final before = p.canonicalJson;
  expect(() => engine.apply(p, op), code(expected));
  expect(p.canonicalJson, before);
}

void expectInverseRestores(ProjectDocument p, NleOp op) {
  final r = engine.apply(p, op);
  final restored = engine.apply(r.document, r.inverse).document;
  expect(restored.canonicalJson, p.canonicalJson);
}

ProjectDocument withCue(
  ProjectDocument p,
  String clipId, {
  required bool source,
  Q? start,
  Q? duration,
  String id = 'cue-1',
}) {
  final host = clipOf(p, clipId);
  final cs = q(host['timelineRange']['start']);
  final cd = q(host['timelineRange']['duration']);
  var cue = CaptionCue(
    id,
    TimeRange(start ?? cs, duration ?? Q.of(1, 2)),
    'hello',
    manualFields: {'text', 'timing'},
  );
  cue = source
      ? cue.anchoredToSource(
          clipId: clipId,
          clipStart: cs,
          clipDuration: cd,
          sourceDuration: q(host['sourceRange']['duration']),
          rate: q(host['timeMap']['rate']),
        )
      : cue.anchoredToClip(clipId, cs, cd);
  return applyDoc(p, SetCaptions(CaptionStore([cue])));
}

Map cueOf(ProjectDocument p, [String id = 'cue-1']) =>
    (p.toJson()['captions'] as List).cast<Map>().singleWhere(
      (c) => c['id'] == id,
    );

void main() {
  group('T1 linked Slip', () {
    test('linked pair slip matches document layer and inverse restores', () {
      final p = linkedTwo();
      final nle = engine.apply(
        p,
        SlipClipOp(clipId: v0, sourceDelta: Q.of(1, 2)),
      );
      final doc = applyDoc(p, SlipClip(v0, Q.of(1, 2)));
      expect(mediaFields(nle.document), mediaFields(doc));
      expect(q(clipOf(nle.document, v0)['sourceRange']['start']), Q.of(1, 2));
      expect(q(clipOf(nle.document, a0)['sourceRange']['start']), Q.of(1, 2));
      expect(captionFields(nle.document), captionFields(doc));
      final restored = engine.apply(nle.document, nle.inverse).document;
      expect(restored.canonicalJson, p.canonicalJson);
    });

    test('includeLinks: false slips only the primary clip', () {
      final p = mutate(linkedTwo(), (d) {
        for (final g in d['linkGroups'] as List) {
          if (g['id'] == clipIn(d, v0)['linkGroupId']) {
            g['syncPolicy'] = 'allowOutOfSync';
          }
        }
      });
      final out = engine
          .apply(
            p,
            SlipClipOp(
              clipId: v0,
              sourceDelta: Q.of(1, 2),
              includeLinks: false,
            ),
          )
          .document;
      expect(q(clipOf(out, v0)['sourceRange']['start']), Q.of(1, 2));
      expect(q(clipOf(out, a0)['sourceRange']['start']), Q.of(0));
    });

    test('default includeLinks is true and const-constructible', () {
      final op = SlipClipOp(clipId: v0, sourceDelta: Q.of(1, 2));
      final roll = RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 2));
      final slide = SlideClipOp(
        leftId: v0,
        clipId: 'vb',
        rightId: 'vc',
        delta: Q.of(1, 2),
      );
      expect(op.includeLinks, isTrue);
      expect(roll.includeLinks, isTrue);
      expect(slide.includeLinks, isTrue);
    });
  });

  group('T2 linked Roll', () {
    test('linked pairs roll matches document layer with inverse', () {
      final p = linkedTwo();
      final nle = engine.apply(
        p,
        RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 2)),
      );
      final doc = applyDoc(p, RollCut(v0, 'vb', Q.of(1, 2)));
      expect(mediaFields(nle.document), mediaFields(doc));
      for (final id in [v0, a0]) {
        expect(
          q(clipOf(nle.document, id)['timelineRange']['duration']),
          Q.of(3, 2),
        );
      }
      for (final id in ['vb', a1]) {
        expect(
          q(clipOf(nle.document, id)['timelineRange']['start']),
          Q.of(3, 2),
        );
        expect(q(clipOf(nle.document, id)['sourceRange']['start']), Q.of(3, 2));
      }
      final restored = engine.apply(nle.document, nle.inverse).document;
      expect(restored.canonicalJson, p.canonicalJson);
    });

    test('heterogeneous partner rates use each clip own rate', () {
      final p = mutate(linkedTwo(), (d) {
        for (final id in [a0, a1]) {
          final c = clipIn(d, id);
          c['timeMap'] = {'kind': 'linear', 'rate': Q.of(1, 2).toJson()};
          final ss = q(c['sourceRange']['start']);
          final td = q(c['timelineRange']['duration']);
          c['sourceRange'] = {
            'start': (ss * Q.of(1, 2)).toJson(),
            'duration': (td * Q.of(1, 2)).toJson(),
          };
        }
      });
      final op = RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 2));
      final nle = engine.apply(p, op);
      final doc = applyDoc(p, RollCut(v0, 'vb', Q.of(1, 2)));
      expect(mediaFields(nle.document), mediaFields(doc));
      expect(
        q(clipOf(nle.document, a0)['sourceRange']['duration']),
        Q.of(3, 4),
      );
      expect(q(clipOf(nle.document, a1)['sourceRange']['start']), Q.of(3, 4));
      expect(q(clipOf(nle.document, 'vb')['sourceRange']['start']), Q.of(3, 2));
      expectInverseRestores(p, op);
    });

    test('J/L allowOutOfSync: linked roll refuses, includeLinks false rolls video only', () {
      final base = linkedTwo();
      var jl = engine
          .apply(
            base,
            SplitEditJLCutOp(
              videoClipId: 'vb',
              audioClipId: a1,
              edge: 'in',
              delta: Q.of(1, 2),
              target: 'audio',
            ),
          )
          .document;
      jl = mutate(jl, (d) {
        for (final g in d['linkGroups'] as List) {
          g['syncPolicy'] = 'allowOutOfSync';
        }
      });
      expectRejectedUnchanged(
        jl,
        RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 10)),
        'CLIPS_NOT_ADJACENT',
      );
      final out = engine
          .apply(
            jl,
            RollEditOp(
              leftId: v0,
              rightId: 'vb',
              delta: Q.of(1, 10),
              includeLinks: false,
            ),
          )
          .document;
      expect(q(clipOf(out, v0)['timelineRange']['duration']), Q.of(11, 10));
      expect(q(clipOf(out, a0)['timelineRange']['duration']), Q.of(1));
      expect(q(clipOf(out, a1)['timelineRange']['start']), Q.of(3, 2));
    });
  });

  group('T3 linked Slide', () {
    test(
      'linked triples slide matches document layer and inverse restores',
      () {
        final p = linkedThree();
        final op = SlideClipOp(
          leftId: v0,
          clipId: 'vb',
          rightId: 'vc',
          delta: Q.of(1, 2),
        );
        final nle = engine.apply(p, op);
        final doc = applyDoc(p, SlideClip(v0, 'vb', 'vc', Q.of(1, 2)));
        expect(mediaFields(nle.document), mediaFields(doc));
        for (final id in ['vb', a1]) {
          expect(
            q(clipOf(nle.document, id)['timelineRange']['start']),
            Q.of(3, 2),
          );
        }
        for (final id in [v0, a0]) {
          expect(
            q(clipOf(nle.document, id)['timelineRange']['duration']),
            Q.of(3, 2),
          );
        }
        final restored = engine.apply(nle.document, nle.inverse).document;
        expect(restored.canonicalJson, p.canonicalJson);
      },
    );

    test('negative linked slide matches document layer', () {
      final p = linkedThree();
      final op = SlideClipOp(
        leftId: v0,
        clipId: 'vb',
        rightId: 'vc',
        delta: Q.of(-1, 2),
      );
      final nle = engine.apply(p, op);
      final doc = applyDoc(p, SlideClip(v0, 'vb', 'vc', Q.of(-1, 2)));
      expect(mediaFields(nle.document), mediaFields(doc));
      expectInverseRestores(p, op);
    });

    test('includeLinks: false slides only the primary track triple', () {
      final p = mutate(linkedThree(), (d) {
        for (final g in d['linkGroups'] as List) {
          g['syncPolicy'] = 'allowOutOfSync';
        }
      });
      final out = engine
          .apply(
            p,
            SlideClipOp(
              leftId: v0,
              clipId: 'vb',
              rightId: 'vc',
              delta: Q.of(1, 2),
              includeLinks: false,
            ),
          )
          .document;
      expect(q(clipOf(out, 'vb')['timelineRange']['start']), Q.of(3, 2));
      expect(q(clipOf(out, a1)['timelineRange']['start']), Q.of(1));
      expect(q(clipOf(out, a0)['timelineRange']['duration']), Q.of(1));
    });
  });

  group('T4 locks, speed curves, non-linear maps, transitions', () {
    test(
      'partner track lock refuses slip/roll with TRACK_LOCKED, zero write',
      () {
        final p = mutate(linkedTwo(), (d) {
          trackOfClip(d, a0)['locked'] = true;
        });
        expectRejectedUnchanged(
          p,
          SlipClipOp(clipId: v0, sourceDelta: Q.of(1, 2)),
          'TRACK_LOCKED',
        );
        expectRejectedUnchanged(
          p,
          RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 2)),
          'TRACK_LOCKED',
        );
      },
    );

    test('partner sync-locked locked track refuses slide', () {
      final p = mutate(linkedThree(), (d) {
        final t = trackOfClip(d, a1);
        t['locked'] = true;
        t['syncLock'] = true;
      });
      expectRejectedUnchanged(
        p,
        SlideClipOp(leftId: v0, clipId: 'vb', rightId: 'vc', delta: Q.of(1, 2)),
        'SYNC_LOCK_VIOLATION',
      );
      final p2 = mutate(linkedThree(), (d) {
        final t = trackOfClip(d, a1);
        t['locked'] = true;
        t['syncLock'] = false;
      });
      expectRejectedUnchanged(
        p2,
        SlideClipOp(leftId: v0, clipId: 'vb', rightId: 'vc', delta: Q.of(1, 2)),
        'TRACK_LOCKED',
      );
    });

    for (final lock in [
      'sourceRange.start',
      'timelineRange.start',
      '*',
      'sourceRange',
    ]) {
      test(
        'partner lockedFields [$lock] refuses with FIELD_LOCKED, zero write',
        () {
          final p = mutate(linkedThree(), (d) {
            clipIn(d, a0)['lockedFields'] = [lock];
          });
          if (lock != 'timelineRange.start') {
            expectRejectedUnchanged(
              p,
              SlipClipOp(clipId: v0, sourceDelta: Q.of(1, 2)),
              'FIELD_LOCKED',
            );
          }
          expectRejectedUnchanged(
            p,
            RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 2)),
            'FIELD_LOCKED',
          );
          expectRejectedUnchanged(
            p,
            SlideClipOp(
              leftId: v0,
              clipId: 'vb',
              rightId: 'vc',
              delta: Q.of(1, 2),
            ),
            'FIELD_LOCKED',
          );
        },
      );
    }

    test('timelineRange.start lock does not block slip (sourceRange only)', () {
      final p = mutate(linkedTwo(), (d) {
        clipIn(d, a0)['lockedFields'] = ['timelineRange.start'];
      });
      final out = engine
          .apply(p, SlipClipOp(clipId: v0, sourceDelta: Q.of(1, 2)))
          .document;
      expect(q(clipOf(out, a0)['sourceRange']['start']), Q.of(1, 2));
    });

    test('unrelated field lock does not block slip', () {
      final p = mutate(linkedTwo(), (d) {
        clipIn(d, a0)['lockedFields'] = ['name'];
      });
      final out = engine
          .apply(p, SlipClipOp(clipId: v0, sourceDelta: Q.of(1, 2)))
          .document;
      expect(q(clipOf(out, a0)['sourceRange']['start']), Q.of(1, 2));
    });

    test(
      'speed curve on video or linked audio refuses roll/slide, zero write',
      () {
        final curved = applyDoc(
          linkedThree(),
          SetSpeedCurve(v0, [
            SpeedCurvePoint(Q.of(0), Q.of(1)),
            SpeedCurvePoint(Q.of(1), Q.of(1)),
          ]),
        );
        expect(clipHasSpeedCurveEffect(curved.toJson(), v0), isTrue);
        final audioCurved = mutate(curved, (d) {
          final ids = <String>[];
          for (final e in d['effects'] as List) {
            if (e['type'] == 'studio.fx/speedCurve') {
              e['owner']['id'] = a0;
              ids.add(e['id'] as String);
            }
          }
          clipIn(d, v0)['effectIds'] = <String>[];
          clipIn(d, a0)['effectIds'] = ids;
        });
        expect(clipHasSpeedCurveEffect(audioCurved.toJson(), a0), isTrue);
        for (final p in [curved, audioCurved]) {
          expectRejectedUnchanged(
            p,
            RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 2)),
            'UNSUPPORTED_EDIT_TECHNIQUE',
          );
          expectRejectedUnchanged(
            p,
            SlideClipOp(
              leftId: v0,
              clipId: 'vb',
              rightId: 'vc',
              delta: Q.of(1, 2),
            ),
            'UNSUPPORTED_EDIT_TECHNIQUE',
          );
        }
      },
    );

    test('piecewise timeMap refuses roll/slide without TypeError', () {
      final p = mutate(linkedThree(), (d) {
        clipIn(d, a2)['timeMap'] = {
          'kind': 'piecewise',
          'interpolation': 'linear',
          'knots': [
            {'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()},
            {'u': Q.of(1).toJson(), 'v': Q.of(1).toJson()},
          ],
        };
      });
      for (final op in <NleOp>[
        RollEditOp(leftId: 'vb', rightId: 'vc', delta: Q.of(1, 2)),
        SlideClipOp(leftId: v0, clipId: 'vb', rightId: 'vc', delta: Q.of(1, 2)),
      ]) {
        final before = p.canonicalJson;
        try {
          engine.apply(p, op);
          fail('expected refusal');
        } on StudioException catch (e) {
          expect(e.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
        }
        expect(p.canonicalJson, before);
      }
    });

    test('transition across rolled cut refuses TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL', () {
      final p = mutate(linkedThree(), (d) {
        final videoTrack = trackOfClip(d, v0);
        d['transitions'] = [
          {
            'id': 'axf-1',
            'version': '1',
            'sequenceId': d['sequences'][0]['id'],
            'trackId': videoTrack['id'],
            'leftClipId': v0,
            'rightClipId': 'vb',
            'cut': Q.of(1).toJson(),
            'before': Q.of(1, 5).toJson(),
            'after': Q.of(1, 5).toJson(),
            'kind': 'dissolve',
            'curve': 'linear',
            'missingHandlePolicy': 'reject',
            'enabled': true,
          },
        ];
      });
      expect(findTransitionConflictsInJson(p.toJson()), isEmpty);
      expectRejectedUnchanged(
        p,
        RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 2)),
        'TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL',
      );
      expectRejectedUnchanged(
        p,
        SlideClipOp(leftId: v0, clipId: 'vb', rightId: 'vc', delta: Q.of(1, 2)),
        'TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL',
      );
    });
  });

  group('T5 captions and unlinked regression', () {
    test('source-anchored cue follows linked slip like document layer', () {
      final p = withCue(
        linkedTwo(),
        v0,
        source: true,
        start: Q.of(1, 2),
        duration: Q.of(1, 2),
      );
      expect(cueOf(p)['anchor']['kind'], 'source');
      final op = SlipClipOp(clipId: v0, sourceDelta: Q.of(1, 2));
      final nle = engine.apply(p, op).document;
      final doc = applyDoc(p, SlipClip(v0, Q.of(1, 2)));
      expect(captionFields(nle), captionFields(doc));
      expect(mediaFields(nle), mediaFields(doc));
      expect(
        cueOf(nle)['anchor']['range']['start'],
        isNot(cueOf(p)['anchor']['range']['start']),
      );
      expectInverseRestores(p, op);
    });

    test(
      'source-anchored cue no longer covered refuses ANCHOR_OUT_OF_RANGE',
      () {
        final p = withCue(
          linkedTwo(),
          v0,
          source: true,
          start: Q.of(0),
          duration: Q.of(1, 4),
        );
        expectRejectedUnchanged(
          p,
          SlipClipOp(clipId: v0, sourceDelta: Q.of(1, 2)),
          'ANCHOR_OUT_OF_RANGE',
        );
      },
    );

    test('source-anchored cue on right clip re-hosts across roll like document layer', () {
      final p = withCue(
        linkedTwo(),
        'vb',
        source: true,
        start: Q.of(1),
        duration: Q.of(1, 4),
      );
      final op = RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 2));
      final nle = engine.apply(p, op).document;
      final doc = applyDoc(p, RollCut(v0, 'vb', Q.of(1, 2)));
      expect(captionFields(nle), captionFields(doc));
      expect(mediaFields(nle), mediaFields(doc));
      expectInverseRestores(p, op);
    });

    test('clipLocal cue follows roll and slide like document layer', () {
      final p = withCue(
        linkedThree(),
        'vb',
        source: false,
        start: Q.of(5, 4),
        duration: Q.of(1, 4),
      );
      expect(cueOf(p)['anchor']['kind'], 'clipLocal');
      final rollOp = RollEditOp(leftId: v0, rightId: 'vb', delta: Q.of(1, 2));
      final roll = engine.apply(p, rollOp).document;
      final rollDoc = applyDoc(p, RollCut(v0, 'vb', Q.of(1, 2)));
      expect(captionFields(roll), captionFields(rollDoc));
      expectInverseRestores(p, rollOp);

      final slideOp = SlideClipOp(
        leftId: v0,
        clipId: 'vb',
        rightId: 'vc',
        delta: Q.of(1, 6),
      );
      final slide = engine.apply(p, slideOp).document;
      final slideDoc = applyDoc(p, SlideClip(v0, 'vb', 'vc', Q.of(1, 6)));
      expect(captionFields(slide), captionFields(slideDoc));
      expect(q(cueOf(slide)['timelineRange']['start']), Q.of(17, 12));
      expectInverseRestores(p, slideOp);
    });

    test('unlinked clips keep slip/roll/slide behaviour and exact inverse', () {
      final p = unlinkedThree();
      final slipOp = SlipClipOp(clipId: 'b', sourceDelta: Q.of(-1, 2));
      final slip = engine.apply(p, slipOp).document;
      expect(q(clipOf(slip, 'b')['sourceRange']['start']), Q.of(1, 2));
      expectInverseRestores(p, slipOp);

      final rollOp = RollEditOp(leftId: v0, rightId: 'b', delta: Q.of(1, 2));
      final roll = engine.apply(p, rollOp).document;
      final rollDoc = applyDoc(p, RollCut(v0, 'b', Q.of(1, 2)));
      expect(mediaFields(roll), mediaFields(rollDoc));
      expectInverseRestores(p, rollOp);

      final slideOp = SlideClipOp(
        leftId: v0,
        clipId: 'b',
        rightId: 'c',
        delta: Q.of(1, 2),
      );
      final slide = engine.apply(p, slideOp).document;
      final slideDoc = applyDoc(p, SlideClip(v0, 'b', 'c', Q.of(1, 2)));
      expect(mediaFields(slide), mediaFields(slideDoc));
      expectInverseRestores(p, slideOp);

      expectRejectedUnchanged(
        p,
        RollEditOp(leftId: v0, rightId: 'c', delta: Q.of(1, 2)),
        'CLIPS_NOT_ADJACENT',
      );
      expectRejectedUnchanged(
        p,
        RollEditOp(leftId: v0, rightId: 'b', delta: Q.of(1)),
        'CLIP_TOO_SHORT',
      );
    });
  });
}
