import 'dart:io';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('openOrCreateProject maps draft id to SQLite project, not demo-project',
      () {
    final dir = Directory.systemTemp.createTempSync('studio-open-or-create-');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    });
    final workspace = StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio_demo',
        region: 'local',
        features: {'project.metadata'},
      ),
      databasePath: '${dir.path}/db.sqlite',
      tenantId: 'local',
      workspaceId: 'default',
    );
    addTearDown(workspace.close);
    expect(workspace.projectId, 'demo-project');
    final opened = workspace.openOrCreateProject(
      projectId: 'draft-abc',
      title: 'Draft ABC',
    );
    expect(opened.projectId, 'draft-abc');
    expect(workspace.projectId, 'draft-abc');
    expect(workspace.current.title, 'Draft ABC');
    final again = workspace.openOrCreateProject(
      projectId: 'draft-abc',
      title: 'Ignored title on reopen',
    );
    expect(again.projectId, 'draft-abc');
    expect(again.title, 'Draft ABC');
  });
}
