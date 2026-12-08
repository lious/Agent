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

/// ADR 0591 — mount Key(workbench-rail-search) on commercial DesktopWorkbenchShell.
/// Closes honesty gap "rail-search EditingBay-only / 本壳未挂载".
/// Does NOT mark I-010/I-023/真机/store/paid/XD/OS cold reopen complete.
Future<void> pumpShell(WidgetTester tester, DesktopWorkbenchSession s) async {
  const size = Size(1600, 1200);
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

DesktopWorkbenchSession seeded() {
  final s = DesktopWorkbenchSession();
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-rail-star',
        sourceHash: 'c' * 64,
        uri: 'star-roll.mp4',
        durationUs: 5000000,
      ),
      name: 'star-roll.mp4',
      type: MediaBinType.video,
      tags: const ['hero'],
    ),
  );
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-rail-moon',
        sourceHash: 'd' * 64,
        uri: 'moon-broll.mp4',
        durationUs: 4000000,
      ),
      name: 'moon-broll.mp4',
      type: MediaBinType.video,
    ),
  );
  // Distinct clip label for rail filter (default clips are A-roll/B-roll/VO).
  s.selectClip('clip-v2');
  // rename via delete+insert is heavy; use insert with unique label
  s.scrubTo(9000000);
  s.insertClip(
    assetId: 'p40-rail-star',
    label: 'star-insert',
    trackId: 'V1',
    durationUs: 1000000,
  );
  return s;
}

void main() {
  testWidgets('workbench-rail-search is mounted on DesktopWorkbenchShell', (
    tester,
  ) async {
    final s = seeded();
    addTearDown(s.dispose);
    await pumpShell(tester, s);
    expect(find.byKey(const Key('workbench-rail-search')), findsOneWidget);
    // Empty query → no results strip.
    expect(
      find.byKey(const Key('workbench-rail-search-results')),
      findsNothing,
    );
  });

  testWidgets('rail search matches media by name and filters misses', (
    tester,
  ) async {
    final s = seeded();
    addTearDown(s.dispose);
    await pumpShell(tester, s);
    await tester.enterText(
      find.byKey(const Key('workbench-rail-search')),
      'star',
    );
    await tester.pumpAndSettle();
    expect(s.railQuery, 'star');
    expect(
      find.byKey(const Key('workbench-rail-search-results')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('workbench-rail-hit-media-p40-rail-star')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('workbench-rail-hit-media-p40-rail-moon')),
      findsNothing,
    );
    expect(
      find.byKey(
        const Key('workbench-rail-hit-clip-clip-v1'),
      ), // A-roll no match
      findsNothing,
    );
    // Clip labeled star-insert matches.
    final starClip = s.clips.singleWhere((c) => c.label == 'star-insert');
    expect(
      find.byKey(Key('workbench-rail-hit-clip-${starClip.id}')),
      findsOneWidget,
    );
  });

  testWidgets('rail search empty state for nonsense query', (tester) async {
    final s = seeded();
    addTearDown(s.dispose);
    await pumpShell(tester, s);
    await tester.enterText(
      find.byKey(const Key('workbench-rail-search')),
      'zzznomatch999',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('workbench-rail-search-empty')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('workbench-rail-hit-media-p40-rail-star')),
      findsNothing,
    );
  });

  testWidgets('tapping a clip hit selects it', (tester) async {
    final s = seeded();
    addTearDown(s.dispose);
    await pumpShell(tester, s);
    await tester.enterText(
      find.byKey(const Key('workbench-rail-search')),
      'star-insert',
    );
    await tester.pumpAndSettle();
    final starClip = s.clips.singleWhere((c) => c.label == 'star-insert');
    await tester.tap(find.byKey(Key('workbench-rail-hit-clip-${starClip.id}')));
    await tester.pumpAndSettle();
    expect(s.selected.single.id, starClip.id);
  });

  testWidgets('clearing query hides results strip (session API)', (
    tester,
  ) async {
    final s = seeded();
    addTearDown(s.dispose);
    await pumpShell(tester, s);
    await tester.enterText(
      find.byKey(const Key('workbench-rail-search')),
      'moon',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('workbench-rail-hit-media-p40-rail-moon')),
      findsOneWidget,
    );
    s.setRailQuery('');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('workbench-rail-search-results')),
      findsNothing,
    );
  });

  test('session railMatching* unit contract without UI', () {
    final s = seeded();
    addTearDown(s.dispose);
    expect(s.railMatchingMedia, isEmpty);
    expect(s.railMatchingClips, isEmpty);
    s.setRailQuery('moon');
    expect(s.railMatchingMedia.single.source.assetId, 'p40-rail-moon');
    expect(s.railMatchingClips, isEmpty);
    s.setRailQuery('VO');
    expect(s.railMatchingClips.any((c) => c.id == 'clip-a1'), isTrue);
    s.setRailQuery('hero'); // tag on star media
    expect(s.railMatchingMedia.single.source.assetId, 'p40-rail-star');
  });
}
