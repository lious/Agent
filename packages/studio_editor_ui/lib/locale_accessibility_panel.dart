/// Increment 4.84 locale, RTL, and accessibility panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// This is a code-layer i18n/a11y preview. It is not an I-055
/// qualification and does not rewrite LocaleBundle or SemanticTree.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class EditorLocaleA11yController extends ChangeNotifier {
  EditorLocaleA11yController({LocaleA11yCoordinator? coordinator})
    : coordinator = coordinator ?? LocaleA11yCoordinator();

  final LocaleA11yCoordinator coordinator;

  bool get i055Claimed => coordinator.i055Claimed;
  bool get marketedLanguageQualityClaimed =>
      coordinator.marketedLanguageQualityClaimed;
  bool get isRtl => coordinator.isRtl;
  bool get highContrast => coordinator.preferences.highContrast;
  bool get reduceMotion => coordinator.preferences.reduceMotion;
  double get textScale => coordinator.preferences.textScale;
  StudioUiLocale get locale => coordinator.locale;
  String? get liveAnnouncement => coordinator.announcer.latest?.message;
  TextDirection get textDirection =>
      coordinator.isRtl ? TextDirection.rtl : TextDirection.ltr;

  String t(String key, [Map<String, Object> args = const {}]) =>
      coordinator.t(key, args);

  ThemeData themeOr(ThemeData fallback) {
    if (!highContrast) return fallback;
    return ThemeData(
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF000000),
        onPrimary: Color(0xFFFFFFFF),
        surface: Color(0xFFFFFFFF),
        onSurface: Color(0xFF000000),
        error: Color(0xFF7A0000),
        onError: Color(0xFFFFFFFF),
      ),
    );
  }

  Widget wrap(BuildContext context, Widget child) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: reduceMotion,
      ),
      child: Directionality(textDirection: textDirection, child: child),
    );
  }

  void selectLocale(StudioUiLocale locale) {
    coordinator.selectLocale(locale);
    notifyListeners();
  }

  void setForceRtlPreview(bool value) {
    coordinator.setForceRtlPreview(value);
    notifyListeners();
  }

  void setHighContrast(bool value) {
    coordinator.setHighContrast(value);
    notifyListeners();
  }

  void setReduceMotion(bool value) {
    coordinator.setReduceMotion(value);
    notifyListeners();
  }

  void setTextScale(double value) {
    coordinator.setTextScale(value);
    notifyListeners();
  }

  void playPause() {
    coordinator.playPause();
    notifyListeners();
  }

  void announceExport({required bool done}) {
    coordinator.announceExport(done: done);
    notifyListeners();
  }

  void invokeShortcut(EditorShortcut action) {
    coordinator.invokeShortcut(action);
    notifyListeners();
  }
}

class _PlayPauseIntent extends Intent {
  const _PlayPauseIntent();
}

class _UndoIntent extends Intent {
  const _UndoIntent();
}

class _RedoIntent extends Intent {
  const _RedoIntent();
}

class _FocusPanelsIntent extends Intent {
  const _FocusPanelsIntent();
}

class _SwitchLocaleIntent extends Intent {
  const _SwitchLocaleIntent();
}

class _ToggleContrastIntent extends Intent {
  const _ToggleContrastIntent();
}

class LocaleAccessibilityPanel extends StatelessWidget {
  const LocaleAccessibilityPanel({super.key, required this.controller});

  static const Key panelKey = Key('locale-accessibility-panel');
  static const Key shortcutScopeKey = Key('a11y-shortcut-scope');
  static const Key honestyBadgeKey = Key('i055-honesty-badge');
  static const Key rtlIndicatorKey = Key('i055-rtl-indicator');
  static const Key liveRegionKey = Key('a11y-live-region');
  static const Key rtlPreviewKey = Key('i055-rtl-preview');
  static const Key highContrastKey = Key('i055-high-contrast');
  static const Key reduceMotionKey = Key('i055-reduce-motion');
  static const Key playPauseKey = Key('i055-play-pause');
  static const Key exportStatusKey = Key('i055-export-status');
  static const Key shortcutCheatsheetKey = Key('i055-shortcut-cheatsheet');

  static Key localeKeyFor(StudioUiLocale locale) =>
      Key('i055-locale-${locale.bcp47}');

  static Key textScaleKeyFor(double scale) => Key('i055-text-scale-$scale');

  static const List<String> permanentHonestyLocks = <String>[
    'i055Claimed=false',
    'marketedLanguageQualityClaimed=false',
    'burnsCaptionsIntoFrame=false',
    'directRtcAvailable=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
  ];

  static String buildDeterministicLocaleA11ySummary(
    EditorLocaleA11yController controller,
  ) {
    return 'LocaleAccessibilityPanel | locale=${controller.locale.bcp47}'
        ' | rtl=${controller.isRtl}'
        ' | highContrast=${controller.highContrast}'
        ' | reduceMotion=${controller.reduceMotion}'
        ' | textScale=${controller.textScale}'
        ' | locks=${permanentHonestyLocks.join('; ')}';
  }

  final EditorLocaleA11yController controller;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Directionality(
          textDirection: controller.textDirection,
          child: Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.space): _PlayPauseIntent(),
              SingleActivator(LogicalKeyboardKey.keyZ, control: true):
                  _UndoIntent(),
              SingleActivator(
                LogicalKeyboardKey.keyZ,
                control: true,
                shift: true,
              ): _RedoIntent(),
              SingleActivator(LogicalKeyboardKey.f6): _FocusPanelsIntent(),
              SingleActivator(
                LogicalKeyboardKey.keyL,
                control: true,
                shift: true,
              ): _SwitchLocaleIntent(),
              SingleActivator(
                LogicalKeyboardKey.keyH,
                control: true,
                shift: true,
              ): _ToggleContrastIntent(),
            },
            child: Actions(
              actions: {
                _PlayPauseIntent: CallbackAction<_PlayPauseIntent>(
                  onInvoke: (_) =>
                      controller.invokeShortcut(EditorShortcut.playPause),
                ),
                _UndoIntent: CallbackAction<_UndoIntent>(
                  onInvoke: (_) =>
                      controller.invokeShortcut(EditorShortcut.undo),
                ),
                _RedoIntent: CallbackAction<_RedoIntent>(
                  onInvoke: (_) =>
                      controller.invokeShortcut(EditorShortcut.redo),
                ),
                _FocusPanelsIntent: CallbackAction<_FocusPanelsIntent>(
                  onInvoke: (_) =>
                      controller.invokeShortcut(EditorShortcut.focusPanels),
                ),
                _SwitchLocaleIntent: CallbackAction<_SwitchLocaleIntent>(
                  onInvoke: (_) =>
                      controller.invokeShortcut(EditorShortcut.switchLocale),
                ),
                _ToggleContrastIntent: CallbackAction<_ToggleContrastIntent>(
                  onInvoke: (_) =>
                      controller.invokeShortcut(EditorShortcut.toggleContrast),
                ),
              },
              child: Focus(
                key: shortcutScopeKey,
                autofocus: true,
                child: FocusTraversalGroup(
                  policy: OrderedTraversalPolicy(),
                  child: _panelBody(palette, controller),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static ButtonStyle _panelActionStyle(EditingBayPalette palette, {required bool active}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      backgroundColor: Color(
        active ? palette.accent : palette.surfaceRaised,
      ),
      foregroundColor: Color(
        active ? palette.onAccent : palette.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          active ? palette.accent : palette.hairline,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  static Widget _framedSection(EditingBayPalette palette, {required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: child,
    );
  }

  Widget _panelBody(EditingBayPalette palette, EditorLocaleA11yController controller) {
    final announcement = controller.liveAnnouncement;
    return Material(
      type: MaterialType.transparency,
      clipBehavior: Clip.antiAlias,
      child: EditingBayTheme.wrap(
        panel: EditingBayPanelId.localeAccessibility,
        child: ExpansionTile(
          leading: editingBayPanelLeading(EditingBayPanelId.localeAccessibility),
          key: panelKey,
          title: Text(controller.t('panel.title')),
          subtitle: Text(controller.t('panel.subtitle')),
          children: [
            Semantics(
              container: true,
              liveRegion: true,
              label: controller.t('panel.title'),
              child: EditingBayHonestyFrame(
                child: ListTile(
                  key: honestyBadgeKey,
                  contentPadding: const EdgeInsetsDirectional.fromSTEB(
                    16,
                    0,
                    16,
                    0,
                  ),
                  title: Text(controller.t('badge.honesty')),
                  subtitle: Text(controller.t('panel.subtitle')),
                ),
              ),
            ),
            Semantics(
              container: true,
              liveRegion: true,
              child: ListTile(
                key: rtlIndicatorKey,
                title: Text(
                  controller.t(
                    controller.isRtl ? 'rtl.indicatorOn' : 'rtl.indicatorOff',
                  ),
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Color(
                      controller.isRtl
                          ? palette.accent
                          : palette.surfaceRaised,
                    ),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Color(
                        controller.isRtl
                            ? palette.accent
                            : palette.hairline,
                      ),
                    ),
                  ),
                  child: Text(
                    controller.isRtl ? 'RTL' : 'LTR',
                    style: TextStyle(
                      color: Color(
                        controller.isRtl
                            ? palette.onAccent
                            : palette.textSecondary,
                      ),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            Semantics(
              liveRegion: true,
              container: true,
              label: announcement ?? '',
              child: _framedSection(
                  palette,
                child: ListTile(
                  key: liveRegionKey,
                  title: Text(
                    announcement ?? '—',
                    style: TextStyle(
                      color: Color(palette.textPrimary),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final locale in StudioUiLocale.values)
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: true,
                        selected: controller.locale == locale,
                        child: OutlinedButton(
                          key: localeKeyFor(locale),
                          style: _panelActionStyle(
                    palette,
                            active: controller.locale == locale,
                          ),
                          onPressed: () => controller.selectLocale(locale),
                          child: Text(
                            controller.t('locale.${_localeKey(locale)}'),
                          ),
                        ),
                      ),
                    ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      selected: controller.coordinator.forceRtlPreview,
                      child: OutlinedButton(
                        key: rtlPreviewKey,
                        style: _panelActionStyle(
                    palette,
                          active: controller.coordinator.forceRtlPreview,
                        ),
                        onPressed: () => controller.setForceRtlPreview(
                          !controller.coordinator.forceRtlPreview,
                        ),
                        child: Text(controller.t('rtl.previewToggle')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            MergeSemantics(
              child: Semantics(
                button: true,
                enabled: true,
                selected: controller.highContrast,
                child: SwitchListTile(
                  key: highContrastKey,
                  title: Text(controller.t('a11y.highContrast')),
                  value: controller.highContrast,
                  onChanged: controller.setHighContrast,
                ),
              ),
            ),
            MergeSemantics(
              child: Semantics(
                button: true,
                enabled: true,
                selected: controller.reduceMotion,
                child: SwitchListTile(
                  key: reduceMotionKey,
                  title: Text(controller.t('a11y.reduceMotion')),
                  value: controller.reduceMotion,
                  onChanged: controller.setReduceMotion,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final scale in A11yPreferences.textScaleStops)
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: true,
                        selected: controller.textScale == scale,
                        child: OutlinedButton(
                          key: textScaleKeyFor(scale),
                          style: _panelActionStyle(
                    palette,
                            active: controller.textScale == scale,
                          ),
                          onPressed: () => controller.setTextScale(scale),
                          child: Text(
                            controller.t('a11y.textScale', {'value': scale}),
                          ),
                        ),
                      ),
                    ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      selected: controller.coordinator.playing,
                      child: OutlinedButton(
                        key: playPauseKey,
                        style: _panelActionStyle(
                    palette,
                          active: controller.coordinator.playing,
                        ),
                        onPressed: controller.playPause,
                        child: Text(
                          controller.t(
                            controller.coordinator.playing
                                ? 'transport.pause'
                                : 'transport.play',
                          ),
                        ),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      selected: false,
                      child: OutlinedButton(
                        key: exportStatusKey,
                        style: _panelActionStyle(palette, active: false),
                        onPressed: () => controller.announceExport(done: true),
                        child: Text(controller.t('status.exportDone')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _framedSection(
                  palette,
              child: ListTile(
                key: shortcutCheatsheetKey,
                title: Text(
                  controller.t('shortcut.cheatsheet'),
                  style: TextStyle(
                    color: Color(palette.textPrimary),
                  ),
                ),
                subtitle: Text(
                  EditorShortcutRegistry.bindings
                      .map((binding) => controller.t(binding.messageKey))
                      .join(' · '),
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _localeKey(StudioUiLocale locale) => switch (locale) {
    StudioUiLocale.en => 'en',
    StudioUiLocale.zhHans => 'zhHans',
    StudioUiLocale.ja => 'ja',
    StudioUiLocale.es => 'es',
    StudioUiLocale.ar => 'ar',
  };
}
