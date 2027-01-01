/// macOS / Linux / Windows / desktop-Web shortcut and pointer contracts.
/// This library does not import dart:io and can be used by Linux and Web.
/// It does not rewrite FoundationApp or claim I-055 / store / real-device
/// acceptance.
library;

import 'package:flutter/foundation.dart';
import 'package:studio_editor_ui/composer_drafts_pairing_desktop_4panels_i18n.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

/// Host platforms the desktop interaction map is defined for.
enum DesktopInteractionPlatform {
  macOS,
  linux,
  windows,
  webMacOS,
  webLinux,
  webWindows,
}

/// Official shortcut identifiers bound by [DesktopKeyRouter].
enum DesktopShortcutId {
  playPause,
  shuttleReverse,
  shuttlePause,
  shuttleForward,
  frameBack,
  frameForward,
  skipBack1s,
  skipForward1s,
  goStart,
  goEnd,
  markIn,
  markOut,
  undo,
  redo,
  split,
  deleteSelection,
  extractSelection,
  duplicateSelection,
  toggleSnapping,
  toggleMarker,
  trimInToHead,
  trimOutToHead,
  splitAll,
  selectAll,
  escape,
  save,
  export,
  newDraft,
  zoomIn,
  zoomOut,
  zoomFit,
  toggleCheatsheet,
  copy,
  paste,
  gotoPrevMarker,
  gotoNextMarker,
}

/// Returns true when the platform's primary modifier is Command/Meta.
bool usesMetaModifier(DesktopInteractionPlatform platform) =>
    platform == DesktopInteractionPlatform.macOS ||
    platform == DesktopInteractionPlatform.webMacOS;

/// Resolves the desktop interaction platform. [override] wins so tests can
/// exercise both the macOS (Cmd) and Linux/Windows (Ctrl) maps without
/// depending on the host. When [override] is omitted, Flutter's
/// [defaultTargetPlatform] is used, and [kIsWeb] (or [isWeb]) selects the
/// webMacOS / webLinux / webWindows variants so a browser running on macOS
/// still uses Command.
DesktopInteractionPlatform detectDesktopInteractionPlatform({
  DesktopInteractionPlatform? override,
  TargetPlatform? targetPlatform,
  bool? isWeb,
}) {
  if (override != null) return override;
  final web = isWeb ?? kIsWeb;
  final target = targetPlatform ?? defaultTargetPlatform;
  return switch (target) {
    TargetPlatform.macOS || TargetPlatform.iOS =>
      web
          ? DesktopInteractionPlatform.webMacOS
          : DesktopInteractionPlatform.macOS,
    TargetPlatform.windows =>
      web
          ? DesktopInteractionPlatform.webWindows
          : DesktopInteractionPlatform.windows,
    _ =>
      web
          ? DesktopInteractionPlatform.webLinux
          : DesktopInteractionPlatform.linux,
  };
}

/// True when [node] (or the primary focus) is inside an [EditableText].
bool isTextEditingFocus([FocusNode? node]) {
  final target = node ?? FocusManager.instance.primaryFocus;
  if (target == null || !target.hasFocus) return false;
  final context = target.context;
  if (context == null) return false;
  if (context.widget is EditableText) return true;
  return context.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// Human-readable modifier label used on buttons and the cheatsheet.
String primaryModifierLabel(DesktopInteractionPlatform platform) =>
    usesMetaModifier(platform) ? '⌘' : 'Ctrl';

/// Lookup table for the shortcut cheatsheet overlay.
final class DesktopShortcutSpec {
  const DesktopShortcutSpec({
    required this.id,
    required this.label,
    required this.macHint,
    required this.linuxHint,
  });

  final DesktopShortcutId id;
  final String label;
  final String macHint;
  final String linuxHint;

  String hintFor(DesktopInteractionPlatform platform) =>
      usesMetaModifier(platform) ? macHint : linuxHint;

  String localizedLabel(StudioUiLocale locale) =>
      ComposerDraftsPairingDesktop4PanelsI18n(
        locale,
      ).desktopShortcutLabelByName(id.name, label);
}

const officialDesktopShortcutSpecs = <DesktopShortcutSpec>[
  DesktopShortcutSpec(
    id: DesktopShortcutId.toggleSnapping,
    label: ComposerDraftsPairingDesktop4PanelsI18n.zhShortcutToggleSnapping,
    macHint: 'N',
    linuxHint: 'N',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.toggleMarker,
    label: ComposerDraftsPairingDesktop4PanelsI18n.zhShortcutToggleMarker,
    macHint: 'M',
    linuxHint: 'M',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.trimInToHead,
    label: ComposerDraftsPairingDesktop4PanelsI18n.zhShortcutTrimInToHead,
    macHint: '[',
    linuxHint: '[',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.trimOutToHead,
    label: ComposerDraftsPairingDesktop4PanelsI18n.zhShortcutTrimOutToHead,
    macHint: ']',
    linuxHint: ']',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.splitAll,
    label: ComposerDraftsPairingDesktop4PanelsI18n.zhShortcutSplitAll,
    macHint: '⌘⇧B',
    linuxHint: 'Ctrl+Shift+B',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.playPause,
    label: 'Play / pause',
    macHint: 'Space',
    linuxHint: 'Space',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.shuttleReverse,
    label: 'Shuttle reverse',
    macHint: 'J',
    linuxHint: 'J',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.shuttlePause,
    label: 'Shuttle pause',
    macHint: 'K',
    linuxHint: 'K',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.shuttleForward,
    label: 'Shuttle forward',
    macHint: 'L',
    linuxHint: 'L',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.frameBack,
    label: 'Previous frame',
    macHint: '←',
    linuxHint: '←',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.frameForward,
    label: 'Next frame',
    macHint: '→',
    linuxHint: '→',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.skipBack1s,
    label: 'Skip back 1s',
    macHint: 'Shift+←',
    linuxHint: 'Shift+←',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.skipForward1s,
    label: 'Skip forward 1s',
    macHint: 'Shift+→',
    linuxHint: 'Shift+→',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.goStart,
    label: 'Go to start',
    macHint: 'Home',
    linuxHint: 'Home',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.goEnd,
    label: 'Go to end',
    macHint: 'End',
    linuxHint: 'End',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.markIn,
    label: 'Mark in',
    macHint: 'I',
    linuxHint: 'I',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.markOut,
    label: 'Mark out',
    macHint: 'O',
    linuxHint: 'O',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.undo,
    label: 'Undo',
    macHint: '⌘Z',
    linuxHint: 'Ctrl+Z',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.redo,
    label: 'Redo',
    macHint: '⌘Shift+Z',
    linuxHint: 'Ctrl+Shift+Z or Ctrl+Y',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.split,
    label: 'Split at playhead',
    macHint: '⌘B or S',
    linuxHint: 'Ctrl+B or S',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.deleteSelection,
    label: 'Delete selected clips',
    macHint: 'Delete / Backspace',
    linuxHint: 'Delete / Backspace',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.selectAll,
    label: 'Select all clips',
    macHint: '⌘A',
    linuxHint: 'Ctrl+A',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.escape,
    label: 'Clear selection / close overlay',
    macHint: 'Esc',
    linuxHint: 'Esc',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.save,
    label: 'Save snapshot',
    macHint: '⌘S',
    linuxHint: 'Ctrl+S',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.export,
    label: 'Export',
    macHint: '⌘E',
    linuxHint: 'Ctrl+E',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.newDraft,
    label: 'New draft',
    macHint: '⌘N',
    linuxHint: 'Ctrl+N',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.zoomIn,
    label: 'Zoom in timeline',
    macHint: '⌘=',
    linuxHint: 'Ctrl+=',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.zoomOut,
    label: 'Zoom out timeline',
    macHint: '⌘-',
    linuxHint: 'Ctrl+-',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.zoomFit,
    label: 'Fit timeline',
    macHint: '⌘0',
    linuxHint: 'Ctrl+0',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.toggleCheatsheet,
    label: 'Shortcut cheatsheet',
    macHint: '? or ⌘/',
    linuxHint: '? or Ctrl+/',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.copy,
    label: ComposerDraftsPairingDesktop4PanelsI18n.zhShortcutCopySelection,
    macHint: '⌘C',
    linuxHint: 'Ctrl+C',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.paste,
    label: ComposerDraftsPairingDesktop4PanelsI18n.zhShortcutPasteAtPlayhead,
    macHint: '⌘V',
    linuxHint: 'Ctrl+V',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.gotoPrevMarker,
    label: ComposerDraftsPairingDesktop4PanelsI18n.zhShortcutPrevMarker,
    macHint: '⌥M',
    linuxHint: 'Alt+M',
  ),
  DesktopShortcutSpec(
    id: DesktopShortcutId.gotoNextMarker,
    label: ComposerDraftsPairingDesktop4PanelsI18n.zhShortcutNextMarker,
    macHint: '⇧M',
    linuxHint: 'Shift+M',
  ),
];

/// Maps a key event to a [DesktopShortcutId] without performing it.
final class DesktopKeyRouter {
  const DesktopKeyRouter();

  LogicalKeyboardKey primaryModifierKey(DesktopInteractionPlatform platform) =>
      usesMetaModifier(platform)
      ? LogicalKeyboardKey.meta
      : LogicalKeyboardKey.control;

  bool isPrimaryModifierPressed(
    DesktopInteractionPlatform platform, {
    bool? metaOverride,
    bool? controlOverride,
  }) {
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    final meta =
        metaOverride ??
        (keys.contains(LogicalKeyboardKey.meta) ||
            keys.contains(LogicalKeyboardKey.metaLeft) ||
            keys.contains(LogicalKeyboardKey.metaRight));
    final control =
        controlOverride ??
        (keys.contains(LogicalKeyboardKey.control) ||
            keys.contains(LogicalKeyboardKey.controlLeft) ||
            keys.contains(LogicalKeyboardKey.controlRight));
    return usesMetaModifier(platform) ? meta : control;
  }

  /// Single-key edit/transport shortcuts that must not fire in a text field.
  static const textFieldBlockedSingleKeys = <DesktopShortcutId>{
    DesktopShortcutId.playPause,
    DesktopShortcutId.shuttleReverse,
    DesktopShortcutId.shuttlePause,
    DesktopShortcutId.shuttleForward,
    DesktopShortcutId.split, // bare S
    DesktopShortcutId.markIn,
    DesktopShortcutId.markOut,
    DesktopShortcutId.deleteSelection,
    DesktopShortcutId.extractSelection,
    DesktopShortcutId.duplicateSelection,
    DesktopShortcutId.toggleSnapping,
    DesktopShortcutId.toggleMarker,
    DesktopShortcutId.trimInToHead,
    DesktopShortcutId.trimOutToHead,
    DesktopShortcutId.splitAll,
    DesktopShortcutId.toggleCheatsheet, // bare ?
    DesktopShortcutId.gotoPrevMarker,
    DesktopShortcutId.gotoNextMarker,
  };

  /// Modifier shortcuts that would steal text-editing (undo / select all).
  static const textFieldBlockedModifierKeys = <DesktopShortcutId>{
    DesktopShortcutId.undo,
    DesktopShortcutId.redo,
    DesktopShortcutId.selectAll,
    DesktopShortcutId.deleteSelection,
    DesktopShortcutId.extractSelection,
    DesktopShortcutId.duplicateSelection,
    DesktopShortcutId.toggleSnapping,
    DesktopShortcutId.toggleMarker,
    DesktopShortcutId.trimInToHead,
    DesktopShortcutId.trimOutToHead,
    DesktopShortcutId.splitAll,
    DesktopShortcutId.copy,
    DesktopShortcutId.paste,
    DesktopShortcutId.gotoPrevMarker,
    DesktopShortcutId.gotoNextMarker,
  };

  DesktopShortcutId? resolve({
    required LogicalKeyboardKey key,
    required DesktopInteractionPlatform platform,
    bool shift = false,
    bool primaryModifier = false,
    bool control = false,
    bool alt = false,
    bool textFieldFocused = false,
    bool isRepeat = false,
  }) {
    final id = _raw(
      key: key,
      platform: platform,
      shift: shift,
      primaryModifier: primaryModifier,
      control: control,
      alt: alt,
    );
    if (id == null) return null;
    if (isRepeat && !_repeats.contains(id)) return null;
    if (textFieldFocused) {
      final singleKey = !primaryModifier && !control;
      if (singleKey && textFieldBlockedSingleKeys.contains(id)) return null;
      if (textFieldBlockedModifierKeys.contains(id)) return null;
    }
    return id;
  }

  DesktopShortcutId? resolveKeyEvent(
    KeyEvent event, {
    required DesktopInteractionPlatform platform,
    bool textFieldFocused = false,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return null;
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    final shift =
        keys.contains(LogicalKeyboardKey.shift) ||
        keys.contains(LogicalKeyboardKey.shiftLeft) ||
        keys.contains(LogicalKeyboardKey.shiftRight) ||
        event.logicalKey == LogicalKeyboardKey.shift ||
        event.logicalKey == LogicalKeyboardKey.shiftLeft ||
        event.logicalKey == LogicalKeyboardKey.shiftRight;
    final meta =
        keys.contains(LogicalKeyboardKey.meta) ||
        keys.contains(LogicalKeyboardKey.metaLeft) ||
        keys.contains(LogicalKeyboardKey.metaRight);
    final control =
        keys.contains(LogicalKeyboardKey.control) ||
        keys.contains(LogicalKeyboardKey.controlLeft) ||
        keys.contains(LogicalKeyboardKey.controlRight);
    if (meta &&
        control &&
        (event.logicalKey == LogicalKeyboardKey.keyC ||
            event.logicalKey == LogicalKeyboardKey.keyV)) {
      return null;
    }
    return resolve(
      key: event.logicalKey,
      platform: platform,
      shift: shift,
      primaryModifier: usesMetaModifier(platform) ? meta : control,
      control: control,
      alt: HardwareKeyboard.instance.isAltPressed,
      textFieldFocused: textFieldFocused,
      isRepeat: event is KeyRepeatEvent,
    );
  }

  static const _repeats = <DesktopShortcutId>{
    DesktopShortcutId.frameBack,
    DesktopShortcutId.frameForward,
    DesktopShortcutId.skipBack1s,
    DesktopShortcutId.skipForward1s,
    DesktopShortcutId.shuttleReverse,
    DesktopShortcutId.shuttleForward,
    DesktopShortcutId.zoomIn,
    DesktopShortcutId.zoomOut,
  };

  DesktopShortcutId? _raw({
    required LogicalKeyboardKey key,
    required DesktopInteractionPlatform platform,
    required bool shift,
    required bool primaryModifier,
    required bool control,
    bool alt = false,
  }) {
    if (key == LogicalKeyboardKey.escape) return DesktopShortcutId.escape;

    if (primaryModifier) {
      if (key == LogicalKeyboardKey.keyC) {
        return shift || alt ? null : DesktopShortcutId.copy;
      }
      if (key == LogicalKeyboardKey.keyV) {
        return shift || alt ? null : DesktopShortcutId.paste;
      }
      if (key == LogicalKeyboardKey.keyZ) {
        return shift ? DesktopShortcutId.redo : DesktopShortcutId.undo;
      }
      if (key == LogicalKeyboardKey.keyY && control) {
        return DesktopShortcutId.redo;
      }
      if (key == LogicalKeyboardKey.keyD) {
        return DesktopShortcutId.duplicateSelection;
      }
      if (key == LogicalKeyboardKey.keyB) {
        return shift ? DesktopShortcutId.splitAll : DesktopShortcutId.split;
      }
      if (key == LogicalKeyboardKey.keyA) return DesktopShortcutId.selectAll;
      if (key == LogicalKeyboardKey.keyS) return DesktopShortcutId.save;
      if (key == LogicalKeyboardKey.keyE) return DesktopShortcutId.export;
      if (key == LogicalKeyboardKey.keyN) return DesktopShortcutId.newDraft;
      if (key == LogicalKeyboardKey.digit0 ||
          key == LogicalKeyboardKey.numpad0) {
        return DesktopShortcutId.zoomFit;
      }
      if (key == LogicalKeyboardKey.equal ||
          key == LogicalKeyboardKey.numpadAdd ||
          key == LogicalKeyboardKey.add) {
        return DesktopShortcutId.zoomIn;
      }
      if (key == LogicalKeyboardKey.minus ||
          key == LogicalKeyboardKey.numpadSubtract) {
        return DesktopShortcutId.zoomOut;
      }
      if (key == LogicalKeyboardKey.slash) {
        return DesktopShortcutId.toggleCheatsheet;
      }
    }

    // Ctrl+Y is documented for Linux/Windows and also accepted with Control
    // even when the primary modifier is Command.
    if (control && key == LogicalKeyboardKey.keyY) {
      return DesktopShortcutId.redo;
    }

    if (primaryModifier) return null;

    if (key == LogicalKeyboardKey.space) return DesktopShortcutId.playPause;
    if (key == LogicalKeyboardKey.keyJ) {
      return DesktopShortcutId.shuttleReverse;
    }
    if (key == LogicalKeyboardKey.keyK) return DesktopShortcutId.shuttlePause;
    if (key == LogicalKeyboardKey.keyL) {
      return DesktopShortcutId.shuttleForward;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      return shift ? DesktopShortcutId.skipBack1s : DesktopShortcutId.frameBack;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      return shift
          ? DesktopShortcutId.skipForward1s
          : DesktopShortcutId.frameForward;
    }
    if (key == LogicalKeyboardKey.home) return DesktopShortcutId.goStart;
    if (key == LogicalKeyboardKey.end) return DesktopShortcutId.goEnd;
    if (key == LogicalKeyboardKey.keyI) return DesktopShortcutId.markIn;
    if (key == LogicalKeyboardKey.keyO) return DesktopShortcutId.markOut;
    if (key == LogicalKeyboardKey.keyN) return DesktopShortcutId.toggleSnapping;
    if (key == LogicalKeyboardKey.keyM) {
      if (alt && shift) return null;
      if (alt) return DesktopShortcutId.gotoPrevMarker;
      if (shift) return DesktopShortcutId.gotoNextMarker;
      return DesktopShortcutId.toggleMarker;
    }
    if (key == LogicalKeyboardKey.bracketLeft) {
      return DesktopShortcutId.trimInToHead;
    }
    if (key == LogicalKeyboardKey.bracketRight) {
      return DesktopShortcutId.trimOutToHead;
    }
    if (key == LogicalKeyboardKey.keyS) return DesktopShortcutId.split;
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      return shift
          ? DesktopShortcutId.extractSelection
          : DesktopShortcutId.deleteSelection;
    }
    if (key == LogicalKeyboardKey.slash && shift ||
        key == LogicalKeyboardKey.question) {
      return DesktopShortcutId.toggleCheatsheet;
    }
    return null;
  }
}

/// Pointer / wheel intents that the workbench applies to the timeline.
enum DesktopPointerIntent { zoomTimeline, panTimeline, none }

final class DesktopPointerRouter {
  const DesktopPointerRouter();

  DesktopPointerIntent resolveScroll({
    required bool primaryModifier,
    required bool shift,
  }) {
    if (primaryModifier) return DesktopPointerIntent.zoomTimeline;
    if (shift) return DesktopPointerIntent.panTimeline;
    return DesktopPointerIntent.none;
  }

  DesktopPointerIntent resolvePointerScroll(
    PointerScrollEvent event, {
    required DesktopInteractionPlatform platform,
  }) {
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    final meta =
        keys.contains(LogicalKeyboardKey.meta) ||
        keys.contains(LogicalKeyboardKey.metaLeft) ||
        keys.contains(LogicalKeyboardKey.metaRight);
    final control =
        keys.contains(LogicalKeyboardKey.control) ||
        keys.contains(LogicalKeyboardKey.controlLeft) ||
        keys.contains(LogicalKeyboardKey.controlRight);
    final shift =
        keys.contains(LogicalKeyboardKey.shift) ||
        keys.contains(LogicalKeyboardKey.shiftLeft) ||
        keys.contains(LogicalKeyboardKey.shiftRight);
    // PointerScrollEvent does not carry modifiers; read the keyboard.
    return resolveScroll(
      primaryModifier: usesMetaModifier(platform) ? meta : control,
      shift: shift,
    );
  }
}

/// Pure-technical LTR keycap/action-id badge for a desktop shortcut spec.
/// Keeps technical shortcut tokens LTR under Arabic RTL without wrapping natural language.
class DesktopShortcutTechnicalBadge extends StatelessWidget {
  const DesktopShortcutTechnicalBadge({
    required this.spec,
    this.platform = DesktopInteractionPlatform.linux,
    super.key,
  });

  final DesktopShortcutSpec spec;
  final DesktopInteractionPlatform platform;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return Directionality(
      key: const Key('x54_desktop_interaction_technical_ltr'),
      textDirection: TextDirection.ltr,
      child: Text(
        '${spec.id.name} · ${spec.hintFor(platform)}',
        style: TextStyle(
          color: Color(palette.textSecondary),
          fontSize: 11,
        ),
      ),
    );
  }
}
