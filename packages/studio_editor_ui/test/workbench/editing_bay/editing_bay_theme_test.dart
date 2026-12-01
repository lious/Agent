import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

void main() {
  test('I-055 high-contrast ThemeData is recognized', () {
    final theme = ThemeData(
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF000000),
        onPrimary: Color(0xFFFFFFFF),
        surface: Color(0xFFFFFFFF),
        onSurface: Color(0xFF000000),
        error: Color(0xFF7A0000),
        onError: Color(0xFFFFFFFF),
      ),
    );
    expect(EditingBayTokens.looksLikeHighContrast(theme), isTrue);
    expect(
      EditingBayTokens.looksLikeHighContrast(
        ThemeData(colorSchemeSeed: Colors.indigo),
      ),
      isFalse,
    );
  });

  test('dark editing-bay tokens meet WCAG AA 4.5:1 on official pairings', () {
    EditingBayTokens.auditContrast();
    for (final pair in EditingBayTokens.contrastPairs) {
      expect(
        WorkbenchVisualAuditor.contrastRatio(pair.$1, pair.$2),
        greaterThanOrEqualTo(minTextContrast),
      );
    }
  });

  test('status colors are never the only channel', () {
    for (final status in EditingBayStatus.values) {
      expect(status.label, isNotEmpty);
      expect(status.messageKey, startsWith('status.'));
      expect(EditingBayTokens.colorFor(status), isNonZero);
    }
  });

  test('all twelve 4.72–4.89 panels are registered with keys and icons', () {
    expect(EditingBayPanelId.values, hasLength(12));
    final keys = EditingBayPanelId.values.map((p) => p.panelKey).toSet();
    expect(
      keys,
      containsAll({
        'model-pack-manager-panel',
        'ai-workbench-action-panel',
        'collab-edit-panel',
        'subscription-paywall-panel',
        'cloud-jobs-quota-panel',
        'release-compliance-panel',
        'audio-loudness-limiter-panel',
        'locale-accessibility-panel',
        'hdr-color-capability-panel',
        'preview-3d-panel',
        'hw-codec-diagnostics-panel',
        'qa-erase-workbench-panel',
      }),
    );
    expect(EditingBayPanelId.values.map((p) => p.icon).toSet(), hasLength(12));
  });

  test(
    'official editing-bay chrome audits clean at 200% with reduced motion',
    () {
      auditOfficialEditingBayChrome(reducedMotion: true);
      final chrome = officialEditingBayChrome(reducedMotion: true);
      expect(chrome.where((c) => c.role == ChromeRole.command), hasLength(12));
      expect(
        chrome.any(
          (c) =>
              c.role == ChromeRole.error && !c.colorOnly && c.errorCode != null,
        ),
        isTrue,
      );
      expect(
        chrome.any(
          (c) => c.role == ChromeRole.programMotion && c.programMotion,
        ),
        isTrue,
      );
      expect(
        chrome.any((c) => c.role == ChromeRole.progress && c.announcePerToken),
        isFalse,
      );
    },
  );

  test('frozen 2.22 command-workbench catalog is not rewritten', () {
    final frozen = officialCommandWorkbenchChrome(reducedMotion: true);
    expect(
      WorkbenchVisualAuditor.contrastRatio(0x1A1A1A, 0xF5F5F5),
      greaterThanOrEqualTo(minTextContrast),
    );
    expect(frozen.any((c) => c.id == 'import-video'), isTrue);
    WorkbenchVisualAuditor().audit(
      frozen,
      reducedMotion: true,
      typeScale: maxTypeScale,
    );
  });

  testWidgets(
    'EditingBayTheme applies dark tokens over a seeded Material theme',
    (tester) async {
      late ColorScheme darkScheme;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: ThemeData(colorSchemeSeed: Colors.indigo),
          themeMode: ThemeMode.light,
          home: EditingBayTheme.wrap(
            child: Builder(
              builder: (context) {
                darkScheme = Theme.of(context).colorScheme;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(darkScheme.brightness, Brightness.dark);
      expect(darkScheme.surface, const Color(EditingBayTokens.surface));
      expect(darkScheme.onSurface, const Color(EditingBayTokens.textPrimary));
      expect(darkScheme.primary, const Color(EditingBayTokens.accent));
    },
  );

  testWidgets('EditingBayTheme keeps an official I-055 high-contrast theme', (
    tester,
  ) async {
    late ColorScheme kept;
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        themeMode: ThemeMode.light,
        theme: ThemeData(
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF000000),
            onPrimary: Color(0xFFFFFFFF),
            surface: Color(0xFFFFFFFF),
            onSurface: Color(0xFF000000),
            error: Color(0xFF7A0000),
            onError: Color(0xFFFFFFFF),
          ),
        ),
        home: EditingBayTheme.wrap(
          child: Builder(
            builder: (context) {
              kept = Theme.of(context).colorScheme;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(kept.surface, const Color(0xFFFFFFFF));
    expect(kept.onSurface, const Color(0xFF000000));
    expect(kept.primary, const Color(0xFF000000));
  });

  testWidgets(
    'outlined actions keep a 48 lu minimum target and a visible focus ring',
    (tester) async {
      late ButtonStyle? themeStyle;
      await tester.pumpWidget(
        MaterialApp(
          home: EditingBayTheme.wrap(
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  themeStyle = Theme.of(context).outlinedButtonTheme.style;
                  return OutlinedButton(
                    key: const Key('editing-bay-focus-action'),
                    onPressed: () {},
                    child: const Text('Confirm'),
                  );
                },
              ),
            ),
          ),
        ),
      );
      final min = themeStyle?.minimumSize?.resolve({});
      expect(min, const Size(minTouchLogicalPx, minTouchLogicalPx));
      final focused = themeStyle?.side?.resolve({WidgetState.focused});
      expect(focused?.width, 2);
      expect(focused?.color, const Color(EditingBayTokens.focusRing));
      expect(
        tester
            .getSize(find.byKey(const Key('editing-bay-focus-action')))
            .height,
        greaterThanOrEqualTo(minTouchLogicalPx),
      );
    },
  );
}
