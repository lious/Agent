/// Orchestrates locale, RTL chrome, a11y preferences, live regions,
/// and shortcuts. Honesty flags stay false: this is not an I-055 pass.
library;

import 'a11y.dart';
import 'catalog.dart';
import 'format.dart';
import 'locale.dart';
import 'shortcuts.dart';

final class LocaleA11yCoordinator {
  LocaleA11yCoordinator({
    this.locale = StudioUiLocale.en,
    this.forceRtlPreview = false,
    A11yPreferences? preferences,
    MessageCatalog? catalog,
    DirectionPolicy? direction,
    EditorShortcutRegistry? shortcuts,
    LiveRegionAnnouncer? announcer,
  }) : preferences = preferences ?? A11yPreferences(),
       catalog = catalog ?? const MessageCatalog(),
       direction = direction ?? const DirectionPolicy(),
       shortcuts = shortcuts ?? EditorShortcutRegistry(),
       announcer = announcer ?? LiveRegionAnnouncer();

  StudioUiLocale locale;
  bool forceRtlPreview;
  bool playing = false;
  final A11yPreferences preferences;
  final MessageCatalog catalog;
  final DirectionPolicy direction;
  final EditorShortcutRegistry shortcuts;
  final LiveRegionAnnouncer announcer;
  static const format = LocaleFormat();

  bool get i055Claimed => false;
  bool get marketedLanguageQualityClaimed => false;
  bool get realScreenReaderQualified => false;

  StudioTextDirection get chromeDirection => direction.chromeDirection(
    locale: locale,
    forceRtlPreview: forceRtlPreview,
  );

  bool get isRtl => chromeDirection == StudioTextDirection.rtl;

  StudioTextDirection get timelineTimeAxis => direction.timelineTimeAxis;

  bool get playbackProgressesForward => direction.playbackProgressesForward;

  String t(String key, [Map<String, Object> args = const {}]) =>
      catalog.message(key, locale: locale, args: args);

  void selectLocale(StudioUiLocale next) {
    locale = next;
    announcer.announce(
      t('announce.localeChanged', {'locale': t('locale.${_localeKey(next)}')}),
      kind: 'locale',
    );
  }

  void cycleLocale() {
    final values = StudioUiLocale.values;
    selectLocale(values[(locale.index + 1) % values.length]);
  }

  void setForceRtlPreview(bool value) => forceRtlPreview = value;

  void setHighContrast(bool value) => preferences.highContrast = value;

  void toggleHighContrast() =>
      preferences.highContrast = !preferences.highContrast;

  void setReduceMotion(bool value) => preferences.reduceMotion = value;

  void setTextScale(double value) => preferences.setTextScale(value);

  void playPause() {
    playing = !playing;
    announcer.announce(
      t(playing ? 'status.playing' : 'status.paused'),
      kind: 'transport',
    );
  }

  void announceExport({required bool done}) {
    announcer.announce(
      t(done ? 'status.exportDone' : 'status.exportStarted'),
      politeness: done
          ? AnnouncementPoliteness.polite
          : AnnouncementPoliteness.assertive,
      kind: 'export',
    );
  }

  void announceError(String code) {
    announcer.announce(
      t('status.error', {'code': code}),
      politeness: AnnouncementPoliteness.assertive,
      kind: 'error',
    );
  }

  void invokeShortcut(EditorShortcut action) {
    switch (action) {
      case EditorShortcut.playPause:
        playPause();
      case EditorShortcut.switchLocale:
        cycleLocale();
      case EditorShortcut.toggleContrast:
        toggleHighContrast();
      case EditorShortcut.undo:
      case EditorShortcut.redo:
      case EditorShortcut.focusPanels:
        break;
    }
    shortcuts.invoke(action);
  }

  static String _localeKey(StudioUiLocale locale) => switch (locale) {
    StudioUiLocale.en => 'en',
    StudioUiLocale.zhHans => 'zhHans',
    StudioUiLocale.ja => 'ja',
    StudioUiLocale.es => 'es',
    StudioUiLocale.ar => 'ar',
  };
}
