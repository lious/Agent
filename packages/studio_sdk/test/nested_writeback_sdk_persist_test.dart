import 'dart:convert';
import 'dart:io';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_store/blob_store.dart';
import 'package:test/test.dart';

const mediaLib =
    '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
const video =
    '/workspace/studio-art-reachability-20261208/packages/studio_web_media/test/fixtures/tiny-avc-webcodecs-mediabunny.mp4';

String? videoClipId(ProjectDocument p) {
  final root = p.toJson()['rootSequenceId'] as String;
  for (final s in p.toJson()['sequences'] as List) {
    if (s['id'] != root) continue;
    for (final t in s['tracks'] as List) {
      if (t['kind'] != 'video') continue;
      for (final c in t['items'] as List) {
        if (c['source'] != null && c['source']['kind'] != 'sequence') {
          return c['id'] as String;
        }
      }
    }
  }
  return null;
}

String? nestId(ProjectDocument p) {
  for (final s in p.toJson()['sequences'] as List) {
    for (final t in s['tracks'] as List) {
      for (final c in t['items'] as List) {
        if (c['source'] != null && c['source']['kind'] == 'sequence') {
          return c['id'] as String;
        }
      }
    }
  }
  return null;
}

Map sequenceOf(ProjectDocument p, String id) =>
    (p.toJson()['sequences'] as List).cast<Map>().singleWhere((s) => s['id'] == id);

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

void main() {
  test('SDK nested writeback writes pre-edit snapshot bytes before commit', () async {
    final dir = Directory.systemTemp.createTempSync('nested-sdk-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final w = StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${dir.path}/db',
      tenantId: 'local',
      workspaceId: 'nested-sdk',
      mediaLibraryPath: mediaLib,
      mediaRootPath: '${dir.path}/media',
      allowUnqualifiedSqliteForDevelopment: true,
    );
    addTearDown(w.close);
    w.openDemo();
    await w.importVideo(
      LocalFileGrant.fromUserSelection(File(video)),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
    final clip = videoClipId(w.current);
    expect(clip, isNotNull);
    w.edit(
      MakeCompound([clip!], 'seq-child', 'Child'),
      expectedRevision: w.current.revision,
    );
    final nest = nestId(w.current);
    expect(nest, isNotNull);
    final pin = clipOf(w.current, nest!)['source']['version'] as String;
    final childId = clipOf(w.current, nest)['source']['id'] as String;
    final before = w.current;
    final edited =
        jsonDecode(jsonEncode(sequenceOf(before, childId))) as Map<String, dynamic>;
    edited['name'] = 'Child edited';

    final after = w.edit(
      CommitNestedWriteback(
        entryPath: [NestPathStep(nestClipId: nest, pinnedVersion: pin)],
        editedChildSequence: edited,
        layerPolicies: [NestLayerPolicy(nestClipId: nest, lengthPolicy: null)],
      ),
      expectedRevision: before.revision,
    );
    expect(sequenceOf(after, childId)['name'], 'Child edited');

    final blobs = BlobStore(Directory('${dir.path}/media'), after.namespace);
    final loaded = loadDeclaredSnapshotBytes(blobs, after);
    final beforeBytes = utf8.encode(before.canonicalJson);
    final hash = rawBytesHash(beforeBytes);
    expect(loaded[hash], isNotNull, reason: 'SDK commit path must write snapshot blob file');
    expect(utf8.decode(loaded[hash]!), before.canonicalJson);

    final archive = File('${dir.path}/project.zip');
    await w.saveArchive(archive);
    final listed = Process.runSync('unzip', ['-Z1', archive.path]);
    expect(listed.exitCode, 0, reason: listed.stderr.toString());
    final names = listed.stdout.toString().split('\n');
    final snapName = 'snapshots/${hash.substring(7)}';
    expect(names, contains(snapName), reason: 'archive must pack declared snapshot blob at packagePath');
    final extracted = Process.runSync('unzip', ['-p', archive.path, snapName], stdoutEncoding: null);
    expect(extracted.exitCode, 0);
    expect(utf8.decode(extracted.stdout as List<int>), before.canonicalJson);

    final undone = w.undo(expectedRevision: after.revision);
    expect(sequenceOf(undone, childId)['name'], isNot('Child edited'));
  });
}
