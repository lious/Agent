import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/live_transition_preview.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';

Widget _wrap(Widget child, {double? width}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: width == null ? child : SizedBox(width: width, child: child),
      ),
    ),
  );
}

void main() {
  group('Slice M32: LiveTransitionPreviewControls dark bay upgrade', () {
    testWidgets(
      'T1: renders EditingBayTokens surface, kind/playback cards, legacy keys & liveRegion honesty badge',
      (tester) async {
        final c = StudioWorkbenchController();
        addTearDown(c.dispose);
        await tester.pumpWidget(
          _wrap(
            AnimatedBuilder(
              animation: c,
              builder: (_, _) => LiveTransitionPreviewControls(controller: c),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final panel = tester.widget<Material>(
          find.byKey(const Key('live-transition-controls-panel')),
        );
        expect(panel.color, const Color(EditingBayTokens.surface));

        final kindCard = tester.widget<Material>(
          find.byKey(const Key('live-transition-kind-card')),
        );
        expect(kindCard.color, const Color(EditingBayTokens.surfaceRaised));

        final playbackCard = tester.widget<Material>(
          find.byKey(const Key('live-transition-playback-card')),
        );
        expect(playbackCard.color, const Color(EditingBayTokens.surfaceRaised));

        expect(find.byKey(const Key('live-transition-kind-dissolve')), findsOneWidget);
        expect(find.byKey(const Key('live-transition-kind-incomingLuma')), findsOneWidget);
        expect(find.byKey(const Key('live-transition-progress-label')), findsOneWidget);
        expect(find.byKey(const Key('live-transition-progress')), findsOneWidget);
        expect(find.byKey(const Key('live-transition-play')), findsOneWidget);
        expect(find.byKey(const Key('live-transition-reset')), findsOneWidget);
        expect(find.byKey(const Key('live-transition-luma-card')), findsNothing);

        final honesty = find.byKey(const Key('live-transition-honesty-badge'));
        expect(honesty, findsOneWidget);
        final semantics = tester.widget<Semantics>(
          find.ancestor(of: honesty, matching: find.byType(Semantics)).first,
        );
        expect(semantics.properties.liveRegion, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: switching to incomingLuma reveals luma card and updates controller without dialogs',
      (tester) async {
        final c = StudioWorkbenchController();
        addTearDown(c.dispose);
        await tester.pumpWidget(
          _wrap(
            AnimatedBuilder(
              animation: c,
              builder: (_, _) => LiveTransitionPreviewControls(controller: c),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('live-transition-kind-incomingLuma')),
        );
        await tester.pumpAndSettle();

        expect(c.effectiveTransitionKind, AdmittedTransitionKind.incomingLuma);
        final lumaCard = tester.widget<Material>(
          find.byKey(const Key('live-transition-luma-card')),
        );
        expect(lumaCard.color, const Color(EditingBayTokens.surfaceRaised));
        expect(find.byKey(const Key('live-transition-softness')), findsOneWidget);
        expect(find.byKey(const Key('live-transition-softness-label')), findsOneWidget);
        expect(find.byKey(const Key('live-transition-invert')), findsOneWidget);

        tester
            .widget<Slider>(find.byKey(const Key('live-transition-softness')))
            .onChanged!(0.25);
        await tester.pump();
        expect(c.lumaSoftness, closeTo(0.25, 0.001));

        await tester.tap(find.byKey(const Key('live-transition-invert')));
        await tester.pump();
        expect(c.lumaInvert, isTrue);

        tester
            .widget<Slider>(find.byKey(const Key('live-transition-progress')))
            .onChanged!(0.6);
        await tester.pump();
        expect(c.effectiveTransitionProgress, closeTo(0.6, 0.001));

        await tester.tap(find.byKey(const Key('live-transition-play')));
        await tester.pump();
        expect(c.transitionPreviewPlaying, isTrue);

        await tester.tap(find.byKey(const Key('live-transition-reset')));
        await tester.pump();
        expect(c.transitionPreviewPlaying, isFalse);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: LiveTransitionPreviewCanvas mounts cleanly for dissolve and incomingLuma',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            const SizedBox(
              width: 192,
              height: 108,
              child: LiveTransitionPreviewCanvas(
                technique: 'dissolve',
                progress: 0.5,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('live-transition-preview-canvas')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _wrap(
            const SizedBox(
              width: 192,
              height: 108,
              child: LiveTransitionPreviewCanvas(
                technique: 'incomingLuma',
                progress: 0.4,
                softness: 0.15,
                invert: true,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('live-transition-preview-canvas')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48dp touch targets across 240dp, 390x844, 844x390 & 1280x800',
      (tester) async {
        final viewports = <(Size, double?)>[
          (const Size(1280, 800), 240),
          (const Size(390, 844), null),
          (const Size(844, 390), null),
          (const Size(1280, 800), null),
        ];
        for (final (size, panelWidth) in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final c = StudioWorkbenchController()
            ..setPreviewTransitionKind(AdmittedTransitionKind.incomingLuma);
          addTearDown(c.dispose);
          await tester.pumpWidget(
            _wrap(
              AnimatedBuilder(
                animation: c,
                builder: (_, _) => LiveTransitionPreviewControls(controller: c),
              ),
              width: panelWidth,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in const <Key>[
            Key('live-transition-kind-dissolve'),
            Key('live-transition-kind-incomingLuma'),
            Key('live-transition-progress'),
            Key('live-transition-play'),
            Key('live-transition-reset'),
            Key('live-transition-softness'),
            Key('live-transition-invert'),
          ]) {
            final rect = tester.getSize(find.byKey(key));
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height ${rect.height} < 48dp on $size ($panelWidth)',
            );
          }
        }
      },
    );

    test(
      'T5: static Web-safe & UI redline guard on lib/live_transition_preview.dart',
      () {
        final raw = File('lib/live_transition_preview.dart').readAsStringSync();
        const forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ];
        for (final token in forbidden) {
          expect(
            raw.contains(token),
            isFalse,
            reason: 'Forbidden token found: $token',
          );
        }
        expect(raw.contains('EditingBayTokens.'), isTrue);
      },
    );
  });
}
