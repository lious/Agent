import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/motion_fx_inspector_panel.dart';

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
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'default shell mounts real professional modes and constraint-safe actions',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);
      for (final mode in ProfessionalEditMode.values) {
        await click(t, 'pro-mode-${mode.name}');
        expect(s.professional.mode, mode);
      }
      await click(t, 'pro-step');
      expect(s.editMessage, isNotNull);
      await click(t, 'pro-detach');
      expect(s.editMessage, contains('约束'));
      expect(find.byType(ProfessionalEditingToolbar), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'motion tab mounts existing curve editor and selected clip configuration',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);
      await click(t, 'pro-tab-动效');
      expect(find.byType(MotionFxInspectorPanel), findsOneWidget);
      expect(find.byKey(const Key('pro-selected-clip')), findsOneWidget);
      final reverse = find.byKey(const Key('closed-legacy-reverse-disabled'));
      final freeze = find.byKey(const Key('closed-legacy-freeze-disabled'));
      await t.ensureVisible(reverse);
      expect(t.widget<SwitchListTile>(reverse).onChanged, isNull);
      expect(t.widget<SwitchListTile>(reverse).value, isFalse);
      expect(t.widget<SwitchListTile>(freeze).onChanged, isNull);
      expect(t.widget<SwitchListTile>(freeze).value, isFalse);
      await t.tap(reverse);
      await t.tap(freeze);
      await t.pumpAndSettle();
      expect(s.professional.ramp.reverse, isFalse);
      expect(s.professional.ramp.freezes, isEmpty);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('color tab renders all four actual pixel-driven scope painters', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professional.pixels[s.professional.clipId] = ProfessionalPixels(
      2,
      1,
      Uint8List.fromList([255, 0, 0, 255, 0, 255, 0, 255]),
    );
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    for (final kind in ['Waveform', 'Parade', 'Vectorscope', 'Histogram']) {
      s.professional.set('scope', kind);
      await t.pumpAndSettle();
      final paint = t.widget<CustomPaint>(
        find.byKey(const Key('pro-video-scopes')),
      );
      expect((paint.painter! as ProfessionalScopesPainter).kind, kind);
      expect(
        (paint.painter! as ProfessionalScopesPainter).scopes.pixelCount,
        2,
      );
      await t.ensureVisible(find.byKey(const Key('pro-video-scopes')));
      await t.pump();
      expect(t.takeException(), isNull);
    }
  });
  testWidgets('missing decoded pixels and PCM are explicit in mounted tabs', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('pro-no-pixels')), findsOneWidget);
    await click(t, 'pro-tab-混音');
    await click(t, 'pro-detect-beats');
    expect(s.editMessage, contains('未生成 PCM'));
    expect(s.markers, isEmpty);
    await click(t, 'pro-mix-evaluate');
    expect(s.editMessage, contains('未生成 PCM'));
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'bilingual captions mount manual word timing and safe format preview',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.set('primaryText', '你好');
      s.professional.set('secondaryText', 'Hello');
      await pumpShell(t, s);
      await click(t, 'pro-tab-动态字幕');
      expect(find.byKey(const Key('pro-caption-state')), findsOneWidget);
      expect(find.byKey(const Key('pro-caption-secondary')), findsOneWidget);
      await click(t, 'pro-caption-export-srt');
      expect(find.textContaining('你好'), findsWidgets);
      await t.tap(find.byType(ModalBarrier).last, warnIfMissed: false);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('OTIO roundtrip modal lists actual import result', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'pro-interchange');
    await click(t, 'pro-interchange-roundtrip');
    expect(
      t.widget<Text>(find.byKey(const Key('pro-interchange-result'))).data,
      contains('导入预览：'),
    );
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'queue dialog enqueues presets and cancels without fake completion',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);
      await click(t, 'pro-render-queue');
      await t.tap(find.textContaining('入队').first);
      await t.pumpAndSettle();
      expect(s.professional.queue.jobs, hasLength(1));
      await t.ensureVisible(find.text('暂停'));
      await t.tap(find.text('暂停'));
      await t.pumpAndSettle();
      expect(s.professional.queue.jobs.single.status.name, 'paused');
      await t.tap(find.text('恢复'));
      await t.pumpAndSettle();
      await t.tap(find.text('开始'));
      await t.pumpAndSettle();
      expect(s.professional.queue.jobs.single.status.name, 'failed');
      await t.tap(find.text('重试'));
      await t.pumpAndSettle();
      await t.tap(find.text('取消'));
      await t.pumpAndSettle();
      expect(s.professional.queue.jobs.single.status.name, 'cancelled');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('settings exposes four platform-aware keymap presets', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'workbench-settings');
    await click(t, 'pro-keymap-settings');
    final labels = {
      'defaultStudio': 'Studio 默认',
      'jianyingStyle': '剪映风格',
      'premiereStyle': 'Premiere',
      'resolveStyle': 'DaVinci Resolve',
    };
    for (final entry in labels.entries) {
      await click(t, 'pro-keymap-presets');
      await t.tap(find.text(entry.value).last);
      await t.pumpAndSettle();
      expect(s.professional.data['keymap'], entry.key);
      expect(find.byKey(const Key('pro-keymap-conflicts')), findsOneWidget);
    }
    expect(find.textContaining('Ctrl'), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
