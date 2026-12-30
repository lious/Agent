import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

String docHash(ProjectDocument p) =>
    contentHash(p.toJson()..remove('revision'));

Map clipOf(ProjectDocument p, String id) {
  for (final s in p.toJson()['sequences'] as List) {
    for (final t in (s as Map)['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        if ((c as Map)['id'] == id) return c;
      }
    }
  }
  throw StateError('missing clip $id');
}

Map sequenceOf(ProjectDocument p, String id) =>
    (p.toJson()['sequences'] as List).cast<Map>().singleWhere(
      (s) => s['id'] == id,
    );

Map trackOf(ProjectDocument p, String kind, {String? sequenceId}) {
  final sid = sequenceId ?? p.toJson()['rootSequenceId'] as String;
  return (sequenceOf(p, sid)['tracks'] as List).cast<Map>().singleWhere(
    (t) => t['kind'] == kind,
  );
}

String nestOn(ProjectDocument p, String sequenceId) {
  for (final c in trackOf(p, 'video', sequenceId: sequenceId)['items'] as List) {
    final m = c as Map;
    if (m['source'] != null && m['source']['kind'] == 'sequence') {
      return m['id'] as String;
    }
  }
  throw StateError('no nest on $sequenceId');
}

List<SpeedCurvePoint> curvePointsForDuration(Q dur) {
  final half = dur / Q.of(2);
  return [
    SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
    SpeedCurvePoint(half, Q.of(3, 2)),
    SpeedCurvePoint(dur, Q.of(1, 2)),
  ];
}

const _localVideoFixture = r'''{"assets":[{"contentFingerprint":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","externalLocator":null,"id":"01a21091-0dd7-7ab3-881f-1f870ad6f1c3","kind":"video","name":"input.mp4","originalBlobHash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","proxyRefs":[],"rightsId":"01a21091-0dd7-76d9-a000-6df9aee8c220","status":"ready","streams":[{"channelLayout":null,"channels":null,"codec":"h264","color":{"alpha":"none","bitDepth":8,"matrix":"bt709","primaries":"bt709","range":"limited","transfer":"bt709"},"duration":{"d":1,"n":"3"},"height":180,"id":"01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-0","nominalFrameRate":{"d":1,"n":30},"pixelFormat":"yuv420p","profile":null,"rotationDeg":0,"sampleRate":null,"startPTS":"0","timeBase":{"d":15360,"n":"1"},"type":"video","variableFrameRate":false,"width":320}],"version":"1"}],"audioBuses":[{"effectIds":[],"gainDb":0,"id":"bus-master","inputBusIds":[],"muted":false,"name":"Master","outputBusId":null,"pan":0,"solo":false}],"blobs":[{"bytes":"91961","hash":"sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","mime":"application/octet-stream","packagePath":"originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28","role":"original"}],"briefs":[],"captions":[],"characters":[],"defaultFontRef":null,"effects":[],"extensions":{},"fontRefs":[],"generationRecords":[],"imageDocuments":[],"linkGroups":[],"markers":[],"minReaderVersion":"2.0.0","modelRefs":[],"namespace":{"appId":"test","tenantId":"local","workspaceId":"test"},"projectId":"demo-project","requiredFeatures":[],"retainedSources":[],"revision":"0","rightsRecords":[{"allowedUses":[],"assetIds":["01a21091-0dd7-7ab3-881f-1f870ad6f1c3"],"consentId":null,"evidenceBlobHash":null,"expiresAt":null,"holder":"unknown","id":"01a21091-0dd7-76d9-a000-6df9aee8c220","kind":"license","providerTermsRef":null,"statement":"No license evidence supplied; allow_with_warning. No rights verification claimed.","territories":[],"verified":false}],"rootSequenceId":"sequence-main","scenes":[],"schemaVersion":"2.0.0","scripts":[],"selectionGroups":[],"sequences":[{"backgroundRGBA":[0,0,0,1],"canvas":{"height":180,"pixelAspect":{"d":1,"n":"1"},"width":320},"duration":{"d":1,"n":"3"},"frameRate":{"d":1,"n":30},"id":"sequence-main","markerIds":[],"masterBusId":"bus-master","name":"Main","outputColor":"rec709","sampleRate":48000,"tracks":[{"busId":null,"id":"01a21091-0de2-72f8-9c5e-ce09aa53f050","items":[{"candidateId":null,"effectIds":[],"enabled":true,"id":"01a21091-0dd8-7f7c-8f4a-51eef9fa5ccd","linkGroupId":null,"lockedFields":[],"name":"input.mp4","provenanceId":null,"selectionGroupId":null,"shotId":null,"source":{"id":"01a21091-0dd7-7ab3-881f-1f870ad6f1c3","kind":"asset","streamId":"01a21091-0dd7-7ab3-881f-1f870ad6f1c3:stream-0","version":"1"},"sourceRange":{"duration":{"d":1,"n":"3"},"start":{"d":1,"n":"0"}},"timeMap":{"kind":"linear","rate":{"d":1,"n":"1"}},"timelineRange":{"duration":{"d":1,"n":"3"},"start":{"d":1,"n":"0"}},"trackId":"01a21091-0de2-72f8-9c5e-ce09aa53f050","version":"1"}],"kind":"video","locked":false,"muted":false,"name":"Video 1","order":0,"sequenceId":"sequence-main","solo":false,"syncLock":true,"targeted":true}],"version":"1","workingColor":"linear-rec709"}],"shots":[],"title":"Untitled","transitions":[]}''';

ProjectDocument makeTwoClipVideoFixture({Q? clip1Dur, Q? clip2Dur}) {
  final raw = jsonDecode(_localVideoFixture) as Map<String, dynamic>;
  final c1 = clip1Dur ?? Q.of(2);
  final c2 = clip2Dur ?? Q.of(2);
  final total = c1 + c2;
  for (final a in raw['assets'] as List) {
    for (final st in ((a as Map)['streams'] as List? ?? const [])) {
      (st as Map)['duration'] = Q.of(60).toJson();
    }
  }
  final seq = (raw['sequences'] as List).first as Map;
  seq['duration'] = total.toJson();
  final vTrack = (seq['tracks'] as List).cast<Map>().firstWhere(
    (t) => t['kind'] == 'video',
  );
  final template = (vTrack['items'] as List).cast<Map>().firstWhere(
    (i) => i['source'] != null,
  );
  Map<String, dynamic> mkClip(String id, Q start, Q dur) {
    final m = jsonDecode(jsonEncode(template)) as Map<String, dynamic>;
    m['id'] = id;
    m['version'] = '1';
    m['timelineRange'] = {'start': start.toJson(), 'duration': dur.toJson()};
    m['sourceRange'] = {'start': Q.of(0).toJson(), 'duration': dur.toJson()};
    m['timeMap'] = {'kind': 'linear', 'rate': Q.of(1).toJson()};
    m['linkGroupId'] = null;
    m['selectionGroupId'] = null;
    m['effectIds'] = <Object?>[];
    return m;
  }

  vTrack['items'] = [mkClip('v-1', Q.of(0), c1), mkClip('v-2', c1, c2)];
  seq['tracks'] = [vTrack];
  raw['linkGroups'] = <Object?>[];
  raw['selectionGroups'] = <Object?>[];
  return ProjectDocument.fromJson(raw);
}

void main() {
  final versions = <String, BigInt>{};
  var serial = 0;

  void ingest(ProjectDocument p) {
    void take(dynamic raw) {
      if (raw is! Map) return;
      final id = raw['id'];
      final ver = raw['version'];
      if (id is String && ver is String) {
        final parsed = BigInt.tryParse(ver);
        if (parsed != null) {
          final known = versions[id] ?? BigInt.zero;
          if (parsed > known) versions[id] = parsed;
        }
      }
    }

    final raw = p.toJson();
    for (final s in raw['sequences'] as List) {
      take(s);
      for (final t in (s as Map)['tracks'] as List) {
        take(t);
        for (final c in (t as Map)['items'] as List) {
          take(c);
        }
      }
    }
    for (final e in raw['effects'] as List? ?? const []) {
      take(e);
    }
    for (final r in raw['retainedSources'] as List? ?? const []) {
      take(r);
    }
  }

  String nextVersion(String id) {
    final next = (versions[id] ?? BigInt.zero) + BigInt.one;
    versions[id] = next;
    return next.toString();
  }

  ProjectDocument edit(ProjectDocument p, EditOperation op) {
    ingest(p);
    return applyEdit(
      p,
      op,
      newId: () => 'i007-${serial++}',
      nextVersion: nextVersion,
    );
  }

  setUp(() {
    versions.clear();
    serial = 0;
  });

  group('T1: speed curve admission in child sequence', () {
    test('MakeCompound of curved clip admits and unchanged writeback keeps curve', () {
      final base = makeTwoClipVideoFixture();
      final curved = edit(
        base,
        SetSpeedCurve('v-1', curvePointsForDuration(Q.of(2))),
      );
      final compounded = edit(
        curved,
        const MakeCompound(['v-1'], 'seq-child', 'CurvedCompound'),
      );
      expect(() => requireLocalEditingWritable(compounded), returnsNormally);

      final rootId = compounded.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(compounded, rootId);
      final childSeq = sequenceOf(compounded, 'seq-child');
      final pinned = clipOf(compounded, nestId)['source']['version'] as String;

      final after = edit(
        compounded,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nestId, pinnedVersion: pinned)],
          editedChildSequence: Map<String, dynamic>.from(childSeq),
          layerPolicies: const [],
        ),
      );
      expect(() => requireLocalEditingWritable(after), returnsNormally);
      expect(
        after.toJson()['requiredFeatures'],
        contains(speedCurveRequiredFeature),
      );
      final effects = speedCurveEffects(after.toJson());
      expect(effects, hasLength(1));
      final eid = effects.single['id'] as String;
      expect(clipOf(after, 'v-1')['effectIds'], contains(eid));
    });

    test('speed curve with missing owner clip still throws REF_NOT_FOUND', () {
      final base = makeTwoClipVideoFixture();
      final curved = edit(
        base,
        SetSpeedCurve('v-1', curvePointsForDuration(Q.of(2))),
      );
      final raw = curved.toJson();
      final effects = raw['effects'] as List;
      (effects.single as Map)['owner']['id'] = 'non-existent-clip';
      expect(
        () => requireSpeedCurveProfile(raw),
        throwsCode('REF_NOT_FOUND'),
      );
    });
  });

  group('T2: Set/RemoveSpeedCurve in child sequence with live parent pin sync', () {
    test('single-layer child SetSpeedCurve & RemoveSpeedCurve sync parent pin with 0 retainedSources', () {
      final base = makeTwoClipVideoFixture();
      final comp = edit(
        base,
        const MakeCompound(['v-1'], 'seq-child', 'Child'),
      );
      final rootId = comp.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(comp, rootId);
      final oldChildVer = sequenceOf(comp, 'seq-child')['version'] as String;
      final retainedBefore = (comp.toJson()['retainedSources'] as List).length;

      final afterSet = edit(
        comp,
        SetSpeedCurve('v-1', curvePointsForDuration(Q.of(2))),
      );
      final newChildVer = sequenceOf(afterSet, 'seq-child')['version'] as String;
      expect(newChildVer, isNot(oldChildVer));
      expect(clipOf(afterSet, nestId)['source']['version'], newChildVer);
      expect(
        (afterSet.toJson()['retainedSources'] as List).length,
        retainedBefore,
      );
      expect(() => requireLocalEditingWritable(afterSet), returnsNormally);

      final opened = openNested(afterSet, nestId);
      expect(opened.sequenceId, 'seq-child');
      expect(opened.version, newChildVer);

      final eid = speedCurveEffects(afterSet.toJson()).single['id'] as String;
      final afterRem = edit(afterSet, RemoveSpeedCurve(eid));
      final remChildVer = sequenceOf(afterRem, 'seq-child')['version'] as String;
      expect(remChildVer, isNot(newChildVer));
      expect(clipOf(afterRem, nestId)['source']['version'], remChildVer);
      expect(
        afterRem.toJson()['requiredFeatures'],
        isNot(contains(speedCurveRequiredFeature)),
      );
      expect(() => requireLocalEditingWritable(afterRem), returnsNormally);
    });

    test('shared child sequence and multi-layer A->B->C sync all live ancestors', () {
      final base = makeTwoClipVideoFixture();
      final levelB = edit(
        base,
        const MakeCompound(['v-1'], 'seq-c', 'LeafC'),
      );
      final rootId = levelB.toJson()['rootSequenceId'] as String;
      final nestCInRoot = nestOn(levelB, rootId);
      final levelA = edit(
        levelB,
        MakeCompound([nestCInRoot], 'seq-b', 'MidB'),
      );
      final nestBInRoot = nestOn(levelA, rootId);

      final afterSet = edit(
        levelA,
        SetSpeedCurve('v-1', curvePointsForDuration(Q.of(2))),
      );
      final cVer = sequenceOf(afterSet, 'seq-c')['version'] as String;
      final bVer = sequenceOf(afterSet, 'seq-b')['version'] as String;
      expect(clipOf(afterSet, nestCInRoot)['source']['version'], cVer);
      expect(clipOf(afterSet, nestBInRoot)['source']['version'], bVer);
      expect(() => requireLocalEditingWritable(afterSet), returnsNormally);

      // Shared child sequence: duplicate nest clip in root pointing to seq-c.
      final rawShared = levelB.toJson();
      final existingNest = clipOf(levelB, nestCInRoot);
      final secondNest = jsonDecode(jsonEncode(existingNest)) as Map<String, dynamic>;
      secondNest['id'] = 'nest-shared-2';
      secondNest['timelineRange'] = {
        'start': Q.of(2).toJson(),
        'duration': Q.of(2).toJson(),
      };
      final rawRootTrack = ((rawShared['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == rootId)['tracks'] as List)
          .first as Map;
      rawRootTrack['items'] = [
        (rawRootTrack['items'] as List).first,
        secondNest,
      ];
      final sharedDoc = ProjectDocument.fromJson(rawShared);
      requireLocalEditingWritable(sharedDoc);

      final afterShared = edit(
        sharedDoc,
        SetSpeedCurve('v-1', curvePointsForDuration(Q.of(2))),
      );
      final sharedCVer = sequenceOf(afterShared, 'seq-c')['version'] as String;
      expect(clipOf(afterShared, nestCInRoot)['source']['version'], sharedCVer);
      expect(clipOf(afterShared, 'nest-shared-2')['source']['version'], sharedCVer);
      expect(() => requireLocalEditingWritable(afterShared), returnsNormally);
    });

    test('locked parent track or locked child track throws FIELD_LOCKED with zero mutation', () {
      final base = makeTwoClipVideoFixture();
      final comp = edit(
        base,
        const MakeCompound(['v-1'], 'seq-child', 'Child'),
      );
      final rootId = comp.toJson()['rootSequenceId'] as String;

      final rawParentLocked = comp.toJson();
      ((rawParentLocked['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == rootId)['tracks'] as List)[0]['locked'] = true;
      final parentLocked = ProjectDocument.fromJson(rawParentLocked);
      final h1 = docHash(parentLocked);
      expect(
        () => edit(
          parentLocked,
          SetSpeedCurve('v-1', curvePointsForDuration(Q.of(2))),
        ),
        throwsCode('FIELD_LOCKED'),
      );
      expect(docHash(parentLocked), h1);

      final withCurve = edit(
        comp,
        SetSpeedCurve('v-1', curvePointsForDuration(Q.of(2))),
      );
      final eid = speedCurveEffects(withCurve.toJson()).single['id'] as String;
      final rawChildLocked = withCurve.toJson();
      ((rawChildLocked['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == 'seq-child')['tracks'] as List)[0]['locked'] = true;
      final childLocked = ProjectDocument.fromJson(rawChildLocked);
      expect(
        () => edit(childLocked, RemoveSpeedCurve(eid)),
        throwsCode('FIELD_LOCKED'),
      );
    });
  });

  group('T3: constant-rate and trimmed nest unchanged writeback', () {
    test('2x nest unchanged writeback preserves rate, sourceRange, and timelineRange', () {
      final base = makeTwoClipVideoFixture();
      final comp = edit(
        base,
        const MakeCompound(['v-1'], 'seq-child', 'Child'),
      );
      final rootId = comp.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(comp, rootId);
      final raw = comp.toJson();
      final rTrack = ((raw['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == rootId)['tracks'] as List)[0] as Map;
      final items = rTrack['items'] as List;
      final nest = items.cast<Map>().singleWhere((c) => c['id'] == nestId);
      nest['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      nest['timelineRange'] = {
        'start': Q.of(0).toJson(),
        'duration': Q.of(1).toJson(),
      };
      final v2 = items.cast<Map>().singleWhere((c) => c['id'] == 'v-2');
      v2['timelineRange'] = {
        'start': Q.of(1).toJson(),
        'duration': Q.of(2).toJson(),
      };
      ((raw['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == rootId))['duration'] = Q.of(3).toJson();
      final fastDoc = ProjectDocument.fromJson(raw);
      requireLocalEditingWritable(fastDoc);

      final childSeq = sequenceOf(fastDoc, 'seq-child');
      final pinned = clipOf(fastDoc, nestId)['source']['version'] as String;
      final after = edit(
        fastDoc,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nestId, pinnedVersion: pinned)],
          editedChildSequence: Map<String, dynamic>.from(childSeq),
          layerPolicies: const [],
        ),
      );
      final afterNest = clipOf(after, nestId);
      expect(Q.fromJson(afterNest['timeMap']['rate']), Q.of(2));
      expect(Q.fromJson(afterNest['sourceRange']['duration']), Q.of(2));
      expect(Q.fromJson(afterNest['timelineRange']['duration']), Q.of(1));
    });

    test('trimmed 0.5x nest [0,1) of 2s child succeeds unchanged writeback before and after child SetSpeedCurve', () {
      final base = makeTwoClipVideoFixture();
      final comp = edit(
        base,
        const MakeCompound(['v-1'], 'seq-child', 'Child'),
      );
      final rootId = comp.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(comp, rootId);
      final raw = comp.toJson();
      final rTrack = ((raw['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == rootId)['tracks'] as List)[0] as Map;
      final nest = (rTrack['items'] as List)
          .cast<Map>()
          .singleWhere((c) => c['id'] == nestId);
      nest['sourceRange'] = {
        'start': Q.of(0).toJson(),
        'duration': Q.of(1).toJson(),
      };
      nest['timeMap'] = {'kind': 'linear', 'rate': Q.of(1, 2).toJson()};
      nest['timelineRange'] = {
        'start': Q.of(0).toJson(),
        'duration': Q.of(2).toJson(),
      };
      final trimmedDoc = ProjectDocument.fromJson(raw);
      requireLocalEditingWritable(trimmedDoc);

      final directAfter = edit(
        trimmedDoc,
        CommitNestedWriteback(
          entryPath: [
            NestPathStep(
              nestClipId: nestId,
              pinnedVersion:
                  clipOf(trimmedDoc, nestId)['source']['version'] as String,
            ),
          ],
          editedChildSequence:
              Map<String, dynamic>.from(sequenceOf(trimmedDoc, 'seq-child')),
          layerPolicies: const [],
        ),
      );
      final dNest = clipOf(directAfter, nestId);
      expect(Q.fromJson(dNest['sourceRange']['duration']), Q.of(1));
      expect(Q.fromJson(dNest['timeMap']['rate']), Q.of(1, 2));
      expect(Q.fromJson(dNest['timelineRange']['duration']), Q.of(2));

      final withChildCurve = edit(
        trimmedDoc,
        SetSpeedCurve('v-1', curvePointsForDuration(Q.of(2))),
      );
      final afterCurveWb = edit(
        withChildCurve,
        CommitNestedWriteback(
          entryPath: [
            NestPathStep(
              nestClipId: nestId,
              pinnedVersion:
                  clipOf(withChildCurve, nestId)['source']['version'] as String,
            ),
          ],
          editedChildSequence: Map<String, dynamic>.from(
            sequenceOf(withChildCurve, 'seq-child'),
          ),
          layerPolicies: const [],
        ),
      );
      final cNest = clipOf(afterCurveWb, nestId);
      expect(Q.fromJson(cNest['sourceRange']['duration']), Q.of(1));
      expect(Q.fromJson(cNest['timeMap']['rate']), Q.of(1, 2));
      expect(Q.fromJson(cNest['timelineRange']['duration']), Q.of(2));
    });
  });

  group('T4: retimed nest length change, frame grid, nonlinear, and UpgradeNest', () {
    ProjectDocument build2xNestFixture() {
      final base = makeTwoClipVideoFixture();
      final comp = edit(
        base,
        const MakeCompound(['v-1'], 'seq-child', 'Child'),
      );
      final rootId = comp.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(comp, rootId);
      final raw = comp.toJson();
      final rootSeq = (raw['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == rootId);
      final items = (rootSeq['tracks'] as List)[0]['items'] as List;
      final nest = items.cast<Map>().singleWhere((c) => c['id'] == nestId);
      nest['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      nest['timelineRange'] = {
        'start': Q.of(0).toJson(),
        'duration': Q.of(1).toJson(),
      };
      final v2 = items.cast<Map>().singleWhere((c) => c['id'] == 'v-2');
      v2['timelineRange'] = {
        'start': Q.of(1).toJson(),
        'duration': Q.of(2).toJson(),
      };
      rootSeq['duration'] = Q.of(3).toJson();
      final doc = ProjectDocument.fromJson(raw);
      requireLocalEditingWritable(doc);
      return doc;
    }

    Map<String, dynamic> shrinkChild(ProjectDocument p, Q newDur) {
      final child = jsonDecode(jsonEncode(sequenceOf(p, 'seq-child')))
          as Map<String, dynamic>;
      final item = ((child['tracks'] as List)[0]['items'] as List)[0] as Map;
      item['timelineRange']['duration'] = newDur.toJson();
      item['sourceRange']['duration'] = newDur.toJson();
      child['duration'] = newDur.toJson();
      return child;
    }

    test('2x nest child 2s->1s: trim, ripple, fit preserve/recompute rate on 30fps grid', () {
      final doc = build2xNestFixture();
      final rootId = doc.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(doc, rootId);
      final pinned = clipOf(doc, nestId)['source']['version'] as String;
      final shrunk = shrinkChild(doc, Q.of(1));

      final afterTrim = edit(
        doc,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nestId, pinnedVersion: pinned)],
          editedChildSequence: shrunk,
          layerPolicies: [
            NestLayerPolicy(nestClipId: nestId, lengthPolicy: 'trim'),
          ],
        ),
      );
      expect(Q.fromJson(clipOf(afterTrim, nestId)['sourceRange']['duration']), Q.of(1));
      expect(Q.fromJson(clipOf(afterTrim, nestId)['timelineRange']['duration']), Q.of(1, 2));
      expect(Q.fromJson(clipOf(afterTrim, nestId)['timeMap']['rate']), Q.of(2));
      expect(Q.fromJson(clipOf(afterTrim, 'v-2')['timelineRange']['start']), Q.of(1));

      final afterRipple = edit(
        doc,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nestId, pinnedVersion: pinned)],
          editedChildSequence: shrunk,
          layerPolicies: [
            NestLayerPolicy(nestClipId: nestId, lengthPolicy: 'ripple'),
          ],
        ),
      );
      expect(Q.fromJson(clipOf(afterRipple, nestId)['sourceRange']['duration']), Q.of(1));
      expect(Q.fromJson(clipOf(afterRipple, nestId)['timelineRange']['duration']), Q.of(1, 2));
      expect(Q.fromJson(clipOf(afterRipple, nestId)['timeMap']['rate']), Q.of(2));
      expect(Q.fromJson(clipOf(afterRipple, 'v-2')['timelineRange']['start']), Q.of(1, 2));

      final afterFit = edit(
        doc,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nestId, pinnedVersion: pinned)],
          editedChildSequence: shrunk,
          layerPolicies: [
            NestLayerPolicy(nestClipId: nestId, lengthPolicy: 'fit'),
          ],
        ),
      );
      expect(Q.fromJson(clipOf(afterFit, nestId)['timelineRange']['duration']), Q.of(1));
      expect(Q.fromJson(clipOf(afterFit, nestId)['timeMap']['rate']), Q.of(1));
    });

    test('off-frame-grid (2s->3/2s at 2x => 22.5 frames) throws OFF_FRAME_GRID with zero mutation', () {
      final doc = build2xNestFixture();
      final rootId = doc.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(doc, rootId);
      final pinned = clipOf(doc, nestId)['source']['version'] as String;
      final shrunk = shrinkChild(doc, Q.of(3, 2));
      final h = docHash(doc);

      for (final policy in ['trim', 'ripple']) {
        expect(
          () => edit(
            doc,
            CommitNestedWriteback(
              entryPath: [
                NestPathStep(nestClipId: nestId, pinnedVersion: pinned),
              ],
              editedChildSequence: shrunk,
              layerPolicies: [
                NestLayerPolicy(nestClipId: nestId, lengthPolicy: policy),
              ],
            ),
          ),
          throwsCode('OFF_FRAME_GRID'),
        );
      }
      expect(docHash(doc), h);
    });

    test('nonlinear piecewise timeMap throws UPGRADE_POLICY_UNSUPPORTED on trim/ripple', () {
      final doc = build2xNestFixture();
      final rootId = doc.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(doc, rootId);
      final raw = doc.toJson();
      final rootSeq = (raw['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == rootId);
      final nest = ((rootSeq['tracks'] as List)[0]['items'] as List)
          .cast<Map>()
          .singleWhere((c) => c['id'] == nestId);
      nest['timeMap'] = {
        'kind': 'piecewise',
        'interpolation': 'linear',
        'knots': [
          {'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()},
          {'u': Q.of(1).toJson(), 'v': Q.of(2).toJson()},
        ],
      };
      final pwDoc = ProjectDocument.fromJson(raw);
      final pinned = clipOf(pwDoc, nestId)['source']['version'] as String;
      final shrunk = shrinkChild(pwDoc, Q.of(1));

      for (final policy in ['trim', 'ripple']) {
        expect(
          () => edit(
            pwDoc,
            CommitNestedWriteback(
              entryPath: [
                NestPathStep(nestClipId: nestId, pinnedVersion: pinned),
              ],
              editedChildSequence: shrunk,
              layerPolicies: [
                NestLayerPolicy(nestClipId: nestId, lengthPolicy: policy),
              ],
            ),
          ),
          throwsCode(upgradePolicyUnsupported),
        );
      }
    });

    test('UpgradeNest: unchanged full-length preserves rate; length change preserves rate; non-root throws FEATURE_NOT_IMPLEMENTED', () {
      final doc = build2xNestFixture();
      final rootId = doc.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(doc, rootId);

      final rawSame = doc.toJson();
      final childSame = (rawSame['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == 'seq-child');
      final oldVer = childSame['version'] as String;
      (rawSame['retainedSources'] as List).add({
        'kind': 'sequence',
        'id': 'seq-child',
        'version': oldVer,
        'definitionBlobHash':
            'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'dependencyBlobHashes': <String>[],
      });
      childSame['version'] = '99';
      final docSame = ProjectDocument.fromJson(rawSame);
      final upgradedSame = edit(
        docSame,
        UpgradeNest([nestId], oldVer, '99', lengthPolicy: 'ripple'),
      );
      expect(Q.fromJson(clipOf(upgradedSame, nestId)['timeMap']['rate']), Q.of(2));
      expect(
        Q.fromJson(clipOf(upgradedSame, nestId)['timelineRange']['duration']),
        Q.of(1),
      );

      final rawShort = doc.toJson();
      final childShort = (rawShort['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == 'seq-child');
      (rawShort['retainedSources'] as List).add({
        'kind': 'sequence',
        'id': 'seq-child',
        'version': oldVer,
        'definitionBlobHash':
            'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'dependencyBlobHashes': <String>[],
      });
      childShort['version'] = '99';
      childShort['duration'] = Q.of(1).toJson();
      final childClip = ((childShort['tracks'] as List)[0]['items'] as List)[0] as Map;
      childClip['timelineRange']['duration'] = Q.of(1).toJson();
      childClip['sourceRange']['duration'] = Q.of(1).toJson();
      final docShort = ProjectDocument.fromJson(rawShort);

      final upgradedRipple = edit(
        docShort,
        UpgradeNest([nestId], oldVer, '99', lengthPolicy: 'ripple'),
      );
      expect(Q.fromJson(clipOf(upgradedRipple, nestId)['timeMap']['rate']), Q.of(2));
      expect(
        Q.fromJson(clipOf(upgradedRipple, nestId)['timelineRange']['duration']),
        Q.of(1, 2),
      );

      final upgradedTrim = edit(
        docShort,
        UpgradeNest([nestId], oldVer, '99', lengthPolicy: 'trim'),
      );
      expect(Q.fromJson(clipOf(upgradedTrim, nestId)['timeMap']['rate']), Q.of(2));
      expect(
        Q.fromJson(clipOf(upgradedTrim, nestId)['timelineRange']['duration']),
        Q.of(1, 2),
      );

      final upgradedFit = edit(
        docShort,
        UpgradeNest([nestId], oldVer, '99', lengthPolicy: 'fit'),
      );
      expect(Q.fromJson(clipOf(upgradedFit, nestId)['timeMap']['rate']), Q.of(1));
      expect(
        Q.fromJson(clipOf(upgradedFit, nestId)['timelineRange']['duration']),
        Q.of(1),
      );

      final levelA = edit(
        doc,
        MakeCompound([nestId], 'seq-b', 'OuterB'),
      );
      expect(
        () => edit(levelA, UpgradeNest([nestId], oldVer, '99', lengthPolicy: 'ripple')),
        throwsCode('FEATURE_NOT_IMPLEMENTED'),
      );
    });
  });

  group('T5: curved nest clip writeback & UpgradeNest', () {
    test('curved nest unchanged writeback preserves curve; length change throws NEST_SPEED_CURVE_LENGTH_CHANGE_UNSUPPORTED', () {
      final base = makeTwoClipVideoFixture();
      final comp = edit(
        base,
        const MakeCompound(['v-1'], 'seq-child', 'Child'),
      );
      final rootId = comp.toJson()['rootSequenceId'] as String;
      final nestId = nestOn(comp, rootId);
      final curvedNest = edit(
        comp,
        SetSpeedCurve(nestId, curvePointsForDuration(Q.of(2))),
      );
      final pinned = clipOf(curvedNest, nestId)['source']['version'] as String;

      final unchanged = edit(
        curvedNest,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nestId, pinnedVersion: pinned)],
          editedChildSequence:
              Map<String, dynamic>.from(sequenceOf(curvedNest, 'seq-child')),
          layerPolicies: const [],
        ),
      );
      expect(speedCurveMapForClip(unchanged.toJson(), clipOf(unchanged, nestId)), isNotNull);

      final shrunk = jsonDecode(jsonEncode(sequenceOf(curvedNest, 'seq-child')))
          as Map<String, dynamic>;
      final c = ((shrunk['tracks'] as List)[0]['items'] as List)[0] as Map;
      c['timelineRange']['duration'] = Q.of(1).toJson();
      c['sourceRange']['duration'] = Q.of(1).toJson();
      shrunk['duration'] = Q.of(1).toJson();
      final beforeHash = docHash(curvedNest);

      for (final policy in ['fit', 'trim', 'ripple']) {
        expect(
          () => edit(
            curvedNest,
            CommitNestedWriteback(
              entryPath: [
                NestPathStep(nestClipId: nestId, pinnedVersion: pinned),
              ],
              editedChildSequence: shrunk,
              layerPolicies: [
                NestLayerPolicy(nestClipId: nestId, lengthPolicy: policy),
              ],
            ),
          ),
          throwsCode(nestSpeedCurveLengthChangeUnsupported),
        );
      }
      expect(docHash(curvedNest), beforeHash);

      final rawSame = curvedNest.toJson();
      final childSame = (rawSame['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == 'seq-child');
      (rawSame['retainedSources'] as List).add({
        'kind': 'sequence',
        'id': 'seq-child',
        'version': pinned,
        'definitionBlobHash':
            'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'dependencyBlobHashes': <String>[],
      });
      childSame['version'] = '88';
      final docSame = ProjectDocument.fromJson(rawSame);
      final upSame = edit(docSame, UpgradeNest([nestId], pinned, '88', lengthPolicy: 'fit'));
      expect(speedCurveMapForClip(upSame.toJson(), clipOf(upSame, nestId)), isNotNull);

      final rawDiff = curvedNest.toJson();
      final childDiff = (rawDiff['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['id'] == 'seq-child');
      (rawDiff['retainedSources'] as List).add({
        'kind': 'sequence',
        'id': 'seq-child',
        'version': pinned,
        'definitionBlobHash':
            'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'dependencyBlobHashes': <String>[],
      });
      childDiff['version'] = '88';
      childDiff['duration'] = Q.of(1).toJson();
      final cc = ((childDiff['tracks'] as List)[0]['items'] as List)[0] as Map;
      cc['timelineRange']['duration'] = Q.of(1).toJson();
      cc['sourceRange']['duration'] = Q.of(1).toJson();
      final docDiff = ProjectDocument.fromJson(rawDiff);
      for (final policy in ['fit', 'trim', 'ripple']) {
        expect(
          () => edit(docDiff, UpgradeNest([nestId], pinned, '88', lengthPolicy: policy)),
          throwsCode(nestSpeedCurveLengthChangeUnsupported),
        );
      }
    });
  });
}
