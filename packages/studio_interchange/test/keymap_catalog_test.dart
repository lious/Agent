import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const catalog = KeymapPresetCatalog();

  test(
    'four built-in presets cover core editorial actions on every platform',
    () {
      const actions = {
        'playPause',
        'shuttleReverse',
        'shuttleStop',
        'shuttleForward',
        'markIn',
        'markOut',
        'razor',
        'splitEdit',
        'rippleDelete',
        'delete',
        'undo',
        'redo',
        'zoomIn',
        'zoomOut',
        'zoomToFit',
        'addMarker',
        'gotoPrevMarker',
        'gotoNextMarker',
        'exportTimeline',
        'openRenderQueue',
        'selectAll',
        'copy',
        'paste',
        'rippleTrimIn',
        'rippleTrimOut',
        'insertEdit',
        'overwriteEdit',
        'saveProject',
      };
      for (final id in KeymapPresetCatalog.predefinedIds) {
        for (final platform in KeymapPlatform.values) {
          final preset = catalog.builtIn(id, platform: platform);
          expect(preset.bindings.map((b) => b.actionId).toSet(), actions);
          expect(
            catalog.detectConflicts(preset),
            isEmpty,
            reason: '$id $platform',
          );
        }
      }
      expect(KeymapPresetCatalog.predefinedIds, [
        'defaultStudio',
        'jianyingStyle',
        'premiereStyle',
        'resolveStyle',
      ]);
    },
  );

  test('primary modifier becomes Cmd on macOS and Ctrl on Linux/Windows', () {
    final mac = catalog.builtIn(
      'defaultStudio',
      platform: KeymapPlatform.macOS,
    );
    final linux = catalog.builtIn(
      'defaultStudio',
      platform: KeymapPlatform.linux,
    );
    final windows = catalog.builtIn(
      'defaultStudio',
      platform: KeymapPlatform.windows,
    );
    final macSave = mac.bindingFor('saveProject')!;
    final linuxSave = linux.bindingFor('saveProject')!;
    expect(catalog.displayLabel(macSave, KeymapPlatform.macOS), '⌘S');
    expect(catalog.displayLabel(linuxSave, KeymapPlatform.linux), 'Ctrl+S');
    expect(catalog.displayLabel(linuxSave, KeymapPlatform.windows), 'Ctrl+S');
    expect(
      catalog.displayLabel(mac.bindingFor('redo')!, KeymapPlatform.macOS),
      '⇧⌘Z',
    );
    expect(
      catalog.displayLabel(windows.bindingFor('redo')!, KeymapPlatform.windows),
      'Ctrl+Shift+Z',
    );
    expect(macSave.resolvedModifiers(KeymapPlatform.macOS), {KeyModifier.meta});
    expect(linuxSave.resolvedModifiers(KeymapPlatform.linux), {
      KeyModifier.ctrl,
    });
  });

  test('preset styles actually differ on razor, export, and ripple delete', () {
    final studio = catalog.builtIn(
      'defaultStudio',
      platform: KeymapPlatform.linux,
    );
    final jianying = catalog.builtIn(
      'jianyingStyle',
      platform: KeymapPlatform.linux,
    );
    final premiere = catalog.builtIn(
      'premiereStyle',
      platform: KeymapPlatform.linux,
    );
    final resolve = catalog.builtIn(
      'resolveStyle',
      platform: KeymapPlatform.linux,
    );
    expect(studio.bindingFor('razor', context: 'timeline')!.key, 'c');
    expect(jianying.bindingFor('razor', context: 'timeline')!.key, 's');
    expect(premiere.bindingFor('razor', context: 'timeline')!.key, 'c');
    expect(resolve.bindingFor('razor', context: 'timeline')!.key, 'b');
    expect(premiere.bindingFor('exportTimeline')!.modifiers, {
      KeyModifier.primary,
    });
    expect(premiere.bindingFor('exportTimeline')!.key, 'm');
    expect(resolve.bindingFor('rippleDelete')!.modifiers, isEmpty);
    expect(studio.bindingFor('rippleDelete')!.modifiers, {KeyModifier.shift});
  });

  test('overrides can set, remove, and reset bindings', () {
    final base = catalog.builtIn(
      'defaultStudio',
      platform: KeymapPlatform.linux,
    );
    final customized = catalog.applyOverrides(base, [
      KeymapOverride.set(
        KeyBinding(
          actionId: 'saveProject',
          key: 's',
          modifiers: const {KeyModifier.alt, KeyModifier.shift},
          description: 'Custom save',
        ),
      ),
      const KeymapOverride.remove(actionId: 'insertEdit'),
    ]);
    expect(customized.bindingFor('saveProject')!.modifiers, {
      KeyModifier.alt,
      KeyModifier.shift,
    });
    expect(customized.bindingFor('insertEdit'), isNull);
    final restored = catalog.applyOverrides(customized, [
      const KeymapOverride.reset(actionId: 'saveProject'),
    ]);
    expect(restored.bindingFor('saveProject')!.modifiers, {
      KeyModifier.primary,
    });
  });

  test(
    'JSON export is deterministic and import validates plus detects conflicts',
    () {
      final preset = catalog.builtIn(
        'premiereStyle',
        platform: KeymapPlatform.macOS,
      );
      final first = catalog.exportJson(preset);
      final second = catalog.exportJson(preset);
      expect(second, first);
      expect(first.contains('"schema": "studio.keymap.v1"'), isTrue);
      final imported = catalog.importJson(first);
      expect(imported.preset!.bindings, preset.bindings);
      expect(imported.preset!.platform, KeymapPlatform.macOS);
      expect(imported.warnings, isEmpty);

      final conflicted = catalog.importJson('''
{
  "schema": "studio.keymap.v1",
  "id": "bad",
  "name": "Bad",
  "platform": "linux",
  "bindings": [
    {"actionId": "undo", "key": "z", "modifiers": ["primary"], "context": "global", "description": "A"},
    {"actionId": "redo", "key": "z", "modifiers": ["primary"], "context": "global", "description": "B"}
  ]
}
''');
      expect(
        conflicted.warnings.map((w) => w.code),
        contains(InterchangeWarningCode.keymapConflict),
      );
      expect(catalog.detectConflicts(conflicted.preset!).single.actionIds, [
        'redo',
        'undo',
      ]);
    },
  );

  test('invalid keymap JSON, modifiers, and missing fields are reported', () {
    expect(catalog.importJson('[]').preset, isNull);
    expect(
      catalog.importJson('[]').warnings.single.code,
      InterchangeWarningCode.keymapInvalidDocument,
    );
    expect(catalog.importJson('{').preset, isNull);
    final unknown = catalog.importJson('''
{
  "schema": "studio.keymap.v1",
  "id": "x",
  "name": "x",
  "platform": "linux",
  "bindings": [
    {"actionId": "undo", "key": "z", "modifiers": ["super"], "context": "global"}
  ]
}
''');
    expect(
      unknown.warnings.map((w) => w.code),
      contains(InterchangeWarningCode.keymapUnknownModifier),
    );
    final empty = catalog.importJson('''
{
  "schema": "other",
  "platform": "linux",
  "bindings": [
    {"actionId": "", "key": "", "modifiers": []}
  ]
}
''');
    expect(
      empty.warnings.map((w) => w.code),
      contains(InterchangeWarningCode.keymapInvalidDocument),
    );
  });

  test('primary and explicit ctrl conflict on Linux but not on macOS', () {
    final bindings = [
      KeyBinding(
        actionId: 'saveProject',
        key: 's',
        modifiers: const {KeyModifier.primary},
        description: 'Save',
      ),
      KeyBinding(
        actionId: 'exportTimeline',
        key: 's',
        modifiers: const {KeyModifier.ctrl},
        description: 'Export',
      ),
    ];
    final linux = KeymapPreset(
      id: 'custom',
      name: 'custom',
      platform: KeymapPlatform.linux,
      bindings: bindings,
    );
    final mac = KeymapPreset(
      id: 'custom',
      name: 'custom',
      platform: KeymapPlatform.macOS,
      bindings: bindings,
    );
    expect(catalog.detectConflicts(linux), isNotEmpty);
    expect(catalog.detectConflicts(mac), isEmpty);
  });
}
