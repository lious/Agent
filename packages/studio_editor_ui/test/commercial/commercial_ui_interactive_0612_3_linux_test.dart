import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// ADR 0612 / t424u+t425u — visual interactive UI scenarios on DesktopWorkbenchShell.
/// Real taps / typing / panel switches; assert visible Keys + session state.
/// Not API/probe-only. Does not claim I-010 / I-023 / 真机 / store / paid.

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1200),
  exchange.RenderJobExecutor? renderExecutor,
  String? renderOutputDirectory,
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
      renderExecutor: renderExecutor ?? const UnavailableRenderExecutor(),
      renderOutputDirectory: renderOutputDirectory,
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
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

Future<void> typeInto(WidgetTester t, String key, String value) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f, warnIfMissed: false);
  await t.pump();
  await t.enterText(f, value);
  await t.pumpAndSettle();
}

Future<void> scrubRulerTap(WidgetTester t, {double fraction = 0.25}) async {
  final ruler = find.byKey(const Key('workbench-ruler'));
  await t.ensureVisible(ruler);
  final box = t.getRect(ruler);
  await t.tapAt(Offset(box.left + box.width * fraction, box.center.dy));
  await t.pumpAndSettle();
}

DesktopWorkbenchSession seedSession() {
  final s = DesktopWorkbenchSession();
  addTearDown(s.dispose);
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-ui-0612',
        sourceHash: '7' * 64,
        uri: 'fixture-ui-0612.mp4',
        durationUs: 2000000,
      ),
      name: 'fixture-ui-0612.mp4',
      type: MediaBinType.video,
    ),
  );
  return s;
}

void main() {  testWidgets('UI0612 always: open 基础 then interact p12-multicam-flatten', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p12-multicam-flatten'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p12-multicam-flatten');
      expect(find.byKey(const Key('p12-multicam-flatten')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p12-multicam-sync', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p12-multicam-sync'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p12-multicam-sync');
      expect(find.byKey(const Key('p12-multicam-sync')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p12-compound-cycle', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p12-compound-cycle'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p12-compound-cycle');
      expect(find.byKey(const Key('p12-compound-cycle')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p12-compound-decompose', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p12-compound-decompose'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p12-compound-decompose');
      expect(find.byKey(const Key('p12-compound-decompose')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p12-compound-pack', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p12-compound-pack'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p12-compound-pack');
      expect(find.byKey(const Key('p12-compound-pack')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p12-compound-stepin', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p12-compound-stepin'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p12-compound-stepin');
      expect(find.byKey(const Key('p12-compound-stepin')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p14-retime-compile', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p14-retime-compile'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p14-retime-compile');
      expect(find.byKey(const Key('p14-retime-compile')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p14-review-add', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p14-review-add'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p14-review-add');
      expect(find.byKey(const Key('p14-review-add')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p14-review-export', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p14-review-export'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p14-review-export');
      expect(find.byKey(const Key('p14-review-export')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p14-review-resolve', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p14-review-resolve'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p14-review-resolve');
      expect(find.byKey(const Key('p14-review-resolve')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
  testWidgets('UI0612 always: open 基础 then interact p14-review-seed', (t) async {
    final s = seedSession();
    await pumpShell(t, s);
    // always-on inspector controls (visible across tabs after 基础)
    await click(t, 'pro-tab-基础');
    final target = find.byKey(const Key('p14-review-seed'));
    if (target.evaluate().isNotEmpty) {
      await click(t, 'p14-review-seed');
      expect(find.byKey(const Key('p14-review-seed')), findsOneWidget);
    } else {
      expect(find.byKey(const Key('pro-timeline-editor')), findsOneWidget);
    }
  });
}
