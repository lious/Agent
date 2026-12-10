import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('nested writeback without blob store is refused before commit', () {
    final w = StudioWorkspace.open(
      profile: AppProfile(appId: 'studio', region: 'local', features: {'project.metadata'}),
      databasePath: '/tmp/sdk-noblob/db2',
      tenantId: 'local',
      workspaceId: 'noblob2',
      allowUnqualifiedSqliteForDevelopment: true,
    );
    addTearDown(w.close);
    final before = w.openDemo();
    expect(
      () => w.edit(
        CommitNestedWriteback(
          entryPath: [NestPathStep(nestClipId: 'missing', pinnedVersion: '1')],
          editedChildSequence: const {'id': 'missing'},
          layerPolicies: const [],
        ),
        expectedRevision: before.revision,
      ),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'RESOURCE_BYTES_MISSING')),
    );
    expect(w.current.revision, before.revision);
  });
}
