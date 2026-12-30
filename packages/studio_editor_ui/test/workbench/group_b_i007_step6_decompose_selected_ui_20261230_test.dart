import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import '../professional/project_fixture.dart';

var _ids = 0;

doc.ProjectDocument _applyDoc(doc.ProjectDocument p, doc.EditOperation op) =>
    doc.applyEdit(p, op, nextVersion: (_) => '2', newId: () => 'u-${_ids++}');

doc.ProjectDocument _threeVideo() {
  _ids = 0;
  var p = doc.ProjectDocument.fromJson(
    jsonDecode(projectFixture) as Map<String, dynamic>,
  );
  final first =
      p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
  p = _applyDoc(p, doc.SplitClip(first, doc.Q.of(1), 'b'));
  return _applyDoc(p, doc.SplitClip('b', doc.Q.of(2), 'c'));
}

doc.ProjectDocument _linkedAvThree() {
  _ids = 0;
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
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
      'timeBase': doc.Q.of(1, 48000).toJson(),
    });
  (raw['assets'][0]['streams'] as List).add(st);
  var p = doc.ProjectDocument.fromJson(raw);
  final v0 =
      p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
  p = _applyDoc(p, doc.ExtractAudioClip(v0, 'audio-stream'));
  p = _applyDoc(p, doc.SplitClip(v0, doc.Q.of(1), 'vb'));
  return _applyDoc(p, doc.SplitClip('vb', doc.Q.of(2), 'vc'));
}

void _selectIds(DesktopWorkbenchSession session, List<String> ids) {
  session.clearSelection();
  for (var i = 0; i < ids.length; i++) {
    session.selectClip(ids[i], additive: i > 0);
  }
}

Future<void> _tapKey(WidgetTester tester, String keyName) async {
  final finder = find.byKey(Key(keyName));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Widget _toolbarHost(DesktopWorkbenchSession session) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      width: 2400,
      child: ProfessionalEditingToolbar(controller: session.professional),
    ),
  ),
);

void main() {
  group('T6: pro-decompose-compound button, selection & 1-step Undo/Redo', () {
    testWidgets('single video compound decompose + default selection + Undo/Redo', (
      tester,
    ) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.bindNleDocument(_threeVideo());

      await tester.pumpWidget(_toolbarHost(session));
      expect(find.byKey(const Key('pro-decompose-compound')), findsOneWidget);

      // Select 'b' and 'c' -> create compound via pro-compound.
      _selectIds(session, const ['b', 'c']);
      await _tapKey(tester, 'pro-compound');
      expect((c.nleDocument.toJson()['sequences'] as List).length, 2);

      final beforeDecompose = c.nleDocument.canonicalJson;
      // Newly created nest clip is selected by default; tap pro-decompose-compound.
      await _tapKey(tester, 'pro-decompose-compound');

      expect((c.nleDocument.toJson()['sequences'] as List).length, 1);
      expect(session.editMessage, contains('DecomposeCompoundClipOp'));
      // Newly restored clips 'b' and 'c' are selected by default.
      final selectedIds = session.selected.map((x) => x.id).toSet();
      expect(selectedIds, containsAll(['b', 'c']));

      final afterDecompose = c.nleDocument.canonicalJson;
      session.undo();
      expect(c.nleDocument.canonicalJson, beforeDecompose);
      session.redo();
      expect(c.nleDocument.canonicalJson, afterDecompose);
    });

    testWidgets('paired A/V compound decompose (single or paired selection) + Undo/Redo', (
      tester,
    ) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.bindNleDocument(_linkedAvThree());

      await tester.pumpWidget(_toolbarHost(session));
      final raw = c.nleDocument.toJson();
      final vTrack = (raw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'video',
      ) as Map;
      final aTrack = (raw['sequences'][0]['tracks'] as List).firstWhere(
        (t) => t['kind'] == 'audio',
      ) as Map;
      final v0 = (vTrack['items'] as List).first['id'] as String;
      final a0 = (aTrack['items'] as List).first['id'] as String;

      _selectIds(session, [v0, a0]);
      await _tapKey(tester, 'pro-compound');
      expect((c.nleDocument.toJson()['sequences'] as List).length, 2);
      final beforeDecompose = c.nleDocument.canonicalJson;

      // Both paired A/V nest clips are selected; tap pro-decompose-compound.
      expect(session.selected.length, 2);
      await _tapKey(tester, 'pro-decompose-compound');

      expect((c.nleDocument.toJson()['sequences'] as List).length, 1);
      final afterDecompose = c.nleDocument.canonicalJson;
      session.undo();
      expect(c.nleDocument.canonicalJson, beforeDecompose);
      session.redo();
      expect(c.nleDocument.canonicalJson, afterDecompose);
    });

    testWidgets('empty, non-compound, and unrelated multi-selection refuse cleanly', (
      tester,
    ) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final c = session.professional;
      c.bindNleDocument(_threeVideo());

      await tester.pumpWidget(_toolbarHost(session));
      final initialDoc = c.nleDocument.canonicalJson;
      final initialUndo = session.canUndo;

      // 1. Empty selection
      _selectIds(session, const []);
      await _tapKey(tester, 'pro-decompose-compound');
      expect(session.editMessage, contains('请先选择复合片段'));
      expect(c.nleDocument.canonicalJson, initialDoc);
      expect(session.canUndo, initialUndo);

      // 2. Normal non-compound clip
      session.selectClip('b');
      await _tapKey(tester, 'pro-decompose-compound');
      expect(session.editMessage, contains('不是复合片段'));
      expect(c.nleDocument.canonicalJson, initialDoc);
      expect(session.canUndo, initialUndo);

      // 3. Unrelated multi-selection
      _selectIds(session, const ['b', 'c']);
      await _tapKey(tester, 'pro-decompose-compound');
      expect(session.editMessage, contains('工程未改动'));
      expect(c.nleDocument.canonicalJson, initialDoc);
      expect(session.canUndo, initialUndo);
    });
  });
}
