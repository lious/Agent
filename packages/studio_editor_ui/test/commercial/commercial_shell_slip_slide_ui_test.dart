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

/// ADR 0588 — commercial shell Key(slip)/Key(slide) UI with undo/redo.
/// Closes shell_gap_slip_slide_buttons. Does NOT mark launch acceptance.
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

Future<void> click(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  await t.ensureVisible(finder);
  await t.tap(finder);
  await t.pumpAndSettle();
}

/// Three abutting V1 clips for slide; mid has nonzero sourceIn for slip asserts.
void seedAdjacentTriple(DesktopWorkbenchSession s) {
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-slip',
        sourceHash: 'b' * 64,
        uri: 'slip.mp4',
        durationUs: 12000000,
      ),
      name: 'slip.mp4',
      type: MediaBinType.video,
    ),
  );
  // Replace default sparse demo with contiguous A|B|C.
  s.selectAll();
  s.deleteSelected();
  s.scrubTo(0);
  s.insertClip(
    assetId: 'p40-slip',
    label: 'A',
    trackId: 'V1',
    durationUs: 2000000,
  );
  s.scrubTo(2000000);
  s.insertClip(
    assetId: 'p40-slip',
    label: 'B',
    trackId: 'V1',
    durationUs: 2000000,
  );
  s.scrubTo(4000000);
  s.insertClip(
    assetId: 'p40-slip',
    label: 'C',
    trackId: 'V1',
    durationUs: 2000000,
  );
  // Give mid a source offset so slip is observable vs zero.
  final mid = s.clips.firstWhere((c) => c.label == 'B');
  s.selectClip(mid.id);
  s.slipSelected(sourceDeltaUs: 500000);
  // Clear undo so UI cases start clean after seed setup.
  while (s.canUndo) {
    s.undo();
  }
  // Re-apply seed without undo history: rebuild fresh session instead in tests.
}

DesktopWorkbenchSession freshTriple() {
  final s = DesktopWorkbenchSession();
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-slip',
        sourceHash: 'b' * 64,
        uri: 'slip.mp4',
        durationUs: 12000000,
      ),
      name: 'slip.mp4',
      type: MediaBinType.video,
    ),
  );
  // Wipe demo clips without leaving undo stack pollution for asserts.
  s.clearSelection();
  for (final id in s.clips.map((c) => c.id).toList()) {
    s.selectClip(id);
  }
  s.deleteSelected();
  // drain undo of delete+insert noise by creating via commit-free path:
  // insert three abutting clips then clear undo by restoring JSON snapshot.
  s.scrubTo(0);
  s.insertClip(assetId: 'p40-slip', label: 'A', trackId: 'V1', durationUs: 2000000);
  s.scrubTo(2000000);
  s.insertClip(assetId: 'p40-slip', label: 'B', trackId: 'V1', durationUs: 2000000);
  s.scrubTo(4000000);
  s.insertClip(assetId: 'p40-slip', label: 'C', trackId: 'V1', durationUs: 2000000);
  final json = s.toProjectJson();
  final clean = DesktopWorkbenchSession();
  clean.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-slip',
        sourceHash: 'b' * 64,
        uri: 'slip.mp4',
        durationUs: 12000000,
      ),
      name: 'slip.mp4',
      type: MediaBinType.video,
    ),
  );
  expect(clean.restoreProjectJson(json), isTrue);
  // restore clears undo; mid source starts at 0 until we bump for slip visibility
  final mid = clean.clips.firstWhere((c) => c.label == 'B');
  // Direct source bump via slip then restore again so first UI slip is measurable
  // from a known baseline without leftover redo.
  clean.selectClip(mid.id);
  clean.slipSelected(sourceDeltaUs: 200000);
  final json2 = clean.toProjectJson();
  final ready = DesktopWorkbenchSession();
  ready.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'p40-slip',
        sourceHash: 'b' * 64,
        uri: 'slip.mp4',
        durationUs: 12000000,
      ),
      name: 'slip.mp4',
      type: MediaBinType.video,
    ),
  );
  expect(ready.restoreProjectJson(json2), isTrue);
  return ready;
}

void main() {
  testWidgets('shell exposes Key(slip) and Key(slide)', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    expect(find.byKey(const Key('slip')), findsOneWidget);
    expect(find.byKey(const Key('slide')), findsOneWidget);
  });

  testWidgets('UI slip mid clip + undo/redo keeps timeline, moves source', (
    t,
  ) async {
    final s = freshTriple();
    addTearDown(s.dispose);
    final mid = s.clips.firstWhere((c) => c.label == 'B');
    s.selectClip(mid.id);
    final beforeStart = mid.startUs;
    final beforeDur = mid.durationUs;
    final beforeSrc = mid.sourceInUs;
    await pumpShell(t, s);
    await click(t, 'slip');
    final after = s.clips.firstWhere((c) => c.id == mid.id);
    expect(after.startUs, beforeStart);
    expect(after.durationUs, beforeDur);
    expect(after.sourceInUs, beforeSrc + 100000);
    expect(s.canUndo, isTrue);
    await click(t, 'workbench-undo');
    expect(s.clips.firstWhere((c) => c.id == mid.id).sourceInUs, beforeSrc);
    await click(t, 'workbench-redo');
    expect(
      s.clips.firstWhere((c) => c.id == mid.id).sourceInUs,
      beforeSrc + 100000,
    );
  });

  testWidgets('UI slide mid clip + undo/redo conserves neighbors', (t) async {
    final s = freshTriple();
    addTearDown(s.dispose);
    final mid = s.clips.firstWhere((c) => c.label == 'B');
    final left = s.clips.firstWhere((c) => c.label == 'A');
    final right = s.clips.firstWhere((c) => c.label == 'C');
    expect(left.endUs, mid.startUs);
    expect(mid.endUs, right.startUs);
    s.selectClip(mid.id);
    final midStart = mid.startUs;
    final midDur = mid.durationUs;
    final midSrc = mid.sourceInUs;
    final leftDur = left.durationUs;
    final rightDur = right.durationUs;
    final rightStart = right.startUs;
    await pumpShell(t, s);
    await click(t, 'slide');
    final mid2 = s.clips.firstWhere((c) => c.id == mid.id);
    final left2 = s.clips.firstWhere((c) => c.id == left.id);
    final right2 = s.clips.firstWhere((c) => c.id == right.id);
    expect(mid2.durationUs, midDur);
    expect(mid2.sourceInUs, midSrc);
    expect(mid2.startUs, midStart + 100000);
    expect(left2.durationUs, leftDur + 100000);
    expect(right2.startUs, rightStart + 100000);
    expect(right2.durationUs, rightDur - 100000);
    expect(left2.endUs, mid2.startUs);
    expect(mid2.endUs, right2.startUs);
    await click(t, 'workbench-undo');
    expect(s.clips.firstWhere((c) => c.id == mid.id).startUs, midStart);
    expect(s.clips.firstWhere((c) => c.id == left.id).durationUs, leftDur);
    await click(t, 'workbench-redo');
    expect(s.clips.firstWhere((c) => c.id == mid.id).startUs, midStart + 100000);
  });

  test('session slip refuses negative source', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    final before = s.clips.firstWhere((c) => c.id == 'clip-v1').sourceInUs;
    s.slipSelected(sourceDeltaUs: -1);
    expect(s.clips.firstWhere((c) => c.id == 'clip-v1').sourceInUs, before);
    expect(s.canUndo, isFalse);
  });

  test('session slide refuses non-adjacent demo clips', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    // clip-v1 and clip-v2 have a gap — not adjacent.
    s.selectClip('clip-v2');
    final before = s.clips.firstWhere((c) => c.id == 'clip-v2').startUs;
    s.slideSelected();
    expect(s.clips.firstWhere((c) => c.id == 'clip-v2').startUs, before);
    expect(s.editMessage, contains('左右相邻'));
  });

  test('session slide refuses gapped neighbors', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    // Force three V1 clips with a gap around mid: A 0-1s, B 2-3s, C 3-4s.
    s.selectAll();
    s.deleteSelected();
    s.scrubTo(0);
    s.insertClip(label: 'A', trackId: 'V1', durationUs: 1000000);
    s.scrubTo(2000000);
    s.insertClip(label: 'B', trackId: 'V1', durationUs: 1000000);
    s.scrubTo(3000000);
    s.insertClip(label: 'C', trackId: 'V1', durationUs: 1000000);
    final mid = s.clips.firstWhere((c) => c.label == 'B');
    s.selectClip(mid.id);
    final before = mid.startUs;
    s.slideSelected();
    expect(s.clips.firstWhere((c) => c.id == mid.id).startUs, before);
    expect(s.editMessage, contains('紧邻'));
  });
}

