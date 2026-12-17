import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_sdk/studio_sdk.dart';

/// Foundation UI after rgba128-pts-v1 preview proxy deletion
/// (design.md §3.11 item 4; user t576u).
void main() {
  testWidgets(
    'Foundation drops rgba128 proxy build/repair/discard/cancel; keeps clear cache without proxy wording; status omits source skipped',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('rgba128-ui-');
      final lib =
          Platform.environment['STUDIO_MEDIA_LIBRARY'] ??
          '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${dir.path}/db',
        tenantId: 'local',
        workspaceId: 'rgba128-ui',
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

      expect(find.byKey(const Key('build-timeline-proxies')), findsNothing);
      expect(find.byKey(const Key('cancel-timeline-proxies')), findsNothing);
      expect(find.byKey(const Key('repair-selected-proxy')), findsNothing);
      expect(find.byKey(const Key('confirm-repair-proxy')), findsNothing);
      expect(find.byKey(const Key('discard-selected-proxy')), findsNothing);
      expect(find.byKey(const Key('confirm-discard-proxy')), findsNothing);
      expect(find.text('Cancel proxy build'), findsNothing);
      expect(
        find.text('Clear memory cache only (keep persisted proxies)'),
        findsNothing,
      );

      Future<void> locate(String key) async {
        final target = find.byKey(Key(key));
        if (target.evaluate().isEmpty) {
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .jumpTo(0);
          await tester.pump();
          await tester.scrollUntilVisible(
            target,
            300,
            scrollable: find.byType(Scrollable).first,
            maxScrolls: 80,
          );
        }
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
      }

      await locate('clear-timeline-proxies');
      expect(find.byKey(const Key('clear-timeline-proxies')), findsOneWidget);
      expect(find.text('Clear source preview memory cache'), findsOneWidget);

      await locate('timeline-video-status');
      final status = find.byKey(const Key('timeline-video-status'));
      expect(status, findsOneWidget);
      final text = tester.widget<Text>(status).data ?? '';
      expect(text.contains('source skipped'), isFalse);
      expect(text.contains('delivered'), isTrue);
      expect(text.contains('committed'), isTrue);
      expect(text.contains('stale dropped'), isTrue);
      expect(text.contains('late commits'), isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
