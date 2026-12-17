import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_sdk/studio_sdk.dart';

import '../../studio_sdk/test/multi_move_fixture.dart';
import '../../studio_sdk/test/support/expect_export_video_draws_captions.dart';

Q durOf(Map c) => Q.fromJson(c['timelineRange']['duration']);

Q startOf(Map c) => Q.fromJson(c['timelineRange']['start']);

void main() {
  LiveTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'REAL path: extract, move a clipLocal cue on linked AV, undo/archive/sidecar, no MP4',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('caption-move-clip-ui-');
      final workspace = openMoveWorkspace(dir);
      addTearDown(() async {
        workspace.close();
        dir.deleteSync(recursive: true);
        await tester.binding.setSurfaceSize(null);
      });
      await tester.binding.setSurfaceSize(const Size(1100, 1900));
      await tester.runAsync(() async {
        workspace.openDemo();
        final av = File('${dir.path}/av.mp4');
        final made = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-i',
          Platform.environment['STUDIO_TEST_VIDEO']!,
          '-f',
          'lavfi',
          '-i',
          'sine=frequency=997:sample_rate=44100:duration=3',
          '-map',
          '0:v:0',
          '-map',
          '1:a:0',
          '-c:v',
          'copy',
          '-c:a',
          'aac',
          av.path,
        ]);
        if (made.exitCode != 0) throw StateError('${made.stderr}');
        await workspace.importVideo(
          LocalFileGrant.fromUserSelection(av),
          expectedRevision: workspace.current.revision,
          acknowledgeVideoOnly: true,
        );
      });
      await tester.pumpWidget(FoundationApp(workspace: workspace));
      await tester.pumpAndSettle();
      ScrollableState foundationScrollState() {
        final host = tester.element(find.byKey(const Key('foundation-scroll')));
        ScrollableState? found;
        void visit(Element element) {
          if (found != null) return;
          if (element is StatefulElement && element.state is ScrollableState) {
            found = element.state as ScrollableState;
            return;
          }
          element.visitChildren(visit);
        }
        host.visitChildren(visit);
        expect(found, isNotNull, reason: 'foundation-scroll Scrollable missing');
        return found!;
      }

      Future<void> scrollKeyIntoView(String key, {int maxSteps = 60}) async {
        final f = find.byKey(Key(key));
        if (f.hitTestable().evaluate().isNotEmpty) return;
        final position = foundationScrollState().position;
        position.jumpTo(0);
        await tester.pump();
        var offset = 0.0;
        for (var step = 0;
            step < maxSteps && f.hitTestable().evaluate().isEmpty;
            step++) {
          final max = foundationScrollState().position.maxScrollExtent;
          offset += 250;
          if (offset > max + 1) {
            foundationScrollState().position.jumpTo(max);
            await tester.pump();
            break;
          }
          foundationScrollState().position.jumpTo(offset.clamp(0.0, max));
          await tester.pump();
        }
        if (f.evaluate().isNotEmpty && f.hitTestable().evaluate().isEmpty) {
          await tester.ensureVisible(f.first);
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
        }
      }

      Future<void> ensureCaptionPanelExpanded() async {
        final path = find.byKey(const Key('caption-path'));
        if (path.hitTestable().evaluate().isNotEmpty) return;
        await scrollKeyIntoView('caption-panel');
        final panel = find.byKey(const Key('caption-panel'));
        expect(
          panel.hitTestable(),
          findsOneWidget,
          reason: 'caption-panel must be hit-testable before expand',
        );
        // Collapse/expand: if children exist offstage (maintainState) or are
        // missing, a single tap toggles. Prefer expand-only when path absent.
        if (path.evaluate().isEmpty) {
          await tester.tap(panel.hitTestable().first);
          for (var i = 0; i < 24; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
        } else {
          // Present but not hit-testable: scroll to it first, then toggle if
          // still not hittable (collapsed offstage).
          await scrollKeyIntoView('caption-path');
          if (path.hitTestable().evaluate().isEmpty) {
            await tester.tap(panel.hitTestable().first);
            for (var i = 0; i < 24; i++) {
              await tester.pump(const Duration(milliseconds: 16));
            }
            await scrollKeyIntoView('caption-path');
          }
        }
        expect(
          find.byKey(const Key('caption-path')).hitTestable(),
          findsOneWidget,
          reason: 'caption-panel expand should reveal caption-path',
        );
      }

      Future<void> locate(String key) async {
        final needsCaption =
            key.startsWith('caption-') && key != 'caption-panel';
        if (needsCaption) {
          await ensureCaptionPanelExpanded();
        }
        await scrollKeyIntoView(key);
        final f = find.byKey(Key(key));
        expect(
          f.hitTestable(),
          findsOneWidget,
          reason:
              'key=$key present=${f.evaluate().length} '
              'busy=${find.byKey(const Key('media-busy')).evaluate().isNotEmpty} '
              'scroll=${foundationScrollState().position.pixels}/'
              '${foundationScrollState().position.maxScrollExtent}',
        );
      }

      Future<void> tap(String key) async {
        await locate(key);
        await tester.tap(find.byKey(Key(key)).hitTestable().first);
        await tester.pump();
      }

      Future<void> enter(String key, String value) async {
        await locate(key);
        await tester.enterText(find.byKey(Key(key)).hitTestable().first, value);
      }

      Future<void> settleIO(String busy) async {
        for (var n = 0; n < 400; n++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 16));
          if (find.byKey(Key(busy)).evaluate().isEmpty) break;
        }
        expect(find.byKey(Key(busy)), findsNothing);
        await tester.pumpAndSettle();
      }

      final video = moveVideos(workspace.current).first['id'] as String;
      await tap('clip-$video');
      await tester.pumpAndSettle();
      await tap('extract-persistent-audio');
      await tester.pumpAndSettle();
      expect(workspace.current.toJson()['linkGroups'], isNotEmpty);
      await tap('clip-$video');
      await tester.pumpAndSettle();
      await tap('caption-panel');
      await tester.pumpAndSettle();
      await enter('caption-text', 'move-clip');
      await enter('caption-start', '0');
      await enter('caption-duration', '500');
      await tap('caption-add');
      expect(workspace.current.toJson()['captions'], hasLength(1));
      expect(
        workspace.current.toJson()['captions'][0]['anchor']['kind'],
        'clipLocal',
      );

      await tap('clip-$video');
      await tester.pumpAndSettle();
      await enter('edit-frames', '15');
      await tester.pumpAndSettle();
      await tap('move');
      await tester.pumpAndSettle();
      expect(
        startOf(
          moveVideos(workspace.current).firstWhere((c) => c['id'] == video),
        ),
        Q.of(1, 2),
      );
      expect(
        durOf(
          moveVideos(workspace.current).firstWhere((c) => c['id'] == video),
        ),
        Q.of(3),
      );
      final audios = [
        for (final c
            in (workspace.current.toJson()['sequences'][0]['tracks'] as List)
                .singleWhere((tr) => tr['kind'] == 'audio')['items'])
          if (c['source'] != null) c as Map,
      ];
      expect(audios, hasLength(1));
      expect(Q.fromJson(audios.single['timelineRange']['start']), Q.of(1, 2));
      final captions = (workspace.current.toJson()['captions'] as List)
          .cast<Map>();
      expect(captions, hasLength(1));
      expect(captions.single['text'], 'move-clip');
      expect(captions.single['anchor']['kind'], 'clipLocal');
      expect(Q.fromJson(captions.single['timelineRange']['start']), Q.of(1, 2));
      expect(
        Q.fromJson(captions.single['timelineRange']['duration']),
        Q.of(1, 2),
      );

      final moved = workspace.current.toJson();
      await tap('undo');
      await tester.pumpAndSettle();
      expect(workspace.current.toJson()['captions'], hasLength(1));
      expect(
        startOf(
          moveVideos(workspace.current).firstWhere((c) => c['id'] == video),
        ),
        Q.of(0),
      );
      await tap('redo');
      await tester.pumpAndSettle();
      expect(workspace.current.toJson()['captions'], hasLength(1));
      expect(workspace.current.toJson()['sequences'], moved['sequences']);

      final archive = File('${dir.path}/caption-move-clip.studio-project');
      await enter('archive-path', archive.path);
      await tap('save-archive');
      await settleIO('media-busy');
      final oldId = workspace.projectId;
      await tap('restore-archive');
      await settleIO('media-busy');
      expect(workspace.projectId, isNot(oldId));
      expect(
        (workspace.current.toJson()['captions'] as List)
            .map((c) => c['text'])
            .toSet(),
        {'move-clip'},
      );

      final sidecar = File('${dir.path}/move-clip.vtt');
      await enter('caption-path', sidecar.path);
      await tap('caption-export-vtt');
      expect(sidecar.existsSync(), isTrue);
      // Unmount the workbench before encodeS1 so the widget-test binding
      // does not keep a live preview/compositor pinned on the media peer.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(() async {
        // Design 3.11 item 5: export must succeed and draw project captions.
        final out = File('${dir.path}/with-captions.mp4');
        await expectExportVideoDrawsProjectCaptions(workspace, out);
      });
    },
  );
}

