import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import '../professional/project_fixture.dart';

doc.ProjectDocument threeClips() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>,
      track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['items'] = [
    for (var i = 0; i < 3; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'sourceRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
        'timelineRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
      },
  ];
  return doc.ProjectDocument.fromJson(raw);
}

WorkbenchClip _clip(DesktopWorkbenchSession s, String id) =>
    s.clips.firstWhere((c) => c.id == id);

WorkbenchTrack _track(DesktopWorkbenchSession s, String id) =>
    s.tracks.firstWhere((t) => t.id == id);

void main() {
  test('professional NLE +1 frame publish keeps session clip mute/gain and track visible/gainDb', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    c.bindNleDocument(threeClips());
    expect(
      s.clips.map((c) => c.id),
      containsAll(['clip-0', 'clip-1', 'clip-2']),
    );
    final trackId = _clip(s, 'clip-1').trackId;

    // Product timeline controls: clip mute toggle and clip static gain +3 dB,
    // track Eye (visible) toggle. Track gainDb is a session field with no
    // product button; set it through the same session setter.
    s.selectClip('clip-1');
    s.toggleMuteSelected();
    s.setClipGain('clip-1', _clip(s, 'clip-1').gainDb + 3);
    s.setTrack(trackId, visible: false, gainDb: -4);
    expect(_clip(s, 'clip-1').muted, isTrue);
    expect(_clip(s, 'clip-1').gainDb, 3);
    expect(_track(s, trackId).visible, isFalse);
    expect(_track(s, trackId).gainDb, -4);

    // Product professional toolbar "+1帧" in ripple mode -> applyNle -> _publish.
    c.setMode(ProfessionalEditMode.ripple);
    c.stepProfessional(1);
    expect(s.editMessage, contains('已执行'));

    final after = _clip(s, 'clip-1');
    expect(after.muted, isTrue, reason: 'NLE republish dropped clip muted');
    expect(after.gainDb, 3, reason: 'NLE republish dropped clip gainDb');
    expect(_clip(s, 'clip-0').muted, isFalse);
    expect(_clip(s, 'clip-0').gainDb, 0);
    expect(
      _track(s, trackId).visible,
      isFalse,
      reason: 'NLE republish dropped track visible',
    );
    expect(
      _track(s, trackId).gainDb,
      -4,
      reason: 'NLE republish dropped track gainDb',
    );
  });

  test('NLE publish does not write session clip muted/gainDb into project clip JSON', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    c.bindNleDocument(threeClips());
    s.selectClip('clip-1');
    s.toggleMuteSelected();
    s.setClipGain('clip-1', 3);
    final raw = c.nleDocument.toJson();
    final seq = (raw['sequences'] as List).firstWhere(
      (x) => x['id'] == raw['rootSequenceId'],
    ) as Map;
    final item = [
      for (final t in seq['tracks'] as List)
        for (final i in t['items'] as List)
          if (i['id'] == 'clip-1') i as Map,
    ].single;
    expect(item.containsKey('muted'), isFalse);
    expect(item.containsKey('gainDb'), isFalse);
    expect(item['enabled'], isTrue);
  });

  test('rebinding the same NLE document keeps session mute/gain by clip and track id', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    c.bindNleDocument(threeClips());
    final trackId = _clip(s, 'clip-2').trackId;
    s.selectClip('clip-2');
    s.toggleMuteSelected();
    s.setClipGain('clip-2', -6);
    s.setTrack(trackId, visible: false);

    c.bindNleDocument(threeClips());

    expect(_clip(s, 'clip-2').muted, isTrue);
    expect(_clip(s, 'clip-2').gainDb, -6);
    expect(_track(s, trackId).visible, isFalse);
  });
}
