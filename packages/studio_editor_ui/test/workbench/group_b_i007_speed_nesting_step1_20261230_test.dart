import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import '../professional/project_fixture.dart';

doc.ProjectDocument twoClipsFixture({
  doc.Q? clip0Dur,
  doc.Q? clip1Dur,
  doc.Q? clip0Rate,
}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  for (final a in raw['assets'] as List) {
    for (final st in ((a as Map)['streams'] as List? ?? const [])) {
      (st as Map)['duration'] = doc.Q.of(60).toJson();
    }
  }
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final track = (seq['tracks'] as List).first as Map<String, dynamic>;
  final template = (track['items'] as List).first as Map<String, dynamic>;
  final d0 = clip0Dur ?? doc.Q.of(2);
  final d1 = clip1Dur ?? doc.Q.of(2);
  final r0 = clip0Rate ?? doc.Q.of(1);

  Map<String, dynamic> mk(String id, doc.Q start, doc.Q dur, doc.Q rate) {
    final m = jsonDecode(jsonEncode(template)) as Map<String, dynamic>;
    m['id'] = id;
    m['version'] = '1';
    m['timelineRange'] = {'start': start.toJson(), 'duration': dur.toJson()};
    m['sourceRange'] = {
      'start': doc.Q.of(0).toJson(),
      'duration': (dur * rate).toJson(),
    };
    m['timeMap'] = {'kind': 'linear', 'rate': rate.toJson()};
    m['effectIds'] = <Object?>[];
    return m;
  }

  track['items'] = [
    mk('clip-0', doc.Q.of(0), d0, r0),
    mk('clip-1', d0, d1, doc.Q.of(1)),
  ];
  seq['duration'] = (d0 + d1).toJson();
  return doc.ProjectDocument.fromJson(raw);
}

List<doc.SpeedCurvePoint> curvePoints(doc.Q dur) {
  final half = dur / doc.Q.of(2);
  return [
    doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1, 2)),
    doc.SpeedCurvePoint(half, doc.Q.of(3, 2)),
    doc.SpeedCurvePoint(dur, doc.Q.of(1, 2)),
  ];
}

String findNestId(doc.ProjectDocument d) {
  final rootId = d.toJson()['rootSequenceId'] as String;
  final root = (d.toJson()['sequences'] as List)
      .cast<Map>()
      .singleWhere((s) => s['id'] == rootId);
  for (final t in root['tracks'] as List) {
    for (final i in (t as Map)['items'] as List) {
      final m = i as Map;
      if (m['source'] is Map && m['source']['kind'] == 'sequence') {
        return m['id'] as String;
      }
    }
  }
  throw StateError('no nest clip found');
}

Map findClip(doc.ProjectDocument d, String id) {
  for (final s in d.toJson()['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      for (final i in (t as Map)['items'] as List) {
        if ((i as Map)['id'] == id) return i;
      }
    }
  }
  throw StateError('missing clip $id');
}

Map findSeq(doc.ProjectDocument d, String id) => (d.toJson()['sequences'] as List)
    .cast<Map>()
    .singleWhere((s) => s['id'] == id);

var _idSeq = 0;
String _uid() => 'ui-i007-${_idSeq++}';

void main() {
  setUp(() => _idSeq = 0);
  group('T6: workbench trimNestedChildClip ±1 frame', () {
    test('rate-1 child clip ±1 frame succeeds without crashing on single-sequence copy', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final base = twoClipsFixture();
      final comp = doc.applyEdit(
        base,
        const doc.MakeCompound(['clip-0'], 'seq-child', 'Normal'),
        nextVersion: (_) => '2',
        newId: _uid,
      );
      s.professional.bindNleDocument(comp);
      final nestId = findNestId(s.professional.nleDocument);
      s.professional.enterNestedEditable(nestClipId: nestId);
      expect(s.professional.nestedEntryStack, isNotEmpty);

      s.professional.trimNestedChildClip('clip-0', -1);
      final childAfter = s.professional.nestedChildWorkingCopy!;
      final item = ((childAfter['tracks'] as List)[0]['items'] as List)[0] as Map;
      expect(
        doc.Q.fromJson(Map<String, dynamic>.from(item['timelineRange']['duration'] as Map)),
        doc.Q.of(59, 30),
      );
      expect(
        doc.Q.fromJson(Map<String, dynamic>.from(item['sourceRange']['duration'] as Map)),
        doc.Q.of(59, 30),
      );
    });

    test('constant 2x child clip -1 frame scales sourceRange by 2x and clamp writeback succeeds', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final base = twoClipsFixture(clip0Rate: doc.Q.of(2));
      final comp = doc.applyEdit(
        base,
        const doc.MakeCompound(['clip-0'], 'seq-child', 'FastChild'),
        nextVersion: (_) => '2',
        newId: _uid,
      );
      s.professional.bindNleDocument(comp);
      final nestId = findNestId(s.professional.nleDocument);
      s.professional.enterNestedEditable(nestClipId: nestId);

      s.professional.trimNestedChildClip('clip-0', -1);
      final childAfter = s.professional.nestedChildWorkingCopy!;
      final item = ((childAfter['tracks'] as List)[0]['items'] as List)[0] as Map;
      final nextTimeline = doc.Q.fromJson(
        Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
      );
      final nextSource = doc.Q.fromJson(
        Map<String, dynamic>.from(item['sourceRange']['duration'] as Map),
      );
      expect(nextTimeline, doc.Q.of(59, 30));
      expect(nextSource, nextTimeline * doc.Q.of(2));

      s.professional.nestedEntryStack.last.defaultLengthPolicy = 'clamp';
      final outcome = s.professional.evaluateNestedWriteback(dryRun: false);
      expect(outcome.ok, isTrue, reason: outcome.message);
    });

    test('curved child clip and nonlinear piecewise child clip refuse ±1 frame without touching localUndo/localRedo', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final base = twoClipsFixture();
      final curved = doc.applyEdit(
        base,
        doc.SetSpeedCurve('clip-0', curvePoints(doc.Q.of(2))),
        nextVersion: (_) => '2',
        newId: _uid,
      );
      final comp = doc.applyEdit(
        curved,
        const doc.MakeCompound(['clip-0'], 'seq-child', 'CurvedChild'),
        nextVersion: (_) => '3',
        newId: _uid,
      );
      s.professional.bindNleDocument(comp);
      final nestId = findNestId(s.professional.nleDocument);
      s.professional.enterNestedEditable(nestClipId: nestId);

      final frame = s.professional.nestedEntryStack.last;
      frame.localRedo.add({'sentinel': true});
      final beforeCopy = jsonEncode(s.professional.nestedChildWorkingCopy);

      s.professional.trimNestedChildClip('clip-0', -1);
      expect(jsonEncode(s.professional.nestedChildWorkingCopy), beforeCopy);
      expect(frame.localUndo, isEmpty);
      expect(frame.localRedo, hasLength(1));
      expect(s.editMessage, contains('SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE'));

      final s2 = DesktopWorkbenchSession();
      addTearDown(s2.dispose);
      final comp2 = doc.applyEdit(
        twoClipsFixture(),
        const doc.MakeCompound(['clip-0'], 'seq-child', 'PiecewiseChild'),
        nextVersion: (_) => '2',
        newId: _uid,
      );
      s2.professional.bindNleDocument(comp2);
      s2.professional.enterNestedEditable(nestClipId: findNestId(comp2));
      final pwCopy = s2.professional.nestedChildWorkingCopy!;
      final pwItem = ((pwCopy['tracks'] as List)[0]['items'] as List)[0] as Map;
      pwItem['timeMap'] = {
        'kind': 'piecewise',
        'knots': [
          {'timeline': doc.Q.of(0).toJson(), 'source': doc.Q.of(0).toJson()},
          {'timeline': doc.Q.of(2).toJson(), 'source': doc.Q.of(2).toJson()},
        ],
      };
      final frame2 = s2.professional.nestedEntryStack.last;
      frame2.localRedo.add({'sentinel': true});
      final beforePw = jsonEncode(pwCopy);

      s2.professional.trimNestedChildClip('clip-0', -1);
      expect(jsonEncode(s2.professional.nestedChildWorkingCopy), beforePw);
      expect(frame2.localUndo, isEmpty);
      expect(frame2.localRedo, hasLength(1));
      expect(s2.editMessage, contains('SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE'));
    });
  });

  group('T7: workbench writeback, extend rate preservation/block, versions, undo & honesty gate', () {
    test('curved child compound & 2x compound unchanged writeback succeed, pop stack, 1-step undo', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final base = twoClipsFixture();
      final curved = doc.applyEdit(
        base,
        doc.SetSpeedCurve('clip-0', curvePoints(doc.Q.of(2))),
        nextVersion: (_) => '2',
        newId: _uid,
      );
      final comp = doc.applyEdit(
        curved,
        const doc.MakeCompound(['clip-0'], 'seq-child', 'CurvedChild'),
        nextVersion: (_) => '3',
        newId: _uid,
      );
      s.professional.bindNleDocument(comp);
      final nestId = findNestId(s.professional.nleDocument);
      final beforeJson = s.professional.nleDocument.canonicalJson;
      final beforeUndo = s.undoDepth;
      final childVerBefore = int.parse(
        findSeq(s.professional.nleDocument, 'seq-child')['version'] as String,
      );

      s.professional.enterNestedEditable(nestClipId: nestId);
      final rtBefore = s.debugProfessionalJsonRoundTrips;
      final res = s.professional.evaluateNestedWriteback(dryRun: false);
      final rtDelta = s.debugProfessionalJsonRoundTrips - rtBefore;
      expect(res.ok, isTrue, reason: res.message);
      expect(s.professional.nestedEntryStack, isEmpty);
      expect(s.undoDepth, beforeUndo + 1);
      // Compare round-trip delta against baseline rate-1 unchanged writeback.
      final sBase = DesktopWorkbenchSession();
      addTearDown(sBase.dispose);
      final compBase = doc.applyEdit(
        twoClipsFixture(),
        const doc.MakeCompound(['clip-0'], 'seq-base', 'Base'),
        nextVersion: (_) => '2',
        newId: _uid,
      );
      sBase.professional.bindNleDocument(compBase);
      sBase.professional.enterNestedEditable(nestClipId: findNestId(compBase));
      final baseRtBefore = sBase.debugProfessionalJsonRoundTrips;
      final baseRes = sBase.professional.evaluateNestedWriteback(dryRun: false);
      expect(baseRes.ok, isTrue);
      final baseRtDelta = sBase.debugProfessionalJsonRoundTrips - baseRtBefore;
      expect(rtDelta, baseRtDelta);

      final childVerAfter = int.parse(
        findSeq(s.professional.nleDocument, 'seq-child')['version'] as String,
      );
      expect(childVerAfter, greaterThan(childVerBefore));

      s.undo();
      expect(s.professional.nleDocument.canonicalJson, beforeJson);
    });

    test('curved nest clip child -1 frame + extend returns NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED without fallback', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final comp = doc.applyEdit(
        twoClipsFixture(),
        const doc.MakeCompound(['clip-0'], 'seq-child', 'Child'),
        nextVersion: (_) => '2',
        newId: _uid,
      );
      final nestId = findNestId(comp);
      final curvedNest = doc.applyEdit(
        comp,
        doc.SetSpeedCurve(nestId, curvePoints(doc.Q.of(2))),
        nextVersion: (_) => '3',
        newId: _uid,
      );
      s.professional.bindNleDocument(curvedNest);
      final beforeJson = s.professional.nleDocument.canonicalJson;
      final beforeUndo = s.undoDepth;

      s.professional.enterNestedEditable(nestClipId: nestId);
      s.professional.trimNestedChildClip('clip-0', -1);
      s.professional.nestedEntryStack.last.defaultLengthPolicy = 'extend';

      final res = s.professional.evaluateNestedWriteback(dryRun: false);
      expect(res.ok, isFalse);
      expect(res.code, doc.nestSpeedCurveLengthChangeUnsupported);
      expect(s.undoDepth, beforeUndo);
      expect(s.professional.nleDocument.canonicalJson, beforeJson);
      expect(s.professional.nestedEntryStack, isNotEmpty);
    });

    test('0.5x constant-rate nest child grows + extend preserves 0.5x and passes requireLocalEditingWritable', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final comp = doc.applyEdit(
        twoClipsFixture(clip0Dur: doc.Q.of(2), clip1Dur: doc.Q.of(2)),
        const doc.MakeCompound(['clip-0'], 'seq-child', 'HalfSpeed'),
        nextVersion: (_) => '2',
        newId: _uid,
      );
      final rootId = comp.toJson()['rootSequenceId'] as String;
      final nestId = findNestId(comp);
      final raw = comp.toJson();
      final rootSeq = (raw['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == rootId);
      final track = (rootSeq['tracks'] as List).first as Map;
      final nest = (track['items'] as List)
          .cast<Map>()
          .singleWhere((c) => c['id'] == nestId);
      nest['timeMap'] = {'kind': 'linear', 'rate': doc.Q.of(1, 2).toJson()};
      nest['timelineRange'] = {
        'start': doc.Q.of(0).toJson(),
        'duration': doc.Q.of(4).toJson(),
      };
      final clip1 = (track['items'] as List)
          .cast<Map>()
          .singleWhere((c) => c['id'] == 'clip-1');
      clip1['timelineRange'] = {
        'start': doc.Q.of(8).toJson(),
        'duration': doc.Q.of(2).toJson(),
      };
      track['items'] = [
        nest,
        {
          'id': 'gap-mid',
          'trackId': track['id'],
          'timelineRange': {
            'start': doc.Q.of(4).toJson(),
            'duration': doc.Q.of(4).toJson(),
          },
        },
        clip1,
      ];
      rootSeq['duration'] = doc.Q.of(10).toJson();
      final halfDoc = doc.ProjectDocument.fromJson(raw);
      doc.requireLocalEditingWritable(halfDoc);

      s.professional.bindNleDocument(halfDoc);
      s.professional.enterNestedEditable(nestClipId: nestId);
      s.professional.trimNestedChildClip('clip-0', 30);
      s.professional.nestedEntryStack.last.defaultLengthPolicy = 'extend';

      final res = s.professional.evaluateNestedWriteback(dryRun: false);
      expect(res.ok, isTrue, reason: res.message);
      final afterDoc = s.professional.nleDocument;
      expect(() => doc.requireLocalEditingWritable(afterDoc), returnsNormally);
      final afterNest = findClip(afterDoc, nestId);
      expect(
        doc.Q.fromJson(Map<String, dynamic>.from(afterNest['timeMap']['rate'] as Map)),
        doc.Q.of(1, 2),
      );
      expect(
        doc.Q.fromJson(Map<String, dynamic>.from(afterNest['timelineRange']['duration'] as Map)),
        doc.Q.of(6),
      );
      expect(
        doc.Q.fromJson(
          Map<String, dynamic>.from(
            findClip(afterDoc, 'clip-1')['timelineRange']['start'] as Map,
          ),
        ),
        doc.Q.of(8),
      );
    });

    test('child clip SetSpeedCurve via workbench advances child clip & sequence versions', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final comp = doc.applyEdit(
        twoClipsFixture(),
        const doc.MakeCompound(['clip-0'], 'seq-child', 'ChildVer'),
        nextVersion: (_) => '1',
        newId: _uid,
      );
      s.professional.bindNleDocument(comp);
      final beforeChildSeqVer = int.parse(
        findSeq(s.professional.nleDocument, 'seq-child')['version'] as String,
      );
      final beforeClipVer = int.parse(
        findClip(s.professional.nleDocument, 'clip-0')['version'] as String,
      );

      final out = s.professional.applyInspectorSpeedCurve(
        'clip-0',
        curvePoints(doc.Q.of(2)),
      );
      expect(out.ok, isTrue, reason: out.message);
      final afterChildSeqVer = int.parse(
        findSeq(s.professional.nleDocument, 'seq-child')['version'] as String,
      );
      final afterClipVer = int.parse(
        findClip(s.professional.nleDocument, 'clip-0')['version'] as String,
      );
      expect(afterChildSeqVer, greaterThan(beforeChildSeqVer));
      expect(afterClipVer, greaterThan(beforeClipVer));
    });

    test('honesty gate: SpeedMappingDisplay keeps nestRuntimeOpened == false and SPEED_NEST_RUNTIME_CLOSED', () {
      const display = doc.SpeedMappingDisplay();
      expect(display.present().nestRuntimeOpened, isFalse);
      expect(
        () => display.refuseNestRuntime(),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'SPEED_NEST_RUNTIME_CLOSED',
          ),
        ),
      );
    });
  });
}
