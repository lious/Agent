import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/phase7_model_runtime_settings.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Widget _wrap(Widget child, {Size size = const Size(1280, 800)}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      backgroundColor: const Color(EditingBayTokens.canvas),
      body: SizedBox(
        width: size.width,
        height: size.height,
        child: SingleChildScrollView(child: child),
      ),
    ),
  );
}

void main() {
  final desktopProfile =
      StudioPlatformUxProfile.forKind(StudioPlatformUxKind.linuxDesktop);
  final webProfile =
      StudioPlatformUxProfile.forKind(StudioPlatformUxKind.webDesktop);

  group('Slice M34: Phase7ModelRuntimeSettingsCard dark bay & touch upgrade', () {
    testWidgets(
      'T1: uses EditingBayTokens surface/4 section cards, preserves all 12 legacy Keys & liveRegion honesty badge',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrap(Phase7ModelRuntimeSettingsCard(profile: desktopProfile)),
        );

        final rootMaterial = tester.widget<Material>(
          find.byKey(const Key('p7-model-runtime-settings')),
        );
        expect(rootMaterial.color, const Color(EditingBayTokens.surface));
        expect(rootMaterial.clipBehavior, Clip.antiAlias);

        for (final keyName in const <String>[
          'p7-model-runtime-settings',
          'p7-model-runtime-title',
          'p7-model-runtime-platform',
          'p7-model-runtime-simulate-peer',
          'p7-model-runtime-asr',
          'p7-model-runtime-vision',
          'p7-model-runtime-lru',
          'p8-model-download-plan',
          'p8-model-offload-lease',
          'p9-handoff-simulate-peer',
          'p9-handoff-refresh',
          'p9-handoff-status',
          'p7-model-runtime-honesty-badge',
          'p7-model-runtime-platform-card',
          'p7-model-runtime-routing-card',
          'p7-model-runtime-cache-card',
          'p7-model-runtime-handoff-card',
        ]) {
          expect(find.byKey(Key(keyName)), findsOneWidget, reason: keyName);
        }

        final honestyBadge = find.byKey(
          const Key('p7-model-runtime-honesty-badge'),
        );
        final semantics = tester.getSemantics(honestyBadge);
        expect(semantics.flagsCollection.isLiveRegion, isTrue);
        expect(
          find.descendant(
            of: honestyBadge,
            matching: find.textContaining('不下载权重'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: peer simulation switch, handoff chip and refresh update inline with zero dialogs',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrap(Phase7ModelRuntimeSettingsCard(profile: webProfile)),
        );

        expect(find.textContaining('无在线桌面同伴'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('p7-model-runtime-simulate-peer')),
        );
        await tester.tap(
          find.byKey(const Key('p7-model-runtime-simulate-peer')),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('peer.linux.demo:alive'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('p9-handoff-simulate-peer')),
        );
        await tester.tap(find.byKey(const Key('p9-handoff-simulate-peer')));
        await tester.pumpAndSettle();

        expect(find.text('模拟在线同伴：开'), findsOneWidget);
        expect(find.textContaining('跨端断点接力：'), findsOneWidget);

        await tester.tap(find.byKey(const Key('p9-handoff-refresh')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(SimpleDialog), findsNothing);
      },
    );

    testWidgets(
      'T3: zero RenderFlex overflow across 240dp narrow inspector, 390x844, 844x390 and 1280x800',
      (WidgetTester tester) async {
        for (final size in const <Size>[
          Size(240, 800),
          Size(390, 844),
          Size(844, 390),
          Size(1280, 800),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrap(
              Phase7ModelRuntimeSettingsCard(profile: desktopProfile),
              size: size,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'size=$size');
        }
      },
    );

    testWidgets(
      'T4: all interactive controls meet >=48dp touch target height',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrap(Phase7ModelRuntimeSettingsCard(profile: desktopProfile)),
        );
        await tester.pumpAndSettle();

        for (final key in const <Key>[
          Key('p7-model-runtime-simulate-peer'),
          Key('p9-handoff-simulate-peer'),
          Key('p9-handoff-refresh'),
        ]) {
          final box = tester.getSize(find.byKey(key));
          expect(
            box.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height=${box.height}',
          );
          expect(
            box.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width=${box.width}',
          );
        }
      },
    );

    test('T5: static Web-safe, EditingBayTokens and zero-dialog/clock redline guard', () {
      final src = File('lib/phase7_model_runtime_settings.dart').readAsStringSync();
      expect(src, contains('workbench_editing_bay_theme.dart'));
      expect(src, contains('EditingBayPalette.of(context)'));
      expect(src, contains('palette.surface'));
      expect(src, contains('palette.surfaceRaised'));
      expect(src, contains('EditingBayTokens.cardRadius'));
      expect(src, contains('EditingBayTokens.minTouch'));
      expect(src, contains('liveRegion: true'));
      for (final forbidden in const <String>[
        'package:flutter/material.dart',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(src.contains(forbidden), isFalse, reason: 'forbidden: $forbidden');
      }
    });
  });
}
