import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_fleet_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';

double _relativeLuminance(Color c) {
  double linearize(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linearize(c.r) +
      0.7152 * linearize(c.g) +
      0.0722 * linearize(c.b);
}

double _contrastRatio(Color a, Color b) {
  final la = _relativeLuminance(a);
  final lb = _relativeLuminance(b);
  final bright = math.max(la, lb);
  final dark = math.min(la, lb);
  return (bright + 0.05) / (dark + 0.05);
}

(
  ComputeSessionDiagnosticsFleetSummary,
  ComputeSessionFleetRemediationPlan,
) _buildFleetFixture() {
  final pHealthy = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-healthy',
    sequenceNumber: 6,
    emittedAtMs: 99500,
    snapshotDigest: 'aaaaaaaaaaaa11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final pStale = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-stale',
    sequenceNumber: 4,
    emittedAtMs: 70000,
    snapshotDigest: 'cccccccccccc11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': false},
    nowMs: 100000,
  );
  final pViolator = ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
    senderPeerId: 'peer-violator',
    sequenceNumber: 5,
    emittedAtMs: 99000,
    snapshotDigest: 'eeeeeeeeeeee11112222333344445555',
    snapshotJson: const <String, Object?>{'directRtcAvailable': true},
    nowMs: 100000,
  );
  final summary = ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: 'sess-x45-skin',
    peers: <ComputePeerDiagnosticsSummary>[pHealthy, pStale, pViolator],
    acceptedEnvelopeCount: 6,
    rejectedEnvelopeCount: 1,
    receiverClosed: false,
    nowMs: 100000,
  );
  final plan =
      const ComputeSessionDiagnosticsFleetRemediationPlanner().plan(summary);
  return (summary, plan);
}

Widget _wrapSkin({
  required Widget child,
  EditingBaySkinMode skin = EditingBaySkinMode.darkPro,
  EditingBayAccentPreset accent = EditingBayAccentPreset.iceBlue,
  bool includePalette = true,
}) {
  final theme = includePalette
      ? EditingBayTokens.themeDataFor(skinMode: skin, accentPreset: accent)
      : ThemeData.dark();
  return MaterialApp(
    theme: theme,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: child,
      ),
    ),
  );
}

Set<int> _collectMaterialColors(WidgetTester tester) {
  final colors = <int>{};
  for (final m in tester.widgetList<Material>(find.byType(Material))) {
    final c = m.color;
    if (c != null) colors.add(c.toARGB32());
  }
  return colors;
}

Set<int> _collectDecoratedColors(WidgetTester tester) {
  final colors = <int>{};
  for (final c in tester.widgetList<Container>(find.byType(Container))) {
    final dec = c.decoration;
    if (dec is BoxDecoration) {
      if (dec.color != null) colors.add(dec.color!.toARGB32());
      final border = dec.border;
      if (border is Border) {
        colors.add(border.top.color.toARGB32());
      }
    }
  }
  return colors;
}

Set<int> _collectTextColors(WidgetTester tester) {
  final colors = <int>{};
  for (final t in tester.widgetList<Text>(find.byType(Text))) {
    final c = t.style?.color;
    if (c != null) colors.add(c.toARGB32());
  }
  return colors;
}

void main() {
  group('Slice X45: CrossDeviceFleetDiagnosticsStrip M47 Dynamic Skin', () {
    testWidgets(
      'T1: all 4 EditingBaySkinMode values dynamically update rendered surface, raised, border & text colors and keep default darkPro compatibility',
      (WidgetTester tester) async {
        final (summary, plan) = _buildFleetFixture();
        Widget buildStrip() => CrossDeviceFleetDiagnosticsStrip(
          summary: summary,
          initiallyExpanded: true,
          remediationPlan: plan,
          initiallyRemediationExpanded: true,
        );

        // Default theme without explicit EditingBayPalette falls back to darkPro.
        await tester.pumpWidget(
          _wrapSkin(child: buildStrip(), includePalette: false),
        );
        final defaultPalette = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        expect(
          _collectMaterialColors(tester).contains(defaultPalette.surface) ||
              _collectDecoratedColors(tester).contains(defaultPalette.surface),
          isTrue,
        );
        expect(
          CrossDeviceFleetDiagnosticsStrip.permanentHonestyLocks,
          contains('directRtcAvailable=false'),
        );

        for (final skin in EditingBaySkinMode.values) {
          final palette = EditingBayPalette.resolve(skinMode: skin, accentPreset: EditingBayAccentPreset.iceBlue);
          await tester.pumpWidget(_wrapSkin(child: buildStrip(), skin: skin));
          await tester.pumpAndSettle();
          final materialColors = _collectMaterialColors(tester);
          final decoratedColors = _collectDecoratedColors(tester);
          final textColors = _collectTextColors(tester);

          expect(
            materialColors.contains(palette.surface) ||
                decoratedColors.contains(palette.surface),
            isTrue,
            reason: 'Main strip surface should use palette.surface for $skin',
          );
          expect(
            decoratedColors.contains(palette.surfaceRaised) ||
                materialColors.contains(palette.surfaceRaised),
            isTrue,
            reason: 'Inner cards should use palette.surfaceRaised for $skin',
          );
          expect(
            textColors,
            contains(palette.textPrimary),
            reason: 'Primary text should use palette.textPrimary for $skin',
          );
          expect(
            textColors,
            contains(palette.textSecondary),
            reason: 'Secondary text should use palette.textSecondary for $skin',
          );
        }
      },
    );

    testWidgets(
      'T2: all 4 EditingBayAccentPreset values (iceBlue, emerald, amber, coral) dynamically update rendered accent colors',
      (WidgetTester tester) async {
        final (summary, plan) = _buildFleetFixture();
        Widget buildStrip() => CrossDeviceFleetDiagnosticsStrip(
          summary: summary,
          initiallyExpanded: true,
          remediationPlan: plan,
          initiallyRemediationExpanded: true,
        );

        for (final accent in EditingBayAccentPreset.values) {
          final palette = EditingBayPalette.resolve(
            skinMode: EditingBaySkinMode.lightStudio,
            accentPreset: accent,
          );
          await tester.pumpWidget(
            _wrapSkin(
              child: buildStrip(),
              skin: EditingBaySkinMode.lightStudio,
              accent: accent,
            ),
          );
          await tester.pumpAndSettle();
          final allColors = <int>{
            ..._collectMaterialColors(tester),
            ..._collectDecoratedColors(tester),
            ..._collectTextColors(tester),
          };
          expect(
            allColors,
            contains(palette.accent),
            reason: 'Rendered colors should contain palette.accent for $accent',
          );
        }
      },
    );

    testWidgets(
      'T3: lightStudio >= 4.5:1 AA & highContrastLight >= 7.0:1 AAA real contrast with zero darkPro surface residuals',
      (WidgetTester tester) async {
        final (summary, plan) = _buildFleetFixture();
        final darkPalette = EditingBayPalette.resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );

        for (final entry in <(EditingBaySkinMode, double)>[
          (EditingBaySkinMode.lightStudio, 4.5),
          (EditingBaySkinMode.highContrastLight, 7.0),
        ]) {
          final skin = entry.$1;
          final minRatio = entry.$2;
          final palette = EditingBayPalette.resolve(skinMode: skin, accentPreset: EditingBayAccentPreset.iceBlue);
          await tester.pumpWidget(
            _wrapSkin(
              child: CrossDeviceFleetDiagnosticsStrip(
                summary: summary,
                initiallyExpanded: true,
                remediationPlan: plan,
                initiallyRemediationExpanded: true,
              ),
              skin: skin,
            ),
          );
          await tester.pumpAndSettle();

          final materialColors = _collectMaterialColors(tester);
          final decoratedColors = _collectDecoratedColors(tester);
          final textColors = _collectTextColors(tester);

          expect(
            materialColors.contains(palette.surface) ||
                decoratedColors.contains(palette.surface),
            isTrue,
          );
          expect(textColors, contains(palette.textPrimary));
          expect(
            materialColors.contains(darkPalette.surface),
            isFalse,
            reason: 'No darkPro surface residual allowed under $skin',
          );
          expect(
            decoratedColors.contains(darkPalette.surfaceRaised),
            isFalse,
            reason: 'No darkPro surfaceRaised residual allowed under $skin',
          );

          final ratio = _contrastRatio(
            Color(palette.textPrimary),
            Color(palette.surface),
          );
          expect(
            ratio,
            greaterThanOrEqualTo(minRatio),
            reason: 'Contrast ratio for $skin must meet $minRatio:1',
          );
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow, zero dialogs & >=48x48dp interactive targets across 3 viewports under lightStudio',
      (WidgetTester tester) async {
        final (summary, plan) = _buildFleetFixture();
        final errors = <FlutterErrorDetails>[];
        final prevHandler = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        addTearDown(() => FlutterError.onError = prevHandler);

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrapSkin(
              child: CrossDeviceFleetDiagnosticsStrip(
                summary: summary,
                initiallyExpanded: true,
                remediationPlan: plan,
                initiallyRemediationExpanded: true,
              ),
              skin: EditingBaySkinMode.lightStudio,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            errors.where((e) => e.toString().contains('RenderFlex')),
            isEmpty,
            reason: 'Zero RenderFlex overflow at $size',
          );
          expect(find.byType(Dialog), findsNothing);

          final toggleSize = tester.getSize(
            find.byKey(CrossDeviceFleetDiagnosticsStrip.toggleKey),
          );
          expect(
            toggleSize.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );
          expect(
            toggleSize.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
          );
        }
      },
    );

    test(
      'T5: static redlines and zero residual static EditingBayTokens color references on cross_device_fleet_diagnostics_strip.dart',
      () {
        final source = File(
          'lib/cross_device_fleet_diagnostics_strip.dart',
        ).readAsStringSync();

        final staticColorPattern = RegExp(
          r'EditingBayTokens\.(bg|surface|surfaceRaised|panel|border|hairline|textPrimary|textSecondary|accent|onAccent|statusInfo|statusOk|statusWarn|statusError|success|warning|danger|muted|elevated|divider|chip|track|playhead|badge|hover|selected|shadow|overlay)\b',
        );
        final matches = staticColorPattern
            .allMatches(source)
            .map((m) => m.group(0))
            .toList();
        expect(
          matches,
          isEmpty,
          reason:
              'Zero static EditingBayTokens color references allowed; found: $matches',
        );

        expect(source, contains('EditingBayPalette.of(context)'));
        expect(source, contains('_palette.statusInfo'));
        expect(source, contains('permanentHonestyLocks'));
        expect(source, contains('directRtcAvailable=false'));
        expect(source, isNot(contains('Color(0x')));
        expect(source, isNot(contains('package:flutter/material.dart')));
        expect(source, isNot(contains('showDialog')));
        expect(source, isNot(contains('AlertDialog')));
        expect(source, isNot(contains('showModalBottomSheet')));
        expect(source, isNot(contains('dart:io')));
        expect(source, isNot(contains('DateTime.now')));
        expect(source, isNot(contains('Timer.')));
        expect(source, isNot(contains('剪映式')));
      },
    );
  });
}
