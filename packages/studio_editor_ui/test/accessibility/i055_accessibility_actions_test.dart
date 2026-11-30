import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/l10n/accessibility_actions.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

/// Increment 3.82 official I-055 DEV LocaleBundle / AccessibilityActionMap
/// / EditorSemantics slice. This is not a pixel widget API, not
/// VoiceOver/TalkBack, and not a real-device qualification. I-055 stays
/// planned. The frozen I-025 workbench visual-language suite is not
/// rewritten.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test('en and zh-Hans look up stable keys with typed args; fragments and auto-translate are refused', () {
    final bundle = LocaleBundle(
      uiLocale: localeZhHans,
      captionLocale: localeEn,
    );
    expect(bundle.message('action.split'), '分割');
    expect(
      bundle.message('action.setIn', args: {'time': '1200'}, locale: localeEn),
      'Set in 1200',
    );
    expect(bundle.captionLocaleIsUiLocale, isFalse);
    expect(bundle.autoTranslated, isFalse);
    expect(
      () => bundle.message('action.split', concatTranslatedFragments: true),
      code(translatedFragmentConcat),
    );
    expect(
      () => bundle.message('action.split', autoTranslate: true),
      code(autoTranslateForbidden),
    );
    expect(() => bundle.message('action.unknown'), code(unknownMessageKey));
  });

  test(
    'date formatting does not mutate the source Q time or original fact',
    () {
      const original = 1 * 60 * 1000 * 1000;
      final bundle = LocaleBundle();
      final label = bundle.formatInstant(
        sourceMicros: original,
        locale: localeZhHans,
      );
      expect(label, contains('$original'));
      bundle.assertFactUnchanged(
        originalMicros: original,
        localizedAsFact: original,
      );
      expect(
        () => bundle.assertFactUnchanged(
          originalMicros: original,
          localizedAsFact: original + 1,
        ),
        code(factLocalizationMutation),
      );
    },
  );

  test('split, trim, save, and export are reachable from keyboard and the list, and drag is not the only path', () {
    final actions = AccessibilityActionMap();
    for (final action in keyActions) {
      actions.invoke(action, input: ActionInput.keyboard);
      actions.invoke(action, input: ActionInput.list);
    }
    expect(actions.invoked, hasLength(8));
    expect(
      () => AccessibilityActionMap(
        keyboard: const {},
        list: keyActions.toSet(),
      ).invoke(EditorActionKind.split, input: ActionInput.list),
      code(dragOnlyAction),
    );
  });

  test('the timeline list alternative is ordered by track, order, and PTS; layers use numeric controls', () {
    final list = TimelineListAlternative([
      SemanticNode(
        id: 'clip-b',
        role: SemanticRole.clip,
        labelKey: 'action.select',
        track: 1,
        order: 0,
        ptsMicros: 0,
        actions: const [EditorActionKind.select, EditorActionKind.jumpIn],
      ),
      SemanticNode(
        id: 'clip-a',
        role: SemanticRole.clip,
        labelKey: 'action.select',
        track: 0,
        order: 1,
        ptsMicros: 2000,
        actions: const [
          EditorActionKind.select,
          EditorActionKind.setIn,
          EditorActionKind.setOut,
          EditorActionKind.nudgeFrame,
          EditorActionKind.toggleTrackLock,
        ],
      ),
      SemanticNode(
        id: 'clip-c',
        role: SemanticRole.clip,
        labelKey: 'action.select',
        track: 0,
        order: 0,
        ptsMicros: 0,
        actions: const [EditorActionKind.select],
      ),
      SemanticNode(
        id: 'layer-1',
        role: SemanticRole.layer,
        labelKey: 'action.moveLayerUp',
        track: 2,
        actions: const [
          EditorActionKind.moveLayerUp,
          EditorActionKind.moveLayerDown,
          EditorActionKind.numericTransform,
          EditorActionKind.trimEdge,
        ],
      ),
    ]);
    expect(list.clips.map((c) => c.id).toList(), [
      'clip-c',
      'clip-a',
      'clip-b',
      'layer-1',
    ]);
    expect(
      list.clips.firstWhere((c) => c.id == 'clip-a').actions,
      containsAll([
        EditorActionKind.setIn,
        EditorActionKind.nudgeFrame,
        EditorActionKind.toggleTrackLock,
      ]),
    );
  });

  test('keyboard focus follows the official order and returns to the origin; a late AI result must not steal focus', () {
    final session = KeyboardFocusSession(originId: 'select');
    session.tab();
    expect(session.currentId, 'split');
    session.tab();
    expect(session.currentId, 'trim');
    session.cancel();
    expect(session.currentId, 'select');
    session.tab(reverse: false);
    session.complete();
    expect(session.currentId, 'select');
    session.lateAiResult(stealFocus: false);
    expect(session.currentId, 'select');
    expect(session.didStealFocus, isFalse);
    expect(
      () => session.lateAiResult(stealFocus: true),
      code(lateResultStoleFocus),
    );
  });

  test('en, zh-Hans, and the RTL fixture do not truncate key actions at 200%, and confirm/cancel still fit', () {
    final bundle = LocaleBundle();
    final actions = AccessibilityActionMap();
    final table = const AccessibilityAuditor().audit(
      bundle: bundle,
      actions: actions,
      locales: const [localeEn, localeZhHans, localeArRtlFixture],
      typeScale: maxTypeScale,
    );
    expect(table.rows, hasLength(12));
    expect(
      table.rows.every((r) => !r.truncated && r.keyboardReachable),
      isTrue,
    );
    expect(table.rows.where((r) => r.rtl).length, 4);
    expect(table.realDeviceScreenReaderClaimed, isFalse);
    expect(table.marketedLanguageQualityClaimed, isFalse);
    expect(table.osAssistiveDeviceClaimed, isFalse);
    const WorkbenchVisualAuditor().audit(
      officialCommandWorkbenchChrome(reducedMotion: true),
      reducedMotion: true,
      typeScale: maxTypeScale,
    );
  });

  test(
    'missing glyphs are reported as a fallback or refused when none exists',
    () {
      final withLatin = FontResolver(availableScripts: const {'Latn'});
      expect(withLatin.resolve('Hello').face, 'primary:Latn');
      expect(withLatin.resolve('Hello').usedFallback, isFalse);
      final cjk = withLatin.resolve('保存');
      expect(cjk.script, 'Hans');
      expect(cjk.usedFallback, isTrue);
      expect(cjk.face, 'fallback:Latn');
      final hangul = withLatin.resolve('한글');
      expect(hangul.usedFallback, isTrue);
      expect(
        () => FontResolver(availableScripts: const {}).resolve('한글'),
        code(fontGlyphMissing),
      );
    },
  );
}
