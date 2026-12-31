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

const _catalog = KeymapPresetCatalog();

// ---------------------------------------------------------------------------
// Canonical key names (R5 9.5)
// ---------------------------------------------------------------------------

const _namedKeys = <String>{
  'Space',
  'ArrowLeft',
  'ArrowRight',
  'ArrowUp',
  'ArrowDown',
  'Backspace',
  'Delete',
  'Home',
  'End',
  'Escape',
  'Enter',
  'Tab',
  'F1',
  'F2',
  'F3',
  'F4',
  'F5',
  'F6',
  'F7',
  'F8',
  'F9',
  'F10',
  'F11',
  'F12',
};

const _punctuationKeys = <String>{'[', ']', '-', '=', ',', '.', '/'};

/// Normalizes a stored or typed key name to the canonical key name.
String canonicalKeyName(String key) {
  if (key == ' ') return 'Space';
  final trimmed = key.trim();
  if (trimmed.length == 1) return trimmed.toUpperCase();
  final compact = trimmed.replaceAll(' ', '').toLowerCase();
  for (final named in _namedKeys) {
    if (named.toLowerCase() == compact) return named;
  }
  if (compact == 'esc') return 'Escape';
  if (compact == 'return') return 'Enter';
  if (compact == 'del') return 'Delete';
  return trimmed;
}

/// Maps a [LogicalKeyboardKey] to the canonical key name, never using the
/// platform dependent display label for named keys.
String? canonicalKeyForLogical(LogicalKeyboardKey key) {
  if (key == LogicalKeyboardKey.space) return 'Space';
  if (key == LogicalKeyboardKey.arrowLeft) return 'ArrowLeft';
  if (key == LogicalKeyboardKey.arrowRight) return 'ArrowRight';
  if (key == LogicalKeyboardKey.arrowUp) return 'ArrowUp';
  if (key == LogicalKeyboardKey.arrowDown) return 'ArrowDown';
  if (key == LogicalKeyboardKey.backspace) return 'Backspace';
  if (key == LogicalKeyboardKey.delete) return 'Delete';
  if (key == LogicalKeyboardKey.home) return 'Home';
  if (key == LogicalKeyboardKey.end) return 'End';
  if (key == LogicalKeyboardKey.escape) return 'Escape';
  if (key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter) {
    return 'Enter';
  }
  if (key == LogicalKeyboardKey.tab) return 'Tab';
  const fKeys = [
    LogicalKeyboardKey.f1,
    LogicalKeyboardKey.f2,
    LogicalKeyboardKey.f3,
    LogicalKeyboardKey.f4,
    LogicalKeyboardKey.f5,
    LogicalKeyboardKey.f6,
    LogicalKeyboardKey.f7,
    LogicalKeyboardKey.f8,
    LogicalKeyboardKey.f9,
    LogicalKeyboardKey.f10,
    LogicalKeyboardKey.f11,
    LogicalKeyboardKey.f12,
  ];
  for (var i = 0; i < fKeys.length; i++) {
    if (key == fKeys[i]) return 'F${i + 1}';
  }
  if (key == LogicalKeyboardKey.bracketLeft) return '[';
  if (key == LogicalKeyboardKey.bracketRight) return ']';
  if (key == LogicalKeyboardKey.minus) return '-';
  if (key == LogicalKeyboardKey.equal) return '=';
  if (key == LogicalKeyboardKey.comma) return ',';
  if (key == LogicalKeyboardKey.period) return '.';
  if (key == LogicalKeyboardKey.slash) return '/';
  const letters = 'abcdefghijklmnopqrstuvwxyz';
  for (var i = 0; i < letters.length; i++) {
    if (key.keyId == LogicalKeyboardKey.keyA.keyId + i) {
      return letters[i].toUpperCase();
    }
  }
  for (var i = 0; i <= 9; i++) {
    if (key.keyId == LogicalKeyboardKey.digit0.keyId + i) return '$i';
  }
  final label = key.keyLabel;
  if (label.length == 1) {
    final lower = label.toLowerCase();
    if (letters.contains(lower) ||
        RegExp(r'[0-9]').hasMatch(lower) ||
        _punctuationKeys.contains(lower)) {
      return lower.toUpperCase();
    }
  }
  return null;
}

bool _isModifierKey(LogicalKeyboardKey key) =>
    key == LogicalKeyboardKey.shift ||
    key == LogicalKeyboardKey.shiftLeft ||
    key == LogicalKeyboardKey.shiftRight ||
    key == LogicalKeyboardKey.control ||
    key == LogicalKeyboardKey.controlLeft ||
    key == LogicalKeyboardKey.controlRight ||
    key == LogicalKeyboardKey.meta ||
    key == LogicalKeyboardKey.metaLeft ||
    key == LogicalKeyboardKey.metaRight ||
    key == LogicalKeyboardKey.alt ||
    key == LogicalKeyboardKey.altLeft ||
    key == LogicalKeyboardKey.altRight ||
    key == LogicalKeyboardKey.capsLock ||
    key == LogicalKeyboardKey.fn;

// ---------------------------------------------------------------------------
// Chords in storage form (R5 12.1)
// ---------------------------------------------------------------------------

/// Storage form of a chord: sorted modifier names plus canonical key.
/// [KeyModifier.primary] stays `primary`.
String storedChord(String key, Iterable<KeyModifier> modifiers) {
  final mods = modifiers.map((m) => m.name).toSet().toList()..sort();
  return [...mods, canonicalKeyName(key)].join('+');
}

String storedChordOf(KeyBinding binding) =>
    storedChord(binding.key, binding.modifiers);

({Set<KeyModifier> modifiers, String key})? parseStoredChord(String chord) {
  final parts = chord.split('+');
  if (parts.isEmpty) return null;
  final key = parts.removeLast();
  if (key.isEmpty) return null;
  final mods = <KeyModifier>{};
  for (final p in parts) {
    final m = KeyModifier.values.where((v) => v.name == p).firstOrNull;
    if (m == null) return null;
    mods.add(m);
  }
  return (modifiers: mods, key: canonicalKeyName(key));
}

Set<KeyModifier> _resolve(Set<KeyModifier> mods, KeymapPlatform platform) {
  final resolved = <KeyModifier>{};
  for (final m in mods) {
    if (m == KeyModifier.primary) {
      resolved.add(
        platform == KeymapPlatform.macOS ? KeyModifier.meta : KeyModifier.ctrl,
      );
    } else {
      resolved.add(m);
    }
  }
  return resolved;
}

/// Resolved identity used for matching and conflict detection. Ignores context.
String _resolvedId(String key, Set<KeyModifier> mods, KeymapPlatform platform) {
  final names = _resolve(mods, platform).map((m) => m.name).toList()..sort();
  return '${names.join('+')}+${canonicalKeyName(key).toLowerCase()}';
}

String _resolvedIdOf(KeyBinding b, KeymapPlatform platform) =>
    _resolvedId(b.key, b.modifiers, platform);

// ---------------------------------------------------------------------------
// Project data access
// ---------------------------------------------------------------------------

bool _nonEmptyList(Object? v) => v is List && v.isNotEmpty;

bool _hasCustom(Object? v) => v is Map && v.isNotEmpty;

/// R5 9.1: the professional keymap takes over when `keymap` is set, or when
/// overrides or a custom preset exist.
bool professionalKeymapTakesOver(Map<String, dynamic> data) =>
    data['keymap'] != null ||
    _nonEmptyList(data['keymapOverrides']) ||
    _hasCustom(data['keymapCustomPreset']);

String _presetIdOf(Map<String, dynamic> data) =>
    _names.containsKey(data['keymap'])
    ? data['keymap'] as String
    : 'defaultStudio';

class _OverrideParse {
  _OverrideParse(this.overrides, this.ignored);
  final List<KeymapOverride> overrides;
  final int ignored;
}

_OverrideParse _parseOverrides(Object? raw) {
  final out = <KeymapOverride>[];
  var ignored = 0;
  if (raw == null) return _OverrideParse(out, 0);
  if (raw is! List) return _OverrideParse(out, 1);
  for (final item in raw) {
    if (item is! Map) {
      ignored++;
      continue;
    }
    final map = Map<String, Object?>.from(item);
    final op = map['op'];
    final actionId = map['actionId'];
    final context = map['context'] is String
        ? map['context'] as String
        : 'global';
    if (actionId is! String || actionId.isEmpty) {
      ignored++;
      continue;
    }
    if (op == 'remove') {
      out.add(KeymapOverride.remove(actionId: actionId, context: context));
      continue;
    }
    if (op == 'reset') {
      out.add(KeymapOverride.reset(actionId: actionId, context: context));
      continue;
    }
    if (op != 'set') {
      ignored++;
      continue;
    }
    final key = map['key'];
    if (key is! String || key.isEmpty) {
      ignored++;
      continue;
    }
    final mods = <KeyModifier>{};
    var bad = false;
    final rawMods = map['modifiers'];
    if (rawMods != null && rawMods is! List) bad = true;
    if (rawMods is List) {
      for (final m in rawMods) {
        final found = m is String
            ? KeyModifier.values.where((v) => v.name == m).firstOrNull
            : null;
        if (found == null) {
          bad = true;
          break;
        }
        mods.add(found);
      }
    }
    if (bad) {
      ignored++;
      continue;
    }
    out.add(
      KeymapOverride.set(
        KeyBinding(
          actionId: actionId,
          key: canonicalKeyName(key),
          modifiers: mods,
          context: context,
          description: map['description'] is String
              ? map['description'] as String
              : '',
        ),
      ),
    );
  }
  return _OverrideParse(out, ignored);
}

/// Number of damaged override entries that are ignored.
int ignoredProfessionalKeymapOverrides(ProfessionalWorkbenchController c) =>
    _parseOverrides(c.data['keymapOverrides']).ignored;

KeymapPreset? _customBase(Object? raw, KeymapPlatform platform) {
  if (raw is! Map || raw.isEmpty) return null;
  try {
    final json = Map<String, Object?>.from(raw);
    final bindings = <KeyBinding>[];
    final rawBindings = json['bindings'];
    if (rawBindings is! List) return null;
    for (final item in rawBindings) {
      if (item is! Map) return null;
      final b = KeyBinding.fromJson(Map<String, Object?>.from(item));
      bindings.add(
        KeyBinding(
          actionId: b.actionId,
          key: canonicalKeyName(b.key),
          modifiers: b.modifiers,
          context: b.context,
          description: b.description,
        ),
      );
    }
    return KeymapPreset(
      id: json['id'] is String ? json['id'] as String : 'custom',
      name: json['name'] is String ? json['name'] as String : 'Custom',
      // Adapt the platform field so primary maps to the current platform.
      platform: platform,
      bindings: bindings,
      basePreset:
          json['basePreset'] is String && _names.containsKey(json['basePreset'])
          ? json['basePreset'] as String
          : null,
    );
  } catch (_) {
    return null;
  }
}

/// Base scheme: imported custom preset when valid, otherwise the built-in.
KeymapPreset professionalKeymapBase(
  ProfessionalWorkbenchController c,
  KeymapPlatform platform,
) =>
    _customBase(c.data['keymapCustomPreset'], platform) ??
    _catalog.builtIn(_presetIdOf(c.data), platform: platform);

/// Whether the current base comes from an imported custom preset.
bool professionalKeymapUsesCustomPreset(
  ProfessionalWorkbenchController c,
  KeymapPlatform platform,
) => _customBase(c.data['keymapCustomPreset'], platform) != null;

KeymapPreset selectedProfessionalKeymap(
  ProfessionalWorkbenchController c,
  KeymapPlatform platform,
) {
  final base = professionalKeymapBase(c, platform);
  final overrides = _parseOverrides(c.data['keymapOverrides']).overrides;
  if (overrides.isEmpty) return base;
  return _catalog.applyOverrides(base, overrides);
}

List<String> professionalSuppressedChords(ProfessionalWorkbenchController c) {
  final raw = c.data['keymapSuppressedChords'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is String && parseStoredChord(item) != null) item,
  ];
}

// ---------------------------------------------------------------------------
// Conflicts ignoring context (R5 9.3)
// ---------------------------------------------------------------------------

class ProfessionalKeymapConflict {
  const ProfessionalKeymapConflict({
    required this.label,
    required this.actionIds,
    required this.resolvedId,
  });
  final String label;
  final List<String> actionIds;
  final String resolvedId;
}

List<ProfessionalKeymapConflict> professionalKeymapConflicts(
  KeymapPreset preset,
  KeymapPlatform platform,
) {
  final groups = <String, List<KeyBinding>>{};
  for (final b in preset.bindings) {
    groups.putIfAbsent(_resolvedIdOf(b, platform), () => []).add(b);
  }
  final out = <ProfessionalKeymapConflict>[];
  for (final e in groups.entries) {
    final actions = e.value.map((b) => b.actionId).toSet().toList()..sort();
    if (actions.length < 2) continue;
    out.add(
      ProfessionalKeymapConflict(
        label: _catalog.displayLabel(e.value.first, platform),
        actionIds: actions,
        resolvedId: e.key,
      ),
    );
  }
  out.sort((a, b) => a.resolvedId.compareTo(b.resolvedId));
  return out;
}

// ---------------------------------------------------------------------------
// Reserved keys (R5 4.3)
// ---------------------------------------------------------------------------

String? professionalReservedKeyReason(
  String key,
  Set<KeyModifier> modifiers,
  DesktopInteractionPlatform platform,
) {
  final p = professionalKeymapPlatform(platform);
  final k = canonicalKeyName(key);
  final mods = _resolve(modifiers, p);
  final label = _catalog.displayLabel(
    KeyBinding(actionId: '', key: k, modifiers: modifiers),
    p,
  );
  String reason() => '$label 为系统/浏览器保留键，无法绑定';
  final onlyShiftOrNone =
      mods.isEmpty || (mods.length == 1 && mods.contains(KeyModifier.shift));
  if (onlyShiftOrNone && (k == 'Tab' || k == 'Escape' || k == 'Enter')) {
    return reason();
  }
  if (k == 'F12') return reason();
  if (p == KeymapPlatform.macOS) {
    const metaKeys = {'Q', 'W', 'H', 'M', 'Tab', 'Space', 'T', 'N', 'L'};
    if (mods.length == 1 &&
        mods.contains(KeyModifier.meta) &&
        metaKeys.contains(k)) {
      return reason();
    }
  } else {
    const ctrlKeys = {'W', 'Q', 'T', 'N', 'L', 'Tab'};
    if (mods.length == 1 &&
        mods.contains(KeyModifier.ctrl) &&
        ctrlKeys.contains(k)) {
      return reason();
    }
    if (mods.length == 1 &&
        mods.contains(KeyModifier.alt) &&
        (k == 'F4' || k == 'Tab')) {
      return reason();
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
// Mutations: each is one commitProfessional (R5 3.6)
// ---------------------------------------------------------------------------

Map<String, Object?> _overrideMap(
  String op,
  String actionId,
  String context, {
  String? key,
  Set<KeyModifier>? modifiers,
  String? description,
}) => {
  'op': op,
  'actionId': actionId,
  'context': context,
  if (key != null) 'key': key,
  if (modifiers != null)
    'modifiers': (modifiers.map((m) => m.name).toList()..sort()),
  if (description != null && description.isNotEmpty) 'description': description,
};

List<Map<String, Object?>> _rawOverrides(Map<String, dynamic> data) {
  final raw = data['keymapOverrides'];
  if (raw is! List) return [];
  return [
    for (final item in raw)
      if (item is Map) Map<String, Object?>.from(item),
  ];
}

bool _sameTarget(Map<String, Object?> o, String actionId, String context) =>
    o['actionId'] == actionId &&
    ((o['context'] is String ? o['context'] : 'global') == context);

/// Adds the chords of [bindings] to [into] in storage form.
void _mergeChords(List<String> into, Iterable<KeyBinding> bindings) {
  for (final b in bindings) {
    final chord = storedChordOf(b);
    if (!into.contains(chord)) into.add(chord);
  }
}

/// Prepares the next data for a keymap mutation: marks takeover and seeds the
/// suppressed list with the chords of the base and effective scheme before the
/// change (R5 9.1, 11). Before takeover the effective scheme is the default
/// built-in, which is what the user saw.
({Map<String, dynamic> next, List<String> suppressed}) _beginMutation(
  ProfessionalWorkbenchController c,
  KeymapPlatform platform, {
  bool seedCurrent = true,
}) {
  final suppressed = [...professionalSuppressedChords(c)];
  // A preset switch on a project the professional scheme has not taken over
  // starts from the router path, so the implicit default base was never
  // occupied by the professional scheme and is not seeded.
  if (seedCurrent || professionalKeymapTakesOver(c.data)) {
    _mergeChords(suppressed, professionalKeymapBase(c, platform).bindings);
    _mergeChords(suppressed, selectedProfessionalKeymap(c, platform).bindings);
  }
  final next = <String, dynamic>{...c.data};
  if (next['keymap'] == null) next['keymap'] = 'defaultStudio';
  return (next: next, suppressed: suppressed);
}

void _commit(
  ProfessionalWorkbenchController c,
  Map<String, dynamic> next,
  List<String> suppressed,
  String message,
) {
  next['keymapSuppressedChords'] = suppressed;
  c.session.commitProfessional(next, message: message);
}

class ProfessionalKeymapEditResult {
  const ProfessionalKeymapEditResult._(
    this.ok, {
    this.error,
    this.conflicts = const [],
  });
  final bool ok;
  final String? error;
  final List<KeyBinding> conflicts;
  bool get needsReplace => conflicts.isNotEmpty;
}

/// Binds [actionId]/[context] to [key] + [modifiers] (storage form).
/// When other actions use the same chord (ignoring context) and [replace] is
/// false, nothing is written and the conflicting bindings are returned.
ProfessionalKeymapEditResult setProfessionalKeyBinding(
  ProfessionalWorkbenchController c,
  DesktopInteractionPlatform platform, {
  required String actionId,
  String context = 'global',
  required String key,
  Set<KeyModifier> modifiers = const {},
  bool replace = false,
}) {
  final p = professionalKeymapPlatform(platform);
  final canonical = canonicalKeyName(key);
  if (canonical.isEmpty) {
    return const ProfessionalKeymapEditResult._(false, error: '请选择键名');
  }
  final reserved = professionalReservedKeyReason(
    canonical,
    modifiers,
    platform,
  );
  if (reserved != null) {
    return ProfessionalKeymapEditResult._(false, error: reserved);
  }
  final effective = selectedProfessionalKeymap(c, p);
  final target = _resolvedId(canonical, modifiers, p);
  final conflicts = [
    for (final b in effective.bindings)
      if (_resolvedIdOf(b, p) == target &&
          !(b.actionId == actionId && b.context == context))
        b,
  ];
  if (conflicts.isNotEmpty && !replace) {
    return ProfessionalKeymapEditResult._(false, conflicts: conflicts);
  }
  final begin = _beginMutation(c, p);
  final existing = effective.bindingFor(actionId, context: context);
  final overrides = _rawOverrides(c.data)
    ..removeWhere((o) => _sameTarget(o, actionId, context));
  for (final other in conflicts) {
    overrides.removeWhere((o) => _sameTarget(o, other.actionId, other.context));
    overrides.add(_overrideMap('remove', other.actionId, other.context));
  }
  overrides.add(
    _overrideMap(
      'set',
      actionId,
      context,
      key: canonical,
      modifiers: modifiers,
      description: existing?.description,
    ),
  );
  final chord = storedChord(canonical, modifiers);
  if (!begin.suppressed.contains(chord)) begin.suppressed.add(chord);
  begin.next['keymapOverrides'] = overrides;
  _commit(c, begin.next, begin.suppressed, '快捷键已修改：$actionId');
  return const ProfessionalKeymapEditResult._(true);
}

/// Clears the binding of one action.
void clearProfessionalKeyBinding(
  ProfessionalWorkbenchController c,
  DesktopInteractionPlatform platform, {
  required String actionId,
  String context = 'global',
}) {
  final p = professionalKeymapPlatform(platform);
  final begin = _beginMutation(c, p);
  final overrides = _rawOverrides(c.data)
    ..removeWhere((o) => _sameTarget(o, actionId, context))
    ..add(_overrideMap('remove', actionId, context));
  begin.next['keymapOverrides'] = overrides;
  _commit(c, begin.next, begin.suppressed, '快捷键已清除：$actionId');
}

/// Restores one action to the base scheme by deleting its override records.
void restoreProfessionalKeyBinding(
  ProfessionalWorkbenchController c,
  DesktopInteractionPlatform platform, {
  required String actionId,
  String context = 'global',
}) {
  final p = professionalKeymapPlatform(platform);
  final begin = _beginMutation(c, p);
  final overrides = _rawOverrides(c.data)
    ..removeWhere((o) => _sameTarget(o, actionId, context));
  begin.next['keymapOverrides'] = overrides;
  _commit(c, begin.next, begin.suppressed, '快捷键已恢复默认：$actionId');
}

/// Restores every action of the current preset to its default.
void resetAllProfessionalKeyBindings(
  ProfessionalWorkbenchController c,
  DesktopInteractionPlatform platform,
) {
  final p = professionalKeymapPlatform(platform);
  final begin = _beginMutation(c, p);
  begin.next.remove('keymapOverrides');
  begin.next.remove('keymapCustomPreset');
  _mergeChords(begin.suppressed, professionalKeymapBase(c, p).bindings);
  _commit(c, begin.next, begin.suppressed, '快捷键已恢复全部默认');
}

/// Switches the built-in preset, clearing overrides and the custom preset.
void selectProfessionalKeymapPreset(
  ProfessionalWorkbenchController c,
  DesktopInteractionPlatform platform,
  String presetId,
) {
  if (!_names.containsKey(presetId)) return;
  final p = professionalKeymapPlatform(platform);
  final begin = _beginMutation(c, p, seedCurrent: false);
  begin.next['keymap'] = presetId;
  begin.next.remove('keymapOverrides');
  begin.next.remove('keymapCustomPreset');
  _mergeChords(
    begin.suppressed,
    _catalog.builtIn(presetId, platform: p).bindings,
  );
  _commit(c, begin.next, begin.suppressed, '快捷键方案：${_names[presetId]}');
}

String exportProfessionalKeymapJson(
  ProfessionalWorkbenchController c,
  DesktopInteractionPlatform platform,
) => _catalog.exportJson(
  selectedProfessionalKeymap(c, professionalKeymapPlatform(platform)),
);

class ProfessionalKeymapImportResult {
  const ProfessionalKeymapImportResult({
    required this.ok,
    this.errors = const [],
    this.warnings = const [],
  });
  final bool ok;
  final List<String> errors;
  final List<String> warnings;
}

/// Validates and imports a keymap JSON document. Any error leaves the current
/// configuration untouched.
ProfessionalKeymapImportResult importProfessionalKeymapJson(
  ProfessionalWorkbenchController c,
  DesktopInteractionPlatform platform,
  String text,
) {
  final p = professionalKeymapPlatform(platform);
  final result = _catalog.importJson(text);
  final errors = <String>[
    for (final w in result.warnings)
      if (w.severity == WarningSeverity.error) w.message,
  ];
  final warnings = <String>[
    for (final w in result.warnings)
      if (w.severity != WarningSeverity.error) w.message,
  ];
  final preset = result.preset;
  if (preset == null || errors.isNotEmpty) {
    return ProfessionalKeymapImportResult(
      ok: false,
      errors: errors.isEmpty ? const ['无法解析快捷键 JSON'] : errors,
    );
  }
  for (final b in preset.bindings) {
    final reason = professionalReservedKeyReason(b.key, b.modifiers, platform);
    if (reason != null) errors.add('${b.actionId}：$reason');
  }
  if (errors.isNotEmpty) {
    return ProfessionalKeymapImportResult(ok: false, errors: errors);
  }
  final begin = _beginMutation(c, p);
  // Imported chords and chords of the effective scheme before import.
  _mergeChords(begin.suppressed, preset.bindings);
  // Keep explicit meta/ctrl as imported; the platform field is adapted when
  // the preset is read back.
  begin.next['keymapCustomPreset'] = preset.toJson();
  begin.next.remove('keymapOverrides');
  _commit(c, begin.next, begin.suppressed, '快捷键方案已导入：${preset.name}');
  if (warnings.isNotEmpty) {
    c.session.professionalStatus('快捷键导入完成，有提示：${warnings.join('；')}');
  }
  return ProfessionalKeymapImportResult(ok: true, warnings: warnings);
}

// ---------------------------------------------------------------------------
// Runtime resolution (R5 9.4)
// ---------------------------------------------------------------------------

enum ProfessionalKeyOutcome { miss, action, conflict, suppressed }

class ProfessionalKeyResolution {
  const ProfessionalKeyResolution(
    this.outcome, {
    this.actionId,
    this.actions = const [],
    this.label = '',
  });
  final ProfessionalKeyOutcome outcome;
  final String? actionId;
  final List<String> actions;
  final String label;
}

ProfessionalKeyResolution resolveProfessionalKey(
  ProfessionalWorkbenchController c,
  KeyEvent event,
  DesktopInteractionPlatform platform, {
  required bool textFieldFocused,
}) {
  const miss = ProfessionalKeyResolution(ProfessionalKeyOutcome.miss);
  if (textFieldFocused || event is! KeyDownEvent) return miss;
  if (!professionalKeymapTakesOver(c.data)) return miss;
  final key = canonicalKeyForLogical(event.logicalKey);
  if (key == null) return miss;
  final p = professionalKeymapPlatform(platform);
  final h = HardwareKeyboard.instance;
  final pressed = <String>[
    if (h.isControlPressed) 'ctrl',
    if (h.isMetaPressed) 'meta',
    if (h.isAltPressed) 'alt',
    if (h.isShiftPressed) 'shift',
  ]..sort();
  final eventId = '${pressed.join('+')}+${key.toLowerCase()}';

  final preset = selectedProfessionalKeymap(c, p);
  final matches = [
    for (final b in preset.bindings)
      if (_resolvedIdOf(b, p) == eventId) b,
  ];
  final actions = matches.map((b) => b.actionId).toSet().toList()..sort();
  if (actions.length > 1) {
    return ProfessionalKeyResolution(
      ProfessionalKeyOutcome.conflict,
      actions: actions,
      label: _catalog.displayLabel(matches.first, p),
    );
  }
  if (actions.length == 1) {
    return ProfessionalKeyResolution(
      ProfessionalKeyOutcome.action,
      actionId: actions.first,
    );
  }
  for (final chord in professionalSuppressedChords(c)) {
    final parsed = parseStoredChord(chord);
    if (parsed == null) continue;
    if (_resolvedId(parsed.key, parsed.modifiers, p) == eventId) {
      return const ProfessionalKeyResolution(ProfessionalKeyOutcome.suppressed);
    }
  }
  return miss;
}

/// Returns null for a nonmatching key. Exact modifiers prevent accidental edits.
/// Conflict and suppressed chords also return null here; callers that must
/// distinguish them use [resolveProfessionalKey].
String? professionalKeyAction(
  ProfessionalWorkbenchController c,
  KeyEvent event,
  DesktopInteractionPlatform platform, {
  required bool textFieldFocused,
}) {
  final r = resolveProfessionalKey(
    c,
    event,
    platform,
    textFieldFocused: textFieldFocused,
  );
  return r.outcome == ProfessionalKeyOutcome.action ? r.actionId : null;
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
  'copy' => DesktopShortcutId.copy,
  'paste' => DesktopShortcutId.paste,
  'gotoPrevMarker' => DesktopShortcutId.gotoPrevMarker,
  'gotoNextMarker' => DesktopShortcutId.gotoNextMarker,
  _ => DesktopShortcutId.values.where((id) => id.name == action).firstOrNull,
};

bool professionalActionConnected(String actionId) =>
    actionId == 'openRenderQueue' || professionalShortcut(actionId) != null;

// ---------------------------------------------------------------------------
// Capture (R5 10.1)
// ---------------------------------------------------------------------------

class ProfessionalCapturedChord {
  const ProfessionalCapturedChord(this.key, this.modifiers);
  final String key;
  final Set<KeyModifier> modifiers;
}

/// Converts a captured key down into storage form. The platform primary
/// modifier is stored as `primary`; the other of meta/ctrl keeps its name.
ProfessionalCapturedChord? captureProfessionalChord(
  KeyEvent event,
  DesktopInteractionPlatform platform, {
  bool? controlPressed,
  bool? metaPressed,
  bool? altPressed,
  bool? shiftPressed,
}) {
  if (event is! KeyDownEvent) return null;
  if (_isModifierKey(event.logicalKey)) return null;
  final key = canonicalKeyForLogical(event.logicalKey);
  if (key == null) return null;
  final h = HardwareKeyboard.instance;
  final ctrl = controlPressed ?? h.isControlPressed;
  final meta = metaPressed ?? h.isMetaPressed;
  final alt = altPressed ?? h.isAltPressed;
  final shift = shiftPressed ?? h.isShiftPressed;
  final metaIsPrimary = usesMetaModifier(platform);
  return ProfessionalCapturedChord(key, {
    if (metaIsPrimary ? meta : ctrl) KeyModifier.primary,
    if (metaIsPrimary && ctrl) KeyModifier.ctrl,
    if (!metaIsPrimary && meta) KeyModifier.meta,
    if (alt) KeyModifier.alt,
    if (shift) KeyModifier.shift,
  });
}

// ---------------------------------------------------------------------------
// UI
// ---------------------------------------------------------------------------

const _formKeys = <String>[
  'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', //
  'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  '0', '1', '2', '3', '4', '5', '6', '7', '8', '9',
  '[', ']', '-', '=', ',', '.', '/',
  'Space',
  'ArrowLeft',
  'ArrowRight',
  'ArrowUp',
  'ArrowDown',
  'Backspace',
  'Delete',
  'Home',
  'End',
  'F1',
  'F2',
  'F3',
  'F4',
  'F5',
  'F6',
  'F7',
  'F8',
  'F9',
  'F10',
  'F11',
];

const _touch = Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch);

ButtonStyle get _buttonStyle => TextButton.styleFrom(
  minimumSize: _touch,
  tapTargetSize: MaterialTapTargetSize.padded,
);

/// Inline keymap preset and conflict panel embeddable inside Settings without
/// opening a nested modal dialog.
class ProfessionalKeymapsInlinePanel extends StatefulWidget {
  const ProfessionalKeymapsInlinePanel({
    super.key,
    required this.controller,
    required this.platform,
  });

  final ProfessionalWorkbenchController controller;
  final DesktopInteractionPlatform platform;

  @override
  State<ProfessionalKeymapsInlinePanel> createState() =>
      _ProfessionalKeymapsInlinePanelState();
}

class _ProfessionalKeymapsInlinePanelState
    extends State<ProfessionalKeymapsInlinePanel> {
  String? _editing; // "actionId\u0000context"
  String _key = 'A';
  bool _primary = false;
  bool _alt = false;
  bool _shift = false;

  /// Explicit ctrl on macOS or explicit meta elsewhere, kept as imported.
  KeyModifier? _explicitOther;
  bool _capturing = false;
  String? _error;
  List<KeyBinding> _pendingConflicts = const [];
  final _importController = TextEditingController();
  List<String> _importErrors = const [];
  bool _showExport = false;
  final _captureFocus = FocusNode(debugLabel: 'pro-keymap-capture');

  ProfessionalWorkbenchController get c => widget.controller;
  DesktopInteractionPlatform get platform => widget.platform;
  KeymapPlatform get p => professionalKeymapPlatform(platform);
  bool get _mac => p == KeymapPlatform.macOS;

  @override
  void dispose() {
    _importController.dispose();
    _captureFocus.dispose();
    super.dispose();
  }

  String _rowId(KeyBinding b) => '${b.actionId}\u0000${b.context}';

  void _startEdit(KeyBinding b) {
    setState(() {
      _editing = _rowId(b);
      final k = canonicalKeyName(b.key);
      _key = _formKeys.contains(k) ? k : 'A';
      final mods = b.modifiers;
      final platformPrimary = _mac ? KeyModifier.meta : KeyModifier.ctrl;
      _primary =
          mods.contains(KeyModifier.primary) || mods.contains(platformPrimary);
      _explicitOther = _mac && mods.contains(KeyModifier.ctrl)
          ? KeyModifier.ctrl
          : !_mac && mods.contains(KeyModifier.meta)
          ? KeyModifier.meta
          : null;
      _alt = mods.contains(KeyModifier.alt);
      _shift = mods.contains(KeyModifier.shift);
      _capturing = false;
      _error = null;
      _pendingConflicts = const [];
    });
  }

  Set<KeyModifier> get _chosen => {
    if (_primary) KeyModifier.primary,
    if (_explicitOther != null) _explicitOther!,
    if (_alt) KeyModifier.alt,
    if (_shift) KeyModifier.shift,
  };

  void _closeEdit() {
    setState(() {
      _editing = null;
      _capturing = false;
      _error = null;
      _pendingConflicts = const [];
    });
  }

  void _apply(KeyBinding b, {bool replace = false}) {
    final result = setProfessionalKeyBinding(
      c,
      platform,
      actionId: b.actionId,
      context: b.context,
      key: _key,
      modifiers: _chosen,
      replace: replace,
    );
    if (result.ok) {
      _closeEdit();
      return;
    }
    setState(() {
      _error = result.error;
      _pendingConflicts = result.conflicts;
    });
  }

  KeyEventResult _onCaptureKey(FocusNode node, KeyEvent event) {
    if (!_capturing) return KeyEventResult.ignored;
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final captured = captureProfessionalChord(event, platform);
    if (captured != null) {
      setState(() {
        final selectable = _formKeys.contains(captured.key);
        if (selectable) _key = captured.key;
        _primary = captured.modifiers.contains(KeyModifier.primary);
        _alt = captured.modifiers.contains(KeyModifier.alt);
        _shift = captured.modifiers.contains(KeyModifier.shift);
        _explicitOther = _mac && captured.modifiers.contains(KeyModifier.ctrl)
            ? KeyModifier.ctrl
            : !_mac && captured.modifiers.contains(KeyModifier.meta)
            ? KeyModifier.meta
            : null;
        _capturing = false;
        _error = selectable ? null : '该按键不能在表单中选择：${captured.key}';
      });
    }
    // Consume every key while capturing so nothing reaches the workbench.
    return KeyEventResult.handled;
  }

  Widget _check(
    String key,
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) => InkWell(
    key: Key(key),
    onTap: () => onChanged(!value),
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: EditingBayTokens.minTouch,
        minWidth: EditingBayTokens.minTouch,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
          Text(label),
        ],
      ),
    ),
  );

  Widget _editor(KeyBinding b) {
    return Focus(
      focusNode: _captureFocus,
      onKeyEvent: _onCaptureKey,
      child: Container(
        key: Key('pro-keymap-editor-${b.actionId}'),
        padding: const EdgeInsets.all(8),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(EditingBayTokens.hairline)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _check(
                  'pro-keymap-mod-primary',
                  'Primary（⌘/Ctrl）',
                  _primary,
                  (v) => setState(() => _primary = v),
                ),
                _check(
                  'pro-keymap-mod-alt',
                  'Alt',
                  _alt,
                  (v) => setState(() => _alt = v),
                ),
                _check(
                  'pro-keymap-mod-shift',
                  'Shift',
                  _shift,
                  (v) => setState(() => _shift = v),
                ),
              ],
            ),
            DropdownButton<String>(
              key: const Key('pro-keymap-key-select'),
              isExpanded: true,
              value: _key,
              items: [
                for (final k in _formKeys)
                  DropdownMenuItem(value: k, child: Text(k)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _key = v);
              },
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  key: const Key('pro-keymap-capture'),
                  style: _buttonStyle,
                  onPressed: () {
                    setState(() => _capturing = true);
                    _captureFocus.requestFocus();
                  },
                  child: Text(_capturing ? '请按下快捷键…' : '按键录入'),
                ),
                TextButton(
                  key: const Key('pro-keymap-apply'),
                  style: _buttonStyle,
                  onPressed: () => _apply(b),
                  child: const Text('应用'),
                ),
                TextButton(
                  key: const Key('pro-keymap-clear'),
                  style: _buttonStyle,
                  onPressed: () {
                    clearProfessionalKeyBinding(
                      c,
                      platform,
                      actionId: b.actionId,
                      context: b.context,
                    );
                    _closeEdit();
                  },
                  child: const Text('清除绑定'),
                ),
                TextButton(
                  key: const Key('pro-keymap-cancel'),
                  style: _buttonStyle,
                  onPressed: _closeEdit,
                  child: const Text('取消'),
                ),
              ],
            ),
            if (_error != null)
              Text(
                _error!,
                key: const Key('pro-keymap-edit-error'),
                style: const TextStyle(color: Colors.redAccent),
              ),
            if (_pendingConflicts.isNotEmpty) ...[
              Text(
                '快捷键冲突：已被 ${_pendingConflicts.map((o) => o.description.isEmpty ? o.actionId : o.description).join(' / ')} 占用',
                key: const Key('pro-keymap-edit-conflict'),
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    key: const Key('pro-keymap-conflict-cancel'),
                    style: _buttonStyle,
                    onPressed: () =>
                        setState(() => _pendingConflicts = const []),
                    child: const Text('取消'),
                  ),
                  TextButton(
                    key: const Key('pro-keymap-conflict-replace'),
                    style: _buttonStyle,
                    onPressed: () => _apply(b, replace: true),
                    child: const Text('替换（清除原动作绑定）'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c.session,
      builder: (context, _) {
        final preset = selectedProfessionalKeymap(c, p);
        final conflicts = professionalKeymapConflicts(preset, p);
        final conflictIds = <String>{
          for (final conflict in conflicts) conflict.resolvedId,
        };
        final custom = professionalKeymapUsesCustomPreset(c, p);
        final showCustomItem = custom && !_names.containsKey(preset.id);
        final dropdownValue = showCustomItem
            ? 'custom'
            : _names.containsKey(preset.id)
            ? preset.id
            : custom && _names.containsKey(preset.basePreset)
            ? preset.basePreset!
            : 'defaultStudio';
        final ignored = ignoredProfessionalKeymapOverrides(c);
        final isWeb =
            platform == DesktopInteractionPlatform.webMacOS ||
            platform == DesktopInteractionPlatform.webLinux ||
            platform == DesktopInteractionPlatform.webWindows;
        // Actions whose binding was cleared still get a row so they can be
        // restored or rebound.
        final rows = [...preset.bindings];
        for (final b in professionalKeymapBase(c, p).bindings) {
          final present = rows.any(
            (r) => r.actionId == b.actionId && r.context == b.context,
          );
          if (!present) {
            rows.add(
              KeyBinding(
                actionId: b.actionId,
                key: '',
                context: b.context,
                description: b.description,
              ),
            );
          }
        }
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
                value: dropdownValue,
                items: [
                  for (final e in _names.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                  if (showCustomItem)
                    const DropdownMenuItem(value: 'custom', child: Text('自定义')),
                ],
                onChanged: (v) {
                  if (v != null && v != 'custom') {
                    selectProfessionalKeymapPreset(c, platform, v);
                    _closeEdit();
                  }
                },
              ),
              Text(
                '冲突检测：${conflicts.length}',
                key: const Key('pro-keymap-conflicts'),
              ),
              for (final conflict in conflicts)
                Text(
                  '${conflict.label}：${conflict.actionIds.join(' / ')}',
                  key: Key('pro-keymap-conflict-${conflict.resolvedId}'),
                ),
              if (ignored > 0)
                const Text('已忽略无效自定义绑定', key: Key('pro-keymap-ignored')),
              const Text('未接通动作会明确提示，不冒充已执行；输入框保持防误触。原有未覆盖快捷键保留。'),
              if (isWeb) const Text('浏览器可能优先拦截 Ctrl/⌘+W/T/N/L 等标签页快捷键。'),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('pro-keymap-reset-all'),
                  style: _buttonStyle,
                  onPressed: () {
                    resetAllProfessionalKeyBindings(c, platform);
                    _closeEdit();
                  },
                  child: const Text('恢复全部默认'),
                ),
              ),
              for (final b in rows) ...[
                Container(
                  key: Key('pro-keymap-row-${b.actionId}-${b.context}'),
                  color:
                      b.key.isNotEmpty &&
                          conflictIds.contains(_resolvedIdOf(b, p))
                      ? Colors.redAccent.withValues(alpha: 0.15)
                      : null,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(b.description.isEmpty ? b.actionId : b.description),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            b.key.isEmpty ? '未绑定' : _catalog.displayLabel(b, p),
                            key: Key('pro-keymap-label-${b.actionId}'),
                          ),
                          if (!professionalActionConnected(b.actionId))
                            const Text('未接入执行器'),
                          TextButton(
                            key: Key('pro-keymap-edit-${b.actionId}'),
                            style: _buttonStyle,
                            onPressed: () => _startEdit(b),
                            child: const Text('修改'),
                          ),
                          TextButton(
                            key: Key('pro-keymap-restore-${b.actionId}'),
                            style: _buttonStyle,
                            onPressed: () => restoreProfessionalKeyBinding(
                              c,
                              platform,
                              actionId: b.actionId,
                              context: b.context,
                            ),
                            child: const Text('恢复默认'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_editing == _rowId(b)) _editor(b),
              ],
              const Divider(),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('pro-keymap-export-toggle'),
                  style: _buttonStyle,
                  onPressed: () => setState(() => _showExport = !_showExport),
                  child: const Text('导出 JSON'),
                ),
              ),
              if (_showExport) ...[
                SelectableText(
                  exportProfessionalKeymapJson(c, platform),
                  key: const Key('pro-keymap-export-text'),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const Key('pro-keymap-export-copy'),
                    style: _buttonStyle,
                    onPressed: () => Clipboard.setData(
                      ClipboardData(
                        text: exportProfessionalKeymapJson(c, platform),
                      ),
                    ),
                    child: const Text('复制 JSON'),
                  ),
                ),
              ],
              TextField(
                key: const Key('pro-keymap-import-text'),
                controller: _importController,
                minLines: 2,
                maxLines: 6,
                decoration: const InputDecoration(labelText: '导入 JSON'),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('pro-keymap-import-apply'),
                  style: _buttonStyle,
                  onPressed: () {
                    final r = importProfessionalKeymapJson(
                      c,
                      platform,
                      _importController.text,
                    );
                    setState(() => _importErrors = r.ok ? const [] : r.errors);
                    if (r.ok) _closeEdit();
                  },
                  child: const Text('校验并导入'),
                ),
              ),
              for (final e in _importErrors)
                Text(
                  e,
                  key: const Key('pro-keymap-import-error'),
                  style: const TextStyle(color: Colors.redAccent),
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
