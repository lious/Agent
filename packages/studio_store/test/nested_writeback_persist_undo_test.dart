
import 'dart:convert';
import 'dart:io';

import 'package:studio_document/studio_document.dart';
import 'package:studio_store/blob_store.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

ProjectDocument avFixture() {
  final d = jsonDecode(
    File('fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return ProjectDocument.fromJson(d);
}

String videoId(ProjectDocument p) {
  final root = p.toJson()['rootSequenceId'] as String;
  for (final s in p.toJson()['sequences'] as List) {
    if (s['id'] != root) continue;
    for (final t in s['tracks'] as List) {
      if (t['kind'] != 'video') continue;
      for (final c in t['items'] as List) {
        if (c['source'] != null) return c['id'] as String;
      }
    }
  }
  throw StateError('no video');
}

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

void main() {
  test('nested writeback persists snapshot bytes and undo is one store command', () {
    final versions = <String, BigInt>{};
    var serial = 0;
    String nextVersion(String id) {
      final next = (versions[id] ?? BigInt.zero) + BigInt.one;
      versions[id] = next;
      return next.toString();
    }

    ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
      p,
      op,
      newId: () => 'wb-${serial++}',
      nextVersion: nextVersion,
    );

    var p = avFixture();
    final id = videoId(p);
    p = edit(p, SplitClip(id, Q.of(1), 'mid'));
    p = edit(p, SplitClip('mid', Q.of(2), 'right'));
    p = edit(p, MakeCompound([id, 'mid'], 'seq-child', 'Child'));
    expect(p.revision, BigInt.zero);

    final root = p.toJson()['rootSequenceId'] as String;
    String? nest;
    for (final t in sequenceOf(p, root)['tracks'] as List) {
      for (final c in t['items'] as List) {
        if (c['source'] != null && c['source']['kind'] == 'sequence') {
          nest = c['id'] as String;
        }
      }
    }
    expect(nest, isNotNull);
    final pin = clipOf(p, nest!)['source']['version'] as String;
    final childId = clipOf(p, nest)['source']['id'] as String;

    final edited = jsonDecode(jsonEncode(sequenceOf(p, childId)))
        as Map<String, dynamic>;
    edited['name'] = 'Child edited';

    final ns = p.namespace;
    final dir = Directory.systemTemp.createTempSync('nested-wb-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final repo = DocumentRepository.open(
      '${dir.path}/db.sqlite',
      ns,
      allowUnqualifiedSqliteForDevelopment: true,
    );
    addTearDown(repo.close);
    repo.create(p);
    final writer = repo.acquireWriter(p.projectId, 'owner', expectedEpoch: 0);
    final blobs = BlobStore(Directory('${dir.path}/blobs'), ns);

    final before = repo.read(p.projectId)!;
    final commandId = 'writeback-1';
    repo.edit(
      writer: writer,
      commandId: commandId,
      receiptKey: commandId,
      expectedRevision: before.revision,
      operation: CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: nest, pinnedVersion: pin)],
        editedChildSequence: edited,
        layerPolicies: [NestLayerPolicy(nestClipId: nest, lengthPolicy: null)],
      ),
    );
    final after = repo.read(p.projectId)!;
    final bytes = utf8.encode(before.canonicalJson);
    final hash = rawBytesHash(bytes);
    expect(before.hash, hash);
    persistDeclaredSnapshotBlobs(blobs, after, bytes);

    final loaded = loadDeclaredSnapshotBytes(blobs, after);
    expect(loaded[hash], isNotNull);
    expect(utf8.decode(loaded[hash]!), before.canonicalJson);

    // Store rejects a hand-cloned nest-copy on commit. Add the historical
    // pin only in memory, and open it from bytes loaded out of the blob file.
    final view = jsonDecode(jsonEncode(after.toJson())) as Map<String, dynamic>;
    final rootSeq = (view['sequences'] as List).cast<Map>().singleWhere(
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
    clone['source'] = {
      ...Map<String, dynamic>.from(clone['source'] as Map),
      'version': pin,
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
    final historicalView = ProjectDocument.fromJson(view);
    final openedCopy = openNested(
      historicalView,
      'nest-copy',
      snapshotBytes: loaded,
    );
    expect(openedCopy.version, pin);
    expect(openedCopy.fromRetainedSource, isTrue);
    expect(openedCopy.sequence['name'], isNot('Child edited'));

    final cursor = repo.commandHistory(p.projectId);
    expect(cursor.undoCommandId, commandId);
    repo.undoCommand(
      writer: writer,
      commandId: 'undo-writeback-1',
      receiptKey: 'undo-writeback-1',
      expectedRevision: after.revision,
      targetCommandId: commandId,
    );
    final undone = repo.read(p.projectId)!;
    expect(sequenceOf(undone, childId)['name'], isNot('Child edited'));
    expect(clipOf(undone, nest)['source']['version'], pin);
  });
}
