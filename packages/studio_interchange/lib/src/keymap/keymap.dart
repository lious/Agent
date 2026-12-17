/// Cross-platform keymap presets, overrides, JSON I/O, and conflict detection.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import '../formats/canonical_json.dart';
import '../model/warning.dart';

enum KeymapPlatform { macOS, linux, windows }

enum KeyModifier { primary, ctrl, meta, alt, shift }

enum KeyOverrideOp { set, remove, reset }

/// One action binding. [primary] is Cmd on macOS and Ctrl on Linux/Windows.
final class KeyBinding {
  KeyBinding({
    required this.actionId,
    required this.key,
    Set<KeyModifier> modifiers = const {},
    this.context = 'global',
    this.description = '',
  }) : modifiers = Set.unmodifiable(modifiers);

  final String actionId;
  final String key;
  final Set<KeyModifier> modifiers;
  final String context;
  final String description;

  Set<KeyModifier> resolvedModifiers(KeymapPlatform platform) {
    final resolved = <KeyModifier>{};
    for (final modifier in modifiers) {
      if (modifier == KeyModifier.primary) {
        resolved.add(
          platform == KeymapPlatform.macOS
              ? KeyModifier.meta
              : KeyModifier.ctrl,
        );
      } else {
        resolved.add(modifier);
      }
    }
    return resolved;
  }

  String chordId(KeymapPlatform platform) {
    final names = resolvedModifiers(platform).map((m) => m.name).toList()
      ..sort();
    return '${names.join('+')}+${key.toLowerCase()}@$context';
  }

  Map<String, Object?> toJson() => {
    'actionId': actionId,
    'key': key,
    'modifiers': [
      for (final modifier
          in (modifiers.toList()..sort((a, b) => a.name.compareTo(b.name))))
        modifier.name,
    ],
    'context': context,
    'description': description,
  };

  factory KeyBinding.fromJson(Map<String, Object?> json) {
    final raw = json['modifiers'] as List<Object?>? ?? const [];
    final modifiers = <KeyModifier>{};
    for (final item in raw) {
      modifiers.add(KeyModifier.values.byName(item! as String));
    }
    return KeyBinding(
      actionId: json['actionId']! as String,
      key: json['key']! as String,
      modifiers: modifiers,
      context: json['context'] as String? ?? 'global',
      description: json['description'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeyBinding &&
      other.actionId == actionId &&
      other.key == key &&
      other.context == context &&
      other.description == description &&
      other.modifiers.length == modifiers.length &&
      other.modifiers.containsAll(modifiers);

  @override
  int get hashCode => Object.hash(
    actionId,
    key,
    context,
    description,
    Object.hashAll(modifiers.map((m) => m.name).toList()..sort()),
  );
}

final class KeymapOverride {
  const KeymapOverride.set(this.binding)
    : op = KeyOverrideOp.set,
      actionId = null,
      context = null;

  const KeymapOverride.remove({required this.actionId, this.context})
    : op = KeyOverrideOp.remove,
      binding = null;

  const KeymapOverride.reset({required this.actionId, this.context})
    : op = KeyOverrideOp.reset,
      binding = null;

  final KeyOverrideOp op;
  final KeyBinding? binding;
  final String? actionId;
  final String? context;

  String get targetAction => binding?.actionId ?? actionId!;
  String? get targetContext => binding?.context ?? context;
}

final class KeyConflict {
  const KeyConflict({
    required this.chord,
    required this.context,
    required this.actionIds,
  });

  final String chord;
  final String context;
  final List<String> actionIds;
}

final class KeymapPreset {
  KeymapPreset({
    required this.id,
    required this.name,
    required this.platform,
    required List<KeyBinding> bindings,
    this.basePreset,
  }) : bindings = List.unmodifiable(bindings);

  final String id;
  final String name;
  final KeymapPlatform platform;
  final List<KeyBinding> bindings;
  final String? basePreset;

  KeyBinding? bindingFor(String actionId, {String? context}) {
    for (final binding in bindings) {
      if (binding.actionId == actionId &&
          (context == null || binding.context == context)) {
        return binding;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'schema': 'studio.keymap.v1',
    'id': id,
    'name': name,
    'platform': platform.name,
    if (basePreset != null) 'basePreset': basePreset,
    'bindings': [for (final binding in bindings) binding.toJson()],
  };
}

final class KeymapImportResult {
  const KeymapImportResult({required this.preset, required this.warnings});

  final KeymapPreset? preset;
  final List<InterchangeWarning> warnings;
}

/// Built-in Default / Jianying-like / Premiere-like / Resolve-like catalogs.
final class KeymapPresetCatalog {
  const KeymapPresetCatalog();

  static const predefinedIds = [
    'defaultStudio',
    'jianyingStyle',
    'premiereStyle',
    'resolveStyle',
  ];

  KeymapPreset builtIn(String id, {required KeymapPlatform platform}) {
    final builder = _builders[id];
    if (builder == null) {
      throw ArgumentError('unknown keymap preset $id');
    }
    return KeymapPreset(
      id: id,
      name: builder.name,
      platform: platform,
      bindings: builder.bindings,
      basePreset: id,
    );
  }

  KeymapPreset applyOverrides(
    KeymapPreset base,
    List<KeymapOverride> overrides,
  ) {
    final bindings = [...base.bindings];
    for (final override in overrides) {
      switch (override.op) {
        case KeyOverrideOp.remove:
          bindings.removeWhere(
            (binding) =>
                binding.actionId == override.targetAction &&
                (override.targetContext == null ||
                    binding.context == override.targetContext),
          );
        case KeyOverrideOp.reset:
          bindings.removeWhere(
            (binding) =>
                binding.actionId == override.targetAction &&
                (override.targetContext == null ||
                    binding.context == override.targetContext),
          );
          final original = builtIn(
            base.basePreset ?? base.id,
            platform: base.platform,
          );
          bindings.addAll(
            original.bindings.where(
              (binding) =>
                  binding.actionId == override.targetAction &&
                  (override.targetContext == null ||
                      binding.context == override.targetContext),
            ),
          );
        case KeyOverrideOp.set:
          final next = override.binding!;
          bindings.removeWhere(
            (binding) =>
                binding.actionId == next.actionId &&
                binding.context == next.context,
          );
          bindings.add(next);
      }
    }
    bindings.sort((a, b) {
      final byAction = a.actionId.compareTo(b.actionId);
      if (byAction != 0) {
        return byAction;
      }
      return a.context.compareTo(b.context);
    });
    return KeymapPreset(
      id: base.id,
      name: base.name,
      platform: base.platform,
      bindings: bindings,
      basePreset: base.basePreset ?? base.id,
    );
  }

  /// Human-readable label such as `⌘S` or `Ctrl+S`.
  String displayLabel(KeyBinding binding, KeymapPlatform platform) {
    final resolved = binding.resolvedModifiers(platform);
    final isMac = platform == KeymapPlatform.macOS;
    final parts = <String>[];
    if (isMac) {
      if (resolved.contains(KeyModifier.ctrl)) {
        parts.add('⌃');
      }
      if (resolved.contains(KeyModifier.alt)) {
        parts.add('⌥');
      }
      if (resolved.contains(KeyModifier.shift)) {
        parts.add('⇧');
      }
      if (resolved.contains(KeyModifier.meta)) {
        parts.add('⌘');
      }
      parts.add(_displayKey(binding.key, compact: true));
      return parts.join();
    }
    if (resolved.contains(KeyModifier.ctrl)) {
      parts.add('Ctrl');
    }
    if (resolved.contains(KeyModifier.meta)) {
      parts.add('Win');
    }
    if (resolved.contains(KeyModifier.alt)) {
      parts.add('Alt');
    }
    if (resolved.contains(KeyModifier.shift)) {
      parts.add('Shift');
    }
    parts.add(_displayKey(binding.key, compact: false));
    return parts.join('+');
  }

  List<KeyConflict> detectConflicts(KeymapPreset preset) {
    final groups = <String, List<KeyBinding>>{};
    for (final binding in preset.bindings) {
      groups
          .putIfAbsent(binding.chordId(preset.platform), () => [])
          .add(binding);
    }
    final conflicts = <KeyConflict>[];
    for (final entry in groups.entries) {
      if (entry.value.length < 2) {
        continue;
      }
      final actions = [for (final binding in entry.value) binding.actionId]
        ..sort();
      conflicts.add(
        KeyConflict(
          chord: entry.key,
          context: entry.value.first.context,
          actionIds: actions,
        ),
      );
    }
    conflicts.sort((a, b) => a.chord.compareTo(b.chord));
    return conflicts;
  }

  String exportJson(KeymapPreset preset) =>
      '${canonicalJson(preset.toJson(), sortKeys: false)}\n';

  KeymapImportResult importJson(String document) {
    final warnings = <InterchangeWarning>[];
    try {
      final decoded = jsonDecode(document);
      if (decoded is! Map) {
        return KeymapImportResult(
          preset: null,
          warnings: [
            const InterchangeWarning(
              code: InterchangeWarningCode.keymapInvalidDocument,
              severity: WarningSeverity.error,
              message: 'Keymap document must be a JSON object.',
            ),
          ],
        );
      }
      final json = Map<String, Object?>.from(decoded);
      if (json['schema'] != 'studio.keymap.v1') {
        warnings.add(
          InterchangeWarning(
            code: InterchangeWarningCode.keymapInvalidDocument,
            severity: WarningSeverity.warning,
            message: 'Unexpected keymap schema: ${json['schema']}.',
            feature: 'schema',
          ),
        );
      }
      final platformName = json['platform'] as String? ?? 'linux';
      final platform = KeymapPlatform.values.byName(platformName);
      final rawBindings = json['bindings'] as List<Object?>? ?? const [];
      final bindings = <KeyBinding>[];
      for (final item in rawBindings) {
        if (item is! Map) {
          warnings.add(
            const InterchangeWarning(
              code: InterchangeWarningCode.keymapInvalidDocument,
              severity: WarningSeverity.error,
              message: 'Each binding must be a JSON object.',
            ),
          );
          continue;
        }
        try {
          final binding = KeyBinding.fromJson(Map<String, Object?>.from(item));
          if (binding.actionId.isEmpty || binding.key.isEmpty) {
            warnings.add(
              const InterchangeWarning(
                code: InterchangeWarningCode.keymapInvalidDocument,
                severity: WarningSeverity.error,
                message: 'Binding is missing actionId or key.',
              ),
            );
            continue;
          }
          bindings.add(binding);
        } on ArgumentError catch (error) {
          warnings.add(
            InterchangeWarning(
              code: InterchangeWarningCode.keymapUnknownModifier,
              severity: WarningSeverity.error,
              message: error.message,
              feature: 'modifier',
            ),
          );
        }
      }
      final preset = KeymapPreset(
        id: json['id'] as String? ?? 'custom',
        name: json['name'] as String? ?? 'Custom',
        platform: platform,
        bindings: bindings,
        basePreset: json['basePreset'] as String?,
      );
      for (final conflict in detectConflicts(preset)) {
        warnings.add(
          InterchangeWarning(
            code: InterchangeWarningCode.keymapConflict,
            message:
                'Shortcut conflict in ${conflict.context}: ${conflict.actionIds.join(', ')} share ${conflict.chord}.',
            feature: conflict.chord,
          ),
        );
      }
      return KeymapImportResult(preset: preset, warnings: warnings);
    } on FormatException catch (error) {
      return KeymapImportResult(
        preset: null,
        warnings: [
          InterchangeWarning(
            code: InterchangeWarningCode.keymapInvalidDocument,
            severity: WarningSeverity.error,
            message: error.message,
          ),
        ],
      );
    } on ArgumentError catch (error) {
      return KeymapImportResult(
        preset: null,
        warnings: [
          InterchangeWarning(
            code: InterchangeWarningCode.keymapInvalidDocument,
            severity: WarningSeverity.error,
            message: error.message,
          ),
        ],
      );
    }
  }

  String _displayKey(String key, {required bool compact}) {
    switch (key.toLowerCase()) {
      case ' ':
      case 'space':
        return 'Space';
      case 'escape':
        return 'Esc';
      case 'arrowleft':
        return compact ? '←' : 'Left';
      case 'arrowright':
        return compact ? '→' : 'Right';
      case 'arrowup':
        return compact ? '↑' : 'Up';
      case 'arrowdown':
        return compact ? '↓' : 'Down';
      case 'delete':
        return 'Delete';
      case 'backspace':
        return 'Backspace';
      default:
        if (key.length == 1) {
          return key.toUpperCase();
        }
        return key;
    }
  }
}

final class _PresetSpec {
  const _PresetSpec(this.name, this.bindings);

  final String name;
  final List<KeyBinding> bindings;
}

final _builders = <String, _PresetSpec>{
  'defaultStudio': _PresetSpec('Default Studio', _defaultStudio),
  'jianyingStyle': _PresetSpec('Jianying-like', _jianying),
  'premiereStyle': _PresetSpec('Premiere-like', _premiere),
  'resolveStyle': _PresetSpec('Resolve-like', _resolve),
};

KeyBinding _bind(
  String action,
  String key, {
  Set<KeyModifier> modifiers = const {},
  String context = 'global',
  required String description,
}) {
  return KeyBinding(
    actionId: action,
    key: key,
    modifiers: modifiers,
    context: context,
    description: description,
  );
}

final _defaultStudio = [
  _bind('playPause', 'Space', description: 'Play or pause'),
  _bind('shuttleReverse', 'j', description: 'Shuttle reverse'),
  _bind('shuttleStop', 'k', description: 'Shuttle stop'),
  _bind('shuttleForward', 'l', description: 'Shuttle forward'),
  _bind('markIn', 'i', description: 'Mark in'),
  _bind('markOut', 'o', description: 'Mark out'),
  _bind('razor', 'c', context: 'timeline', description: 'Razor / blade'),
  _bind(
    'splitEdit',
    'k',
    modifiers: {KeyModifier.primary},
    description: 'Split at playhead',
  ),
  _bind(
    'rippleDelete',
    'Delete',
    modifiers: {KeyModifier.shift},
    description: 'Ripple delete',
  ),
  _bind('delete', 'Delete', description: 'Delete / lift'),
  _bind('undo', 'z', modifiers: {KeyModifier.primary}, description: 'Undo'),
  _bind(
    'redo',
    'z',
    modifiers: {KeyModifier.primary, KeyModifier.shift},
    description: 'Redo',
  ),
  _bind('zoomIn', '=', description: 'Zoom in'),
  _bind('zoomOut', '-', description: 'Zoom out'),
  _bind(
    'zoomToFit',
    'z',
    modifiers: {KeyModifier.shift},
    description: 'Zoom to fit',
  ),
  _bind('addMarker', 'm', description: 'Add marker'),
  _bind(
    'gotoPrevMarker',
    'm',
    modifiers: {KeyModifier.alt},
    description: 'Previous marker',
  ),
  _bind(
    'gotoNextMarker',
    'm',
    modifiers: {KeyModifier.shift},
    description: 'Next marker',
  ),
  _bind(
    'exportTimeline',
    'e',
    modifiers: {KeyModifier.primary},
    description: 'Export timeline',
  ),
  _bind(
    'openRenderQueue',
    'e',
    modifiers: {KeyModifier.primary, KeyModifier.shift},
    description: 'Open render queue',
  ),
  _bind(
    'selectAll',
    'a',
    modifiers: {KeyModifier.primary},
    description: 'Select all',
  ),
  _bind('copy', 'c', modifiers: {KeyModifier.primary}, description: 'Copy'),
  _bind('paste', 'v', modifiers: {KeyModifier.primary}, description: 'Paste'),
  _bind('rippleTrimIn', 'q', description: 'Ripple trim in'),
  _bind('rippleTrimOut', 'w', description: 'Ripple trim out'),
  _bind('insertEdit', ',', description: 'Insert edit'),
  _bind('overwriteEdit', '.', description: 'Overwrite edit'),
  _bind(
    'saveProject',
    's',
    modifiers: {KeyModifier.primary},
    description: 'Save project',
  ),
];

final _jianying = [
  _bind('playPause', 'Space', description: 'Play or pause'),
  _bind('shuttleReverse', 'j', description: 'Shuttle reverse'),
  _bind('shuttleStop', 'k', description: 'Shuttle stop'),
  _bind('shuttleForward', 'l', description: 'Shuttle forward'),
  _bind('markIn', 'i', description: 'Mark in'),
  _bind('markOut', 'o', description: 'Mark out'),
  _bind('razor', 's', context: 'timeline', description: 'Split clip'),
  _bind(
    'splitEdit',
    'b',
    modifiers: {KeyModifier.primary},
    description: 'Split at playhead',
  ),
  _bind(
    'rippleDelete',
    'Delete',
    modifiers: {KeyModifier.shift},
    description: 'Ripple delete',
  ),
  _bind('delete', 'Delete', description: 'Delete'),
  _bind('undo', 'z', modifiers: {KeyModifier.primary}, description: 'Undo'),
  _bind(
    'redo',
    'z',
    modifiers: {KeyModifier.primary, KeyModifier.shift},
    description: 'Redo',
  ),
  _bind('zoomIn', '=', description: 'Zoom in'),
  _bind('zoomOut', '-', description: 'Zoom out'),
  _bind(
    'zoomToFit',
    'f',
    modifiers: {KeyModifier.shift},
    description: 'Zoom to fit',
  ),
  _bind('addMarker', 'm', description: 'Add marker'),
  _bind(
    'gotoPrevMarker',
    'm',
    modifiers: {KeyModifier.alt},
    description: 'Previous marker',
  ),
  _bind(
    'gotoNextMarker',
    'm',
    modifiers: {KeyModifier.shift},
    description: 'Next marker',
  ),
  _bind(
    'exportTimeline',
    'e',
    modifiers: {KeyModifier.primary},
    description: 'Export',
  ),
  _bind(
    'openRenderQueue',
    'r',
    modifiers: {KeyModifier.primary},
    description: 'Render queue',
  ),
  _bind(
    'selectAll',
    'a',
    modifiers: {KeyModifier.primary},
    description: 'Select all',
  ),
  _bind('copy', 'c', modifiers: {KeyModifier.primary}, description: 'Copy'),
  _bind('paste', 'v', modifiers: {KeyModifier.primary}, description: 'Paste'),
  _bind('rippleTrimIn', '[', description: 'Trim in'),
  _bind('rippleTrimOut', ']', description: 'Trim out'),
  _bind('insertEdit', 'n', description: 'Insert edit'),
  _bind('overwriteEdit', 'b', description: 'Overwrite edit'),
  _bind(
    'saveProject',
    's',
    modifiers: {KeyModifier.primary},
    description: 'Save project',
  ),
];

final _premiere = [
  _bind('playPause', 'Space', description: 'Play or pause'),
  _bind('shuttleReverse', 'j', description: 'Shuttle reverse'),
  _bind('shuttleStop', 'k', description: 'Shuttle stop'),
  _bind('shuttleForward', 'l', description: 'Shuttle forward'),
  _bind('markIn', 'i', description: 'Mark in'),
  _bind('markOut', 'o', description: 'Mark out'),
  _bind('razor', 'c', context: 'timeline', description: 'Razor tool'),
  _bind(
    'splitEdit',
    'k',
    modifiers: {KeyModifier.primary},
    description: 'Add edit',
  ),
  _bind(
    'rippleDelete',
    'Delete',
    modifiers: {KeyModifier.shift},
    description: 'Ripple delete',
  ),
  _bind('delete', 'Delete', description: 'Lift / delete'),
  _bind('undo', 'z', modifiers: {KeyModifier.primary}, description: 'Undo'),
  _bind(
    'redo',
    'z',
    modifiers: {KeyModifier.primary, KeyModifier.shift},
    description: 'Redo',
  ),
  _bind('zoomIn', '=', description: 'Zoom in'),
  _bind('zoomOut', '-', description: 'Zoom out'),
  _bind('zoomToFit', '\\', description: 'Zoom to sequence'),
  _bind('addMarker', 'm', description: 'Add marker'),
  _bind(
    'gotoPrevMarker',
    'm',
    modifiers: {KeyModifier.shift},
    description: 'Previous marker',
  ),
  _bind(
    'gotoNextMarker',
    'm',
    modifiers: {KeyModifier.primary, KeyModifier.shift},
    description: 'Next marker',
  ),
  _bind(
    'exportTimeline',
    'm',
    modifiers: {KeyModifier.primary},
    description: 'Export media',
  ),
  _bind(
    'openRenderQueue',
    'm',
    modifiers: {KeyModifier.alt},
    description: 'Adobe Media Encoder / queue',
  ),
  _bind(
    'selectAll',
    'a',
    modifiers: {KeyModifier.primary},
    description: 'Select all',
  ),
  _bind('copy', 'c', modifiers: {KeyModifier.primary}, description: 'Copy'),
  _bind('paste', 'v', modifiers: {KeyModifier.primary}, description: 'Paste'),
  _bind('rippleTrimIn', 'q', description: 'Ripple trim incoming'),
  _bind('rippleTrimOut', 'w', description: 'Ripple trim outgoing'),
  _bind('insertEdit', ',', description: 'Insert'),
  _bind('overwriteEdit', '.', description: 'Overwrite'),
  _bind(
    'saveProject',
    's',
    modifiers: {KeyModifier.primary},
    description: 'Save',
  ),
];

final _resolve = [
  _bind('playPause', 'Space', description: 'Play or pause'),
  _bind('shuttleReverse', 'j', description: 'Shuttle reverse'),
  _bind('shuttleStop', 'k', description: 'Shuttle stop'),
  _bind('shuttleForward', 'l', description: 'Shuttle forward'),
  _bind('markIn', 'i', description: 'Mark in'),
  _bind('markOut', 'o', description: 'Mark out'),
  _bind('razor', 'b', context: 'timeline', description: 'Blade tool'),
  _bind(
    'splitEdit',
    'b',
    modifiers: {KeyModifier.primary},
    description: 'Split clip',
  ),
  _bind('rippleDelete', 'Delete', description: 'Ripple delete'),
  _bind('delete', 'Backspace', description: 'Lift / delete'),
  _bind('undo', 'z', modifiers: {KeyModifier.primary}, description: 'Undo'),
  _bind(
    'redo',
    'z',
    modifiers: {KeyModifier.primary, KeyModifier.shift},
    description: 'Redo',
  ),
  _bind(
    'zoomIn',
    '=',
    modifiers: {KeyModifier.primary},
    description: 'Zoom in',
  ),
  _bind(
    'zoomOut',
    '-',
    modifiers: {KeyModifier.primary},
    description: 'Zoom out',
  ),
  _bind(
    'zoomToFit',
    'z',
    modifiers: {KeyModifier.shift},
    description: 'Zoom to fit',
  ),
  _bind('addMarker', 'm', description: 'Add marker'),
  _bind(
    'gotoPrevMarker',
    'm',
    modifiers: {KeyModifier.shift},
    description: 'Previous marker',
  ),
  _bind(
    'gotoNextMarker',
    'm',
    modifiers: {KeyModifier.alt},
    description: 'Next marker',
  ),
  _bind(
    'exportTimeline',
    'e',
    modifiers: {KeyModifier.primary},
    description: 'Deliver / export',
  ),
  _bind(
    'openRenderQueue',
    'e',
    modifiers: {KeyModifier.primary, KeyModifier.shift},
    description: 'Render queue',
  ),
  _bind(
    'selectAll',
    'a',
    modifiers: {KeyModifier.primary},
    description: 'Select all',
  ),
  _bind('copy', 'c', modifiers: {KeyModifier.primary}, description: 'Copy'),
  _bind('paste', 'v', modifiers: {KeyModifier.primary}, description: 'Paste'),
  _bind(
    'rippleTrimIn',
    'q',
    modifiers: {KeyModifier.shift},
    description: 'Ripple start',
  ),
  _bind(
    'rippleTrimOut',
    'w',
    modifiers: {KeyModifier.shift},
    description: 'Ripple end',
  ),
  _bind('insertEdit', 'F9', description: 'Insert'),
  _bind('overwriteEdit', 'F10', description: 'Overwrite'),
  _bind(
    'saveProject',
    's',
    modifiers: {KeyModifier.primary},
    description: 'Save',
  ),
];
