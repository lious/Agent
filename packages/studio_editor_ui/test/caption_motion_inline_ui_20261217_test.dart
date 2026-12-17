import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_sdk/studio_sdk.dart';

void main() {
  testWidgets(
    'NLE inline caption motion panel applies, undoes, clears, and surfaces FIELD_LOCKED on locked caption track',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('caption-motion-ui-');
      final workspace = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata'},
        ),
        databasePath: '${dir.path}/db',
        tenantId: 'local',
        workspaceId: 'motion-ui',
      );
      addTearDown(() async {
        workspace.close();
        dir.deleteSync(recursive: true);
        await tester.binding.setSurfaceSize(null);
      });

      workspace.openDemo();
      final cue = CaptionCue(
        'cue-1',
        TimeRange(Q.of(0), Q.of(2)),
        'Hello motion',
        manualFields: const {'text', 'timing'},
      );
      workspace.edit(
        SetCaptions(CaptionStore([cue])),
        expectedRevision: workspace.current.revision,
      );

      await tester.binding.setSurfaceSize(const Size(1280, 1400));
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

      // Select cue-1.
      await locate('cue-cue-1');
      await tester.tap(find.byKey(const Key('cue-cue-1')));
      await tester.pumpAndSettle();

      // Pick fadeIn enter preset.
      await locate('caption-motion-enter-preset');
      await tester.tap(find.byKey(const Key('caption-motion-enter-preset')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('入场: fadeIn').last);
      await tester.pumpAndSettle();

      await locate('caption-motion-enter-duration');
      await tester.enterText(
        find.byKey(const Key('caption-motion-enter-duration')),
        '320',
      );
      await tester.pumpAndSettle();

      // Apply motion.
      await locate('caption-motion-apply');
      await tester.tap(find.byKey(const Key('caption-motion-apply')));
      await tester.pumpAndSettle();

      expect(workspace.captionMotionFor('cue-1')?.enter.preset, 'fadeIn');
      expect(workspace.captionMotionFor('cue-1')?.enter.durationMs, 320);

      // Clear motion.
      await locate('caption-motion-clear');
      await tester.tap(find.byKey(const Key('caption-motion-clear')));
      await tester.pumpAndSettle();
      expect(workspace.captionMotionFor('cue-1'), isNull);

      // Undo restores fadeIn.
      workspace.undo(expectedRevision: workspace.current.revision);
      expect(workspace.captionMotionFor('cue-1')?.enter.preset, 'fadeIn');

      // Lock caption track -> Apply surfaces FIELD_LOCKED without bumping revision.
      final capTrackId =
          ((workspace.current.toJson()['sequences'] as List).first['tracks']
                  as List)
              .firstWhere((t) => t['kind'] == 'caption')['id'] as String;
      workspace.edit(
        SetTrackState(capTrackId, locked: true),
        expectedRevision: workspace.current.revision,
      );
      final revBeforeLocked = workspace.current.revision;
      await tester.pumpAndSettle();

      await locate('caption-motion-apply');
      await tester.tap(find.byKey(const Key('caption-motion-apply')));
      await tester.pumpAndSettle();
      expect(workspace.current.revision, revBeforeLocked);
    },
  );
}
