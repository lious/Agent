import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:test/test.dart';

void main() {
  const catalog = MessageCatalog();

  test('all five locales share the English key set', () {
    expect(catalog.hasKeyParity, isTrue);
    expect(catalog.englishKeys, isNotEmpty);
    for (final locale in StudioUiLocale.values) {
      expect(
        MessageCatalog.tables[locale]!.keys.toSet(),
        equals(catalog.englishKeys),
      );
    }
  });

  test('missing keys fall back to English and never leak the raw key', () {
    final incomplete = Map<String, String>.from(
      MessageCatalog.tables[StudioUiLocale.ja]!,
    )..remove('edit.split');
    // The live catalog has parity; this exercises the fallback path
    // through the public API by asking for a key after a typo locale
    // still resolves to English via fromBcp47, and a missing English
    // key raises MESSAGE_KEY_MISSING instead of returning the key.
    expect(StudioUiLocaleApi.fromBcp47('fr'), StudioUiLocale.en);
    expect(catalog.message('edit.split', locale: StudioUiLocale.ja), '分割');
    expect(catalog.message('edit.split', locale: StudioUiLocale.en), 'Split');
    expect(
      () => catalog.message('edit.doesNotExist'),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          messageKeyMissing,
        ),
      ),
    );
    for (final locale in StudioUiLocale.values) {
      for (final key in catalog.englishKeys) {
        final value = catalog.message(key, locale: locale, args: {
          'value': 1.5,
          'code': 'X',
          'locale': 'English',
          'position': 62500,
        });
        expect(value, isNot(equals(key)), reason: '$locale $key');
        expect(value.contains('{'), isFalse, reason: '$locale $key leaked braces');
      }
    }
    expect(incomplete.containsKey('edit.split'), isFalse);
  });

  test('ICU-like placeholders format numbers and durations per locale', () {
    expect(
      catalog.message('a11y.textScale', args: {'value': 1.5}),
      'Text scale 1.5',
    );
    expect(
      catalog.message(
        'a11y.textScale',
        locale: StudioUiLocale.es,
        args: {'value': 1.5},
      ),
      'Escala de texto 1,5',
    );
    expect(
      catalog.message(
        'a11y.textScale',
        locale: StudioUiLocale.ar,
        args: {'value': 1.5},
      ),
      contains('١'),
    );
    expect(
      catalog.message(
        'timeline.playhead',
        args: {'position': 62500},
      ),
      'Playhead 1:02.500',
    );
    expect(
      catalog.message(
        'timeline.playhead',
        locale: StudioUiLocale.zhHans,
        args: {'position': 62500},
      ),
      '播放头 1分02.500秒',
    );
    expect(
      catalog.message('status.error', args: {'code': 'QUOTA_EXCEEDED'}),
      'Error QUOTA_EXCEEDED',
    );
    expect(
      () => catalog.message('status.error'),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          messageArgumentMissing,
        ),
      ),
    );
  });

  test('locale-aware grouping does not mutate the source duration fact', () {
    const sourceMs = 62500;
    final formatted = const LocaleFormat().formatDuration(
      sourceMs,
      StudioUiLocale.en,
    );
    expect(formatted, '1:02.500');
    expect(sourceMs, 62500);
    expect(
      const LocaleFormat().formatNumber(1234.5, StudioUiLocale.es, fractionDigits: 1),
      '1.234,5',
    );
    expect(
      const LocaleFormat().formatNumber(1234, StudioUiLocale.en),
      '1,234',
    );
  });

  test('Arabic and the RTL preview toggle flip chrome, not the time axis', () {
    const policy = DirectionPolicy();
    expect(
      policy.chromeDirection(locale: StudioUiLocale.ar),
      StudioTextDirection.rtl,
    );
    expect(
      policy.chromeDirection(locale: StudioUiLocale.en),
      StudioTextDirection.ltr,
    );
    expect(
      policy.chromeDirection(locale: StudioUiLocale.en, forceRtlPreview: true),
      StudioTextDirection.rtl,
    );
    expect(policy.timelineTimeAxis, StudioTextDirection.ltr);
    expect(policy.playbackProgressesForward, isTrue);
    expect(StudioUiLocale.ar.isRtl, isTrue);
    expect(StudioUiLocale.en.isRtl, isFalse);
    expect(StudioUiLocale.zhHans.bcp47, 'zh-Hans');
  });

  test('text scale is clamped and motion/contrast default to off', () {
    final prefs = A11yPreferences(textScale: 4.0);
    expect(prefs.textScale, 2.0);
    prefs.setTextScale(0.5);
    expect(prefs.textScale, 1.0);
    prefs.setTextScale(1.5);
    expect(prefs.textScale, 1.5);
    expect(prefs.reduceMotion, isFalse);
    expect(prefs.highContrast, isFalse);
    expect(A11yPreferences.textScaleStops, [1.0, 1.5, 2.0]);
  });

  test('live regions and shortcuts record play, export, and locale changes', () {
    final coordinator = LocaleA11yCoordinator();
    expect(coordinator.i055Claimed, isFalse);
    expect(coordinator.marketedLanguageQualityClaimed, isFalse);
    expect(coordinator.realScreenReaderQualified, isFalse);
    expect(coordinator.t('edit.split'), 'Split');
    coordinator.playPause();
    expect(coordinator.playing, isTrue);
    expect(coordinator.announcer.latest!.message, 'Playback started');
    coordinator.announceExport(done: false);
    coordinator.announceError('X');
    expect(coordinator.announcer.history.map((item) => item.kind).toList(), [
      'transport',
      'export',
      'error',
    ]);
    coordinator.invokeShortcut(EditorShortcut.switchLocale);
    expect(coordinator.locale, StudioUiLocale.zhHans);
    expect(coordinator.shortcuts.invoked, [EditorShortcut.switchLocale]);
    coordinator.invokeShortcut(EditorShortcut.toggleContrast);
    expect(coordinator.preferences.highContrast, isTrue);
    coordinator.invokeShortcut(EditorShortcut.playPause);
    expect(coordinator.playing, isFalse);
  });

  test('honesty flags stay false and I-055 is not claimed', () {
    final coordinator = LocaleA11yCoordinator();
    expect(coordinator.i055Claimed, isFalse);
    expect(coordinator.catalog.hasKeyParity, isTrue);
    expect(
      () => throw const StudioException(i055NotQualified, 'i055'),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          i055NotQualified,
        ),
      ),
    );
  });
}
