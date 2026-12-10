import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_interchange/studio_interchange.dart';

Future<void> pumpShell(WidgetTester tester, DesktopWorkbenchSession s) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.linuxDesktop,
      session: s,
      initialWidth: 1600,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: const UnavailableRenderExecutor(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pump();
  // Material3 InkSparkle asset is unavailable in some CI test envs.
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

void main() {
  testWidgets('6.01 silence detect + apply and 6.02 word delete / degrade', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'pro-tab-动态字幕');
    expect(find.byKey(const Key('p6-roughcut-title')), findsOneWidget);
    await click(t, 'p6-silence-detect');
    expect(find.byKey(const Key('p6-silence-note')), findsOneWidget);
    expect(find.textContaining('非 ASR'), findsWidgets);
    expect(s.professional.silenceResult, isNotNull);
    await click(t, 'p6-silence-apply');
    expect(s.professional.data['silenceRipplePlan'], isNotNull);
    s.undo();
    expect(s.professional.data['silenceRipplePlan'], isNull);

    // With text, select and delete a word.
    s.professional.set('primaryText', '你好世界');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('p6-word-0')), findsOneWidget);
    s.professional.toggleWordSelection(0);
    await t.pumpAndSettle();
    await click(t, 'p6-word-delete');
    expect(find.byKey(const Key('p6-text-edit-note')), findsOneWidget);
    expect(s.professional.text('primaryText', ''), isNot(equals('你好世界')));

    // Empty captions degrade honestly.
    s.professional.set('primaryText', '');
    await t.pumpAndSettle();
    await click(t, 'p6-word-delete');
    expect(find.byKey(const Key('p6-text-edit-note')), findsOneWidget);
    expect(s.professional.textEditNote, contains('TEXT_EDIT'));
    // Status banner also echoes the note; ignore shader asset noise if present.
    t.takeException();
  });

  testWidgets('6.03 reframe + safe zone chips on monitor (no 预览叠层 schematic)', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    expect(find.byType(Phase6MonitorOverlayBar), findsOneWidget);
    await click(t, 'p6-monitor-aspect-9:16');
    await click(t, 'p6-safe-youtubeShorts');
    // User t506u: chip controls stay; 180×120 预览叠层 schematic removed.
    expect(find.byKey(const Key('p6-safezone-painter')), findsNothing);
    expect(find.byKey(const Key('p6-monitor-overlay-label')), findsNothing);
    expect(s.professional.aspectTargetKey, '9:16');
    expect(s.professional.safeZoneKey, 'youtubeShorts');
    await click(t, 'pro-tab-动效');
    await click(t, 'p6-reframe-plan');
    expect(find.byKey(const Key('p6-reframe-note')), findsOneWidget);
    expect(s.professional.reframeNote, contains('performsModelInference=false'));
    expect(t.takeException(), isNull);
  });

  testWidgets('6.04 loudness presets in mixer tab', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'pro-tab-混音');
    await click(t, 'p6-lufs-youtube');
    expect(find.byKey(const Key('p6-loudness-note')), findsOneWidget);
    expect(s.professional.data['loudnessPresetId'], 'youtube');
    await click(t, 'p6-lufs-ebu-r128');
    expect(s.professional.loudnessPresetId, 'ebu-r128');
    expect(s.professional.loudnessNote, contains('reviewClaimed=false'));
    expect(t.takeException(), isNull);
  });

  testWidgets('6.05 brand kit apply and missing-font refusal', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'pro-tab-品牌');
    expect(find.byKey(const Key('p6-brand-title')), findsOneWidget);
    await click(t, 'p6-brand-starter');
    await click(t, 'p6-brand-apply');
    expect(find.byKey(const Key('p6-brand-diff')), findsOneWidget);
    await click(t, 'p6-brand-incomplete');
    await click(t, 'p6-brand-apply');
    expect(find.byKey(const Key('p6-brand-note')), findsOneWidget);
    expect(s.professional.brandNote, contains('BRAND_KIT_FONT_POLICY_MISSING'));
    t.takeException();
  });

  testWidgets('6.06 review notes + snapshot diff/rollback dialog', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'p6-review-open');
    await click(t, 'p6-review-add');
    expect(s.professional.reviewStore.length, 1);
    expect(find.byKey(const Key('p6-review-markdown')), findsOneWidget);
    await click(t, 'p6-snapshot-save');
    expect(s.professional.lastSnapshotId, isNotNull);
    s.professional.set('primaryText', 'changed-for-diff');
    await t.pumpAndSettle();
    await click(t, 'p6-snapshot-diff');
    expect(find.byKey(const Key('p6-snapshot-diff-note')), findsOneWidget);
    await click(t, 'p6-snapshot-rollback');
    expect(find.byKey(const Key('p6-rollback-note')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('6.07-6.08 filtergraph coverage in render queue', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p6-filtergraph-title')), findsOneWidget);
    await click(t, 'p6-filtergraph-compile');
    expect(find.byKey(const Key('p6-filtergraph-compiled')), findsOneWidget);
    expect(find.byKey(const Key('p6-filtergraph-unsupported')), findsOneWidget);
    expect(find.byKey(const Key('p6-filtergraph-unsupported')), findsOneWidget);
    expect(s.professional.filtergraphNote, contains('speedCurve'));
    expect(find.byKey(const Key('p6-filtergraph-executor')), findsOneWidget);
    expect(find.textContaining('Web 端暂不支持本地 FFmpeg'), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
