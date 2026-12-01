/// Keyboard shortcut registry for play/pause, undo/redo, panel focus,
/// locale cycling, and high-contrast toggle.
library;

enum EditorShortcut {
  playPause,
  undo,
  redo,
  focusPanels,
  switchLocale,
  toggleContrast,
}

final class ShortcutBinding {
  const ShortcutBinding({
    required this.action,
    required this.messageKey,
    required this.keyLabel,
  });

  final EditorShortcut action;
  final String messageKey;
  final String keyLabel;
}

final class EditorShortcutRegistry {
  EditorShortcutRegistry();

  static const bindings = <ShortcutBinding>[
    ShortcutBinding(
      action: EditorShortcut.playPause,
      messageKey: 'shortcut.playPause',
      keyLabel: 'Space',
    ),
    ShortcutBinding(
      action: EditorShortcut.undo,
      messageKey: 'shortcut.undo',
      keyLabel: 'Ctrl+Z',
    ),
    ShortcutBinding(
      action: EditorShortcut.redo,
      messageKey: 'shortcut.redo',
      keyLabel: 'Ctrl+Shift+Z',
    ),
    ShortcutBinding(
      action: EditorShortcut.focusPanels,
      messageKey: 'shortcut.focusPanels',
      keyLabel: 'F6',
    ),
    ShortcutBinding(
      action: EditorShortcut.switchLocale,
      messageKey: 'shortcut.switchLocale',
      keyLabel: 'Ctrl+Shift+L',
    ),
    ShortcutBinding(
      action: EditorShortcut.toggleContrast,
      messageKey: 'shortcut.toggleContrast',
      keyLabel: 'Ctrl+Shift+H',
    ),
  ];

  final List<EditorShortcut> invoked = [];

  void invoke(EditorShortcut action) {
    invoked.add(action);
  }
}
