import 'dart:convert';
import 'dart:io';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_store/blob_store.dart';
import 'package:test/test.dart';


/// Prefer STUDIO_MEDIA_LIBRARY; else repo-relative rebuilt .so under this
/// worktree. Never hardcode another agent's absolute checkout path.
String? resolveMediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  final cwd = Directory.current.path;
  final candidates = <String>[
    '$cwd/../../native/studio_media/build/libstudio_media.so',
    '$cwd/../native/studio_media/build/libstudio_media.so',
    '$cwd/native/studio_media/build/libstudio_media.so',
  ];
  for (final path in candidates) {
    final normalized = File(path).absolute.path;
    if (File(normalized).existsSync()) return normalized;
  }
  return null;
}

/// Repo-relative tiny fixture (cwd is packages/studio_sdk when running dart test).
File resolveTinyVideo() {
  final cwd = Directory.current.path;
  final candidates = <String>[
    '$cwd/../studio_web_media/test/fixtures/tiny-avc-webcodecs-mediabunny.mp4',
    '$cwd/../../packages/studio_web_media/test/fixtures/tiny-avc-webcodecs-mediabunny.mp4',
    '$cwd/packages/studio_web_media/test/fixtures/tiny-avc-webcodecs-mediabunny.mp4',
  ];
  for (final path in candidates) {
    final f = File(File(path).absolute.path);
    if (f.existsSync()) return f;
  }
  throw StateError(
    'missing tiny-avc-webcodecs-mediabunny.mp4 (cwd=${Directory.current.path})',
  );
}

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

String? nestOn(ProjectDocument p, String hostSequenceId) {
  for (final s in p.toJson()['sequences'] as List) {
    if (s['id'] != hostSequenceId) continue;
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

String? nestId(ProjectDocument p) {
  final root = p.toJson()['rootSequenceId'] as String;
  return nestOn(p, root);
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
  final mediaLib = resolveMediaLibrary();
  final video = resolveTinyVideo();

  test(
    'SDK nested writeback writes pre-edit snapshot bytes before commit',
    () async {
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
        LocalFileGrant.fromUserSelection(video),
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
    },
    skip: mediaLib == null
        ? 'STUDIO_MEDIA_LIBRARY / repo-relative libstudio_media.so missing'
        : false,
  );

  test(
    'SDK second-level nest L0→L1→L2 writeback persists, packs archive, and reopens',
    () async {
      final dir = Directory.systemTemp.createTempSync('nested-sdk-l2-');
      addTearDown(() => dir.deleteSync(recursive: true));
      StudioWorkspace openWs() => StudioWorkspace.open(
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
      var w = openWs();
      addTearDown(() {
        try {
          w.close();
        } catch (_) {}
      });
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(video),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final clip = videoClipId(w.current);
      expect(clip, isNotNull);

      // L0 -> L1 (seq-child)
      w.edit(
        MakeCompound([clip!], 'seq-child', 'Child'),
        expectedRevision: w.current.revision,
      );
      final root = w.current.toJson()['rootSequenceId'] as String;
      final outerMember = nestOn(w.current, root);
      expect(outerMember, isNotNull);

      // L0 -> L2 (seq-mid) wrapping the L1 nest; leaf nest lives on non-root host.
      w.edit(
        MakeCompound([outerMember!], 'seq-mid', 'Mid'),
        expectedRevision: w.current.revision,
      );

      final outer = nestOn(w.current, root);
      expect(outer, isNotNull);
      final midId = clipOf(w.current, outer!)['source']['id'] as String;
      expect(midId, 'seq-mid');
      final leaf = nestOn(w.current, midId);
      expect(leaf, isNotNull);
      final childId = clipOf(w.current, leaf!)['source']['id'] as String;
      expect(childId, 'seq-child');
      final leafPin = clipOf(w.current, leaf)['source']['version'] as String;
      final outerPin = clipOf(w.current, outer)['source']['version'] as String;

      final before = w.current;
      final edited =
          jsonDecode(jsonEncode(sequenceOf(before, childId))) as Map<String, dynamic>;
      edited['name'] = 'L2 nested edit';

      final after = w.edit(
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
        expectedRevision: before.revision,
      );
      expect(sequenceOf(after, childId)['name'], 'L2 nested edit');
      expect(clipOf(after, leaf)['source']['id'], childId);
      expect(clipOf(after, outer)['source']['id'], midId);
      expect(nestOn(after, midId), leaf);

      // Storage commit: pre-edit snapshot bytes must land in the blob store.
      final blobs = BlobStore(Directory('${dir.path}/media'), after.namespace);
      final loaded = loadDeclaredSnapshotBytes(blobs, after);
      final beforeBytes = utf8.encode(before.canonicalJson);
      final hash = rawBytesHash(beforeBytes);
      expect(
        loaded[hash],
        isNotNull,
        reason: 'L2 SDK commit must write pre-edit snapshot blob',
      );
      expect(utf8.decode(loaded[hash]!), before.canonicalJson);

      // Archive pack includes the snapshot and restores after reopen.
      final archive = File('${dir.path}/project-l2.zip');
      await w.saveArchive(archive);
      final listed = Process.runSync('unzip', ['-Z1', archive.path]);
      expect(listed.exitCode, 0, reason: listed.stderr.toString());
      final names = listed.stdout.toString().split('\n');
      final snapName = 'snapshots/${hash.substring(7)}';
      expect(names, contains(snapName), reason: 'L2 archive must pack snapshot blob');

      w.close();
      w = openWs();
      w.openDemo();
      final restored = await w.restoreArchive(
        LocalFileGrant.fromUserSelection(archive),
      );
      // Archive restore may remap sequence ids; prove by name + nest path.
      final restoredChild = (restored.toJson()['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['name'] == 'L2 nested edit');
      final restoredMidSeq = (restored.toJson()['sequences'] as List)
          .cast<Map>()
          .singleWhere((s) => s['name'] == 'Mid');
      expect(restoredChild['name'], 'L2 nested edit');
      expect(restoredMidSeq['name'], 'Mid');
      final restoredRoot = restored.toJson()['rootSequenceId'] as String;
      final restoredOuter = nestOn(restored, restoredRoot);
      expect(restoredOuter, isNotNull);
      final restoredMidId =
          clipOf(restored, restoredOuter!)['source']['id'] as String;
      expect(restoredMidId, restoredMidSeq['id']);
      final restoredLeaf = nestOn(restored, restoredMidId);
      expect(restoredLeaf, isNotNull);
      expect(
        clipOf(restored, restoredLeaf!)['source']['id'],
        restoredChild['id'],
      );
      expect(
        sequenceOf(w.current, restoredChild['id'] as String)['name'],
        'L2 nested edit',
      );
    },
    skip: mediaLib == null
        ? 'STUDIO_MEDIA_LIBRARY / repo-relative libstudio_media.so missing'
        : false,
  );
}
