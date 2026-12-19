import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:studio_interchange/studio_interchange.dart';

import 'professional_workbench_controller.dart';
import 'desktop_interaction.dart';
import 'workbench_editing_bay_theme.dart';

KeymapPlatform professionalKeymapPlatform(
  DesktopInteractionPlatform platform,
) => usesMetaModifier(platform)
    ? KeymapPlatform.macOS
    : platform == DesktopInteractionPlatform.windows ||
          platform == DesktopInteractionPlatform.webWindows
    ? KeymapPlatform.windows
    : KeymapPlatform.linux;
const _names = {
  'defaultStudio': 'Studio 默认',
  'jianyingStyle': '剪映风格',
  'premiereStyle': 'Premiere',
  'resolveStyle': 'DaVinci Resolve',
};
KeymapPreset selectedProfessionalKeymap(
  ProfessionalWorkbenchController c,
  KeymapPlatform platform,
) => const KeymapPresetCatalog().builtIn(
  _names.containsKey(c.data['keymap'])
      ? c.data['keymap'] as String
      : 'defaultStudio',
  platform: platform,
);
/// Inline keymap preset and conflict panel embeddable inside Settings without
/// opening a nested modal dialog.
class ProfessionalKeymapsInlinePanel extends StatelessWidget {
  const ProfessionalKeymapsInlinePanel({
    super.key,
    required this.controller,
    required this.platform,
  });

  final ProfessionalWorkbenchController controller;
  final DesktopInteractionPlatform platform;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller.session,
      builder: (context, _) {
        final p = professionalKeymapPlatform(platform),
            catalog = const KeymapPresetCatalog(),
            preset = selectedProfessionalKeymap(controller, p),
            conflicts = catalog.detectConflicts(preset);
        return Container(
          key: const Key('pro-keymap-inline-panel'),
          margin: const EdgeInsets.all(8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(EditingBayTokens.surfaceRaised),
            border: Border.all(color: const Color(EditingBayTokens.hairline)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '快捷键方案',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              DropdownButton<String>(
                key: const Key('pro-keymap-presets'),
                isExpanded: true,
                value: preset.id,
                items: [
                  for (final e in _names.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) {
                  if (v != null) {
                    controller.session.commitProfessional({
                      ...controller.data,
                      'keymap': v,
                    }, message: '快捷键方案：${_names[v]}');
                  }
                },
              ),
              Text(
                '冲突检测：${conflicts.length}',
                key: const Key('pro-keymap-conflicts'),
              ),
              const Text('未接通动作会明确提示，不冒充已执行；输入框保持防误触。原有未覆盖快捷键保留。'),
              for (final b in preset.bindings)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(b.description),
                  trailing: Text(catalog.displayLabel(b, p)),
                ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> showProfessionalKeymaps(
  BuildContext context,
  ProfessionalWorkbenchController c,
  DesktopInteractionPlatform platform,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('快捷键方案'),
    content: SizedBox(
      width: (MediaQuery.sizeOf(context).width - 64).clamp(240.0, 600.0),
      child: SingleChildScrollView(
        child: ProfessionalKeymapsInlinePanel(
          controller: c,
          platform: platform,
        ),
      ),
    ),
    actions: [
      TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(
            EditingBayTokens.minTouch,
            EditingBayTokens.minTouch,
          ),
        ),
        onPressed: () => Navigator.pop(context),
        child: const Text('关闭'),
      ),
    ],
  ),
);

/// Returns null for a nonmatching key. Exact modifiers prevent accidental edits.
String? professionalKeyAction(
  ProfessionalWorkbenchController c,
  KeyEvent event,
  DesktopInteractionPlatform platform, {
  required bool textFieldFocused,
}) {
  if (textFieldFocused || event is! KeyDownEvent || c.data['keymap'] == null) {
    return null;
  }
  final preset = selectedProfessionalKeymap(
        c,
        professionalKeymapPlatform(platform),
      ),
      h = HardwareKeyboard.instance;
  final key = event.logicalKey == LogicalKeyboardKey.space
      ? 'Space'
      : event.logicalKey.keyLabel;
  for (final binding in preset.bindings) {
    final mods = binding.modifiers, primaryMeta = usesMetaModifier(platform);
    final ctrl =
            mods.contains(KeyModifier.ctrl) ||
            (mods.contains(KeyModifier.primary) && !primaryMeta),
        meta =
            mods.contains(KeyModifier.meta) ||
            (mods.contains(KeyModifier.primary) && primaryMeta);
    if (binding.key.toLowerCase() == key.toLowerCase() &&
        h.isControlPressed == ctrl &&
        h.isMetaPressed == meta &&
        h.isAltPressed == mods.contains(KeyModifier.alt) &&
        h.isShiftPressed == mods.contains(KeyModifier.shift)) {
      return binding.actionId;
    }
  }
  return null;
}

DesktopShortcutId? professionalShortcut(String action) => switch (action) {
  'shuttleStop' => DesktopShortcutId.shuttlePause,
  'razor' || 'splitEdit' => DesktopShortcutId.split,
  'rippleDelete' => DesktopShortcutId.extractSelection,
  'delete' => DesktopShortcutId.deleteSelection,
  'zoomToFit' => DesktopShortcutId.zoomFit,
  'addMarker' => DesktopShortcutId.toggleMarker,
  'exportTimeline' => DesktopShortcutId.export,
  'rippleTrimIn' => DesktopShortcutId.trimInToHead,
  'rippleTrimOut' => DesktopShortcutId.trimOutToHead,
  'saveProject' => DesktopShortcutId.save,
  _ => DesktopShortcutId.values.where((id) => id.name == action).firstOrNull,
};
