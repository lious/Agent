import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_sdk/studio_sdk.dart';

import '../../studio_sdk/test/multi_move_fixture.dart';

void main() {
  testWidgets(
    'NLE caption panel explicit source crop: disabled for non-source, shows §4.1 confirmation, cancel no-op, confirm splits and undo restores',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('caption-src-crop-ui-');
      final workspace = openMoveWorkspace(dir);
      addTearDown(() async {
        workspace.close();
        if (dir.existsSync()) dir.deleteSync(recursive: true);
        await tester.binding.setSurfaceSize(null);
      });
      await tester.binding.setSurfaceSize(const Size(1100, 1800));
      await tester.runAsync(() async {
        workspace.openDemo();
        final clip = File('${dir.path}/clip2s.mp4');
        final gen = await Process.run('ffmpeg', [
          '-v', 'error',
          '-f', 'lavfi',
          '-i', 'color=c=blue:s=128x72:r=30:d=2',
          '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-an',
          clip.path,
        ]);
        expect(gen.exitCode, 0, reason: '${gen.stderr}');
        await workspace.importVideo(
          LocalFileGrant.fromUserSelection(clip),
          expectedRevision: workspace.current.revision,
          acknowledgeVideoOnly: true,
        );
      });

      // Seed one source-anchored cue [0, 2s) on the host clip.
      final d0 = workspace.current.toJson();
      final clipId = coveringCaptionHostClipId(d0, TimeRange(Q.of(0), Q.of(2)))!;
      Map? host;
      for (final t in d0['sequences'][0]['tracks'] as List) {
        for (final item in t['items'] as List) {
          if (item['id'] == clipId) host = item as Map;
        }
      }
      final sourceCue = CaptionCue(
        'ui-src-1',
        TimeRange(Q.of(0), Q.of(2)),
        'Keep original text',
        manualFields: const {'text', 'timing'},
      ).anchoredToSource(
        clipId: clipId,
        clipStart: Q.fromJson(host!['timelineRange']['start']),
        clipDuration: Q.fromJson(host['timelineRange']['duration']),
        sourceDuration: Q.fromJson(host['sourceRange']['duration']),
        rate: Q.fromJson(host['timeMap']['rate']),
      );
      workspace.edit(
        SetCaptions(CaptionStore([sourceCue])),
        expectedRevision: workspace.current.revision,
      );

      await tester.pumpWidget(FoundationApp(workspace: workspace));
      await tester.pumpAndSettle();

      ScrollableState listScroll() {
        final list = tester.element(find.byKey(const Key('foundation-scroll')));
        ScrollableState? found;
        void walk(Element el) {
          if (found != null) return;
          if (el is StatefulElement && el.state is ScrollableState) {
            found = el.state as ScrollableState;
            return;
          }
          el.visitChildren(walk);
        }

        list.visitChildren(walk);
        return found!;
      }

      Future<void> locate(String key) async {
        final f = find.byKey(Key(key));
        final position = listScroll().position;
        if (f.evaluate().isEmpty || f.hitTestable().evaluate().isEmpty) {
          var offset = 0.0;
          position.jumpTo(0);
          await tester.pump();
          while (f.evaluate().isEmpty || f.hitTestable().evaluate().isEmpty) {
            offset += 250;
            if (offset > position.maxScrollExtent + 1) {
              position.jumpTo(position.maxScrollExtent);
              await tester.pump();
              break;
            }
            position.jumpTo(offset.clamp(0, position.maxScrollExtent));
            await tester.pump();
          }
        }
        if (f.evaluate().isNotEmpty) {
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
        }
        expect(f.hitTestable(), findsOneWidget);
      }

      await locate('caption-panel');
      await tester.tap(find.byKey(const Key('caption-panel')));
      await tester.pumpAndSettle();

      // Before selecting any cue, explicit source crop button is disabled.
      await locate('caption-explicit-source-crop');
      final btnDisabled = tester.widget<OutlinedButton>(
        find.byKey(const Key('caption-explicit-source-crop')),
      );
      expect(btnDisabled.onPressed, isNull);

      // Select the source-anchored cue -> button becomes enabled.
      await locate('cue-ui-src-1');
      await tester.tap(find.byKey(const Key('cue-ui-src-1')));
      await tester.pumpAndSettle();

      await locate('caption-explicit-source-crop');
      final btnEnabled = tester.widget<OutlinedButton>(
        find.byKey(const Key('caption-explicit-source-crop')),
      );
      expect(btnEnabled.onPressed, isNotNull);

      // Open confirmation dialog and cancel -> document unchanged.
      final revBefore = workspace.current.revision;
      await tester.tap(find.byKey(const Key('caption-explicit-source-crop')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('explicit-source-crop-dialog')), findsOneWidget);
      expect(find.textContaining('ui-src-1'), findsWidgets);
      expect(find.textContaining('Keep original text'), findsWidgets);

      await tester.tap(find.byKey(const Key('caption-crop-cancel')));
      await tester.pumpAndSettle();
      expect(workspace.current.revision, revBefore);

      // Re-open, enter middle split [500ms, +1000ms), verify split warning, confirm.
      await tester.tap(find.byKey(const Key('caption-explicit-source-crop')));
      await tester.pumpAndSettle();
      final srcStartMs =
          ((sourceCue.anchorRange!.start.n * BigInt.from(1000)) ~/
                  sourceCue.anchorRange!.start.d)
              .toInt();
      await tester.enterText(
        find.byKey(const Key('caption-crop-remove-start-ms')),
        '${srcStartMs + 500}',
      );
      await tester.enterText(
        find.byKey(const Key('caption-crop-remove-duration-ms')),
        '1000',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('caption-crop-preview-split-warning')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('caption-crop-confirm')));
      await tester.pumpAndSettle();

      final afterCaps = (workspace.current.toJson()['captions'] as List).cast<Map>();
      expect(afterCaps, hasLength(2));
      expect(afterCaps[0]['id'], 'ui-src-1');
      expect(afterCaps[0]['text'], 'Keep original text');
      expect(afterCaps[1]['text'], 'Keep original text');

      // Undo restores original single cue.
      workspace.undo(expectedRevision: workspace.current.revision);
      final undoneCaps = (workspace.current.toJson()['captions'] as List).cast<Map>();
      expect(undoneCaps, hasLength(1));
      expect(undoneCaps[0]['id'], 'ui-src-1');
    },
  );
}
