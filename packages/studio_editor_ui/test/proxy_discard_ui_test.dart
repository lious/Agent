import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_sdk/studio_sdk.dart';

void main() {
  testWidgets(
    'Foundation no longer exposes discard selected preview proxy controls',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('discard-ui-');
      final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'] ??
          '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${dir.path}/db',
        tenantId: 'local',
        workspaceId: 'discard-ui',
        mediaLibraryPath: File(lib).existsSync() ? lib : null,
        mediaRootPath: '${dir.path}/media',
      );
      addTearDown(() async {
        w.close();
        dir.deleteSync(recursive: true);
        await tester.binding.setSurfaceSize(null);
      });
      w.openDemo();
      await tester.binding.setSurfaceSize(const Size(1100, 1700));
      await tester.pumpWidget(FoundationApp(workspace: w));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discard-selected-proxy')), findsNothing);
      expect(find.byKey(const Key('confirm-discard-proxy')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
