import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

/// Two adjacent video clips on one track (cut at t=1s).
ProjectDocument twoClipFixture() {
  final d = jsonDecode(
    File('fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final s = d['sequences'][0] as Map;
  final t = s['tracks'][0] as Map;
  final left = Map<String, dynamic>.from(t['items'][0] as Map);
  left['id'] = 'zoom-left';
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['timeMap'] = {'kind': 'linear', 'rate': Q.of(1).toJson()};
  final right = Map<String, dynamic>.from(left);
  right['id'] = 'zoom-right';
  right['timelineRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  right['sourceRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  t['items'] = [left, right];
  s['duration'] = Q.of(2).toJson();
  return ProjectDocument.fromJson(d);
}

/// Three adjacent video clips on one track (cuts at t=1s and t=2s).
ProjectDocument threeClipFixture() {
  final d = twoClipFixture().toJson();
  final s = d['sequences'][0] as Map;
  final t = s['tracks'][0] as Map;
  final items = t['items'] as List;
  final third = Map<String, dynamic>.from(items[1] as Map);
  third['id'] = 'zoom-third';
  third['timelineRange'] = {
    'start': Q.of(2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  third['sourceRange'] = {
    'start': Q.of(1).toJson(),
    'duration': Q.of(1).toJson(),
  };
  items.add(third);
  s['duration'] = Q.of(3).toJson();
  return ProjectDocument.fromJson(d);
}

void main() {
  var serial = 2600;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'zt-${serial++}',
    nextVersion: (_) => '${serial++}',
  );

  test('SetZoomTransition writes effect + requiredFeature; no-op; Remove clears', () {
    final before = twoClipFixture();
    final after = edit(
      before,
      SetZoomTransition(
        'zoom-left',
        'zoom-right',
        Q.of(1, 5),
        Q.of(1, 5),
        mode: 'zoomIn',
      ),
    );
    final j = after.toJson();
    expect(j['requiredFeatures'], contains(zoomTransitionRequiredFeature));
    final zt = zoomTransitionEffects(j);
    expect(zt, hasLength(1));
    expect(zt.single['parameters']['mode'], 'zoomIn');
    expect(Q.fromJson(zt.single['parameters']['cut']), Q.of(1));

    // Exact same parameters -> true no-op (identical document).
    final noop = edit(
      after,
      SetZoomTransition(
        'zoom-left',
        'zoom-right',
        Q.of(1, 5),
        Q.of(1, 5),
        mode: 'zoomIn',
      ),
    );
    expect(identical(noop, after), isTrue);

    // Update mode -> zoomOut in place (same effect id).
    final updated = edit(
      after,
      SetZoomTransition(
        'zoom-left',
        'zoom-right',
        Q.of(1, 5),
        Q.of(1, 5),
        mode: 'zoomOut',
      ),
    );
    final zt2 = zoomTransitionEffects(updated.toJson());
    expect(zt2, hasLength(1));
    expect(zt2.single['id'], zt.single['id']);
    expect(zt2.single['parameters']['mode'], 'zoomOut');

    // Remove clears effect + requiredFeature.
    final removed = edit(
      updated,
      RemoveZoomTransition(zt2.single['id'] as String),
    );
    expect(zoomTransitionEffects(removed.toJson()), isEmpty);
    expect(
      removed.toJson()['requiredFeatures'],
      isNot(contains(zoomTransitionRequiredFeature)),
    );
  });

  test('illegal mode & extra parameter key refuse UNSUPPORTED_EDIT_TECHNIQUE', () {
    final before = twoClipFixture();
    expect(
      () => edit(
        before,
        SetZoomTransition(
          'zoom-left',
          'zoom-right',
          Q.of(1, 5),
          Q.of(1, 5),
          mode: 'crossZoomBlur',
        ),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    final withZt = edit(
      before,
      SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );
    final badJson = withZt.toJson();
    ((badJson['effects'] as List).single['parameters'] as Map)['blur'] = 1.0;
    expect(
      () => requireZoomTransitionProfile(badJson),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('locked track refuses FIELD_LOCKED on Set and Remove', () {
    final base = twoClipFixture();
    final withZt = edit(
      base,
      SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );
    final eid = zoomTransitionEffects(withZt.toJson()).single['id'] as String;

    final lockedBaseJson = base.toJson();
    (lockedBaseJson['sequences'][0]['tracks'][0] as Map)['locked'] = true;
    expect(
      () => edit(
        ProjectDocument.fromJson(lockedBaseJson),
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('FIELD_LOCKED'),
    );

    final lockedWithZtJson = withZt.toJson();
    (lockedWithZtJson['sequences'][0]['tracks'][0] as Map)['locked'] = true;
    expect(
      () => edit(
        ProjectDocument.fromJson(lockedWithZtJson),
        RemoveZoomTransition(eid),
      ),
      throwsCode('FIELD_LOCKED'),
    );
  });

  test('9-way bidirectional mutual exclusion: dissolve/lumaWipe/push/slide/wipe/dipToColor/irisWipe/clockWipe/speedCurve', () {
    final base = twoClipFixture();
    final withZoom = edit(
      base,
      SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );

    // 1. dissolve <-> zoom
    final withDissolve = edit(
      base,
      SetDissolve('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withDissolve,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(withZoom, SetDissolve('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5))),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 2. lumaWipe <-> zoom
    final withLuma = edit(
      base,
      SetLumaWipe('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5), softness: 0.1),
    );
    expect(
      () => edit(
        withLuma,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withZoom,
        SetLumaWipe('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5), softness: 0.1),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 3. push <-> zoom
    final withPush = edit(
      base,
      SetPushTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withPush,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withZoom,
        SetPushTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 4. slide <-> zoom
    final withSlide = edit(
      base,
      SetSlideTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withSlide,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withZoom,
        SetSlideTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 5. wipe <-> zoom
    final withWipe = edit(
      base,
      SetWipeTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withWipe,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withZoom,
        SetWipeTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 6. dipToColor <-> zoom
    final withDip = edit(
      base,
      SetDipToColorTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withDip,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withZoom,
        SetDipToColorTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 7. irisWipe <-> zoom
    final withIris = edit(
      base,
      SetIrisWipeTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withIris,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withZoom,
        SetIrisWipeTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 8. clockWipe <-> zoom
    final withClock = edit(
      base,
      SetClockWipeTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    );
    expect(
      () => edit(
        withClock,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withZoom,
        SetClockWipeTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // 9. speedCurve <-> zoom
    final pts = [
      SpeedCurvePoint(Q.of(0), Q.of(1)),
      SpeedCurvePoint(Q.of(1), Q.of(2)),
    ];
    final withSpeed = edit(base, SetSpeedCurve('zoom-left', pts));
    expect(
      () => edit(
        withSpeed,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(withZoom, SetSpeedCurve('zoom-left', pts)),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('same-track overlapping windows refuse UNSUPPORTED_EDIT_TECHNIQUE (including cross-type)', () {
    final three = threeClipFixture();
    final withFirst = edit(
      three,
      SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(3, 5)),
    );
    expect(
      () => edit(
        withFirst,
        SetZoomTransition('zoom-right', 'zoom-third', Q.of(3, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => edit(
        withFirst,
        SetClockWipeTransition('zoom-right', 'zoom-third', Q.of(3, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    // Reverse order: clockWipe first, overlapping zoom second.
    final clockFirst = edit(
      three,
      SetClockWipeTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(3, 5)),
    );
    expect(
      () => edit(
        clockFirst,
        SetZoomTransition('zoom-right', 'zoom-third', Q.of(3, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('CLIP_NOT_FOUND, REF_NOT_FOUND, HANDLE_UNAVAILABLE, non-adjacent, non-frame-aligned, and rate!=1 refuse', () {
    final base = twoClipFixture();
    expect(
      () => edit(
        base,
        SetZoomTransition('missing-clip', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('CLIP_NOT_FOUND'),
    );
    expect(
      () => edit(base, const RemoveZoomTransition('missing-effect')),
      throwsCode('NOT_FOUND'),
    );

    // Non-frame-aligned before/after.
    expect(
      () => edit(
        base,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 7), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // Handle unavailable: request 2s before when right clip only has 1s head handle.
    expect(
      () => edit(
        base,
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(2), Q.of(1, 5)),
      ),
      throwsCode('HANDLE_UNAVAILABLE'),
    );

    // Non-adjacent clips (left -> third on three-clip timeline).
    final three = threeClipFixture();
    expect(
      () => edit(
        three,
        SetZoomTransition('zoom-left', 'zoom-third', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // rate != 1 (keep sourceRange.duration == timelineRange.duration * rate).
    final fastJson = base.toJson();
    final fastLeft = fastJson['sequences'][0]['tracks'][0]['items'][0] as Map;
    (fastLeft['timeMap'] as Map)['rate'] = Q.of(2).toJson();
    (fastLeft['sourceRange'] as Map)['duration'] = Q.of(2).toJson();
    expect(
      () => edit(
        ProjectDocument.fromJson(fastJson),
        SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
      ),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );

    // REF_NOT_FOUND when effect points at missing clip in raw JSON.
    final withZt = edit(
      base,
      SetZoomTransition('zoom-left', 'zoom-right', Q.of(1, 5), Q.of(1, 5)),
    ).toJson();
    ((withZt['effects'] as List).single['parameters'] as Map)['rightClipId'] =
        'ghost-clip';
    expect(
      () => requireZoomTransitionProfile(withZt),
      throwsCode('REF_NOT_FOUND'),
    );
  });

  test('transitions[].kind = zoom still refuses S2_TRANSITION_KIND_UNSUPPORTED', () {
    final d = twoClipFixture().toJson();
    d['transitions'] = [
      {
        'id': 'tr-bad-zoom',
        'kind': 'zoom',
        'leftClipId': 'zoom-left',
        'rightClipId': 'zoom-right',
        'duration': Q.of(1, 5).toJson(),
      },
    ];
    expect(
      () => admitS2ProgramEffectsFromProjectJson(d),
      throwsCode('S2_TRANSITION_KIND_UNSUPPORTED'),
    );
  });

  test('S2 surface, DefinitionFingerprinter, projectJsonWithSingleVideoTrack, and TimelineVideoGraph integrate zoom', () {
    final base = twoClipFixture();
    final withZt = edit(
      base,
      SetZoomTransition(
        'zoom-left',
        'zoom-right',
        Q.of(1, 5),
        Q.of(1, 5),
        mode: 'zoomOut',
      ),
    );
    final j = withZt.toJson();
    admitS2ProgramEffectsFromProjectJson(j);
    String fpOf(ProjectDocument p) {
      final d = p.toJson();
      final s = d['sequences'][0] as Map;
      final bytes = <String, Uint8List>{
        for (final b in d['blobs'] as List) b['hash'] as String: Uint8List(0),
      };
      return DefinitionFingerprinter(
        p,
        bytes,
      ).source('sequence', s['id'] as String, s['version'] as String);
    }

    expect(fpOf(withZt), isNot(fpOf(base)));

    // Single-track copy retains zoom on kept track and strips feature on other track.
    final seqTrack =
        j['sequences'][0]['tracks'][0] as Map<String, dynamic>;
    final copyKept = projectJsonWithSingleVideoTrack(
      projectJson: j,
      videoTrack: seqTrack,
    );
    expect(zoomTransitionEffects(copyKept), hasLength(1));
    expect(copyKept['requiredFeatures'], contains(zoomTransitionRequiredFeature));

    final otherTrack = {
      'id': 'other-video-track',
      'sequenceId': j['sequences'][0]['id'],
      'name': 'V2',
      'kind': 'video',
      'order': 10,
      'locked': false,
      'muted': false,
      'solo': false,
      'syncLock': true,
      'targeted': false,
      'busId': null,
      'items': <dynamic>[],
    };
    final copyOther = projectJsonWithSingleVideoTrack(
      projectJson: j,
      videoTrack: otherTrack,
    );
    expect(zoomTransitionEffects(copyOther), isEmpty);
    expect(
      copyOther['requiredFeatures'],
      isNot(contains(zoomTransitionRequiredFeature)),
    );

    // TimelineVideoGraph sampling & compile emit only 'zoom' key.
    final graph = TimelineVideoGraph(withZt);
    final mid = graph.sample(Q.of(1));
    expect(mid.zoom, isNotNull);
    expect(mid.zoom!.mode, 'zoomOut');
    expect(mid.zoom!.progress, Q.of(1, 2));
    expect(mid.clockWipe, isNull);
    expect(mid.irisWipe, isNull);
    expect(mid.mixQ16, 0);

    final segments = graph.compileDissolves({
      'zoom-left': {'path': '/tmp/left.mp4', 'streamIndex': 0},
      'zoom-right': {'path': '/tmp/right.mp4', 'streamIndex': 0},
    });
    final zoomSegs = segments.where((s) => s.containsKey('zoom')).toList();
    expect(zoomSegs, hasLength(2));
    for (final zSeg in zoomSegs) {
      expect(zSeg['zoom']['mode'], 'zoomOut');
      expect((zSeg['zoom']['progress'] as List).length, zSeg['frameCount']);
      for (final forbidden in [
        'mixFramesQ16',
        'lumaWipe',
        'push',
        'slide',
        'wipe',
        'dipToColor',
        'irisWipe',
        'clockWipe',
      ]) {
        expect(zSeg.containsKey(forbidden), isFalse);
      }
    }
  });
}
