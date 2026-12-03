import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';

import 'project_fixture.dart';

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

doc.ProjectDocument linkedPair() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final source =
      Map<String, dynamic>.from(raw['assets'][0]['streams'][0] as Map)..addAll({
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
        'timeBase': doc.Q.of(1, 48000).toJson(),
      });
  (raw['assets'][0]['streams'] as List).add(source);
  final p = doc.ProjectDocument.fromJson(raw);
  var id = 0;
  return doc.applyEdit(
    p,
    doc.ExtractAudioClip(
      raw['sequences'][0]['tracks'][0]['items'][0]['id'] as String,
      'audio-stream',
    ),
    nextVersion: (_) => '2',
    newId: () => 'extracted-${id++}',
  );
}

void main() {
  for (final mode in [
    ProfessionalEditMode.ripple,
    ProfessionalEditMode.roll,
    ProfessionalEditMode.slip,
    ProfessionalEditMode.slide,
  ]) {
    test('${mode.name} executes NleEngine and roundtrips shared history', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      c.bindNleDocument(threeClips());
      s.selectClip(mode == ProfessionalEditMode.roll ? 'clip-0' : 'clip-1');
      c.setMode(mode);
      final before = jsonEncode(s.toProjectJson());
      c.stepProfessional(1);
      expect(s.editMessage, contains('已执行'));
      final after = jsonEncode(s.toProjectJson());
      expect(after, isNot(before));
      s.undo();
      expect(jsonEncode(s.toProjectJson()), before);
      s.redo();
      expect(jsonEncode(s.toProjectJson()), after);
    });
  }
  test('compound projects a nested sequence, undo restores all members', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    c.bindNleDocument(threeClips());
    s.selectClip('clip-0');
    s.selectClip('clip-1', additive: true);
    final before = jsonEncode(s.toProjectJson());
    c.compound();
    expect(s.editMessage, contains('已执行'));
    expect(s.clips, hasLength(2));
    expect((c.data['nleDocument'] as Map)['sequences'], hasLength(2));
    s.undo();
    expect(jsonEncode(s.toProjectJson()), before);
  });
  test(
    'linked audio metadata survives projection and detach is reversible',
    () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      c.bindNleDocument(linkedPair());
      final audio = s.tracks.firstWhere((t) => c.isAudioTrack(t.id));
      expect(audio.id, isNotEmpty);
      s.selectClip(s.clips.first.id);
      final before = jsonEncode(s.toProjectJson());
      c.detach();
      expect(s.editMessage, contains('已执行'));
      s.undo();
      expect(jsonEncode(s.toProjectJson()), before);
    },
  );
}
