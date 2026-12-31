/// Inline multi-skin & accent theme switcher panel (Slice M47).
/// Web-safe, zero modals, zero wall clock, reads all chrome colors dynamically
/// from [EditingBayPalette.of].
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

class WorkbenchThemeSwitcherPanel extends StatelessWidget {
  const WorkbenchThemeSwitcherPanel({
    super.key,
    required this.controller,
  });

  static const Key panelKey = Key('m47-theme-switcher-panel');
  static const Key resetDefaultsKey = Key('m47-theme-reset-defaults');
  static const Key activeStatusKey = Key('m47-theme-active-status');
  static const Key previewStripKey = Key('m47-theme-preview-strip');
  static const Key honestyNoticeKey = Key('m47-theme-honesty-notice');

  static Key skinOptionKey(EditingBaySkinMode mode) =>
      Key('m47-theme-skin-${mode.id}');

  static Key accentOptionKey(EditingBayAccentPreset preset) =>
      Key('m47-theme-accent-${preset.id}');

  final EditingBayThemeController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final palette = EditingBayPalette.of(context);
        return Material(
          key: panelKey,
          color: palette.surfaceColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(color: palette.hairlineColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.palette_outlined,
                          size: EditingBayTokens.iconSizePanel,
                          color: palette.accentColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '外观与多皮肤主题',
                          style: TextStyle(
                            color: palette.textPrimaryColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: !controller.isDefault,
                        child: OutlinedButton(
                          key: resetDefaultsKey,
                          onPressed: controller.isDefault
                              ? null
                              : controller.resetToDefaults,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(
                              EditingBayTokens.minTouch,
                              EditingBayTokens.minTouch,
                            ),
                            side: BorderSide(color: palette.hairlineColor),
                            foregroundColor: controller.isDefault
                                ? palette.disabledColor
                                : palette.textPrimaryColor,
                          ),
                          child: const Text('恢复默认'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Semantics(
                  key: activeStatusKey,
                  liveRegion: true,
                  child: Text(
                    '当前皮肤：${controller.skinMode.displayName} · 强调色：${controller.accentPreset.displayName}',
                    style: TextStyle(
                      color: palette.textSecondaryColor,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '界面皮肤',
                  style: TextStyle(
                    color: palette.textPrimaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final mode in EditingBaySkinMode.values)
                      _SkinOptionCard(
                        mode: mode,
                        accentPreset: controller.accentPreset,
                        selected: controller.skinMode == mode,
                        activePalette: palette,
                        onTap: () => controller.setSkinMode(mode),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '强调色预设',
                  style: TextStyle(
                    color: palette.textPrimaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in EditingBayAccentPreset.values)
                      _AccentOptionChip(
                        preset: preset,
                        skinMode: controller.skinMode,
                        selected: controller.accentPreset == preset,
                        activePalette: palette,
                        onTap: () => controller.setAccentPreset(preset),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Material(
                  key: previewStripKey,
                  color: palette.surfaceRaisedColor,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    side: BorderSide(color: palette.hairlineColor),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '状态预览：',
                          style: TextStyle(
                            color: palette.textSecondaryColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        for (final status in EditingBayStatus.values)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceColor,
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                              border: Border.all(
                                color: Color(palette.colorFor(status)),
                              ),
                            ),
                            child: Text(
                              status.label,
                              style: TextStyle(
                                color: Color(palette.colorFor(status)),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Semantics(
                  key: honestyNoticeKey,
                  liveRegion: true,
                  child: Text(
                    '说明：当前为单进程内存态主题切换与 JSON 编解码能力，暂未接入磁盘跨重启落盘、跨端云同步或系统主题原生监听。',
                    style: TextStyle(
                      color: palette.textSecondaryColor,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SkinOptionCard extends StatelessWidget {
  const _SkinOptionCard({
    required this.mode,
    required this.accentPreset,
    required this.selected,
    required this.activePalette,
    required this.onTap,
  });

  final EditingBaySkinMode mode;
  final EditingBayAccentPreset accentPreset;
  final bool selected;
  final EditingBayPalette activePalette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sample = EditingBayPalette.resolve(
      skinMode: mode,
      accentPreset: accentPreset,
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: true,
        label: mode.displayName,
        child: Material(
          color: selected
              ? activePalette.surfaceRaisedColor
              : activePalette.canvasColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(
              color: selected
                  ? activePalette.accentColor
                  : activePalette.hairlineColor,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            key: WorkbenchThemeSwitcherPanel.skinOptionKey(mode),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 24,
                      height: 16,
                      decoration: BoxDecoration(
                        color: sample.canvasColor,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: sample.hairlineColor),
                      ),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          width: 8,
                          height: 16,
                          color: sample.accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      mode.displayName,
                      style: TextStyle(
                        color: activePalette.textPrimaryColor,
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentOptionChip extends StatelessWidget {
  const _AccentOptionChip({
    required this.preset,
    required this.skinMode,
    required this.selected,
    required this.activePalette,
    required this.onTap,
  });

  final EditingBayAccentPreset preset;
  final EditingBaySkinMode skinMode;
  final bool selected;
  final EditingBayPalette activePalette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sample = EditingBayPalette.resolve(
      skinMode: skinMode,
      accentPreset: preset,
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: true,
        label: preset.displayName,
        child: Material(
          color: selected
              ? activePalette.surfaceRaisedColor
              : activePalette.canvasColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(
              color: selected
                  ? activePalette.accentColor
                  : activePalette.hairlineColor,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            key: WorkbenchThemeSwitcherPanel.accentOptionKey(preset),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: sample.accentColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: activePalette.hairlineColor),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      preset.displayName,
                      style: TextStyle(
                        color: activePalette.textPrimaryColor,
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Process-wide in-memory shared theme store (Slice M48).
/// Pure Flutter/Dart Web-safe, zero disk I/O, zero wall clock.
abstract final class WorkbenchThemeStore {
  static final EditingBayThemeController shared = EditingBayThemeController();

  /// Restores [shared] to default dark-pro + electric-cyan state for tests.
  static void resetForTest() {
    shared.resetToDefaults();
  }
}

class _WorkbenchThemeScope
    extends InheritedNotifier<EditingBayThemeController> {
  const _WorkbenchThemeScope({
    required EditingBayThemeController controller,
    required super.child,
  }) : super(notifier: controller);
}

/// Dynamic theme scope that propagates [EditingBayThemeController] and its
/// resolved [ThemeData] + [EditingBayPalette] across any descendant subtrees.
class WorkbenchThemeHost extends StatelessWidget {
  const WorkbenchThemeHost({
    super.key,
    this.controller,
    required this.child,
  });

  final EditingBayThemeController? controller;
  final Widget child;

  static EditingBayThemeController? maybeControllerOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_WorkbenchThemeScope>();
    return scope?.notifier;
  }

  static EditingBayThemeController controllerOf(BuildContext context) {
    return maybeControllerOf(context) ?? WorkbenchThemeStore.shared;
  }

  @override
  Widget build(BuildContext context) {
    final activeController = controller ?? WorkbenchThemeStore.shared;
    return _WorkbenchThemeScope(
      controller: activeController,
      child: AnimatedBuilder(
        animation: activeController,
        builder: (context, _) {
          return Theme(
            data: activeController.themeData,
            child: child,
          );
        },
      ),
    );
  }
}

/// Compact top-bar skin & accent quick-switch strip with inline panel toggle
/// (Slice M48). Zero dialogs, >= 48x48 dp targets, Web-safe, zero wall clock.
class WorkbenchThemeQuickBar extends StatefulWidget {
  const WorkbenchThemeQuickBar({
    super.key,
    this.controller,
    this.initiallyExpanded = false,
  });

  static const Key quickBarKey = Key('m48-theme-quick-bar');
  static const Key cycleSkinButtonKey = Key('m48-theme-quick-cycle-skin');
  static const Key expandPanelButtonKey = Key('m48-theme-quick-expand-panel');
  static const Key statusLabelKey = Key('m48-theme-quick-status-label');

  static Key accentDotKey(EditingBayAccentPreset preset) =>
      Key('m48-theme-quick-accent-${preset.id}');

  final EditingBayThemeController? controller;
  final bool initiallyExpanded;

  @override
  State<WorkbenchThemeQuickBar> createState() => _WorkbenchThemeQuickBarState();
}

class _WorkbenchThemeQuickBarState extends State<WorkbenchThemeQuickBar> {
  late bool _expanded = widget.initiallyExpanded;

  IconData _iconForSkin(EditingBaySkinMode mode) {
    switch (mode) {
      case EditingBaySkinMode.darkPro:
        return Icons.dark_mode_outlined;
      case EditingBaySkinMode.lightStudio:
        return Icons.light_mode_outlined;
      case EditingBaySkinMode.highContrastDark:
        return Icons.contrast;
      case EditingBaySkinMode.highContrastLight:
        return Icons.wb_sunny_outlined;
    }
  }

  void _cycleSkin(EditingBayThemeController activeController) {
    const modes = EditingBaySkinMode.values;
    final nextIndex = (modes.indexOf(activeController.skinMode) + 1) % modes.length;
    activeController.setSkinMode(modes[nextIndex]);
  }

  @override
  Widget build(BuildContext context) {
    final activeController =
        widget.controller ??
        WorkbenchThemeHost.maybeControllerOf(context) ??
        WorkbenchThemeStore.shared;

    return AnimatedBuilder(
      animation: activeController,
      builder: (context, _) {
        final palette = EditingBayPalette.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              key: WorkbenchThemeQuickBar.quickBarKey,
              color: palette.surfaceColor,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                side: BorderSide(color: palette.hairlineColor),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: true,
                        label: '切换界面皮肤：${activeController.skinMode.displayName}',
                        child: OutlinedButton.icon(
                          key: WorkbenchThemeQuickBar.cycleSkinButtonKey,
                          onPressed: () => _cycleSkin(activeController),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(
                              EditingBayTokens.minTouch,
                              EditingBayTokens.minTouch,
                            ),
                            side: BorderSide(color: palette.hairlineColor),
                            foregroundColor: palette.textPrimaryColor,
                            backgroundColor: palette.surfaceRaisedColor,
                          ),
                          icon: Icon(
                            _iconForSkin(activeController.skinMode),
                            size: EditingBayTokens.iconSizePanel,
                            color: palette.accentColor,
                          ),
                          label: Text(activeController.skinMode.displayName),
                        ),
                      ),
                    ),
                    for (final preset in EditingBayAccentPreset.values)
                      _QuickAccentDotButton(
                        preset: preset,
                        skinMode: activeController.skinMode,
                        selected: activeController.accentPreset == preset,
                        activePalette: palette,
                        onTap: () => activeController.setAccentPreset(preset),
                      ),
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        selected: _expanded,
                        enabled: true,
                        label: _expanded ? '收起外观设置' : '更多外观设置',
                        child: OutlinedButton.icon(
                          key: WorkbenchThemeQuickBar.expandPanelButtonKey,
                          onPressed: () =>
                              setState(() => _expanded = !_expanded),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(
                              EditingBayTokens.minTouch,
                              EditingBayTokens.minTouch,
                            ),
                            side: BorderSide(
                              color: _expanded
                                  ? palette.accentColor
                                  : palette.hairlineColor,
                            ),
                            foregroundColor: palette.textPrimaryColor,
                            backgroundColor: _expanded
                                ? palette.surfaceRaisedColor
                                : palette.canvasColor,
                          ),
                          icon: Icon(
                            _expanded
                                ? Icons.expand_less
                                : Icons.tune_outlined,
                            size: EditingBayTokens.iconSizePanel,
                            color: palette.accentColor,
                          ),
                          label: Text(_expanded ? '收起外观' : '更多外观'),
                        ),
                      ),
                    ),
                    Semantics(
                      key: WorkbenchThemeQuickBar.statusLabelKey,
                      liveRegion: true,
                      child: Text(
                        '${activeController.skinMode.displayName} · ${activeController.accentPreset.displayName}',
                        style: TextStyle(
                          color: palette.textSecondaryColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded) ...[
              const SizedBox(height: 8),
              WorkbenchThemeSwitcherPanel(controller: activeController),
            ],
          ],
        );
      },
    );
  }
}

class _QuickAccentDotButton extends StatelessWidget {
  const _QuickAccentDotButton({
    required this.preset,
    required this.skinMode,
    required this.selected,
    required this.activePalette,
    required this.onTap,
  });

  final EditingBayAccentPreset preset;
  final EditingBaySkinMode skinMode;
  final bool selected;
  final EditingBayPalette activePalette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sample = EditingBayPalette.resolve(
      skinMode: skinMode,
      accentPreset: preset,
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: true,
        label: preset.displayName,
        child: Material(
          color: selected
              ? activePalette.surfaceRaisedColor
              : activePalette.canvasColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: BorderSide(
              color: selected
                  ? activePalette.accentColor
                  : activePalette.hairlineColor,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            key: WorkbenchThemeQuickBar.accentDotKey(preset),
            onTap: onTap,
            child: SizedBox(
              width: EditingBayTokens.minTouch,
              height: EditingBayTokens.minTouch,
              child: Center(
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: sample.accentColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? activePalette.textPrimaryColor
                          : activePalette.hairlineColor,
                      width: selected ? 2 : 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
