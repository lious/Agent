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

  final EditorLocaleA11yController controller;

  @override
  Widget build(BuildContext context) {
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
                key: const Key('a11y-shortcut-scope'),
                autofocus: true,
                child: FocusTraversalGroup(
                  policy: OrderedTraversalPolicy(),
                  child: _panelBody(controller),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static ButtonStyle _panelActionStyle({required bool active}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      backgroundColor: Color(
        active ? EditingBayTokens.accent : EditingBayTokens.surfaceRaised,
      ),
      foregroundColor: Color(
        active ? EditingBayTokens.onAccent : EditingBayTokens.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          active ? EditingBayTokens.accent : EditingBayTokens.hairline,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  static Widget _framedSection({required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: child,
    );
  }

  Widget _panelBody(EditorLocaleA11yController controller) {
    final announcement = controller.liveAnnouncement;
    return EditingBayTheme.wrap(
      panel: EditingBayPanelId.localeAccessibility,
      child: ExpansionTile(
        leading: editingBayPanelLeading(EditingBayPanelId.localeAccessibility),
        key: const Key('locale-accessibility-panel'),
        title: Text(controller.t('panel.title')),
        subtitle: Text(controller.t('panel.subtitle')),
        children: [
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: controller.t('panel.title'),
            child: EditingBayHonestyFrame(
              child: ListTile(
                key: const Key('i055-honesty-badge'),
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
          ListTile(
            key: const Key('i055-rtl-indicator'),
            title: Text(
              controller.t(
                controller.isRtl ? 'rtl.indicatorOn' : 'rtl.indicatorOff',
              ),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Color(
                  controller.isRtl
                      ? EditingBayTokens.accent
                      : EditingBayTokens.surfaceRaised,
                ),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: Color(
                    controller.isRtl
                        ? EditingBayTokens.accent
                        : EditingBayTokens.hairline,
                  ),
                ),
              ),
              child: Text(
                controller.isRtl ? 'RTL' : 'LTR',
                style: TextStyle(
                  color: Color(
                    controller.isRtl
                        ? EditingBayTokens.onAccent
                        : EditingBayTokens.textSecondary,
                  ),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Semantics(
            liveRegion: true,
            container: true,
            label: announcement ?? '',
            child: _framedSection(
              child: ListTile(
                key: const Key('a11y-live-region'),
                title: Text(
                  announcement ?? '—',
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textPrimary),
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
                  OutlinedButton(
                    key: Key('i055-locale-${locale.bcp47}'),
                    style: _panelActionStyle(
                      active: controller.locale == locale,
                    ),
                    onPressed: () => controller.selectLocale(locale),
                    child: Text(controller.t('locale.${_localeKey(locale)}')),
                  ),
                OutlinedButton(
                  key: const Key('i055-rtl-preview'),
                  style: _panelActionStyle(
                    active: controller.coordinator.forceRtlPreview,
                  ),
                  onPressed: () => controller.setForceRtlPreview(
                    !controller.coordinator.forceRtlPreview,
                  ),
                  child: Text(controller.t('rtl.previewToggle')),
                ),
              ],
            ),
          ),
          SwitchListTile(
            key: const Key('i055-high-contrast'),
            title: Text(controller.t('a11y.highContrast')),
            value: controller.highContrast,
            onChanged: controller.setHighContrast,
          ),
          SwitchListTile(
            key: const Key('i055-reduce-motion'),
            title: Text(controller.t('a11y.reduceMotion')),
            value: controller.reduceMotion,
            onChanged: controller.setReduceMotion,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final scale in A11yPreferences.textScaleStops)
                  OutlinedButton(
                    key: Key('i055-text-scale-$scale'),
                    style: _panelActionStyle(
                      active: controller.textScale == scale,
                    ),
                    onPressed: () => controller.setTextScale(scale),
                    child: Text(
                      controller.t('a11y.textScale', {'value': scale}),
                    ),
                  ),
                OutlinedButton(
                  key: const Key('i055-play-pause'),
                  style: _panelActionStyle(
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
                OutlinedButton(
                  key: const Key('i055-export-status'),
                  style: _panelActionStyle(active: false),
                  onPressed: () => controller.announceExport(done: true),
                  child: Text(controller.t('status.exportDone')),
                ),
              ],
            ),
          ),
          _framedSection(
            child: ListTile(
              key: const Key('i055-shortcut-cheatsheet'),
              title: Text(
                controller.t('shortcut.cheatsheet'),
                style: const TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                ),
              ),
              subtitle: Text(
                EditorShortcutRegistry.bindings
                    .map((binding) => controller.t(binding.messageKey))
                    .join(' · '),
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                ),
              ),
            ),
          ),
        ],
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
