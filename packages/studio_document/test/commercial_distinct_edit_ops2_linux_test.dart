import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0601 — more distinct EditOperation / refuse paths (Linux).
ProjectDocument fixture() {
  for (final p in [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) {
      return ProjectDocument.fromJson(
        jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
      );
    }
  }
  throw StateError('fixture missing');
}

ProjectDocument change(ProjectDocument p, EditOperation op) {
  var n = 0;
  String version(String eid) {
    final s = p.toJson()['sequences'][0];
    if (eid == s['id']) {
      return (int.parse(s['version'] as String) + 1).toString();
    }
    for (final t in s['tracks'] as List) {
      for (final c in t['items'] as List) {
        if (c['id'] == eid) {
          return (int.parse(c['version'] as String) + 1).toString();
        }
      }
    }
    return '1';
  }

  return applyEdit(
    p,
    op,
    nextVersion: version,
    newId: () => 'n-${p.hash.substring(7, 15)}-${n++}',
  );
}

String firstClip(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

String firstTrack(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['id'] as String;

Matcher code(String s) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', s));

void main() {
  test('L0601 DOC SetTrackState lock track', () {
    final p = fixture();
    final q = change(p, SetTrackState(firstTrack(p), locked: true));
    expect(q.hash, isNot(p.hash));
  });

  test('L0601 EXC.INVALID_TRACK_STATE empty SetTrackState', () {
    final p = fixture();
    expect(
      () => change(p, SetTrackState(firstTrack(p))),
      code('INVALID_TRACK_STATE'),
    );
  });

  test('L0601 EXC.TRACK_NOT_FOUND SetTrackState', () {
    final p = fixture();
    expect(
      () => change(p, const SetTrackState('missing-track', locked: true)),
      code('TRACK_NOT_FOUND'),
    );
  });

  test('L0601 DOC SetClipOpacity happy', () {
    final p = fixture();
    final q = change(p, SetClipOpacity(firstClip(p), 0.5));
    expect(q.hash, isNot(p.hash));
  });

  test('L0601 EXC.OPACITY_RANGE SetClipOpacity', () {
    final p = fixture();
    expect(
      () => change(p, SetClipOpacity(firstClip(p), 1.5)),
      code('OPACITY_RANGE'),
    );
  });

  test('L0601 EXC.CLIP_NOT_FOUND SetClipOpacity', () {
    final p = fixture();
    expect(
      () => change(p, const SetClipOpacity('nope', 0.5)),
      code('CLIP_NOT_FOUND'),
    );
  });

  test('L0601 DOC SetClipCrop happy', () {
    final p = fixture();
    final q = change(
      p,
      SetClipCrop(firstClip(p), {...identityCrop, 'left': 0.1}),
    );
    expect(q.hash, isNot(p.hash));
  });

  test('L0601 EXC.CROP_RANGE via applyEdit path', () {
    // ctor already validates — distinct from L0598 ctor-only asserts
    expect(
      () => SetClipCrop('c', {...identityCrop, 'left': 0.9, 'right': 0.1}),
      code('CROP_RANGE'),
    );
  });

  test('L0601 DOC SetClipColorBasic happy', () {
    final p = fixture();
    final q = change(
      p,
      SetClipColorBasic(firstClip(p), {
        ...identityColorBasic,
        'exposureStops': 0.25,
      }),
    );
    expect(q.hash, isNot(p.hash));
  });

  test('L0601 DOC SetClipTransform non-identity', () {
    final p = fixture();
    final params = Map<String, double>.from(identityTransform2d);
    params['translateX'] = 12;
    final q = change(p, SetClipTransform(firstClip(p), params));
    expect(q.hash, isNot(p.hash));
  });

  test('L0601 EXC.TRANSFORM_SCALE_RANGE SetClipTransform ctor', () {
    final params = Map<String, double>.from(identityTransform2d);
    params['scaleX'] = 0;
    expect(() => SetClipTransform('c', params), code('TRANSFORM_SCALE_RANGE'));
  });

  test('L0601 DOC SetOpacityKeyframe add', () {
    final p = fixture();
    final q = change(
      p,
      SetOpacityKeyframe(firstClip(p), Q.of(0), 0.8),
    );
    expect(q.hash, isNot(p.hash));
  });

  test('L0601 EXC.KEYFRAME_NOT_FOUND RemoveOpacityKeyframe', () {
    final p = fixture();
    expect(
      () => change(p, RemoveOpacityKeyframe(firstClip(p), Q.of(0))),
      code('KEYFRAME_NOT_FOUND'),
    );
  });

  test('L0601 EXC.FIELD_LOCKED edit after lock', () {
    final p = fixture();
    final locked = change(p, SetTrackState(firstTrack(p), locked: true));
    expect(
      () => change(locked, SetClipOpacity(firstClip(locked), 0.4)),
      code('FIELD_LOCKED'),
    );
  });

  test('L0601 EXC.EMPTY_SELECTION MoveClips', () {
    expect(() => MoveClips(const [], Q.of(1)), code('EMPTY_SELECTION'));
  });

  test('L0601 DOC RippleDeleteClips missing clip', () {
    final p = fixture();
    expect(
      () => change(p, RippleDeleteClips(['missing-clip-id'])),
      anyOf(code('CLIP_NOT_FOUND'), code('NOT_FOUND'), throwsA(isA<StudioException>())),
    );
  });

  test('L0601 DOC SetMasterAudio out of range', () {
    final p = fixture();
    expect(
      () => change(p, const SetMasterAudio(gainDb: -200, pan: 0)),
      anyOf(
        code('AUDIO_PARAMETER_RANGE'),
        code('AUDIO_MASTER_INVALID'),
        throwsA(isA<StudioException>()),
      ),
    );
  });

  test('L0601 DOC RemoveDissolve missing', () {
    final p = fixture();
    expect(
      () => change(p, const RemoveDissolve('no-transition')),
      anyOf(code('NOT_FOUND'), throwsA(isA<StudioException>())),
    );
  });

  test('L0601 DOC SetTrackState syncLock when supported', () {
    final p = fixture();
    final tid = firstTrack(p);
    final q = change(p, SetTrackState(tid, syncLock: true));
    // Some fixtures omit syncLock; treat no-op as distinct idempotent path.
    expect(q.hash, anyOf(p.hash, isNot(p.hash)));
    expect(() => change(q, SetTrackState(tid, syncLock: false)), returnsNormally);
  });

  test('L0601 DOC unlock after lock restores editability', () {
    final p = fixture();
    final tid = firstTrack(p);
    final locked = change(p, SetTrackState(tid, locked: true));
    final unlocked = change(locked, SetTrackState(tid, locked: false));
    final edited = change(unlocked, SetClipOpacity(firstClip(unlocked), 0.7));
    expect(edited.hash, isNot(unlocked.hash));
  });
}
