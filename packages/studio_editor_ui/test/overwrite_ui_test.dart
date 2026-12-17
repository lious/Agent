import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_sdk/studio_sdk.dart';

import '../../studio_sdk/test/multi_move_fixture.dart';

void main() {
  testWidgets(
    'REAL overwrite paste and move: one history each, reject still collides, SQL/reopen/fork/AAC MP4',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('overwrite-ui-');
      final workspace = openMoveWorkspace(dir);
      addTearDown(() async {
        workspace.close();
        dir.deleteSync(recursive: true);
        await tester.binding.setSurfaceSize(null);
      });
      await tester.binding.setSurfaceSize(const Size(1100, 1700));
      await tester.runAsync(() => installLinkedMoveFixture(workspace, dir));
      await tester.pumpWidget(FoundationApp(workspace: workspace));

      Future<void> locate(String key) async {
        final f = find.byKey(Key(key));
        final position = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byKey(const Key('foundation-scroll')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        if (f.evaluate().isEmpty || f.hitTestable().evaluate().isEmpty) {
          var offset = 0.0;
          position.jumpTo(0);
          await tester.pump();
          while (f.evaluate().isEmpty || f.hitTestable().evaluate().isEmpty) {
            offset += 250;
            if (offset > position.maxScrollExtent + 1) {
              break;
            }
            position.jumpTo(offset.clamp(0, position.maxScrollExtent));
            await tester.pump();
          }
        }
        if (f.evaluate().isNotEmpty) {
          await Scrollable.ensureVisible(
            tester.element(f),
            alignment: .5,
            duration: Duration.zero,
          );
          await tester.pump();
        }
        expect(f.hitTestable(), findsOneWidget);
      }

      Future<void> tap(String key) async {
        await locate(key);
        await tester.tap(find.byKey(Key(key)));
        await tester.pump();
      }

      Future<void> enter(String key, String value) async {
        await locate(key);
        await tester.enterText(find.byKey(Key(key)), value);
      }

      Future<void> settleIO(String busy) async {
        for (var n = 0; n < 1500; n++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 16));
          if (find.byKey(Key(busy)).evaluate().isEmpty) break;
        }
        expect(find.byKey(Key(busy)), findsNothing);
        await tester.pumpAndSettle();
      }

      final ids = moveVideos(workspace.current)
          .map((c) => c['id'] as String)
          .toList();
      await tap('multi-select-${ids.first}');
      await tap('clipboard-copy');
      expect(find.textContaining('Internal clipboard sha256:'), findsOneWidget);
      expect(find.textContaining('Collision mode: reject'), findsOneWidget);
      await enter('clipboard-paste-at', '0.5');
      final original = workspace.current;
      await tap('clipboard-paste');
      expect(workspace.current.hash, original.hash);
      expect(find.text('Clipboard: COLLISION'), findsOneWidget);
      await tap('collision-mode-overwrite');
      expect(find.textContaining('Collision mode: overwrite'), findsOneWidget);
      await tap('clipboard-paste');
      expect(workspace.current.revision, original.revision + BigInt.one);
      final pasted = workspace.current;
      await tap('undo');
      expect(
        workspace.current.toJson()['sequences'],
        original.toJson()['sequences'],
      );
      await tap('redo');
      expect(
        workspace.current.toJson()['sequences'],
        pasted.toJson()['sequences'],
      );
      await tap('undo');
      expect(
        workspace.current.toJson()['sequences'],
        original.toJson()['sequences'],
      );
      final preMove = workspace.current;
      await enter('edit-frames', '30');
      await tap('preview-multi-right');
      await settleIO('multi-preview-busy');
      expect(find.byKey(const Key('multi-ghost-preview')), findsOneWidget);
      await tap('commit-multi-move');
      expect(workspace.current.revision, preMove.revision + BigInt.one);
      final moved = workspace.current;
      await tap('undo');
      expect(
        workspace.current.toJson()['sequences'],
        original.toJson()['sequences'],
      );
      await tap('redo');
      expect(
        workspace.current.toJson()['sequences'],
        moved.toJson()['sequences'],
      );
      final frozen = workspace.current.hash;
      final db = sqlite3.open('${dir.path}/db');
      db.execute(
        "CREATE TRIGGER ovw_ui_fail BEFORE INSERT ON events BEGIN SELECT RAISE(ABORT,'fixture'); END",
      );
      try {
        await enter('clipboard-paste-at', '0.5');
        await tap('clipboard-paste');
        expect(workspace.current.hash, frozen);
        expect(find.text('Clipboard: LOCAL_COMMIT_FAILED'), findsOneWidget);
      } finally {
        db.execute('DROP TRIGGER ovw_ui_fail');
        db.dispose();
      }
      final archive = File('${dir.path}/overwrite.studio-project');
      await enter('archive-path', archive.path);
      await tap('save-archive');
      await settleIO('media-busy');
      final old = workspace.projectId;
      await tap('restore-archive');
      await settleIO('media-busy');
      expect(workspace.projectId, isNot(old));
      expect(workspace.clipboard, isNull);
      final output = File('${dir.path}/overwrite.mp4');
      await enter('export-path', output.path);
      await tap('export-video');
      await settleIO('media-busy');
      expect(output.lengthSync(), greaterThan(1000));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => workspace.closeAsync().timeout(const Duration(seconds: 5)),
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
