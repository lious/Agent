import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _inspectorHarness(DesktopWorkbenchSession session) {
  return MaterialApp(
    home: Scaffold(
      body: AnimatedBuilder(
        animation: session,
        builder: (context, _) => ProfessionalInspector(
          controller: session.professional,
          tab: '调色',
        ),
      ),
    ),
  );
}

Uint8List _referenceScalarGrade(
  Uint8List rgba, {
  required double lift,
  required double gamma,
  required double gain,
}) {
  final wheels = color.ColorWheelsNode(
    lift: color.Rgb(lift, lift, lift),
    gamma: color.Rgb(gamma, gamma, gamma),
    gain: color.Rgb(gain, gain, gain),
  );
  final out = Uint8List.fromList(rgba);
  for (var i = 0; i < out.length; i += 4) {
    final rgb = wheels.evaluate(
      color.Rgb(out[i] / 255, out[i + 1] / 255, out[i + 2] / 255),
    );
    out[i] = (rgb.r.clamp(0, 1) * 255).round();
    out[i + 1] = (rgb.g.clamp(0, 1) * 255).round();
    out[i + 2] = (rgb.b.clamp(0, 1) * 255).round();
  }
  return out;
}

void main() {
  test('T1: zero channel offsets match scalar path byte-for-byte and legacy read does not backfill keys', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    final src = Uint8List.fromList([
      40, 120, 210, 255,
      180, 90, 30, 255,
      0, 255, 128, 255,
      64, 64, 64, 255,
    ]);
    c.pixels[c.clipId] = ProfessionalPixels(2, 2, src);

    // Legacy project only has scalar lift/gamma/gain.
    c.set('lift', 0.08);
    c.set('gamma', 1.25);
    c.set('gain', 0.92);

    final graded = c.gradedPixels!;
    final expected = _referenceScalarGrade(
      src,
      lift: 0.08,
      gamma: 1.25,
      gain: 0.92,
    );
    expect(graded.rgba, orderedEquals(expected));

    // Legacy read must not backfill new channel keys.
    for (final key in [
      'liftR', 'liftG', 'liftB',
      'gammaR', 'gammaG', 'gammaB',
      'gainR', 'gainG', 'gainB',
    ]) {
      expect(c.config.containsKey(key), isFalse);
    }
  });

  test('T2: changing a single channel offset leaves the other two channels unchanged', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    final src = Uint8List.fromList([100, 120, 140, 255]);
    c.pixels[c.clipId] = ProfessionalPixels(1, 1, src);

    final before = Uint8List.fromList(c.gradedPixels!.rgba);
    c.set('liftR', 0.12);
    final after = c.gradedPixels!.rgba;

    expect(after[0], isNot(before[0]));
    expect(after[1], equals(before[1]));
    expect(after[2], equals(before[2]));
    expect(after[3], equals(before[3]));
  });

  testWidgets('T3: master slider preserves channel differences, clamps only final value, and recovers after backing off', (t) async {
    await t.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));

    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;

    c.setMany({'lift': 0.0, 'liftR': 0.10, 'liftG': -0.05, 'liftB': 0.02});

    await t.pumpWidget(_inspectorHarness(s));
    await t.pumpAndSettle();

    // Master slider displays master value, not a channel final value.
    expect(find.text('Lift 0.00'), findsOneWidget);

    // Push master to 0.15 -> liftR raw = 0.25 (clamped to 0.20), G = 0.10, B = 0.17.
    c.set('lift', 0.15);
    await t.pumpAndSettle();

    expect(find.text('Lift 0.15'), findsOneWidget);
    expect(c.colorWheelChannelFinal('lift', 'R'), closeTo(0.20, 1e-9));
    expect(c.colorWheelChannelFinal('lift', 'G'), closeTo(0.10, 1e-9));
    expect(c.colorWheelChannelFinal('lift', 'B'), closeTo(0.17, 1e-9));
    expect(c.isColorWheelChannelClamped('lift', 'R'), isTrue);
    expect(c.isColorWheelChannelClamped('lift', 'G'), isFalse);
    expect(find.byKey(const Key('pro-color-clamped-lift-R')), findsOneWidget);
    expect(find.byKey(const Key('pro-color-clamped-lift-G')), findsNothing);

    // Stored offset remains pre-clamp value (0.10).
    expect(c.colorWheelChannelOffset('lift', 'R'), closeTo(0.10, 1e-9));

    // Move master back to 0.05 -> original differences recover (0.15, 0.00, 0.07).
    c.set('lift', 0.05);
    await t.pumpAndSettle();

    expect(c.colorWheelChannelFinal('lift', 'R'), closeTo(0.15, 1e-9));
    expect(c.colorWheelChannelFinal('lift', 'G'), closeTo(0.00, 1e-9));
    expect(c.colorWheelChannelFinal('lift', 'B'), closeTo(0.07, 1e-9));
    expect(c.colorWheelChannelFinal('lift', 'R') - c.colorWheelChannelFinal('lift', 'G'), closeTo(0.15, 1e-9));
    expect(c.colorWheelChannelOffset('lift', 'R'), closeTo(0.10, 1e-9));
    expect(find.byKey(const Key('pro-color-clamped-lift-R')), findsNothing);
  });

  test('T4: changing channel offsets does not modify lift/gamma/gain or adjustment layer exposure stops', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;

    c.set('adjustment', true);
    c.set('lift', 0.07);
    c.set('gamma', 1.10);
    c.set('gain', 1.20);

    c.setColorWheelOffsets('lift', r: 0.10, g: -0.05, b: -0.05);
    c.setColorWheelOffsets('gamma', r: 0.20, g: -0.10, b: -0.10);
    c.setColorWheelOffsets('gain', r: 0.15, g: -0.08, b: -0.07);

    expect(c.number('lift', 0), closeTo(0.07, 1e-9));
    expect(c.number('gamma', 1), closeTo(1.10, 1e-9));
    expect(c.number('gain', 1), closeTo(1.20, 1e-9));
    expect(c.adjustments.single.effects.single.parameters['stops'], closeTo(0.07, 1e-9));
  });

  test('ColorWheelGroupSpec math: center is zero, unit-vector projection, and dot restoration roundtrip', () {
    // Center point yields 0 offsets.
    final center = ColorWheelGroupSpec.lift.offsetsFromWheelVector(0, 0);
    expect(center.r, 0.0);
    expect(center.g, 0.0);
    expect(center.b, 0.0);

    // Drag straight up (90°, R direction) at half radius rho=0.5.
    final up = ColorWheelGroupSpec.lift.offsetsFromWheelVector(0, 0.5);
    expect(up.r, closeTo(0.5 * 0.2 * 1.0, 1e-9));
    expect(up.g, closeTo(0.5 * 0.2 * -0.5, 1e-9));
    expect(up.b, closeTo(0.5 * 0.2 * -0.5, 1e-9));

    // Roundtrip restoration recovers (0, 0.5).
    final restored = ColorWheelGroupSpec.lift.wheelVectorFromOffsets(
      r: up.r,
      g: up.g,
      b: up.b,
    );
    expect(restored.x, closeTo(0.0, 1e-9));
    expect(restored.y, closeTo(0.5, 1e-9));

    // Outside circle clamps rho to 1.0.
    final outside = ColorWheelGroupSpec.gamma.offsetsFromWheelVector(3.0, 4.0);
    final unitX = 3.0 / 5.0;
    final unitY = 4.0 / 5.0;
    expect(outside.r, closeTo(0.4 * (unitX * 0.0 + unitY * 1.0), 1e-9));
    expect(
      outside.g,
      closeTo(0.4 * (unitX * (-math.sqrt(3) / 2) + unitY * -0.5), 1e-9),
    );
    expect(
      outside.b,
      closeTo(0.4 * (unitX * (math.sqrt(3) / 2) + unitY * -0.5), 1e-9),
    );

    // Restoring oversized independent offsets clamps only drawn vector length to 1.
    final clampedDot = ColorWheelGroupSpec.lift.wheelVectorFromOffsets(
      r: 0.4,
      g: -0.4,
      b: -0.4,
    );
    final dotLen = math.sqrt(clampedDot.x * clampedDot.x + clampedDot.y * clampedDot.y);
    expect(dotLen, closeTo(1.0, 1e-9));
  });

  testWidgets('T5: wheel drag, numeric input (non-default master, clamp, empty/invalid), and keyboard arrows with exact undo steps', (t) async {
    await t.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));

    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    c.pixels[c.clipId] = ProfessionalPixels(
      1,
      1,
      Uint8List.fromList([128, 128, 128, 255]),
    );

    await t.pumpWidget(_inspectorHarness(s));
    await t.pumpAndSettle();

    // 1. Wheel drag produces exactly 1 undo step and restores on undo.
    final wheel = find.byKey(const Key('pro-color-wheel-lift'));
    expect(wheel, findsOneWidget);
    await t.ensureVisible(wheel);
    await t.pumpAndSettle();

    final depthBeforeDrag = s.undoDepth;
    await t.drag(wheel, const Offset(0, -25));
    await t.pumpAndSettle();

    expect(s.undoDepth, depthBeforeDrag + 1);
    expect(c.colorWheelChannelOffset('lift', 'R'), greaterThan(0));
    expect(c.colorWheelChannelOffset('lift', 'G'), lessThan(0));
    expect(c.colorWheelChannelOffset('lift', 'B'), lessThan(0));

    s.undo();
    await t.pumpAndSettle();
    expect(c.colorWheelChannelOffset('lift', 'R'), closeTo(0, 1e-9));
    expect(c.colorWheelChannelOffset('lift', 'G'), closeTo(0, 1e-9));
    expect(c.colorWheelChannelOffset('lift', 'B'), closeTo(0, 1e-9));

    // 2. Non-default master + numeric input converts final value to offset = clamped - master in 1 undo step.
    c.set('lift', 0.05);
    await t.pumpAndSettle();

    final rField = find.byKey(const Key('pro-color-channel-lift-R'));
    await t.ensureVisible(rField);
    await t.tap(rField);
    await t.pumpAndSettle();

    final depthBeforeNum = s.undoDepth;
    await t.enterText(rField, '0.15');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();

    expect(s.undoDepth, depthBeforeNum + 1);
    expect(c.colorWheelChannelOffset('lift', 'R'), closeTo(0.10, 1e-9));
    expect(c.colorWheelChannelFinal('lift', 'R'), closeTo(0.15, 1e-9));

    // Verify graded pixel matches final value 0.15 for R, 0.05 for G and B.
    final expectedNode = const color.ColorWheelsNode(
      lift: color.Rgb(0.15, 0.05, 0.05),
      gamma: color.Rgb(1, 1, 1),
      gain: color.Rgb(1, 1, 1),
    );
    final expectedRgb = expectedNode.evaluate(
      const color.Rgb(128 / 255, 128 / 255, 128 / 255),
    );
    final actualRgba = c.gradedPixels!.rgba;
    expect(actualRgba[0], (expectedRgb.r.clamp(0, 1) * 255).round());
    expect(actualRgba[1], (expectedRgb.g.clamp(0, 1) * 255).round());
    expect(actualRgba[2], (expectedRgb.b.clamp(0, 1) * 255).round());

    // 3. Out-of-range numeric input clamps and shows '已夹取'.
    await t.tap(rField);
    await t.enterText(rField, '0.50');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(c.colorWheelChannelFinal('lift', 'R'), closeTo(0.20, 1e-9));
    expect(c.colorWheelChannelOffset('lift', 'R'), closeTo(0.15, 1e-9));
    expect(find.byKey(const Key('pro-color-clamped-lift-R')), findsOneWidget);

    // 4. Empty and non-numeric inputs do not write and keep original value.
    final depthBeforeInvalid = s.undoDepth;
    await t.tap(rField);
    await t.enterText(rField, '');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(s.undoDepth, depthBeforeInvalid);
    expect(c.colorWheelChannelFinal('lift', 'R'), closeTo(0.20, 1e-9));

    await t.tap(rField);
    await t.enterText(rField, 'abc');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(s.undoDepth, depthBeforeInvalid);
    expect(c.colorWheelChannelFinal('lift', 'R'), closeTo(0.20, 1e-9));

    // 5. Focus-loss commit (unfocus) writes once as 1 undo step.
    final gField = find.byKey(const Key('pro-color-channel-lift-G'));
    await t.tap(gField);
    await t.pumpAndSettle();
    final depthBeforeBlur = s.undoDepth;
    await t.enterText(gField, '0.11');
    // Unfocus by tapping another field.
    await t.tap(rField);
    await t.pumpAndSettle();
    expect(s.undoDepth, depthBeforeBlur + 1);
    expect(c.colorWheelChannelOffset('lift', 'G'), closeTo(0.06, 1e-9));

    // 6. Keyboard arrow keys adjust by step 0.01 and each press is 1 undo step.
    await t.tap(gField);
    await t.pumpAndSettle();
    final depthBeforeKey = s.undoDepth;
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.pumpAndSettle();
    expect(s.undoDepth, depthBeforeKey + 1);
    expect(c.colorWheelChannelFinal('lift', 'G'), closeTo(0.12, 1e-9));
    expect(c.colorWheelChannelOffset('lift', 'G'), closeTo(0.07, 1e-9));

    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pumpAndSettle();
    expect(s.undoDepth, depthBeforeKey + 2);
    expect(c.colorWheelChannelFinal('lift', 'G'), closeTo(0.11, 1e-9));
  });

  testWidgets('T6: missing filmstripCache keeps honest refusal copy, no fake scopes, parameters still editable', (t) async {
    await t.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));

    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final c = s.professional;
    expect(c.filmstripCache, isNull);

    await t.pumpWidget(_inspectorHarness(s));
    await t.pumpAndSettle();

    expect(find.byKey(const Key('pro-no-pixels')), findsOneWidget);
    expect(find.byKey(const Key('pro-video-scopes')), findsNothing);

    await c.readPixels();
    await t.pumpAndSettle();
    expect(s.editMessage, contains('无真实帧缓存'));
    expect(find.byKey(const Key('pro-no-pixels')), findsOneWidget);
    expect(find.byKey(const Key('pro-video-scopes')), findsNothing);

    // Parameters remain editable and savable without filmstripCache.
    c.setColorWheelOffsets('gamma', r: 0.12, g: -0.06, b: -0.06);
    expect(c.colorWheelChannelOffset('gamma', 'R'), closeTo(0.12, 1e-9));
  });

  testWidgets('T7: 1280x800, 390x844, 844x390 zero overflow/dialogs, touch target >= 48dp, wheel claims vertical drag over panel scroll', (t) async {
    for (final size in const [
      Size(1280, 800),
      Size(390, 844),
      Size(844, 390),
    ]) {
      await t.binding.setSurfaceSize(size);
      final s = DesktopWorkbenchSession();
      await t.pumpWidget(
        StudioDesktopShellApp(
          kindOverride: size.width < 600
              ? StudioPlatformUxKind.mobileCompact
              : StudioPlatformUxKind.linuxDesktop,
          session: s,
          initialWidth: size.width,
          initialRoute: StudioDesktopRoute.workbench,
          interactionOverride: DesktopInteractionPlatform.linux,
        ),
      );
      await t.pumpAndSettle();

      // Open Color tab via desktop tab or compact bottom category.
      final desktopTab = find.byKey(const Key('pro-tab-调色'));
      if (desktopTab.evaluate().isNotEmpty) {
        await t.ensureVisible(desktopTab);
        await t.tap(desktopTab);
        await t.pumpAndSettle();
      } else {
        s.professional.selectInspector('调色');
        await t.pumpAndSettle();
      }

      expect(t.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SimpleDialog), findsNothing);

      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      s.dispose();
    }
    addTearDown(() => t.binding.setSurfaceSize(null));

    // Verify touch target >= 48x48dp and vertical drag priority inside vs outside wheel.
    await t.binding.setSurfaceSize(const Size(390, 844));
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await t.pumpWidget(_inspectorHarness(s));
    await t.pumpAndSettle();

    final wheelFinder = find.byKey(const Key('pro-color-wheel-lift'));
    await t.ensureVisible(wheelFinder);
    await t.pumpAndSettle();

    final wheelSize = t.getSize(wheelFinder);
    expect(wheelSize.width, greaterThanOrEqualTo(48));
    expect(wheelSize.height, greaterThanOrEqualTo(48));

    final scrollFinder = find.byKey(const Key('pro-inspector-调色'));
    final scrollableState = t.state<ScrollableState>(
      find.descendant(of: scrollFinder, matching: find.byType(Scrollable)).first,
    );
    final scrollBeforeWheelDrag = scrollableState.position.pixels;

    // Vertical drag starting INSIDE the wheel: wheel changes, panel does NOT scroll.
    await t.drag(wheelFinder, const Offset(0, -35));
    await t.pumpAndSettle();
    expect(scrollableState.position.pixels, closeTo(scrollBeforeWheelDrag, 1e-6));
    expect(s.professional.colorWheelChannelOffset('lift', 'R'), greaterThan(0));

    // Vertical drag starting OUTSIDE the wheel (e.g. on selected clip header): panel scrolls.
    final outsideFinder = find.byKey(const Key('pro-selected-clip'));
    await t.ensureVisible(outsideFinder);
    await t.pumpAndSettle();
    final scrollBeforeOutsideDrag = scrollableState.position.pixels;
    await t.drag(outsideFinder, const Offset(0, -120));
    await t.pumpAndSettle();
    expect(scrollableState.position.pixels, greaterThan(scrollBeforeOutsideDrag));
    expect(t.takeException(), isNull);
  });

  test('T8: save and reopen preserves master values and channel offsets', () {
    final s1 = DesktopWorkbenchSession();
    addTearDown(s1.dispose);
    final c1 = s1.professional;
    c1.set('lift', 0.04);
    c1.setColorWheelOffsets('lift', r: 0.08, g: -0.04, b: -0.04);
    c1.set('gamma', 1.15);
    c1.setColorWheelOffsets('gamma', r: -0.10, g: 0.12, b: -0.02);
    c1.set('gain', 1.05);
    c1.setColorWheelOffsets('gain', r: 0.05, g: 0.02, b: -0.07);

    final json = s1.toProjectJson();

    final s2 = DesktopWorkbenchSession();
    addTearDown(s2.dispose);
    expect(s2.restoreProjectJson(json), isTrue);

    final c2 = s2.professional;
    expect(c2.colorWheelMaster('lift'), closeTo(0.04, 1e-9));
    expect(c2.colorWheelChannelOffset('lift', 'R'), closeTo(0.08, 1e-9));
    expect(c2.colorWheelChannelOffset('lift', 'G'), closeTo(-0.04, 1e-9));
    expect(c2.colorWheelChannelOffset('lift', 'B'), closeTo(-0.04, 1e-9));
    expect(c2.colorWheelMaster('gamma'), closeTo(1.15, 1e-9));
    expect(c2.colorWheelChannelOffset('gamma', 'R'), closeTo(-0.10, 1e-9));
    expect(c2.colorWheelChannelOffset('gamma', 'G'), closeTo(0.12, 1e-9));
    expect(c2.colorWheelChannelOffset('gamma', 'B'), closeTo(-0.02, 1e-9));
    expect(c2.colorWheelMaster('gain'), closeTo(1.05, 1e-9));
    expect(c2.colorWheelChannelOffset('gain', 'R'), closeTo(0.05, 1e-9));
    expect(c2.colorWheelChannelOffset('gain', 'G'), closeTo(0.02, 1e-9));
    expect(c2.colorWheelChannelOffset('gain', 'B'), closeTo(-0.07, 1e-9));
  });
}
