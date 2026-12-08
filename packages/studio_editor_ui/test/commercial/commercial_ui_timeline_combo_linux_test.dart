import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// Phase 40 commercial timeline combo (ADR 0581 / t416u).
/// Multi-step UI: insert → mark in/out → split → undo → redo → delete via
/// session shortcut surface → restore project JSON (in/out + clips).
/// No fake drag. Ripple/roll/slip/slide stay in specialized suites — not
/// inflated here. Process reopen / cold OS are out of scope for this file.
Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.linuxDesktop,
      session: s,
      initialWidth: size.width,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: const UnavailableRenderExecutor(),
      asrTranscriber: const UnavailableLocalAsrTranscriber(),
      visionTracker: const motion.UnavailableLocalVisionTracker(),
      portraitMatter: const motion.UnavailableLocalPortraitMatter(),
      voiceEnhancer: const audio.UnavailableLocalVoiceEnhancer(),
      proxyTranscoder: const UnavailableProxyTranscoder(),
      preRenderExecutor: const UnavailablePreRenderExecutor(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  await t.ensureVisible(finder);
  await t.tap(finder);
  await t.pumpAndSettle();
}

void seedMedia(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-combo',
        sourceHash: 'a' * 64,
        uri: 'fixture-combo.mp4',
        durationUs: 4000000,
      ),
      name: 'fixture-combo.mp4',
      type: MediaBinType.video,
    ),
  );
}

void main() {
  testWidgets(
    'combo: insert→marks→split→undo/redo→delete→restore JSON keeps in/out+clips',
    (t) async {
      final s = DesktopWorkbenchSession();
      seedMedia(s);
      final before = s.clips.length;
      await pumpShell(t, s);

      await click(t, 'media-insert');
      expect(s.clips.length, greaterThan(before));

      await click(t, 'workbench-frame-forward');
      await click(t, 'workbench-mark-in');
      expect(s.inPointUs, isNotNull);
      final markIn = s.inPointUs!;

      final ruler = find.byKey(const Key('workbench-ruler'));
      await t.ensureVisible(ruler);
      final box = t.getRect(ruler);
      await t.tapAt(Offset(box.left + box.width * 0.35, box.center.dy));
      await t.pumpAndSettle();
      await click(t, 'workbench-mark-out');
      expect(s.outPointUs, isNotNull);
      expect(s.outPointUs! > markIn, isTrue);
      final markOut = s.outPointUs!;

      await click(t, 'workbench-clip-clip-v1');
      final beforeSplit = s.clips.length;
      if (find.byKey(const Key('workbench-split')).evaluate().isNotEmpty) {
        await click(t, 'workbench-split');
      } else {
        await t.ensureVisible(find.text('分割'));
        await t.tap(find.text('分割'), warnIfMissed: false);
        await t.pumpAndSettle();
      }
      expect(s.clips.length, greaterThan(beforeSplit));
      // Marks survive undo-snap of split (ADR 0581 snapshot fields).
      expect(s.inPointUs, markIn);
      expect(s.outPointUs, markOut);

      await click(t, 'workbench-undo');
      expect(s.clips.length, beforeSplit);
      expect(s.inPointUs, markIn);
      expect(s.outPointUs, markOut);

      await click(t, 'workbench-redo');
      expect(s.clips.length, greaterThan(beforeSplit));
      expect(s.inPointUs, markIn);
      expect(s.outPointUs, markOut);

      // Delete/extract: commercial shell may lack dedicated keys — honest
      // product surface is DesktopShortcutId via session.handleShortcut.
      final afterSplit = s.clips.length;
      s.selectClip(s.clips.first.id);
      s.handleShortcut(DesktopShortcutId.deleteSelection);
      expect(s.clips.length, lessThan(afterSplit));
      expect(s.canUndo, isTrue);
      await click(t, 'workbench-undo');
      expect(s.clips.length, afterSplit);

      final project = Map<String, dynamic>.from(s.toProjectJson());
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      expect(project['inPointUs'], markIn);
      expect(project['outPointUs'], markOut);
      s.dispose();

      final reopened = DesktopWorkbenchSession();
      addTearDown(reopened.dispose);
      expect(reopened.restoreProjectJson(project), isTrue);
      expect(
        (reopened.clips.map((c) => c.id).toList()..sort()),
        clipIds,
      );
      expect(reopened.inPointUs, markIn);
      expect(reopened.outPointUs, markOut);
    },
  );

  test(
    'combo session: extractSelection + undo preserves marks (API surface)',
    () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      seedMedia(s);
      s.insertClip(assetId: 'p40-combo', label: 'combo');
      s.scrubTo(250000);
      s.inPointUs = 100000;
      s.outPointUs = 900000;
      final before = s.clips.length;
      s.selectClip(s.clips.first.id);
      s.handleShortcut(DesktopShortcutId.extractSelection);
      expect(s.clips.length, isNot(equals(before)));
      expect(s.inPointUs, 100000);
      expect(s.outPointUs, 900000);
      s.handleShortcut(DesktopShortcutId.undo);
      expect(s.clips.length, before);
      expect(s.inPointUs, 100000);
      expect(s.outPointUs, 900000);
    },
  );
}
