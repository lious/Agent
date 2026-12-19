import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:studio_interchange/studio_interchange.dart';

import 'professional_workbench_controller.dart';
import 'desktop_interaction.dart';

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
Future<void> showProfessionalKeymaps(
  BuildContext context,
  ProfessionalWorkbenchController c,
  DesktopInteractionPlatform platform,
) => showDialog<void>(
  context: context,
  builder: (context) => AnimatedBuilder(
    animation: c.session,
    builder: (context, _) {
      final p = professionalKeymapPlatform(platform),
          catalog = const KeymapPresetCatalog(),
          preset = selectedProfessionalKeymap(c, p),
          conflicts = catalog.detectConflicts(preset);
      return AlertDialog(
        title: const Text('快捷键方案'),
        content: SizedBox(
          width: (MediaQuery.sizeOf(context).width - 64).clamp(240.0, 600.0),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                      c.session.commitProfessional({
                        ...c.data,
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
                    title: Text(b.description),
                    trailing: Text(catalog.displayLabel(b, p)),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      );
    },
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
