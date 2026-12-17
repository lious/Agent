import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import '../../persistent_audio_test.dart' show avFixture;

Matcher throwsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

String content(ProjectDocument p) =>
    contentHash(p.toJson()..remove('revision'));

Map clipOf(ProjectDocument p, String id) {
  for (final s in p.toJson()['sequences'] as List) {
    for (final t in s['tracks'] as List) {
      for (final c in t['items'] as List) {
        if (c['id'] == id) return c as Map;
      }
    }
  }
  throw StateError('missing $id');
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

String videoId(ProjectDocument p) {
  for (final c in trackOf(p, 'video')['items'] as List) {
    if (c['source'] != null) return c['id'] as String;
  }
  throw StateError('no video');
}

String nestOn(ProjectDocument p, String sequenceId) {
  for (final c in trackOf(p, 'video', sequenceId: sequenceId)['items']
      as List) {
    if (c['source'] != null && c['source']['kind'] == 'sequence') {
      return c['id'] as String;
    }
  }
  throw StateError('no nest on $sequenceId');
}

Q durationOf(ProjectDocument p, String id) =>
    Q.fromJson(clipOf(p, id)['timelineRange']['duration']);

void main() {
  final versions = <String, BigInt>{};
  var serial = 0;

  String nextVersion(String id) {
    final known = versions[id] ?? BigInt.zero;
    // Prefer max of known allocator state; ingest live document versions in setUp fixtures.
    final next = known + BigInt.one;
    versions[id] = next;
    return next.toString();
  }

  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
    p,
    op,
    newId: () => 'wb-${serial++}',
    nextVersion: nextVersion,
  );

  void ingest(ProjectDocument p) {
    void take(dynamic raw) {
      if (raw is! Map) return;
      final id = raw['id'];
      final version = raw['version'];
      if (id is String && version is String) {
        final parsed = BigInt.parse(version);
        final known = versions[id] ?? BigInt.zero;
        if (parsed > known) versions[id] = parsed;
      }
    }

    final d = p.toJson();
    for (final sequence in d['sequences'] as List) {
      take(sequence);
      for (final track in sequence['tracks'] as List) {
        take(track);
        for (final item in track['items'] as List) {
          take(item);
        }
      }
    }
    for (final r in d['retainedSources'] as List) {
      if (r['kind'] == 'sequence') {
        final id = r['id'] as String;
        final version = BigInt.parse(r['version'] as String);
        final known = versions[id] ?? BigInt.zero;
        if (version > known) versions[id] = version;
      }
    }
  }

  ProjectDocument packedDepth1() {
    var p = avFixture();
    ingest(p);
    final id = videoId(p);
    p = edit(p, SplitClip(id, Q.of(1), 'mid'));
    p = edit(p, SplitClip('mid', Q.of(2), 'right'));
    p = edit(p, MakeCompound([id, 'mid'], 'seq-child', 'Child'));
    ingest(p);
    return p;
  }

  /// Root → mid → child. Leaf nest lives on non-root host.
  ProjectDocument packedDepth2() {
    var p = packedDepth1();
    final root = p.toJson()['rootSequenceId'] as String;
    final outerMember = nestOn(p, root);
    p = edit(p, MakeCompound([outerMember], 'seq-mid', 'Mid'));
    ingest(p);
    return p;
  }

  setUp(() {
    serial = 0;
    versions.clear();
  });

  test('UpgradeNest still refuses non-root host after writeback lands', () {
    final p = packedDepth2();
    final midId = 'seq-mid';
    final leaf = nestOn(p, midId);
    final from = clipOf(p, leaf)['source']['version'] as String;
    expect(
      () => edit(
        p,
        UpgradeNest([leaf], from, from, lengthPolicy: 'fit'),
      ),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', 'FEATURE_NOT_IMPLEMENTED')
            .having((e) => e.path, 'path', 'upgradeNest.host'),
      ),
    );
  });

  test('depth-1 writeback retains before rewrite, retargets only path nest, one-command undo', () {
    final before = packedDepth1();
    final root = before.toJson()['rootSequenceId'] as String;
    final nest = nestOn(before, root);
    final childId = clipOf(before, nest)['source']['id'] as String;
    final pin = clipOf(before, nest)['source']['version'] as String;
    final childBefore = sequenceOf(before, childId);
    final childVerBefore = childBefore['version'] as String;
    final rootVerBefore = sequenceOf(before, root)['version'] as String;
    final startHash = content(before);

    // Second nest on root still pins the same child; must not auto-follow.
    final dCopy = jsonDecode(jsonEncode(before.toJson())) as Map<String, dynamic>;
    final rootSeq = (dCopy['sequences'] as List).cast<Map>().singleWhere(
      (s) => s['id'] == root,
    );
    final video = (rootSeq['tracks'] as List).cast<Map>().singleWhere(
      (t) => t['kind'] == 'video',
    );
    final nestClip = (video['items'] as List).cast<Map>().singleWhere(
      (c) => c['id'] == nest,
    );
    final clone = jsonDecode(jsonEncode(nestClip)) as Map<String, dynamic>;
    clone['id'] = 'nest-copy';
    clone['version'] = '1';
    clone['linkGroupId'] = null;
    clone['timelineRange'] = {
      'start': Q.of(4).toJson(),
      'duration': Q.of(2).toJson(),
    };
    (video['items'] as List).add({
      'id': 'gap-before-copy',
      'trackId': video['id'],
      'timelineRange': {
        'start': Q.of(3).toJson(),
        'duration': Q.of(1).toJson(),
      },
    });
    (video['items'] as List).add(clone);
    rootSeq['duration'] = Q.of(6).toJson();
    var p = ProjectDocument.fromJson(dCopy);
    ingest(p);
    requireLocalEditingWritable(p);

    final edited = jsonDecode(jsonEncode(childBefore)) as Map<String, dynamic>;
    // Same duration → no length policy on this layer.
    edited['name'] = 'Child edited';

    final after = edit(
      p,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: nest, pinnedVersion: pin)],
        editedChildSequence: edited,
        layerPolicies: [
          NestLayerPolicy(nestClipId: nest, lengthPolicy: null),
        ],
      ),
    );
    expect(content(p), isNot(content(after)));
    expect(content(before), startHash);

    final childAfter = sequenceOf(after, childId);
    expect(childAfter['version'], isNot(childVerBefore));
    expect(childAfter['name'], 'Child edited');
    expect(clipOf(after, nest)['source']['version'], childAfter['version']);
    expect(clipOf(after, 'nest-copy')['source']['version'], pin);
    expect(sequenceOf(after, root)['version'], isNot(rootVerBefore));

    final retained = (after.toJson()['retainedSources'] as List).cast<Map>();
    expect(
      retained.any(
        (r) =>
            r['kind'] == 'sequence' &&
            r['id'] == childId &&
            r['version'] == childVerBefore,
      ),
      isTrue,
    );
    expect(
      retained.any(
        (r) =>
            r['kind'] == 'sequence' &&
            r['id'] == root &&
            r['version'] == sequenceOf(p, root)['version'],
      ),
      isTrue,
    );

    // openNested stays read-only and follows the pin.
    final opened = openNested(after, nest);
    expect(opened.version, childAfter['version']);
    expect(opened.sequence['name'], 'Child edited');
    expect(opened.fromRetainedSource, isFalse);

    final openedCopy = openNested(
      after,
      'nest-copy',
      snapshotBytes: {
        for (final r in retained)
          if (r['id'] == childId && r['version'] == pin)
            r['definitionBlobHash'] as String: utf8.encode(p.canonicalJson),
      },
    );
    expect(openedCopy.version, pin);
    expect(openedCopy.fromRetainedSource, isTrue);

    // One-command undo = restore before snapshot; versions not recycled.
    final usedChild = BigInt.parse(childAfter['version'] as String);
    final usedRoot = BigInt.parse(sequenceOf(after, root)['version'] as String);
    final undone = ProjectDocument.fromJson(
      (jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>)
        ..['revision'] = (after.revision + BigInt.one).toString(),
    );
    expect(clipOf(undone, nest)['source']['version'], pin);
    expect(sequenceOf(undone, childId)['version'], childVerBefore);
    expect(sequenceOf(undone, childId)['name'], isNot('Child edited'));

    // Allocator must not reuse.
    expect(versions[childId]! >= usedChild, isTrue);
    expect(versions[root]! >= usedRoot, isTrue);
    final again = edit(
      undone,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: nest, pinnedVersion: pin)],
        editedChildSequence: edited,
        layerPolicies: [
          NestLayerPolicy(nestClipId: nest, lengthPolicy: null),
        ],
      ),
    );
    expect(
      BigInt.parse(sequenceOf(again, childId)['version'] as String) > usedChild,
      isTrue,
    );
  });

  test('depth-2 writeback bumps non-root host, retargets only entry path, keeps UpgradeNest refusal', () {
    final p = packedDepth2();
    final root = p.toJson()['rootSequenceId'] as String;
    final outer = nestOn(p, root);
    final midId = clipOf(p, outer)['source']['id'] as String;
    final leaf = nestOn(p, midId);
    final childId = clipOf(p, leaf)['source']['id'] as String;
    final leafPin = clipOf(p, leaf)['source']['version'] as String;
    final outerPin = clipOf(p, outer)['source']['version'] as String;
    final midVer = sequenceOf(p, midId)['version'] as String;
    final childVer = sequenceOf(p, childId)['version'] as String;

    final edited = jsonDecode(jsonEncode(sequenceOf(p, childId)))
        as Map<String, dynamic>;
    edited['name'] = 'Nested edit';

    final after = edit(
      p,
      CommitNestedWriteback(
        entryPath: [
          NestPathStep(nestClipId: outer, pinnedVersion: outerPin),
          NestPathStep(nestClipId: leaf, pinnedVersion: leafPin),
        ],
        editedChildSequence: edited,
        layerPolicies: [
          NestLayerPolicy(nestClipId: outer, lengthPolicy: null),
          NestLayerPolicy(nestClipId: leaf, lengthPolicy: null),
        ],
      ),
    );

    expect(sequenceOf(after, childId)['name'], 'Nested edit');
    expect(sequenceOf(after, childId)['version'], isNot(childVer));
    expect(clipOf(after, leaf)['source']['version'], sequenceOf(after, childId)['version']);
    expect(sequenceOf(after, midId)['version'], isNot(midVer));
    expect(clipOf(after, outer)['source']['version'], sequenceOf(after, midId)['version']);

    final retained = (after.toJson()['retainedSources'] as List).cast<Map>();
    expect(
      retained.any(
        (r) => r['id'] == childId && r['version'] == childVer,
      ),
      isTrue,
    );
    expect(
      retained.any((r) => r['id'] == midId && r['version'] == midVer),
      isTrue,
    );

    // Old UpgradeNest path still refuses non-root host.
    expect(
      () => edit(
        after,
        UpgradeNest(
          [leaf],
          clipOf(after, leaf)['source']['version'] as String,
          sequenceOf(after, childId)['version'] as String,
          lengthPolicy: 'fit',
        ),
      ),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', 'FEATURE_NOT_IMPLEMENTED')
            .having((e) => e.path, 'path', 'upgradeNest.host'),
      ),
    );
  });

  test('duration change without per-layer policy refuses UPGRADE_POLICY_UNSUPPORTED', () {
    final p = packedDepth1();
    final root = p.toJson()['rootSequenceId'] as String;
    final nest = nestOn(p, root);
    final childId = clipOf(p, nest)['source']['id'] as String;
    final pin = clipOf(p, nest)['source']['version'] as String;
    final edited = jsonDecode(jsonEncode(sequenceOf(p, childId)))
        as Map<String, dynamic>;
    Q start(Map c) => Q.fromJson(c['timelineRange']['start']);
    Q dur(Map c) => Q.fromJson(c['timelineRange']['duration']);
    final newDur = Q.of(1);
    for (final track in edited['tracks'] as List) {
      for (final item in track['items'] as List) {
        if (item['source'] == null) continue;
        final end = start(item as Map) + dur(item);
        if (end > newDur) {
          final keep = newDur - start(item);
          item['timelineRange']['duration'] = keep.toJson();
          if (item['sourceRange'] != null) {
            item['sourceRange']['duration'] = keep.toJson();
          }
        }
      }
      track['items'] = [
        for (final item in track['items'] as List)
          if (start(item as Map) < newDur) item,
      ];
    }
    edited['duration'] = newDur.toJson(); // shorter than nest slot
    final before = content(p);
    expect(
      () => edit(
        p,
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: nest, pinnedVersion: pin)],
          editedChildSequence: edited,
          layerPolicies: [
            NestLayerPolicy(nestClipId: nest, lengthPolicy: null),
          ],
        ),
      ),
      throwsCode(upgradePolicyUnsupported),
    );
    expect(content(p), before);
  });

  test('fit policy keeps nest timeline length when child duration changes', () {
    final p = packedDepth1();
    final root = p.toJson()['rootSequenceId'] as String;
    final nest = nestOn(p, root);
    final childId = clipOf(p, nest)['source']['id'] as String;
    final pin = clipOf(p, nest)['source']['version'] as String;
    final oldDur = durationOf(p, nest);
    final edited = jsonDecode(jsonEncode(sequenceOf(p, childId)))
        as Map<String, dynamic>;
    // Shrink child content so sequence duration stays consistent.
    Q start(Map c) => Q.fromJson(c['timelineRange']['start']);
    Q dur(Map c) => Q.fromJson(c['timelineRange']['duration']);
    final newDur = Q.of(1);
    for (final track in edited['tracks'] as List) {
      for (final item in track['items'] as List) {
        if (item['source'] == null) continue;
        final end = start(item as Map) + dur(item);
        if (end > newDur) {
          final keep = newDur - start(item);
          item['timelineRange']['duration'] = keep.toJson();
          if (item['sourceRange'] != null) {
            item['sourceRange']['duration'] = keep.toJson();
          }
        }
      }
      track['items'] = [
        for (final item in track['items'] as List)
          if (start(item as Map) < newDur) item,
      ];
    }
    edited['duration'] = newDur.toJson();
    final after = edit(
      p,
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: nest, pinnedVersion: pin)],
        editedChildSequence: edited,
        layerPolicies: [
          NestLayerPolicy(nestClipId: nest, lengthPolicy: 'fit'),
        ],
      ),
    );
    expect(durationOf(after, nest), oldDur);
    expect(clipOf(after, nest)['source']['version'], isNot(pin));
  });
}
