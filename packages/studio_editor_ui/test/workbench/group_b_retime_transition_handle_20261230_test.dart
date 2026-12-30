import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import '../professional/project_fixture.dart';

Map<String, dynamic> _videoFixtureRaw({
  int clipCount = 3,
  bool withSecondVideoTrack = false,
  bool withAudioTrackAndEqualPower = false,
  bool zeroTailHandleOnClip0 = false,
  bool withRightEndKeyframeOnClip1 = false,
}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final seq = raw['sequences'][0] as Map<String, dynamic>;
  final v1 = (seq['tracks'] as List)[0] as Map<String, dynamic>;
  final template = (v1['items'] as List)[0] as Map<String, dynamic>;
  final vAsset = (raw['assets'] as List)[0] as Map<String, dynamic>;
  final vStream = (vAsset['streams'] as List)[0] as Map<String, dynamic>;
  vStream['duration'] = doc.Q.of(10).toJson();

  v1['items'] = [
    for (var i = 0; i < clipCount; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'trackId': v1['id'],
        'timelineRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
        'sourceRange': {
          'start': doc.Q.of(
            zeroTailHandleOnClip0 && i == 0 ? 9 : i + 1,
          ).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
      },
  ];
  seq['duration'] = doc.Q.of(clipCount).toJson();

  if (withSecondVideoTrack) {
    (seq['tracks'] as List).add({
      'id': 'V2',
      'sequenceId': seq['id'],
      'name': 'V2',
      'kind': 'video',
      'order': (seq['tracks'] as List).length,
      'locked': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'targeted': true,
      'busId': null,
      'items': [
        for (var i = 0; i < 2; i++)
          {
            ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
            'id': 'v2-clip-$i',
            'trackId': 'V2',
            'timelineRange': {
              'start': doc.Q.of(i).toJson(),
              'duration': doc.Q.of(1).toJson(),
            },
            'sourceRange': {
              'start': doc.Q.of(i + 1).toJson(),
              'duration': doc.Q.of(1).toJson(),
            },
          },
      ],
    });
  }

  if (withAudioTrackAndEqualPower) {
    final aAsset = jsonDecode(jsonEncode(vAsset)) as Map<String, dynamic>;
    aAsset['id'] = 'asset-audio-1';
    aAsset['kind'] = 'audio';
    final aStream = (aAsset['streams'] as List)[0] as Map<String, dynamic>;
    aStream['id'] = 'stream-audio-1';
    aStream['type'] = 'audio';
    aStream['timeBase'] = doc.Q.of(1, 48000).toJson();
    aStream['sampleRate'] = 48000;
    aStream['channels'] = 2;
    aStream['channelLayout'] = 'stereo';
    aStream['duration'] = doc.Q.of(10).toJson();
    (raw['assets'] as List).add(aAsset);
    ((raw['rightsRecords'] as List)[0]['assetIds'] as List)
        .add('asset-audio-1');

    Map<String, dynamic> aClip(String id, int startSec) => {
      ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
      'id': id,
      'trackId': 'A1',
      'source': {
        'kind': 'asset',
        'id': 'asset-audio-1',
        'version': aAsset['version'],
        'streamId': 'stream-audio-1',
      },
      'timelineRange': {
        'start': doc.Q.of(startSec).toJson(),
        'duration': doc.Q.of(1).toJson(),
      },
      'sourceRange': {
        'start': doc.Q.of(startSec + 1).toJson(),
        'duration': doc.Q.of(1).toJson(),
      },
    };
    (seq['tracks'] as List).add({
      'id': 'A1',
      'sequenceId': seq['id'],
      'name': 'A1',
      'kind': 'audio',
      'order': (seq['tracks'] as List).length,
      'locked': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'targeted': true,
      'busId': seq['masterBusId'] ?? 'bus-master',
      'items': [aClip('a-0', 0), aClip('a-1', 1)],
    });
    raw['transitions'] = [
      {
        'id': 'axf-1',
        'version': '1',
        'sequenceId': seq['id'],
        'trackId': 'A1',
        'leftClipId': 'a-0',
        'rightClipId': 'a-1',
        'cut': doc.Q.of(1).toJson(),
        'before': doc.Q.of(1, 5).toJson(),
        'after': doc.Q.of(1, 5).toJson(),
        'kind': 'audioEqualPower',
        'curve': 'linear',
        'missingHandlePolicy': 'reject',
        'enabled': true,
      },
    ];
  }

  if (withRightEndKeyframeOnClip1) {
    final kfDoc = doc.ProjectDocument.fromJson(raw);
    var s = 500;
    final withKf = doc.applyEdit(
      kfDoc,
      doc.SetOpacityKeyframe('clip-1', doc.Q.of(1), 0.5),
      nextVersion: (_) => '${s++}',
      newId: () => 'kf-${s++}',
    );
    return withKf.toJson();
  }
  return raw;
}

DesktopWorkbenchSession _sessionWith(doc.ProjectDocument project) {
  final s = DesktopWorkbenchSession();
  s.professional.bindNleDocument(project);
  return s;
}

var _docOpSerial = 900;
doc.ProjectDocument _applyDocOp(doc.ProjectDocument d, doc.EditOperation op) {
  return doc.applyEdit(
    d,
    op,
    nextVersion: (_) => '${_docOpSerial++}',
    newId: () => 'op-${_docOpSerial++}',
  );
}

void _selectOnly(DesktopWorkbenchSession s, Set<String> ids) {
  s.selectClip(ids.first);
  for (final id in ids.skip(1)) {
    s.selectClip(id, additive: true);
  }
}

void main() {
  testWidgets('T2 ① + T3: constant-rate stretch refuses on dissolve/push/downstream cut, shows >=48dp button, explicit remove preserves unrelated transitions & 1-step undo/redo', (tester) async {
    var project = doc.ProjectDocument.fromJson(
      _videoFixtureRaw(clipCount: 3, withSecondVideoTrack: true),
    );
    // Dissolve on V1 between clip-0 and clip-1
    project = _applyDocOp(
      project,
      doc.SetDissolve('clip-0', 'clip-1', doc.Q.of(1, 5), doc.Q.of(1, 5)),
    );
    // Unrelated valid dissolve on V2 between v2-clip-0 and v2-clip-1
    project = _applyDocOp(
      project,
      doc.SetDissolve('v2-clip-0', 'v2-clip-1', doc.Q.of(1, 5), doc.Q.of(1, 5)),
    );

    final s = _sessionWith(project);
    final profBeforeJson = jsonEncode(s.professionalPanelPreview);
    final undoBefore = s.undoDepth;

    // Select clip-0 (dissolve left leg) and try 2.0x -> default reject
    _selectOnly(s, {'clip-0'});
    s.rateStretchSelected(2.0);
    expect(s.undoDepth, undoBefore);
    expect(s.clips.firstWhere((c) => c.id == 'clip-0').rate, 1.0);
    expect(jsonEncode(s.professionalPanelPreview), profBeforeJson);
    expect(s.editMessage, contains('工程未改动'));
    expect(s.pendingRetimeTransitionRemoval?.kind, PendingRetimeKind.constantRate);
    expect(
      () => doc.requireLocalEditingWritable(s.professional.nleDocument),
      returnsNormally,
    );

    // Also verify 0.5x on left leg and 2.0x on right leg reject with 0 undo
    s.rateStretchSelected(0.5);
    expect(s.undoDepth, undoBefore);
    expect(s.clips.firstWhere((c) => c.id == 'clip-0').rate, 1.0);

    _selectOnly(s, {'clip-1'});
    s.rateStretchSelected(2.0);
    expect(s.undoDepth, undoBefore);
    expect(s.clips.firstWhere((c) => c.id == 'clip-1').rate, 1.0);

    // Re-trigger 2.0x on clip-0 and verify ProTimelineEditor shows >=48x48dp button
    _selectOnly(s, {'clip-0'});
    s.rateStretchSelected(2.0);

    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: s,
            builder: (context, _) => ProTimelineEditor(session: s),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final btn = find.byKey(const Key('pro-timeline-retime-remove-transitions'));
    expect(btn, findsOneWidget);
    final btnSize = tester.getSize(btn);
    expect(btnSize.width, greaterThanOrEqualTo(48));
    expect(btnSize.height, greaterThanOrEqualTo(48));

    // T3: click explicit remove button -> removes only V1 dissolve, preserves V2 dissolve, 1 undo step
    await tester.ensureVisible(btn);
    await tester.tap(btn);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pro-timeline-retime-remove-transitions')), findsNothing);
    expect(s.undoDepth, undoBefore + 1);
    expect(s.clips.firstWhere((c) => c.id == 'clip-0').rate, 2.0);
    expect(s.clips.firstWhere((c) => c.id == 'clip-0').durationUs, 500000);
    expect(s.editMessage, contains('已移除 1 个冲突转场并完成变速'));
    final afterTr = s.professional.nleDocument.toJson()['transitions'] as List;
    expect(afterTr, hasLength(1));
    expect((afterTr.single as Map)['trackId'], 'V2');
    expect(
      () => doc.requireLocalEditingWritable(s.professional.nleDocument),
      returnsNormally,
    );

    // 1-step undo restores clip-0 rate/duration AND V1 dissolve
    s.undo();
    expect(s.clips.firstWhere((c) => c.id == 'clip-0').rate, 1.0);
    expect(s.clips.firstWhere((c) => c.id == 'clip-0').durationUs, 1000000);
    expect(s.professional.nleDocument.toJson()['transitions'] as List, hasLength(2));

    // 1-step redo restores stretched clip-0 AND V1 dissolve removed
    s.redo();
    expect(s.clips.firstWhere((c) => c.id == 'clip-0').rate, 2.0);
    expect(s.professional.nleDocument.toJson()['transitions'] as List, hasLength(1));
  });

  test('T2 ①: push transition left clip 2.0x and upstream clip shifting downstream dissolve both refuse', () {
    // Push on clip-0 -> clip-1
    var pushProj = doc.ProjectDocument.fromJson(_videoFixtureRaw(clipCount: 3));
    pushProj = _applyDocOp(
      pushProj,
      doc.SetPushTransition(
        'clip-0',
        'clip-1',
        doc.Q.of(1, 5),
        doc.Q.of(1, 5),
        direction: 'left',
      ),
    );
    final sp = _sessionWith(pushProj);
    final u0 = sp.undoDepth;
    _selectOnly(sp, {'clip-0'});
    sp.rateStretchSelected(2.0);
    expect(sp.undoDepth, u0);
    expect(sp.clips.firstWhere((c) => c.id == 'clip-0').rate, 1.0);
    expect(sp.pendingRetimeTransitionRemoval?.kind, PendingRetimeKind.constantRate);

    // Downstream dissolve on clip-1 -> clip-2; stretch upstream clip-0 -> cut shifts -> refuses
    var downProj = doc.ProjectDocument.fromJson(_videoFixtureRaw(clipCount: 3));
    downProj = _applyDocOp(
      downProj,
      doc.SetDissolve('clip-1', 'clip-2', doc.Q.of(1, 5), doc.Q.of(1, 5)),
    );
    final sd = _sessionWith(downProj);
    final ud = sd.undoDepth;
    _selectOnly(sd, {'clip-0'});
    sd.rateStretchSelected(2.0);
    expect(sd.undoDepth, ud);
    expect(sd.clips.firstWhere((c) => c.id == 'clip-0').rate, 1.0);
    expect(sd.pendingRetimeTransitionRemoval?.kind, PendingRetimeKind.constantRate);
  });

  test('T2 ②: OFF_FRAME_GRID (1.5x video), OFF_SAMPLE_GRID (1.5x audio), audioEqualPower (2.0x), and KEYFRAME_OUT_OF_RANGE refuse WITHOUT remove button', () {
    // 1. Video 1.5x with dissolve -> OFF_FRAME_GRID, NO remove button
    var vidProj = doc.ProjectDocument.fromJson(_videoFixtureRaw(clipCount: 2));
    vidProj = _applyDocOp(
      vidProj,
      doc.SetDissolve('clip-0', 'clip-1', doc.Q.of(1, 5), doc.Q.of(1, 5)),
    );
    final sv = _sessionWith(vidProj);
    final uv = sv.undoDepth;
    _selectOnly(sv, {'clip-0'});
    sv.rateStretchSelected(1.5);
    expect(sv.undoDepth, uv);
    expect(sv.clips.firstWhere((c) => c.id == 'clip-0').rate, 1.0);
    expect(sv.editMessage, contains('OFF_FRAME_GRID'));
    expect(sv.editMessage, contains('工程未改动'));
    expect(sv.pendingRetimeTransitionRemoval, isNull);

    // 2. Audio with audioEqualPower: 1.5x -> OFF_SAMPLE_GRID, 2.0x -> non-removable, both NO remove button
    final audProj = doc.ProjectDocument.fromJson(
      _videoFixtureRaw(clipCount: 2, withAudioTrackAndEqualPower: true),
    );
    final sa = _sessionWith(audProj);
    final ua = sa.undoDepth;
    _selectOnly(sa, {'a-0'});
    sa.rateStretchSelected(1.5);
    expect(sa.undoDepth, ua);
    expect(sa.clips.firstWhere((c) => c.id == 'a-0').rate, 1.0);
    expect(sa.editMessage, contains('OFF_SAMPLE_GRID'));
    expect(sa.editMessage, contains('工程未改动'));
    expect(sa.pendingRetimeTransitionRemoval, isNull);

    sa.rateStretchSelected(2.0);
    expect(sa.undoDepth, ua);
    expect(sa.clips.firstWhere((c) => c.id == 'a-0').rate, 1.0);
    expect(sa.editMessage, contains('工程未改动'));
    expect(sa.pendingRetimeTransitionRemoval, isNull);

    // 3. Right clip with end-of-clip keyframe (at t=1s) stretched to 2.0x (duration 0.5s) -> KEYFRAME_OUT_OF_RANGE, NO remove button
    var kfProj = doc.ProjectDocument.fromJson(
      _videoFixtureRaw(clipCount: 2, withRightEndKeyframeOnClip1: true),
    );
    kfProj = _applyDocOp(
      kfProj,
      doc.SetDissolve('clip-0', 'clip-1', doc.Q.of(1, 5), doc.Q.of(1, 5)),
    );
    final sk = _sessionWith(kfProj);
    final uk = sk.undoDepth;
    _selectOnly(sk, {'clip-1'});
    sk.rateStretchSelected(2.0);
    expect(sk.undoDepth, uk);
    expect(sk.clips.firstWhere((c) => c.id == 'clip-1').rate, 1.0);
    expect(sk.editMessage, contains('KEYFRAME_OUT_OF_RANGE'));
    expect(sk.editMessage, contains('工程未改动'));
    expect(sk.pendingRetimeTransitionRemoval, isNull);
  });

  test('T3: stale pending request refuses cleanly with zero writes', () {
    var project = doc.ProjectDocument.fromJson(_videoFixtureRaw(clipCount: 2));
    project = _applyDocOp(
      project,
      doc.SetDissolve('clip-0', 'clip-1', doc.Q.of(1, 5), doc.Q.of(1, 5)),
    );
    final s = _sessionWith(project);
    _selectOnly(s, {'clip-0'});
    s.rateStretchSelected(2.0);
    expect(s.pendingRetimeTransitionRemoval, isNotNull);

    // Mutate project to advance editVersion
    s.setClipGain('clip-1', -3.0);
    final undoBefore = s.undoDepth;
    final outcome = s.applyPendingRetimeRemovingConflictingTransitions();
    expect(outcome.ok, isFalse);
    expect(outcome.code, 'STALE_REQUEST');
    expect(outcome.message, contains('工程已变化'));
    expect(s.undoDepth, undoBefore);
    expect(s.pendingRetimeTransitionRemoval, isNull);
  });

  testWidgets('T4: speed curve invalid 1-point NOT misclassified, all 9 video transitions refuse + explicit remove button >=48dp + 1-step undo/redo + mutual exclusion', (tester) async {
    final validPoints = [
      doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1)),
      doc.SpeedCurvePoint(doc.Q.of(1), doc.Q.of(2)),
    ];

    final builders = <String, doc.EditOperation Function(String, String)>{
      'dissolve': (l, r) => doc.SetDissolve(l, r, doc.Q.of(1, 5), doc.Q.of(1, 5)),
      doc.lumaWipeEffectType: (l, r) => doc.SetLumaWipe(
        l,
        r,
        doc.Q.of(1, 5),
        doc.Q.of(1, 5),
        softness: 0.1,
        invert: false,
      ),
      doc.pushTransitionEffectType: (l, r) => doc.SetPushTransition(
        l,
        r,
        doc.Q.of(1, 5),
        doc.Q.of(1, 5),
        direction: 'left',
      ),
      doc.slideTransitionEffectType: (l, r) => doc.SetSlideTransition(
        l,
        r,
        doc.Q.of(1, 5),
        doc.Q.of(1, 5),
        direction: 'left',
      ),
      doc.wipeTransitionEffectType: (l, r) => doc.SetWipeTransition(
        l,
        r,
        doc.Q.of(1, 5),
        doc.Q.of(1, 5),
        direction: 'left',
      ),
      doc.dipToColorTransitionEffectType: (l, r) =>
          doc.SetDipToColorTransition(l, r, doc.Q.of(1, 5), doc.Q.of(1, 5)),
      doc.irisWipeTransitionEffectType: (l, r) =>
          doc.SetIrisWipeTransition(l, r, doc.Q.of(1, 5), doc.Q.of(1, 5)),
      doc.clockWipeTransitionEffectType: (l, r) =>
          doc.SetClockWipeTransition(l, r, doc.Q.of(1, 5), doc.Q.of(1, 5)),
      doc.zoomTransitionEffectType: (l, r) =>
          doc.SetZoomTransition(l, r, doc.Q.of(1, 5), doc.Q.of(1, 5)),
    };

    // Check all 9 video transitions refuse speed curve & create pending request
    for (final entry in builders.entries) {
      var proj = doc.ProjectDocument.fromJson(_videoFixtureRaw(clipCount: 2));
      proj = _applyDocOp(proj, entry.value('clip-0', 'clip-1'));
      final s = _sessionWith(proj);
      final u0 = s.undoDepth;
      final out = s.professional.applyInspectorSpeedCurve('clip-0', validPoints);
      expect(out.ok, isFalse, reason: entry.key);
      expect(out.message, contains('该片段参与转场'), reason: entry.key);
      expect(out.message, contains('工程未改动'), reason: entry.key);
      expect(s.undoDepth, u0, reason: entry.key);
      expect(
        s.pendingRetimeTransitionRemoval?.kind,
        PendingRetimeKind.speedCurve,
        reason: entry.key,
      );
    }

    // Invalid 1-point speed curve on dissolve clip -> NOT misclassified as transition conflict, clears stale pending request
    var dProj = doc.ProjectDocument.fromJson(_videoFixtureRaw(clipCount: 2));
    dProj = _applyDocOp(
      dProj,
      doc.SetDissolve('clip-0', 'clip-1', doc.Q.of(1, 5), doc.Q.of(1, 5)),
    );
    final s = _sessionWith(dProj);
    _selectOnly(s, {'clip-0'});
    // Mutual exclusion: first create constant-rate pending request
    s.rateStretchSelected(2.0);
    expect(s.pendingRetimeTransitionRemoval?.kind, PendingRetimeKind.constantRate);

    // Now invalid 1-point curve -> clears stale pending request, does NOT show remove button
    final badOut = s.professional.applyInspectorSpeedCurve('clip-0', [
      doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1)),
    ]);
    expect(badOut.ok, isFalse);
    expect(badOut.message, isNot(contains('移除冲突转场')));
    expect(s.pendingRetimeTransitionRemoval, isNull);

    // Valid speed curve -> creates speedCurve pending request; verify widget button >=48dp & explicit apply
    final refuseOut = s.professional.applyInspectorSpeedCurve('clip-0', validPoints);
    expect(refuseOut.ok, isFalse);
    expect(s.pendingRetimeTransitionRemoval?.kind, PendingRetimeKind.speedCurve);

    tester.view.physicalSize = const Size(900, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: s,
            builder: (context, _) => ProfessionalInspector(
              controller: s.professional,
              tab: '动效',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final btn = find.byKey(
      const Key('inspector-speed-curve-remove-transitions-apply'),
    );
    expect(btn, findsOneWidget);
    final btnSize = tester.getSize(btn);
    expect(btnSize.width, greaterThanOrEqualTo(48));
    expect(btnSize.height, greaterThanOrEqualTo(48));

    final undoBefore = s.undoDepth;
    await tester.ensureVisible(btn);
    await tester.tap(btn);
    await tester.pumpAndSettle();

    expect(s.undoDepth, undoBefore + 1);
    expect(s.professional.nleDocument.toJson()['transitions'] as List, isEmpty);
    expect(
      doc.speedCurveEffects(s.professional.nleDocument.toJson()),
      hasLength(1),
    );
    expect(find.byKey(const Key('inspector-speed-curve-remove-transitions-apply')), findsNothing);

    // 1-step undo/redo
    s.undo();
    expect(s.professional.nleDocument.toJson()['transitions'] as List, hasLength(1));
    expect(doc.speedCurveEffects(s.professional.nleDocument.toJson()), isEmpty);
    s.redo();
    expect(s.professional.nleDocument.toJson()['transitions'] as List, isEmpty);
    expect(
      doc.speedCurveEffects(s.professional.nleDocument.toJson()),
      hasLength(1),
    );
  });

  test('T5: transition-free fast path has 0 debugProfessionalJsonRoundTrips delta; upstream/other-track transitions & same-rate are not falsely refused', () {
    // 1. Transition-free project -> 0 round-trip delta
    final plain = doc.ProjectDocument.fromJson(_videoFixtureRaw(clipCount: 2));
    final sPlain = _sessionWith(plain);
    _selectOnly(sPlain, {'clip-0'});
    final rtBefore = sPlain.debugProfessionalJsonRoundTrips;
    final undoBefore = sPlain.undoDepth;
    sPlain.rateStretchSelected(2.0);
    expect(sPlain.debugProfessionalJsonRoundTrips - rtBefore, 0);
    expect(sPlain.undoDepth, undoBefore + 1);
    expect(sPlain.clips.firstWhere((c) => c.id == 'clip-0').rate, 2.0);

    // 2. Same-rate request on transition clip does not refuse
    var trProj = doc.ProjectDocument.fromJson(
      _videoFixtureRaw(clipCount: 3, withSecondVideoTrack: true),
    );
    trProj = _applyDocOp(
      trProj,
      doc.SetDissolve('clip-0', 'clip-1', doc.Q.of(1, 5), doc.Q.of(1, 5)),
    );
    final sTr = _sessionWith(trProj);
    _selectOnly(sTr, {'clip-0'});
    sTr.rateStretchSelected(1.0);
    expect(sTr.pendingRetimeTransitionRemoval, isNull);

    // 3. Downstream clip-2 (transition is upstream on clip-0->clip-1) stretches cleanly at 2.0x
    _selectOnly(sTr, {'clip-2'});
    final uDown = sTr.undoDepth;
    sTr.rateStretchSelected(2.0);
    expect(sTr.undoDepth, uDown + 1);
    expect(sTr.clips.firstWhere((c) => c.id == 'clip-2').rate, 2.0);

    // 4. Other track V2 clip stretches cleanly at 2.0x
    _selectOnly(sTr, {'v2-clip-0'});
    final uV2 = sTr.undoDepth;
    sTr.rateStretchSelected(2.0);
    expect(sTr.undoDepth, uV2 + 1);
    expect(sTr.clips.firstWhere((c) => c.id == 'v2-clip-0').rate, 2.0);
  });

  test('T6: multi-select atomic reject leaves ALL selected clips unchanged with 0 undo', () {
    var proj = doc.ProjectDocument.fromJson(
      _videoFixtureRaw(clipCount: 3, withSecondVideoTrack: true),
    );
    proj = _applyDocOp(
      proj,
      doc.SetDissolve('clip-0', 'clip-1', doc.Q.of(1, 5), doc.Q.of(1, 5)),
    );
    final s = _sessionWith(proj);
    final u0 = s.undoDepth;
    _selectOnly(s, {'clip-0', 'v2-clip-0'});
    s.rateStretchSelected(2.0);
    expect(s.undoDepth, u0);
    expect(s.clips.firstWhere((c) => c.id == 'clip-0').rate, 1.0);
    expect(s.clips.firstWhere((c) => c.id == 'v2-clip-0').rate, 1.0);
  });

  test('T7: adding dissolve/push with 0 tail handle refuses honestly; dissolve message does not mention iris wipe', () {
    final proj = doc.ProjectDocument.fromJson(
      _videoFixtureRaw(clipCount: 2, zeroTailHandleOnClip0: true),
    );
    final s = _sessionWith(proj);
    final u0 = s.undoDepth;

    final dOut = s.professional.applyInspectorDissolve(
      'clip-0',
      beforeFrames: 6,
      afterFrames: 6,
    );
    expect(dOut.ok, isFalse);
    expect(dOut.code, 'TRANSITION_HANDLE_MISSING');
    expect(dOut.message, contains('源素材余量不足'));
    expect(dOut.message, isNot(contains('圆形虹膜擦除')));
    expect(s.undoDepth, u0);

    final pOut = s.professional.applyInspectorPushTransition(
      'clip-0',
      beforeFrames: 6,
      afterFrames: 6,
      direction: 'left',
    );
    expect(pOut.ok, isFalse);
    expect(pOut.code, 'HANDLE_UNAVAILABLE');
    expect(pOut.message, contains('源素材余量不足'));
    expect(s.undoDepth, u0);
  });

  test('T8: Web-safe import boundary holds for all modified/added product files', () {
    final files = [
      '../studio_document/lib/transition_conflicts.dart',
      'lib/workbench_session.dart',
      'lib/professional_nle_adapter.dart',
      'lib/pro_timeline_editor.dart',
      'lib/inspector_speed_curve_editor.dart',
    ];
    for (final rel in files) {
      final f = File(rel).existsSync()
          ? File(rel)
          : File('packages/studio_editor_ui/$rel');
      expect(f.existsSync(), isTrue, reason: rel);
      final src = f.readAsStringSync();
      expect(src, isNot(contains("import 'dart:io'")), reason: rel);
      expect(
        src,
        isNot(contains("package:studio_editor_ui/studio_editor_ui.dart")),
        reason: rel,
      );
      expect(
        src,
        isNot(contains("package:studio_sdk/studio_sdk.dart")),
        reason: rel,
      );
    }
  });
}
